class_name OptionsOverlay
extends Control
## Platform-aware Options modal: volumes, language selector (+ 36-language scrollable picker),
## window size/fullscreen (desktop only), card tracker, opponent quips, card rank tooltip,
## card deck selector + live 4-card fan preview + Browse Decks.

signal closed
signal browse_decks_requested

const STEP := 0.05
const GOLD := Color(0.96, 0.82, 0.42)
const CREAM := Color(0.98, 0.95, 0.86)
const DIM := Color(0.80, 0.86, 0.80)

var is_open: bool = false
var is_lang_picker_open: bool = false
var _row_keys: Array[String] = []
var _selected: int = 0
var _dragging: String = ""
var _L: Dictionary = {}
var _buttons: Dictionary = {}
var _fan_cards: Array[CardSprite] = []

# Scrollable 36-language picker sub-modal state
var _lang_modal: Control = null
var _lang_clip: Control = null
var _lang_canvas: Control = null
var _lang_panel: Rect2 = Rect2()
var _lang_list_rect: Rect2 = Rect2()
var _lang_items: Array[Dictionary] = [] # { "code": String, "title": String, "sub": String, "rect": Rect2 }
var _lang_scroll_y: float = 0.0
var _lang_max_scroll: float = 0.0
var _lang_hover_idx: int = -1
var _lang_drag_active: bool = false
var _lang_drag_moved: bool = false
var _lang_drag_start_y: float = 0.0
var _lang_drag_last_y: float = 0.0
var _lang_drag_travel: float = 0.0
var _lang_sb_dragging: bool = false
var _lang_sb_offset: float = 0.0


func _init() -> void:
	layout_direction = Control.LAYOUT_DIRECTION_LTR


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	LayoutMetrics.layout_changed.connect(_on_layout_changed)
	AppSettings.settings_changed.connect(func():
		if is_open:
			_refresh_labels()
			queue_redraw()
			if _lang_canvas != null:
				_lang_canvas.queue_redraw()
	)
	AppSettings.deck_changed.connect(func(_id: String):
		if is_open:
			_refresh_fan()
			queue_redraw()
	)
	AppSettings.language_changed.connect(func(_loc: String):
		if is_open:
			var keep_picker: bool = is_lang_picker_open
			_build()
			if keep_picker:
				_build_lang_picker()
			queue_redraw()
	)


func open() -> void:
	is_open = true
	is_lang_picker_open = false
	visible = true
	_selected = 0
	_dragging = ""
	_build()
	queue_redraw()


func close() -> void:
	if not is_open:
		return
	close_language_picker()
	is_open = false
	visible = false
	_dragging = ""
	AppSettings.save_settings()
	closed.emit()


func open_language_picker() -> void:
	if not is_open:
		return
	is_lang_picker_open = true
	_build_lang_picker()


func close_language_picker() -> void:
	is_lang_picker_open = false
	_lang_sb_dragging = false
	_lang_drag_active = false
	if _lang_modal != null:
		_lang_modal.queue_free()
		_lang_modal = null
		_lang_clip = null
		_lang_canvas = null
	_lang_items.clear()


func _on_layout_changed() -> void:
	if is_open:
		var keep_picker: bool = is_lang_picker_open
		_build()
		if keep_picker:
			_build_lang_picker()
		queue_redraw()


## Phone portrait: near-full-width panel with 7 rows (music, sfx, language, tracker, quips,
## tooltip, deck); the deck selector sits on its own full-width line above its blurb and fan.
func _make_layout_portrait() -> Dictionary:
	var font := DrawUtils.ui_font()
	var pw: float = LayoutMetrics.width - 32.0
	var px: float = LayoutMetrics.left + 16.0
	var ph: float = minf(LayoutMetrics.height - 32.0, 1104.0)
	var py: float = floorf((LayoutMetrics.top + LayoutMetrics.bottom) * 0.5 - ph * 0.5)
	var label_sz: int = 28
	var label_h: float = font.get_height(label_sz)
	var bh: float = 70.0
	var ctl_x: float = px + 28.0 + 300.0 + 8.0
	var ctl_w: float = px + pw - 28.0 - ctl_x
	var pct_w: float = 76.0
	var row_y := [
		py + 102.0, # music
		py + 188.0, # sfx
		py + 280.0, # language
		py + 368.0, # tracker
		py + 456.0, # quips
		py + 544.0, # card_tooltip
		py + 632.0, # deck
	]
	return {
		"px": px, "py": py, "pw": pw, "ph": ph,
		"row_y": row_y,
		"slider_x": ctl_x, "slider_w": ctl_w - 36.0 - pct_w, "toggle_w": ctl_w,
		"label_x": px + 28.0, "label_w": 300.0, "label_sz": label_sz,
		"title_y": py + 18.0, "title_sz": 48,
		"pct_gap": 36.0, "pct_w": pct_w,
		"track_h": 20.0, "knob_r": 25.0, "track_y_off": floorf(label_h * 0.5),
		"note_off": 46.0, "note_sz": 22,
		"deck_x": px + 28.0, "deck_w": pw - 56.0, "deck_y": row_y[6] + 62.0,
		"blurb_y": py + 776.0, "blurb_sz": 22, "blurb_x": px + 28.0, "blurb_w": pw - 56.0 - 250.0,
		"fan_x": px + pw - 28.0 - 112.0, "fan_y": py + 852.0, "fan_w": 84.0, "fan_step": 38.0,
		"bh": bh, "arrow_w": 76.0, "btn_sz": 26, "arrow_sz": 30, "y_off": floorf((bh - label_h) * 0.5),
		"close_w": 270.0, "close_h": 84.0, "close_y": py + ph - 22.0 - 84.0, "close_sz": 28,
		"browse_w": 340.0, "browse_h": 84.0,
		"hint_y": py + ph + 10.0, "hint_sz": 22,
	}


func _make_layout() -> Dictionary:
	var mob := LayoutMetrics.is_mobile
	if LayoutMetrics.is_portrait:
		return _make_layout_portrait()
	if not mob:
		var px: float = 640.0 - 410.0
		var py: float = 22.0
		var pw: float = 820.0
		var ph: float = 756.0
		# 9 rows: music, sfx, language, size, full, tracker, quips, card_tooltip, deck
		var row_y := [100.0, 156.0, 222.0, 272.0, 322.0, 372.0, 422.0, 472.0, 526.0]
		return {
			"px": px, "py": py, "pw": pw, "ph": ph,
			"row_y": row_y,
			"slider_x": px + 295.0, "slider_w": 276.0,
			"label_x": px + 36.0, "label_w": 252.0, "label_sz": 22,
			"title_y": py + 12.0, "title_sz": 38,
			"pct_gap": 24.0, "pct_w": 80.0,
			"track_h": 10.0, "knob_r": 13.0, "track_y_off": 14.0,
			"note_off": 32.0, "note_sz": 15,
			"blurb_y": row_y[8] + 44.0, "blurb_sz": 15,
			"fan_x": px + pw - 96.0, "fan_y": 445.0, "fan_w": 64.0, "fan_step": 28.0,
			"bh": 36.0, "arrow_w": 42.0, "btn_sz": 19, "arrow_sz": 21, "y_off": 4.0,
			"close_w": 170.0, "close_h": 46.0, "close_y": py + ph - 82.0, "close_sz": 22,
			"browse_w": 190.0, "browse_h": 46.0,
			"hint_y": py + ph - 28.0, "hint_sz": 14,
		}
	var pf := LayoutMetrics.phone_factor
	var ex := LayoutMetrics.extra_x
	var pw: float = minf(1380.0, floorf(1040.0 + ex * 1.55 + 40.0 * pf))
	var ph: float = floorf(774.0 + 8.0 * pf)
	var px: float = floorf(640.0 - pw * 0.5)
	var py: float = floorf((800.0 - ph) * 0.5)
	# 7 rows: music, sfx, language, tracker, quips, card_tooltip, deck
	var row_y := [94.0, 166.0, 244.0, 310.0, 376.0, 442.0, 510.0]
	var label_sz: int = int(roundf(26.0 + 5.0 * pf))
	var label_h: float = DrawUtils.ui_font().get_height(label_sz)
	var bh: float = roundf(50.0 + 6.0 * pf)
	var close_w: float = floorf(220.0 + 40.0 * pf)
	var close_h: float = roundf(54.0 + 8.0 * pf)
	return {
		"px": px, "py": py, "pw": pw, "ph": ph,
		"row_y": row_y,
		"slider_x": px + floorf(400.0 + 65.0 * pf),
		"slider_w": floorf(350.0 + ex * 0.65),
		"label_x": px + 48.0, "label_w": floorf(340.0 + 60.0 * pf), "label_sz": label_sz,
		"title_y": py + 14.0, "title_sz": int(roundf(46.0 + 8.0 * pf)),
		"pct_gap": 26.0, "pct_w": 120.0,
		"track_h": roundf(16.0 + 4.0 * pf), "knob_r": roundf(21.0 + 4.0 * pf), "track_y_off": floorf(label_h * 0.5),
		"note_off": 40.0, "note_sz": int(roundf(18.0 + 4.0 * pf)),
		"blurb_y": row_y[6] + 58.0, "blurb_sz": int(roundf(18.0 + 3.0 * pf)),
		"fan_x": px + pw - floorf(148.0 + 52.0 * pf), "fan_y": 408.0,
		"fan_w": floorf(92.0 + 36.0 * pf), "fan_step": floorf(40.0 + 16.0 * pf),
		"bh": bh, "arrow_w": roundf(68.0 + 12.0 * pf),
		"btn_sz": int(roundf(25.0 + 5.0 * pf)), "arrow_sz": int(roundf(28.0 + 5.0 * pf)),
		"y_off": floorf((bh - label_h) * 0.5),
		"close_w": close_w, "close_h": close_h, "close_y": py + ph - close_h - 44.0,
		"close_sz": int(roundf(26.0 + 5.0 * pf)),
		"browse_w": floorf(250.0 + 40.0 * pf), "browse_h": close_h,
		"hint_y": py + ph - 28.0, "hint_sz": int(roundf(18.0 + 4.0 * pf)),
	}


func _build() -> void:
	for b in _buttons.values():
		b.queue_free()
	_buttons.clear()
	for fc in _fan_cards:
		fc.queue_free()
	_fan_cards.clear()
	if _lang_modal != null:
		_lang_modal.queue_free()
		_lang_modal = null
		_lang_clip = null
		_lang_canvas = null

	position = Vector2(LayoutMetrics.left, LayoutMetrics.top)
	size = Vector2(LayoutMetrics.right - LayoutMetrics.left, LayoutMetrics.bottom - LayoutMetrics.top)

	_L = _make_layout()
	var mob := LayoutMetrics.is_mobile
	_row_keys.assign(
		["music", "sfx", "language", "tracker", "quips", "card_tooltip", "deck"] if mob
		else ["music", "sfx", "language", "size", "full", "tracker", "quips", "card_tooltip", "deck"]
	)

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

	var r_lang: int = _row_keys.find("language")
	var r_tracker: int = _row_keys.find("tracker")
	var r_quips: int = _row_keys.find("quips")
	var r_tip: int = _row_keys.find("card_tooltip")
	var r_deck: int = _row_keys.find("deck")
	var tgl_w: float = float(_L.get("toggle_w", sw))
	var dsx: float = float(_L.get("deck_x", _L["slider_x"])) - LayoutMetrics.left
	var dsw: float = float(_L.get("deck_w", sw))
	var deck_row_y: float = float(_L.get("deck_y", row_y[r_deck]))

	# Language row: <  [clickable picker pill]  >
	var lang_gap: float = 6.0
	var lang_aw: float = minf(aw, floorf(tgl_w * 0.22))
	make_btn.call("lang_prev", "\u2066<\u2069", sx, row_y[r_lang] - y_off - top_off, lang_aw, bh, _L["arrow_sz"], slate, func():
		_selected = r_lang
		AppSettings.call_deferred("step_language", -1)
	)
	make_btn.call("lang_pick", "", sx + lang_aw + lang_gap, row_y[r_lang] - y_off - top_off, tgl_w - 2.0 * (lang_aw + lang_gap), bh, _L["btn_sz"], Color(0.10, 0.26, 0.20), func():
		_selected = r_lang
		call_deferred("open_language_picker")
	)
	make_btn.call("lang_next", "\u2066>\u2069", sx + tgl_w - lang_aw, row_y[r_lang] - y_off - top_off, lang_aw, bh, _L["arrow_sz"], slate, func():
		_selected = r_lang
		AppSettings.call_deferred("step_language", 1)
	)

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
	make_btn.call("deck_prev", "\u2066<\u2069", dsx, deck_row_y - y_off - top_off, aw, bh, _L["arrow_sz"], slate, func():
		_selected = r_deck
		DeckManager.step_style(-1)
	)
	make_btn.call("deck_next", "\u2066>\u2069", dsx + dsw - aw, deck_row_y - y_off - top_off, aw, bh, _L["arrow_sz"], slate, func():
		_selected = r_deck
		DeckManager.step_style(1)
	)

	if not mob:
		var r_size: int = _row_keys.find("size")
		var r_full: int = _row_keys.find("full")
		make_btn.call("smaller", "\u2066<\u2069", sx, row_y[r_size] - y_off - top_off, aw, bh, _L["arrow_sz"], slate, func():
			_selected = r_size
			AppSettings.step_window_size(-1)
		)
		make_btn.call("larger", "\u2066>\u2069", sx + sw - aw, row_y[r_size] - y_off - top_off, aw, bh, _L["arrow_sz"], slate, func():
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
	make_btn.call("browse", Locales.t("OPT_ALL_DECK_STYLES"), bx0, by0, _L["browse_w"], _L["close_h"], _L["close_sz"], slate, func():
		close()
		browse_decks_requested.emit()
	)
	make_btn.call("close", Locales.t("UI_CLOSE"), bx0 + _L["browse_w"] + 20.0, by0, _L["close_w"], _L["close_h"], _L["close_sz"], Color(0.45, 0.07, 0.10), func():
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


func _language_button_text() -> String:
	var nat: String = Locales.native_name(AppSettings.active_locale)
	if AppSettings.language_pref == "auto":
		return Locales.t("OPT_LANG_AUTO_FMT") % nat
	return nat


func _refresh_labels() -> void:
	var on_lbl := Locales.t("UI_ON")
	var off_lbl := Locales.t("UI_OFF")
	if _buttons.has("lang_pick"):
		_buttons["lang_pick"].label = _language_button_text()
	if _buttons.has("tracker"):
		_buttons["tracker"].label = on_lbl if AppSettings.tracker_enabled else off_lbl
	if _buttons.has("quips"):
		_buttons["quips"].label = on_lbl if AppSettings.quips_enabled else off_lbl
	if _buttons.has("card_tooltip"):
		_buttons["card_tooltip"].label = on_lbl if AppSettings.card_tooltip_enabled else off_lbl
	if _buttons.has("full"):
		var fs := AppSettings.is_fullscreen()
		var embedded := AppSettings.is_embedded_in_editor()
		_buttons["full"].label = on_lbl if fs else off_lbl
		_buttons["full"].disabled_btn = embedded
		_buttons["smaller"].visible = not fs
		_buttons["larger"].visible = not fs
		_buttons["smaller"].disabled_btn = embedded or not AppSettings.can_step_window_size(-1)
		_buttons["larger"].disabled_btn = embedded or not AppSettings.can_step_window_size(1)


func _refresh_fan() -> void:
	for cs in _fan_cards:
		cs.queue_redraw()


# --- Scrollable 36-language picker sub-modal ---

func _build_lang_picker() -> void:
	if _lang_modal != null:
		_lang_modal.queue_free()
	_lang_items.clear()
	_lang_hover_idx = -1
	_lang_drag_active = false
	_lang_sb_dragging = false

	_lang_modal = Control.new()
	_lang_modal.layout_direction = Control.LAYOUT_DIRECTION_LTR
	_lang_modal.position = Vector2.ZERO
	_lang_modal.size = size
	_lang_modal.mouse_filter = Control.MOUSE_FILTER_STOP
	_lang_modal.draw.connect(_draw_lang_modal)
	_lang_modal.gui_input.connect(_on_lang_modal_input)
	add_child(_lang_modal)

	var portrait: bool = LayoutMetrics.is_portrait
	var pf := LayoutMetrics.phone_factor
	var ex := LayoutMetrics.extra_x
	var pw: float
	var ph: float
	var cols: int
	var cell_h: float
	var gap: float
	var head_h: float
	var foot_h: float
	var close_w: float
	var close_h: float
	var close_sz: int

	if portrait:
		pw = size.x - 32.0
		ph = minf(size.y - 40.0, 1140.0)
		cols = 2
		cell_h = 84.0
		gap = 10.0
		head_h = 76.0
		close_w = 280.0
		close_h = 84.0
		close_sz = 28
		foot_h = close_h + 36.0
	elif LayoutMetrics.is_mobile:
		pw = minf(1240.0, floorf(1020.0 + ex * 1.4))
		ph = 720.0
		cols = 3
		cell_h = 68.0
		gap = 12.0
		head_h = 66.0
		close_w = 220.0
		close_h = 54.0
		close_sz = 26
		foot_h = close_h + 34.0
	else:
		pw = 880.0
		ph = 670.0
		cols = 3
		cell_h = 56.0
		gap = 10.0
		head_h = 60.0
		close_w = 180.0
		close_h = 46.0
		close_sz = 22
		foot_h = close_h + 32.0

	var px: float = floorf((size.x - pw) * 0.5)
	var py: float = floorf((size.y - ph) * 0.5)
	_lang_panel = Rect2(px, py, pw, ph)

	var sb_reserve: float = 20.0
	var pad_x: float = 20.0
	_lang_list_rect = Rect2(px + pad_x, py + head_h, pw - pad_x * 2.0 - sb_reserve, ph - head_h - foot_h)

	var entries: Array[Dictionary] = []
	var os_det: String = Locales.resolve_os_locale(OS.get_locale())
	entries.append({
		"code": "auto",
		"title": Locales.t("OPT_LANG_AUTO"),
		"sub": Locales.native_name(os_det),
	})
	for loc in Locales.ALL:
		entries.append({
			"code": String(loc["code"]),
			"title": String(loc["native"]),
			"sub": String(loc["english"]),
		})

	var cell_w: float = floorf((_lang_list_rect.size.x - gap * float(cols - 1)) / float(cols))
	var rows: int = int(ceil(float(entries.size()) / float(cols)))
	var total_h: float = maxf(_lang_list_rect.size.y, float(rows) * cell_h + float(maxi(0, rows - 1)) * gap)
	_lang_max_scroll = maxf(0.0, total_h - _lang_list_rect.size.y)

	var active_y: float = 0.0
	for i in range(entries.size()):
		var col_i: int = i % cols
		var row_i: int = int(i / cols)
		var rect := Rect2(float(col_i) * (cell_w + gap), float(row_i) * (cell_h + gap), cell_w, cell_h)
		var item: Dictionary = entries[i]
		item["rect"] = rect
		_lang_items.append(item)
		if String(item["code"]) == AppSettings.language_pref:
			active_y = rect.position.y

	_lang_scroll_y = clampf(active_y - _lang_list_rect.size.y * 0.35, 0.0, _lang_max_scroll)

	_lang_clip = Control.new()
	_lang_clip.layout_direction = Control.LAYOUT_DIRECTION_LTR
	_lang_clip.position = _lang_list_rect.position
	_lang_clip.size = _lang_list_rect.size
	_lang_clip.clip_contents = true
	_lang_clip.mouse_filter = Control.MOUSE_FILTER_PASS
	_lang_modal.add_child(_lang_clip)

	_lang_canvas = Control.new()
	_lang_canvas.layout_direction = Control.LAYOUT_DIRECTION_LTR
	_lang_canvas.position = Vector2(0.0, -_lang_scroll_y)
	_lang_canvas.size = Vector2(_lang_list_rect.size.x, total_h)
	_lang_canvas.mouse_filter = Control.MOUSE_FILTER_STOP
	_lang_canvas.draw.connect(_draw_lang_items)
	_lang_canvas.gui_input.connect(_on_lang_list_input)
	_lang_clip.add_child(_lang_canvas)

	var cls := StyledButton.new()
	cls.label = Locales.t("UI_CLOSE")
	cls.position = Vector2(px + (pw - close_w) * 0.5, py + ph - close_h - 14.0)
	cls.size = Vector2(close_w, close_h)
	cls.font_size = close_sz
	cls.base_color = Color(0.45, 0.07, 0.10)
	cls.clicked.connect(func(): call_deferred("close_language_picker"))
	_lang_modal.add_child(cls)


func _select_language_from_picker(code: String) -> void:
	close_language_picker()
	AppSettings.set_language(code)


func _set_lang_scroll(val: float) -> void:
	var clamped := clampf(val, 0.0, _lang_max_scroll)
	if not is_equal_approx(clamped, _lang_scroll_y):
		_lang_scroll_y = clamped
		if _lang_canvas != null:
			_lang_canvas.position.y = -_lang_scroll_y
			_lang_canvas.queue_redraw()
		if _lang_modal != null:
			_lang_modal.queue_redraw()


func _lang_scrollbar_geom() -> Dictionary:
	var track_x: float = _lang_list_rect.end.x + 8.0
	var track_w: float = 10.0
	var track := Rect2(track_x, _lang_list_rect.position.y, track_w, _lang_list_rect.size.y)
	var hit := Rect2(_lang_list_rect.end.x, _lang_list_rect.position.y, 24.0, _lang_list_rect.size.y)
	var view_frac: float = _lang_list_rect.size.y / maxf(1.0, _lang_list_rect.size.y + _lang_max_scroll)
	var thumb_h: float = maxf(40.0, _lang_list_rect.size.y * view_frac)
	var span: float = maxf(1.0, _lang_list_rect.size.y - thumb_h)
	var frac: float = (_lang_scroll_y / _lang_max_scroll) if _lang_max_scroll > 0.0 else 0.0
	var thumb := Rect2(track_x, _lang_list_rect.position.y + frac * span, track_w, thumb_h)
	return { "track": track, "hit": hit, "thumb": thumb, "thumb_h": thumb_h }


func _set_lang_scroll_from_thumb_y(new_thumb_y: float) -> void:
	if _lang_max_scroll <= 1.0:
		return
	var g := _lang_scrollbar_geom()
	var span: float = maxf(1.0, _lang_list_rect.size.y - float(g["thumb_h"]))
	var t: float = clampf((new_thumb_y - _lang_list_rect.position.y) / span, 0.0, 1.0)
	_set_lang_scroll(t * _lang_max_scroll)


func _on_lang_modal_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_set_lang_scroll(_lang_scroll_y - 72.0)
			_lang_modal.accept_event()
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_set_lang_scroll(_lang_scroll_y + 72.0)
			_lang_modal.accept_event()
		elif event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				if _lang_max_scroll > 1.0:
					var g := _lang_scrollbar_geom()
					if (g["hit"] as Rect2).has_point(event.position):
						var thumb: Rect2 = g["thumb"]
						if event.position.y >= thumb.position.y - 4.0 and event.position.y <= thumb.end.y + 4.0:
							_lang_sb_offset = event.position.y - thumb.position.y
						else:
							_lang_sb_offset = float(g["thumb_h"]) * 0.5
							_set_lang_scroll_from_thumb_y(event.position.y - _lang_sb_offset)
						_lang_sb_dragging = true
						_lang_modal.accept_event()
						return
				_lang_modal.accept_event()
				if not _lang_panel.has_point(event.position):
					call_deferred("close_language_picker")
			elif _lang_sb_dragging:
				_lang_sb_dragging = false
				_lang_modal.accept_event()
	elif event is InputEventMouseMotion and _lang_sb_dragging:
		_set_lang_scroll_from_thumb_y(event.position.y - _lang_sb_offset)
		_lang_modal.accept_event()
	elif event is InputEventScreenTouch:
		if event.pressed:
			_lang_modal.accept_event()
			if not _lang_panel.has_point(event.position):
				call_deferred("close_language_picker")
		elif _lang_sb_dragging:
			_lang_sb_dragging = false
			_lang_modal.accept_event()
	elif event is InputEventScreenDrag and _lang_sb_dragging:
		_set_lang_scroll_from_thumb_y(event.position.y - _lang_sb_offset)
		_lang_modal.accept_event()


func _hit_lang_item(local_pos: Vector2) -> int:
	for i in range(_lang_items.size()):
		if (_lang_items[i]["rect"] as Rect2).has_point(local_pos):
			return i
	return -1


func _on_lang_list_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_set_lang_scroll(_lang_scroll_y - 72.0)
			_lang_canvas.accept_event()
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_set_lang_scroll(_lang_scroll_y + 72.0)
			_lang_canvas.accept_event()
		elif event.button_index == MOUSE_BUTTON_LEFT:
			_lang_canvas.accept_event()
			if event.pressed:
				_lang_drag_active = true
				_lang_drag_moved = false
				_lang_drag_start_y = event.global_position.y
				_lang_drag_last_y = event.global_position.y
			else:
				if _lang_drag_active and not _lang_drag_moved:
					var idx := _hit_lang_item(event.position)
					if idx >= 0:
						var code: String = _lang_items[idx]["code"]
						call_deferred("_select_language_from_picker", code)
				_lang_drag_active = false
	elif event is InputEventMouseMotion:
		if _lang_drag_active:
			var dy: float = event.global_position.y - _lang_drag_last_y
			_lang_drag_last_y = event.global_position.y
			if absf(event.global_position.y - _lang_drag_start_y) > 8.0:
				_lang_drag_moved = true
			if _lang_drag_moved:
				_set_lang_scroll(_lang_scroll_y - dy)
		else:
			var hov := _hit_lang_item(event.position) if StyledButton.hover_enabled else -1
			if hov != _lang_hover_idx:
				_lang_hover_idx = hov
				_lang_canvas.queue_redraw()
		_lang_canvas.accept_event()
	elif event is InputEventScreenTouch:
		_lang_canvas.accept_event()
		if event.pressed:
			_lang_drag_active = true
			_lang_drag_moved = false
			_lang_drag_travel = 0.0
		else:
			if _lang_drag_active and not _lang_drag_moved:
				var idx_t := _hit_lang_item(event.position)
				if idx_t >= 0:
					var code_t: String = _lang_items[idx_t]["code"]
					call_deferred("_select_language_from_picker", code_t)
			_lang_drag_active = false
	elif event is InputEventScreenDrag and _lang_drag_active:
		# Use finger movement (event.relative.y), not local position inside the scrolling canvas.
		_lang_drag_travel += event.relative.y
		if absf(_lang_drag_travel) > 8.0:
			_lang_drag_moved = true
		if _lang_drag_moved:
			_set_lang_scroll(_lang_scroll_y - event.relative.y)
		_lang_canvas.accept_event()


func _draw_lang_modal() -> void:
	if _lang_modal == null:
		return
	var font := DrawUtils.ui_font()
	_lang_modal.draw_rect(LayoutMetrics.dim_rect(size), Color(0, 0, 0, 0.55))
	DrawUtils.draw_round_rect_fill(_lang_modal, _lang_panel, 12.0, Color(0.03, 0.09, 0.06, 0.98))
	DrawUtils.draw_round_rect_line(_lang_modal, _lang_panel, 12.0, Color(0.86, 0.68, 0.28, 0.92), 2.5)
	var title_sz: int = 38 if LayoutMetrics.is_portrait else (34 if LayoutMetrics.is_mobile else 30)
	DrawUtils.draw_text_fit(_lang_modal, font, title_sz, Locales.t("OPT_SELECT_LANGUAGE"), Rect2(_lang_panel.position.x + 20.0, _lang_panel.position.y + 10.0, _lang_panel.size.x - 40.0, 52.0), GOLD, true, 20)

	if _lang_max_scroll > 1.0:
		var g := _lang_scrollbar_geom()
		DrawUtils.draw_round_rect_fill(_lang_modal, g["track"], 5.0, Color(0, 0, 0, 0.42))
		DrawUtils.draw_round_rect_line(_lang_modal, g["track"], 5.0, Color(0.86, 0.68, 0.28, 0.28), 1.0)
		DrawUtils.draw_round_rect_fill(_lang_modal, g["thumb"], 5.0, Color(1.0, 0.92, 0.58) if _lang_sb_dragging else GOLD)


func _draw_lang_items() -> void:
	if _lang_canvas == null:
		return
	var font := DrawUtils.ui_font()
	var portrait: bool = LayoutMetrics.is_portrait
	var title_sz_base: int = 24 if portrait else (21 if LayoutMetrics.is_mobile else 18)
	var sub_sz_base: int = 18 if portrait else (15 if LayoutMetrics.is_mobile else 13)
	var view_h: float = _lang_list_rect.size.y

	for i in range(_lang_items.size()):
		var item: Dictionary = _lang_items[i]
		var r: Rect2 = item["rect"]
		if r.end.y < _lang_scroll_y - 10.0 or r.position.y > _lang_scroll_y + view_h + 10.0:
			continue
		var code: String = item["code"]
		var is_sel: bool = (code == AppSettings.language_pref)
		var is_hov: bool = (i == _lang_hover_idx and not is_sel)
		var fill := Color(0.14, 0.36, 0.20, 0.95) if is_sel else (Color(0.10, 0.22, 0.16, 0.90) if is_hov else Color(0.05, 0.13, 0.09, 0.85))
		var border := GOLD if is_sel else Color(0.86, 0.68, 0.28, 0.42)
		DrawUtils.draw_round_rect_fill(_lang_canvas, r, 8.0, fill)
		DrawUtils.draw_round_rect_line(_lang_canvas, r, 8.0, border, 2.2 if is_sel else 1.2)

		var title_txt: String = item["title"]
		var sub_txt: String = item["sub"]
		var t_sz: int = DrawUtils.fit_font_size(font, title_txt, title_sz_base, r.size.x - 18.0, 12)
		var s_sz: int = DrawUtils.fit_font_size(font, sub_txt, sub_sz_base, r.size.x - 18.0, 10)
		var th: float = font.get_height(t_sz)
		var sh: float = font.get_height(s_sz)
		var top_y: float = r.position.y + (r.size.y - th - sh - 2.0) * 0.5
		DrawUtils.draw_text_centered(_lang_canvas, font, t_sz, title_txt, Rect2(r.position.x + 6.0, top_y, r.size.x - 12.0, th), GOLD if is_sel else CREAM, true)
		DrawUtils.draw_text_centered(_lang_canvas, font, s_sz, sub_txt, Rect2(r.position.x + 6.0, top_y + th + 2.0, r.size.x - 12.0, sh), DIM)


# --- Sliders & input ---

func _over_slider(row_idx: int, local_pos: Vector2) -> bool:
	var y: float = float(_L["row_y"][row_idx]) + float(_L["track_y_off"]) - LayoutMetrics.top
	var sx: float = float(_L["slider_x"]) - LayoutMetrics.left
	var sw: float = float(_L["slider_w"])
	var pad_x: float = 28.0 if LayoutMetrics.is_mobile else 12.0
	var pad_y: float = 34.0 if LayoutMetrics.is_mobile else 18.0
	return local_pos.x >= sx - pad_x and local_pos.x <= sx + sw + pad_x and local_pos.y >= y - pad_y and local_pos.y <= y + pad_y


func _slider_val_at(local_x: float) -> float:
	var sx: float = float(_L["slider_x"]) - LayoutMetrics.left
	return clampf((local_x - sx) / float(_L["slider_w"]), 0.0, 1.0)


func _gui_input(event: InputEvent) -> void:
	if not is_open or is_lang_picker_open:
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
	if is_lang_picker_open:
		match key:
			KEY_ESCAPE:
				close_language_picker()
			KEY_UP:
				_set_lang_scroll(_lang_scroll_y - 72.0)
			KEY_DOWN:
				_set_lang_scroll(_lang_scroll_y + 72.0)
			KEY_PAGEUP:
				_set_lang_scroll(_lang_scroll_y - _lang_list_rect.size.y * 0.8)
			KEY_PAGEDOWN:
				_set_lang_scroll(_lang_scroll_y + _lang_list_rect.size.y * 0.8)
			_:
				return false
		return true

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
				"language":
					AppSettings.step_language(dir)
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
				"language": open_language_picker()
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
	var font := DrawUtils.ui_font()

	draw_rect(LayoutMetrics.dim_rect(size), Color(0, 0, 0, 0.6))
	var px: float = float(_L["px"]) + ox
	var py: float = float(_L["py"]) + oy
	var pw: float = float(_L["pw"])
	var ph: float = float(_L["ph"])
	DrawUtils.draw_round_rect_fill(self, Rect2(px, py, pw, ph), 12.0, Color(0.03, 0.08, 0.05, 0.95))
	DrawUtils.draw_round_rect_line(self, Rect2(px, py, pw, ph), 12.0, Color(0.86, 0.68, 0.28, 0.85), 2.0)

	DrawUtils.draw_text_fit(self, font, _L["title_sz"], Locales.t("OPT_TITLE"), Rect2(px + 20.0, _L["title_y"] + oy, pw - 40.0, 56), GOLD, true, 24)

	_draw_slider(0, Locales.t("OPT_MUSIC_VOL"), AppSettings.music_volume, ox, oy, font)
	_draw_slider(1, Locales.t("OPT_SFX_VOL"), AppSettings.sfx_volume, ox, oy, font)

	var note := ""
	if AppSettings.muted:
		note = Locales.t("OPT_MUTED_MOBILE") if LayoutMetrics.is_mobile else Locales.t("OPT_MUTED_DESKTOP")
	elif not AppSettings.music_enabled:
		note = Locales.t("OPT_MUSIC_OFF_MOBILE") if LayoutMetrics.is_mobile else Locales.t("OPT_MUSIC_OFF_DESKTOP")
	if not note.is_empty():
		DrawUtils.draw_text_fit(self, font, _L["note_sz"], note, Rect2(px + 20.0, float(_L["row_y"][1]) + float(_L["note_off"]) + oy, pw - 40.0, 28), Color(0.95, 0.85, 0.65, 0.85), false, 12)

	var lx: float = float(_L["label_x"]) + ox
	var sx: float = float(_L["slider_x"]) + ox
	var sw: float = float(_L["slider_w"])
	var lsz: int = int(_L["label_sz"])

	var r_lang: int = _row_keys.find("language")
	_draw_row_label(font, Locales.t("OPT_LANGUAGE"), lx, float(_L["row_y"][r_lang]) + oy, lsz, _selected == r_lang)

	if not LayoutMetrics.is_mobile:
		var r_size: int = _row_keys.find("size")
		var r_full: int = _row_keys.find("full")
		var fs := AppSettings.is_fullscreen()
		_draw_row_label(font, Locales.t("OPT_WINDOW_SIZE"), lx, float(_L["row_y"][r_size]) + oy, lsz, _selected == r_size)
		var win := get_window()
		var wsz: Vector2i = win.size if win != null else DisplayServer.window_get_size()
		var sz_txt := Locales.t("OPT_FULLSCREEN") if fs else ("\u2066%d × %d\u2069" % [wsz.x, wsz.y])
		DrawUtils.draw_text_fit(self, font, lsz, sz_txt, Rect2(sx + float(_L["arrow_w"]) + 4.0, float(_L["row_y"][r_size]) + oy, sw - 2.0 * float(_L["arrow_w"]) - 8.0, font.get_height(lsz)), DIM if fs else CREAM, false, 13)
		_draw_row_label(font, Locales.t("OPT_FULLSCREEN"), lx, float(_L["row_y"][r_full]) + oy, lsz, _selected == r_full)
		if AppSettings.is_embedded_in_editor():
			DrawUtils.draw_text_fit(self, font, 14, Locales.t("OPT_EMBEDDED_HINT"), Rect2(px + 20.0, float(_L["close_y"]) - 28.0 + oy, pw - 40.0, 22), Color(0.95, 0.85, 0.65, 0.88), false, 10)

	var r_tracker: int = _row_keys.find("tracker")
	_draw_row_label(font, Locales.t("OPT_CARD_TRACKER"), lx, float(_L["row_y"][r_tracker]) + oy, lsz, _selected == r_tracker)

	var r_quips: int = _row_keys.find("quips")
	_draw_row_label(font, Locales.t("OPT_QUIPS"), lx, float(_L["row_y"][r_quips]) + oy, lsz, _selected == r_quips)

	var r_tip: int = _row_keys.find("card_tooltip")
	_draw_row_label(font, Locales.t("OPT_CARD_TOOLTIP"), lx, float(_L["row_y"][r_tip]) + oy, lsz, _selected == r_tip)

	var r_deck: int = _row_keys.find("deck")
	var st := DeckManager.current_style()
	var deck_num := DeckManager.style_index() + 1
	var deck_tot := DeckManager.get_styles().size()
	_draw_row_label(font, Locales.t("OPT_CARD_DECK"), lx, float(_L["row_y"][r_deck]) + oy, lsz, _selected == r_deck)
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
	var deck_meta := "(%d/%d)  %s" % [deck_num, deck_tot, DeckManager.deck_blurb()]
	if _L.has("blurb_w"):
		var blurb_w: float = float(_L["blurb_w"])
		DrawUtils.draw_text_wrapped(self, font, _L["blurb_sz"], deck_meta, float(_L["blurb_x"]) + ox + blurb_w * 0.5, float(_L["blurb_y"]) + oy, blurb_w, Color(0.95, 0.85, 0.65, 0.85))
	else:
		DrawUtils.draw_text_fit(self, font, _L["blurb_sz"], deck_meta, Rect2(px + 20.0, float(_L["blurb_y"]) + oy, pw - 40.0, 30), Color(0.95, 0.85, 0.65, 0.85), false, 11)

	if not LayoutMetrics.is_portrait:
		var hint := Locales.t("OPT_HINT_MOBILE") if LayoutMetrics.is_mobile else Locales.t("OPT_HINT_DESKTOP")
		DrawUtils.draw_text_fit(self, font, _L["hint_sz"], hint, Rect2(px + 20.0, float(_L["hint_y"]) + oy, pw - 40.0, 26), Color(1, 1, 1, 0.45), false, 11)


func _draw_row_label(font: Font, text: String, x: float, y: float, sz: int, active: bool) -> void:
	var col := GOLD if active else CREAM
	var max_w: float = float(_L.get("label_w", 999.0)) - 8.0
	var draw_sz: int = DrawUtils.fit_font_size(font, text, sz, max_w, 12)
	var by: float = y + (font.get_height(sz) - font.get_height(draw_sz)) * 0.5 + font.get_ascent(draw_sz)
	var dir := DrawUtils.text_dir()
	draw_string(font, Vector2(x + 1.5, by + 1.5), text, HORIZONTAL_ALIGNMENT_LEFT, -1, draw_sz, Color(0, 0, 0, 0.5), DrawUtils.TEXT_JST, dir)
	draw_string(font, Vector2(x, by), text, HORIZONTAL_ALIGNMENT_LEFT, -1, draw_sz, col, DrawUtils.TEXT_JST, dir)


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
