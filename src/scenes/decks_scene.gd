extends Node2D
## Dedicated Deck Styles screen: showcases all 11 regional Italian & illustrated card styles inside
## a filterable, scrollable catalog with 8 sample cards per deck and quick selection.

const GOLD := Color(0.96, 0.82, 0.42)
const CREAM := Color(0.98, 0.95, 0.86)
const DIM := Color(0.80, 0.86, 0.80)

const FILTERS := [
	{ "id": "all", "label_key": "DECKS_FILTER_ALL", "flag": "", "tip_key": "DECKS_TIP_ALL" },
	{ "id": "house", "label_key": "", "flag": "EARTH", "tip_key": "DECKS_TIP_HOUSE" },
	{ "id": "italian", "label_key": "", "flag": "IT", "tip_key": "DECKS_TIP_ITALIAN" },
	{ "id": "spanish", "label_key": "", "flag": "ES", "tip_key": "DECKS_TIP_SPANISH" },
	{ "id": "french", "label_key": "", "flag": "FR", "tip_key": "DECKS_TIP_FRENCH" },
	{ "id": "german", "label_key": "", "flag": "DE", "tip_key": "DECKS_TIP_GERMAN" },
]

var _main: Node = null
var _ui: Control = null
var _scroll_clip: Control = null
var _list_canvas: Control = null

var _filter_id: String = "all"
var _scroll_y: float = 0.0
var _max_scroll: float = 0.0
var _list_top: float = 114.0
var _list_h: float = 602.0
var _list_x: float = 50.0
var _list_w: float = 1180.0
var _row_rects: Array[Dictionary] = []

var _drag_active: bool = false
var _drag_moved: bool = false
var _drag_start_y: float = 0.0
var _drag_last_y: float = 0.0
var _drag_travel: float = 0.0 # finger travel of the current touch drag

var _sb_dragging: bool = false
var _sb_hover: bool = false
var _sb_drag_offset: float = 0.0

# Phone portrait row metrics
const P_CARD_W := 120.0
const P_BTN_H := 64.0
const P_BLURB_SZ := 22
var _p_blurb_h: float = 60.0


func enter(main_node: Node, _params: Dictionary = {}) -> void:
	_main = main_node
	SteamBridge.set_rich_presence("Browsing Card Decks")
	LayoutMetrics.layout_changed.connect(_rebuild)
	AppSettings.deck_changed.connect(_on_deck_changed)
	AppSettings.language_changed.connect(_on_language_changed)
	_build()


func _on_deck_changed(_id: String) -> void:
	_rebuild()


func _on_language_changed(_loc: String) -> void:
	_rebuild()


func _exit_tree() -> void:
	if LayoutMetrics.layout_changed.is_connected(_rebuild):
		LayoutMetrics.layout_changed.disconnect(_rebuild)
	if AppSettings.deck_changed.is_connected(_on_deck_changed):
		AppSettings.deck_changed.disconnect(_on_deck_changed)
	if AppSettings.language_changed.is_connected(_on_language_changed):
		AppSettings.language_changed.disconnect(_on_language_changed)


func _rebuild() -> void:
	if is_inside_tree():
		_build()


func _filtered_styles() -> Array[Dictionary]:
	var all := DeckManager.get_styles()
	if _filter_id == "all":
		return all
	var out: Array[Dictionary] = []
	for s in all:
		var fam: String = String(s.get("family", ""))
		if fam == _filter_id:
			out.append(s)
	return out


func _filter_count(fid: String) -> int:
	var all := DeckManager.get_styles()
	if fid == "all":
		return all.size()
	var n: int = 0
	for s in all:
		var fam: String = String(s.get("family", ""))
		if fam == fid:
			n += 1
	return n


func _build() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_row_rects.clear()
	_sb_dragging = false
	_sb_hover = false

	_ui = Control.new()
	_ui.layout_direction = Control.LAYOUT_DIRECTION_LTR
	_ui.position = Vector2(LayoutMetrics.left, LayoutMetrics.top)
	_ui.size = Vector2(LayoutMetrics.right - LayoutMetrics.left, LayoutMetrics.bottom - LayoutMetrics.top)
	_ui.mouse_filter = Control.MOUSE_FILTER_STOP
	_ui.draw.connect(_draw_chrome)
	_ui.gui_input.connect(_on_chrome_input)
	add_child(_ui)

	var ox: float = -LayoutMetrics.left
	var oy: float = -LayoutMetrics.top
	var pf := LayoutMetrics.phone_factor
	var ex := LayoutMetrics.extra_x

	# Top filter pills (only show filters with decks)
	var active_filters: Array[Dictionary] = []
	for fspec in FILTERS:
		var f_id: String = fspec["id"]
		if f_id == "all" or _filter_count(f_id) > 0:
			active_filters.append(fspec)
	if _filter_id != "all" and _filter_count(_filter_id) == 0:
		_filter_id = "all"

	var portrait: bool = LayoutMetrics.is_portrait
	var scr_w: float = LayoutMetrics.width
	var scr_h: float = LayoutMetrics.height
	var pill_h := roundf(34.0 + 6.0 * pf)
	var pill_gap := 12.0
	var pill_w := roundf(118.0 + 18.0 * pf)
	var pill_sz := int(roundf(16.0 + 3.0 * pf))
	var fy := 66.0 + oy
	if portrait:
		# Portrait geometry is measured from the visible screen's top-left corner (this Control's origin).
		pill_h = 64.0
		pill_gap = 8.0
		pill_w = minf(128.0, floorf((scr_w - 32.0 - pill_gap * float(maxi(0, active_filters.size() - 1))) / float(maxi(1, active_filters.size()))))
		pill_sz = 22
		fy = 74.0
	var total_fw := float(active_filters.size()) * pill_w + float(maxi(0, active_filters.size() - 1)) * pill_gap
	var fx := 640.0 + ox - total_fw * 0.5
	for fspec in active_filters:
		var fid: String = fspec["id"]
		var cnt: int = _filter_count(fid)
		var is_sel := (fid == _filter_id)
		var fb := StyledButton.new()
		fb.flag_code = fspec["flag"]
		var lbl_key: String = fspec["label_key"]
		fb.label = ("%s (%d)" % [Locales.t(lbl_key), cnt]) if not lbl_key.is_empty() else ("(%d)" % cnt)
		fb.tooltip_text = Locales.t(fspec["tip_key"])
		fb.position = Vector2(fx, fy)
		fb.size = Vector2(pill_w, pill_h)
		fb.font_size = pill_sz
		fb.base_color = Color(0.16, 0.38, 0.20) if is_sel else Color(0.10, 0.16, 0.14)
		fb.clicked.connect(func():
			if _filter_id != fid:
				_filter_id = fid
				_scroll_y = 0.0
				_build()
		)
		_ui.add_child(fb)
		fx += pill_w + pill_gap

	# Scroll viewport
	var panel_w: float = minf(1360.0, 1180.0 + ex * 1.4)
	var px: float = 640.0 - panel_w * 0.5 + ox
	_list_top = 114.0 + oy
	_list_h = 602.0
	_list_x = px
	_list_w = panel_w - 18.0
	var back_w: float = roundf(210.0 + 40.0 * pf)
	var back_h: float = roundf(46.0 + 8.0 * pf)
	var back_y: float = 730.0 + oy
	var back_sz: int = int(roundf(21.0 + 4.0 * pf))
	if portrait:
		back_w = 340.0
		back_h = 88.0
		back_y = scr_h - 20.0 - back_h
		back_sz = 30
		_list_x = 16.0
		_list_top = fy + pill_h + 14.0
		_list_w = scr_w - 32.0 - 20.0
		_list_h = back_y - 14.0 - _list_top

	_scroll_clip = Control.new()
	_scroll_clip.layout_direction = Control.LAYOUT_DIRECTION_LTR
	_scroll_clip.position = Vector2(_list_x, _list_top)
	_scroll_clip.size = Vector2(_list_w, _list_h)
	_scroll_clip.clip_contents = true
	_scroll_clip.mouse_filter = Control.MOUSE_FILTER_PASS
	_ui.add_child(_scroll_clip)

	var shown := _filtered_styles()
	var row_h: float = 142.0 if not LayoutMetrics.is_mobile else 148.0
	var gap_y: float = 12.0
	if portrait:
		# Tall rows: name line, wrapped blurb, five large sample cards, then the two buttons.
		var font := DrawUtils.ui_font()
		var max_h: float = font.get_height(P_BLURB_SZ)
		for st_m in shown:
			var mh: float = DrawUtils.measure_wrapped(font, DeckStyles.blurb(String(st_m["id"])), P_BLURB_SZ, _list_w - 36.0, 3).y
			max_h = maxf(max_h, mh)
		_p_blurb_h = max_h
		row_h = 58.0 + _p_blurb_h + 10.0 + P_CARD_W * DeckManager.CARD_RATIO + 14.0 + P_BTN_H + 16.0
		gap_y = 14.0
	var total_h: float = maxf(_list_h, float(shown.size()) * row_h + maxf(0.0, float(shown.size() - 1)) * gap_y)
	_max_scroll = maxf(0.0, total_h - _list_h)
	_scroll_y = clampf(_scroll_y, 0.0, _max_scroll)

	_list_canvas = Control.new()
	_list_canvas.layout_direction = Control.LAYOUT_DIRECTION_LTR
	_list_canvas.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_list_canvas.position = Vector2(0.0, -_scroll_y)
	_list_canvas.size = Vector2(_list_w, total_h)
	_list_canvas.mouse_filter = Control.MOUSE_FILTER_PASS
	_list_canvas.draw.connect(_draw_rows)
	_list_canvas.gui_input.connect(_on_list_input)
	_scroll_clip.add_child(_list_canvas)

	for i in range(shown.size()):
		var st: Dictionary = shown[i]
		var sid: String = st["id"]
		var ry: float = float(i) * (row_h + gap_y)
		var rect := Rect2(0.0, ry, _list_w, row_h)
		_row_rects.append({ "rect": rect, "id": sid, "style": st })

		var is_active: bool = (sid == DeckManager.current_id)
		var sel_btn := StyledButton.new()
		sel_btn.label = Locales.t("DECK_SELECTED") if is_active else Locales.t("DECK_USE")
		sel_btn.position = Vector2(18.0, ry + row_h - 42.0)
		sel_btn.size = Vector2(126.0, 32.0)
		sel_btn.font_size = 15
		sel_btn.base_color = Color(0.16, 0.38, 0.20) if is_active else Color(0.12, 0.22, 0.30)
		sel_btn.clicked.connect(func(): AppSettings.set_deck(sid))
		if portrait:
			sel_btn.position = Vector2(18.0, ry + row_h - P_BTN_H - 16.0)
			sel_btn.size = Vector2(210.0, P_BTN_H)
			sel_btn.font_size = 24
		_list_canvas.add_child(sel_btn)

		var view_btn := StyledButton.new()
		view_btn.label = Locales.t("DECK_VIEW_40")
		view_btn.position = Vector2(154.0, ry + row_h - 42.0)
		view_btn.size = Vector2(110.0, 32.0)
		view_btn.font_size = 15
		view_btn.base_color = Color(0.28, 0.22, 0.14)
		view_btn.clicked.connect(func(): _main.open_gallery(sid))
		if portrait:
			view_btn.position = Vector2(240.0, ry + row_h - P_BTN_H - 16.0)
			view_btn.size = Vector2(190.0, P_BTN_H)
			view_btn.font_size = 24
		_list_canvas.add_child(view_btn)

	# Bottom Back button
	var back_btn := StyledButton.new()
	back_btn.label = Locales.t("DECKS_BACK_MENU")
	back_btn.position = Vector2(640.0 + ox - back_w * 0.5, back_y)
	back_btn.size = Vector2(back_w, back_h)
	back_btn.font_size = back_sz
	back_btn.base_color = Color(0.45, 0.07, 0.10)
	back_btn.clicked.connect(func(): _main.switch_scene("menu"))
	_ui.add_child(back_btn)


func _set_scroll(val: float) -> void:
	var clamped := clampf(val, 0.0, _max_scroll)
	if not is_equal_approx(clamped, _scroll_y):
		_scroll_y = clamped
		if _list_canvas != null:
			_list_canvas.position.y = -_scroll_y
			_list_canvas.queue_redraw()
		if _ui != null:
			_ui.queue_redraw()


func _scrollbar_geom() -> Dictionary:
	var track_x := _list_x + _list_w + 6.0
	var track_w := 10.0
	var track := Rect2(track_x, _list_top, track_w, _list_h)
	var hit := Rect2(_list_x + _list_w, _list_top, 24.0, _list_h)
	var view_frac := _list_h / maxf(1.0, _list_h + _max_scroll)
	var thumb_h := maxf(40.0, _list_h * view_frac)
	var span := maxf(1.0, _list_h - thumb_h)
	var frac := (_scroll_y / _max_scroll) if _max_scroll > 0.0 else 0.0
	var thumb_y := _list_top + frac * span
	var thumb := Rect2(track_x, thumb_y, track_w, thumb_h)
	return { "track": track, "hit": hit, "thumb": thumb, "thumb_h": thumb_h }


func _set_scroll_from_thumb_y(new_thumb_y: float) -> void:
	if _max_scroll <= 1.0:
		return
	var g := _scrollbar_geom()
	var span := maxf(1.0, _list_h - float(g["thumb_h"]))
	var t := clampf((new_thumb_y - _list_top) / span, 0.0, 1.0)
	_set_scroll(t * _max_scroll)


func _begin_scrollbar_press(local_pos: Vector2) -> bool:
	if _max_scroll <= 1.0:
		return false
	var g := _scrollbar_geom()
	var hit: Rect2 = g["hit"]
	if not hit.has_point(local_pos):
		return false
	var thumb: Rect2 = g["thumb"]
	var thumb_h: float = float(g["thumb_h"])
	if local_pos.y >= thumb.position.y - 4.0 and local_pos.y <= thumb.end.y + 4.0:
		_sb_drag_offset = local_pos.y - thumb.position.y
	else:
		_sb_drag_offset = thumb_h * 0.5
		_set_scroll_from_thumb_y(local_pos.y - _sb_drag_offset)
	_sb_dragging = true
	if _ui != null:
		_ui.queue_redraw()
	return true


func _input(event: InputEvent) -> void:
	if not _sb_dragging or _ui == null or not is_inside_tree():
		return
	if event is InputEventMouseMotion:
		var local_pos: Vector2 = _ui.get_global_transform_with_canvas().affine_inverse() * event.position
		_set_scroll_from_thumb_y(local_pos.y - _sb_drag_offset)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		_sb_dragging = false
		_ui.queue_redraw()
		get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		var local_pos: Vector2 = _ui.get_global_transform_with_canvas().affine_inverse() * event.position
		_set_scroll_from_thumb_y(local_pos.y - _sb_drag_offset)
		get_viewport().set_input_as_handled()
	elif event is InputEventScreenTouch and not event.pressed:
		_sb_dragging = false
		_ui.queue_redraw()
		get_viewport().set_input_as_handled()


func _on_chrome_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_set_scroll(_scroll_y - 68.0)
			_ui.accept_event()
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_set_scroll(_scroll_y + 68.0)
			_ui.accept_event()
		elif event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				if _begin_scrollbar_press(event.position):
					_ui.accept_event()
			elif _sb_dragging:
				_sb_dragging = false
				_ui.queue_redraw()
				_ui.accept_event()
	elif event is InputEventMouseMotion:
		if _sb_dragging:
			_set_scroll_from_thumb_y(event.position.y - _sb_drag_offset)
			_ui.accept_event()
		else:
			var new_hov: bool = _max_scroll > 1.0 and (_scrollbar_geom()["hit"] as Rect2).has_point(event.position)
			if new_hov != _sb_hover:
				_sb_hover = new_hov
				_ui.queue_redraw()
	elif event is InputEventScreenTouch:
		if event.pressed:
			if _begin_scrollbar_press(event.position):
				_ui.accept_event()
		elif _sb_dragging:
			_sb_dragging = false
			_ui.queue_redraw()
			_ui.accept_event()
	elif event is InputEventScreenDrag and _sb_dragging:
		_set_scroll_from_thumb_y(event.position.y - _sb_drag_offset)
		_ui.accept_event()


func _on_list_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			_set_scroll(_scroll_y - 68.0)
			_list_canvas.accept_event()
			return
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			_set_scroll(_scroll_y + 68.0)
			_list_canvas.accept_event()
			return
		elif event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_drag_active = true
				_drag_moved = false
				_drag_start_y = event.global_position.y
				_drag_last_y = event.global_position.y
			else:
				if _drag_active and not _drag_moved:
					for rr in _row_rects:
						if (rr["rect"] as Rect2).has_point(event.position):
							AppSettings.set_deck(rr["id"])
							break
				_drag_active = false
			_list_canvas.accept_event()
	elif event is InputEventMouseMotion and _drag_active:
		var dy: float = event.global_position.y - _drag_last_y
		_drag_last_y = event.global_position.y
		if absf(event.global_position.y - _drag_start_y) > 8.0:
			_drag_moved = true
		if _drag_moved:
			_set_scroll(_scroll_y - dy)
		_list_canvas.accept_event()
	elif event is InputEventScreenTouch:
		if event.pressed:
			_drag_active = true
			_drag_moved = false
			_drag_travel = 0.0
		else:
			if _drag_active and not _drag_moved:
				for rr in _row_rects:
					if (rr["rect"] as Rect2).has_point(event.position):
						AppSettings.set_deck(rr["id"])
						break
			_drag_active = false
		_list_canvas.accept_event()
	elif event is InputEventScreenDrag and _drag_active:
		# Use the finger's movement, not its position: this control scrolls under the finger, so a
		# position measured inside it shifts with every scroll step and the list would lag behind.
		_drag_travel += event.relative.y
		if absf(_drag_travel) > 8.0:
			_drag_moved = true
		if _drag_moved:
			_set_scroll(_scroll_y - event.relative.y)
		_list_canvas.accept_event()


func _draw_chrome() -> void:
	var ox: float = -LayoutMetrics.left
	var oy: float = -LayoutMetrics.top
	var font := DrawUtils.ui_font()
	var pf := LayoutMetrics.phone_factor

	var portrait: bool = LayoutMetrics.is_portrait
	var title_w: float = LayoutMetrics.width - 32.0 if portrait else 900.0
	DrawUtils.draw_text_fit(_ui, font, int(roundf(40.0 + 6.0 * pf)), Locales.t("DECKS_TITLE"), Rect2(640 + ox - title_w * 0.5, 10.0 if portrait else 10 + oy, title_w, 50), GOLD, true, 24)

	if _max_scroll > 1.0:
		var g := _scrollbar_geom()
		var track: Rect2 = g["track"]
		var thumb: Rect2 = g["thumb"]
		DrawUtils.draw_round_rect_fill(_ui, track, 5.0, Color(0, 0, 0, 0.40))
		DrawUtils.draw_round_rect_line(_ui, track, 5.0, Color(0.86, 0.68, 0.28, 0.28), 1.0)
		var thumb_col := Color(1.0, 0.92, 0.58) if (_sb_dragging or _sb_hover) else GOLD
		DrawUtils.draw_round_rect_fill(_ui, thumb, 5.0, thumb_col)

		if not portrait:
			var cnt_s: int = _row_rects.size()
			var hint_s: String = Locales.tn("DECKS_SCROLL_HINT", "DECKS_SCROLL_HINT_PLURAL", cnt_s) % cnt_s
			DrawUtils.draw_text_fit(_ui, font, 13, hint_s, Rect2(640 + ox - 420, 778 + oy, 840, 20), Color(1, 1, 1, 0.45), false, 10)


## Phone portrait rows: name + flag, wrapped blurb, then five sample cards big enough to read.
func _draw_rows_portrait() -> void:
	var font := DrawUtils.ui_font()
	var samples := [0, Cards.id(2, 1), Cards.id(3, 5), Cards.id(4, 9), Cards.id(1, 10)]
	var card_w: float = P_CARD_W
	var card_h: float = card_w * DeckManager.CARD_RATIO
	var soft_tex: Texture2D = DeckManager.get_soft_card_tex()
	var active_lbl := Locales.t("DECK_ACTIVE_BADGE")
	var align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_RIGHT if Locales.is_rtl() else HORIZONTAL_ALIGNMENT_LEFT

	for rr in _row_rects:
		var r: Rect2 = rr["rect"]
		if r.end.y < _scroll_y - 20.0 or r.position.y > _scroll_y + _list_h + 20.0:
			continue
		var sid: String = rr["id"]
		var st: Dictionary = rr["style"]
		var active := (sid == DeckManager.current_id)

		DrawUtils.draw_round_rect_fill(_list_canvas, r, 12.0, Color(0.05, 0.14, 0.09, 0.88) if active else Color(0.03, 0.08, 0.05, 0.72))
		DrawUtils.draw_round_rect_line(_list_canvas, r, 12.0, GOLD if active else Color(0.86, 0.68, 0.28, 0.45), 2.5 if active else 1.5)

		var flag_w := 42.0
		var flag_h := 28.0
		var flag_x := r.end.x - flag_w - 16.0
		DrawUtils.draw_flag(_list_canvas, DeckStyles.country_code(sid), Rect2(flag_x, r.position.y + 16.0, flag_w, flag_h))
		var name_end: float = flag_x
		if active:
			var act_w := clampf(font.get_string_size(active_lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x + 20.0, 88.0, 160.0)
			name_end = flag_x - act_w - 8.0
			DrawUtils.draw_round_rect_fill(_list_canvas, Rect2(name_end, r.position.y + 16.0, act_w, flag_h), 6.0, Color(0.16, 0.44, 0.22))
			DrawUtils.draw_text_fit(_list_canvas, font, 18, active_lbl, Rect2(name_end + 4.0, r.position.y + 16.0, act_w - 8.0, flag_h), CREAM, false, 12)
		var name_sz: int = DrawUtils.fit_font_size(font, st["name"], 30, name_end - (r.position.x + 18.0) - 12.0, 20)
		var name_by: float = r.position.y + 10.0 + (font.get_height(30) - font.get_height(name_sz)) * 0.5 + font.get_ascent(name_sz)
		_list_canvas.draw_string(font, Vector2(r.position.x + 18.0, name_by), st["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, name_sz, GOLD if active else CREAM)

		DrawUtils.draw_paragraph(_list_canvas, font, P_BLURB_SZ, DeckStyles.blurb(sid), Vector2(r.position.x + 18.0, r.position.y + 56.0), r.size.x - 36.0, DIM, align, false, 3)

		var cards_x0: float = r.position.x + 18.0
		var step_x: float = (r.size.x - 36.0 - card_w) / float(samples.size() - 1)
		var cy: float = r.position.y + 58.0 + _p_blurb_h + 10.0 + card_h * 0.5
		for k in range(samples.size()):
			var cid: int = samples[k]
			var tex: Texture2D = DeckManager.get_preview_face(cid, sid) if cid > 0 else DeckManager.get_preview_back(sid)
			if tex != null:
				var card_rect := Rect2(cards_x0 + float(k) * step_x, cy - card_h * 0.5, card_w, card_h)
				var sh_rect := Rect2(card_rect.position + Vector2(2.0, 4.0), card_rect.size)
				if soft_tex != null:
					_list_canvas.draw_texture_rect(soft_tex, DeckManager.shadow_card_rect(sh_rect), false, Color(0, 0, 0, 0.36))
				else:
					DrawUtils.draw_round_rect_fill(_list_canvas, sh_rect, 6.0, Color(0, 0, 0, 0.3))
				_list_canvas.draw_texture_rect(tex, DeckManager.padded_card_rect(card_rect), false)


func _draw_rows() -> void:
	if LayoutMetrics.is_portrait:
		_draw_rows_portrait()
		return
	var font := DrawUtils.ui_font()
	var sample_cards := [0, Cards.id(2, 1), Cards.id(1, 3), Cards.id(3, 5), Cards.id(4, 7), Cards.id(2, 8), Cards.id(3, 9), Cards.id(1, 10)]
	var active_lbl := Locales.t("DECK_ACTIVE_BADGE")
	var align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_RIGHT if Locales.is_rtl() else HORIZONTAL_ALIGNMENT_LEFT

	for rr in _row_rects:
		var r: Rect2 = rr["rect"]
		if r.end.y < _scroll_y - 20.0 or r.position.y > _scroll_y + _list_h + 20.0:
			continue
		var sid: String = rr["id"]
		var st: Dictionary = rr["style"]
		var active := (sid == DeckManager.current_id)

		DrawUtils.draw_round_rect_fill(_list_canvas, r, 12.0, Color(0.05, 0.14, 0.09, 0.88) if active else Color(0.03, 0.08, 0.05, 0.72))
		DrawUtils.draw_round_rect_line(_list_canvas, r, 12.0, GOLD if active else Color(0.86, 0.68, 0.28, 0.45), 2.5 if active else 1.5)

		var info_w: float = 282.0
		# Country flag badge + optional ACTIVE pill on top right of info column
		var flag_w := 32.0
		var flag_h := 21.0
		var flag_x := r.position.x + info_w - flag_w - 8.0
		DrawUtils.draw_flag(_list_canvas, DeckStyles.country_code(sid), Rect2(flag_x, r.position.y + 12, flag_w, flag_h))
		var act_x := flag_x - 66.0
		if active:
			var act_w := clampf(font.get_string_size(active_lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x + 14.0, 60.0, 104.0)
			act_x = flag_x - act_w - 6.0
			DrawUtils.draw_round_rect_fill(_list_canvas, Rect2(act_x, r.position.y + 12, act_w, flag_h), 6.0, Color(0.16, 0.44, 0.22))
			DrawUtils.draw_text_fit(_list_canvas, font, 11, active_lbl, Rect2(act_x + 3.0, r.position.y + 12, act_w - 6.0, flag_h), CREAM, false, 9)

		var title_max_w: float = (act_x if active else flag_x) - (r.position.x + 18.0) - 8.0
		var title_sz: int = DrawUtils.fit_font_size(font, st["name"], 23, title_max_w, 13)
		var title_by: float = r.position.y + 10.0 + (font.get_height(23) - font.get_height(title_sz)) * 0.5 + font.get_ascent(title_sz)
		_list_canvas.draw_string(font, Vector2(r.position.x + 18, title_by), st["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, title_sz, GOLD if active else CREAM)

		DrawUtils.draw_paragraph(_list_canvas, font, 13, DeckStyles.blurb(sid), Vector2(r.position.x + 18, r.position.y + 42.0), info_w - 28.0, DIM, align, false, 3)

		var cards_x0: float = r.position.x + info_w + 14.0
		var cards_avail: float = r.size.x - info_w - 28.0
		var card_h: float = r.size.y - 16.0
		var card_w: float = minf(card_h / DeckManager.CARD_RATIO, (cards_avail - 7.0 * 10.0) / 8.0)
		card_h = card_w * DeckManager.CARD_RATIO
		var step_x: float = (cards_avail - card_w) / 7.0
		var cy: float = r.position.y + r.size.y * 0.5

		var soft_tex: Texture2D = DeckManager.get_soft_card_tex()
		for k in range(sample_cards.size()):
			var cid: int = sample_cards[k]
			var tex: Texture2D = DeckManager.get_preview_face(cid, sid) if cid > 0 else DeckManager.get_preview_back(sid)
			if tex != null:
				var cx: float = cards_x0 + float(k) * step_x + card_w * 0.5
				var card_rect := Rect2(cx - card_w * 0.5, cy - card_h * 0.5, card_w, card_h)
				var sh_rect := Rect2(card_rect.position + Vector2(2.0, 4.0), card_rect.size)
				if soft_tex != null:
					_list_canvas.draw_texture_rect(soft_tex, DeckManager.shadow_card_rect(sh_rect), false, Color(0, 0, 0, 0.36))
				else:
					DrawUtils.draw_round_rect_fill(_list_canvas, sh_rect, 6.0, Color(0, 0, 0, 0.3))
				_list_canvas.draw_texture_rect(tex, DeckManager.padded_card_rect(card_rect), false)


func handle_key(key: Key) -> bool:
	match key:
		KEY_ESCAPE:
			_main.switch_scene("menu")
		KEY_UP:
			_set_scroll(_scroll_y - 154.0)
		KEY_DOWN:
			_set_scroll(_scroll_y + 154.0)
		KEY_PAGEUP:
			_set_scroll(_scroll_y - _list_h * 0.85)
		KEY_PAGEDOWN:
			_set_scroll(_scroll_y + _list_h * 0.85)
		KEY_HOME:
			_set_scroll(0.0)
		KEY_END:
			_set_scroll(_max_scroll)
		_:
			return false
	return true
