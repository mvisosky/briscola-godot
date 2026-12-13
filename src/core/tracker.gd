class_name Tracker
extends RefCounted
## Card tracker: what a player can know about cards still to come.
## Status per card id (1..40): "played", "hand", or "out".

const RANKS: Array[int] = [1, 3, 10, 9, 8] # counting cards, strongest first


static func status(g: GameState, p: int) -> PackedStringArray:
	var st := PackedStringArray()
	st.resize(41)
	for c in range(1, 41):
		st[c] = "out"
	for c in g.played:
		st[c] = "played"
	for c in g.hands[p]:
		st[c] = "hand"
	return st


## Returns { "status": PackedStringArray, "points": int, "trumps": int, "low": PackedInt32Array }.
static func summary(g: GameState, p: int) -> Dictionary:
	var st: PackedStringArray = status(g, p)
	var pts: int = 0
	var trumps: int = 0
	var low := PackedInt32Array([0, 0, 0, 0, 0]) # 1..4 by suit
	for c in range(1, 41):
		if st[c] == "out":
			var v: int = Cards.PTS[c]
			pts += v
			if Cards.SUIT_OF[c] == g.trump_suit:
				trumps += 1
			if v == 0:
				low[Cards.SUIT_OF[c]] += 1
	return {
		"status": st,
		"points": pts,
		"trumps": trumps,
		"low": low,
	}
