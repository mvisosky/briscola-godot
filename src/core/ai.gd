class_name BriscolaAI
extends RefCounted
## Computer opponents for 1 vs 1 Briscola: easy, medium, hard, and insane.
## Every decision function returns a 0-based index into seat p's hand.
##
## Difficulty progression:
##   - easy:   Mostly random, occasionally grabs a free 10+ point card.
##   - medium: Rule-based heuristic (lead cheap, win same-suit, spend cheap trumps,
##             and defend/clinch the 61-point winning threshold).
##   - hard:   Monte Carlo determinization (120 random worlds) with medium() rollouts
##             and exact alpha-beta minimax once the draw pile empties.
##   - insane: Time-budgeted determinization (~1.0s/move) with fast mid-game rollouts,
##             double-dummy endgame search for the last 6 tricks, exact enumeration of
##             all 3-4 worlds on the penultimate trick, and 61-point win utility late.

const LEVELS: Array[String] = ["easy", "medium", "hard", "insane"]
const LABELS: Dictionary = {
	"easy": "Easy",
	"medium": "Medium",
	"hard": "Hard",
	"insane": "Insane",
}


static func label(level: String) -> String:
	return Locales.t("DIFF_" + level.to_upper())
## Fixed number of random opponent/deck deals simulated per move on Hard.
const HARD_SAMPLES: int = 120


## Default tuning knobs for insane().
##   budget:        Target wall-clock seconds per move before stopping.
##   exact_deck:    Switch root moves to Solver2.solve_root() when deck.size() <= this.
##   rollout_exact: Switch mid-game rollouts to Solver2.solve() when deck.size() <= this
##                  (0 keeps rollouts fast so the budget buys ~5x more worlds/sec).
##   policy:        Rollout heuristic ("medium" or "smart").
##   infer:         Optional Bayesian history weighting via _likelihood() (off by default;
##                  noisy backward draw reconstruction hurts effective sample size).
##   eps:           Exploration noise rate for _likelihood() when infer is enabled.
##   max_samples:   Hard upper cap on sampled worlds (used by fixed-sample tests).
##   min_samples:   Minimum worlds before honoring the time budget.
static func default_insane_opts() -> Dictionary:
	return {
		"budget": 1.0,
		"exact_deck": 6,
		"rollout_exact": 0,
		"policy": "medium",
		"infer": false,
		"eps": 0.6,
		"max_samples": 9999999,
		"min_samples": 24,
	}


## Win-threshold utility for endgame world averaging (61+ wins, 60 draws).
## Keeps a small margin tie-breaker so all-win or all-loss worlds prefer safer lines.
static func _win_utility(diff: int) -> float:
	if diff > 0:
		return 1000.0 + float(diff) * 0.01
	if diff < 0:
		return -1000.0 + float(diff) * 0.01
	return 0.0


## Returns true if card c belongs to trump suit ts.
static func _is_trump(c: int, ts: int) -> bool:
	return Cards.SUIT_OF[c] == ts


## Heuristic penalty for throwing away card c onto a trick we expect to lose.
## Lower is better to discard: 0-point plain cards (lisci) are cheapest, trumps
## and high-point cards (Asso/Tre) are heavily protected.
static func _discard_cost(c: int, ts: int) -> float:
	var v: float = Cards.PTS[c] * 3.0 + Cards.STR[c] * 0.25
	if Cards.SUIT_OF[c] == ts:
		v += 12.0 + Cards.STR[c]
	return v


## Heuristic penalty for leading card c first onto an empty table.
## Lower is safer to lead: avoids exposing trumps or plain carichi (Asso/Tre)
## to capture by the second player.
static func _lead_cost(c: int, ts: int) -> float:
	var v: float = Cards.PTS[c] * 2.5 + Cards.STR[c] * 0.3
	if Cards.SUIT_OF[c] == ts:
		v += 14.0 + Cards.STR[c] * 1.5
	elif Cards.RANK_OF[c] == 1 or Cards.RANK_OF[c] == 3:
		v += 6.0
	return v


## Rule-based Medium player (also used as the fast rollout policy for Hard/Insane).
static func medium(g: GameState, p: int) -> int:
	var hand: Array = g.hands[p]
	var cnt: int = hand.size()
	if cnt <= 1:
		return 0
	var ts: int = g.trump_suit

	# Leading first: play the lowest-risk card (prefer lisci over point cards/trumps).
	if g.table.is_empty():
		var best_v: float = INF
		var bi: int = 0
		for i in range(cnt):
			var v: float = _lead_cost(hand[i], ts)
			if v < best_v:
				best_v = v
				bi = i
		return bi

	# Responding second: we can see the opponent's led card and decide whether to take it.
	var led: int = g.table[0]["c"]
	var led_suit: int = Cards.SUIT_OF[led]
	var trick_pts: int = Cards.PTS[led]
	var late_game: bool = g.deck.size() <= 4

	# 1) Best free capture: win with a non-trump of the led suit, cashing max points
	#    (e.g. take a led 2 of Cups with your Asso of Cups for 11 safe points).
	var best_same: int = -1
	var best_same_pts: int = -1
	for i in range(cnt):
		var c: int = hand[i]
		if Cards.SUIT_OF[c] == led_suit and Cards.beats(c, led, ts) and Cards.SUIT_OF[c] != ts:
			if Cards.PTS[c] > best_same_pts:
				best_same = i
				best_same_pts = Cards.PTS[c]
	if best_same != -1:
		return best_same

	# 2) Find the cheapest trump that wins the trick, discouraging burning the
	#    Asso or Tre of trumps early on small tricks.
	var cheap_trump: int = -1
	var cheap_trump_cost: float = INF
	for i in range(cnt):
		var c: int = hand[i]
		if Cards.SUIT_OF[c] == ts and Cards.beats(c, led, ts):
			var cost: float = Cards.STR[c] + Cards.PTS[c] * 0.5
			var r: int = Cards.RANK_OF[c]
			if (r == 1 or r == 3) and trick_pts < 10 and not late_game:
				cost += 30.0
			if cost < cheap_trump_cost:
				cheap_trump = i
				cheap_trump_cost = cost

	# 3) Pick the least painful card to throw away if we decide to concede the trick.
	var discard: int = 0
	var best_disc: float = INF
	for i in range(cnt):
		var v: float = _discard_cost(hand[i], ts)
		if v < best_disc:
			best_disc = v
			discard = i
	var discard_pts: int = Cards.PTS[hand[discard]]

	# Decide whether spending cheap_trump is worth it over conceding with discard.
	if cheap_trump != -1:
		var tc: int = hand[cheap_trump]
		var big_trump: bool = Cards.RANK_OF[tc] == 1 or Cards.RANK_OF[tc] == 3
		var my_score: int = g.scores[p]
		var opp_score: int = g.scores[3 - p]
		# Clinch the game immediately if taking this trick crosses 61 points.
		if my_score < 61 and my_score + trick_pts + Cards.PTS[tc] >= 61:
			return cheap_trump
		# Stop the opponent from crossing 61 if conceding would hand them the win.
		if my_score < 61 and opp_score < 61 and opp_score + trick_pts + discard_pts >= 61:
			return cheap_trump
		# Always trump a carico (Asso = 11, Tre = 10).
		if trick_pts >= 10:
			return cheap_trump
		# Trump figure cards (Cavallo = 3, Re = 4) with a small trump, or any trump late.
		if trick_pts >= 3 and (not big_trump or late_game):
			return cheap_trump
		# If our cheapest discard would still bleed >= 4 pts or a trump, win instead.
		if discard_pts >= 4 and not big_trump:
			return cheap_trump
		if Cards.SUIT_OF[hand[discard]] == ts and not big_trump:
			return cheap_trump
	return discard


## Beginner opponent: plays randomly, except a 30% chance to capture a plain carico
## (Asso/Tre) when holding a beating non-trump card.
static func easy(g: GameState, p: int, rng: RandomNumberGenerator) -> int:
	var hand: Array = g.hands[p]
	var cnt: int = hand.size()
	if cnt <= 1:
		return 0
	if g.table.size() == 1 and rng.randf() < 0.3:
		var led: int = g.table[0]["c"]
		if Cards.PTS[led] >= 10:
			for i in range(cnt):
				var c: int = hand[i]
				if Cards.SUIT_OF[c] != g.trump_suit and Cards.beats(c, led, g.trump_suit):
					return i
	return rng.randi_range(0, cnt - 1)


## Reference clone-based minimax when everything is known. Returns [value, best_index].
static func minimax(g: GameState, me: int, alpha: float, beta: float) -> Array:
	if g.is_over():
		return [float(g.scores[me] - g.scores[3 - me]), 0]
	var p: int = g.turn
	var cnt: int = g.hands[p].size()
	var maximizing: bool = (p == me)
	var best: float = -INF if maximizing else INF
	var best_i: int = 0
	for i in range(cnt):
		var g2: GameState = g.clone(false)
		g2.play(p, i)
		if g2.table.size() == 2:
			g2.resolve()
			g2.draw_phase()
		var res: Array = minimax(g2, me, alpha, beta)
		var v: float = res[0]
		if maximizing:
			if v > best:
				best = v
				best_i = i
			if best > alpha:
				alpha = best
		else:
			if v < best:
				best = v
				best_i = i
			if best < beta:
				beta = best
		if alpha >= beta:
			break
	return [best, best_i]


## Simulates the remainder of a determinized world using medium() until the draw
## pile empties, then finishes the final 3 tricks with exact alpha-beta search.
## Returns final point differential (scores[me] - scores[opp]).
static func _rollout(g: GameState, me: int, solver: Solver2) -> int:
	while not g.is_over():
		if g.deck.is_empty() and g.table.is_empty():
			return solver.solve(g, me)
		var p: int = g.turn
		g.play(p, medium(g, p))
		if g.table.size() == 2:
			g.resolve()
			g.draw_phase()
	return g.scores[me] - g.scores[3 - me]


## Builds one random concrete world consistent with everything seat me can legally see:
## seat me's hand, all played cards (including any card on the table), and the face-up
## trump card at the bottom of the deck. All other unseen cards are shuffled uniformly
## into the opponent's hand and the face-down portion of the deck.
static func determinize(g: GameState, me: int, rng: RandomNumberGenerator) -> GameState:
	var opp: int = 3 - me
	var known: PackedByteArray = PackedByteArray()
	known.resize(41)
	for c in g.hands[me]:
		known[c] = 1
	for c in g.played:
		known[c] = 1
	var deck_n: int = g.deck.size()
	if deck_n > 0:
		known[g.trump_card] = 1

	# Collect every card whose location is hidden from seat me, then shuffle.
	var pool: Array[int] = []
	for c in range(1, 41):
		if known[c] == 0:
			pool.append(c)
	Cards.shuffle(pool, rng)

	# Deal the shuffled unseen cards into opponent's hand and deck[1..deck_n-1].
	# deck[0] stays pinned to the visible bottom trump_card (drawn last).
	var w: GameState = g.clone(false)
	var k: int = 0
	var opp_hand: Array = w.hands[opp]
	for i in range(opp_hand.size()):
		opp_hand[i] = pool[k]
		k += 1
	if deck_n > 0:
		w.deck[0] = g.trump_card
		for i in range(1, deck_n):
			w.deck[i] = pool[k]
			k += 1
	assert(k == pool.size(), "determinization mismatch")
	return w


## Hard opponent: evaluates every legal card across HARD_SAMPLES random worlds
## (common random numbers) using medium() rollouts + empty-deck exact endgame solve.
static func hard(g: GameState, p: int, rng: RandomNumberGenerator) -> int:
	var hand: Array = g.hands[p]
	var cnt: int = hand.size()
	if cnt <= 1:
		return 0
	var solver := Solver2.new()
	# Once the draw pile is empty in 1v1, the opponent's exact 3 cards are uniquely
	# known from public info—solve the remaining 3 tricks with exact minimax.
	if g.deck.is_empty():
		var vals: PackedInt32Array = solver.solve_root(g, p)
		var bi0: int = 0
		for i in range(1, vals.size()):
			if vals[i] > vals[bi0]:
				bi0 = i
		return bi0
	var totals := PackedFloat64Array()
	totals.resize(cnt)
	# Test all candidate cards against the same sampled world to reduce variance.
	for _s in range(HARD_SAMPLES):
		var world: GameState = determinize(g, p, rng)
		for i in range(cnt):
			var w: GameState = world.clone(false)
			w.play(p, i)
			if w.table.size() == 2:
				w.resolve()
				w.draw_phase()
			totals[i] += _rollout(w, p, solver)
	var best: float = -INF
	var bi: int = 0
	for i in range(cnt):
		if totals[i] > best:
			best = totals[i]
			bi = i
	return bi


## Thread-safe in-place make/unmake alpha-beta solver for 2-player endgames.
## Avoids allocating GameState objects inside the recursion by mutating compact
## hand/deck buffers (h1, h2, sd) and restoring them on unwind.
class Solver2 extends RefCounted:
	var h1 := PackedInt32Array() # seat 1's active hand in h1[0..n1-1]
	var h2 := PackedInt32Array() # seat 2's active hand in h2[0..n2-1]
	var n1: int = 0
	var n2: int = 0
	var sd := PackedInt32Array() # remaining draw pile; sd[dn-1] is drawn next
	var dn: int = 0
	var ts: int = 1              # trump suit
	var sme: int = 1             # maximizing seat

	func _init() -> void:
		h1.resize(4)
		h2.resize(4)
		sd.resize(40)

	## Copies a GameState into the flat solver buffers.
	## Returns Vector2i(led_card, led_seat) if one card is on the table, else (0, 0).
	func load_world(w: GameState, me: int) -> Vector2i:
		var s1: Array = w.hands[1]
		n1 = s1.size()
		for i in range(n1):
			h1[i] = s1[i]
		var s2: Array = w.hands[2]
		n2 = s2.size()
		for i in range(n2):
			h2[i] = s2[i]
		dn = w.deck.size()
		for i in range(dn):
			sd[i] = w.deck[i]
		ts = w.trump_suit
		sme = me
		if w.table.size() == 1:
			return Vector2i(w.table[0]["c"], w.table[0]["p"])
		return Vector2i(0, 0)

	## Recursive alpha-beta search returning the remaining point differential for sme
	## from this position onward. If `out` is non-empty (root call), fills out[i]
	## with the exact value of playing card index i.
	func _search(turn: int, lead: int, lead_p: int, alpha: int, beta: int, out: PackedInt32Array = PackedInt32Array()) -> int:
		var hand: PackedInt32Array = h1 if turn == 1 else h2
		var n: int = n1 if turn == 1 else n2
		if n == 0:
			return 0
		var maximizing: bool = (turn == sme)
		var best: int = -1000 if maximizing else 1000
		var has_out: bool = out.size() > 0

		for i in range(n):
			# Make move: swap-remove card i from active hand slice hand[0..n-1].
			var c: int = hand[i]
			var last: int = hand[n - 1]
			hand[i] = last
			if turn == 1:
				n1 = n - 1
			else:
				n2 = n - 1

			var v: int
			if lead == 0:
				# Leading a trick: pass to opponent with c on the table.
				v = _search(3 - turn, c, turn, alpha, beta)
			else:
				# Following a trick: resolve trick winner and points.
				var w: int
				var sc: int = Cards.SUIT_OF[c]
				var sl: int = Cards.SUIT_OF[lead]
				if sc == sl:
					w = turn if Cards.STR[c] > Cards.STR[lead] else lead_p
				elif sc == ts:
					w = turn
				else:
					w = lead_p
				var pts: int = Cards.PTS[c] + Cards.PTS[lead]
				var gain: int = pts if w == sme else -pts
				if dn > 0:
					# Draw phase: trick winner draws top card, loser draws next.
					var top_c: int = sd[dn - 1]
					var next_c: int = sd[dn - 2]
					dn -= 2
					if w == 1:
						h1[n1] = top_c
						n1 += 1
						h2[n2] = next_c
						n2 += 1
					else:
						h2[n2] = top_c
						n2 += 1
						h1[n1] = next_c
						n1 += 1
					# Shift alpha-beta window by `gain` so child returns future delta.
					v = gain + _search(w, 0, 0, alpha - gain, beta - gain)
					# Unmake draw phase.
					if w == 1:
						n1 -= 1
						n2 -= 1
					else:
						n2 -= 1
						n1 -= 1
					sd[dn] = next_c
					sd[dn + 1] = top_c
					dn += 2
				else:
					v = gain + _search(w, 0, 0, alpha - gain, beta - gain)

			# Unmake move: restore hand[n-1] (may have been overwritten by a draw) and hand[i].
			if turn == 1:
				n1 = n
			else:
				n2 = n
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

	## Exact final point differential (scores[me] - scores[opp]) under optimal play.
	func solve(w: GameState, me: int) -> int:
		var lp: Vector2i = load_world(w, me)
		return (w.scores[me] - w.scores[3 - me]) + _search(w.turn, lp.x, lp.y, -1000, 1000)

	## Exact final point differential for each legal card index in w.hands[w.turn].
	func solve_root(w: GameState, me: int) -> PackedInt32Array:
		var lp: Vector2i = load_world(w, me)
		var out := PackedInt32Array()
		out.resize(w.hands[w.turn].size())
		_search(w.turn, lp.x, lp.y, -1000, 1000, out)
		var base: int = w.scores[me] - w.scores[3 - me]
		for i in range(out.size()):
			out[i] += base
		return out


## Convenience wrapper around Solver2.solve().
static func solve(w: GameState, me: int) -> int:
	var s := Solver2.new()
	return s.solve(w, me)


## Convenience wrapper around Solver2.solve_root().
static func solve_root(w: GameState, me: int) -> PackedInt32Array:
	var s := Solver2.new()
	return s.solve_root(w, me)


## Card-counting lead variant of medium(): if zero unseen trumps remain outside
## seat p's hand, leads any unbeatable plain point card to cash it immediately.
## Following moves delegate directly to medium().
static func smart(g: GameState, p: int) -> int:
	var hand: Array = g.hands[p]
	var cnt: int = hand.size()
	if cnt <= 1:
		return 0
	if g.table.size() == 1:
		return medium(g, p)

	var ts: int = g.trump_suit
	var gone := PackedByteArray()
	gone.resize(41)
	for c in g.played:
		gone[c] = 1
	for c in hand:
		gone[c] = 1
	if not g.deck.is_empty():
		gone[g.trump_card] = 1

	var trumps_out: int = 0
	for r in range(1, 11):
		if gone[(ts - 1) * 10 + r] == 0:
			trumps_out += 1

	var best_v: float = INF
	var bi: int = 0
	for i in range(cnt):
		var c: int = hand[i]
		var v: float = _lead_cost(c, ts)
		var sc: int = Cards.SUIT_OF[c]
		if Cards.PTS[c] > 0 and sc != ts and trumps_out == 0:
			var unbeat: bool = true
			for r in range(1, 11):
				var x: int = (sc - 1) * 10 + r
				if gone[x] == 0 and Cards.STR[x] > Cards.STR[c]:
					unbeat = false
					break
			if unbeat:
				v = -float(Cards.PTS[c])
		if v < best_v:
			best_v = v
			bi = i
	return bi


## Optional importance weight for a sampled opponent hand given public play history.
## Walks backward through past draws/plays, reconstructing a candidate historical hand
## and scoring how well the opponent's actual plays matched medium() under eps noise.
static func _likelihood(history: Array, opp: int, opp_hand: Array, trump_suit: int, eps: float, rng: RandomNumberGenerator) -> float:
	if history.is_empty():
		return 1.0
	var hand: Array = opp_hand.duplicate()
	var w: float = 1.0
	var fake := GameState.new()
	fake.n = 2
	fake.trump_suit = trump_suit
	fake.hands = [[], [], []]
	fake.table = []
	fake.deck = []

	for k in range(history.size() - 1, -1, -1):
		var e: Dictionary = history[k]
		if e["p"] == opp:
			if e["t"] == "d":
				# Undo an unknown draw by removing a random card from the reconstructed hand.
				if not hand.is_empty():
					var idx: int = rng.randi_range(0, hand.size() - 1)
					hand.remove_at(idx)
			else:
				# Undo a play by putting the played card back, then test what medium() would pick.
				hand.append(e["c"])
				var cnt: int = hand.size()
				if cnt > 1:
					fake.hands[opp] = hand
					if e["lead"] != 0:
						fake.table = [{ "p": 3 - opp, "c": e["lead"] }]
					else:
						fake.table = []
					fake.deck.resize(e["deck_n"])
					var expected: int = hand[medium(fake, opp)]
					# Guard against weight inversion when cnt == 2 (requires eps < 0.5).
					var eff_eps: float = minf(eps, 0.45) if cnt == 2 else eps
					if expected == e["c"]:
						w *= (1.0 - eff_eps)
					else:
						w *= (eff_eps / float(cnt - 1))
	return w


## Advances a cloned world using medium()/smart() until deck.size() <= exact_deck,
## then hands off to Solver2 for exact completion. Returns final point differential.
static func _playout_value(w: GameState, me: int, exact_deck: int, use_smart: bool, solver: Solver2) -> int:
	while true:
		if w.is_over():
			return w.scores[me] - w.scores[3 - me]
		if w.deck.size() <= exact_deck:
			return solver.solve(w, me)
		var p: int = w.turn
		var idx: int = smart(w, p) if use_smart else medium(w, p)
		w.play(p, idx)
		if w.table.size() == 2:
			w.resolve()
			w.draw_phase()
	return 0


## Exact enumeration when deck.size() == 2: deck[0] is the visible trump_card,
## so only 3 or 4 distinct worlds exist (which unseen card sits at deck[1]).
static func _solve_penultimate_exact(g: GameState, p: int, solver: Solver2) -> Dictionary:
	var opp: int = 3 - p
	var cnt: int = g.hands[p].size()
	var known := PackedByteArray()
	known.resize(41)
	for c in g.hands[p]:
		known[c] = 1
	for c in g.played:
		known[c] = 1
	known[g.trump_card] = 1

	var pool: Array[int] = []
	for c in range(1, 41):
		if known[c] == 0:
			pool.append(c)
	assert(pool.size() == g.hands[opp].size() + 1, "penultimate pool mismatch")

	# Try each unseen card as the face-down draw card; the rest form opp's hand.
	var totals := PackedFloat64Array()
	totals.resize(cnt)
	for top_idx in range(pool.size()):
		var world: GameState = g.clone(false)
		world.deck[0] = g.trump_card
		world.deck[1] = pool[top_idx]
		var opp_hand: Array = world.hands[opp]
		var k: int = 0
		for j in range(pool.size()):
			if j != top_idx:
				opp_hand[k] = pool[j]
				k += 1
		var vals: PackedInt32Array = solver.solve_root(world, p)
		for i in range(cnt):
			totals[i] += _win_utility(vals[i])

	var best: float = -INF
	var bi: int = 0
	for i in range(cnt):
		if totals[i] > best:
			best = totals[i]
			bi = i
	return { "choice": bi, "samples": pool.size() }


## Insane opponent: adapts its algorithm by game phase and returns
## { "choice": card_index, "samples": worlds_evaluated }:
##   1) deck == 0:        Single exact alpha-beta solve (perfect information).
##   2) deck == 2:        Exact enumeration of all 3-4 possible unseen worlds (<1 ms).
##   3) deck <= 6:        Time-budgeted double-dummy alpha-beta with 61-point win utility.
##   4) deck > 6:         Time-budgeted fast rollouts (rollout_exact = 0) maximizing
##                        expected point margin across hundreds/thousands of deals.
static func insane(g: GameState, p: int, rng: RandomNumberGenerator, opts: Dictionary = {}) -> Dictionary:
	var cfg: Dictionary = default_insane_opts()
	for k in opts.keys():
		cfg[k] = opts[k]

	var hand: Array = g.hands[p]
	var cnt: int = hand.size()
	if cnt <= 1:
		return { "choice": 0, "samples": 0 }

	var solver := Solver2.new()
	# Phase 1: Empty deck -> perfect information, solve once exactly.
	if g.deck.is_empty():
		var vals: PackedInt32Array = solver.solve_root(g, p)
		var bi: int = 0
		for i in range(1, vals.size()):
			if vals[i] > vals[bi]:
				bi = i
		return { "choice": bi, "samples": 1 }

	var use_smart: bool = cfg["policy"] == "smart"
	var use_infer: bool = cfg["infer"]
	var eps: float = cfg["eps"]
	var exact_deck: int = cfg["exact_deck"]
	var rollout_exact: int = cfg["rollout_exact"]
	var budget: float = cfg["budget"]
	var max_samples: int = cfg["max_samples"]
	var min_samples: int = cfg["min_samples"]

	# Phase 2: Penultimate trick -> enumerate all 3 or 4 possible worlds exactly.
	if g.deck.size() == 2 and not use_infer:
		return _solve_penultimate_exact(g, p, solver)

	var totals := PackedFloat64Array()
	totals.resize(cnt)
	var use_endgame_solve: bool = g.deck.size() <= exact_deck

	# Phase 3 & 4: Sample random worlds until the time budget or sample cap is reached.
	var start_usec: int = Time.get_ticks_usec()
	var samples: int = 0
	while true:
		var world: GameState = determinize(g, p, rng)
		var weight: float = 1.0
		if use_infer:
			weight = _likelihood(g.history, 3 - p, world.hands[3 - p], g.trump_suit, eps, rng)
		if weight > 0.0:
			if use_endgame_solve:
				# Last 4-6 tricks: solve all root moves directly and score by 61-pt win utility.
				var vals: PackedInt32Array = solver.solve_root(world, p)
				for i in range(cnt):
					totals[i] += weight * _win_utility(vals[i])
			else:
				# Early/mid-game: roll out each candidate card on the same world using raw margin
				# (lower Monte Carlo variance than a step utility on noisy heuristic rollouts).
				for i in range(cnt):
					var w: GameState = world.clone(false)
					w.play(p, i)
					if w.table.size() == 2:
						w.resolve()
						w.draw_phase()
					totals[i] += weight * float(_playout_value(w, p, rollout_exact, use_smart, solver))
		samples += 1
		var elapsed: float = float(Time.get_ticks_usec() - start_usec) / 1_000_000.0
		if samples >= max_samples or (elapsed >= budget and samples >= min_samples):
			break

	var best: float = -INF
	var bi: int = 0
	for i in range(cnt):
		if totals[i] > best:
			best = totals[i]
			bi = i
	return { "choice": bi, "samples": samples }


## Public entry point: selects a 0-based card index for seat p at the given difficulty.
static func choose(g: GameState, p: int, level: String, rng: RandomNumberGenerator = null) -> int:
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()
	if level == "easy":
		return easy(g, p, rng)
	if level == "medium":
		return medium(g, p)
	if level == "insane":
		return insane(g, p, rng)["choice"]
	return hard(g, p, rng)
