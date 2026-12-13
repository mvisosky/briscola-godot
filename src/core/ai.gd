class_name BriscolaAI
extends RefCounted
## Computer opponents for 1 vs 1: easy, medium, hard, and insane.
## Returns 0-based index in seat p's hand.

const LEVELS: Array[String] = ["easy", "medium", "hard", "insane"]
const LABELS: Dictionary = {
	"easy": "Easy",
	"medium": "Medium",
	"hard": "Hard",
	"insane": "Insane",
}
const HARD_SAMPLES: int = 120


static func default_insane_opts() -> Dictionary:
	return {
		"budget": 1.0,
		"exact_deck": 6,
		"policy": "smart",
		"infer": true,
		"eps": 0.6,
		"max_samples": 9999999,
		"min_samples": 24,
	}


static func _is_trump(c: int, ts: int) -> bool:
	return Cards.SUIT_OF[c] == ts


static func _discard_cost(c: int, ts: int) -> float:
	var v: float = Cards.PTS[c] * 3.0 + Cards.STR[c] * 0.25
	if Cards.SUIT_OF[c] == ts:
		v += 12.0 + Cards.STR[c]
	return v


static func _lead_cost(c: int, ts: int) -> float:
	var v: float = Cards.PTS[c] * 2.5 + Cards.STR[c] * 0.3
	if Cards.SUIT_OF[c] == ts:
		v += 14.0 + Cards.STR[c] * 1.5
	elif Cards.RANK_OF[c] == 1 or Cards.RANK_OF[c] == 3:
		v += 6.0
	return v


static func medium(g: GameState, p: int) -> int:
	var hand: Array = g.hands[p]
	var cnt: int = hand.size()
	if cnt <= 1:
		return 0
	var ts: int = g.trump_suit
	if g.table.is_empty():
		var best_v: float = INF
		var bi: int = 0
		for i in range(cnt):
			var v: float = _lead_cost(hand[i], ts)
			if v < best_v:
				best_v = v
				bi = i
		return bi

	var led: int = g.table[0]["c"]
	var led_suit: int = Cards.SUIT_OF[led]
	var trick_pts: int = Cards.PTS[led]
	var late_game: bool = g.deck.size() <= 4

	# 1) Win with a non-trump card of the led suit, taking maximum points.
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

	# 2) Cheapest trump that wins.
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

	# 3) Discard fallback.
	var discard: int = 0
	var best_disc: float = INF
	for i in range(cnt):
		var v: float = _discard_cost(hand[i], ts)
		if v < best_disc:
			best_disc = v
			discard = i
	var discard_pts: int = Cards.PTS[hand[discard]]

	if cheap_trump != -1:
		var tc: int = hand[cheap_trump]
		var big_trump: bool = Cards.RANK_OF[tc] == 1 or Cards.RANK_OF[tc] == 3
		if trick_pts >= 10:
			return cheap_trump
		if trick_pts >= 3 and (not big_trump or late_game):
			return cheap_trump
		if discard_pts >= 4 and not big_trump:
			return cheap_trump
		if Cards.SUIT_OF[hand[discard]] == ts and not big_trump:
			return cheap_trump
	return discard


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

	var pool: Array[int] = []
	for c in range(1, 41):
		if known[c] == 0:
			pool.append(c)
	Cards.shuffle(pool, rng)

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


static func hard(g: GameState, p: int, rng: RandomNumberGenerator) -> int:
	var hand: Array = g.hands[p]
	var cnt: int = hand.size()
	if cnt <= 1:
		return 0
	var solver := Solver2.new()
	if g.deck.is_empty():
		var vals: PackedInt32Array = solver.solve_root(g, p)
		var bi0: int = 0
		for i in range(1, vals.size()):
			if vals[i] > vals[bi0]:
				bi0 = i
		return bi0
	var totals := PackedFloat64Array()
	totals.resize(cnt)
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
class Solver2 extends RefCounted:
	var h1 := PackedInt32Array()
	var h2 := PackedInt32Array()
	var n1: int = 0
	var n2: int = 0
	var sd := PackedInt32Array()
	var dn: int = 0
	var ts: int = 1
	var sme: int = 1

	func _init() -> void:
		h1.resize(4)
		h2.resize(4)
		sd.resize(40)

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

	func _search(turn: int, lead: int, lead_p: int, alpha: int, beta: int, out: PackedInt32Array = PackedInt32Array()) -> int:
		var hand: PackedInt32Array = h1 if turn == 1 else h2
		var n: int = n1 if turn == 1 else n2
		if n == 0:
			return 0
		var maximizing: bool = (turn == sme)
		var best: int = -1000 if maximizing else 1000
		var has_out: bool = out.size() > 0

		for i in range(n):
			var c: int = hand[i]
			var last: int = hand[n - 1]
			hand[i] = last
			if turn == 1:
				n1 = n - 1
			else:
				n2 = n - 1

			var v: int
			if lead == 0:
				v = _search(3 - turn, c, turn, alpha, beta)
			else:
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
					v = gain + _search(w, 0, 0, alpha - gain, beta - gain)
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

			# Unmake
			if turn == 1:
				n1 = n
			else:
				n2 = n
			hand[n - 1] = last
			hand[i] = c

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

	func solve(w: GameState, me: int) -> int:
		var lp: Vector2i = load_world(w, me)
		return (w.scores[me] - w.scores[3 - me]) + _search(w.turn, lp.x, lp.y, -1000, 1000)

	func solve_root(w: GameState, me: int) -> PackedInt32Array:
		var lp: Vector2i = load_world(w, me)
		var out := PackedInt32Array()
		out.resize(w.hands[w.turn].size())
		_search(w.turn, lp.x, lp.y, -1000, 1000, out)
		var base: int = w.scores[me] - w.scores[3 - me]
		for i in range(out.size()):
			out[i] += base
		return out


static func solve(w: GameState, me: int) -> int:
	var s := Solver2.new()
	return s.solve(w, me)


static func solve_root(w: GameState, me: int) -> PackedInt32Array:
	var s := Solver2.new()
	return s.solve_root(w, me)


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
				var idx: int = -1
				if e["c"] != 0:
					idx = hand.find(e["c"])
				if not hand.is_empty():
					if idx == -1:
						idx = rng.randi_range(0, hand.size() - 1)
					hand.remove_at(idx)
			else:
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
					if expected == e["c"]:
						w *= (1.0 - eps)
					else:
						w *= (eps / float(cnt - 1))
	return w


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


static func insane(g: GameState, p: int, rng: RandomNumberGenerator, opts: Dictionary = {}) -> Dictionary:
	var cfg: Dictionary = default_insane_opts()
	for k in opts.keys():
		cfg[k] = opts[k]

	var hand: Array = g.hands[p]
	var cnt: int = hand.size()
	if cnt <= 1:
		return { "choice": 0, "samples": 0 }

	var solver := Solver2.new()
	if g.deck.is_empty():
		var vals: PackedInt32Array = solver.solve_root(g, p)
		var bi: int = 0
		for i in range(1, vals.size()):
			if vals[i] > vals[bi]:
				bi = i
		return { "choice": bi, "samples": 1 }

	var totals := PackedFloat64Array()
	totals.resize(cnt)
	var use_smart: bool = cfg["policy"] == "smart"
	var use_infer: bool = cfg["infer"]
	var eps: float = cfg["eps"]
	var exact_deck: int = cfg["exact_deck"]
	var budget: float = cfg["budget"]
	var max_samples: int = cfg["max_samples"]
	var min_samples: int = cfg["min_samples"]

	var start_usec: int = Time.get_ticks_usec()
	var samples: int = 0
	while true:
		var world: GameState = determinize(g, p, rng)
		var weight: float = 1.0
		if use_infer:
			weight = _likelihood(g.history, 3 - p, world.hands[3 - p], g.trump_suit, eps, rng)
		if weight > 0.0:
			if g.deck.size() <= exact_deck:
				var vals: PackedInt32Array = solver.solve_root(world, p)
				for i in range(cnt):
					totals[i] += weight * float(vals[i])
			else:
				for i in range(cnt):
					var w: GameState = world.clone(false)
					w.play(p, i)
					if w.table.size() == 2:
						w.resolve()
						w.draw_phase()
					totals[i] += weight * float(_playout_value(w, p, exact_deck, use_smart, solver))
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
