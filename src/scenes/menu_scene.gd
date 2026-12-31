extends Node2D
## Main menu: title, animated waving Aces, 4 persona difficulty buttons with live portraits
## and stats, 1v1 / 2v2 & match length toggles, How to play, Card decks, Options, Quit.

const GOLD := Color(0.96, 0.82, 0.42)
const CREAM := Color(0.98, 0.95, 0.86)
const DIM := Color(0.80, 0.86, 0.80)

var _main: Node = null
var _t: float = 0.0
var _ML: Dictionary = {}
var _aces: Array[CardSprite] = []
var _diff_buttons: Array[Dictionary] = []
var _mode_buttons: Array[StyledButton] = []
var _act_buttons: Array[StyledButton] = []
var _portraits: Dictionary = {} # level -> PortraitNode
var _rules_overlay: HowToPlayOverlay = null
var _ui_layer: Control = null


func enter(main_node: Node, _params: Dictionary = {}) -> void:
	_main = main_node
	MusicManager.set_playing(true)
	SteamBridge.set_rich_presence("In Main Menu")
	LayoutMetrics.layout_changed.connect(_rebuild)
	AppSettings.deck_changed.connect(_on_deck_changed)
	AppSettings.language_changed.connect(_on_language_changed)
	_build()


func _on_deck_changed(_id: String) -> void:
	for a in _aces:
		a.queue_redraw()


func _on_language_changed(_loc: String) -> void:
	_rebuild()


func _exit_tree() -> void:
	if LayoutMetrics.layout_changed.is_connected(_rebuild):
		LayoutMetrics.layout_changed.disconnect(_rebuild)
	if AppSettings.deck_changed.is_connected(_on_deck_changed):
		AppSettings.deck_changed.disconnect(_on_deck_changed)
	if AppSettings.language_changed.is_connected(_on_language_changed):
		AppSettings.language_changed.disconnect(_on_language_changed)


## Phone portrait: header and aces fan on top, four full-width difficulty rows,
## then one row of mode toggles and one row of actions anchored to the bottom edge.
func _make_layout_portrait() -> Dictionary:
	var top := LayoutMetrics.top
	var bot := LayoutMetrics.bottom
	var k: float = clampf((LayoutMetrics.height - 1240.0) / 240.0, 0.0, 1.0)
	var cw: float = LayoutMetrics.width - 32.0
	var row_gap: float = 12.0

	var act_h: float = roundf(84.0 + 8.0 * k)
	var act_y: float = bot - 54.0 - act_h
	var mode_h: float = act_h
	var mode_y: float = act_y - 14.0 - mode_h
	var bh: float = roundf(114.0 + 20.0 * k)
	var gap: float = roundf(10.0 + 4.0 * k)
	var diff_y: float = mode_y - roundf(18.0 + 10.0 * k) - (bh * 4.0 + gap * 3.0)

	var title_sz: int = int(roundf(96.0 + 14.0 * k))
	var title_y: float = top + 14.0 + 10.0 * k
	var sub_y: float = title_y + 102.0 + 10.0 * k

	# The fan fills whatever is left between the subtitle and the difficulty rows.
	var fan_top: float = sub_y + 48.0
	var fan_bot: float = diff_y - 20.0
	var ace_w: float = clampf((fan_bot - fan_top - 42.0) / 1.9, 90.0, 190.0)

	var inner_w: float = cw - row_gap * 2.0
	var mw1: float = floorf(inner_w * 0.26)
	var mw2: float = floorf(inner_w * 0.42)
	return {
		"title_y": title_y, "title_sz": title_sz,
		"sub_y": sub_y, "sub_sz": int(roundf(28.0 + 4.0 * k)),
		"ace_y": (fan_top + fan_bot) * 0.5 - 9.0, "ace_w": ace_w, "ace_spacing": roundf(ace_w * 0.68), "ace_arc": 12.0,
		"bw": cw, "bh": bh, "gap": gap, "diff_y": diff_y,
		"diff_sz": int(roundf(32.0 + 4.0 * k)),
		"diff_sub": int(roundf(24.0 + 2.0 * k)),
		"diff_note": int(roundf(20.0 + 2.0 * k)),
		"icon_w": roundf(82.0 + 14.0 * k),
		"stats_gap": 0.0, "stats_sz": int(roundf(20.0 + 2.0 * k)),
		"row_x0": LayoutMetrics.left + 16.0, "row_gap": row_gap,
		"mw1": mw1, "mw2": mw2, "mw3": inner_w - mw1 - mw2,
		"aw": floorf((cw - row_gap * 3.0) / 4.0),
		"mode_y": mode_y, "mode_h": mode_h, "mode_sz": 26,
		"act_y": act_y, "act_h": act_h, "act_sz": 24,
		"hint_y": bot - 40.0, "hint_sz": 22,
	}


func _make_layout() -> Dictionary:
	if LayoutMetrics.is_portrait:
		return _make_layout_portrait()
	if not LayoutMetrics.is_mobile:
		return {
			"title_y": 38.0, "title_sz": 92,
			"sub_y": 144.0, "sub_sz": 22,
			"ace_y": 298.0, "ace_w": 130.0, "ace_spacing": 92.0, "ace_arc": 14.0,
			"bw": 262.0, "bh": 96.0, "gap": 14.0, "diff_y": 460.0,
			"diff_sz": 26, "diff_sub": 15, "diff_note": 12, "icon_w": 62.0,
			"stats_gap": 10.0, "stats_sz": 14,
			"mode_y": 600.0, "mode_h": 42.0, "mode_sz": 20,
			"act_y": 660.0, "act_h": 50.0, "act_sz": 22,
			"hint_y": 760.0, "hint_sz": 15,
		}
	var pf := LayoutMetrics.phone_factor
	var ex := LayoutMetrics.extra_x
	var avail_w: float = 1280.0 + 2.0 * ex - 36.0
	var gap: float = 16.0
	var bw: float = minf(392.0, floorf((avail_w - gap * 3.0) / 4.0))
	var bh: float = roundf(114.0 + 20.0 * pf)
	var row_w: float = floorf(900.0 + ex * 1.4 + 40.0 * pf)
	var row_gap: float = 16.0
	var inner_w: float = row_w - row_gap * 2.0
	var mw1: float = floorf(inner_w * 0.28)
	var mw2: float = floorf(inner_w * 0.42)
	var mw3: float = inner_w - mw1 - mw2
	var aw: float = floorf((row_w - row_gap * 3.0) / 4.0)
	return {
		"title_y": 4.0, "title_sz": int(roundf(102.0 + 6.0 * pf)),
		"sub_y": roundf(112.0 - 8.0 * pf), "sub_sz": int(roundf(25.0 + 4.0 * pf)),
		"ace_y": roundf(292.0 - 16.0 * pf), "ace_w": roundf(136.0 + 20.0 * pf),
		"ace_spacing": roundf(102.0 + 20.0 * pf), "ace_arc": 10.0,
		"bw": bw, "bh": bh, "gap": gap, "diff_y": roundf(450.0 - 10.0 * pf),
		"diff_sz": int(roundf(30.0 + 8.0 * pf)),
		"diff_sub": int(roundf(18.0 + 6.0 * pf)),
		"diff_note": int(roundf(14.0 + 5.0 * pf)),
		"icon_w": roundf(76.0 + 14.0 * pf),
		"stats_gap": 6.0, "stats_sz": int(roundf(17.0 + 6.0 * pf)),
		"row_x0": floorf(640.0 - row_w * 0.5), "row_gap": row_gap,
		"mw1": mw1, "mw2": mw2, "mw3": mw3, "aw": aw,
		"mode_y": roundf(612.0 + 4.0 * pf), "mode_h": roundf(58.0 + 8.0 * pf), "mode_sz": int(roundf(24.0 + 6.0 * pf)),
		"act_y": roundf(692.0 + 2.0 * pf), "act_h": roundf(60.0 + 6.0 * pf), "act_sz": int(roundf(23.0 + 5.0 * pf)),
		"hint_y": 770.0, "hint_sz": int(roundf(17.0 + 4.0 * pf)),
	}


func _rebuild() -> void:
	if is_inside_tree():
		_build()


func _build() -> void:
	for child in get_children():
		if child != _rules_overlay:
			remove_child(child)
			child.queue_free()
	_aces.clear()
	_diff_buttons.clear()
	_mode_buttons.clear()
	_act_buttons.clear()
	_portraits.clear()

	_ML = _make_layout()

	# Fanned Aces
	for i in range(4):
		var c: int = Cards.id(i + 1, 1)
		var cs := CardSprite.new()
		cs.setup(c, Vector2(640, _ML["ace_y"]), 0.0, true, _ML["ace_w"])
		add_child(cs)
		_aces.append(cs)

	_ui_layer = Control.new()
	_ui_layer.layout_direction = Control.LAYOUT_DIRECTION_LTR
	_ui_layer.position = Vector2.ZERO
	_ui_layer.size = Vector2(1280, 800)
	_ui_layer.mouse_filter = Control.MOUSE_FILTER_PASS
	_ui_layer.draw.connect(_draw_text_elements)
	add_child(_ui_layer)

	var bw: float = _ML["bw"]
	var bh: float = _ML["bh"]
	var gap: float = _ML["gap"]
	var portrait: bool = LayoutMetrics.is_portrait
	var x0: float = (LayoutMetrics.left + 16.0) if portrait else 640.0 - (bw * 4.0 + gap * 3.0) * 0.5
	var colors := [Color(0.16, 0.38, 0.20), Color(0.55, 0.38, 0.06), Color(0.45, 0.07, 0.10), Color(0.30, 0.08, 0.36)]
	var lvls := ["easy", "medium", "hard", "insane"]
	var players: int = AppSettings.players_mode

	for i in range(4):
		var lvl: String = lvls[i]
		var face: String = lvl
		var sub_txt := ""
		var note_txt := ""
		if players == 4:
			var cast: Dictionary = PortraitNode.CAST4[lvl]
			face = cast[2]
			sub_txt = Locales.t("MENU_VS_PAIR") % [PortraitNode.SHORT[cast[2]], PortraitNode.SHORT[cast[4]]]
			note_txt = Locales.t("MENU_PARTNER_FMT") % PortraitNode.CHARS[cast[3]]["name"]
		else:
			sub_txt = PortraitNode.CHARS[lvl]["name"]
			note_txt = PortraitNode.blurb(lvl)

		var pt := PortraitNode.new(face)
		_portraits[lvl] = pt

		var btn := StyledButton.new()
		btn.label = BriscolaAI.label(lvl)
		btn.sub = sub_txt
		btn.note = note_txt
		if portrait:
			# Stacked full-width rows; the win/loss record sits inside the row.
			btn.position = Vector2(x0, _ML["diff_y"] + float(i) * (bh + gap))
			btn.fit_text = true
			btn.corner_text = StatsManager.line(StatsManager.key(lvl, players))
			btn.corner_size = _ML["stats_sz"]
		else:
			btn.position = Vector2(x0 + float(i) * (bw + gap), _ML["diff_y"])
		btn.size = Vector2(bw, bh)
		btn.font_size = _ML["diff_sz"]
		btn.sub_size = _ML["diff_sub"]
		btn.note_size = _ML["diff_note"]
		btn.base_color = colors[i]
		btn.set_portrait(pt, _ML["icon_w"])
		btn.clicked.connect(func(): _start_game(lvl))
		_ui_layer.add_child(btn)
		_diff_buttons.append({ "btn": btn, "level": lvl, "portrait": pt })

	var on_col := Color(0.16, 0.38, 0.20)
	var off_col := Color(0.10, 0.14, 0.12)
	var best_of: int = AppSettings.match_best_of

	var add_mode := func(txt: String, bx: float, by: float, w: float, h: float, col: Color, cb: Callable) -> void:
		var b := StyledButton.new()
		b.label = txt
		b.position = Vector2(bx, by)
		b.size = Vector2(w, h)
		b.font_size = _ML["mode_sz"]
		b.fit_text = true
		b.base_color = col
		b.clicked.connect(cb)
		_ui_layer.add_child(b)
		_mode_buttons.append(b)

	var add_act := func(txt: String, bx: float, by: float, w: float, h: float, col: Color, cb: Callable) -> void:
		var b := StyledButton.new()
		b.label = txt
		b.position = Vector2(bx, by)
		b.size = Vector2(w, h)
		b.font_size = _ML["act_sz"]
		b.fit_text = true
		b.base_color = col
		b.clicked.connect(cb)
		_ui_layer.add_child(b)
		_act_buttons.append(b)

	var slate := Color(0.12, 0.22, 0.30)
	if LayoutMetrics.is_mobile:
		var mx: float = _ML["row_x0"]
		var rg: float = _ML["row_gap"]
		add_mode.call(Locales.t("MODE_1V1"), mx, _ML["mode_y"], _ML["mw1"], _ML["mode_h"], on_col if players == 2 else off_col, func():
			AppSettings.set_players_mode(2); _build()
		)
		add_mode.call(Locales.t("MODE_2V2_PARTNERS"), mx + _ML["mw1"] + rg, _ML["mode_y"], _ML["mw2"], _ML["mode_h"], on_col if players == 4 else off_col, func():
			AppSettings.set_players_mode(4); _build()
		)
		add_mode.call(MatchState.label(best_of), mx + _ML["mw1"] + _ML["mw2"] + rg * 2.0, _ML["mode_y"], _ML["mw3"], _ML["mode_h"], Color(0.55, 0.38, 0.06) if best_of > 1 else off_col, func():
			AppSettings.cycle_match_length(); _build()
		)
		var aw: float = _ML["aw"]
		add_act.call(Locales.t("MENU_HOW_TO_PLAY"), mx, _ML["act_y"], aw, _ML["act_h"], slate, open_how_to_play)
		add_act.call(Locales.t("MENU_CARD_DECKS"), mx + aw + rg, _ML["act_y"], aw, _ML["act_h"], slate, func(): _main.switch_scene("decks"))
		add_act.call(Locales.t("MENU_OPTIONS"), mx + (aw + rg) * 2.0, _ML["act_y"], aw, _ML["act_h"], slate, func(): _main.open_options())
		add_act.call(Locales.t("MENU_QUIT"), mx + (aw + rg) * 3.0, _ML["act_y"], aw, _ML["act_h"], Color(0.25, 0.25, 0.25), func(): get_tree().quit())
	else:
		add_mode.call(Locales.t("MODE_1V1"), 317.0, _ML["mode_y"], 220.0, _ML["mode_h"], on_col if players == 2 else off_col, func():
			AppSettings.set_players_mode(2); _build()
		)
		add_mode.call(Locales.t("MODE_2V2_PARTNERS"), 543.0, _ML["mode_y"], 220.0, _ML["mode_h"], on_col if players == 4 else off_col, func():
			AppSettings.set_players_mode(4); _build()
		)
		add_mode.call(MatchState.label(best_of), 783.0, _ML["mode_y"], 180.0, _ML["mode_h"], Color(0.55, 0.38, 0.06) if best_of > 1 else off_col, func():
			AppSettings.cycle_match_length(); _build()
		)
		add_act.call(Locales.t("MENU_HOW_TO_PLAY"), 640.0 - 415.0, _ML["act_y"], 195.0, _ML["act_h"], slate, open_how_to_play)
		add_act.call(Locales.t("MENU_CARD_DECKS"), 640.0 - 205.0, _ML["act_y"], 195.0, _ML["act_h"], slate, func(): _main.switch_scene("decks"))
		add_act.call(Locales.t("MENU_OPTIONS"), 640.0 + 10.0, _ML["act_y"], 195.0, _ML["act_h"], slate, func(): _main.open_options())
		add_act.call(Locales.t("MENU_QUIT"), 640.0 + 220.0, _ML["act_y"], 195.0, _ML["act_h"], Color(0.25, 0.25, 0.25), func(): get_tree().quit())

	if _rules_overlay == null:
		_rules_overlay = HowToPlayOverlay.new()
		add_child(_rules_overlay)
	else:
		move_child(_rules_overlay, get_child_count() - 1)


func open_how_to_play() -> void:
	if _rules_overlay != null:
		_rules_overlay.open(AppSettings.players_mode)


func close_how_to_play() -> void:
	if _rules_overlay != null:
		_rules_overlay.close()


func _start_game(level: String) -> void:
	var match_st: MatchState = MatchState.create(AppSettings.match_best_of)
	_main.switch_scene("play", { "level": level, "n": AppSettings.players_mode, "match": match_st })


func _process(dt: float) -> void:
	_t += dt
	for i in range(_aces.size()):
		var k: float = float(i) - 1.5
		var phase: float = _t * 1.1 - float(i + 1) * 0.85
		var bob: float = sin(phase) * 9.0 + sin(_t * 0.47 + float(i + 1) * 1.7) * 2.5
		var sway: float = cos(phase) * 0.035
		var drift: float = sin(_t * 0.6 - float(i + 1) * 0.85) * 3.0
		_aces[i].position = Vector2(640.0 + k * _ML["ace_spacing"] + drift, _ML["ace_y"] + absf(k) * _ML["ace_arc"] + bob)
		_aces[i].rotation = k * 0.16 + sway

	for db in _diff_buttons:
		var b: StyledButton = db["btn"]
		var pt: PortraitNode = db["portrait"]
		pt.set_base("pleased" if b.get_hover() > 0.5 else "neutral")


func _draw_text_elements() -> void:
	var font := DrawUtils.ui_font()
	DrawUtils.draw_text_centered(_ui_layer, font, _ML["title_sz"], "BRISCOLA", Rect2(40, _ML["title_y"], 1200, 110), GOLD, true)
	var sub_w: float = LayoutMetrics.width - 32.0 if LayoutMetrics.is_portrait else 1200.0
	var sub_x: float = LayoutMetrics.left + 16.0 if LayoutMetrics.is_portrait else 40.0
	DrawUtils.draw_text_fit(_ui_layer, font, _ML["sub_sz"], Locales.t("MENU_SUBTITLE"), Rect2(sub_x, _ML["sub_y"], sub_w, 36), CREAM, true, 16)

	if not LayoutMetrics.is_portrait:
		for db in _diff_buttons:
			var b: StyledButton = db["btn"]
			var stat_str := StatsManager.line(StatsManager.key(db["level"], AppSettings.players_mode))
			DrawUtils.draw_text_fit(_ui_layer, font, _ML["stats_sz"], stat_str, Rect2(b.position.x, b.position.y + b.size.y + _ML["stats_gap"], b.size.x, 24), DIM, false, 10)

	var hint := Locales.t("MENU_HINT_MOBILE") if LayoutMetrics.is_mobile else Locales.t("MENU_HINT_DESKTOP")
	DrawUtils.draw_text_fit(_ui_layer, font, _ML["hint_sz"], hint, Rect2(sub_x, _ML["hint_y"], sub_w, 26), Color(1, 1, 1, 0.45), false, 11)


func handle_key(key: Key) -> bool:
	if _rules_overlay != null and _rules_overlay.is_open:
		if key == KEY_ESCAPE or key == KEY_ENTER or key == KEY_KP_ENTER:
			_rules_overlay.close()
			return true
		return false

	match key:
		KEY_1: _start_game("easy")
		KEY_2: _start_game("medium")
		KEY_3: _start_game("hard")
		KEY_4: _start_game("insane")
		KEY_TAB:
			AppSettings.set_players_mode(2 if AppSettings.players_mode == 4 else 4)
			_build()
		KEY_B:
			AppSettings.cycle_match_length()
			_build()
		KEY_D:
			_main.switch_scene("decks")
		KEY_O:
			_main.open_options()
		KEY_ESCAPE:
			get_tree().quit()
		_:
			return false
	return true
