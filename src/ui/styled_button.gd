class_name StyledButton
extends Control
## Gold-bordered button with smooth hover lift, shadow, optional portrait/icon, and multi-line text.

signal clicked

const GOLD := Color(0.96, 0.82, 0.42)
const CREAM := Color(0.98, 0.95, 0.86)

## Switched off by screenshot verification runs: the capture window opens under wherever the
## real mouse pointer happens to be, and a hover highlight would make two captures differ.
static var hover_enabled: bool = true

var label: String = "":
	set(v):
		if label != v:
			label = v
			queue_redraw()
var sub: String = "":
	set(v):
		if sub != v:
			sub = v
			queue_redraw()
var note: String = "":
	set(v):
		if note != v:
			note = v
			queue_redraw()
var base_color: Color = Color(0.45, 0.07, 0.10):
	set(v):
		if base_color != v:
			base_color = v
			queue_redraw()
var font_size: int = 26
var sub_size: int = 15
var note_size: int = 12
var portrait_node: PortraitNode = null
var icon_w: float = 0.0
var flag_code: String = "":
	set(v):
		if flag_code != v:
			flag_code = v
			queue_redraw()
var disabled_btn: bool = false:
	set(v):
		if disabled_btn != v:
			disabled_btn = v
			queue_redraw()
## Shrink label / sub so translated or long text never spills outside the button.
var fit_text: bool = true
## Optional small right-aligned text on the label row of a portrait-icon button (e.g. a win/loss record).
var corner_text: String = "":
	set(v):
		if corner_text != v:
			corner_text = v
			queue_redraw()
var corner_size: int = 20

var _hover: float = 0.0
var _hovered_now: bool = false
var _pressed_inside: bool = false


func _init() -> void:
	layout_direction = Control.LAYOUT_DIRECTION_LTR


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_entered.connect(func(): _hovered_now = true)
	mouse_exited.connect(func(): _hovered_now = false; _pressed_inside = false)


func set_portrait(p: PortraitNode, p_icon_w: float) -> void:
	if portrait_node != null and portrait_node.get_parent() == self:
		portrait_node.queue_free()
	portrait_node = p
	icon_w = p_icon_w
	if portrait_node != null:
		portrait_node.set_portrait_width(p_icon_w)
		add_child(portrait_node)
		_update_portrait_pos()


func _update_portrait_pos() -> void:
	if portrait_node != null:
		portrait_node.position = Vector2(12.0 + icon_w * 0.5, size.y * 0.5 + 3.0 - _hover * 3.0)


func get_hover() -> float:
	return _hover


func _process(dt: float) -> void:
	var target: float = 1.0 if (_hovered_now and hover_enabled and not disabled_btn) else 0.0
	var prev: float = _hover
	_hover += (target - _hover) * minf(1.0, dt * 12.0)
	if absf(_hover - prev) > 0.001:
		_update_portrait_pos()
		queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if disabled_btn:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_pressed_inside = true
			accept_event()
		elif _pressed_inside:
			_pressed_inside = false
			if Rect2(Vector2(-8, -8), size + Vector2(16, 16)).has_point(event.position):
				accept_event()
				clicked.emit()
	elif event is InputEventScreenTouch:
		if event.pressed:
			_pressed_inside = true
			_hovered_now = true
			accept_event()
		elif _pressed_inside:
			_pressed_inside = false
			_hovered_now = false
			if Rect2(Vector2(-10, -10), size + Vector2(20, 20)).has_point(event.position):
				accept_event()
				clicked.emit()


func _draw() -> void:
	var h: float = _hover
	var y_off: float = -h * 3.0
	var r := Rect2(Vector2(0.0, y_off), size)
	DrawUtils.draw_round_rect_fill(self, Rect2(Vector2(3.0, 5.0), size), 10.0, Color(0, 0, 0, 0.35))
	var fill := Color(
		minf(1.0, base_color.r + h * 0.12),
		minf(1.0, base_color.g + h * 0.08),
		minf(1.0, base_color.b + h * 0.06),
		0.5 if disabled_btn else 1.0
	)
	DrawUtils.draw_round_rect_fill(self, r, 10.0, fill)
	DrawUtils.draw_round_rect_line(self, Rect2(r.position + Vector2(1, 1), r.size - Vector2(2, 2)), 9.0, Color(0.95, 0.78, 0.35, 0.6 + h * 0.4), 2.0)

	var font := DrawUtils.ui_font()
	var dir := DrawUtils.text_dir()
	var th: float = font.get_height(font_size)
	if portrait_node != null:
		var tx: float = icon_w + 20.0
		var tw: float = size.x - icon_w - 28.0
		var lbl_max_w: float = tw
		if not corner_text.is_empty():
			var c_w: float = font.get_string_size(corner_text, HORIZONTAL_ALIGNMENT_LEFT, -1, corner_size).x
			lbl_max_w = maxf(60.0, tw - c_w - 10.0)
		var lbl_sz: int = DrawUtils.fit_font_size(font, label, font_size, lbl_max_w, 14) if fit_text else font_size
		var sub_sz: int = DrawUtils.fit_font_size(font, sub, sub_size, tw, 12) if (fit_text and not sub.is_empty()) else sub_size
		var n_sz: int = note_size
		var lh_lbl: float = font.get_height(lbl_sz)
		var lh_sub: float = font.get_height(sub_sz) if not sub.is_empty() else 0.0
		var nh: float = DrawUtils.measure_wrapped(font, note, n_sz, tw, 2).y if not note.is_empty() else 0.0
		# Step down note size slightly if a 2-line wrap would crowd the bottom border.
		while n_sz > 10 and not note.is_empty() and (lh_lbl + lh_sub + nh) > size.y - 12.0:
			n_sz -= 1
			nh = DrawUtils.measure_wrapped(font, note, n_sz, tw, 2).y
		var total_h: float = lh_lbl + lh_sub + nh
		var top_y: float = y_off + maxf(4.0, (size.y - total_h) * 0.5)
		_draw_left_text(font, label, Vector2(tx, top_y), lbl_sz, CREAM, true)
		if not corner_text.is_empty():
			var c_sz: int = DrawUtils.fit_font_size(font, corner_text, corner_size, tw * 0.65, 13)
			var c_y: float = top_y + (lh_lbl - font.get_height(c_sz)) * 0.5 + font.get_ascent(c_sz)
			draw_string(font, Vector2(tx, c_y), corner_text, HORIZONTAL_ALIGNMENT_RIGHT, size.x - 18.0 - tx, c_sz, Color(0.86, 0.90, 0.84, 0.9), DrawUtils.TEXT_JST, dir)
		if not sub.is_empty():
			_draw_left_text(font, sub, Vector2(tx, top_y + lh_lbl), sub_sz, GOLD, false)
		if not note.is_empty():
			DrawUtils.draw_paragraph(self, font, n_sz, note, Vector2(tx, top_y + lh_lbl + lh_sub), tw, Color(0.95, 0.85, 0.65, 0.85), HORIZONTAL_ALIGNMENT_LEFT, false, 2)
	elif not sub.is_empty():
		var sh: float = font.get_height(sub_size)
		var top_y: float = y_off + (size.y - th - sh) * 0.5
		var lbl_sz2: int = DrawUtils.fit_font_size(font, label, font_size, size.x - 16.0, 12) if fit_text else font_size
		var sub_sz2: int = DrawUtils.fit_font_size(font, sub, sub_size, size.x - 16.0, 11) if fit_text else sub_size
		DrawUtils.draw_text_centered(self, font, lbl_sz2, label, Rect2(0, top_y, size.x, th), CREAM, true)
		DrawUtils.draw_text_centered(self, font, sub_sz2, sub, Rect2(0, top_y + th, size.x, sh), Color(0.95, 0.85, 0.65, 0.9))
	elif not flag_code.is_empty():
		var fh: float = clampf(size.y * 0.54, 15.0, 22.0)
		var fw: float = roundf(fh * 1.5)
		var gap: float = 8.0
		var lbl_sz3: int = DrawUtils.fit_font_size(font, label, font_size, size.x - fw - gap - 16.0, 12) if (fit_text and not label.is_empty()) else font_size
		var txt_sz: Vector2 = font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, lbl_sz3)
		var total_w: float = fw + (gap + txt_sz.x if not label.is_empty() else 0.0)
		var start_x: float = r.position.x + (r.size.x - total_w) * 0.5
		var fy: float = r.position.y + (r.size.y - fh) * 0.5
		DrawUtils.draw_flag(self, flag_code, Rect2(start_x, fy, fw, fh))
		if not label.is_empty():
			var ty: float = r.position.y + (r.size.y - font.get_height(lbl_sz3)) * 0.5
			_draw_left_text(font, label, Vector2(start_x + fw + gap, ty), lbl_sz3, CREAM, true)
	else:
		var lbl_sz: int = DrawUtils.fit_font_size(font, label, font_size, size.x - 16.0, 12) if fit_text else font_size
		DrawUtils.draw_text_centered(self, font, lbl_sz, label, r, CREAM, true)


func _draw_left_text(font: Font, text: String, pos: Vector2, sz: int, col: Color, shadow: bool) -> void:
	var dir := DrawUtils.text_dir()
	var base_y: float = pos.y + font.get_ascent(sz)
	if shadow:
		draw_string(font, Vector2(pos.x + 1.5, base_y + 1.5), text, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, Color(0, 0, 0, col.a * 0.55), DrawUtils.TEXT_JST, dir)
	draw_string(font, Vector2(pos.x, base_y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, col, DrawUtils.TEXT_JST, dir)


static func _wrap_text(font: Font, text: String, sz: int, max_w: float) -> PackedStringArray:
	var para := DrawUtils._build_paragraph(font, text, sz, max_w)
	var lines := PackedStringArray()
	var cnt: int = para.get_line_count()
	for i in range(cnt):
		var rng: Vector2i = para.get_line_range(i)
		lines.append(text.substr(rng.x, rng.y - rng.x).strip_edges())
	return lines
