class_name DeckStyles
extends RefCounted
## Runtime metadata registry for all 11 Briscola deck styles (Classico + 10 illustrated regional decks).

const SUIT_COLOR_LATIN: Array[Color] = [
	Color(0.0, 0.0, 0.0),
	Color(0.72, 0.14, 0.12), # 1 Coppe
	Color(0.80, 0.56, 0.08), # 2 Denari
	Color(0.20, 0.32, 0.60), # 3 Spade
	Color(0.22, 0.48, 0.20), # 4 Bastoni
]

const SUIT_COLOR_FRENCH: Array[Color] = [
	Color(0.0, 0.0, 0.0),
	Color(0.10, 0.12, 0.18), # 1 Picche (Pikes)
	Color(0.12, 0.14, 0.20), # 2 Fiore (Flowers)
	Color(0.82, 0.16, 0.14), # 3 Quadri (Squares)
	Color(0.76, 0.11, 0.14), # 4 Cuori (Hearts)
]

const SUIT_COLOR_GERMAN: Array[Color] = [
	Color(0.0, 0.0, 0.0),
	Color(0.76, 0.12, 0.14), # 1 Cuori (Hearts)
	Color(0.82, 0.58, 0.08), # 2 Campane (Bells)
	Color(0.14, 0.46, 0.20), # 3 Foglie (Leaves)
	Color(0.50, 0.30, 0.12), # 4 Ghiande (Acorns)
]

const SUIT_NAMES_LATIN: Array[String] = ["Coppe", "Denari", "Spade", "Bastoni"]
const SUIT_NAMES_LATIN_EN: Array[String] = ["Cups", "Coins", "Swords", "Clubs"]
const SUIT_GLOSS_KEYS_LATIN: Array[String] = ["SUIT_GLOSS_CUPS", "SUIT_GLOSS_COINS", "SUIT_GLOSS_SWORDS", "SUIT_GLOSS_CLUBS"]
const SUIT_NAMES_FRENCH: Array[String] = ["Picche", "Fiore", "Quadri", "Cuori"]
const SUIT_NAMES_FRENCH_EN: Array[String] = ["Pikes", "Flowers", "Squares", "Hearts"]
const SUIT_GLOSS_KEYS_FRENCH: Array[String] = ["SUIT_GLOSS_PIKES", "SUIT_GLOSS_FLOWERS", "SUIT_GLOSS_SQUARES", "SUIT_GLOSS_HEARTS"]
const SUIT_NAMES_GERMAN: Array[String] = ["Cuori", "Campane", "Foglie", "Ghiande"]
const SUIT_NAMES_GERMAN_EN: Array[String] = ["Hearts", "Bells", "Leaves", "Acorns"]
const SUIT_GLOSS_KEYS_GERMAN: Array[String] = ["SUIT_GLOSS_HEARTS", "SUIT_GLOSS_BELLS", "SUIT_GLOSS_LEAVES", "SUIT_GLOSS_ACORNS"]

const RANK_NAMES_LATIN: Array[String] = ["Asso", "Due", "Tre", "Quattro", "Cinque", "Sei", "Sette", "Fante", "Cavallo", "Re"]
const RANK_NAMES_FRENCH: Array[String] = ["Asso", "Due", "Tre", "Quattro", "Cinque", "Sei", "Sette", "Fante", "Donna", "Re"]
const RANK_NAMES_GERMAN: Array[String] = ["Daus", "Due", "Tre", "Quattro", "Cinque", "Sei", "Sette", "Unter", "Ober", "Konig"]


static func get_style(style_id: String) -> Dictionary:
	for s in get_all_styles():
		if s["id"] == style_id:
			return s
	return get_all_styles()[0]


static func country_code(style_id: String) -> String:
	return String(get_style(style_id).get("country", "IT"))


static func rank_names(style_id: String) -> Array[String]:
	var sys: String = String(get_style(style_id).get("suit_system", "latin"))
	if sys == "french":
		return RANK_NAMES_FRENCH
	if sys == "german":
		return RANK_NAMES_GERMAN
	return RANK_NAMES_LATIN


static func rank_symbol(rank: int, style_id: String) -> String:
	var sys: String = String(get_style(style_id).get("suit_system", "latin"))
	if sys == "french":
		return "A" if rank == 1 else ("J" if rank == 8 else ("Q" if rank == 9 else ("K" if rank == 10 else str(rank))))
	if sys == "german":
		return "A" if rank == 1 else ("U" if rank == 8 else ("O" if rank == 9 else ("K" if rank == 10 else str(rank))))
	return str(rank)


static func tracker_rows(style_id: String) -> Array:
	var rn := rank_names(style_id)
	return [
		[1, "%s (%s)" % [rn[0], rank_symbol(1, style_id)], "11"],
		[3, "%s (%s)" % [rn[2], rank_symbol(3, style_id)], "10"],
		[10, "%s (%s)" % [rn[9], rank_symbol(10, style_id)], "4"],
		[9, "%s (%s)" % [rn[8], rank_symbol(9, style_id)], "3"],
		[8, "%s (%s)" % [rn[7], rank_symbol(8, style_id)], "2"],
	]


static func card_name(card_id: int, style_id: String) -> String:
	var s: int = clampi(Cards.suit(card_id), 1, 4)
	var r: int = clampi(Cards.rank(card_id), 1, 10)
	return "%s di %s" % [rank_names(style_id)[r - 1], suit_names(style_id)[s - 1]]


static func suit_names(style_id: String) -> Array[String]:
	var sys: String = String(get_style(style_id).get("suit_system", "latin"))
	if sys == "french":
		return SUIT_NAMES_FRENCH
	if sys == "german":
		return SUIT_NAMES_GERMAN
	return SUIT_NAMES_LATIN


static func suit_names_en(style_id: String) -> Array[String]:
	var sys: String = String(get_style(style_id).get("suit_system", "latin"))
	if sys == "french":
		return SUIT_NAMES_FRENCH_EN
	if sys == "german":
		return SUIT_NAMES_GERMAN_EN
	return SUIT_NAMES_LATIN_EN


## Localized secondary gloss for the deck's suits; returns empty strings in Italian where
## authentic suit names are already in the UI language.
static func suit_names_gloss(style_id: String) -> Array[String]:
	if Locales.hide_suit_gloss():
		return ["", "", "", ""]
	var sys: String = String(get_style(style_id).get("suit_system", "latin"))
	var keys: Array[String] = SUIT_GLOSS_KEYS_FRENCH if sys == "french" else (SUIT_GLOSS_KEYS_GERMAN if sys == "german" else SUIT_GLOSS_KEYS_LATIN)
	var out: Array[String] = []
	for k in keys:
		out.append(Locales.t(k))
	return out


## Localized deck description blurb (falls back to the style dictionary's English blurb).
static func blurb(style_id: String) -> String:
	var key := "DECK_BLURB_" + style_id.to_upper()
	var tr_val := Locales.t(key)
	if tr_val == key:
		return String(get_style(style_id).get("blurb", ""))
	return tr_val


static func suit_color(style_id: String, suit: int) -> Color:
	var sys: String = String(get_style(style_id).get("suit_system", "latin"))
	if sys == "french":
		return SUIT_COLOR_FRENCH[clampi(suit, 0, 4)]
	if sys == "german":
		return SUIT_COLOR_GERMAN[clampi(suit, 0, 4)]
	return SUIT_COLOR_LATIN[clampi(suit, 0, 4)]


static func get_all_styles() -> Array[Dictionary]:
	return [
		# --- 4 RETAINED EXISTING DECKS ---
		{
			"id": "classico",
			"name": "Classico",
			"country": "EARTH",
			"family": "house",
			"family_label": "House",
			"suit_system": "latin",
			"blurb": "House deck: framed parchment, laurel Aces & full-length Renaissance courts",
			"paper": Color(0.97, 0.93, 0.82),
			"paperD": Color(0.88, 0.80, 0.63),
			"frame": "double",
			"indices": "box",
			"courts": "full",
			"back": "lattice",
			"sheaf": false,
		},
		{
			"id": "napoletane",
			"name": "Napoletane",
			"country": "ES",
			"family": "spanish",
			"family_label": "Spanish",
			"suit_system": "latin",
			"prebuilt": true,
			"blurb": "Classic Neapolitan eagle Denari, woodcut pips & full-length courts",
			"paper": Color(0.99, 0.97, 0.92),
			"paperD": Color(0.86, 0.84, 0.78),
		},
		{
			"id": "piacentine",
			"name": "Piacentine",
			"country": "ES",
			"family": "spanish",
			"family_label": "Spanish",
			"suit_system": "latin",
			"prebuilt": true,
			"blurb": "Traditional double-headed courts, crowned eagle Denari & banded pips",
			"paper": Color(0.98, 0.94, 0.84),
			"paperD": Color(0.86, 0.78, 0.62),
		},

		# --- NORTHERN ITALIAN-SUITED DECKS ---
		{
			"id": "trevisane",
			"name": "Trevisane",
			"country": "IT",
			"family": "italian",
			"family_label": "Northern Italian",
			"suit_system": "latin",
			"prebuilt": true,
			"blurb": "Venetian double-headed courts, ribboned Aces & curved swords",
			"paper": Color(0.96, 0.95, 0.90),
			"paperD": Color(0.82, 0.80, 0.74),
		},
		{
			"id": "bergamasche",
			"name": "Bergamasche",
			"country": "IT",
			"family": "italian",
			"family_label": "Northern Italian",
			"suit_system": "latin",
			"prebuilt": true,
			"blurb": "Authentic Bergamo double-headed courts, Vincerai Ace & crossed staves",
			"paper": Color(0.98, 0.95, 0.87),
			"paperD": Color(0.86, 0.80, 0.66),
		},
		{
			"id": "bresciane",
			"name": "Bresciane",
			"country": "IT",
			"family": "italian",
			"family_label": "Northern Italian",
			"suit_system": "latin",
			"prebuilt": true,
			"blurb": "Traditional Brescia full-length figures, heraldic Cups & curved Swords",
			"paper": Color(0.97, 0.93, 0.84),
			"paperD": Color(0.84, 0.76, 0.62),
		},
		{
			"id": "trentine",
			"name": "Trentine",
			"country": "IT",
			"family": "italian",
			"family_label": "Northern Italian",
			"suit_system": "latin",
			"prebuilt": true,
			"blurb": "Classic Trentino full-length courts, numbered pips & painted Aces",
			"paper": Color(0.96, 0.97, 0.91),
			"paperD": Color(0.81, 0.84, 0.74),
		},
		{
			"id": "triestine",
			"name": "Triestine",
			"country": "IT",
			"family": "italian",
			"family_label": "Northern Italian",
			"suit_system": "latin",
			"prebuilt": true,
			"blurb": "Adriatic double-headed titled courts, proverbs on Aces & numbered pips",
			"paper": Color(0.97, 0.96, 0.92),
			"paperD": Color(0.82, 0.82, 0.78),
		},
		{
			"id": "primiera_bolognese",
			"name": "Primiera Bolognese",
			"country": "IT",
			"family": "italian",
			"family_label": "Northern Italian",
			"suit_system": "latin",
			"prebuilt": true,
			"blurb": "Double-headed Bolognese courts, braided Swords & ornate Aces",
			"paper": Color(0.98, 0.94, 0.83),
			"paperD": Color(0.87, 0.78, 0.60),
		},

		# --- SPANISH-SUITED DECK ---
		{
			"id": "sarde",
			"name": "Sarde",
			"country": "ES",
			"family": "spanish",
			"family_label": "Spanish",
			"suit_system": "latin",
			"prebuilt": true,
			"blurb": "Traditional Sardinian full-length courts, numbered corners & classical vignettes",
			"paper": Color(0.98, 0.95, 0.86),
			"paperD": Color(0.85, 0.78, 0.64),
		},

		# --- FRENCH-SUITED DECK ---
		{
			"id": "milanesi",
			"name": "Lombarde/Milanesi",
			"country": "FR",
			"family": "french",
			"family_label": "French",
			"suit_system": "french",
			"prebuilt": true,
			"blurb": "North-western Italian French-suited deck featuring double-headed court cards with standard deck suits",
			"paper": Color(0.99, 0.99, 0.96),
			"paperD": Color(0.84, 0.85, 0.82),
		},
	]
