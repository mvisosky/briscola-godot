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


func open(style_id: String = "") -> void:
	preview_style_id = DeckManager.current_id if style_id.is_empty() else style_id
	is_open = true
	visible = true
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

	position = Vector2(LayoutMetrics.left, LayoutMetrics.top)
	size = Vector2(LayoutMetrics.right - LayoutMetrics.left, LayoutMetrics.bottom - LayoutMetrics.top)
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

	make_btn.call("<", x, arrow_w, slate, func(): step_style(-1))
	x += arrow_w + gap
	_label_rect = Rect2(x, y, lbl_w, h)
	x += lbl_w + gap
	make_btn.call(">", x, arrow_w, slate, func(): step_style(1))
	x += arrow_w + gap

	var is_active := (preview_style_id == DeckManager.current_id)
	make_btn.call(
		"Active" if is_active else "Use Deck",
		x,
		use_w,
		Color(0.16, 0.38, 0.20) if is_active else Color(0.18, 0.34, 0.44),
		func(): AppSettings.set_deck(preview_style_id),
		is_active
	)
	x += use_w + gap
	make_btn.call("Close", x, cls_w, Color(0.45, 0.07, 0.10), close)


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
	var font := ThemeDB.fallback_font
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.09, 0.05, 0.98))

	var st := DeckManager.get_style_info(preview_style_id)
	var idx := DeckManager.style_index(preview_style_id) + 1
	var tot := DeckManager.get_styles().size()

	DrawUtils.draw_round_rect_fill(self, _label_rect, 8.0, Color(0.04, 0.12, 0.07, 0.9))
	DrawUtils.draw_round_rect_line(self, _label_rect, 8.0, Color(0.86, 0.68, 0.28, 0.65), 1.5)
	var bar_txt := "%s  (%d / %d)" % [st["name"], idx, tot]
	var fh: float = 17.0
	var fw: float = 26.0
	var gap: float = 10.0
	var txt_w: float = font.get_string_size(bar_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
	var start_x: float = _label_rect.position.x + (_label_rect.size.x - (fw + gap + txt_w)) * 0.5
	DrawUtils.draw_flag(self, DeckStyles.country_code(preview_style_id), Rect2(start_x, _label_rect.position.y + (_label_rect.size.y - fh) * 0.5, fw, fh))
	var by: float = _label_rect.position.y + (_label_rect.size.y - font.get_height(17)) * 0.5 + font.get_ascent(17)
	draw_string(font, Vector2(start_x + fw + gap, by), bar_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, CREAM)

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

	var footer := "%s  —  All 40 cards  ·  Left / Right switch deck  ·  Click background or Esc closes" % st["name"]
	DrawUtils.draw_text_centered(self, font, 17, footer, Rect2(640 + ox - 520, 768 + oy, 1040, 26), GOLD)
