class_name DrawUtils
extends RefCounted
## Shared 2D vector drawing helpers for procedural card art and portraits.

const PALETTE := {
	"gold": Color(0.86, 0.66, 0.18),
	"goldD": Color(0.52, 0.36, 0.06),
	"goldL": Color(1.0, 0.90, 0.52),
	"red": Color(0.74, 0.12, 0.12),
	"redD": Color(0.42, 0.05, 0.06),
	"steel": Color(0.62, 0.72, 0.86),
	"steelD": Color(0.25, 0.33, 0.50),
	"steelL": Color(0.90, 0.95, 1.0),
	"wood": Color(0.55, 0.34, 0.15),
	"woodD": Color(0.30, 0.17, 0.06),
	"woodL": Color(0.75, 0.52, 0.28),
	"leaf": Color(0.27, 0.55, 0.18),
	"leafD": Color(0.12, 0.32, 0.08),
	"ink": Color(0.16, 0.10, 0.06),
	"inkBlack": Color(0.07, 0.06, 0.05),
	"inkSepia": Color(0.20, 0.14, 0.09),
	"paper": Color(0.97, 0.93, 0.82),
	"paperD": Color(0.88, 0.80, 0.63),
	"skin": Color(0.96, 0.80, 0.66),
	"skinD": Color(0.78, 0.56, 0.42),
	"blue": Color(0.16, 0.30, 0.62),
	"teal": Color(0.10, 0.42, 0.44),
	"green": Color(0.16, 0.46, 0.26),
	"purple": Color(0.42, 0.16, 0.46),
}


class DrawCtx extends RefCounted:
	var ci: CanvasItem
	var stack: Array[Transform2D] = []
	var cur: Transform2D = Transform2D.IDENTITY

	func _init(p_ci: CanvasItem) -> void:
		ci = p_ci
		cur = Transform2D.IDENTITY
		ci.draw_set_transform_matrix(cur)

	func push() -> void:
		stack.append(cur)

	func pop() -> void:
		cur = stack.pop_back()
		ci.draw_set_transform_matrix(cur)

	func translate(x: float, y: float) -> void:
		cur = cur * Transform2D(0.0, Vector2(x, y))
		ci.draw_set_transform_matrix(cur)

	func rotate(a: float) -> void:
		cur = cur * Transform2D(a, Vector2.ZERO)
		ci.draw_set_transform_matrix(cur)

	func scale(sx: float, sy: float) -> void:
		cur = cur * Transform2D.IDENTITY.scaled(Vector2(sx, sy))
		ci.draw_set_transform_matrix(cur)

	func poly(pts: Array, c: Color) -> void:
		var pv := PackedVector2Array()
		for i in range(0, pts.size(), 2):
			pv.append(Vector2(pts[i], pts[i + 1]))
		DrawUtils.draw_concave_polygon(ci, pv, c)

	func polyline(pts: Array, c: Color, w: float = 1.0) -> void:
		var pv := PackedVector2Array()
		for i in range(0, pts.size(), 2):
			pv.append(Vector2(pts[i], pts[i + 1]))
		ci.draw_polyline(pv, c, w, true)

	func bezier(pts: Array, c: Color, w: float = 1.5, steps: int = 16) -> void:
		var ctrl: Array[Vector2] = []
		for i in range(0, pts.size(), 2):
			ctrl.append(Vector2(pts[i], pts[i + 1]))
		var bp := DrawUtils.bezier_points(ctrl, steps)
		ci.draw_polyline(bp, c, w, true)

	func rect_fill(x: float, y: float, w: float, h: float, c: Color, r: float = 0.0) -> void:
		if r > 0.0:
			DrawUtils.draw_round_rect_fill(ci, Rect2(x, y, w, h), r, c)
		else:
			ci.draw_rect(Rect2(x, y, w, h), c, true)

	func rect_line(x: float, y: float, w: float, h: float, c: Color, lw: float = 1.5, r: float = 0.0) -> void:
		if r > 0.0:
			DrawUtils.draw_round_rect_line(ci, Rect2(x, y, w, h), r, c, lw)
		else:
			ci.draw_rect(Rect2(x, y, w, h), c, false, lw)

	func circle_fill(x: float, y: float, r: float, c: Color) -> void:
		ci.draw_circle(Vector2(x, y), r, c)

	func circle_line(x: float, y: float, r: float, c: Color, lw: float = 1.2) -> void:
		DrawUtils.draw_ellipse_line(ci, Vector2(x, y), r, r, c, lw, 32)

	func ellipse_fill(x: float, y: float, rx: float, ry: float, c: Color, segs: int = 28) -> void:
		DrawUtils.draw_ellipse_fill(ci, Vector2(x, y), rx, ry, c, segs)

	func ellipse_line(x: float, y: float, rx: float, ry: float, c: Color, lw: float = 1.2, segs: int = 28) -> void:
		DrawUtils.draw_ellipse_line(ci, Vector2(x, y), rx, ry, c, lw, segs)

	func arc_fill(x: float, y: float, r: float, a0: float, a1: float, c: Color, segs: int = 24) -> void:
		DrawUtils.draw_arc_fill(ci, Vector2(x, y), r, a0, a1, c, segs)

	func arc_line(x: float, y: float, r: float, a0: float, a1: float, c: Color, lw: float = 1.2, segs: int = 24) -> void:
		DrawUtils.draw_arc_line(ci, Vector2(x, y), r, a0, a1, c, lw, segs)

	func line(x1: float, y1: float, x2: float, y2: float, c: Color, lw: float = 1.5) -> void:
		ci.draw_line(Vector2(x1, y1), Vector2(x2, y2), c, lw, true)


static func ca(c: Color, a: float) -> Color:
	return Color(c.r, c.g, c.b, a)


static func bezier_points(ctrl: Array[Vector2], steps: int = 16) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var n: int = ctrl.size()
	if n < 2:
		return pts
	if n == 2:
		pts.append(ctrl[0])
		pts.append(ctrl[1])
		return pts
	pts.resize(steps + 1)
	if n == 3:
		var p0: Vector2 = ctrl[0]
		var p1: Vector2 = ctrl[1]
		var p2: Vector2 = ctrl[2]
		for i in range(steps + 1):
			var t: float = float(i) / float(steps)
			var u: float = 1.0 - t
			pts[i] = u * u * p0 + 2.0 * u * t * p1 + t * t * p2
		return pts
	# Cubic Bezier (4+ points, uses first 4)
	var a0: Vector2 = ctrl[0]
	var a1: Vector2 = ctrl[1]
	var a2: Vector2 = ctrl[2]
	var a3: Vector2 = ctrl[3]
	for i in range(steps + 1):
		var t: float = float(i) / float(steps)
		var u: float = 1.0 - t
		pts[i] = (u * u * u) * a0 + (3.0 * u * u * t) * a1 + (3.0 * u * t * t) * a2 + (t * t * t) * a3
	return pts


static func ellipse_points(center: Vector2, rx: float, ry: float, a0: float = 0.0, a1: float = TAU, segs: int = 28) -> PackedVector2Array:
	var pts := PackedVector2Array()
	pts.resize(segs + 1)
	for i in range(segs + 1):
		var a: float = a0 + (a1 - a0) * float(i) / float(segs)
		pts[i] = Vector2(center.x + cos(a) * rx, center.y + sin(a) * ry)
	return pts


static func draw_ellipse_fill(ci: CanvasItem, center: Vector2, rx: float, ry: float, color: Color, segs: int = 28) -> void:
	if rx <= 0.01 or ry <= 0.01:
		return
	var pts := ellipse_points(center, rx, ry, 0.0, TAU, segs)
	pts.remove_at(pts.size() - 1)
	ci.draw_colored_polygon(pts, color)


static func draw_ellipse_line(ci: CanvasItem, center: Vector2, rx: float, ry: float, color: Color, width: float = 1.0, segs: int = 28) -> void:
	var pts := ellipse_points(center, rx, ry, 0.0, TAU, segs)
	ci.draw_polyline(pts, color, width, true)


static func draw_arc_fill(ci: CanvasItem, center: Vector2, r: float, a0: float, a1: float, color: Color, segs: int = 24) -> void:
	var pts := PackedVector2Array()
	pts.resize(segs + 2)
	pts[0] = center
	for i in range(segs + 1):
		var a: float = a0 + (a1 - a0) * float(i) / float(segs)
		pts[i + 1] = Vector2(center.x + cos(a) * r, center.y + sin(a) * r)
	ci.draw_colored_polygon(pts, color)


static func draw_arc_line(ci: CanvasItem, center: Vector2, r: float, a0: float, a1: float, color: Color, width: float = 1.0, segs: int = 24) -> void:
	var pts := ellipse_points(center, r, r, a0, a1, segs)
	ci.draw_polyline(pts, color, width, true)


static func rounded_rect_points(rect: Rect2, radius: float, segs_per_corner: int = 6) -> PackedVector2Array:
	var r: float = minf(radius, minf(rect.size.x, rect.size.y) * 0.5)
	if r <= 0.2:
		return PackedVector2Array([
			rect.position,
			Vector2(rect.end.x, rect.position.y),
			rect.end,
			Vector2(rect.position.x, rect.end.y),
		])
	var pts := PackedVector2Array()
	var corners: Array = [
		[Vector2(rect.end.x - r, rect.position.y + r), -PI * 0.5, 0.0],
		[Vector2(rect.end.x - r, rect.end.y - r), 0.0, PI * 0.5],
		[Vector2(rect.position.x + r, rect.end.y - r), PI * 0.5, PI],
		[Vector2(rect.position.x + r, rect.position.y + r), PI, PI * 1.5],
	]
	for c in corners:
		var center: Vector2 = c[0]
		var a0: float = c[1]
		var a1: float = c[2]
		for i in range(segs_per_corner + 1):
			var a: float = a0 + (a1 - a0) * float(i) / float(segs_per_corner)
			pts.append(center + Vector2(cos(a) * r, sin(a) * r))
	return pts


static func draw_round_rect_fill(ci: CanvasItem, rect: Rect2, radius: float, color: Color) -> void:
	var r: float = minf(radius, minf(rect.size.x, rect.size.y) * 0.5)
	if r <= 2.5 or rect.size.x < 20.0 or rect.size.y < 20.0:
		ci.draw_rect(rect, color, true)
		return
	var pts := rounded_rect_points(rect, r)
	ci.draw_colored_polygon(pts, color)


static func draw_round_rect_line(ci: CanvasItem, rect: Rect2, radius: float, color: Color, width: float = 1.5) -> void:
	var r: float = minf(radius, minf(rect.size.x, rect.size.y) * 0.5)
	if r <= 2.5 or rect.size.x < 20.0 or rect.size.y < 20.0:
		ci.draw_rect(rect, color, false, width)
		return
	var pts := rounded_rect_points(rect, r)
	pts.append(pts[0])
	ci.draw_polyline(pts, color, width, true)


static func draw_concave_polygon(ci: CanvasItem, pts: PackedVector2Array, color: Color) -> void:
	if pts.size() < 3:
		return
	var tris: PackedInt32Array = Geometry2D.triangulate_polygon(pts)
	if tris.is_empty():
		return
	var cols := PackedColorArray()
	cols.resize(pts.size())
	cols.fill(color)
	# Build triangle vertices directly via draw_primitive / draw_polygon
	for i in range(0, tris.size(), 3):
		var tri := PackedVector2Array([pts[tris[i]], pts[tris[i + 1]], pts[tris[i + 2]]])
		ci.draw_colored_polygon(tri, color)


## draw_string's defaults, spelled out so a trailing oversampling factor can be passed.
const TEXT_JST := TextServer.JUSTIFICATION_KASHIDA | TextServer.JUSTIFICATION_WORD_BOUND

## Cached multi-script UI font chains (Noto Sans + Arabic UI / Hebrew / Devanagari + CJK
## SystemFont). All bundled Noto fonts share identical ascent/descent/height metrics so no
## language shifts baselines vertically.
## Never mutate a SystemFont's font_names at runtime: rebuilding a live SystemFont attached to
## a FontVariation crashes Godot's TextServer on Android.
static var _ui_font_variants: Dictionary = {} # bucket -> FontVariation
static var _ui_base_fonts_loaded: bool = false
static var _ui_base_font: Font = null
static var _ui_script_fallbacks: Array[Font] = []


static func _cjk_bucket(loc: String) -> String:
	# Android ships a unified CJK fallback; reuse one immutable chain across all locales.
	if OS.has_feature("android"):
		return "android"
	if loc == "ja":
		return "ja"
	if loc == "ko":
		return "ko"
	return "sc"


static func _ensure_base_fonts() -> void:
	if _ui_base_fonts_loaded:
		return
	_ui_base_fonts_loaded = true
	_ui_base_font = load("res://assets/fonts/NotoSans-Regular.ttf") if ResourceLoader.exists("res://assets/fonts/NotoSans-Regular.ttf") else ThemeDB.fallback_font
	for fpath in [
		"res://assets/fonts/NotoSansArabicUI-Regular.ttf",
		"res://assets/fonts/NotoSansHebrew-Regular.ttf",
		"res://assets/fonts/NotoSansDevanagari-Regular.ttf",
	]:
		if ResourceLoader.exists(fpath):
			var f: Font = load(fpath)
			if f != null:
				_ui_script_fallbacks.append(f)


static func ui_font() -> Font:
	var bucket: String = _cjk_bucket(Locales.current())
	if _ui_font_variants.has(bucket):
		return _ui_font_variants[bucket]
	_ensure_base_fonts()
	var fv := FontVariation.new()
	fv.base_font = _ui_base_font
	var fallbacks: Array[Font] = []
	fallbacks.append_array(_ui_script_fallbacks)
	var sys := SystemFont.new()
	sys.font_names = _cjk_face_order(bucket)
	fallbacks.append(sys)
	fallbacks.append(ThemeDB.fallback_font)
	fv.fallbacks = fallbacks
	_ui_font_variants[bucket] = fv
	return fv


static func _cjk_face_order(bucket: String) -> PackedStringArray:
	if bucket == "ja":
		return PackedStringArray([
			"Yu Gothic", "Meiryo", "Hiragino Sans", "Noto Sans CJK JP", "Noto Sans JP",
			"Microsoft YaHei", "Malgun Gothic", "Droid Sans Fallback", "sans-serif",
		])
	if bucket == "ko":
		return PackedStringArray([
			"Malgun Gothic", "Apple SD Gothic Neo", "Noto Sans CJK KR", "Noto Sans KR",
			"Yu Gothic", "Microsoft YaHei", "Droid Sans Fallback", "sans-serif",
		])
	return PackedStringArray([
		"Microsoft YaHei", "PingFang SC", "Noto Sans CJK SC", "Noto Sans SC",
		"Yu Gothic", "Meiryo", "Malgun Gothic", "Droid Sans Fallback", "sans-serif",
	])


## Base BiDi direction for the active locale so strings starting with Latin names or digits
## still order properly in Arabic and Hebrew.
static func text_dir() -> TextServer.Direction:
	return TextServer.DIRECTION_RTL if Locales.is_rtl() else TextServer.DIRECTION_LTR


static func _build_paragraph(font: Font, text: String, font_size: int, max_w: float, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, max_lines: int = -1) -> TextParagraph:
	var para := TextParagraph.new()
	para.direction = text_dir()
	para.alignment = align
	para.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
	para.width = maxf(1.0, max_w)
	if max_lines > 0:
		para.max_lines_visible = max_lines
		para.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	para.add_string(text, font, font_size, Locales.current())
	return para


## Measures the rendered height (and line count) of text wrapped to max_w using Unicode/ICU line breaking.
static func measure_wrapped(font: Font, text: String, font_size: int, max_w: float, max_lines: int = -1) -> Vector2:
	if text.is_empty():
		return Vector2.ZERO
	var para := _build_paragraph(font, text, font_size, max_w, HORIZONTAL_ALIGNMENT_LEFT, max_lines)
	return para.get_size()


static func wrapped_line_count(font: Font, text: String, font_size: int, max_w: float) -> int:
	if text.is_empty():
		return 0
	var para := _build_paragraph(font, text, font_size, max_w)
	return para.get_line_count()


## Draws a Unicode-wrapped paragraph aligned inside [pos.x, pos.x + max_w]. Returns the y below the last line.
static func draw_paragraph(ci: CanvasItem, font: Font, font_size: int, text: String, pos: Vector2, max_w: float, color: Color, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, shadow: bool = false, max_lines: int = -1) -> float:
	if text.is_empty():
		return pos.y
	var para := _build_paragraph(font, text, font_size, max_w, align, max_lines)
	if shadow:
		para.draw(ci.get_canvas_item(), pos + Vector2(1.5, 1.5), Color(0, 0, 0, color.a * 0.5))
	para.draw(ci.get_canvas_item(), pos, color)
	return pos.y + para.get_size().y


## oversampling: 0 = the viewport's own factor (normal text). Pass a higher factor for text drawn
## rotated, so its glyphs are rasterised finer than the screen and stay smooth when resampled.
static func draw_text_centered(ci: CanvasItem, font: Font, font_size: int, text: String, rect: Rect2, color: Color, shadow: bool = false, oversampling: float = 0.0) -> void:
	var dir := text_dir()
	var baseline_y: float = rect.position.y + (rect.size.y - font.get_height(font_size)) * 0.5 + font.get_ascent(font_size)
	if shadow:
		ci.draw_string(font, Vector2(rect.position.x + 1.5, baseline_y + 1.5), text, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, font_size, Color(0, 0, 0, color.a * 0.5), TEXT_JST, dir, TextServer.ORIENTATION_HORIZONTAL, oversampling)
	ci.draw_string(font, Vector2(rect.position.x, baseline_y), text, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, font_size, color, TEXT_JST, dir, TextServer.ORIENTATION_HORIZONTAL, oversampling)


## Largest size <= font_size (but >= min_size) at which text fits in max_w.
static func fit_font_size(font: Font, text: String, font_size: int, max_w: float, min_size: int = 12) -> int:
	var sz: int = font_size
	while sz > min_size and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x > max_w:
		sz -= 1
	return sz


## draw_text_centered, shrinking the text (down to min_size) so it fits the rect's width.
static func draw_text_fit(ci: CanvasItem, font: Font, font_size: int, text: String, rect: Rect2, color: Color, shadow: bool = false, min_size: int = 12) -> void:
	draw_text_centered(ci, font, fit_font_size(font, text, font_size, rect.size.x - 4.0, min_size), text, rect, color, shadow)


## Word-wraps text to max_w (with Unicode/CJK/BiDi support) and draws lines centered on center_x.
## Returns the y just below the last line.
static func draw_text_wrapped(ci: CanvasItem, font: Font, font_size: int, text: String, center_x: float, top_y: float, max_w: float, color: Color, shadow: bool = false) -> float:
	return draw_paragraph(ci, font, font_size, text, Vector2(center_x - max_w * 0.5, top_y), max_w, color, HORIZONTAL_ALIGNMENT_CENTER, shadow)


static func draw_flag(ci: CanvasItem, code: String, rect: Rect2) -> void:
	ci.draw_rect(Rect2(rect.position + Vector2(1.5, 1.5), rect.size), Color(0.0, 0.0, 0.0, 0.35), true)
	var x: float = rect.position.x
	var y: float = rect.position.y
	var w: float = rect.size.x
	var h: float = rect.size.y
	match code:
		"IT":
			var w3: float = w / 3.0
			ci.draw_rect(Rect2(x, y, w3, h), Color(0.0, 0.57, 0.27), true)
			ci.draw_rect(Rect2(x + w3, y, w3, h), Color(0.96, 0.96, 0.94), true)
			ci.draw_rect(Rect2(x + w3 * 2.0, y, w - w3 * 2.0, h), Color(0.81, 0.17, 0.22), true)
		"ES":
			var h4: float = h * 0.25
			ci.draw_rect(Rect2(x, y, w, h4), Color(0.67, 0.08, 0.11), true)
			ci.draw_rect(Rect2(x, y + h4, w, h * 0.5), Color(0.95, 0.75, 0.0), true)
			ci.draw_rect(Rect2(x, y + h4 * 3.0, w, h - h4 * 3.0), Color(0.67, 0.08, 0.11), true)
			# Stylized miniature Coat of Arms at ~32% width inside yellow band
			var cx: float = x + w * 0.32
			var cy: float = y + h * 0.50
			var sw: float = maxf(3.0, h * 0.24)
			var sh: float = maxf(3.6, h * 0.28)
			ci.draw_rect(Rect2(cx - sw * 0.5, cy - sh * 0.4, sw, sh), Color(0.67, 0.08, 0.11), true)
			ci.draw_rect(Rect2(cx - sw * 0.2, cy - sh * 0.4, sw * 0.4, sh * 0.5), Color(0.95, 0.75, 0.0), true)
			ci.draw_circle(Vector2(cx, cy - sh * 0.58), maxf(1.2, h * 0.06), Color(0.67, 0.08, 0.11))
			ci.draw_line(Vector2(cx - sw * 0.75, cy - sh * 0.35), Vector2(cx - sw * 0.75, cy + sh * 0.55), Color(0.84, 0.86, 0.90), 1.2)
			ci.draw_line(Vector2(cx + sw * 0.75, cy - sh * 0.35), Vector2(cx + sw * 0.75, cy + sh * 0.55), Color(0.84, 0.86, 0.90), 1.2)
		"FR":
			var w3: float = w / 3.0
			ci.draw_rect(Rect2(x, y, w3, h), Color(0.0, 0.15, 0.33), true)
			ci.draw_rect(Rect2(x + w3, y, w3, h), Color(0.98, 0.98, 0.98), true)
			ci.draw_rect(Rect2(x + w3 * 2.0, y, w - w3 * 2.0, h), Color(0.81, 0.07, 0.15), true)
		"DE":
			var h3: float = h / 3.0
			ci.draw_rect(Rect2(x, y, w, h3), Color(0.08, 0.08, 0.08), true)
			ci.draw_rect(Rect2(x, y + h3, w, h3), Color(0.87, 0.0, 0.0), true)
			ci.draw_rect(Rect2(x, y + h3 * 2.0, w, h - h3 * 2.0), Color(1.0, 0.81, 0.0), true)
		"EARTH":
			ci.draw_rect(rect, Color(0.05, 0.14, 0.34), true)
			var star_c := Color(0.95, 0.97, 1.0, 0.70)
			ci.draw_circle(Vector2(x + w * 0.14, y + h * 0.22), maxf(0.8, h * 0.04), star_c)
			ci.draw_circle(Vector2(x + w * 0.86, y + h * 0.22), maxf(0.8, h * 0.04), star_c)
			ci.draw_circle(Vector2(x + w * 0.14, y + h * 0.78), maxf(0.8, h * 0.04), star_c)
			ci.draw_circle(Vector2(x + w * 0.86, y + h * 0.78), maxf(0.8, h * 0.04), star_c)
			var gc := Vector2(x + w * 0.50, y + h * 0.50)
			var gr: float = h * 0.41
			draw_ellipse_fill(ci, gc, gr, gr, Color(0.14, 0.48, 0.84), 24)
			var land_c := Color(0.24, 0.68, 0.34)
			ci.draw_colored_polygon(PackedVector2Array([
				gc + Vector2(-gr * 0.62, -gr * 0.42),
				gc + Vector2(-gr * 0.18, -gr * 0.52),
				gc + Vector2(-gr * 0.12, -gr * 0.10),
				gc + Vector2(-gr * 0.36, gr * 0.04),
				gc + Vector2(-gr * 0.16, gr * 0.36),
				gc + Vector2(-gr * 0.34, gr * 0.68),
				gc + Vector2(-gr * 0.52, gr * 0.30),
				gc + Vector2(-gr * 0.70, -gr * 0.12),
			]), land_c)
			ci.draw_colored_polygon(PackedVector2Array([
				gc + Vector2(gr * 0.08, -gr * 0.56),
				gc + Vector2(gr * 0.56, -gr * 0.40),
				gc + Vector2(gr * 0.68, -gr * 0.02),
				gc + Vector2(gr * 0.44, gr * 0.52),
				gc + Vector2(gr * 0.16, gr * 0.46),
				gc + Vector2(gr * 0.08, -gr * 0.14),
			]), land_c)
			draw_ellipse_fill(ci, gc + Vector2(0.0, -gr * 0.72), gr * 0.38, gr * 0.14, Color(0.92, 0.96, 1.0, 0.85), 16)
			draw_ellipse_line(ci, gc, gr, gr, Color(0.55, 0.84, 1.0, 0.75), 1.0, 24)
		_:
			ci.draw_rect(rect, Color(0.25, 0.30, 0.28), true)
	ci.draw_rect(rect, Color(0.95, 0.84, 0.48, 0.75), false, 1.2)
