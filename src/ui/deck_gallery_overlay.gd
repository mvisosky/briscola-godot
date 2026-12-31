class_name DeckGalleryOverlay
extends Control
## Full 40-card gallery overlay (F2 anywhere, or "View 40" from Card Decks screen).
## Includes prev/next style switcher across all 11 decks, Use Deck action, and Close button.

const GOLD := Color(0.96, 0.82, 0.42)
const CREAM := Color(0.98, 0.95, 0.86)
const DIM := Color(0.80, 0.86, 0.80)

var is_open: bool = false
var preview_style_id: String = ""
var _buttons: Array[StyledButton] = []
var _label_rect := Rect2()

# Phone portrait: the 40 cards become a 5-column grid that scrolls vertically.
const P_COLS := 5
var _grid_clip: Control = null
var _grid: Control = null
var _scroll_y: float = 0.0
var _max_scroll: float = 0.0
var _card_w: float = 126.0
var _pitch: Vector2 = Vector2(138.0, 224.0)
var _drag_active: bool = false
var _drag_moved: bool = false
var _drag_start_y: float = 0.0
var _drag_last_y: float = 0.0
var _drag_travel: float = 0.0 # finger travel of the current touch drag


func _init() -> void:
	layout_direction = Control.LAYOUT_DIRECTION_LTR


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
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


func open(style_id: String = "") -> void:
	preview_style_id = DeckManager.current_id if style_id.is_empty() else style_id
	is_open = true
	visible = true
	_scroll_y = 0.0
	_build()
	queue_redraw()


func close() -> void:
	is_open = false
	visible = false


func step_style(dir: int) -> void:
	var styles := DeckManager.get_styles()
	if styles.is_empty():
		return
	var idx := DeckManager.style_index(preview_style_id)
	idx = (idx + dir + styles.size()) % styles.size()
	preview_style_id = styles[idx]["id"]
	_build()
	queue_redraw()


func _build() -> void:
	for b in _buttons:
		b.queue_free()
	_buttons.clear()
	if _grid_clip != null:
		_grid_clip.queue_free()
		_grid_clip = null
		_grid = null
	_drag_active = false

	position = Vector2(LayoutMetrics.left, LayoutMetrics.top)
	size = Vector2(LayoutMetrics.right - LayoutMetrics.left, LayoutMetrics.bottom - LayoutMetrics.top)
	if LayoutMetrics.is_portrait:
		_build_portrait()
		return
	var ox: float = -LayoutMetrics.left
	var oy: float = -LayoutMetrics.top

	var arrow_w := 44.0
	var lbl_w := 340.0
	var use_w := 124.0
	var cls_w := 98.0
	var gap := 10.0
	var total_w := arrow_w * 2.0 + lbl_w + use_w + cls_w + gap * 4.0
	var x := 640.0 + ox - total_w * 0.5
	var y := 16.0 + oy
	var h := 38.0
	var slate := Color(0.12, 0.22, 0.30)

	var make_btn := func(txt: String, bx: float, bw: float, col: Color, cb: Callable, dis: bool = false) -> void:
		var btn := StyledButton.new()
		btn.label = txt
		btn.position = Vector2(bx, y)
		btn.size = Vector2(bw, h)
		btn.font_size = 17
		btn.base_color = col
		btn.disabled_btn = dis
		btn.clicked.connect(cb)
		add_child(btn)
		_buttons.append(btn)

	make_btn.call("\u2066<\u2069", x, arrow_w, slate, func(): step_style(-1))
	x += arrow_w + gap
	_label_rect = Rect2(x, y, lbl_w, h)
	x += lbl_w + gap
	make_btn.call("\u2066>\u2069", x, arrow_w, slate, func(): step_style(1))
	x += arrow_w + gap

	var is_active := (preview_style_id == DeckManager.current_id)
	make_btn.call(
		Locales.t("DECK_ACTIVE_BTN") if is_active else Locales.t("DECK_USE"),
		x,
		use_w,
		Color(0.16, 0.38, 0.20) if is_active else Color(0.18, 0.34, 0.44),
		func(): AppSettings.set_deck(preview_style_id),
		is_active
	)
	x += use_w + gap
	make_btn.call(Locales.t("UI_CLOSE"), x, cls_w, Color(0.45, 0.07, 0.10), close)


## Phone portrait: two header rows (deck switcher, then Use Deck / Close) above a scrolling card grid.
## Coordinates here are local to this Control, whose origin is the visible screen's top-left corner.
func _build_portrait() -> void:
	var w: float = size.x
	var h: float = size.y
	var slate := Color(0.12, 0.22, 0.30)
	var row_h := 72.0
	var gap := 10.0
	var arrow_w := 84.0
	var y1 := 12.0
	var y2 := y1 + row_h + gap

	var make_btn := func(txt: String, rect: Rect2, col: Color, cb: Callable, dis: bool = false) -> void:
		var btn := StyledButton.new()
		btn.label = txt
		btn.position = rect.position
		btn.size = rect.size
		btn.font_size = 26
		btn.base_color = col
		btn.disabled_btn = dis
		btn.clicked.connect(cb)
		add_child(btn)
		_buttons.append(btn)

	make_btn.call("\u2066<\u2069", Rect2(16.0, y1, arrow_w, row_h), slate, func(): step_style(-1))
	_label_rect = Rect2(16.0 + arrow_w + gap, y1, w - 32.0 - 2.0 * (arrow_w + gap), row_h)
	make_btn.call("\u2066>\u2069", Rect2(w - 16.0 - arrow_w, y1, arrow_w, row_h), slate, func(): step_style(1))

	var half: float = (w - 32.0 - gap) * 0.5
	var is_active := (preview_style_id == DeckManager.current_id)
	make_btn.call(
		Locales.t("DECK_ACTIVE_BTN") if is_active else Locales.t("DECK_USE"),
		Rect2(16.0, y2, half, row_h),
		Color(0.16, 0.38, 0.20) if is_active else Color(0.18, 0.34, 0.44),
		func(): AppSettings.set_deck(preview_style_id),
		is_active
	)
	make_btn.call(Locales.t("UI_CLOSE"), Rect2(16.0 + half + gap, y2, half, row_h), Color(0.45, 0.07, 0.10), close)

	var grid_top: float = y2 + row_h + 14.0
	_pitch.x = floorf((w - 24.0) / float(P_COLS))
	_card_w = _pitch.x - 12.0
	_pitch.y = roundf(_card_w * DeckManager.CARD_RATIO) + 14.0
	var content_h: float = 8.0 * _pitch.y + 10.0

	_grid_clip = Control.new()
	_grid_clip.layout_direction = Control.LAYOUT_DIRECTION_LTR
	_grid_clip.position = Vector2(0.0, grid_top)
	_grid_clip.size = Vector2(w, h - grid_top)
	_grid_clip.clip_contents = true
	_grid_clip.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(_grid_clip)

	_max_scroll = maxf(0.0, content_h - _grid_clip.size.y)
	_scroll_y = clampf(_scroll_y, 0.0, _max_scroll)
	_grid = Control.new()
	_grid.layout_direction = Control.LAYOUT_DIRECTION_LTR
	_grid.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_grid.position = Vector2(0.0, -_scroll_y)
	_grid.size = Vector2(w, maxf(content_h, _grid_clip.size.y))
	_grid.mouse_filter = Control.MOUSE_FILTER_STOP
	_grid.draw.connect(_draw_grid)
	_grid.gui_input.connect(_on_grid_input)
	_grid_clip.add_child(_grid)


func _set_scroll(val: float) -> void:
	_scroll_y = clampf(val, 0.0, _max_scroll)
	if _grid != null:
		_grid.position.y = -_scroll_y
		_grid.queue_redraw()


func _draw_grid() -> void:
	var card_h: float = _card_w * DeckManager.CARD_RATIO
	var x0: float = (size.x - _pitch.x * float(P_COLS)) * 0.5
	var view_h: float = _grid_clip.size.y
	for s in range(1, 5):
		for r in range(1, 11):
			var idx: int = r - 1
			var row: int = (s - 1) * 2 + int(idx / P_COLS)
			var cy: float = 6.0 + float(row) * _pitch.y + card_h * 0.5
			if cy + card_h * 0.5 < _scroll_y - 10.0 or cy - card_h * 0.5 > _scroll_y + view_h + 10.0:
				continue
			var tex: Texture2D = DeckManager.get_face(Cards.id(s, r), preview_style_id)
			if tex != null:
				var cx: float = x0 + (float(idx % P_COLS) + 0.5) * _pitch.x
				_grid.draw_texture_rect(tex, DeckManager.padded_card_rect(Rect2(cx - _card_w * 0.5, cy - card_h * 0.5, _card_w, card_h)), false)


## Drag scrolls the grid; a tap that never became a drag closes the gallery (as on desktop).
func _on_grid_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_set_scroll(_scroll_y - 90.0)
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_set_scroll(_scroll_y + 90.0)
		elif event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_drag_active = true
				_drag_moved = false
				_drag_start_y = event.global_position.y
				_drag_last_y = event.global_position.y
			else:
				var tapped: bool = _drag_active and not _drag_moved
				_drag_active = false
				if tapped:
					close()
		_grid.accept_event()
	elif event is InputEventMouseMotion and _drag_active:
		_drag_step(event.global_position.y)
		_grid.accept_event()
	elif event is InputEventScreenTouch:
		if event.pressed:
			_drag_active = true
			_drag_moved = false
			_drag_travel = 0.0
		else:
			var tapped_t: bool = _drag_active and not _drag_moved
			_drag_active = false
			if tapped_t:
				close()
		_grid.accept_event()
	elif event is InputEventScreenDrag and _drag_active:
		# Use the finger's movement, not its position: the grid scrolls under the finger, so a
		# position measured inside it shifts with every scroll step.
		_drag_travel += event.relative.y
		if absf(_drag_travel) > 8.0:
			_drag_moved = true
		if _drag_moved:
			_set_scroll(_scroll_y - event.relative.y)
		_grid.accept_event()


func _drag_step(y: float) -> void:
	var dy: float = y - _drag_last_y
	_drag_last_y = y
	if absf(y - _drag_start_y) > 8.0:
		_drag_moved = true
	if _drag_moved:
		_set_scroll(_scroll_y - dy)


func _gui_input(event: InputEvent) -> void:
	if not is_open:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		close()
		accept_event()
	elif event is InputEventScreenTouch and event.pressed:
		close()
		accept_event()


func _draw() -> void:
	if not is_open:
		return
	var ox: float = -LayoutMetrics.left
	var oy: float = -LayoutMetrics.top
	var font := DrawUtils.ui_font()
	draw_rect(LayoutMetrics.dim_rect(size), Color(0.02, 0.09, 0.05, 0.98))

	var st := DeckManager.get_style_info(preview_style_id)
	var idx := DeckManager.style_index(preview_style_id) + 1
	var tot := DeckManager.get_styles().size()

	DrawUtils.draw_round_rect_fill(self, _label_rect, 8.0, Color(0.04, 0.12, 0.07, 0.9))
	DrawUtils.draw_round_rect_line(self, _label_rect, 8.0, Color(0.86, 0.68, 0.28, 0.65), 1.5)
	var bar_txt := "%s  (%d / %d)" % [st["name"], idx, tot]
	var portrait: bool = LayoutMetrics.is_portrait
	var fh: float = 26.0 if portrait else 17.0
	var fw: float = 39.0 if portrait else 26.0
	var gap: float = 10.0
	var bar_sz: int = DrawUtils.fit_font_size(font, bar_txt, 26, _label_rect.size.x - fw - gap - 20.0, 16) if portrait else 17
	var txt_w: float = font.get_string_size(bar_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, bar_sz).x
	var start_x: float = _label_rect.position.x + (_label_rect.size.x - (fw + gap + txt_w)) * 0.5
	DrawUtils.draw_flag(self, DeckStyles.country_code(preview_style_id), Rect2(start_x, _label_rect.position.y + (_label_rect.size.y - fh) * 0.5, fw, fh))
	var by: float = _label_rect.position.y + (_label_rect.size.y - font.get_height(bar_sz)) * 0.5 + font.get_ascent(bar_sz)
	draw_string(font, Vector2(start_x + fw + gap, by), bar_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, bar_sz, CREAM)
	if portrait:
		return # the card grid draws itself (scrolling child); no keyboard footer on phones

	var w: float = 102.0
	var h: float = w * DeckManager.CARD_RATIO
	for s in range(1, 5):
		for r in range(1, 11):
			var c: int = Cards.id(s, r)
			var tex: Texture2D = DeckManager.get_face(c, preview_style_id)
			if tex != null:
				var cx: float = 82.0 + float(r - 1) * 124.0 + ox
				var cy: float = 152.0 + float(s - 1) * 176.0 + oy
				draw_texture_rect(tex, DeckManager.padded_card_rect(Rect2(cx - w * 0.5, cy - h * 0.5, w, h)), false)

	var footer := Locales.t("GALLERY_FOOTER") % st["name"]
	DrawUtils.draw_text_fit(self, font, 17, footer, Rect2(640 + ox - 560, 768 + oy, 1120, 26), GOLD, false, 12)
