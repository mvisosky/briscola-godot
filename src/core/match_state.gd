class_name MatchState
extends RefCounted
## Match play: single game, best of 3, or best of 5 against the same opponents.
## A drawn game (60 each) counts for neither side, so the match continues.

const LENGTHS: Array[int] = [1, 3, 5]

var best_of: int = 3
var need: int = 2
var wins: PackedInt32Array = PackedInt32Array([0, 0, 0]) # wins[1..2]
var draws: int = 0


static func create(p_best_of: int) -> MatchState:
	if p_best_of <= 1:
		return null
	var m := MatchState.new()
	m.best_of = p_best_of
	m.need = int(p_best_of / 2) + 1
	m.wins = PackedInt32Array([0, 0, 0])
	m.draws = 0
	return m


func record(r: int) -> void:
	if r == 1 or r == 2:
		wins[r] += 1
	else:
		draws += 1


## Returns 1 or 2 once a side has won enough games, otherwise 0.
func winner() -> int:
	for side in range(1, 3):
		if wins[side] >= need:
			return side
	return 0


func game_no() -> int:
	return wins[1] + wins[2] + draws + 1


static func label(p_best_of: int) -> String:
	if p_best_of <= 1:
		return Locales.t("MATCH_SINGLE")
	return Locales.t("MATCH_BEST_OF") % p_best_of
