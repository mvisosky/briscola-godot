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


## Height of the wrapped rules list at a given body size.
func _rules_height(font: Font, sz: int, text_w: float, rule_gap: float) -> float:
	var h: float = 0.0
	for line in _build_rules(players_n):
		h += DrawUtils.measure_wrapped(font, line, sz, text_w).y + rule_gap
	return h


func _init() -> void:
	layout_direction = Control.LAYOUT_DIRECTION_LTR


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
			_build()
			queue_redraw()
	)
	AppSettings.language_changed.connect(func(_loc: String):
		if is_open:
			_build()
			queue_redraw()
	)


func _build_rules(n: int) -> Array[String]:
	var sid := DeckManager.current_id
	var st := DeckStyles.get_style(sid)
	var sys := String(st.get("suit_system", "latin"))
	var sn := DeckStyles.suit_names(sid)
	var sgloss := DeckStyles.suit_names_gloss(sid)
	var rn := DeckStyles.rank_names(sid)
	var deck_kind := Locales.t("DECK_KIND_FRENCH") if sys == "french" else (Locales.t("DECK_KIND_GERMAN") if sys == "german" else Locales.t("DECK_KIND_ITALIAN"))
	var ace_nm: String = rn[0]
	var re_nm: String = rn[9]
	var cav_nm: String = rn[8]
	var fan_nm: String = rn[7]
	if n == 4:
		return [
			Locales.t("RULE_2V2_1"),
			Locales.t("RULE_2V2_2") % [deck_kind, sn[0], sn[1], sn[2], sn[3]],
			Locales.t("RULE_2V2_3"),
			Locales.t("RULE_2V2_4") % [ace_nm, re_nm, cav_nm, fan_nm, ace_nm, re_nm, cav_nm, fan_nm],
			Locales.t("RULE_2V2_5"),
			Locales.t("RULE_2V2_6"),
			Locales.t("RULE_2V2_7"),
		]
	var rule1: String
	if Locales.hide_suit_gloss():
		rule1 = Locales.t("RULE_1V1_1_NO_GLOSS") % [deck_kind, sn[0], sn[1], sn[2], sn[3]]
	else:
		rule1 = Locales.t("RULE_1V1_1") % [deck_kind, sn[0], sgloss[0].to_lower(), sn[1], sgloss[1].to_lower(), sn[2], sgloss[2].to_lower(), sn[3], sgloss[3].to_lower()]
	return [
		rule1,
		Locales.t("RULE_1V1_2"),
		Locales.t("RULE_1V1_3"),
		Locales.t("RULE_1V1_4") % [ace_nm, re_nm, cav_nm, fan_nm],
		Locales.t("RULE_1V1_5") % [ace_nm, re_nm, cav_nm, fan_nm],
		Locales.t("RULE_1V1_6"),
		Locales.t("RULE_1V1_7"),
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

	var font := DrawUtils.ui_font()
	var cw: float = floorf(220.0 + 50.0 * pf) if LayoutMetrics.is_mobile else 180.0
	var ch: float = roundf(58.0 + 10.0 * pf) if LayoutMetrics.is_mobile else 48.0
	if LayoutMetrics.is_portrait:
		# Near-full-screen panel; the body text steps down from 26 until every rule fits, and the
		# panel shrinks to its content on taller phones.
		var p_w: float = LayoutMetrics.width - 32.0
		var avail_h: float = LayoutMetrics.height - 32.0
		cw = 290.0
		ch = 84.0
		var chrome: float = P_BODY_TOP + 16.0 + ch + 20.0
		_body_sz = 26
		while _body_sz > 18 and _rules_height(font, _body_sz, p_w - P_TEXT_X - 28.0, P_RULE_GAP) > avail_h - chrome:
			_body_sz -= 1
		var p_h: float = minf(avail_h, _rules_height(font, _body_sz, p_w - P_TEXT_X - 28.0, P_RULE_GAP) + chrome)
		_panel_rect = Rect2(LayoutMetrics.left + 16.0, floorf((LayoutMetrics.top + LayoutMetrics.bottom - p_h) * 0.5), p_w, p_h)
	else:
		# Auto-fit landscape body text so verbose languages never collide with the Close button.
		var start_sz: int = int(roundf(20.0 + 4.0 * pf)) if LayoutMetrics.is_mobile else 19
		var top_pad: float = 76.0 if LayoutMetrics.is_mobile else 78.0
		var tw_l: float = _panel_rect.size.x - (110.0 if LayoutMetrics.is_mobile else 100.0)
		var gap_l: float = 10.0 if LayoutMetrics.is_mobile else 13.0
		var btn_top: float = (_panel_rect.end.y - ch - 20.0) if LayoutMetrics.is_mobile else 690.0
		var max_body_h: float = btn_top - (_panel_rect.position.y + top_pad) - 10.0
		_body_sz = start_sz
		while _body_sz > 13 and _rules_height(font, _body_sz, tw_l, gap_l) > max_body_h:
			_body_sz -= 1
	var cy: float = _panel_rect.end.y - ch - 20.0 if LayoutMetrics.is_mobile else 690.0
	_close_btn = StyledButton.new()
	_close_btn.label = Locales.t("UI_CLOSE")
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
	var font := DrawUtils.ui_font()
	var pf := LayoutMetrics.phone_factor

	draw_rect(LayoutMetrics.dim_rect(size), Color(0, 0, 0, 0.6))
	var pr := Rect2(_panel_rect.position + Vector2(ox, oy), _panel_rect.size)
	DrawUtils.draw_round_rect_fill(self, pr, 12.0, Color(0.03, 0.08, 0.05, 0.95))
	DrawUtils.draw_round_rect_line(self, pr, 12.0, Color(0.86, 0.68, 0.28, 0.85), 2.0)

	var title := Locales.t("RULES_TITLE_2V2") if players_n == 4 else Locales.t("RULES_TITLE")
	var t_sz: int = int(roundf(44.0 + 8.0 * pf)) if LayoutMetrics.is_mobile else 38
	var t_y: float = pr.position.y + 18.0
	DrawUtils.draw_text_fit(self, font, t_sz, title, Rect2(pr.position.x + 24.0, t_y, pr.size.x - 48.0, 56), GOLD, true, 24)

	var body_sz: int = _body_sz
	var y: float = pr.position.y + (76.0 if LayoutMetrics.is_mobile else 78.0)
	var bx: float = pr.position.x + (46.0 if LayoutMetrics.is_mobile else 44.0)
	var tx: float = pr.position.x + (66.0 if LayoutMetrics.is_mobile else 62.0)
	var tw: float = pr.size.x - (110.0 if LayoutMetrics.is_mobile else 100.0)
	var gap: float = 10.0 if LayoutMetrics.is_mobile else 13.0
	if LayoutMetrics.is_portrait:
		y = pr.position.y + P_BODY_TOP
		bx = pr.position.x + 30.0
		tx = pr.position.x + P_TEXT_X
		tw = pr.size.x - P_TEXT_X - 28.0
		gap = P_RULE_GAP
	var rtl: bool = Locales.is_rtl()
	var align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_RIGHT if rtl else HORIZONTAL_ALIGNMENT_LEFT
	if rtl:
		var margin_r: float = pr.end.x - (tx + tw)
		bx = pr.end.x - (bx - pr.position.x)
		tx = pr.position.x + margin_r
	var line_h: float = font.get_height(body_sz)
	var b_off: float = line_h * 0.52

	for line in _build_rules(players_n):
		draw_circle(Vector2(bx, y + b_off), 5.0 if LayoutMetrics.is_mobile else 4.0, GOLD)
		y = DrawUtils.draw_paragraph(self, font, body_sz, line, Vector2(tx, y), tw, CREAM, align)
		y += gap
