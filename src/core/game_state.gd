class_name GameState
extends RefCounted
## Pure Briscola rules engine for 2 players, or 4 players in two partnerships.
## Seats are 1..n in playing order (counter-clockwise).
## With 4 players, seats 1 & 3 are team 1 and seats 2 & 4 are team 2.

var n: int = 2
var deck: Array[int] = []
var hands: Array = []       # 1-indexed by seat: hands[1..n] -> Array[int]
var table: Array = []       # Array of { "p": int, "c": int }
var captured: Array = []    # 1-indexed by team: captured[1..2] -> Array[int]
var scores: PackedInt32Array = PackedInt32Array([0, 0, 0]) # scores[1..2]
var played: Array[int] = []
var dealer: int = 2
var trump_card: int = 0
var trump_suit: int = 1
var leader: int = 1
var turn: int = 1           # 0 when trick is complete and waiting for resolve()
var trick_no: int = 1
var history: Array = []     # public event log: { "t": "p"|"d", "p": int, "c": int, "deck_n": int, "lead": int }
var talk: Array = []        # public table talk: { "p": int, "kind": String, "h": int, "trick": int }
var keep_history_flag: bool = true


static func team_of(p: int) -> int:
	return ((p - 1) % 2) + 1


static func create(seed_val: int = 0, p_dealer: int = 0, p_n: int = 2) -> GameState:
	var g := GameState.new()
	g.setup(seed_val, p_dealer, p_n)
	return g


func setup(seed_val: int = 0, p_dealer: int = 0, p_n: int = 2) -> void:
	n = 4 if p_n == 4 else 2
	var rng := RandomNumberGenerator.new()
	if seed_val != 0:
		rng.seed = seed_val
	else:
		rng.randomize()

	deck = Cards.new_deck()
	Cards.shuffle(deck, rng)

	hands = [[]]
	for p in range(1, n + 1):
		var h: Array[int] = []
		hands.append(h)

	table = []
	var cap1: Array[int] = []
	var cap2: Array[int] = []
	captured = [[], cap1, cap2]
	scores = PackedInt32Array([0, 0, 0])
	played = []
	dealer = p_dealer if p_dealer >= 1 and p_dealer <= n else n
	var first: int = (dealer % n) + 1

	# Deal 3 cards each, one at a time, starting after the dealer; draw from end of deck.
	for _k in range(3):
		for offset in range(n):
			var seat: int = ((first - 1 + offset) % n) + 1
			hands[seat].append(deck.pop_back())

	# Turn up the trump card and place it at the bottom of the pile (index 0, drawn last).
	trump_card = deck.pop_back()
	deck.insert(0, trump_card)
	trump_suit = Cards.suit(trump_card)
	leader = first
	turn = first
	trick_no = 1
	history = []
	talk = []
	keep_history_flag = true


func team(p: int) -> int:
	return team_of(p)


func clone(keep_history: bool = false) -> GameState:
	var g := GameState.new()
	g.n = n
	g.deck = deck.duplicate()
	g.hands = [[]]
	for p in range(1, n + 1):
		var h: Array[int] = []
		h.assign(hands[p])
		g.hands.append(h)
	g.table = []
	for e in table:
		g.table.append({ "p": e["p"], "c": e["c"] })
	var c1: Array[int] = []
	c1.assign(captured[1])
	var c2: Array[int] = []
	c2.assign(captured[2])
	g.captured = [[], c1, c2]
	g.scores = scores.duplicate()
	g.played = played.duplicate()
	g.dealer = dealer
	g.trump_card = trump_card
	g.trump_suit = trump_suit
	g.leader = leader
	g.turn = turn
	g.trick_no = trick_no
	g.keep_history_flag = keep_history
	if keep_history:
		g.history = history.duplicate(true)
		g.talk = talk.duplicate(true)
	else:
		g.history = []
		g.talk = []
	return g


func next_seat(p: int) -> int:
	return (p % n) + 1


func legal_moves(p: int) -> Array[int]:
	var m: Array[int] = []
	var cnt: int = hands[p].size()
	m.resize(cnt)
	for i in range(cnt):
		m[i] = i
	return m


## Play card at 0-based hand index i for seat p. Returns card id.
func play(p: int, i: int) -> int:
	assert(turn == p, "not this player's turn")
	var hand: Array = hands[p]
	assert(i >= 0 and i < hand.size(), "bad card index")
	var c: int = hand[i]
	hand.remove_at(i)
	if keep_history_flag:
		var lead_c: int = table[0]["c"] if table.size() > 0 else 0
		history.append({ "t": "p", "p": p, "c": c, "deck_n": deck.size(), "lead": lead_c })
	table.append({ "p": p, "c": c })
	played.append(c)
	if table.size() < n:
		turn = (p % n) + 1
	else:
		turn = 0
	return c


## Seat currently winning the trick on the table.
func trick_winner() -> int:
	var best: Dictionary = table[0]
	for idx in range(1, table.size()):
		var e: Dictionary = table[idx]
		if Cards.beats(e["c"], best["c"], trump_suit):
			best = e
	return best["p"]


## Card currently winning the trick on the table.
func trick_winner_card() -> int:
	var best: Dictionary = table[0]
	for idx in range(1, table.size()):
		var e: Dictionary = table[idx]
		if Cards.beats(e["c"], best["c"], trump_suit):
			best = e
	return best["c"]


func trick_points() -> int:
	var s: int = 0
	for e in table:
		s += Cards.points(e["c"])
	return s


## Resolve a complete trick. Returns { "winner": int, "points": int }.
func resolve() -> Dictionary:
	assert(table.size() == n, "trick not complete")
	var w: int = trick_winner()
	var pts: int = trick_points()
	var t: int = team_of(w)
	var cap: Array = captured[t]
	for e in table:
		cap.append(e["c"])
	scores[t] += pts
	table.clear()
	leader = w
	turn = w
	trick_no += 1
	return { "winner": w, "points": pts }


## After a trick: the winner draws first, then others in playing order.
## Returns Array of { "p": int, "c": int }.
func draw_phase() -> Array:
	var draws: Array = []
	if deck.is_empty():
		return draws
	var w: int = leader
	for k in range(n):
		var p: int = ((w - 1 + k) % n) + 1
		var c: int = deck.pop_back()
		hands[p].append(c)
		if keep_history_flag:
			var pub_c: int = c if c == trump_card else 0
			history.append({ "t": "d", "p": p, "c": pub_c })
		draws.append({ "p": p, "c": c })
	return draws


func say(p: int, kind: String) -> void:
	talk.append({ "p": p, "kind": kind, "h": history.size(), "trick": trick_no })


func spoke_this_trick(p: int) -> bool:
	for k in range(talk.size() - 1, -1, -1):
		var t: Dictionary = talk[k]
		if t["trick"] != trick_no:
			return false
		if t["p"] == p:
			return true
	return false


func is_over() -> bool:
	if not table.is_empty():
		return false
	for p in range(1, n + 1):
		if not hands[p].is_empty():
			return false
	return true


## Returns 1 or 2 for the winning team, 0 for a draw.
func result() -> int:
	if scores[1] > 60:
		return 1
	if scores[2] > 60:
		return 2
	return 0
