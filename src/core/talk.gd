class_name Talk
extends RefCounted
## Table talk for 4-player Briscola ("briscola parlata").
## Claims about your hand must be true; requests ("load", "low") are always allowed.

const KINDS: Array[String] = ["ace", "three", "trumps", "none", "carico", "load", "low"]

const SAY: Dictionary = {
	"ace": "I have the Asso di briscola!",
	"three": "I have the Tre di briscola!",
	"trumps": "I've got briscole.",
	"none": "No briscole here.",
	"carico": "I'm holding a carico.",
	"load": "Caricami! Load it up!",
	"low": "Liscio! Play low.",
}

const MENU: Dictionary = {
	"ace": ["I have the Asso di briscola", "the Ace of trumps"],
	"three": ["I have the Tre di briscola", "the Three of trumps"],
	"trumps": ["I've got briscole", "at least one trump"],
	"none": ["No briscole here", "no trumps at all"],
	"carico": ["I'm holding a carico", "a plain Asso or Tre"],
	"load": ["Caricami! Load it up!", "this trick is ours: add points"],
	"low": ["Liscio! Play low", "don't waste points on this trick"],
}

const CLAIM: Dictionary = {
	"ace": true,
	"three": true,
	"trumps": true,
	"none": true,
	"carico": true,
}


static func is_carico(c: int, ts: int) -> bool:
	var r: int = Cards.RANK_OF[c]
	return (r == 1 or r == 3) and Cards.SUIT_OF[c] != ts


static func is_true(kind: String, hand: Array, ts: int) -> bool:
	if kind == "ace" or kind == "three":
		var want: int = Cards.id(ts, 1 if kind == "ace" else 3)
		return hand.has(want)
	elif kind == "trumps" or kind == "none":
		var any: bool = false
		for c in hand:
			if Cards.SUIT_OF[c] == ts:
				any = true
				break
		return (kind == "trumps") == any
	elif kind == "carico":
		for c in hand:
			if is_carico(c, ts):
				return true
		return false
	return true


static func say_text(kind: String, style_id: String, trump_suit: int = 0) -> String:
	var ace_name: String = DeckStyles.rank_names(style_id)[0]
	var suit_lbl: String = DeckStyles.suit_names(style_id)[trump_suit - 1] if trump_suit in [1, 2, 3, 4] else "briscola"
	if kind == "ace":
		return "I have the %s di %s!" % [ace_name, suit_lbl]
	if kind == "three":
		return "I have the Tre di %s!" % suit_lbl
	return String(SAY.get(kind, ""))


static func menu_entry(kind: String, style_id: String, trump_suit: int = 0) -> Array:
	var ace_name: String = DeckStyles.rank_names(style_id)[0]
	var suit_lbl: String = DeckStyles.suit_names(style_id)[trump_suit - 1] if trump_suit in [1, 2, 3, 4] else "briscola"
	var suit_en: String = DeckStyles.suit_names_en(style_id)[trump_suit - 1] if trump_suit in [1, 2, 3, 4] else "trumps"
	var suit_desc := "%s (briscola)" % suit_en if trump_suit in [1, 2, 3, 4] else "trumps"
	var ace_en := "Daus" if ace_name == "Daus" else "Ace"
	if kind == "ace":
		return ["I have the %s di %s" % [ace_name, suit_lbl], "the %s of %s" % [ace_en, suit_desc]]
	if kind == "three":
		return ["I have the Tre di %s" % suit_lbl, "the Three of %s" % suit_desc]
	if kind == "carico":
		return ["I'm holding a carico", "a plain %s or Tre" % ace_name]
	return MENU.get(kind, ["", ""])


static func live_claims(g: GameState, p: int, style_id: String = "") -> Array[String]:
	var out: Array[String] = []
	if g.talk.is_empty():
		return out
	var played_map: Dictionary = {}
	for c in g.played:
		played_map[c] = true
	var ace_label: String = "Asso" if style_id.is_empty() else DeckStyles.rank_names(style_id)[0]
	var seen: Dictionary = {}
	for t in g.talk:
		if t["p"] == p and (t["kind"] == "ace" or t["kind"] == "three") and not seen.has(t["kind"]):
			var card: int = Cards.id(g.trump_suit, 1 if t["kind"] == "ace" else 3)
			if not played_map.has(card):
				seen[t["kind"]] = true
				out.append(ace_label if t["kind"] == "ace" else "Tre")
	return out


static func allowed(g: GameState, p: int, kind: String) -> bool:
	if g.spoke_this_trick(p):
		return false
	if not is_true(kind, g.hands[p], g.trump_suit):
		return false
	if kind == "ace" or kind == "three":
		var trump_c: int = Cards.id(g.trump_suit, 1 if kind == "ace" else 3)
		for t in g.talk:
			if t["p"] == p and t["kind"] == kind and not g.played.has(trump_c):
				return false
	return true
