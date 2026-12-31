extends Node2D
## Gameplay table supporting 1 vs 1 and 2 vs 2 with partners, threaded AI,
## reactive portraits, procedural SFX (shuffle/deal/play/sweep), and table talk.

signal _human_choice_made
signal _prompt_choice_made

const HUMAN := 1
const CW := 112.0
const RATIO := DeckManager.CARD_RATIO
const CH := CW * RATIO
const AI_MIN_THINK := { "easy": 0.55, "medium": 0.7, "hard": 0.8, "insane": 0.3 }
const TEAM_COL := [Color.WHITE, Color(0.6, 1.0, 0.6, 1.0), Color(1.0, 0.65, 0.55, 1.0)]
const GOLD := Color(0.96, 0.82, 0.42)
const CREAM := Color(0.98, 0.95, 0.86)
const DIM := Color(0.80, 0.86, 0.80)
const TRUMP_TIP_BORDER := Color(0.60, 0.98, 0.62) # light green: tooltip border on briscola-suit cards

static var _next_dealer := { 2: 2, 4: 4 }

var _main: Node = null
var _level: String = "medium"
var _n: int = 2
var _match_st: MatchState = null
var _game: GameState = null
var _L: Dictionary = {}

var _sprites: Dictionary = {} # card_id -> CardSprite
var _seats: Dictionary = {}   # seat -> { portrait: PortraitNode, name: String, partner: bool }
var _shown_scores := [0, 0, 0]
var _trump_shown: bool = false
var _highlight_card: int = 0
var _status_kind: String = ""
var _status_seat: int = 0
var _thinking_seat: int = 0
var _awaiting: bool = false
var _paused: bool = false
var _decided: bool = false
var _aborted: bool = false

var _human_choice: int = -1
var _buffered_card: int = 0
var _buffered_at: float = 0.0
var _hover_index: int = -1
var _prev_hover_index: int = -1
var _human_talk_bubble: Dictionary = {}
var _talk_open: bool = false
var _prompt_data: Dictionary = {}
var _prompt_choice: String = ""

var _fast_touch_id: int = -1
var _hover_touch_id: int = -1
var _hover_touch_pos: Vector2 = Vector2.ZERO
var _last_sdt: float = 0.0
var _ai_task_id: int = -1
var _rng := RandomNumberGenerator.new()

# Layers
var _trump_layer: Node2D
var _deck_layer: Node2D
var _hud_layer: Control
var _sprites_layer: Node2D
var _tooltip_layer: Node2D
var _portraits_layer: Node2D
var _toast_layer: ToastLayer
var _ui_layer: Control
var _tracker_panel: CardTrackerPanel
var _menu_btn: StyledButton
var _talk_btn: StyledButton
var _pause_buttons: Array[StyledButton] = []
var _prompt_buttons: Array[StyledButton] = []
var _tip_styles: Dictionary = {} # card-tooltip pill StyleBoxes, built on first use
var _tip_style_scale: float = -1.0 # window scale those StyleBoxes were last tuned for


func enter(main_node: Node, params: Dictionary = {}) -> void:
	_main = main_node
	_level = params.get("level", "medium")
	_n = 4 if int(params.get("n", 2)) == 4 else 2
	_match_st = params.get("match", null)
	_rng.randomize()

	MusicManager.new_song()
	MusicManager.set_playing(true)
	SteamBridge.set_rich_presence("Playing %s (%s)" % ["2 vs 2" if _n == 4 else "1 vs 1", BriscolaAI.LABELS[_level]])

	_L = _make_layout(_n, _match_st != null)
	_game = GameState.create(int(Time.get_unix_time_from_system()) + _rng.randi_range(1, 1000000), _next_dealer[_n], _n)
	_next_dealer[_n] = (_next_dealer[_n] % _n) + 1

	_build_layers()
	_build_seats()
	_build_buttons()

	LayoutMetrics.layout_changed.connect(_on_resize)
	AppSettings.deck_changed.connect(_on_deck_changed)
	AppSettings.settings_changed.connect(_on_settings_changed)
	AppSettings.language_changed.connect(_on_language_changed)

	call_deferred("_run_flow")


func _on_language_changed(_loc: String) -> void:
	if not is_inside_tree() or _game == null:
		return
	_L = _make_layout(_n, _match_st != null)
	for p in range(2, _n + 1):
		if _seats.has(p):
			_seats[p]["sub"] = _seat_sub_text(p)
	_apply_seat_layout()
	_refresh_live_claims()
	_build_buttons()
	_deck_layer.queue_redraw()
	_hud_layer.queue_redraw()
	if _tooltip_layer != null:
		_tooltip_layer.queue_redraw()
	_ui_layer.queue_redraw()
	_tracker_panel.queue_redraw()


func _on_deck_changed(_id: String) -> void:
	for sp in _sprites.values():
		sp.queue_redraw()
	_deck_layer.queue_redraw()
	_hud_layer.queue_redraw()
	if _tooltip_layer != null:
		_tooltip_layer.queue_redraw()
	_ui_layer.queue_redraw()
	_tracker_panel.queue_redraw()
	_refresh_live_claims()
	if _tooltip_layer != null:
		_tooltip_layer.queue_redraw()


func _on_settings_changed() -> void:
	# Portrait reserves room above the cards for tooltip pills, so toggling them moves the layout.
	if LayoutMetrics.is_portrait and bool(_L.get("tip_on", false)) != AppSettings.card_tooltip_enabled:
		_on_resize()
		return
	_hud_layer.queue_redraw()
	if _tooltip_layer != null:
		_tooltip_layer.queue_redraw()


func _exit_tree() -> void:
	_aborted = true
	if LayoutMetrics.layout_changed.is_connected(_on_resize):
		LayoutMetrics.layout_changed.disconnect(_on_resize)
	if AppSettings.deck_changed.is_connected(_on_deck_changed):
		AppSettings.deck_changed.disconnect(_on_deck_changed)
	if AppSettings.settings_changed.is_connected(_on_settings_changed):
		AppSettings.settings_changed.disconnect(_on_settings_changed)
	if AppSettings.language_changed.is_connected(_on_language_changed):
		AppSettings.language_changed.disconnect(_on_language_changed)
	if _ai_task_id != -1:
		WorkerThreadPool.wait_for_task_completion(_ai_task_id)
		_ai_task_id = -1


func _build_layers() -> void:
	_trump_layer = Node2D.new()
	add_child(_trump_layer)

	_deck_layer = Node2D.new()
	_deck_layer.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_deck_layer.draw.connect(_draw_deck)
	add_child(_deck_layer)

	_hud_layer = Control.new()
	_hud_layer.layout_direction = Control.LAYOUT_DIRECTION_LTR
	_hud_layer.position = Vector2(LayoutMetrics.left, LayoutMetrics.top)
	_hud_layer.size = Vector2(LayoutMetrics.right - LayoutMetrics.left, LayoutMetrics.bottom - LayoutMetrics.top)
	_hud_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_layer.draw.connect(_draw_hud)
	add_child(_hud_layer)

	_sprites_layer = Node2D.new()
	add_child(_sprites_layer)

	_tooltip_layer = Node2D.new()
	_tooltip_layer.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_tooltip_layer.draw.connect(_draw_card_tooltips)
	add_child(_tooltip_layer)

	_portraits_layer = Node2D.new()
	add_child(_portraits_layer)

	_toast_layer = ToastLayer.new()
	add_child(_toast_layer)

	_ui_layer = Control.new()
	_ui_layer.layout_direction = Control.LAYOUT_DIRECTION_LTR
	_ui_layer.position = Vector2(LayoutMetrics.left, LayoutMetrics.top)
	_ui_layer.size = Vector2(LayoutMetrics.right - LayoutMetrics.left, LayoutMetrics.bottom - LayoutMetrics.top)
	_ui_layer.mouse_filter = Control.MOUSE_FILTER_PASS
	_ui_layer.draw.connect(_draw_overlays)
	_ui_layer.gui_input.connect(_on_table_input)
	add_child(_ui_layer)

	_tracker_panel = CardTrackerPanel.new()
	_ui_layer.add_child(_tracker_panel)
	_refresh_tracker_rect()


func _seat_sub_text(p: int) -> String:
	var diff_lbl: String = BriscolaAI.label(_level)
	if _n == 2:
		return Locales.t("UI_DIFFICULTY_FMT") % diff_lbl
	var role_lbl: String = Locales.t("PLAY_YOUR_PARTNER") if p == 3 else Locales.t("PLAY_OPPONENT")
	return "%s  ·  %s" % [role_lbl, diff_lbl]


func _build_seats() -> void:
	for p in range(2, _n + 1):
		var who: String = PortraitNode.CAST4[_level][p] if _n == 4 else _level
		var pt := PortraitNode.new(who)
		pt.show_plaque = true
		var sub: String = _seat_sub_text(p)
		pt.sub_text = sub
		_portraits_layer.add_child(pt)
		_seats[p] = { "portrait": pt, "name": pt.char_name(), "partner": (_n == 4 and p == 3), "sub": sub }
	_apply_seat_layout()


func _apply_seat_layout() -> void:
	var seats_pos: Dictionary = _L["seats"]
	for p in range(2, _n + 1):
		var pt: PortraitNode = _seats[p]["portrait"]
		var pos_d: Dictionary = seats_pos[p]
		pt.position = Vector2(pos_d["px"], pos_d["py"])
		pt.set_portrait_width(pos_d["pw"])
		# Portrait seats carry their own plaque sizes, sub line and bubble anchors.
		pt.plaque_name_size = int(pos_d.get("name_sz", 0))
		pt.claim_wrap_w = float(pos_d.get("claim_w", 0.0))
		pt.bubble_max_w = float(pos_d.get("bmax", 0.0))
		pt.sub_text = String(pos_d.get("sub", _seats[p]["sub"]))
		if _n == 2 and not pos_d.has("bx"):
			var by: float = float(pos_d["pw"]) * 7.0 / 12.0
			var sub_h: float = 28.0 + 6.0 * LayoutMetrics.phone_factor
			pt.bubble_offset = Vector2(80.0, by + 34.0 + sub_h)
			pt.bubble_tail_offset = Vector2(0.0, by + 28.0 + sub_h)
			pt.bubble_align_right = true
		else:
			pt.bubble_offset = Vector2(pos_d["bx"] - pos_d["px"], pos_d["by"] - pos_d["py"])
			pt.bubble_tail_offset = Vector2(pos_d["tx"] - pos_d["px"], pos_d["ty"] - pos_d["py"])
			pt.bubble_align_right = pos_d.get("right", false)


func _refresh_tracker_rect() -> void:
	if _tracker_panel == null:
		return
	_tracker_panel.compact = LayoutMetrics.is_portrait
	if LayoutMetrics.is_portrait:
		_tracker_panel.update_state(_game, float(_L["hud_l"]) - LayoutMetrics.left, float(_L["hud_scale"]), float(_L["tracker_bottom"]) - LayoutMetrics.top)
		return
	var bot_y: float = 726.0 if LayoutMetrics.is_mobile else 736.0
	_tracker_panel.update_state(_game, float(_L["hud_l"]) - LayoutMetrics.left, float(_L["hud_scale"]), bot_y - LayoutMetrics.top)


func _build_buttons() -> void:
	for b in _pause_buttons:
		b.queue_free()
	_pause_buttons.clear()
	for b in _prompt_buttons:
		b.queue_free()
	_prompt_buttons.clear()
	if _menu_btn != null:
		_menu_btn.queue_free()
	if _talk_btn != null:
		_talk_btn.queue_free()

	var ox: float = -LayoutMetrics.left
	var oy: float = -LayoutMetrics.top
	var pf := LayoutMetrics.phone_factor
	var mob := LayoutMetrics.is_mobile

	_menu_btn = StyledButton.new()
	_menu_btn.label = Locales.t("PLAY_MENU_BTN")
	_menu_btn.position = Vector2(float(_L["hud_l"]) + ox, (730.0 if mob else 744.0) + oy)
	_menu_btn.size = Vector2(roundf(132.0 + 22.0 * pf) if mob else 100.0, roundf(52.0 + 6.0 * pf) if mob else 40.0)
	_menu_btn.font_size = int(roundf(20.0 + 5.0 * pf)) if mob else 18
	_menu_btn.clicked.connect(func(): _set_paused(true))
	_ui_layer.add_child(_menu_btn)

	_talk_btn = StyledButton.new()
	_talk_btn.label = Locales.t("PLAY_TALK_BTN")
	_talk_btn.position = Vector2(float(_L["talk_btn_x"]) + ox, (694.0 if mob else 704.0) + oy)
	_talk_btn.size = Vector2(roundf(204.0 + 32.0 * pf) if mob else 186.0, roundf(52.0 + 6.0 * pf) if mob else 44.0)
	_talk_btn.font_size = int(roundf(20.0 + 4.0 * pf)) if mob else 19
	_talk_btn.base_color = Color(0.12, 0.22, 0.30)
	_talk_btn.visible = _can_talk()
	_talk_btn.clicked.connect(func():
		_talk_open = not _talk_open
		_ui_layer.queue_redraw()
	)
	_ui_layer.add_child(_talk_btn)

	var portrait: bool = LayoutMetrics.is_portrait
	if portrait:
		var mr: Rect2 = _L["menu_rect"]
		_menu_btn.position = mr.position + Vector2(ox, oy)
		_menu_btn.size = mr.size
		_menu_btn.font_size = 28
		var tr: Rect2 = _L["talk_rect"]
		_talk_btn.position = tr.position + Vector2(ox, oy)
		_talk_btn.size = tr.size
		_talk_btn.font_size = 26
		_talk_btn.fit_text = true
		# A relayout mid-turn (e.g. toggling card tooltips) must not lose the Talk button.
		_talk_btn.visible = _n == 4 and _awaiting and not _game.spoke_this_trick(HUMAN)

	# Pause menu buttons
	var pbw: float = roundf(260.0 + 60.0 * pf)
	var pbh: float = roundf(60.0 + 10.0 * pf)
	var pbs: int = int(roundf(26.0 + 4.0 * pf))
	var pause_ys := [roundf(360.0 - 16.0 * pf), roundf(440.0 - 4.0 * pf), roundf(520.0 + 8.0 * pf)]
	if portrait:
		var ppr := _pause_panel_rect()
		pbw = 400.0
		pbh = 88.0
		pbs = 32
		pause_ys = [ppr.position.y + 112.0, ppr.position.y + 218.0, ppr.position.y + 324.0]
	var pause_specs := [
		[Locales.t("PAUSE_RESUME"), pause_ys[0], Color(0.45, 0.07, 0.10), func(): _set_paused(false)],
		[Locales.t("MENU_OPTIONS"), pause_ys[1], Color(0.12, 0.22, 0.30), func(): _main.open_options()],
		[Locales.t("UI_MAIN_MENU"), pause_ys[2], Color(0.45, 0.07, 0.10), func(): _main.switch_scene("menu")],
	]
	for spec in pause_specs:
		var b := StyledButton.new()
		b.label = spec[0]
		b.position = Vector2(640.0 - pbw * 0.5 + ox, spec[1] + oy)
		b.size = Vector2(pbw, pbh)
		b.font_size = pbs
		b.base_color = spec[2]
		b.visible = _paused
		b.clicked.connect(spec[3])
		_ui_layer.add_child(b)
		_pause_buttons.append(b)

	# Early-end 61-point prompt buttons
	var prw: float = roundf(230.0 + 50.0 * pf)
	var prh: float = roundf(60.0 + 10.0 * pf)
	var prs: int = int(roundf(24.0 + 5.0 * pf))
	var pry: float = roundf(440.0 + 18.0 * pf)
	if portrait:
		prw = 300.0
		prh = 88.0
		prs = 30
		pry = _prompt_panel_rect().position.y + 226.0
	var b_end := StyledButton.new()
	b_end.label = Locales.t("PROMPT_END_NOW")
	b_end.position = Vector2(640.0 - prw - 20.0 + ox, pry + oy)
	b_end.size = Vector2(prw, prh)
	b_end.font_size = prs
	b_end.base_color = Color(0.45, 0.07, 0.10)
	b_end.visible = not _prompt_data.is_empty()
	b_end.clicked.connect(func(): _choose_prompt("end"))
	_ui_layer.add_child(b_end)
	_prompt_buttons.append(b_end)

	var b_cont := StyledButton.new()
	b_cont.label = Locales.t("PROMPT_PLAY_OUT")
	b_cont.position = Vector2(640.0 + 20.0 + ox, pry + oy)
	b_cont.size = Vector2(prw, prh)
	b_cont.font_size = prs
	b_cont.base_color = Color(0.16, 0.38, 0.20)
	b_cont.visible = not _prompt_data.is_empty()
	b_cont.clicked.connect(func(): _choose_prompt("continue"))
	_ui_layer.add_child(b_cont)
	_prompt_buttons.append(b_cont)


func _set_paused(on: bool) -> void:
	_paused = on
	for b in _pause_buttons:
		b.visible = on
	_ui_layer.queue_redraw()


func _choose_prompt(choice: String) -> void:
	_prompt_choice = choice
	for b in _prompt_buttons:
		b.visible = false
	_prompt_choice_made.emit()


## Phone portrait. Top to bottom: HUD bar; deck + opponent (partner in 2 vs 2) + their pile;
## the table (trick cards, plus the two side opponents in 2 vs 2); status row; utility band
## (tracker chip, your pile); your hand. Everything is anchored to the visible screen edges,
## and the table absorbs whatever height the phone has to spare.
func _make_layout_portrait(n: int) -> Dictionary:
	var lf := LayoutMetrics.left
	var rt := LayoutMetrics.right
	var top := LayoutMetrics.top
	var bot := LayoutMetrics.bottom
	var k: float = clampf((LayoutMetrics.height - 1240.0) / 240.0, 0.0, 1.0)
	# Card-name pills sit above the hand and trick cards, so they need their own room.
	var tip: float = roundf(60.0 + 4.0 * k) if AppSettings.card_tooltip_enabled else 0.0

	# Bottom up: hand, utility band, status row.
	var hand_w := floorf(184.0 + 24.0 * k)
	var hand_h := hand_w * RATIO
	var hand_step := roundf(hand_w * 1.085)
	var hand_margin := roundf(18.0 + 26.0 * k)
	var hand_y := bot - hand_margin - hand_h * 0.5
	var band_h := 124.0
	var band_bot := hand_y - hand_h * 0.5 - 30.0 - tip
	var band_top := band_bot - band_h
	var status_h := 60.0
	var status_y := band_top - 10.0 - status_h
	var pile_w := 72.0
	var pile_h := pile_w * RATIO
	var my_pile := Vector2(rt - 16.0 - pile_w * 0.5, band_top + band_h * 0.5)

	# Top down: HUD bar, then deck / opponent-or-partner / their pile.
	var bar_y := top + 10.0
	var bar_h := 100.0
	var y0 := bar_y + bar_h + 12.0
	var deck_w := floorf(100.0 + 20.0 * k)
	var deck_h := deck_w * RATIO
	# With tooltips on, the briscola card's pill sits above it, so the deck drops clear of the HUD bar.
	var deck_dy := 20.0 if tip > 0.0 else 0.0
	var deck := Vector2(lf + 22.0 + deck_w * 0.5, y0 + deck_dy + deck_h * 0.5)
	var their_pile := Vector2(rt - 16.0 - pile_w * 0.5, y0 + pile_h * 0.5)
	var zone_top := y0 + deck_dy + deck_h + 36.0
	var zone_bot := status_y - 6.0
	var zone_h := zone_bot - zone_top
	var tcy := (zone_top + zone_bot) * 0.5 + tip * 0.5

	var top_pw := 92.0
	var top_px := lf + 350.0
	var top_py := y0 + 56.0
	var opp_w := 76.0
	var opp_x := lf + 522.0
	var opp_y := y0 + 4.0 + opp_w * RATIO * 0.5

	var layout := {
		"n": n, "portrait": true, "tip_on": AppSettings.card_tooltip_enabled,
		"hand_w": hand_w, "hand_h": hand_h, "deck_w": deck_w, "deck_h": deck_h, "pile_w": pile_w, "pile_h": pile_h,
		"hud_l": lf + 16.0, "hud_scale": 1.35 + 0.15 * k, "trump_dx": roundf(deck_w * 0.56),
		"talk_btn_x": 0.0, "talk_menu_x": 0.0,
		"deck": deck, "piles": [Vector2.ZERO, my_pile, their_pile],
		"status_y": status_y, "status_h": status_h, "center_y": tcy - 24.0,
		"bar_y": bar_y, "bar_h": bar_h, "band_top": band_top, "band_bot": band_bot,
		"tracker_bottom": band_bot, "hint": hand_margin >= 36.0,
		"menu_rect": Rect2(rt - 16.0 - 112.0, bar_y + 6.0, 112.0, 88.0),
		"talk_rect": Rect2(rt - 16.0 - 196.0, status_y - 2.0, 196.0, 64.0),
	}

	if n == 2:
		# Leave headroom above the trick for the "takes the trick" toast.
		var trick_w := clampf(floorf((zone_h - tip - 70.0) / RATIO), 100.0, 230.0)
		var tdx := roundf(trick_w * 0.56)
		var trick2 := [Vector2(640.0 - tdx, tcy + 4.0), Vector2(640.0 + tdx, tcy - 4.0)]
		var trick2_r := [-0.06, 0.08]
		layout.merge({
			"trick_w": trick_w, "toast_y": tcy - trick_w * RATIO * 0.5 - tip - 44.0,
			"seats": {
				2: { "px": top_px, "py": top_py, "pw": top_pw, "name_sz": 24, "bmax": rt - 12.0 - (top_px + 58.0),
					"bx": rt - 12.0, "by": y0 + 26.0, "tx": top_px + 50.0, "ty": y0 + 50.0, "right": true },
			},
			"hand_pos": func(p: int, i: int, count: int) -> Array:
				var kk: float = float(i) - float(count - 1) * 0.5
				if p == HUMAN: return [Vector2(640.0 + kk * hand_step, hand_y), kk * 0.035, hand_w]
				return [Vector2(opp_x + kk * 44.0, opp_y), -kk * 0.035, opp_w],
			"trick_pos": func(_p: int, slot: int) -> Array:
				return [trick2[slot], trick2_r[slot]],
		})
		return layout

	# 2 vs 2: partner on top, opponents at the left and right edges of the table, trick as a cross.
	var trick_h4 := clampf((zone_h - tip - 16.0) / 1.6, 96.0 * RATIO, 144.0 * RATIO)
	var trick_w4 := floorf(trick_h4 / RATIO)
	var tdx4 := roundf(trick_w4 * 0.74)
	# Taller phones spread the cross vertically so the four cards overlap less.
	var tdy4 := roundf(clampf((zone_h - tip - trick_h4 - 16.0) * 0.5, trick_h4 * 0.30, trick_h4 * 0.58))
	var trick4 := [Vector2.ZERO, Vector2(640.0, tcy + tdy4), Vector2(640.0 + tdx4, tcy), Vector2(640.0, tcy - tdy4), Vector2(640.0 - tdx4, tcy)]
	var trick4_r := [0.0, -0.04, 0.10, 0.05, -0.09]
	var side_pw := 80.0
	var side_w := 60.0
	var side_step := 26.0
	var seat_top := zone_top + maxf(4.0, (zone_h - 304.0) * 0.35)
	var side_py := seat_top + 52.0
	var side_hand_y := side_py + 192.0
	var s4x := lf + 88.0
	var s2x := rt - 88.0
	layout.merge({
		"trick_w": trick_w4, "toast_y": tcy - tdy4 - trick_w4 * RATIO * 0.5 - tip - 44.0,
		"seats": {
			2: { "px": s2x, "py": side_py, "pw": side_pw, "name_sz": 20, "sub": "", "claim_w": 168.0, "bmax": s2x - s4x - 104.0,
				"bx": s2x - 52.0, "by": side_py - 34.0, "tx": s2x - 40.0, "ty": side_py - 8.0, "right": true },
			3: { "px": top_px, "py": top_py, "pw": top_pw, "name_sz": 24, "sub": Locales.t("PLAY_YOUR_PARTNER"), "bmax": rt - 12.0 - (top_px + 58.0),
				"bx": rt - 12.0, "by": y0 + 26.0, "tx": top_px + 50.0, "ty": y0 + 50.0, "right": true },
			4: { "px": s4x, "py": side_py, "pw": side_pw, "name_sz": 20, "sub": "", "claim_w": 168.0, "bmax": s2x - s4x - 104.0,
				"bx": s4x + 52.0, "by": side_py - 34.0, "tx": s4x + 40.0, "ty": side_py - 8.0, "right": false },
		},
		"human_bubble": { "bx": lf + 36.0, "by": status_y - 62.0, "tx": lf + 110.0, "ty": status_y - 6.0 },
		"hand_pos": func(p: int, i: int, count: int) -> Array:
			var kk: float = float(i) - float(count - 1) * 0.5
			if p == HUMAN: return [Vector2(640.0 + kk * hand_step, hand_y), kk * 0.035, hand_w]
			if p == 3:     return [Vector2(opp_x - kk * 44.0, opp_y), PI - kk * 0.06, opp_w]
			if p == 2:     return [Vector2(s2x, side_hand_y + kk * side_step), -PI * 0.5 + kk * 0.05, side_w]
			return [Vector2(s4x, side_hand_y - kk * side_step), PI * 0.5 + kk * 0.05, side_w],
		"trick_pos": func(p: int, _slot: int) -> Array:
			return [trick4[p], trick4_r[p]],
	})
	return layout


func _make_layout(n: int, has_match: bool) -> Dictionary:
	if LayoutMetrics.is_portrait:
		return _make_layout_portrait(n)
	if not LayoutMetrics.is_mobile:
		var deck_y: float = 304.0 if has_match else 284.0
		if n == 2:
			var hand_y := [0.0, 800.0 - CH * 0.5 - 26.0, CH * 0.5 + 22.0]
			var trick2 := [Vector2(572, 405), Vector2(708, 395)]
			var trick2_r := [-0.06, 0.08]
			return {
				"n": 2, "hand_w": CW, "hand_h": CH, "deck_w": CW, "deck_h": CH, "pile_w": CW, "pile_h": CH,
				"hud_l": 18.0, "hud_scale": 1.0, "trump_dx": 62.0, "talk_btn_x": 862.0, "talk_menu_x": 850.0,
				"deck": Vector2(190, 350),
				"piles": [Vector2.ZERO, Vector2(1120, 610), Vector2(1120, 190)],
				"status_y": 500.0, "toast_y": 290.0, "trick_w": CW,
				"seats": { 2: { "px": 958.0, "py": 100.0, "pw": 114.0 } },
				"hand_pos": func(p: int, i: int, count: int) -> Array:
					var k: float = float(i) - float(count - 1) * 0.5
					var r: float = k * 0.035 * (1.0 if p == HUMAN else -1.0)
					return [Vector2(640.0 + k * 134.0, hand_y[p]), r, CW],
				"trick_pos": func(_p: int, slot: int) -> Array:
					return [trick2[slot], trick2_r[slot]],
			}
		else:
			var sw := 78.0
			var trick4 := [Vector2.ZERO, Vector2(640, 470), Vector2(744, 400), Vector2(640, 330), Vector2(536, 400)]
			var trick4_r := [0.0, -0.04, 0.10, 0.05, -0.09]
			return {
				"n": 4, "hand_w": CW, "hand_h": CH, "deck_w": CW, "deck_h": CH, "pile_w": CW, "pile_h": CH,
				"hud_l": 18.0, "hud_scale": 1.0, "trump_dx": 62.0, "talk_btn_x": 862.0, "talk_menu_x": 850.0,
				"deck": Vector2(100, 300),
				"piles": [Vector2.ZERO, Vector2(1120, 610), Vector2(1120, 190)],
				"status_y": 180.0, "toast_y": 290.0, "trick_w": 100.0,
				"seats": {
					2: { "px": 924.0, "py": 232.0, "pw": 96.0, "bx": 1034.0, "by": 542.0, "tx": 924.0, "ty": 528.0, "right": true },
					3: { "px": 790.0, "py": 80.0,  "pw": 96.0, "bx": 850.0,  "by": 52.0,  "tx": 836.0, "ty": 70.0,  "right": false },
					4: { "px": 380.0, "py": 232.0, "pw": 96.0, "bx": 270.0,  "by": 542.0, "tx": 380.0, "ty": 528.0, "right": false },
				},
				"human_bubble": { "bx": 842.0, "by": 598.0, "tx": 832.0, "ty": 614.0 },
				"hand_pos": func(p: int, i: int, count: int) -> Array:
					var k: float = float(i) - float(count - 1) * 0.5
					if p == HUMAN: return [Vector2(640.0 + k * 134.0, 800.0 - CH * 0.5 - 26.0), k * 0.035, CW]
					if p == 3:     return [Vector2(640.0 - k * 42.0, 84.0), PI - k * 0.06, sw]
					if p == 2:     return [Vector2(924.0, 446.0 + k * 42.0), -PI * 0.5 + k * 0.05, sw]
					return [Vector2(380.0, 446.0 - k * 42.0), PI * 0.5 + k * 0.05, sw],
				"trick_pos": func(p: int, _slot: int) -> Array:
					return [trick4[p], trick4_r[p]],
			}

	# Mobile (Tablet & Phone)
	var pf := LayoutMetrics.phone_factor
	var ex := LayoutMetrics.extra_x
	var hud_scale := 1.14 + 0.20 * pf
	var hand_w := floorf(122.0 + (46.0 if n == 2 else 42.0) * pf)
	var hand_h := hand_w * RATIO
	var hand_step := roundf(hand_w * 1.14)
	var hand_y := 776.0 - hand_h * 0.5
	var deck_w := floorf(122.0 - 8.0 * pf) if has_match else floorf(122.0 + 10.0 * pf)
	var deck_h := deck_w * RATIO
	var pile_w := floorf(104.0 - 4.0 * pf)
	var pile_h := pile_w * RATIO
	var hud_l := roundf(18.0 - ex)
	var pile_x := roundf(1120.0 + ex)
	var trump_dx := roundf(deck_w * 0.56)
	var deck_y := roundf(308.0 + 14.0 * pf) if has_match else roundf(284.0 - 10.0 * pf)

	if n == 2:
		var opp_w := floorf(104.0 - 16.0 * pf)
		var opp_h := opp_w * RATIO
		var opp_y := 14.0 + opp_h * 0.5
		var opp_step := roundf(opp_w * 1.22)
		var trick_w := floorf(114.0 + 34.0 * pf)
		var trick_y := roundf(372.0 - 72.0 * pf)
		var trick_dx := roundf(trick_w * 0.62)
		var trick2 := [Vector2(640.0 - trick_dx, trick_y + 4.0), Vector2(640.0 + trick_dx, trick_y - 4.0)]
		var trick2_r := [-0.06, 0.08]
		return {
			"n": 2, "hand_w": hand_w, "hand_h": hand_h, "deck_w": deck_w, "deck_h": deck_h, "pile_w": pile_w, "pile_h": pile_h,
			"hud_l": hud_l, "hud_scale": hud_scale, "trump_dx": trump_dx, "talk_btn_x": 862.0, "talk_menu_x": 850.0,
			"deck": Vector2(roundf(hud_l + 148.0 + 24.0 * pf), deck_y),
			"piles": [Vector2.ZERO, Vector2(pile_x, 610), Vector2(pile_x, 190)],
			"status_y": roundf(498.0 - 64.0 * pf), "toast_y": roundf(290.0 + 18.0 * pf), "trick_w": trick_w,
			"seats": { 2: { "px": roundf(958.0 + ex * 0.45), "py": 100.0, "pw": roundf(114.0 + 10.0 * pf) } },
			"hand_pos": func(p: int, i: int, count: int) -> Array:
				var k: float = float(i) - float(count - 1) * 0.5
				if p == HUMAN: return [Vector2(640.0 + k * hand_step, hand_y), k * 0.035, hand_w]
				return [Vector2(640.0 + k * opp_step, opp_y), -k * 0.035, opp_w],
			"trick_pos": func(_p: int, slot: int) -> Array:
				return [trick2[slot], trick2_r[slot]],
		}
	else:
		var side_w := floorf(78.0 + 4.0 * pf)
		var trick_w := floorf(102.0 + 16.0 * pf)
		var trick_cy := roundf(392.0 - 42.0 * pf)
		var trick_dy := roundf(66.0 - 22.0 * pf)
		var trick_dx := roundf(104.0 + 16.0 * pf)
		var trick4 := [Vector2.ZERO, Vector2(640, trick_cy + trick_dy), Vector2(640 + trick_dx, trick_cy), Vector2(640, trick_cy - trick_dy), Vector2(640 - trick_dx, trick_cy)]
		var trick4_r := [0.0, -0.04, 0.10, 0.05, -0.09]
		var s2x := roundf(924.0 + ex * 0.85)
		var s4x := roundf(380.0 - ex * 0.15)
		var s3x := roundf(816.0 + ex * 0.62)
		var s3y := roundf(74.0 - 8.0 * pf)
		var side_py := roundf(226.0 - 16.0 * pf)
		var side_hand_y := roundf(438.0 - 14.0 * pf)
		var side_step := roundf(40.0 - 6.0 * pf)
		var side_by := roundf(536.0 - 16.0 * pf)
		var side_ty := roundf(522.0 - 16.0 * pf)
		var talk_btn_x := maxf(854.0, 640.0 + floorf(hand_step * 1.5) + 22.0)
		var talk_w := roundf(410.0 + 70.0 * pf)
		var talk_menu_x := minf(floorf(LayoutMetrics.right - talk_w - 18.0), maxf(850.0, talk_btn_x - 100.0))
		return {
			"n": 4, "hand_w": hand_w, "hand_h": hand_h, "deck_w": deck_w, "deck_h": deck_h, "pile_w": pile_w, "pile_h": pile_h,
			"hud_l": hud_l, "hud_scale": hud_scale, "trump_dx": trump_dx, "talk_btn_x": talk_btn_x, "talk_menu_x": talk_menu_x,
			"deck": Vector2(roundf(100.0 - ex * 0.80), deck_y),
			"piles": [Vector2.ZERO, Vector2(pile_x, 610), Vector2(pile_x, 190)],
			"status_y": roundf(184.0 - 30.0 * pf), "toast_y": roundf(284.0 - 26.0 * pf), "trick_w": trick_w,
			"seats": {
				2: { "px": s2x, "py": side_py, "pw": roundf(96.0 + 8.0 * pf), "bx": s2x + 110.0, "by": side_by, "tx": s2x, "ty": side_ty, "right": true },
				3: { "px": s3x, "py": s3y,     "pw": roundf(90.0 + 8.0 * pf), "bx": s3x + 60.0,  "by": s3y - 26.0, "tx": s3x + 46.0, "ty": s3y - 10.0, "right": false },
				4: { "px": s4x, "py": side_py, "pw": roundf(96.0 + 8.0 * pf), "bx": s4x - 110.0, "by": side_by, "tx": s4x, "ty": side_ty, "right": false },
			},
			"human_bubble": { "bx": talk_btn_x - 12.0, "by": 590.0, "tx": talk_btn_x - 22.0, "ty": 606.0 },
			"hand_pos": func(p: int, i: int, count: int) -> Array:
				var k: float = float(i) - float(count - 1) * 0.5
				if p == HUMAN: return [Vector2(640.0 + k * hand_step, hand_y), k * 0.035, hand_w]
				if p == 3:     return [Vector2(640.0 - k * 40.0, 76.0), PI - k * 0.06, side_w]
				if p == 2:     return [Vector2(s2x, side_hand_y + k * side_step), -PI * 0.5 + k * 0.05, side_w]
				return [Vector2(s4x, side_hand_y - k * side_step), PI * 0.5 + k * 0.05, side_w],
			"trick_pos": func(p: int, _slot: int) -> Array:
				return [trick4[p], trick4_r[p]],
		}


func _on_resize() -> void:
	if not is_inside_tree() or _game == null:
		return
	_L = _make_layout(_n, _match_st != null)
	_hud_layer.position = Vector2(LayoutMetrics.left, LayoutMetrics.top)
	_hud_layer.size = Vector2(LayoutMetrics.right - LayoutMetrics.left, LayoutMetrics.bottom - LayoutMetrics.top)
	_ui_layer.position = Vector2(LayoutMetrics.left, LayoutMetrics.top)
	_ui_layer.size = Vector2(LayoutMetrics.right - LayoutMetrics.left, LayoutMetrics.bottom - LayoutMetrics.top)
	_apply_seat_layout()
	_build_buttons()
	_refresh_tracker_rect()
	for p in range(1, _n + 1):
		_layout_hand(p, 0.01)
	if LayoutMetrics.is_portrait:
		# The portrait table moves with screen height and settings, so re-seat cards already played.
		for i in range(_game.table.size()):
			var entry: Dictionary = _game.table[i]
			var tsp_i: CardSprite = _sprites.get(entry["c"])
			if tsp_i != null:
				var tp: Array = _L["trick_pos"].call(entry["p"], i)
				tsp_i.animate_to(tp[0], tp[1], 0.01, true, float(_L["trick_w"]))
	if _sprites.has(_game.trump_card) and _trump_shown and not _game.deck.is_empty():
		var tsp: CardSprite = _sprites[_game.trump_card]
		tsp.position = Vector2(_L["deck"].x + _L["trump_dx"], _L["deck"].y)
		tsp.card_width = _L["deck_w"]
		tsp.queue_redraw()
	for sp in _sprites.values():
		if sp.pile_team > 0:
			var pile: Vector2 = _L["piles"][sp.pile_team]
			sp.position = pile
			sp.card_width = _L["pile_w"]
			sp.queue_redraw()

	if AppSettings.card_tooltip_enabled and _tooltip_layer != null:
		_tooltip_layer.queue_redraw()
	_deck_layer.queue_redraw()
	_hud_layer.queue_redraw()
	if _tooltip_layer != null:
		_tooltip_layer.queue_redraw()


func _new_sprite(c: int, pos: Vector2, rot: float, face_up: bool, w: float = -1.0) -> CardSprite:
	var sp := CardSprite.new()
	sp.setup(c, pos, rot, face_up, w if w > 0.0 else float(_L["deck_w"]))
	_sprites_layer.add_child(sp)
	_sprites[c] = sp
	return sp


func _to_top(sp: CardSprite) -> void:
	var parent := sp.get_parent()
	if parent != null:
		parent.move_child(sp, -1)


func _layout_hand(p: int, dur: float = 0.35) -> void:
	var hand: Array = _game.hands[p]
	var cnt: int = hand.size()
	for i in range(cnt):
		var c: int = hand[i]
		var sp: CardSprite = _sprites.get(c)
		if sp != null:
			var hp: Array = _L["hand_pos"].call(p, i, cnt)
			sp.animate_to(hp[0], hp[1], dur, p == HUMAN, hp[2])


func _name_of(p: int) -> String:
	return Locales.t("UI_YOU") if p == HUMAN else String(_seats[p]["name"])


func _can_talk() -> bool:
	return _n == 4 and _awaiting and not _paused and _prompt_data.is_empty() and not _game.spoke_this_trick(HUMAN)


func _wait_game(dur: float) -> void:
	var elapsed: float = 0.0
	while elapsed < dur and not _aborted:
		await get_tree().process_frame
		if not _aborted and not _paused:
			elapsed += _last_sdt


func _draw_from_deck(p: int, c: int) -> void:
	var is_trump: bool = (c == _game.trump_card and _game.deck.is_empty())
	var sp: CardSprite = _sprites.get(c)
	if not is_trump or sp == null:
		sp = _new_sprite(c, _L["deck"], 0.0, false)
	elif sp.get_parent() == _trump_layer:
		_trump_layer.remove_child(sp)
		_sprites_layer.add_child(sp)
	_to_top(sp)
	SfxManager.play("deal")
	_layout_hand(p, 0.45)
	_deck_layer.queue_redraw()
	_tracker_panel.queue_redraw()


func _ai_choose(p: int) -> int:
	var g_clone: GameState = _game.clone(true)
	var level := _level
	var n_p := _n
	var result_box := [0]
	var task_rng := RandomNumberGenerator.new()
	task_rng.seed = _rng.randi()

	_ai_task_id = WorkerThreadPool.add_task(func():
		if n_p == 4:
			result_box[0] = BriscolaAI4.choose(g_clone, p, level, task_rng)
		else:
			result_box[0] = BriscolaAI.choose(g_clone, p, level, task_rng)
	)

	var t0: int = Time.get_ticks_usec()
	while not WorkerThreadPool.is_task_completed(_ai_task_id):
		if _aborted:
			WorkerThreadPool.wait_for_task_completion(_ai_task_id)
			_ai_task_id = -1
			return 0
		await get_tree().process_frame
	WorkerThreadPool.wait_for_task_completion(_ai_task_id)
	_ai_task_id = -1

	var elapsed: float = float(Time.get_ticks_usec() - t0) / 1_000_000.0
	var min_t: float = float(AI_MIN_THINK.get(_level, 0.6))
	if elapsed < min_t:
		await _wait_game(min_t - elapsed)
	return int(result_box[0])


func _speak(p: int, kind: String) -> void:
	_game.say(p, kind)
	var txt: String = Talk.say_text(kind, DeckManager.current_id, _game.trump_suit)
	if p == HUMAN:
		_human_talk_bubble = { "text": txt, "t": 0.0, "dur": 3.4, "talk": true }
	else:
		_seats[p]["portrait"].talk(txt, 3.4)
		_refresh_live_claims()


func _refresh_live_claims() -> void:
	if _n != 4:
		return
	var tr_lbl := DeckManager.suit_name(_game.trump_suit)
	for p in range(2, _n + 1):
		var claims := Talk.live_claims(_game, p, DeckManager.current_id)
		var pt: PortraitNode = _seats[p]["portrait"]
		pt.live_claim_text = "" if claims.is_empty() else (Locales.t("PLAY_HOLDS_TRUMP") % [" & ".join(claims), tr_lbl])


func _human_choose() -> int:
	if _main.autoplay_speed > 0.0:
		await _wait_game(0.3)
		if _aborted:
			return 0
		if _n == 4:
			var i: int = BriscolaAI4.medium(_game, HUMAN)
			var kind: String = BriscolaAI4.speak(_game, HUMAN, i, "medium", _rng)
			if not kind.is_empty():
				_speak(HUMAN, kind)
				await _wait_game(0.8)
			return i
		return BriscolaAI.medium(_game, HUMAN)

	var now_sec: float = float(Time.get_ticks_msec()) / 1000.0
	if _buffered_card > 0 and (now_sec - _buffered_at) <= 0.35:
		var idx: int = _game.hands[HUMAN].find(_buffered_card)
		if idx != -1:
			_buffered_card = 0
			return idx
	_buffered_card = 0
	_awaiting = true
	_human_choice = -1
	_talk_btn.visible = _can_talk()
	_hud_layer.queue_redraw()
	while _human_choice < 0 and not _aborted:
		await _human_choice_made
	_awaiting = false
	_talk_open = false
	_talk_btn.visible = false
	_ui_layer.queue_redraw()
	return maxi(0, _human_choice)


func _ask_end_early() -> String:
	_prompt_data = { "winner": 1 if _game.scores[1] > 60 else 2, "t": 0.0 }
	for b in _prompt_buttons:
		b.visible = true
	_ui_layer.queue_redraw()
	if _main.autoplay_speed > 0.0:
		await _wait_game(1.0)
		_prompt_data = {}
		for b in _prompt_buttons:
			b.visible = false
		return "end"
	_prompt_choice = ""
	while _prompt_choice.is_empty() and not _aborted:
		await _prompt_choice_made
	var ch_out := _prompt_choice
	_prompt_data = {}
	_prompt_choice = ""
	_ui_layer.queue_redraw()
	return ch_out


func _play_card(p: int, idx: int) -> void:
	var slot: int = _game.table.size()
	var c: int = _game.play(p, idx)
	var sp: CardSprite = _sprites[c]
	sp.lift = 0.0
	sp.glow_color = Color(0, 0, 0, 0)
	sp.queue_redraw()
	_to_top(sp)
	var tp: Array = _L["trick_pos"].call(p, slot)
	sp.animate_to(tp[0], tp[1], 0.38, true, float(_L["trick_w"]))
	_layout_hand(p, 0.35)
	_refresh_live_claims()
	_tracker_panel.queue_redraw()
	await _wait_game(0.26)
	if _aborted:
		return
	SfxManager.play("play")
	await _wait_game(0.14)


func _react_to_trick(w: int, pts: int, played_map: Dictionary) -> void:
	var wt: int = GameState.team_of(w)
	var speaker: int
	if w != HUMAN:
		speaker = w
	else:
		var losers: Array[int] = []
		for p in range(2, _n + 1):
			if GameState.team_of(p) != wt:
				losers.append(p)
		speaker = losers[_rng.randi_range(0, losers.size() - 1)]

	for p in range(2, _n + 1):
		var pt: PortraitNode = _seats[p]["portrait"]
		var mine: int = GameState.team_of(p)
		pt.trick(pts if wt == mine else -pts, _game.scores[mine] - _game.scores[3 - mine])
		var quiet: bool = (p != speaker)
		if wt == mine:
			var wc: int = played_map[w]
			var trumped_load: bool = false
			if Cards.suit(wc) == _game.trump_suit:
				for q in played_map.keys():
					var qc: int = played_map[q]
					if GameState.team_of(q) != mine and Cards.suit(qc) != _game.trump_suit and Cards.points(qc) >= 10:
						trumped_load = true
			if trumped_load and (p == w or _n == 2):
				pt.event("briscola", quiet)
			elif pts >= 10:
				pt.event("bigWin", quiet)
		elif pts >= 10:
			pt.event("bigLoss", quiet)


func _run_flow() -> void:
	var first: int = (_game.dealer % _n) + 1
	_status_kind = "shuffling"
	_status_seat = 0
	_hud_layer.queue_redraw()
	SfxManager.play("shuffle")
	await _wait_game(1.3)
	if _aborted: return

	_status_kind = "dealing"
	_status_seat = 0
	_hud_layer.queue_redraw()
	for k in range(3):
		for j in range(_n):
			var p: int = ((first - 1 + j) % _n) + 1
			var c: int = _game.hands[p][k]
			var sp := _new_sprite(c, _L["deck"], 0.0, false)
			var hp: Array = _L["hand_pos"].call(p, k, 3)
			sp.animate_to(hp[0], hp[1], 0.4, p == HUMAN, hp[2])
			SfxManager.play("deal")
			await _wait_game(0.1 if _n == 4 else 0.14)
			if _aborted: return

	# Reveal face-up briscola tucked under deck
	var tsp := CardSprite.new()
	tsp.setup(_game.trump_card, _L["deck"], 0.0, false, float(_L["deck_w"]))
	_trump_layer.add_child(tsp)
	_sprites[_game.trump_card] = tsp
	tsp.animate_to(Vector2(_L["deck"].x + float(_L["trump_dx"]), _L["deck"].y), PI * 0.5, 0.5, true, float(_L["deck_w"]))
	await _wait_game(0.3)
	if _aborted: return
	SfxManager.play("play", 0.6)
	await _wait_game(0.55)
	if _aborted: return

	_trump_shown = true
	_deck_layer.queue_redraw()
	_tracker_panel.queue_redraw()
	var trump_nm := DeckManager.suit_name(_game.trump_suit)
	var trump_gloss := DeckManager.suit_name_gloss(_game.trump_suit)
	var briscola_toast := (Locales.t("PLAY_TOAST_BRISCOLA_NO_GLOSS") % trump_nm) if trump_gloss.is_empty() else (Locales.t("PLAY_TOAST_BRISCOLA") % [trump_nm, trump_gloss])
	_toast_layer.push_toast(briscola_toast, Vector2(640, float(_L.get("center_y", 400.0))), GOLD)
	var greeter: int = _rng.randi_range(2, _n)
	for p in range(2, _n + 1):
		_seats[p]["portrait"].event("start", p != greeter)
	await _wait_game(0.6)
	if _aborted: return

	while not _game.is_over() and not _aborted:
		while _game.table.size() < _n and not _aborted:
			var p: int = _game.turn
			var leading: bool = _game.table.is_empty()
			if p == HUMAN:
				if leading:
					_status_kind = "your_lead"
				elif _n == 2:
					_status_kind = "your_turn_answer"
				else:
					_status_kind = "your_turn"
				_status_seat = 0
				_hud_layer.queue_redraw()
				var chosen: int = await _human_choose()
				if _aborted: return
				await _play_card(p, chosen)
			else:
				var seat: Dictionary = _seats[p]
				_status_kind = "thinking"
				_status_seat = p
				_thinking_seat = p
				seat["portrait"].set_base("thinking")
				_hud_layer.queue_redraw()
				var chosen_ai: int = await _ai_choose(p)
				if _aborted: return
				_thinking_seat = 0
				seat["portrait"].set_base("neutral")
				if _n == 4:
					var kind: String = BriscolaAI4.speak(_game, p, chosen_ai, _level, _rng)
					if not kind.is_empty():
						_speak(p, kind)
						await _wait_game(1.0)
						if _aborted: return
				await _play_card(p, chosen_ai)
			if _aborted: return

		_status_kind = ""
		_status_seat = 0
		_hud_layer.queue_redraw()
		await _wait_game(0.45)
		if _aborted: return

		var trick_cards: Array[int] = []
		var played_map: Dictionary = {}
		for e in _game.table:
			trick_cards.append(e["c"])
			played_map[e["p"]] = e["c"]
		var win_card: int = _game.trick_winner_card()
		var res := _game.resolve()
		var w: int = res["winner"]
		var pts: int = res["points"]
		var wt: int = GameState.team_of(w)

		_highlight_card = win_card
		_sprites[win_card].glow_color = Color(1.0, 0.85, 0.3, 0.95)
		_sprites[win_card].queue_redraw()
		_react_to_trick(w, pts, played_map)

		var msg: String
		if w == HUMAN:
			msg = (Locales.t("PLAY_YOU_TAKE_TRICK_PTS") % pts) if pts > 0 else Locales.t("PLAY_YOU_TAKE_TRICK")
		else:
			msg = (Locales.t("PLAY_OPP_TAKES_TRICK_PTS") % [_name_of(w), pts]) if pts > 0 else (Locales.t("PLAY_OPP_TAKES_TRICK") % _name_of(w))
		_toast_layer.push_toast(msg, Vector2(640, float(_L["toast_y"])), TEAM_COL[wt])
		await _wait_game(0.9)
		if _aborted: return

		_sprites[win_card].glow_color = Color(0, 0, 0, 0)
		_sprites[win_card].queue_redraw()
		_highlight_card = 0

		# Sweep trick into winning side's pile
		var pile: Vector2 = _L["piles"][wt]
		for c in trick_cards:
			var sp: CardSprite = _sprites[c]
			sp.glow_color = Color(0, 0, 0, 0)
			sp.lift = 0.0
			sp.queue_redraw()
			_to_top(sp)
			var jitter := Vector2(_rng.randf_range(-6.0, 6.0), _rng.randf_range(-6.0, 6.0))
			sp.animate_to(pile + jitter, _rng.randf_range(-0.15, 0.15), 0.45, false, float(_L["pile_w"]), "in_out_cubic")
			sp.pile_team = wt
		SfxManager.play("sweep")
		await _wait_game(0.5)
		if _aborted: return

		_shown_scores[wt] = _game.scores[wt]
		_hud_layer.queue_redraw()

		if not _decided and (_game.scores[1] > 60 or _game.scores[2] > 60) and not _game.is_over():
			_decided = true
			_status_kind = ""
			_status_seat = 0
			_hud_layer.queue_redraw()
			var win_team: int = 1 if _game.scores[1] > 60 else 2
			var speaker: int = _rng.randi_range(2, _n)
			for p in range(2, _n + 1):
				_seats[p]["portrait"].event("gameWon" if GameState.team_of(p) == win_team else "gameLost", p != speaker)
			var ans := await _ask_end_early()
			if _aborted: return
			if ans == "end":
				break

		var draws := _game.draw_phase()
		for d in draws:
			_draw_from_deck(d["p"], d["c"])
			await _wait_game(0.16 if _n == 4 else 0.22)
			if _aborted: return
		if not draws.is_empty():
			if _game.deck.is_empty():
				_toast_layer.push_toast(Locales.t("PLAY_DECK_EMPTY"), Vector2(640, float(_L.get("center_y", 400.0))), CREAM)
			await _wait_game(0.3)

	if _aborted:
		return
	await _wait_game(0.6)
	if _aborted:
		return

	var r: int = _game.result()
	var outcome := "w" if r == 1 else ("l" if r == 2 else "d")
	if _main.autoplay_speed <= 0.0:
		StatsManager.record(StatsManager.key(_level, _n), outcome)
	if _match_st != null:
		_match_st.record(r)
	_main.switch_scene("result", { "game": _game, "level": _level, "n": _n, "seats": _seats, "match": _match_st })


func _process(dt: float) -> void:
	if _paused:
		_last_sdt = 0.0
		return

	if not _human_talk_bubble.is_empty():
		_human_talk_bubble["t"] = float(_human_talk_bubble["t"]) + dt
		if float(_human_talk_bubble["t"]) > float(_human_talk_bubble["dur"]):
			_human_talk_bubble = {}
		_hud_layer.queue_redraw()

	if _awaiting or _paused or not _prompt_data.is_empty() or _talk_open:
		_fast_touch_id = -1

	var touch_fast: bool = LayoutMetrics.is_mobile and not _awaiting and _prompt_data.is_empty() and not _talk_open and _fast_touch_id != -1
	var key_fast: bool = Input.is_key_pressed(KEY_SPACE) and not _talk_open
	var speed: float = 4.0 if (key_fast or touch_fast) else 1.0
	if _main != null and _main.autoplay_speed > 0.0:
		speed = _main.autoplay_speed
	var sdt: float = dt * speed
	_last_sdt = sdt

	for sp in _sprites.values():
		sp.step_animation(sdt)
	_toast_layer.step(sdt)

	if not _prompt_data.is_empty():
		_prompt_data["t"] = float(_prompt_data["t"]) + dt
		_ui_layer.queue_redraw()

	if _thinking_seat > 0:
		_hud_layer.queue_redraw()

	# Hover lift on human hand
	var ptr_pos: Vector2 = _hover_touch_pos if (LayoutMetrics.is_mobile and _hover_touch_id != -1) else LayoutMetrics.to_playfield(get_viewport().get_mouse_position())
	if LayoutMetrics.is_mobile and _hover_touch_id == -1:
		_hover_index = -1
	else:
		_hover_index = _hovered_hand_index(ptr_pos, false)
	if _hover_index != _prev_hover_index:
		_prev_hover_index = _hover_index
		_hud_layer.queue_redraw()

	var hand: Array = _game.hands[HUMAN]
	for i in range(hand.size()):
		var sp: CardSprite = _sprites.get(hand[i])
		if sp != null:
			var tgt: float = 1.0 if _hover_index == i else 0.0
			sp.lift += (tgt - sp.lift) * minf(1.0, dt * 14.0)
			if _awaiting and sp.lift > 0.5:
				sp.glow_color = Color(1.0, 0.95, 0.6, 0.8 * sp.lift)
			elif _highlight_card != sp.card_id:
				sp.glow_color = Color(0, 0, 0, 0)
			sp.queue_redraw()

	if AppSettings.card_tooltip_enabled and _tooltip_layer != null:
		_tooltip_layer.queue_redraw()


func _hovered_hand_index(pos: Vector2, ignore_awaiting: bool) -> int:
	if (not ignore_awaiting and not _awaiting) or _paused or _talk_open or not _prompt_data.is_empty():
		return -1
	var hand: Array = _game.hands[HUMAN]
	var hw: float = float(_L["hand_w"])
	var hh: float = float(_L["hand_h"])
	var pad_x: float = 14.0 if LayoutMetrics.is_mobile else 0.0
	var pad_top: float = 36.0 if LayoutMetrics.is_mobile else 30.0
	var pad_bot: float = 30.0 if LayoutMetrics.is_mobile else 0.0
	for i in range(hand.size() - 1, -1, -1):
		var sp: CardSprite = _sprites.get(hand[i])
		if sp != null and absf(pos.x - sp.position.x) <= hw * 0.5 + pad_x and pos.y >= sp.position.y - hh * 0.5 - pad_top and pos.y <= sp.position.y + hh * 0.5 + pad_bot:
			return i
	return -1


func _talk_geom() -> Dictionary:
	var pf := LayoutMetrics.phone_factor
	if LayoutMetrics.is_portrait:
		# Full-width sheet with finger-sized rows, ending just above the Talk button's row
		# (or above the tracker while that is open) so neither button sits on top of it.
		var sheet_bot: float = float(_L["status_y"]) - 10.0
		if AppSettings.tracker_enabled and _tracker_panel != null:
			sheet_bot = minf(sheet_bot, _tracker_panel.position.y + LayoutMetrics.top - 10.0)
		var p_head: float = 58.0
		var p_row: float = roundf(clampf((sheet_bot - (LayoutMetrics.top + 126.0) - p_head - 10.0) / float(Talk.KINDS.size()), 64.0, 86.0))
		var p_h: float = p_head + float(Talk.KINDS.size()) * p_row + 10.0
		return {
			"x": LayoutMetrics.left + 16.0, "y": sheet_bot - p_h, "w": LayoutMetrics.width - 32.0, "h": p_h,
			"row_h": p_row, "head": p_head, "sz_t": 24, "sz_s": 20, "sz_num": 28, "sz_sub": 21,
			"sub_dy": 35.0, "row_pad": 4.0, "num_x": 20.0, "txt_x": 58.0,
		}
	var tw: float = roundf(410.0 + 70.0 * pf)
	var tr: float = roundf((50.0 if LayoutMetrics.is_mobile else 42.0) + 10.0 * pf)
	var tx: float = float(_L["talk_menu_x"])
	var th: float = 44.0 + float(Talk.KINDS.size()) * tr + 8.0
	var ty: float = 690.0 - th
	return {
		"x": tx, "y": ty, "w": tw, "h": th, "row_h": tr, "head": 44.0,
		"sz_t": int(roundf(16.0 + 4.0 * pf)), "sz_s": int(roundf(13.0 + 3.0 * pf)),
		"sz_num": int(roundf(17.0 + 4.0 * pf)), "sz_sub": int(roundf(13.0 + 3.0 * pf)),
		"sub_dy": roundf(20.0 + 4.0 * pf), "row_pad": 6.0 if LayoutMetrics.is_mobile else 2.0,
		"num_x": 14.0, "txt_x": 40.0,
	}


func _hovered_talk_row(pos: Vector2) -> int:
	if not _talk_open:
		return -1
	var tg := _talk_geom()
	if pos.x < tg["x"] or pos.x > tg["x"] + tg["w"]:
		return -1
	var k: int = int(floorf((pos.y - (float(tg["y"]) + float(tg["head"]))) / float(tg["row_h"])))
	if k >= 0 and k < Talk.KINDS.size():
		return k
	return -1


func _choose_talk(k: int) -> bool:
	if k >= 0 and k < Talk.KINDS.size() and _can_talk():
		var kind := Talk.KINDS[k]
		if Talk.allowed(_game, HUMAN, kind):
			_speak(HUMAN, kind)
			_talk_open = false
			_talk_btn.visible = _can_talk()
			_ui_layer.queue_redraw()
			_hud_layer.queue_redraw()
			return true
	return false


func _on_table_input(event: InputEvent) -> void:
	var pos_pf := Vector2.ZERO
	var pressed := false
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		pos_pf = event.position + Vector2(LayoutMetrics.left, LayoutMetrics.top)
		pressed = event.pressed
		if not pressed:
			return
	elif event is InputEventScreenTouch:
		pos_pf = event.position + Vector2(LayoutMetrics.left, LayoutMetrics.top)
		if event.pressed:
			_hover_touch_id = event.index
			_hover_touch_pos = pos_pf
			if not _paused and _prompt_data.is_empty() and not _talk_open and not _awaiting:
				var on_card: bool = _trump_shown and _thinking_seat == 0 and _hovered_hand_index(pos_pf, true) != -1
				if not on_card:
					_fast_touch_id = event.index
			pressed = true
		else:
			if _hover_touch_id == event.index:
				_hover_touch_id = -1
			if _fast_touch_id == event.index:
				_fast_touch_id = -1
			return
	elif event is InputEventScreenDrag and event.index == _hover_touch_id:
		_hover_touch_pos = event.position + Vector2(LayoutMetrics.left, LayoutMetrics.top)
		return
	else:
		return

	if _paused:
		var pr := _pause_panel_rect()
		if not pr.has_point(pos_pf):
			_set_paused(false)
			_ui_layer.accept_event()
		return

	if not _prompt_data.is_empty():
		return

	if _can_talk() and _talk_open:
		var k: int = _hovered_talk_row(pos_pf)
		if k != -1:
			_choose_talk(k)
		else:
			_talk_open = false
			_ui_layer.queue_redraw()
		_ui_layer.accept_event()
		return

	if _awaiting:
		var idx: int = _hovered_hand_index(pos_pf, false)
		if idx != -1:
			_human_choice = idx
			_human_choice_made.emit()
			_ui_layer.accept_event()
	elif _trump_shown and _thinking_seat == 0:
		var idx2: int = _hovered_hand_index(pos_pf, true)
		if idx2 != -1:
			_buffered_card = _game.hands[HUMAN][idx2]
			_buffered_at = float(Time.get_ticks_msec()) / 1000.0


func handle_key(key: Key) -> bool:
	if _paused:
		if key == KEY_ESCAPE:
			_set_paused(false)
			return true
		return false
	if key == KEY_ESCAPE:
		if _talk_open:
			_talk_open = false
			_ui_layer.queue_redraw()
		else:
			_set_paused(true)
		return true
	if not _prompt_data.is_empty():
		if key == KEY_ENTER or key == KEY_KP_ENTER:
			_choose_prompt("end")
			return true
		if key == KEY_P:
			_choose_prompt("continue")
			return true
		return false
	if key == KEY_C:
		AppSettings.toggle_tracker()
		return true
	if key == KEY_Q:
		AppSettings.toggle_quips()
		return true
	if key == KEY_T and _can_talk():
		_talk_open = not _talk_open
		_ui_layer.queue_redraw()
		return true
	if _talk_open:
		var k_idx: int = -1
		if key >= KEY_1 and key <= KEY_7:
			k_idx = int(key - KEY_1)
		if k_idx != -1:
			_choose_talk(k_idx)
			return true
		return false
	if _awaiting:
		var c_idx: int = -1
		if key >= KEY_1 and key <= KEY_3:
			c_idx = int(key - KEY_1)
		if c_idx >= 0 and c_idx < _game.hands[HUMAN].size():
			_human_choice = c_idx
			_human_choice_made.emit()
			return true
	return false


## Portrait: panel behind the "you've reached 61" prompt, centred on the visible screen.
func _prompt_panel_rect() -> Rect2:
	var cy: float = (LayoutMetrics.top + LayoutMetrics.bottom) * 0.5
	return Rect2(LayoutMetrics.left + 16.0, cy - 170.0, LayoutMetrics.width - 32.0, 340.0)


## Portrait: the status pill sits above the utility band, or above the tracker while it is open.
func _portrait_status_y() -> float:
	var sy: float = float(_L["status_y"])
	if AppSettings.tracker_enabled and _tracker_panel != null:
		sy = minf(sy, _tracker_panel.position.y + LayoutMetrics.top - 10.0 - float(_L["status_h"]))
	return sy


func _pause_panel_rect() -> Rect2:
	var pf := LayoutMetrics.phone_factor
	if LayoutMetrics.is_portrait:
		var cy: float = (LayoutMetrics.top + LayoutMetrics.bottom) * 0.5
		return Rect2(640.0 - 240.0, cy - 224.0, 480.0, 448.0)
	var pw: float = roundf(360.0 + 80.0 * pf)
	var ph: float = roundf(350.0 + 50.0 * pf)
	var py: float = roundf(260.0 - 20.0 * pf)
	return Rect2(640.0 - pw * 0.5, py, pw, ph)


func _draw_deck() -> void:
	if _game == null:
		return
	var dx: float = _L["deck"].x
	var dy: float = _L["deck"].y
	var dw: float = float(_L["deck_w"])
	var dh: float = float(_L["deck_h"])
	var n_rem: int = _game.deck.size()
	if _trump_shown:
		n_rem -= 1
	n_rem = maxi(0, n_rem)
	var layers: int = ceili(float(n_rem) / 3.0)
	var back_tex := DeckManager.get_back()
	var soft_tex := DeckManager.get_soft_card_tex()
	for i in range(layers):
		var px: float = dx - float(i) * 0.6
		var py: float = dy - float(i) * 1.2
		var card_rect := Rect2(px - dw * 0.5, py - dh * 0.5, dw, dh)
		if i == 0:
			var sh_rect := Rect2(card_rect.position + Vector2(3.0, 5.0), card_rect.size)
			if soft_tex != null:
				_deck_layer.draw_texture_rect(soft_tex, DeckManager.shadow_card_rect(sh_rect), false, Color(0, 0, 0, 0.36))
			else:
				DrawUtils.draw_round_rect_fill(_deck_layer, sh_rect, 10.0, Color(0, 0, 0, 0.28))
		if back_tex != null:
			_deck_layer.draw_texture_rect(back_tex, DeckManager.padded_card_rect(card_rect), false)

	var remain: int = _game.deck.size()
	if remain > 0:
		var font := DrawUtils.ui_font()
		var label_y: float = dy + dh * 0.5 + (8.0 if LayoutMetrics.is_mobile else 26.0)
		var lsz: int = int(roundf((20.0 if LayoutMetrics.is_mobile else 18.0) + 6.0 * LayoutMetrics.phone_factor))
		var lbl := Locales.tn("PLAY_CARDS_LEFT", "PLAY_CARDS_LEFT_PLURAL", remain) % remain
		DrawUtils.draw_text_fit(_deck_layer, font, lsz, lbl, Rect2(dx + 20.0 - 110.0, label_y, 220.0, 30.0), CREAM, true, 12)


## Text for the status pill: the base status, animated "thinking" dots, or the hovered card.
func _status_line() -> String:
	if _thinking_seat > 0:
		var dots: int = int(float(Time.get_ticks_msec()) / 333.0) % 4
		return (Locales.t("PLAY_STATUS_THINKING") % _name_of(_thinking_seat)) + ".".repeat(dots)
	if _awaiting and _hover_index >= 0 and _hover_index < _game.hands[HUMAN].size():
		var hc: int = _game.hands[HUMAN][_hover_index]
		var hpts: int = Cards.points(hc)
		var pts_part := (" " + (Locales.t("PLAY_PTS_PARENS") % hpts)) if hpts > 0 else ""
		var tr_part := (" · " + Locales.t("PLAY_BRISCOLA_WORD")) if Cards.suit(hc) == _game.trump_suit else ""
		return Locales.t("PLAY_HOVER_CARD") % [DeckManager.card_name(hc), pts_part, tr_part]
	match _status_kind:
		"shuffling": return Locales.t("PLAY_STATUS_SHUFFLING")
		"dealing": return Locales.t("PLAY_STATUS_DEALING")
		"your_lead": return Locales.t("PLAY_STATUS_YOUR_LEAD")
		"your_turn_answer": return Locales.t("PLAY_STATUS_ANSWER") % _name_of(2)
		"your_turn": return Locales.t("PLAY_STATUS_YOUR_TURN")
		"thinking":
			if _status_seat > 0:
				return (Locales.t("PLAY_STATUS_THINKING") % _name_of(_status_seat)) + "..."
	return ""


## Phone portrait HUD: Briscola + match chips in the top bar, scores beside the two piles,
## a full-width status pill above the utility band.
func _draw_hud_portrait() -> void:
	var ox: float = -LayoutMetrics.left
	var oy: float = -LayoutMetrics.top
	var font := DrawUtils.ui_font()
	var dir := DrawUtils.text_dir()
	var fill := Color(0.03, 0.08, 0.05, 0.78)
	var line := Color(0.86, 0.68, 0.28, 0.85)
	var bar_y: float = float(_L["bar_y"]) + oy
	var bar_h: float = float(_L["bar_h"])
	var menu_x: float = (_L["menu_rect"] as Rect2).position.x + ox

	# Briscola chip
	var bw: float = 252.0
	var br := Rect2(16.0, bar_y, bw, bar_h)
	DrawUtils.draw_round_rect_fill(_hud_layer, br, 12.0, fill)
	DrawUtils.draw_round_rect_line(_hud_layer, br, 12.0, line, 2.0)
	var icon_tex := DeckManager.get_suit_icon(_game.trump_suit)
	if icon_tex != null:
		_hud_layer.draw_texture_rect(icon_tex, Rect2(br.position.x + 12.0, bar_y + (bar_h - 60.0) * 0.5, 60.0, 60.0), false)
	var tx: float = br.position.x + 82.0
	var chip_tw: float = bw - 82.0 - 12.0
	var badge_sz: int = DrawUtils.fit_font_size(font, Locales.t("PLAY_BRISCOLA_BADGE"), 20, chip_tw, 14)
	_hud_layer.draw_string(font, Vector2(tx, bar_y + 8.0 + font.get_ascent(badge_sz)), Locales.t("PLAY_BRISCOLA_BADGE"), HORIZONTAL_ALIGNMENT_LEFT, -1, badge_sz, GOLD, DrawUtils.TEXT_JST, dir)
	var suit_nm: String = DeckManager.suit_name(_game.trump_suit)
	var suit_gloss: String = DeckManager.suit_name_gloss(_game.trump_suit)
	var suit_sz: int = DrawUtils.fit_font_size(font, suit_nm, 34, chip_tw, 22)
	if suit_gloss.is_empty():
		var mid_y: float = bar_y + 34.0 + (bar_h - 42.0 - font.get_height(suit_sz)) * 0.5 + font.get_ascent(suit_sz)
		_hud_layer.draw_string(font, Vector2(tx, mid_y), suit_nm, HORIZONTAL_ALIGNMENT_LEFT, -1, suit_sz, CREAM)
	else:
		_hud_layer.draw_string(font, Vector2(tx, bar_y + 26.0 + (font.get_height(34) - font.get_height(suit_sz)) * 0.5 + font.get_ascent(suit_sz)), suit_nm, HORIZONTAL_ALIGNMENT_LEFT, -1, suit_sz, CREAM)
		var g_sz: int = DrawUtils.fit_font_size(font, suit_gloss, 20, chip_tw, 14)
		_hud_layer.draw_string(font, Vector2(tx, bar_y + 64.0 + font.get_ascent(g_sz)), suit_gloss, HORIZONTAL_ALIGNMENT_LEFT, -1, g_sz, DIM, DrawUtils.TEXT_JST, dir)

	# Match chip
	if _match_st != null:
		var mx: float = br.end.x + 10.0
		var mw: float = menu_x - 10.0 - mx
		var mr := Rect2(mx, bar_y, mw, bar_h)
		DrawUtils.draw_round_rect_fill(_hud_layer, mr, 12.0, fill)
		DrawUtils.draw_round_rect_line(_hud_layer, mr, 12.0, line, 2.0)
		var gm_txt := Locales.t("PLAY_MATCH_GAME_FMT") % [MatchState.label(_match_st.best_of), _match_st.game_no()]
		DrawUtils.draw_text_fit(_hud_layer, font, 22, gm_txt, Rect2(mx + 8.0, bar_y + 8.0, mw - 16.0, 30.0), GOLD, false, 14)
		var us := Locales.t("UI_US") if _n == 4 else Locales.t("UI_YOU")
		var them: String = Locales.t("UI_THEM") if _n == 4 else String(PortraitNode.SHORT.get(_seats[2]["portrait"].level, _name_of(2)))
		var row_y: float = bar_y + 46.0
		var score_txt := "%d – %d" % [_match_st.wins[1], _match_st.wins[2]]
		var score_w: float = font.get_string_size(score_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 32).x
		DrawUtils.draw_text_centered(_hud_layer, font, 32, score_txt, Rect2(mx, row_y, mw, 44.0), GOLD, true)
		var side_w: float = maxf(24.0, (mw - score_w) * 0.5 - 20.0)
		var us_sz: int = DrawUtils.fit_font_size(font, us, 24, side_w, 13)
		_hud_layer.draw_string(font, Vector2(mx + 12.0, row_y + (44.0 - font.get_height(us_sz)) * 0.5 + font.get_ascent(us_sz)), us, HORIZONTAL_ALIGNMENT_LEFT, -1, us_sz, CREAM, DrawUtils.TEXT_JST, dir)
		var them_sz: int = DrawUtils.fit_font_size(font, them, 24, side_w, 13)
		_hud_layer.draw_string(font, Vector2(mx + 12.0, row_y + (44.0 - font.get_height(them_sz)) * 0.5 + font.get_ascent(them_sz)), them, HORIZONTAL_ALIGNMENT_RIGHT, mw - 24.0, them_sz, CREAM, DrawUtils.TEXT_JST, dir)

	# Capture piles & scores: theirs under the pile (top right), yours to the left of the pile (above the hand).
	var pw: float = float(_L["pile_w"])
	var ph: float = float(_L["pile_h"])
	var right_x: float = _hud_layer.size.x - 14.0
	for t_i in range(1, 3):
		var pc: Vector2 = _L["piles"][t_i] + Vector2(ox, oy)
		if _game.captured[t_i].is_empty():
			DrawUtils.draw_round_rect_line(_hud_layer, Rect2(pc.x - pw * 0.5, pc.y - ph * 0.5, pw, ph), 8.0, Color(1, 1, 1, 0.14), 2.0)
		var pts_txt := Locales.t("PLAY_PTS_FMT") % _shown_scores[t_i]
		if t_i == 2:
			var lbl: String = Locales.t("UI_OPPONENTS") if _n == 4 else String(PortraitNode.SHORT.get(_seats[2]["portrait"].level, _name_of(2)))
			var ly: float = pc.y + ph * 0.5 + 4.0
			var l_sz: int = DrawUtils.fit_font_size(font, lbl, 20, 220.0, 14)
			var p_sz: int = DrawUtils.fit_font_size(font, pts_txt, 28, 220.0, 18)
			_draw_shadowed(font, lbl, Vector2(right_x - 220.0, ly), 220.0, l_sz, DIM)
			_draw_shadowed(font, pts_txt, Vector2(right_x - 220.0, ly + 24.0), 220.0, p_sz, GOLD)
		else:
			var tr_x: float = pc.x - pw * 0.5 - 12.0
			var lbl1: String = Locales.t("UI_YOUR_TEAM") if _n == 4 else Locales.t("PLAY_YOUR_TRICKS")
			var l1_sz: int = DrawUtils.fit_font_size(font, lbl1, 22, 220.0, 14)
			var p1_sz: int = DrawUtils.fit_font_size(font, pts_txt, 32, 220.0, 18)
			_draw_shadowed(font, lbl1, Vector2(tr_x - 220.0, pc.y - 40.0), 220.0, l1_sz, DIM)
			_draw_shadowed(font, pts_txt, Vector2(tr_x - 220.0, pc.y - 10.0), 220.0, p1_sz, GOLD)

	# Status pill (leaves room for the Talk button when it is showing)
	var status_dy: float = _portrait_status_y() - float(_L["status_y"])
	var st_txt := _status_line()
	if not st_txt.is_empty():
		var reg_l: float = 16.0
		var reg_r: float = _hud_layer.size.x - 16.0
		if _talk_btn != null and _talk_btn.visible and status_dy == 0.0:
			reg_r = (_L["talk_rect"] as Rect2).position.x + ox - 10.0
		var max_w: float = reg_r - reg_l
		var st_sz: int = DrawUtils.fit_font_size(font, st_txt, 26, max_w - 40.0, 16)
		var st_w: float = clampf(font.get_string_size(st_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, st_sz).x + 44.0, minf(340.0, max_w), max_w)
		var st_h: float = float(_L["status_h"]) - 4.0
		var st_r := Rect2((reg_l + reg_r) * 0.5 - st_w * 0.5, _portrait_status_y() + oy, st_w, st_h)
		DrawUtils.draw_round_rect_fill(_hud_layer, st_r, 12.0, Color(0.03, 0.08, 0.05, 0.66))
		DrawUtils.draw_round_rect_line(_hud_layer, st_r, 12.0, line, 2.0)
		DrawUtils.draw_text_centered(_hud_layer, font, st_sz, st_txt, st_r, CREAM)

	if _awaiting and bool(_L.get("hint", false)):
		DrawUtils.draw_text_fit(_hud_layer, font, 22, Locales.t("PLAY_HINT_MOBILE"), Rect2(640.0 + ox - 340.0, LayoutMetrics.bottom - 32.0 + oy, 680.0, 26.0), Color(1, 1, 1, 0.45), false, 14)

	# Human table talk bubble (2v2)
	if _n == 4 and not _human_talk_bubble.is_empty():
		var hb: Dictionary = _L["human_bubble"]
		PortraitNode.draw_speech_bubble(
			_hud_layer, font,
			_human_talk_bubble["text"], float(_human_talk_bubble["t"]), float(_human_talk_bubble["dur"]), true,
			Vector2(hb["bx"] + ox, hb["by"] + oy + status_dy), Vector2(hb["tx"] + ox, hb["ty"] + oy + status_dy), false, 1.0,
			LayoutMetrics.width - 72.0
		)


## Right-aligned HUD text with a soft drop shadow (readable over the felt and over cards).
func _draw_shadowed(font: Font, text: String, pos: Vector2, width: float, sz: int, col: Color) -> void:
	var dir := DrawUtils.text_dir()
	var base_y: float = pos.y + font.get_ascent(sz)
	_hud_layer.draw_string(font, Vector2(pos.x + 1.5, base_y + 1.5), text, HORIZONTAL_ALIGNMENT_RIGHT, width, sz, Color(0, 0, 0, 0.5), DrawUtils.TEXT_JST, dir)
	_hud_layer.draw_string(font, Vector2(pos.x, base_y), text, HORIZONTAL_ALIGNMENT_RIGHT, width, sz, col, DrawUtils.TEXT_JST, dir)


func _draw_hud() -> void:
	if _game == null:
		return
	if LayoutMetrics.is_portrait:
		_draw_hud_portrait()
		return
	var ox: float = -LayoutMetrics.left
	var oy: float = -LayoutMetrics.top
	var hx: float = float(_L["hud_l"]) + ox
	var hs: float = float(_L["hud_scale"])
	var hy: float = (14.0 if LayoutMetrics.is_mobile else 18.0) + oy
	var bw: float = roundf(230.0 * hs)
	var bh: float = roundf(92.0 * hs)
	var font := DrawUtils.ui_font()
	var dir := DrawUtils.text_dir()
	var pf := LayoutMetrics.phone_factor

	# Briscola panel
	DrawUtils.draw_round_rect_fill(_hud_layer, Rect2(hx, hy, bw, bh), 12.0, Color(0.03, 0.08, 0.05, 0.78))
	DrawUtils.draw_round_rect_line(_hud_layer, Rect2(hx, hy, bw, bh), 12.0, Color(0.86, 0.68, 0.28, 0.85), 2.0)
	var sz_b := DrawUtils.fit_font_size(font, Locales.t("PLAY_BRISCOLA_BADGE"), int(roundf(15.0 * hs)), bw - 24.0 * hs, 11)
	_hud_layer.draw_string(font, Vector2(hx + 12.0 * hs, hy + 8.0 * hs + font.get_ascent(sz_b)), Locales.t("PLAY_BRISCOLA_BADGE"), HORIZONTAL_ALIGNMENT_LEFT, -1, sz_b, GOLD, DrawUtils.TEXT_JST, dir)
	var icon_tex := DeckManager.get_suit_icon(_game.trump_suit)
	if icon_tex != null:
		var isz: float = 42.0 * hs
		_hud_layer.draw_texture_rect(icon_tex, Rect2(hx + 34.0 * hs - isz * 0.5, hy + 54.0 * hs - isz * 0.5, isz, isz), false)
	var suit_nm := DeckManager.suit_name(_game.trump_suit)
	var suit_gloss := DeckManager.suit_name_gloss(_game.trump_suit)
	var suit_max_w: float = bw - 74.0 * hs
	var sz_it := DrawUtils.fit_font_size(font, suit_nm, int(roundf(26.0 * hs)), suit_max_w, 16)
	if suit_gloss.is_empty():
		var cy_suit: float = hy + 28.0 * hs + (bh - 34.0 * hs - font.get_height(sz_it)) * 0.5 + font.get_ascent(sz_it)
		_hud_layer.draw_string(font, Vector2(hx + 66.0 * hs, cy_suit), suit_nm, HORIZONTAL_ALIGNMENT_LEFT, -1, sz_it, CREAM)
	else:
		_hud_layer.draw_string(font, Vector2(hx + 66.0 * hs, hy + 30.0 * hs + font.get_ascent(sz_it)), suit_nm, HORIZONTAL_ALIGNMENT_LEFT, -1, sz_it, CREAM)
		var sz_en := DrawUtils.fit_font_size(font, suit_gloss, int(roundf(15.0 * hs)), suit_max_w, 11)
		_hud_layer.draw_string(font, Vector2(hx + 68.0 * hs, hy + 62.0 * hs + font.get_ascent(sz_en)), suit_gloss, HORIZONTAL_ALIGNMENT_LEFT, -1, sz_en, DIM, DrawUtils.TEXT_JST, dir)

	# Match score panel
	if _match_st != null:
		var mw: float = roundf(230.0 * hs)
		var top_y: float = ((14.0 + roundf(92.0 * hs) + 4.0) if LayoutMetrics.is_mobile else 118.0) + oy
		var mh: float = roundf(48.0 * hs) if LayoutMetrics.is_mobile else 74.0
		DrawUtils.draw_round_rect_fill(_hud_layer, Rect2(hx, top_y, mw, mh), 12.0, Color(0.03, 0.08, 0.05, 0.70))
		DrawUtils.draw_round_rect_line(_hud_layer, Rect2(hx, top_y, mw, mh), 12.0, Color(0.86, 0.68, 0.28, 0.85), 2.0)
		var match_badge := Locales.t("PLAY_MATCH_BADGE")
		var sz_mt := DrawUtils.fit_font_size(font, match_badge, int(roundf(14.0 * hs)), mw * 0.34, 10)
		_hud_layer.draw_string(font, Vector2(hx + 12.0 * hs, top_y + 4.0 * hs + font.get_ascent(sz_mt)), match_badge, HORIZONTAL_ALIGNMENT_LEFT, -1, sz_mt, GOLD, DrawUtils.TEXT_JST, dir)
		var gm_txt := Locales.t("PLAY_MATCH_GAME_FMT") % [MatchState.label(_match_st.best_of), _match_st.game_no()]
		var sz_ms := DrawUtils.fit_font_size(font, gm_txt, int(roundf(12.0 * hs)), mw * 0.58, 9)
		_hud_layer.draw_string(font, Vector2(hx + 12.0 * hs, top_y + 5.0 * hs + font.get_ascent(sz_ms)), gm_txt, HORIZONTAL_ALIGNMENT_RIGHT, mw - 24.0 * hs, sz_ms, DIM, DrawUtils.TEXT_JST, dir)
		var us := Locales.t("UI_US") if _n == 4 else Locales.t("UI_YOU")
		var them: String = Locales.t("UI_THEM") if _n == 4 else String(PortraitNode.SHORT.get(_seats[2]["portrait"].level, _name_of(2)))
		var row_y := top_y + roundf((23.0 if LayoutMetrics.is_mobile else 36.0) * ((hs / 1.14) if LayoutMetrics.is_mobile else 1.0))
		var sz_sc := int(roundf(20.0 * hs))
		var score_str := "%d – %d" % [_match_st.wins[1], _match_st.wins[2]]
		var score_w := font.get_string_size(score_str, HORIZONTAL_ALIGNMENT_LEFT, -1, sz_sc).x
		var side_max_w := maxf(28.0, (mw - score_w) * 0.5 - 18.0 * hs)
		var sz_us := DrawUtils.fit_font_size(font, us, int(roundf(16.0 * hs)), side_max_w, 11)
		var sz_th := DrawUtils.fit_font_size(font, them, int(roundf(16.0 * hs)), side_max_w, 11)
		DrawUtils.draw_text_centered(_hud_layer, font, sz_sc, score_str, Rect2(hx, row_y - 3.0 * hs, mw, font.get_height(sz_sc)), GOLD)
		_hud_layer.draw_string(font, Vector2(hx + 12.0 * hs, row_y + font.get_ascent(sz_us)), us, HORIZONTAL_ALIGNMENT_LEFT, -1, sz_us, CREAM, DrawUtils.TEXT_JST, dir)
		_hud_layer.draw_string(font, Vector2(hx + 12.0 * hs, row_y + font.get_ascent(sz_th)), them, HORIZONTAL_ALIGNMENT_RIGHT, mw - 24.0 * hs, sz_th, CREAM, DrawUtils.TEXT_JST, dir)

	# Capture piles & scores
	var pw: float = float(_L["pile_w"])
	var ph: float = float(_L["pile_h"])
	for t_i in range(1, 3):
		var px: float = _L["piles"][t_i].x + ox
		var py: float = _L["piles"][t_i].y + oy
		if _game.captured[t_i].is_empty():
			DrawUtils.draw_round_rect_line(_hud_layer, Rect2(px - pw * 0.5, py - ph * 0.5, pw, ph), 10.0, Color(1, 1, 1, 0.12), 2.0)
		var lbl := (Locales.t("PLAY_YOUR_TRICKS") if t_i == 1 else (Locales.t("PLAY_OPP_TRICKS_FMT") % _name_of(2))) if _n == 2 else (Locales.t("UI_YOUR_TEAM") if t_i == 1 else Locales.t("UI_OPPONENTS"))
		var lbl_sz := int(roundf(16.0 + 6.0 * pf))
		var pts_sz := int(roundf(22.0 + 8.0 * pf))
		var ty: float = (py - ph * 0.5 - 52.0 - 14.0 * pf) if t_i == 1 else (py + ph * 0.5 + 12.0)
		DrawUtils.draw_text_fit(_hud_layer, font, lbl_sz, lbl, Rect2(px - 150, ty, 300, 26), DIM, true, 12)
		DrawUtils.draw_text_fit(_hud_layer, font, pts_sz, Locales.t("PLAY_PTS_FMT") % _shown_scores[t_i], Rect2(px - 150, ty + float(lbl_sz) + 2.0, 300, 32), GOLD, true, 14)

	# Status pill
	var st_txt := _status_line()
	if not st_txt.is_empty():
		var max_pill_w: float = LayoutMetrics.width - 120.0
		var sz_st := DrawUtils.fit_font_size(font, st_txt, int(roundf(20.0 + 6.0 * pf)), max_pill_w - 44.0, 14)
		var sh_st := roundf(38.0 + 10.0 * pf)
		var sw_st := clampf(font.get_string_size(st_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, sz_st).x + 44.0, 340.0, max_pill_w)
		var sy_st := float(_L["status_y"]) + oy
		DrawUtils.draw_round_rect_fill(_hud_layer, Rect2(640.0 + ox - sw_st * 0.5, sy_st, sw_st, sh_st), 12.0, Color(0.03, 0.08, 0.05, 0.60))
		DrawUtils.draw_round_rect_line(_hud_layer, Rect2(640.0 + ox - sw_st * 0.5, sy_st, sw_st, sh_st), 12.0, Color(0.86, 0.68, 0.28, 0.85), 2.0)
		DrawUtils.draw_text_centered(_hud_layer, font, sz_st, st_txt, Rect2(640.0 + ox - sw_st * 0.5, sy_st, sw_st, sh_st), CREAM)

	# Bottom control hint
	if _awaiting:
		if LayoutMetrics.is_mobile:
			DrawUtils.draw_text_fit(_hud_layer, font, int(roundf(14.0 + 4.0 * pf)), Locales.t("PLAY_HINT_MOBILE"), Rect2(640 + ox - 450, 777 + oy, 900, 24), Color(1, 1, 1, 0.45), false, 11)
		else:
			var talk_hint := ("   ·   " + Locales.t("PLAY_HINT_TALK_PART")) if _n == 4 else ""
			var h_txt := Locales.t("PLAY_HINT_DESKTOP") % [
				talk_hint,
				Locales.t("PLAY_HINT_UNMUTES") if AppSettings.muted else Locales.t("PLAY_HINT_MUTES"),
				Locales.t("UI_OFF_LOWER") if AppSettings.quips_enabled else Locales.t("UI_ON_LOWER"),
			]
			DrawUtils.draw_text_fit(_hud_layer, font, 14, h_txt, Rect2(640 + ox - 580, 776 + oy, 1160, 22), Color(1, 1, 1, 0.45), false, 10)

	# Human table talk bubble (2v2)
	if _n == 4 and not _human_talk_bubble.is_empty():
		var hb: Dictionary = _L["human_bubble"]
		PortraitNode.draw_speech_bubble(
			_hud_layer, font,
			_human_talk_bubble["text"], float(_human_talk_bubble["t"]), float(_human_talk_bubble["dur"]), true,
			Vector2(hb["bx"] + ox, hb["by"] + oy), Vector2(hb["tx"] + ox, hb["ty"] + oy), false, pf
		)


func _draw_card_tooltips() -> void:
	if not AppSettings.card_tooltip_enabled or _game == null:
		return

	# Face-up Briscola trump card tucked sideways under the deck (kept upright)
	if _trump_shown and _sprites.has(_game.trump_card):
		var tsp: CardSprite = _sprites[_game.trump_card]
		if tsp != null and tsp.get_parent() == _trump_layer and tsp.flip >= 0.5 and tsp.card_id > 0:
			var half_w: float = tsp.card_width * 0.5
			var half_h: float = tsp.card_width * RATIO * 0.5
			var anchor := Vector2(tsp.position.x + half_h * 0.30, tsp.position.y - half_w - 6.0)
			_draw_single_card_tooltip(tsp.card_id, anchor, tsp.card_width, 0.0, 0.0, "above")

	# All visible dealt (human hand) and played (table) cards in _sprites_layer
	if _sprites_layer == null:
		return
	for child in _sprites_layer.get_children():
		if not (child is CardSprite):
			continue
		var sp: CardSprite = child as CardSprite
		if sp.card_id <= 0 or sp.flip < 0.5 or sp.pile_team != 0:
			continue
		var lift_px: float = sp.lift * 26.0
		_draw_single_card_tooltip(sp.card_id, sp.position, sp.card_width, sp.rotation, lift_px, "top_above")


func _draw_single_card_tooltip(cid: int, card_pos: Vector2, card_w: float, rot: float, lift_px: float, align_mode: String) -> void:
	var font := DrawUtils.ui_font()
	var suit_id: int = Cards.suit(cid)
	var rank_id: int = Cards.rank(cid)
	var pts: int = Cards.points(cid)
	var is_trump: bool = (suit_id == _game.trump_suit)

	var rank_lbl: String = DeckManager.rank_name(rank_id)
	var suit_lbl: String = DeckManager.suit_name(suit_id)
	var line1_txt: String = "%s · %s" % [rank_lbl, suit_lbl]
	var pts_txt: String = (Locales.t("PLAY_TOOLTIP_PTS_TRUMP") % pts) if is_trump else (Locales.t("PLAY_PTS_FMT") % pts)

	var ts: float = clampf(card_w / 112.0, 0.85, 1.32)
	var pad_x: float = 12.0 * ts
	var max_w: float = maxf(card_w + 6.0, 92.0 * ts)
	if LayoutMetrics.is_portrait:
		# Bigger type on phones, and let the pill outgrow small cards rather than shrink its text.
		ts = clampf(card_w / 112.0, 1.3, 1.75)
		pad_x = 10.0 * ts
		max_w = maxf(card_w + 6.0, 150.0 * ts) if align_mode == "above" else maxf(card_w + 14.0, 168.0)
	var icon_tex: Texture2D = DeckManager.get_suit_icon(suit_id)
	var icon_sz: float = roundf(13.0 * ts) if icon_tex != null else 0.0
	var icon_gap: float = 4.0 * ts if icon_tex != null else 0.0

	var sz1: int = int(roundf(12.0 * ts))
	var txt1_w: float = font.get_string_size(line1_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, sz1).x
	while sz1 > 9 and icon_sz + icon_gap + txt1_w + pad_x > max_w:
		sz1 -= 1
		txt1_w = font.get_string_size(line1_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, sz1).x

	var sz2: int = int(roundf(11.0 * ts))
	var txt2_w: float = font.get_string_size(pts_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, sz2).x
	while sz2 > 9 and txt2_w + pad_x > max_w:
		sz2 -= 1
		txt2_w = font.get_string_size(pts_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, sz2).x

	var line1_w: float = icon_sz + icon_gap + txt1_w
	var pill_w: float = clampf(maxf(line1_w, txt2_w) + pad_x, 82.0 * ts, max_w)
	var h1: float = font.get_height(sz1)
	var h2: float = font.get_height(sz2)
	var pill_h: float = h1 + h2 + 6.0 * ts

	var pill_center: Vector2
	if align_mode == "above":
		pill_center = Vector2(card_pos.x, card_pos.y - pill_h * 0.5)
	else:
		var half_h: float = card_w * RATIO * 0.5
		var local_y: float = -half_h - pill_h * 0.5 + 4.0
		pill_center = card_pos + Vector2(0.0, local_y - lift_px).rotated(rot)

	pill_center.x = clampf(pill_center.x, LayoutMetrics.left + pill_w * 0.5 + 4.0, LayoutMetrics.right - pill_w * 0.5 - 4.0)
	pill_center.y = clampf(pill_center.y, LayoutMetrics.top + pill_h * 0.5 + 4.0, LayoutMetrics.bottom - pill_h * 0.5 - 4.0)

	_tooltip_layer.draw_set_transform(pill_center, rot, Vector2.ONE)
	var rect := Rect2(-pill_w * 0.5, -pill_h * 0.5, pill_w, pill_h)
	var sh_off := Vector2(1.5, 2.5).rotated(-rot)

	# The pill tilts with its card. Anti-aliased boxes keep its edges and border smooth at any
	# angle, and glyphs rasterised at twice the screen resolution stay clean when rotated.
	var px_scale: float = get_viewport().get_stretch_transform().get_scale().x
	var styles := _tooltip_styles(px_scale)
	var text_os: float = maxf(1.0, px_scale * 2.0)
	_tooltip_layer.draw_style_box(styles["shadow"], Rect2(rect.position + sh_off, rect.size))
	_tooltip_layer.draw_style_box(styles["trump"] if is_trump else styles["plain"], rect)

	var y1: float = rect.position.y + 2.5 * ts
	var sx1: float = rect.position.x + (pill_w - line1_w) * 0.5
	if icon_tex != null:
		_tooltip_layer.draw_texture_rect(icon_tex, Rect2(sx1, y1 + (h1 - icon_sz) * 0.5, icon_sz, icon_sz), false)
	_tooltip_layer.draw_string(font, Vector2(sx1 + icon_sz + icon_gap, y1 + font.get_ascent(sz1)), line1_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, sz1, CREAM, DrawUtils.TEXT_JST, TextServer.DIRECTION_AUTO, TextServer.ORIENTATION_HORIZONTAL, text_os)

	var y2: float = y1 + h1 + 1.0 * ts
	var col2 := GOLD if pts > 0 else (Color(0.92, 0.86, 0.68) if is_trump else DIM)
	DrawUtils.draw_text_centered(_tooltip_layer, font, sz2, pts_txt, Rect2(rect.position.x, y2, pill_w, h2), col2, false, text_os)
	_tooltip_layer.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Pill backgrounds for card tooltips: shadow, plain, and briscola (brighter, thicker border).
## StyleBoxFlat feathers its edges, so unlike a plain polygon fill it has no stair-stepping when
## the pill is rotated. The feather is kept about one screen pixel wide at any window scale.
func _tooltip_styles(px_scale: float) -> Dictionary:
	if _tip_styles.is_empty():
		var shadow := StyleBoxFlat.new()
		shadow.bg_color = Color(0, 0, 0, 0.36)
		shadow.set_corner_radius_all(7)
		var plain := StyleBoxFlat.new()
		plain.bg_color = Color(0.03, 0.08, 0.05, 0.92)
		plain.border_color = Color(0.86, 0.68, 0.28, 0.72)
		plain.set_border_width_all(1)
		plain.set_corner_radius_all(7)
		# Briscola-suit cards get a light green border, so they stand out from the gold of the
		# other pills at a glance, without having to read the text.
		var trump: StyleBoxFlat = plain.duplicate()
		trump.border_color = TRUMP_TIP_BORDER
		trump.set_border_width_all(2)
		_tip_styles = { "shadow": shadow, "plain": plain, "trump": trump }
	if not is_equal_approx(px_scale, _tip_style_scale):
		_tip_style_scale = px_scale
		var unit_px: float = 1.0 / maxf(0.01, px_scale) # one screen pixel, in canvas units
		# Borders are whole canvas units: never let one fall below a screen pixel in a small window.
		var border_w: int = maxi(1, int(ceil(unit_px - 0.001)))
		(_tip_styles["plain"] as StyleBoxFlat).set_border_width_all(border_w)
		(_tip_styles["trump"] as StyleBoxFlat).set_border_width_all(border_w + 1)
		for sb: StyleBoxFlat in _tip_styles.values():
			sb.anti_aliasing_size = clampf(unit_px, 0.4, 1.5)
	return _tip_styles


func _draw_overlays() -> void:
	var ox: float = -LayoutMetrics.left
	var oy: float = -LayoutMetrics.top
	var pf := LayoutMetrics.phone_factor
	var font := DrawUtils.ui_font()
	var dir := DrawUtils.text_dir()

	if _can_talk() and _talk_open:
		var tg := _talk_geom()
		var tx: float = float(tg["x"]) + ox
		var ty: float = float(tg["y"]) + oy
		var tw: float = float(tg["w"])
		var th: float = float(tg["h"])
		var tr: float = float(tg["row_h"])
		DrawUtils.draw_round_rect_fill(_ui_layer, Rect2(tx, ty, tw, th), 12.0, Color(0.03, 0.08, 0.05, 0.95))
		DrawUtils.draw_round_rect_line(_ui_layer, Rect2(tx, ty, tw, th), 12.0, Color(0.86, 0.68, 0.28, 0.85), 2.0)
		var head: float = float(tg["head"])
		var talk_hdr := Locales.t("TALK_HEADER")
		var talk_sub := Locales.t("TALK_SUBHEADER")
		var sz_t: int = DrawUtils.fit_font_size(font, talk_hdr, int(tg["sz_t"]), tw * 0.48, 12)
		_ui_layer.draw_string(font, Vector2(tx + 16, ty + 10 + font.get_ascent(sz_t)), talk_hdr, HORIZONTAL_ALIGNMENT_LEFT, -1, sz_t, GOLD, DrawUtils.TEXT_JST, dir)
		var sz_s: int = DrawUtils.fit_font_size(font, talk_sub, int(tg["sz_s"]), tw * 0.46, 10)
		_ui_layer.draw_string(font, Vector2(tx, ty + 12 + font.get_ascent(sz_s)), talk_sub, HORIZONTAL_ALIGNMENT_RIGHT, tw - 16, sz_s, DIM, DrawUtils.TEXT_JST, dir)
		var hover_row: int = _hovered_talk_row(LayoutMetrics.to_playfield(get_viewport().get_mouse_position()))
		var row_pad: float = float(tg["row_pad"])
		var sz_num: int = int(tg["sz_num"])
		var sz_sub: int = int(tg["sz_sub"])
		var num_x: float = float(tg["num_x"])
		var txt_x: float = float(tg["txt_x"])
		var sub_dy: float = float(tg["sub_dy"])
		var row_text_max: float = tw - txt_x - 14.0
		for k in range(Talk.KINDS.size()):
			var kind := Talk.KINDS[k]
			var ry: float = ty + head + float(k) * tr
			var ok: bool = Talk.allowed(_game, HUMAN, kind)
			if ok and hover_row == k:
				DrawUtils.draw_round_rect_fill(_ui_layer, Rect2(tx + 6, ry, tw - 12, tr - 2), 6.0, Color(1.0, 0.85, 0.4, 0.16))
			var a: float = 1.0 if ok else 0.32
			_ui_layer.draw_string(font, Vector2(tx + num_x, ry + row_pad + 7 + font.get_ascent(sz_num)), str(k + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, sz_num, Color(GOLD.r, GOLD.g, GOLD.b, a))
			var m: Array = Talk.menu_entry(kind, DeckManager.current_id, _game.trump_suit)
			var m0_sz: int = DrawUtils.fit_font_size(font, String(m[0]), sz_num, row_text_max, 12)
			var m1_sz: int = DrawUtils.fit_font_size(font, String(m[1]), sz_sub, row_text_max, 10)
			_ui_layer.draw_string(font, Vector2(tx + txt_x, ry + row_pad + font.get_ascent(m0_sz)), m[0], HORIZONTAL_ALIGNMENT_LEFT, -1, m0_sz, Color(CREAM.r, CREAM.g, CREAM.b, a), DrawUtils.TEXT_JST, dir)
			_ui_layer.draw_string(font, Vector2(tx + txt_x, ry + row_pad + sub_dy + font.get_ascent(m1_sz)), m[1], HORIZONTAL_ALIGNMENT_LEFT, -1, m1_sz, Color(DIM.r, DIM.g, DIM.b, a * 0.9), DrawUtils.TEXT_JST, dir)

	if not _prompt_data.is_empty():
		var a: float = minf(1.0, float(_prompt_data["t"]) * 4.0)
		var pw: float = roundf(640.0 + 140.0 * pf)
		var ph: float = roundf(280.0 + 50.0 * pf)
		var py: float = roundf(250.0 - 14.0 * pf) + oy
		var portrait: bool = LayoutMetrics.is_portrait
		var ppr := _prompt_panel_rect()
		ppr.position += Vector2(ox, oy)
		_ui_layer.draw_rect(LayoutMetrics.dim_rect(_ui_layer.size), Color(0, 0, 0, 0.55 * a))
		DrawUtils.draw_round_rect_fill(_ui_layer, ppr if portrait else Rect2(640.0 + ox - pw * 0.5, py, pw, ph), 12.0, Color(0.03, 0.08, 0.05, 0.94))
		DrawUtils.draw_round_rect_line(_ui_layer, ppr if portrait else Rect2(640.0 + ox - pw * 0.5, py, pw, ph), 12.0, Color(0.86, 0.68, 0.28, 0.85), 2.0)
		var win_t: int = _prompt_data["winner"]
		var title: String
		var score_line: String
		if _n == 2:
			title = Locales.t("PROMPT_YOU_61") if win_t == 1 else (Locales.t("PROMPT_OPP_61") % _name_of(2))
			score_line = "%s  %d   —   %d  %s" % [Locales.t("UI_YOU"), _game.scores[1], _game.scores[2], _name_of(2)]
		else:
			title = Locales.t("PROMPT_TEAM_61") if win_t == 1 else (Locales.t("PROMPT_OPPS_61") % [PortraitNode.SHORT[_seats[2]["portrait"].level], PortraitNode.SHORT[_seats[4]["portrait"].level]])
			score_line = "%s  %d   —   %d  %s" % [Locales.t("UI_YOUR_TEAM"), _game.scores[1], _game.scores[2], Locales.t("UI_OPPONENTS")]
		if portrait:
			# Narrow panel: the title and score shrink to fit, the question wraps onto two lines.
			DrawUtils.draw_text_fit(_ui_layer, font, 34, title, Rect2(ppr.position.x + 16.0, ppr.position.y + 26.0, ppr.size.x - 32.0, 46.0), TEAM_COL[win_t], true, 20)
			DrawUtils.draw_text_fit(_ui_layer, font, 30, score_line, Rect2(ppr.position.x + 16.0, ppr.position.y + 82.0, ppr.size.x - 32.0, 42.0), CREAM, false, 18)
			DrawUtils.draw_text_wrapped(_ui_layer, font, 24, Locales.t("PROMPT_QUESTION"), 640.0 + ox, ppr.position.y + 138.0, ppr.size.x - 64.0, DIM)
		else:
			DrawUtils.draw_text_fit(_ui_layer, font, int(roundf(28.0 + 6.0 * pf)), title, Rect2(640.0 + ox - pw * 0.5 + 20.0, py + 22, pw - 40.0, 42), TEAM_COL[win_t], true, 18)
			DrawUtils.draw_text_fit(_ui_layer, font, int(roundf(24.0 + 5.0 * pf)), score_line, Rect2(640.0 + ox - pw * 0.5 + 20.0, py + 76, pw - 40.0, 36), CREAM, false, 16)
			DrawUtils.draw_text_wrapped(_ui_layer, font, int(roundf(17.0 + 4.0 * pf)), Locales.t("PROMPT_QUESTION"), 640.0 + ox, py + 124, pw - 48.0, DIM)
			if not LayoutMetrics.is_mobile:
				DrawUtils.draw_text_fit(_ui_layer, font, 13, Locales.t("PROMPT_KEY_HINT"), Rect2(640.0 + ox - pw * 0.5 + 20.0, 506 + oy, pw - 40.0, 24), Color(1, 1, 1, 0.45), false, 10)

	if _paused:
		_ui_layer.draw_rect(LayoutMetrics.dim_rect(_ui_layer.size), Color(0, 0, 0, 0.6))
		var pr := _pause_panel_rect()
		pr.position += Vector2(ox, oy)
		DrawUtils.draw_round_rect_fill(_ui_layer, pr, 12.0, Color(0.03, 0.08, 0.05, 0.92))
		DrawUtils.draw_round_rect_line(_ui_layer, pr, 12.0, Color(0.86, 0.68, 0.28, 0.85), 2.0)
		DrawUtils.draw_text_fit(_ui_layer, font, int(roundf(40.0 + 10.0 * pf)), Locales.t("PAUSE_TITLE"), Rect2(pr.position.x + 20.0, pr.position.y + 24, pr.size.x - 40.0, 54), GOLD, true, 24)
