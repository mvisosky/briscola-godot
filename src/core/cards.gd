class_name Cards
extends RefCounted
## Card model. A card is an integer id 1..40: id = (suit - 1) * 10 + rank.
## rank 1 = Asso, 2..7 = numbers, 8 = Fante, 9 = Cavallo, 10 = Re.

const SUITS: Array[String] = ["Coppe", "Denari", "Spade", "Bastoni"]
const SUIT_EN: Array[String] = ["Cups", "Coins", "Swords", "Clubs"]
const RANK_NAMES: Array[String] = ["Asso", "Due", "Tre", "Quattro", "Cinque", "Sei", "Sette", "Fante", "Cavallo", "Re"]

## Precomputed flat lookup tables indexed by card id (1..40), index 0 unused.
static var PTS: PackedInt32Array = _build_pts()
static var STR: PackedInt32Array = _build_str()
static var SUIT_OF: PackedInt32Array = _build_suit()
static var RANK_OF: PackedInt32Array = _build_rank()


static func _build_pts() -> PackedInt32Array:
	var arr := PackedInt32Array()
	arr.resize(41)
	var rank_pts := [0, 11, 0, 10, 0, 0, 0, 0, 2, 3, 4]
	for c in range(1, 41):
		var r: int = (c - 1) % 10 + 1
		arr[c] = rank_pts[r]
	return arr


static func _build_str() -> PackedInt32Array:
	var arr := PackedInt32Array()
	arr.resize(41)
	var rank_str := [0, 10, 1, 9, 2, 3, 4, 5, 6, 7, 8]
	for c in range(1, 41):
		var r: int = (c - 1) % 10 + 1
		arr[c] = rank_str[r]
	return arr


static func _build_suit() -> PackedInt32Array:
	var arr := PackedInt32Array()
	arr.resize(41)
	for c in range(1, 41):
		arr[c] = int((c - 1) / 10) + 1
	return arr


static func _build_rank() -> PackedInt32Array:
	var arr := PackedInt32Array()
	arr.resize(41)
	for c in range(1, 41):
		arr[c] = (c - 1) % 10 + 1
	return arr


static func id(p_suit: int, p_rank: int) -> int:
	return (p_suit - 1) * 10 + p_rank


static func suit(c: int) -> int:
	return SUIT_OF[c]


static func rank(c: int) -> int:
	return RANK_OF[c]


static func strength(c: int) -> int:
	return STR[c]


static func points(c: int) -> int:
	return PTS[c]


static func card_name(c: int, style_id: String = "") -> String:
	if not style_id.is_empty():
		return DeckStyles.card_name(c, style_id)
	return "%s di %s" % [RANK_NAMES[RANK_OF[c] - 1], SUITS[SUIT_OF[c] - 1]]


static func new_deck() -> Array[int]:
	var d: Array[int] = []
	d.resize(40)
	for i in range(40):
		d[i] = i + 1
	return d


static func shuffle(arr: Array, rng: RandomNumberGenerator = null) -> Array:
	for i in range(arr.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i) if rng != null else (randi() % (i + 1))
		var tmp = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp
	return arr


## Returns true if card b (played later) beats card a (current best/led) given trump_suit.
static func beats(b: int, a: int, trump_suit: int) -> bool:
	var sa: int = SUIT_OF[a]
	var sb: int = SUIT_OF[b]
	if sb == sa:
		return STR[b] > STR[a]
	return sb == trump_suit
