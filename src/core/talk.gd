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
		return Locales.t("TALK_SAY_ACE") % [ace_name, suit_lbl]
	if kind == "three":
		return Locales.t("TALK_SAY_THREE") % suit_lbl
	var key := "TALK_SAY_" + kind.to_upper()
	var translated := Locales.t(key)
	return String(SAY.get(kind, "")) if translated == key else translated


static func menu_entry(kind: String, style_id: String, trump_suit: int = 0) -> Array:
	var ace_name: String = DeckStyles.rank_names(style_id)[0]
	var suit_lbl: String = DeckStyles.suit_names(style_id)[trump_suit - 1] if trump_suit in [1, 2, 3, 4] else "briscola"
	var hide_gloss: bool = Locales.hide_suit_gloss()
	var suit_gloss: String = DeckStyles.suit_names_gloss(style_id)[trump_suit - 1] if (trump_suit in [1, 2, 3, 4] and not hide_gloss) else ""
	var suit_desc: String = (Locales.t("TALK_SUIT_TRUMP_FMT") % suit_gloss) if not suit_gloss.is_empty() else Locales.t("TALK_TRUMPS_WORD")
	var ace_gloss: String = "Daus" if ace_name == "Daus" else Locales.t("RANK_GLOSS_ACE")
	if kind == "ace":
		var desc_ace: String = (Locales.t("TALK_DESC_ACE_IT") % [ace_name, suit_lbl]) if hide_gloss else (Locales.t("TALK_DESC_ACE") % [ace_gloss, suit_desc])
		return [Locales.t("TALK_MENU_ACE") % [ace_name, suit_lbl], desc_ace]
	if kind == "three":
		var desc_three: String = (Locales.t("TALK_DESC_THREE_IT") % suit_lbl) if hide_gloss else (Locales.t("TALK_DESC_THREE") % suit_desc)
		return [Locales.t("TALK_MENU_THREE") % suit_lbl, desc_three]
	if kind == "carico":
		return [Locales.t("TALK_MENU_CARICO"), Locales.t("TALK_DESC_CARICO") % ace_name]
	var k_up := kind.to_upper()
	var m_key := "TALK_MENU_" + k_up
	var d_key := "TALK_DESC_" + k_up
	var fallback: Array = MENU.get(kind, ["", ""])
	var m_txt := Locales.t(m_key)
	var d_txt := Locales.t(d_key)
	return [fallback[0] if m_txt == m_key else m_txt, fallback[1] if d_txt == d_key else d_txt]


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
