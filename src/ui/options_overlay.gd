class_name OptionsOverlay
extends Control
## Platform-aware Options modal: volumes, window size/fullscreen (desktop only),
## card tracker, opponent quips, card rank tooltip, card deck selector + live 4-card fan preview + Browse Decks.

signal closed
signal browse_decks_requested

const STEP := 0.05
const GOLD := Color(0.96, 0.82, 0.42)
const CREAM := Color(0.98, 0.95, 0.86)
const DIM := Color(0.80, 0.86, 0.80)

var is_open: bool = false
var _row_keys: Array[String] = []
var _selected: int = 0
var _dragging: String = ""
var _L: Dictionary = {}
var _buttons: Dictionary = {}
var _fan_cards: Array[CardSprite] = []


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	LayoutMetrics.layout_changed.connect(_on_layout_changed)
	AppSettings.settings_changed.connect(func():
		if is_open:
			_refresh_labels()
			queue_redraw()
	)
	AppSettings.deck_changed.connect(func(_id: String):
		if is_open:
			_refresh_fan()
			queue_redraw()
	)


func open() -> void:
	is_open = true
	visible = true
	_selected = 0
	_dragging = ""
	_build()
	queue_redraw()


func close() -> void:
	if not is_open:
		return
	is_open = false
	visible = false
	_dragging = ""
	AppSettings.save_settings()
	closed.emit()


func _on_layout_changed() -> void:
	if is_open:
		_build()
		queue_redraw()


## Phone portrait: near-full-width panel. Label column on the left, control column on the right;
## the deck selector gets a full-width line of its own, with its blurb and fan preview beneath.
func _make_layout_portrait() -> Dictionary:
	var font := ThemeDB.fallback_font
	var pw: float = LayoutMetrics.width - 32.0
	var px: float = LayoutMetrics.left + 16.0
	var ph: float = 1028.0
	var py: float = floorf((LayoutMetrics.top + LayoutMetrics.bottom) * 0.5 - ph * 0.5)
	var label_sz: int = 28
	var label_h: float = font.get_height(label_sz)
	var bh: float = 72.0
	var ctl_x: float = px + 28.0 + 300.0 + 8.0
	var ctl_w: float = px + pw - 28.0 - ctl_x
	var pct_w: float = 76.0
	var row_y := [py + 112.0, py + 204.0, py + 304.0, py + 400.0, py + 496.0, py + 592.0]
	return {
		"px": px, "py": py, "pw": pw, "ph": ph,
		"row_y": row_y,
		"slider_x": ctl_x, "slider_w": ctl_w - 36.0 - pct_w, "toggle_w": ctl_w,
		"label_x": px + 28.0, "label_w": 300.0, "label_sz": label_sz,
		"title_y": py + 20.0, "title_sz": 48,
		"pct_gap": 36.0, "pct_w": pct_w,
		"track_h": 20.0, "knob_r": 26.0, "track_y_off": floorf(label_h * 0.5),
		"note_off": 50.0, "note_sz": 22,
		"deck_x": px + 28.0, "deck_w": pw - 56.0, "deck_y": row_y[5] + 66.0,
		"blurb_y": py + 742.0, "blurb_sz": 22, "blurb_x": px + 28.0, "blurb_w": pw - 56.0 - 250.0,
		"fan_x": px + pw - 28.0 - 112.0, "fan_y": py + 816.0, "fan_w": 84.0, "fan_step": 38.0,
		"bh": bh, "arrow_w": 84.0, "btn_sz": 28, "arrow_sz": 32, "y_off": floorf((bh - label_h) * 0.5),
		"close_w": 270.0, "close_h": 84.0, "close_y": py + ph - 24.0 - 84.0, "close_sz": 28,
		"browse_w": 340.0, "browse_h": 84.0,
		"hint_y": py + ph + 10.0, "hint_sz": 22,
	}


func _make_layout() -> Dictionary:
	var mob := LayoutMetrics.is_mobile
	if LayoutMetrics.is_portrait:
		return _make_layout_portrait()
	if not mob:
		var px: float = 640.0 - 410.0
		var py: float = 36.0
		var pw: float = 820.0
		var ph: float = 728.0
		var row_y := [122.0, 184.0, 254.0, 308.0, 362.0, 416.0, 470.0, 528.0]
		return {
			"px": px, "py": py, "pw": pw, "ph": ph,
			"row_y": row_y,
			"slider_x": px + 295.0, "slider_w": 276.0,
			"label_x": px + 36.0, "label_w": 252.0, "label_sz": 22,
			"title_y": py + 16.0, "title_sz": 38,
			"pct_gap": 24.0, "pct_w": 80.0,
			"track_h": 10.0, "knob_r": 13.0, "track_y_off": 14.0,
			"note_off": 34.0, "note_sz": 15,
			"blurb_y": row_y[7] + 46.0, "blurb_sz": 15,
			"fan_x": px + pw - 96.0, "fan_y": 445.0, "fan_w": 64.0, "fan_step": 28.0,
			"bh": 38.0, "arrow_w": 44.0, "btn_sz": 20, "arrow_sz": 22, "y_off": 5.0,
			"close_w": 170.0, "close_h": 46.0, "close_y": py + ph - 82.0, "close_sz": 22,
			"browse_w": 180.0, "browse_h": 46.0,
			"hint_y": py + ph - 28.0, "hint_sz": 14,
		}
	var pf := LayoutMetrics.phone_factor
	var ex := LayoutMetrics.extra_x
	var pw: float = minf(1380.0, floorf(1040.0 + ex * 1.55 + 40.0 * pf))
	var ph: float = floorf(768.0 + 12.0 * pf)
	var px: float = floorf(640.0 - pw * 0.5)
	var py: float = floorf((800.0 - ph) * 0.5)
	var row_y := [108.0, 190.0, 278.0, 352.0, 426.0, 502.0]
	var label_sz: int = int(roundf(26.0 + 6.0 * pf))
	var label_h: float = ThemeDB.fallback_font.get_height(label_sz)
	var bh: float = roundf(54.0 + 8.0 * pf)
	var close_w: float = floorf(220.0 + 40.0 * pf)
	var close_h: float = roundf(56.0 + 8.0 * pf)
	return {
		"px": px, "py": py, "pw": pw, "ph": ph,
		"row_y": row_y,
		"slider_x": px + floorf(400.0 + 65.0 * pf),
		"slider_w": floorf(350.0 + ex * 0.65),
		"label_x": px + 48.0, "label_w": floorf(340.0 + 60.0 * pf), "label_sz": label_sz,
		"title_y": py + 16.0, "title_sz": int(roundf(48.0 + 8.0 * pf)),
		"pct_gap": 26.0, "pct_w": 120.0,
		"track_h": roundf(16.0 + 4.0 * pf), "knob_r": roundf(22.0 + 4.0 * pf), "track_y_off": floorf(label_h * 0.5),
		"note_off": 44.0, "note_sz": int(roundf(19.0 + 5.0 * pf)),
		"blurb_y": row_y[5] + 62.0, "blurb_sz": int(roundf(18.0 + 3.0 * pf)),
		"fan_x": px + pw - floorf(148.0 + 52.0 * pf), "fan_y": 408.0,
		"fan_w": floorf(92.0 + 36.0 * pf), "fan_step": floorf(40.0 + 16.0 * pf),
		"bh": bh, "arrow_w": roundf(76.0 + 14.0 * pf),
		"btn_sz": int(roundf(27.0 + 6.0 * pf)), "arrow_sz": int(roundf(30.0 + 6.0 * pf)),
		"y_off": floorf((bh - label_h) * 0.5),
		"close_w": close_w, "close_h": close_h, "close_y": py + ph - close_h - 46.0,
		"close_sz": int(roundf(27.0 + 6.0 * pf)),
		"browse_w": floorf(250.0 + 40.0 * pf), "browse_h": close_h,
		"hint_y": py + ph - 30.0, "hint_sz": int(roundf(19.0 + 4.0 * pf)),
	}


func _build() -> void:
	for b in _buttons.values():
		b.queue_free()
	_buttons.clear()
	for fc in _fan_cards:
		fc.queue_free()
	_fan_cards.clear()

	position = Vector2(LayoutMetrics.left, LayoutMetrics.top)
	size = Vector2(LayoutMetrics.right - LayoutMetrics.left, LayoutMetrics.bottom - LayoutMetrics.top)

	_L = _make_layout()
	var mob := LayoutMetrics.is_mobile
	_row_keys.assign(["music", "sfx", "tracker", "quips", "card_tooltip", "deck"] if mob else ["music", "sfx", "size", "full", "tracker", "quips", "card_tooltip", "deck"])

	var sx: float = _L["slider_x"] - LayoutMetrics.left
	var sw: float = _L["slider_w"]
	var bh: float = _L["bh"]
	var aw: float = _L["arrow_w"]
	var y_off: float = _L["y_off"]
	var row_y: Array = _L["row_y"]
	var top_off: float = LayoutMetrics.top
	var slate := Color(0.12, 0.22, 0.30)

	var make_btn := func(key_name: String, txt: String, bx: float, by: float, bw: float, b_h: float, fsz: int, col: Color, cb: Callable) -> void:
		var btn := StyledButton.new()
		btn.label = txt
		btn.position = Vector2(bx, by)
		btn.size = Vector2(bw, b_h)
		btn.font_size = fsz
		btn.base_color = col
		btn.clicked.connect(cb)
		add_child(btn)
		_buttons[key_name] = btn

	var r_tracker: int = _row_keys.find("tracker")
	var r_quips: int = _row_keys.find("quips")
	var r_tip: int = _row_keys.find("card_tooltip")
	var r_deck: int = _row_keys.find("deck")
	# Portrait gives toggles the whole control column and the deck selector its own full-width line.
	var tgl_w: float = float(_L.get("toggle_w", sw))
	var dsx: float = float(_L.get("deck_x", _L["slider_x"])) - LayoutMetrics.left
	var dsw: float = float(_L.get("deck_w", sw))
	var deck_row_y: float = float(_L.get("deck_y", row_y[r_deck]))

	make_btn.call("tracker", "", sx, row_y[r_tracker] - y_off - top_off, tgl_w, bh, _L["btn_sz"], slate, func():
		_selected = r_tracker
		AppSettings.toggle_tracker()
	)
	make_btn.call("quips", "", sx, row_y[r_quips] - y_off - top_off, tgl_w, bh, _L["btn_sz"], slate, func():
		_selected = r_quips
		AppSettings.toggle_quips()
	)
	make_btn.call("card_tooltip", "", sx, row_y[r_tip] - y_off - top_off, tgl_w, bh, _L["btn_sz"], slate, func():
		_selected = r_tip
		AppSettings.toggle_card_tooltip()
	)
	make_btn.call("deck_prev", "<", dsx, deck_row_y - y_off - top_off, aw, bh, _L["arrow_sz"], slate, func():
		_selected = r_deck
		DeckManager.step_style(-1)
	)
	make_btn.call("deck_next", ">", dsx + dsw - aw, deck_row_y - y_off - top_off, aw, bh, _L["arrow_sz"], slate, func():
		_selected = r_deck
		DeckManager.step_style(1)
	)

	if not mob:
		var r_size: int = _row_keys.find("size")
		var r_full: int = _row_keys.find("full")
		make_btn.call("smaller", "<", sx, row_y[r_size] - y_off - top_off, aw, bh, _L["arrow_sz"], slate, func():
			_selected = r_size
			AppSettings.step_window_size(-1)
		)
		make_btn.call("larger", ">", sx + sw - aw, row_y[r_size] - y_off - top_off, aw, bh, _L["arrow_sz"], slate, func():
			_selected = r_size
			AppSettings.step_window_size(1)
		)
		make_btn.call("full", "", sx, row_y[r_full] - y_off - top_off, sw, bh, _L["btn_sz"], slate, func():
			_selected = r_full
			AppSettings.toggle_fullscreen()
		)

	var total_w: float = _L["browse_w"] + 20.0 + _L["close_w"]
	var bx0: float = 640.0 - total_w * 0.5 - LayoutMetrics.left
	var by0: float = _L["close_y"] - top_off
	make_btn.call("browse", "All Deck Styles", bx0, by0, _L["browse_w"], _L["close_h"], _L["close_sz"], slate, func():
		close()
		browse_decks_requested.emit()
	)
	make_btn.call("close", "Close", bx0 + _L["browse_w"] + 20.0, by0, _L["close_w"], _L["close_h"], _L["close_sz"], Color(0.45, 0.07, 0.10), func():
		close()
	)

	# Fan preview cards
	var sample_ids := [0, Cards.id(2, 1), Cards.id(3, 5), Cards.id(1, 10)]
	for i in range(4):
		var k: float = float(i) - 1.5
		var cs := CardSprite.new()
		var cid: int = sample_ids[i]
		cs.setup(
			cid,
			Vector2(_L["fan_x"] + k * _L["fan_step"] - LayoutMetrics.left, _L["fan_y"] + absf(k) * 6.0 - top_off),
			k * 0.12,
			cid > 0,
			_L["fan_w"]
		)
		add_child(cs)
		_fan_cards.append(cs)

	_refresh_labels()


func _refresh_labels() -> void:
	if _buttons.has("tracker"):
		_buttons["tracker"].label = "On" if AppSettings.tracker_enabled else "Off"
	if _buttons.has("quips"):
		_buttons["quips"].label = "On" if AppSettings.quips_enabled else "Off"
	if _buttons.has("card_tooltip"):
		_buttons["card_tooltip"].label = "On" if AppSettings.card_tooltip_enabled else "Off"
	if _buttons.has("full"):
		var fs := AppSettings.is_fullscreen()
		var embedded := AppSettings.is_embedded_in_editor()
		_buttons["full"].label = "On" if fs else "Off"
		_buttons["full"].disabled_btn = embedded
		_buttons["smaller"].visible = not fs
		_buttons["larger"].visible = not fs
		_buttons["smaller"].disabled_btn = embedded or not AppSettings.can_step_window_size(-1)
		_buttons["larger"].disabled_btn = embedded or not AppSettings.can_step_window_size(1)


func _refresh_fan() -> void:
	for cs in _fan_cards:
		cs.queue_redraw()


func _over_slider(row_idx: int, local_pos: Vector2) -> bool:
	var y: float = float(_L["row_y"][row_idx]) + float(_L["track_y_off"]) - LayoutMetrics.top
	var sx: float = float(_L["slider_x"]) - LayoutMetrics.left
	var sw: float = float(_L["slider_w"])
	var pad_x: float = 28.0 if LayoutMetrics.is_mobile else 12.0
	var pad_y: float = 38.0 if LayoutMetrics.is_mobile else 18.0
	return local_pos.x >= sx - pad_x and local_pos.x <= sx + sw + pad_x and local_pos.y >= y - pad_y and local_pos.y <= y + pad_y


func _slider_val_at(local_x: float) -> float:
	var sx: float = float(_L["slider_x"]) - LayoutMetrics.left
	return clampf((local_x - sx) / float(_L["slider_w"]), 0.0, 1.0)


func _gui_input(event: InputEvent) -> void:
	if not is_open:
		return
	var ox: float = -LayoutMetrics.left
	var oy: float = -LayoutMetrics.top
	var panel_rect := Rect2(float(_L["px"]) + ox, float(_L["py"]) + oy, float(_L["pw"]), float(_L["ph"]))

	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			for row_i in range(2):
				var which := "music" if row_i == 0 else "sfx"
				if _over_slider(row_i, event.position):
					_selected = row_i
					_dragging = which
					_apply_slider(which, _slider_val_at(event.position.x))
					accept_event()
					return
			if not panel_rect.has_point(event.position):
				close()
				accept_event()
		else:
			_finish_drag()
	elif event is InputEventMouseMotion and not _dragging.is_empty():
		_apply_slider(_dragging, _slider_val_at(event.position.x))
		accept_event()
	elif event is InputEventScreenTouch:
		if event.pressed:
			for row_i in range(2):
				var which := "music" if row_i == 0 else "sfx"
				if _over_slider(row_i, event.position):
					_selected = row_i
					_dragging = which
					_apply_slider(which, _slider_val_at(event.position.x))
					accept_event()
					return
			if not panel_rect.has_point(event.position):
				close()
				accept_event()
		else:
			_finish_drag()
	elif event is InputEventScreenDrag and not _dragging.is_empty():
		_apply_slider(_dragging, _slider_val_at(event.position.x))
		accept_event()


func _apply_slider(which: String, val: float) -> void:
	if which == "music":
		AppSettings.set_music_volume(val)
	else:
		AppSettings.set_sfx_volume(val)
	queue_redraw()


func _finish_drag() -> void:
	if not _dragging.is_empty():
		var w := _dragging
		_dragging = ""
		AppSettings.save_settings()
		if w == "sfx":
			SfxManager.play("play")


func handle_key(key: Key) -> bool:
	if not is_open:
		return false
	var row_key: String = _row_keys[_selected]
	match key:
		KEY_ESCAPE, KEY_O:
			close()
		KEY_UP:
			_selected = (_selected - 1 + _row_keys.size()) % _row_keys.size()
			queue_redraw()
		KEY_DOWN, KEY_TAB:
			_selected = (_selected + 1) % _row_keys.size()
			queue_redraw()
		KEY_LEFT, KEY_RIGHT:
			var dir: int = -1 if key == KEY_LEFT else 1
			match row_key:
				"music":
					AppSettings.set_music_volume(AppSettings.music_volume + float(dir) * STEP)
					AppSettings.save_settings()
				"sfx":
					AppSettings.set_sfx_volume(AppSettings.sfx_volume + float(dir) * STEP)
					AppSettings.save_settings()
					SfxManager.play("play")
				"size":
					AppSettings.step_window_size(dir)
				"full":
					AppSettings.toggle_fullscreen()
				"tracker":
					AppSettings.toggle_tracker()
				"quips":
					AppSettings.toggle_quips()
				"card_tooltip":
					AppSettings.toggle_card_tooltip()
				"deck":
					DeckManager.step_style(dir)
			queue_redraw()
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
			match row_key:
				"full": AppSettings.toggle_fullscreen()
				"tracker": AppSettings.toggle_tracker()
				"quips": AppSettings.toggle_quips()
				"card_tooltip": AppSettings.toggle_card_tooltip()
				_: close()
		_:
			return false
	return true


func _draw() -> void:
	if not is_open:
		return
	var ox: float = -LayoutMetrics.left
	var oy: float = -LayoutMetrics.top
	var font := ThemeDB.fallback_font

	draw_rect(LayoutMetrics.dim_rect(size), Color(0, 0, 0, 0.6))
	var px: float = float(_L["px"]) + ox
	var py: float = float(_L["py"]) + oy
	var pw: float = float(_L["pw"])
	var ph: float = float(_L["ph"])
	DrawUtils.draw_round_rect_fill(self, Rect2(px, py, pw, ph), 12.0, Color(0.03, 0.08, 0.05, 0.95))
	DrawUtils.draw_round_rect_line(self, Rect2(px, py, pw, ph), 12.0, Color(0.86, 0.68, 0.28, 0.85), 2.0)

	DrawUtils.draw_text_centered(self, font, _L["title_sz"], "Options", Rect2(640 + ox - 400, _L["title_y"] + oy, 800, 56), GOLD, true)

	_draw_slider(0, "Music volume", AppSettings.music_volume, ox, oy, font)
	_draw_slider(1, "Sound effects", AppSettings.sfx_volume, ox, oy, font)

	var note := ""
	if AppSettings.muted:
		note = "Sound is muted" if LayoutMetrics.is_mobile else "Sound is muted (M)"
	elif not AppSettings.music_enabled:
		note = "Music is switched off" if LayoutMetrics.is_mobile else "Music is switched off (N)"
	if not note.is_empty():
		DrawUtils.draw_text_centered(self, font, _L["note_sz"], note, Rect2(640 + ox - 400, float(_L["row_y"][1]) + float(_L["note_off"]) + oy, 800, 30), Color(0.95, 0.85, 0.65, 0.85))

	var lx: float = float(_L["label_x"]) + ox
	var sx: float = float(_L["slider_x"]) + ox
	var sw: float = float(_L["slider_w"])
	var lsz: int = int(_L["label_sz"])

	if not LayoutMetrics.is_mobile:
		var r_size: int = _row_keys.find("size")
		var r_full: int = _row_keys.find("full")
		var fs := AppSettings.is_fullscreen()
		_draw_row_label(font, "Window size", lx, float(_L["row_y"][r_size]) + oy, lsz, _selected == r_size)
		var win := get_window()
		var wsz: Vector2i = win.size if win != null else DisplayServer.window_get_size()
		var sz_txt := "Fullscreen" if fs else ("%d × %d" % [wsz.x, wsz.y])
		DrawUtils.draw_text_centered(self, font, lsz, sz_txt, Rect2(sx, float(_L["row_y"][r_size]) + oy, sw, font.get_height(lsz)), DIM if fs else CREAM)
		_draw_row_label(font, "Fullscreen", lx, float(_L["row_y"][r_full]) + oy, lsz, _selected == r_full)
		if AppSettings.is_embedded_in_editor():
			DrawUtils.draw_text_centered(self, font, 14, "Editor embedded preview locks resize/fullscreen — uncheck 'Embed Game on Next Play' or run standalone", Rect2(640 + ox - 360, float(_L["close_y"]) - 28.0 + oy, 720, 22), Color(0.95, 0.85, 0.65, 0.88))

	var r_tracker: int = _row_keys.find("tracker")
	_draw_row_label(font, "Card tracker", lx, float(_L["row_y"][r_tracker]) + oy, lsz, _selected == r_tracker)

	var r_quips: int = _row_keys.find("quips")
	_draw_row_label(font, "Opponent quips", lx, float(_L["row_y"][r_quips]) + oy, lsz, _selected == r_quips)

	var r_tip: int = _row_keys.find("card_tooltip")
	_draw_row_label(font, "Show card rank tooltip", lx, float(_L["row_y"][r_tip]) + oy, lsz, _selected == r_tip)

	var r_deck: int = _row_keys.find("deck")
	var st := DeckManager.current_style()
	var deck_num := DeckManager.style_index() + 1
	var deck_tot := DeckManager.get_styles().size()
	_draw_row_label(font, "Card deck", lx, float(_L["row_y"][r_deck]) + oy, lsz, _selected == r_deck)
	# The selector normally shares the label's row and the control column; portrait moves it to its own line.
	var sel_x: float = float(_L.get("deck_x", _L["slider_x"])) + ox
	var sel_w: float = float(_L.get("deck_w", sw))
	var deck_y: float = float(_L.get("deck_y", _L["row_y"][r_deck])) + oy
	var deck_h: float = font.get_height(lsz)
	var dfh: float = clampf(deck_h * 0.68, 14.0, 26.0 if LayoutMetrics.is_portrait else 19.0)
	var dfw: float = roundf(dfh * 1.5)
	var dgap: float = 8.0
	var dname: String = st["name"]
	var inner_w: float = sel_w - 2.0 * float(_L["arrow_w"]) - 12.0
	var name_sz: int = lsz
	var dtw: float = font.get_string_size(dname, HORIZONTAL_ALIGNMENT_LEFT, -1, name_sz).x
	while name_sz > 11 and dfw + dgap + dtw > inner_w:
		name_sz -= 1
		dtw = font.get_string_size(dname, HORIZONTAL_ALIGNMENT_LEFT, -1, name_sz).x
	var dsx: float = sel_x + (sel_w - (dfw + dgap + dtw)) * 0.5
	var nh: float = font.get_height(name_sz)
	DrawUtils.draw_flag(self, DeckStyles.country_code(DeckManager.current_id), Rect2(dsx, deck_y + (deck_h - dfh) * 0.5, dfw, dfh))
	draw_string(font, Vector2(dsx + dfw + dgap, deck_y + (deck_h - nh) * 0.5 + font.get_ascent(name_sz)), dname, HORIZONTAL_ALIGNMENT_LEFT, -1, name_sz, CREAM)
	var deck_meta := "(%d/%d)  %s" % [deck_num, deck_tot, st["blurb"]]
	if _L.has("blurb_w"):
		var blurb_w: float = float(_L["blurb_w"])
		DrawUtils.draw_text_wrapped(self, font, _L["blurb_sz"], deck_meta, float(_L["blurb_x"]) + ox + blurb_w * 0.5, float(_L["blurb_y"]) + oy, blurb_w, Color(0.95, 0.85, 0.65, 0.85))
	else:
		DrawUtils.draw_text_centered(self, font, _L["blurb_sz"], deck_meta, Rect2(640 + ox - 560, float(_L["blurb_y"]) + oy, 1120, 30), Color(0.95, 0.85, 0.65, 0.85))

	# The portrait panel is nearly full width and has a Close button; a hint floating over the screen behind it only adds clutter.
	if not LayoutMetrics.is_portrait:
		var hint := "Tap outside to close" if LayoutMetrics.is_mobile else "Up / Down choose   ·   Left / Right change   ·   Esc closes"
		DrawUtils.draw_text_centered(self, font, _L["hint_sz"], hint, Rect2(640 + ox - 500, float(_L["hint_y"]) + oy, 1000, 26), Color(1, 1, 1, 0.45))


func _draw_row_label(font: Font, text: String, x: float, y: float, sz: int, active: bool) -> void:
	var col := GOLD if active else CREAM
	var max_w: float = float(_L.get("label_w", 999.0)) - 8.0
	var draw_sz: int = sz
	while draw_sz > 14 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, draw_sz).x > max_w:
		draw_sz -= 1
	var by: float = y + (font.get_height(sz) - font.get_height(draw_sz)) * 0.5 + font.get_ascent(draw_sz)
	draw_string(font, Vector2(x + 1.5, by + 1.5), text, HORIZONTAL_ALIGNMENT_LEFT, -1, draw_sz, Color(0, 0, 0, 0.5))
	draw_string(font, Vector2(x, by), text, HORIZONTAL_ALIGNMENT_LEFT, -1, draw_sz, col)


func _draw_slider(row_idx: int, label: String, val: float, ox: float, oy: float, font: Font) -> void:
	var y: float = float(_L["row_y"][row_idx]) + oy
	var lx: float = float(_L["label_x"]) + ox
	var sx: float = float(_L["slider_x"]) + ox
	var sw: float = float(_L["slider_w"])
	var lsz: int = int(_L["label_sz"])
	_draw_row_label(font, label, lx, y, lsz, _selected == row_idx)

	var ty: float = y + float(_L["track_y_off"])
	var th: float = float(_L["track_h"])
	var r: float = th * 0.5
	DrawUtils.draw_round_rect_fill(self, Rect2(sx, ty - r, sw, th), r, Color(0, 0, 0, 0.45))
	if val > 0.001:
		DrawUtils.draw_round_rect_fill(self, Rect2(sx, ty - r, sw * val, th), r, Color(0.86, 0.68, 0.28, 1.0))
	var kx: float = sx + sw * val
	var kr: float = float(_L["knob_r"])
	draw_circle(Vector2(kx + 2, ty + 3), kr, Color(0, 0, 0, 0.35))
	draw_circle(Vector2(kx, ty), kr, Color(1.0, 0.92, 0.6) if _selected == row_idx else CREAM)
	DrawUtils.draw_ellipse_line(self, Vector2(kx, ty), kr, kr, Color(0.45, 0.07, 0.10), 3.0 if LayoutMetrics.is_mobile else 2.0, 24)
	var pct_str := "%d%%" % int(roundf(val * 100.0))
	draw_string(font, Vector2(sx + sw + float(_L["pct_gap"]), y + font.get_ascent(lsz)), pct_str, HORIZONTAL_ALIGNMENT_LEFT, -1, lsz, CREAM)
