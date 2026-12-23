class_name BriscolaAI4
extends RefCounted
## Computer players for 4-player Briscola with partners (seats 1 & 3 vs 2 & 4).
## Listens to public table talk ("briscola parlata") and speaks to its own partner.
##
## Difficulty progression:
##   - easy:   35% medium() heuristic, 65% random.
##   - medium: Partnership heuristic (loads points onto winning partner, obeys
##             "load"/"low" requests, checks whether a card is unbeatable, and
##             defends/clinches 61 points in 4th seat).
##   - hard:   150 constraint-filtered determinized worlds respecting table talk,
##             rolled out with medium() and solved via Solver4 once the deck empties.
##   - insane: Same constrained determinization + Solver4 engine with a 0.9s/move
##             budget (evaluates far more worlds, especially when the deck is empty
##             and the remaining 9 cards are split across 3 hidden hands).

## Maps 1-based seat id (1..4) -> team id (1 or 2); index 0 unused.
const TEAM: Array[int] = [0, 1, 2, 1, 2]
## Fixed world count per move on Hard.
const HARD_SAMPLES: int = 150
## Default wall-clock budget per move on Insane (seconds).
const INSANE_BUDGET: float = 0.9


## Returns the partner's seat id (1 <-> 3, 2 <-> 4).
static func partner_of(p: int) -> int:
	return ((p + 1) % 4) + 1


## Win-threshold utility for endgame world averaging (61+ wins, 60 draws).
## Keeps a small margin tie-breaker so all-win or all-loss worlds prefer safer lines.
static func _win_utility(diff: int) -> float:
	if diff > 0:
		return 1000.0 + float(diff) * 0.01
	if diff < 0:
		return -1000.0 + float(diff) * 0.01
	return 0.0


## Penalty for discarding card c when conceding a trick (lower = safer to throw).
static func _discard_cost(c: int, ts: int) -> float:
	var v: float = Cards.PTS[c] * 3.0 + Cards.STR[c] * 0.25
	if Cards.SUIT_OF[c] == ts:
		v += 12.0 + Cards.STR[c]
	return v


## Penalty for leading card c onto an empty table (lower = safer to lead).
static func _lead_cost(c: int, ts: int) -> float:
	var v: float = Cards.PTS[c] * 2.5 + Cards.STR[c] * 0.3
	if Cards.SUIT_OF[c] == ts:
		v += 14.0 + Cards.STR[c] * 1.5
	elif Cards.RANK_OF[c] == 1 or Cards.RANK_OF[c] == 3:
		v += 6.0
	return v


## Index of the cheapest card in hand to discard.
static func _discard_idx(hand: Array, ts: int) -> int:
	var best: float = INF
	var bi: int = 0
	for i in range(hand.size()):
		var v: float = _discard_cost(hand[i], ts)
		if v < best:
			best = v
			bi = i
	return bi


## Index of the best non-trump point card to feed ("load") into a trick our partner
## is winning; prefers highest points and breaks ties toward weaker rank. Falls back
## to cheapest discard when holding no plain point cards.
static func _load_idx(hand: Array, ts: int) -> int:
	var bi: int = -1
	var bv: int = -1
	for i in range(hand.size()):
		var c: int = hand[i]
		if Cards.SUIT_OF[c] != ts:
			var pts: int = Cards.PTS[c]
			var v: int = pts * 10 - Cards.STR[c]
			if pts > 0 and v > bv:
				bi = i
				bv = v
	return bi if bi != -1 else _discard_idx(hand, ts)


## Builds a mask of cards that CANNOT be held by an opponent (1 = safe/accounted for):
## seat p's own hand, played cards, the visible bottom trump_card while still in the
## deck, and trumps publicly known to be in our partner's hand (via talk or last draw).
static func _threats(g: GameState, p: int) -> PackedByteArray:
	var gone := PackedByteArray()
	gone.resize(41)
	for c in g.hands[p]:
		gone[c] = 1
	for c in g.played:
		gone[c] = 1
	if not g.deck.is_empty():
		gone[g.trump_card] = 1
	var mate: int = partner_of(p)
	for t in g.talk:
		if t["p"] == mate and (t["kind"] == "ace" or t["kind"] == "three"):
			gone[Cards.id(g.trump_suit, 1 if t["kind"] == "ace" else 3)] = 1
	if g.deck.is_empty():
		for e in g.history:
			if e["t"] == "d" and e["c"] == g.trump_card and e["p"] == mate:
				gone[e["c"]] = 1
	return gone


## Returns true if no remaining threat card (card opponents could possibly hold) can
## beat card c—meaning c is guaranteed to hold the trick against later opponents.
static func holds(c: int, g: GameState, p: int, gone: PackedByteArray = PackedByteArray()) -> bool:
	var g_mask: PackedByteArray = gone if gone.size() == 41 else _threats(g, p)
	var ts: int = g.trump_suit
	for x in range(1, 41):
		if g_mask[x] == 0 and x != c and Cards.beats(x, c, ts):
			return false
	return true


## Checks whether our partner issued a "load" or "low" request during the current trick.
static func partner_request(g: GameState, p: int) -> String:
	if g.talk.is_empty():
		return ""
	var mate: int = partner_of(p)
	for k in range(g.talk.size() - 1, -1, -1):
		var t: Dictionary = g.talk[k]
		if t["trick"] != g.trick_no:
			return ""
		if t["p"] == mate and (t["kind"] == "load" or t["kind"] == "low"):
			return t["kind"]
	return ""


## Rule-based 4-player Medium heuristic (also used as the rollout policy for Hard/Insane).
static func medium(g: GameState, p: int) -> int:
	var hand: Array = g.hands[p]
	var cnt: int = hand.size()
	if cnt <= 1:
		return 0
	var ts: int = g.trump_suit
	var n_tab: int = g.table.size()

	# Leading 1st onto an empty table: play lowest-risk card.
	if n_tab == 0:
		var best_v: float = INF
		var bi: int = 0
		for i in range(cnt):
			var v: float = _lead_cost(hand[i], ts)
			if v < best_v:
				best_v = v
				bi = i
		return bi

	var best_p: int = g.trick_winner()
	var best_c: int = g.trick_winner_card()
	var trick_pts: int = g.trick_points()
	var last: bool = (n_tab == 3) # true when acting 4th (last to play in the trick)
	var req: String = partner_request(g, p)
	var late_game: bool = g.deck.size() <= 4
	var discard: int = _discard_idx(hand, ts)

	# Case A: Our partner is currently winning the trick.
	# Feed points ("load") if we play last, partner asked for points, or partner's card
	# cannot be beaten by opponents; otherwise stay low.
	if TEAM[best_p] == TEAM[p]:
		if req == "low":
			return discard
		if last or req == "load" or holds(best_c, g, p):
			return _load_idx(hand, ts)
		return discard

	# Case B: An opponent is currently winning the trick.
	# 1) Try to overtake with a non-trump of the winning suit; before 4th seat, only
	#    risk a carico (>4 pts) if it is unbeatable by remaining opponents.
	var gone: PackedByteArray = PackedByteArray() if last else _threats(g, p)
	var best_same: int = -1
	var best_same_pts: int = -1
	for i in range(cnt):
		var c: int = hand[i]
		if Cards.SUIT_OF[c] != ts and Cards.beats(c, best_c, ts):
			var ok: bool = last or Cards.PTS[c] <= 4 or holds(c, g, p, gone)
			if ok and Cards.PTS[c] > best_same_pts:
				best_same = i
				best_same_pts = Cards.PTS[c]
	if best_same != -1 and (last or trick_pts + best_same_pts >= 2):
		return best_same

	# 2) Find cheapest winning trump (penalizing early Asso/Tre of trumps on small pots).
	var cheap_trump: int = -1
	var cheap_trump_cost: float = INF
	for i in range(cnt):
		var c: int = hand[i]
		if Cards.SUIT_OF[c] == ts and Cards.beats(c, best_c, ts):
			var cost: float = Cards.STR[c] + Cards.PTS[c] * 0.5
			var r: int = Cards.RANK_OF[c]
			if (r == 1 or r == 3) and trick_pts < 10 and not late_game:
				cost += 30.0
			if cost < cheap_trump_cost:
				cheap_trump = i
				cheap_trump_cost = cost

	# 3) Decide whether spending cheap_trump beats conceding with discard.
	var discard_pts: int = Cards.PTS[hand[discard]]
	if cheap_trump != -1:
		var tc: int = hand[cheap_trump]
		var big_trump: bool = Cards.RANK_OF[tc] == 1 or Cards.RANK_OF[tc] == 3
		# In 4th seat, taking is guaranteed: spend any trump to clinch 61 or block 61.
		if last:
			var my_team: int = TEAM[p]
			var my_score: int = g.scores[my_team]
			var opp_score: int = g.scores[3 - my_team]
			if my_score < 61 and my_score + trick_pts + Cards.PTS[tc] >= 61:
				return cheap_trump
			if my_score < 61 and opp_score < 61 and opp_score + trick_pts + discard_pts >= 61:
				return cheap_trump
		if trick_pts >= 10:
			return cheap_trump
		if trick_pts >= 3 and (not big_trump or late_game):
			return cheap_trump
		if last and discard_pts >= 4 and not big_trump:
			return cheap_trump
		if Cards.SUIT_OF[hand[discard]] == ts and not big_trump:
			return cheap_trump

	# If we skipped a 0-point same-suit overtake earlier, take it now rather than dump.
	if best_same != -1:
		return best_same
	return discard


## Beginner 4-player opponent: uses medium() 35% of the time, otherwise random.
static func easy(g: GameState, p: int, rng: RandomNumberGenerator) -> int:
	if rng.randf() < 0.35:
		return medium(g, p)
	return rng.randi_range(0, g.hands[p].size() - 1)


## Thread-safe in-place make/unmake alpha-beta solver for 4-player empty-deck endgames.
## Seats 1 & 3 cooperate (same maximizing/minimizing side) against seats 2 & 4.
## Note: unlike 1v1, empty-deck 2v2 still has hidden cards across 3 other hands, so
## this solver is called per sampled world (double-dummy) inside sample_choice().
class Solver4 extends RefCounted:
	var sh: Array[PackedInt32Array] = [] # sh[1..4]: each seat's active hand
	var sn := PackedInt32Array([0, 0, 0, 0, 0]) # current hand sizes per seat
	var tc := PackedInt32Array() # cards played along the search path, indexed by ply
	var tp := PackedInt32Array() # seat that played tc[ply]
	var ts: int = 1              # trump suit
	var steam: int = 1           # maximizing team (1 or 2)

	func _init() -> void:
		sh.resize(5)
		for p in range(5):
			var arr := PackedInt32Array()
			arr.resize(4)
			sh[p] = arr
		tc.resize(16)
		tp.resize(16)

	## Loads an empty-deck GameState into solver buffers; returns current table size.
	func load_world(w: GameState, team: int) -> int:
		assert(w.deck.is_empty(), "solver needs an empty deck")
		for p in range(1, 5):
			var src: Array = w.hands[p]
			sn[p] = src.size()
			var dst: PackedInt32Array = sh[p]
			for i in range(sn[p]):
				dst[i] = src[i]
		ts = w.trump_suit
		steam = team
		var tn: int = w.table.size()
		for k in range(tn):
			tc[k] = w.table[k]["c"]
			tp[k] = w.table[k]["p"]
		return tn

	## Recursive team alpha-beta over the remaining <= 12 plies (3 tricks x 4 cards).
	## `tn` is how many cards are already on the current trick (0..3).
	func _search(turn: int, ply: int, tn: int, alpha: int, beta: int, out: PackedInt32Array = PackedInt32Array()) -> int:
		var hand: PackedInt32Array = sh[turn]
		var n: int = sn[turn]
		if n == 0:
			return 0
		var maximizing: bool = (TEAM[turn] == steam)
		var best: int = -1000 if maximizing else 1000
		var has_out: bool = out.size() > 0

		for i in range(n):
			# Make move: swap-remove card i and record it at tc[ply]/tp[ply].
			var c: int = hand[i]
			var last: int = hand[n - 1]
			hand[i] = last
			sn[turn] = n - 1
			tc[ply] = c
			tp[ply] = turn

			var v: int
			if tn < 3:
				# Trick still in progress: advance to next seat counter-clockwise.
				v = _search((turn % 4) + 1, ply + 1, tn + 1, alpha, beta)
			else:
				# 4th card completes the trick: evaluate winner & total points over tc[ply-3..ply].
				var s: int = ply - 3
				var bc: int = tc[s]
				var bw: int = tp[s]
				var pts: int = Cards.PTS[bc]
				for k in range(s + 1, ply + 1):
					var x: int = tc[k]
					pts += Cards.PTS[x]
					var sx: int = Cards.SUIT_OF[x]
					var sbc: int = Cards.SUIT_OF[bc]
					if sx == sbc:
						if Cards.STR[x] > Cards.STR[bc]:
							bc = x
							bw = tp[k]
					elif sx == ts:
						bc = x
						bw = tp[k]
				var gain: int = pts if TEAM[bw] == steam else -pts
				# Winner bw leads the next trick (tn = 0); shift alpha-beta window by gain.
				v = gain + _search(bw, ply + 1, 0, alpha - gain, beta - gain)

			# Unmake move.
			sn[turn] = n
			hand[n - 1] = last
			hand[i] = c

			# Keep alpha un-updated when collecting all root values: failing low on
			# non-best moves would return upper bounds and bias multi-world averages.
			if has_out:
				out[i] = v
			elif maximizing:
				if v > best:
					best = v
				if best > alpha:
					alpha = best
				if alpha >= beta:
					break
			else:
				if v < best:
					best = v
				if best < beta:
					beta = best
				if alpha >= beta:
					break
		return best

	## Exact final team point differential for `team` on an empty-deck world.
	func solve(w: GameState, team: int) -> int:
		var tn: int = load_world(w, team)
		return (w.scores[team] - w.scores[3 - team]) + _search(w.turn, tn, tn, -1000, 1000)

	## Exact final team point differential for every card in w.hands[w.turn].
	func solve_root(w: GameState) -> PackedInt32Array:
		var team: int = TEAM[w.turn]
		var tn: int = load_world(w, team)
		var out := PackedInt32Array()
		out.resize(w.hands[w.turn].size())
		_search(w.turn, tn, tn, -1000, 1000, out)
		var base: int = w.scores[team] - w.scores[3 - team]
		for i in range(out.size()):
			out[i] += base
		return out


## Convenience wrapper around Solver4.solve().
static func solve(w: GameState, team: int) -> int:
	var s := Solver4.new()
	return s.solve(w, team)


## Convenience wrapper around Solver4.solve_root().
static func solve_root(w: GameState) -> PackedInt32Array:
	var s := Solver4.new()
	return s.solve_root(w)


## Extracts logical hand constraints for seats other than `me` from public history and
## table talk so determinize() only generates deals consistent with what was announced:
##   - fixed:  { card_id -> seat } for unplayed announced trump Asso/Tre and the face-up
##             bottom trump_card after it has been drawn.
##   - counts: Array of { p, kind, P, D } for set-based claims ("trumps", "none", "carico"),
##             recording the cards P played and draws D taken by seat p since the claim.
static func constraints(g: GameState, me: int) -> Dictionary:
	var ts: int = g.trump_suit
	var played_mask := PackedByteArray()
	played_mask.resize(41)
	for c in g.played:
		played_mask[c] = 1
	var fixed: Dictionary = {}
	var counts: Array = []
	# Once the deck empties, everyone saw which seat picked up the face-up trump_card.
	if g.deck.is_empty() and played_mask[g.trump_card] == 0:
		for e in g.history:
			if e["t"] == "d" and e["c"] == g.trump_card and e["p"] != me:
				fixed[e["c"]] = e["p"]
	# Translate every public talk claim by another seat into a hard constraint.
	for t in g.talk:
		var tp: int = t["p"]
		if tp != me:
			var kind: String = t["kind"]
			if kind == "ace" or kind == "three":
				var card: int = Cards.id(ts, 1 if kind == "ace" else 3)
				if played_mask[card] == 0:
					fixed[card] = tp
			elif Talk.CLAIM.has(kind):
				var p_cards: Array[int] = []
				var d_cnt: int = 0
				for k in range(t["h"], g.history.size()):
					var e: Dictionary = g.history[k]
					if e["p"] == tp:
						if e["t"] == "p":
							p_cards.append(e["c"])
						else:
							d_cnt += 1
				counts.append({ "p": tp, "kind": kind, "P": p_cards, "D": d_cnt })
	return { "fixed": fixed, "counts": counts }


## Counts how many cards in `list` belong to trump suit `ts`.
static func _count_trumps(list: Array, ts: int) -> int:
	var cnt: int = 0
	for c in list:
		if Cards.SUIT_OF[c] == ts:
			cnt += 1
	return cnt


## Counts how many plain carichi (non-trump Asso/Tre) are in `list`.
static func _count_carichi(list: Array, ts: int) -> int:
	var cnt: int = 0
	for c in list:
		if Talk.is_carico(c, ts):
			cnt += 1
	return cnt


## Verifies whether a sampled world satisfies all count-based table-talk claims:
##   - "trumps"/"carico": at least 1 matching card must still be in hand or played since claim.
##   - "none":            trumps in hand + trumps played since claim cannot exceed draws D
##                        taken since claim (since the seat held 0 trumps when speaking).
static func _consistent(w: GameState, cons: Dictionary) -> bool:
	var ts: int = w.trump_suit
	for k in cons["counts"]:
		var h: Array = w.hands[k["p"]]
		var kind: String = k["kind"]
		if kind == "trumps":
			if _count_trumps(h, ts) + _count_trumps(k["P"], ts) < 1:
				return false
		elif kind == "none":
			if _count_trumps(h, ts) + _count_trumps(k["P"], ts) > k["D"]:
				return false
		elif kind == "carico":
			if _count_carichi(h, ts) + _count_carichi(k["P"], ts) < 1:
				return false
	return true


## Samples one random 4-player world consistent with seat me's view and public talk.
## Fixed cards (known trump Asso/Tre or drawn trump_card) are placed directly into their
## owner's hand; remaining unseen cards are shuffled into the other slots and checked
## against count-based talk constraints (rejection sampling, up to 40 retries).
static func determinize(g: GameState, me: int, rng: RandomNumberGenerator, cons: Dictionary = {}) -> GameState:
	if cons.is_empty():
		cons = constraints(g, me)
	var known := PackedByteArray()
	known.resize(41)
	for c in g.hands[me]:
		known[c] = 1
	for c in g.played:
		known[c] = 1
	var deck_n: int = g.deck.size()
	if deck_n > 0:
		known[g.trump_card] = 1

	# Reserve cards whose exact holder is publicly known.
	var fixed_by: Array = [[], [], [], [], []]
	for i in range(1, 5):
		fixed_by[i] = []
	for c in cons["fixed"].keys():
		var s: int = cons["fixed"][c]
		if known[c] == 0:
			known[c] = 1
			fixed_by[s].append(c)

	var pool: Array[int] = []
	for c in range(1, 41):
		if known[c] == 0:
			pool.append(c)

	# Rejection-sample until all count-based talk claims hold (cap retries for safety).
	var w: GameState = null
	for _try in range(40):
		Cards.shuffle(pool, rng)
		w = g.clone(false)
		var k: int = 0
		for s in range(1, 5):
			if s != me:
				var h: Array = w.hands[s]
				var fx: Array = fixed_by[s]
				for i in range(h.size()):
					if i < fx.size():
						h[i] = fx[i]
					else:
						h[i] = pool[k]
						k += 1
		if deck_n > 0:
			w.deck[0] = g.trump_card
			for i in range(1, deck_n):
				w.deck[i] = pool[k]
				k += 1
		assert(k == pool.size(), "determinization mismatch")
		if _consistent(w, cons):
			return w
	return w


## Rolls out a determinized 4-player world with medium() until the deck empties, then
## solves the last 3 tricks exactly via Solver4. Returns team point differential.
static func _playout(w: GameState, team: int, solver: Solver4) -> int:
	while true:
		if w.is_over():
			return w.scores[team] - w.scores[3 - team]
		if w.deck.is_empty():
			return solver.solve(w, team)
		var p: int = w.turn
		w.play(p, medium(w, p))
		if w.table.size() == 4:
			w.resolve()
			w.draw_phase()
	return 0


## Shared Monte Carlo sampling engine for 4-player Hard (fixed samples) and Insane
## (time-budgeted). Uses 61-point win utility once the deck empties (exact Solver4
## outcomes per sampled world) and raw team point margin during heuristic rollouts.
static func sample_choice(g: GameState, p: int, rng: RandomNumberGenerator, opts: Dictionary) -> Dictionary:
	var hand: Array = g.hands[p]
	var cnt: int = hand.size()
	if cnt <= 1:
		return { "choice": 0, "samples": 0 }

	var team: int = TEAM[p]
	var cons: Dictionary = constraints(g, p)
	var totals := PackedFloat64Array()
	totals.resize(cnt)
	var solver := Solver4.new()

	var max_samples: int = opts.get("samples", opts.get("max_samples", 9999999))
	var budget: float = opts.get("budget", -1.0)
	var min_samples: int = opts.get("min_samples", 24)
	var start_usec: int = Time.get_ticks_usec()
	var samples: int = 0

	while true:
		var world: GameState = determinize(g, p, rng, cons)
		if g.deck.is_empty():
			# Deck empty: remaining 9 unseen cards are split across 3 seats; solve each
			# sampled deal with Solver4 and aggregate via 61-point win utility.
			var vals: PackedInt32Array = solver.solve_root(world)
			for i in range(cnt):
				totals[i] += _win_utility(vals[i])
		else:
			# Mid-game: evaluate every legal card on the same sampled world.
			for i in range(cnt):
				var w: GameState = world.clone(false)
				# Keep public table talk read-only during rollouts so medium() respects
				# announced trumps in _threats() and active partner requests.
				w.talk = g.talk
				w.play(p, i)
				if w.table.size() == 4:
					w.resolve()
					w.draw_phase()
				totals[i] += float(_playout(w, team, solver))
		samples += 1
		if samples >= max_samples:
			break
		if budget > 0.0:
			var elapsed: float = float(Time.get_ticks_usec() - start_usec) / 1_000_000.0
			if elapsed >= budget and samples >= min_samples:
				break

	var best: float = -INF
	var bi: int = 0
	for i in range(cnt):
		if totals[i] > best:
			best = totals[i]
			bi = i
	return { "choice": bi, "samples": samples }


## Public entry point: selects a 0-based card index for seat p at the given difficulty.
## Honors explicit partner "load"/"low" requests when safe before falling back to search.
static func choose(g: GameState, p: int, level: String, rng: RandomNumberGenerator = null, budget_override: float = -1.0) -> int:
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()
	var hand: Array = g.hands[p]
	if hand.size() <= 1:
		return 0
	if level != "easy" and not g.table.is_empty():
		var req: String = partner_request(g, p)
		if req == "low":
			# Respect partner's low call unless opponents already dropped a big trick
			# (carico / 10+ pts), in which case hard/insane should evaluate winning it.
			var opp_big: bool = TEAM[g.trick_winner()] != TEAM[p] and g.trick_points() >= 10
			if not opp_big or level == "medium":
				return _discard_idx(hand, g.trump_suit)
		if req == "load" and TEAM[g.trick_winner()] == TEAM[p]:
			return _load_idx(hand, g.trump_suit)
	if level == "easy":
		return easy(g, p, rng)
	if level == "medium":
		return medium(g, p)
	if level == "insane":
		var b: float = budget_override if budget_override > 0.0 else INSANE_BUDGET
		return sample_choice(g, p, rng, { "budget": b, "min_samples": 24 })["choice"]
	return sample_choice(g, p, rng, { "samples": HARD_SAMPLES })["choice"]


## Returns true if seat p already made a talk statement of `kind` within `tricks` tricks.
static func _said_recently(g: GameState, p: int, kind: String, tricks: int) -> bool:
	for k in range(g.talk.size() - 1, -1, -1):
		var t: Dictionary = g.talk[k]
		if g.trick_no - t["trick"] >= tricks:
			return false
		if t["p"] == p and t["kind"] == kind:
			return true
	return false


## Decides what (if anything) seat p says before playing card index `idx`.
## Only makes hand claims ("ace", "three", "trumps", "none", "carico") that remain
## true for the cards KEPT after playing `idx`, so announcements never go stale
## immediately on the same turn.
static func speak(g: GameState, p: int, idx: int, level: String, rng: RandomNumberGenerator = null) -> String:
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()
	if g.spoke_this_trick(p):
		return ""
	var hand: Array = g.hands[p]
	var c: int = hand[idx]
	var ts: int = g.trump_suit
	var n_tab: int = g.table.size()

	# Cards that will remain in hand after playing idx.
	var kept: Array = []
	for k in range(hand.size()):
		if k != idx:
			kept.append(hand[k])

	var claimable := func(kind: String) -> bool:
		if not Talk.allowed(g, p, kind):
			return false
		if Talk.CLAIM.has(kind) and not Talk.is_true(kind, kept, ts):
			return false
		return true

	# Easy bots occasionally blurt out a random true claim.
	if level == "easy":
		if rng.randf() < 0.2:
			var opts: Array[String] = []
			for k in Talk.KINDS:
				if Talk.CLAIM.has(k) and claimable.call(k):
					opts.append(k)
			if not opts.is_empty():
				return opts[rng.randi_range(0, opts.size() - 1)]
		return ""

	# Tactical trick requests when acting 1st or 2nd: ask partner to load if our
	# card is guaranteed to hold, or play low when leading a 0-point liscio.
	if n_tab <= 1 and not hand.is_empty():
		var wins_now: bool = (n_tab == 0) or Cards.beats(c, g.trick_winner_card(), ts)
		if wins_now and holds(c, g, p):
			return "load"
		if n_tab == 0 and Cards.PTS[c] == 0 and rng.randf() < 0.35:
			return "low"

	# High-value hand info: announce holding Asso or Tre of trumps while cards remain.
	for k in ["ace", "three"]:
		if not g.deck.is_empty() and claimable.call(k):
			return k

	# Occasional general hand info ("trumps", "none", "carico"), throttled to avoid spam.
	if not g.deck.is_empty() and rng.randf() < 0.2:
		var opts: Array[String] = []
		for k in ["trumps", "none", "carico"]:
			if claimable.call(k) and not _said_recently(g, p, k, 4):
				opts.append(k)
		if not opts.is_empty():
			return opts[rng.randi_range(0, opts.size() - 1)]
	return ""
