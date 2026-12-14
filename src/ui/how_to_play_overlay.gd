class_name HowToPlayOverlay
extends Control
## Modal "How to play" screen adapting dynamically between 1 vs 1 and 2 vs 2 rules.

const RULES := [
	"Briscola uses a 40-card Italian deck in four suits: Coppe (cups), Denari (coins), Spade (swords) and Bastoni (clubs).",
	"Each player holds 3 cards. One card is turned face up under the deck. Its suit is the briscola (trump) for the whole game.",
	"You don't have to follow suit. The highest briscola wins the trick; if no briscola was played, the highest card of the suit that was led wins.",
	"Card strength, from highest: Asso, 3, Re, Cavallo, Fante, 7, 6, 5, 4, 2.",
	"Points: Asso 11, 3 = 10, Re 4, Cavallo 3, Fante 2. All other cards are worth nothing. The deck holds 120 points in total.",
	"The trick winner draws first and leads the next trick. The face-up briscola is the last card drawn.",
	"When all cards are played, a player with 61 points or more wins. 60 each is a draw.",
]

const RULES4 := [
	"Four players in two teams of two. Your partner sits opposite you; the opponents sit to your left and right. Play passes to the right.",
	"Each player holds 3 cards. One card is turned face up under the deck. Its suit is the briscola (trump) for the whole game.",
	"You don't have to follow suit. The highest briscola wins the trick; if no briscola was played, the highest card of the suit that was led wins.",
	"Card strength, from highest: Asso, 3, Re, Cavallo, Fante, 7, 6, 5, 4, 2. Points: Asso 11, 3 = 10, Re 4, Cavallo 3, Fante 2.",
	"The trick winner draws first, then the others in turn, and leads next. Partners pool their tricks: a team with 61 or more of the 120 points wins.",
	"Table talk: on your turn, press T (or Talk to partner) to tell your partner about your hand, or ask them to load points (\"Caricami!\") or play low (\"Liscio\"). Only true claims are offered.",
	"Talk is open: everyone hears it, opponents included, and computer players talk to their partners too. Announced trumps stay visible under the player's name until played.",
]

const GOLD := Color(0.96, 0.82, 0.42)
const CREAM := Color(0.98, 0.95, 0.86)

var is_open: bool = false
var players_n: int = 2
var _panel_rect: Rect2 = Rect2(170, 40, 940, 720)
var _close_btn: StyledButton

# Phone portrait metrics
const P_BODY_TOP := 86.0
const P_TEXT_X := 50.0
const P_RULE_GAP := 12.0
var _body_sz: int = 26


## Height of the wrapped rules list at a given body size (portrait fitting).
func _rules_height(font: Font, sz: int, text_w: float) -> float:
	var h: float = 0.0
	for line in _build_rules(players_n):
		h += float(StyledButton._wrap_text(font, line, sz, text_w).size()) * font.get_height(sz) + P_RULE_GAP
	return h


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	LayoutMetrics.layout_changed.connect(func():
		if is_open:
			_build()
			queue_redraw()
	)
	AppSettings.deck_changed.connect(func(_id: String):
		if is_open:
			queue_redraw()
	)


func _build_rules(n: int) -> Array[String]:
	var sid := DeckManager.current_id
	var st := DeckStyles.get_style(sid)
	var sys := String(st.get("suit_system", "latin"))
	var sn := DeckStyles.suit_names(sid)
	var sne := DeckStyles.suit_names_en(sid)
	var rn := DeckStyles.rank_names(sid)
	var deck_kind := "French-suited" if sys == "french" else ("German-suited" if sys == "german" else "Italian")
	var ace_nm: String = rn[0]
	var re_nm: String = rn[9]
	var cav_nm: String = rn[8]
	var fan_nm: String = rn[7]
	if n == 4:
		return [
			"Four players in two teams of two. Your partner sits opposite you; the opponents sit to your left and right. Play passes to the right.",
			"Each player holds 3 cards from the 40-card %s deck (%s, %s, %s, %s). One card is turned face up under the deck as the briscola (trump)." % [deck_kind, sn[0], sn[1], sn[2], sn[3]],
			"You don't have to follow suit. The highest briscola wins the trick; if no briscola was played, the highest card of the suit that was led wins.",
			"Card strength, from highest: %s, 3, %s, %s, %s, 7, 6, 5, 4, 2. Points: %s 11, 3 = 10, %s 4, %s 3, %s 2." % [ace_nm, re_nm, cav_nm, fan_nm, ace_nm, re_nm, cav_nm, fan_nm],
			"The trick winner draws first, then the others in turn, and leads next. Partners pool their tricks: a team with 61 or more of the 120 points wins.",
			"Table talk: on your turn, press T (or Talk to partner) to tell your partner about your hand, or ask them to load points (\"Caricami!\") or play low (\"Liscio\"). Only true claims are offered.",
			"Talk is open: everyone hears it, opponents included, and computer players talk to their partners too. Announced trumps stay visible under the player's name until played.",
		]
	return [
		"Briscola uses a 40-card %s deck in four suits: %s (%s), %s (%s), %s (%s) and %s (%s)." % [deck_kind, sn[0], sne[0].to_lower(), sn[1], sne[1].to_lower(), sn[2], sne[2].to_lower(), sn[3], sne[3].to_lower()],
		"Each player holds 3 cards. One card is turned face up under the deck. Its suit is the briscola (trump) for the whole game.",
		"You don't have to follow suit. The highest briscola wins the trick; if no briscola was played, the highest card of the suit that was led wins.",
		"Card strength, from highest: %s, 3, %s, %s, %s, 7, 6, 5, 4, 2." % [ace_nm, re_nm, cav_nm, fan_nm],
		"Points: %s 11, 3 = 10, %s 4, %s 3, %s 2. All other cards are worth nothing. The deck holds 120 points in total." % [ace_nm, re_nm, cav_nm, fan_nm],
		"The trick winner draws first and leads the next trick. The face-up briscola is the last card drawn.",
		"When all cards are played, a player with 61 points or more wins. 60 each is a draw.",
	]


func open(n: int) -> void:
	players_n = n
	is_open = true
	visible = true
	_build()
	queue_redraw()


func close() -> void:
	is_open = false
	visible = false


func _build() -> void:
	if _close_btn != null:
		_close_btn.queue_free()
	position = Vector2(LayoutMetrics.left, LayoutMetrics.top)
	size = Vector2(LayoutMetrics.right - LayoutMetrics.left, LayoutMetrics.bottom - LayoutMetrics.top)

	var pf := LayoutMetrics.phone_factor
	var ex := LayoutMetrics.extra_x
	if not LayoutMetrics.is_mobile:
		_panel_rect = Rect2(170, 40, 940, 720)
	else:
		var rw: float = minf(1380.0, floorf(1080.0 + ex * 1.6))
		_panel_rect = Rect2(floorf(640.0 - rw * 0.5), 20.0, rw, 760.0)

	var cw: float = floorf(220.0 + 50.0 * pf) if LayoutMetrics.is_mobile else 180.0
	var ch: float = roundf(58.0 + 10.0 * pf) if LayoutMetrics.is_mobile else 48.0
	if LayoutMetrics.is_portrait:
		# Near-full-screen panel; the body text steps down from 26 until every rule fits, and the
		# panel shrinks to its content on taller phones.
		var font := ThemeDB.fallback_font
		var p_w: float = LayoutMetrics.width - 32.0
		var avail_h: float = LayoutMetrics.height - 32.0
		cw = 290.0
		ch = 84.0
		var chrome: float = P_BODY_TOP + 16.0 + ch + 20.0
		_body_sz = 26
		while _body_sz > 20 and _rules_height(font, _body_sz, p_w - P_TEXT_X - 28.0) > avail_h - chrome:
			_body_sz -= 1
		var p_h: float = minf(avail_h, _rules_height(font, _body_sz, p_w - P_TEXT_X - 28.0) + chrome)
		_panel_rect = Rect2(LayoutMetrics.left + 16.0, floorf((LayoutMetrics.top + LayoutMetrics.bottom - p_h) * 0.5), p_w, p_h)
	var cy: float = _panel_rect.end.y - ch - 20.0 if LayoutMetrics.is_mobile else 690.0
	_close_btn = StyledButton.new()
	_close_btn.label = "Close"
	_close_btn.position = Vector2(floorf(640.0 - cw * 0.5) - LayoutMetrics.left, cy - LayoutMetrics.top)
	_close_btn.size = Vector2(cw, ch)
	_close_btn.font_size = int(roundf(26.0 + 5.0 * pf)) if LayoutMetrics.is_mobile else 22
	_close_btn.clicked.connect(close)
	add_child(_close_btn)


func _gui_input(event: InputEvent) -> void:
	if not is_open:
		return
	var local_panel := Rect2(_panel_rect.position - Vector2(LayoutMetrics.left, LayoutMetrics.top), _panel_rect.size)
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		if not local_panel.has_point(event.position):
			close()
			accept_event()
	elif event is InputEventScreenTouch and event.pressed:
		if not local_panel.has_point(event.position):
			close()
			accept_event()


func _draw() -> void:
	if not is_open:
		return
	var ox: float = -LayoutMetrics.left
	var oy: float = -LayoutMetrics.top
	var font := ThemeDB.fallback_font
	var pf := LayoutMetrics.phone_factor

	draw_rect(LayoutMetrics.dim_rect(size), Color(0, 0, 0, 0.6))
	var pr := Rect2(_panel_rect.position + Vector2(ox, oy), _panel_rect.size)
	DrawUtils.draw_round_rect_fill(self, pr, 12.0, Color(0.03, 0.08, 0.05, 0.95))
	DrawUtils.draw_round_rect_line(self, pr, 12.0, Color(0.86, 0.68, 0.28, 0.85), 2.0)

	var title := "How to play  ·  2 vs 2" if players_n == 4 else "How to play"
	var t_sz: int = int(roundf(44.0 + 8.0 * pf)) if LayoutMetrics.is_mobile else 38
	var t_y: float = pr.position.y + (18.0 if LayoutMetrics.is_mobile else 18.0)
	DrawUtils.draw_text_centered(self, font, t_sz, title, Rect2(640 + ox - 450, t_y, 900, 56), GOLD, true)

	var body_sz: int = int(roundf(20.0 + 4.0 * pf)) if LayoutMetrics.is_mobile else 19
	var y: float = pr.position.y + (76.0 if LayoutMetrics.is_mobile else 78.0)
	var bx: float = pr.position.x + (46.0 if LayoutMetrics.is_mobile else 44.0)
	var tx: float = pr.position.x + (66.0 if LayoutMetrics.is_mobile else 62.0)
	var tw: float = pr.size.x - (110.0 if LayoutMetrics.is_mobile else 100.0)
	var gap: float = 10.0 if LayoutMetrics.is_mobile else 13.0
	if LayoutMetrics.is_portrait:
		body_sz = _body_sz
		y = pr.position.y + P_BODY_TOP
		bx = pr.position.x + 30.0
		tx = pr.position.x + P_TEXT_X
		tw = pr.size.x - P_TEXT_X - 28.0
		gap = P_RULE_GAP
	var line_h: float = font.get_height(body_sz)
	var b_off: float = line_h * 0.52

	for line in _build_rules(players_n):
		draw_circle(Vector2(bx, y + b_off), 5.0 if LayoutMetrics.is_mobile else 4.0, GOLD)
		var wrapped := StyledButton._wrap_text(font, line, body_sz, tw)
		for wl in wrapped:
			draw_string(font, Vector2(tx, y + font.get_ascent(body_sz)), wl, HORIZONTAL_ALIGNMENT_LEFT, -1, body_sz, CREAM)
			y += line_h
		y += gap
