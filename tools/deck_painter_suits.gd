class_name DeckPainterSuits
extends RefCounted
## Vector painters for suit symbols, pip layouts, Aces, and card backs across all 4 styles:
## classico, napoletane, piacentine, trevigiane.

const W := 240.0
const H := 400.0

const P := DrawUtils.PALETTE

const SUIT_COLOR: Array[Color] = [
	Color(0.0, 0.0, 0.0), # unused 0
	Color(0.72, 0.14, 0.12), # 1 Coppe
	Color(0.80, 0.56, 0.08), # 2 Denari
	Color(0.20, 0.32, 0.60), # 3 Spade
	Color(0.22, 0.48, 0.20), # 4 Bastoni
]

const PIP_LAYOUTS := {
	2: [Vector2(120, 128), Vector2(120, 272)],
	3: [Vector2(120, 108), Vector2(120, 200), Vector2(120, 292)],
	4: [Vector2(84, 130), Vector2(156, 130), Vector2(84, 270), Vector2(156, 270)],
	5: [Vector2(84, 118), Vector2(156, 118), Vector2(120, 200), Vector2(84, 282), Vector2(156, 282)],
	6: [Vector2(84, 112), Vector2(156, 112), Vector2(84, 200), Vector2(156, 200), Vector2(84, 288), Vector2(156, 288)],
	7: [Vector2(84, 108), Vector2(156, 108), Vector2(120, 158), Vector2(84, 214), Vector2(156, 214), Vector2(84, 296), Vector2(156, 296)],
}


static func ca(c: Color, a: float) -> Color:
	return DrawUtils.ca(c, a)


static func get_style(style_id: String) -> Dictionary:
	return DeckStyles.get_style(style_id)


static func get_all_styles() -> Array[Dictionary]:
	return DeckStyles.get_all_styles()


# -------------------------------------------------------------------------
# Suit dispatch (drawn around origin in approx -30..30 box)
# -------------------------------------------------------------------------
static func draw_symbol(ctx: DrawUtils.DrawCtx, style_id: String, suit: int, x: float, y: float, s: float = 1.0, rot: float = 0.0, ext: float = 0.0) -> void:
	ctx.push()
	ctx.translate(x, y)
	if rot != 0.0:
		ctx.rotate(rot)
	ctx.scale(s, s)
	if not style_id in ["classico", "napoletane", "piacentine", "trevigiane"]:
		DeckPainterRegions.draw_symbol(ctx, style_id, suit, ext)
		ctx.pop()
		return
	match style_id:
		"napoletane":
			match suit:
				1: _coppe_napoletane(ctx)
				2: _denari_napoletane(ctx)
				3: _spade_napoletane(ctx, ext)
				4: _bastoni_napoletane(ctx, ext)
		"piacentine":
			match suit:
				1: _coppe_piacentine(ctx)
				2: _denari_piacentine(ctx)
				3: _spade_piacentine(ctx, ext)
				4: _bastoni_piacentine(ctx, ext)
		"trevigiane":
			match suit:
				1: _coppe_trevigiane(ctx)
				2: _denari_trevigiane(ctx)
				3: _spade_trevigiane(ctx, ext)
				4: _bastoni_trevigiane(ctx, ext)
		_:
			match suit:
				1: _coppe_classico(ctx)
				2: _denari_classico(ctx)
				3: _spade_classico(ctx, ext)
				4: _bastoni_classico(ctx, ext)
	ctx.pop()


static func _leaf(ctx: DrawUtils.DrawCtx, x: float, y: float, a: float, s: float) -> void:
	ctx.push()
	ctx.translate(x, y)
	ctx.rotate(a)
	ctx.ellipse_fill(s * 5.0, 0.0, s * 5.5, s * 2.4, P["leafD"])
	ctx.ellipse_fill(s * 5.0, -0.3, s * 4.5, s * 1.6, P["leaf"])
	ctx.pop()


static func _hilt(ctx: DrawUtils.DrawCtx, guard_col: Color = P["gold"], grip_col: Color = P["redD"]) -> void:
	ctx.rect_fill(-15, 12, 30, 6, P["goldD"], 2.5)
	ctx.rect_fill(-14, 12.6, 28, 4.2, guard_col, 2.0)
	ctx.circle_fill(-15, 15, 3.4, P["goldD"])
	ctx.circle_fill(15, 15, 3.4, P["goldD"])
	ctx.circle_fill(-15, 15, 2.3, guard_col)
	ctx.circle_fill(15, 15, 2.3, guard_col)
	ctx.circle_fill(0, 15, 2.0, P["red"])
	ctx.rect_fill(-3, 18, 6, 11, grip_col)
	var yy: float = 19.5
	while yy <= 28.0:
		ctx.line(-3, yy, 3, yy + 1.2, P["goldL"], 1.0)
		yy += 2.6
	ctx.circle_fill(0, 31.5, 4.6, P["goldD"])
	ctx.circle_fill(0, 31.5, 3.2, P["red"])
	ctx.circle_fill(-1, 30.5, 1.0, P["goldL"])


static func _stretch_y(y: float, e: float) -> float:
	return y - e * (29.0 - y) / 56.0


# --- CLASSICO SUITS ---
static func _coppe_classico(ctx: DrawUtils.DrawCtx) -> void:
	ctx.ellipse_fill(0, 27, 17, 5.5, P["goldD"])
	ctx.ellipse_fill(0, 26, 15, 4.2, P["gold"])
	ctx.poly([-4, -2, 4, -2, 6, 25, -6, 25], P["goldD"])
	ctx.poly([-2.5, -2, 2.5, -2, 4, 24, -4, 24], P["gold"])
	ctx.rect_fill(-1.2, 0, 1.6, 22, P["goldL"])
	ctx.ellipse_fill(0, 9, 7.5, 4.5, P["goldD"])
	ctx.ellipse_fill(0, 8.5, 6, 3.4, P["gold"])
	ctx.circle_fill(0, 8.5, 2.0, P["red"])
	ctx.arc_fill(0, -22, 22, 0.0, PI, P["goldD"], 28)
	ctx.arc_fill(0, -22, 20, 0.0, PI, P["gold"], 28)
	ctx.arc_fill(-7, -22, 9, PI * 0.5, PI, ca(P["goldL"], 0.8), 12)
	for i in range(-2, 3):
		var x: float = i * 7.0
		var y: float = -13.0 - absf(float(i)) * 1.5
		ctx.circle_fill(x, y, 2.6, P["redD"])
		ctx.circle_fill(x - 0.4, y - 0.4, 1.8, P["red"])
	ctx.ellipse_fill(0, -22, 22, 5.5, P["goldD"])
	ctx.ellipse_fill(0, -22, 19, 3.8, P["redD"])
	ctx.ellipse_fill(0, -21.6, 15, 2.4, ca(P["red"], 0.7))
	ctx.ellipse_line(0, -22, 21, 5, P["goldL"], 1.0)


static func _denari_classico(ctx: DrawUtils.DrawCtx) -> void:
	ctx.circle_fill(0, 0, 25, P["goldD"])
	ctx.circle_fill(0, 0, 23, P["gold"])
	for i in range(16):
		var a: float = float(i) / 16.0 * TAU
		var a1: float = a - 0.11
		var a2: float = a + 0.11
		var c: Color = ca(P["goldL"] if i % 2 == 0 else P["goldD"], 0.85)
		ctx.poly([cos(a1) * 9, sin(a1) * 9, cos(a) * 20, sin(a) * 20, cos(a2) * 9, sin(a2) * 9], c)
	for i in range(24):
		var a: float = float(i) / 24.0 * TAU
		ctx.circle_fill(cos(a) * 21.5, sin(a) * 21.5, 1.1, P["goldD"])
	for i in range(8):
		var a: float = float(i) / 8.0 * TAU
		ctx.push()
		ctx.rotate(a)
		ctx.ellipse_fill(5.5, 0, 4.5, 2.2, P["red"])
		ctx.pop()
	ctx.circle_fill(0, 0, 3.4, P["goldL"])
	ctx.circle_fill(0, 0, 1.6, P["redD"])
	ctx.arc_line(0, 0, 23.5, PI * 1.05, PI * 1.55, ca(P["goldL"], 0.8), 1.2, 16)


static func _spade_classico(ctx: DrawUtils.DrawCtx, e: float = 0.0) -> void:
	ctx.poly([0, -33 - e, 5.5, -24 - e, 5.5, 13, -5.5, 13, -5.5, -24 - e], P["steelD"])
	ctx.poly([0, -31 - e, 4, -23.5 - e, 4, 13, -4, 13, -4, -23.5 - e], P["steel"])
	ctx.poly([0, -31 - e, 0, 13, -4, 13, -4, -23.5 - e], P["steelL"])
	ctx.line(0, -27 - e, 0, 12, ca(P["steelD"], 0.6), 1.0)
	_hilt(ctx)


static func _bastoni_classico(ctx: DrawUtils.DrawCtx, e: float = 0.0) -> void:
	var y27: float = _stretch_y(-27.0, e)
	ctx.poly([-8, y27, 8, y27, 5.5, 29, -5.5, 29], P["woodD"])
	ctx.poly([-6.5, y27, 6.5, y27, 4.2, 28.5, -4.2, 28.5], P["wood"])
	ctx.poly([-4.5, _stretch_y(-26, e), -1.5, _stretch_y(-26, e), -1.5, 28, -3, 28], P["woodL"])
	ctx.ellipse_fill(0, y27, 8.5, 4.0, P["woodD"])
	ctx.ellipse_fill(0, y27 - 0.5, 6.5, 2.6, P["woodL"])
	ctx.ellipse_fill(0, 29, 5.8, 2.6, P["woodD"])
	for k in [Vector2(-6, -14), Vector2(5.5, -3), Vector2(-5, 9), Vector2(4.5, 19)]:
		var ky: float = _stretch_y(k.y, e)
		ctx.ellipse_fill(k.x, ky, 3.6, 2.4, P["woodD"])
		ctx.ellipse_fill(k.x * 0.92, ky - 0.4, 2.2, 1.3, P["wood"])
	_leaf(ctx, 6, _stretch_y(-16, e), -0.5, 1.0)
	_leaf(ctx, 6, _stretch_y(-16, e), 0.35, 0.8)
	_leaf(ctx, -5, _stretch_y(7, e), PI + 0.5, 1.0)
	_leaf(ctx, -5, _stretch_y(7, e), PI - 0.3, 0.75)


# --- NAPOLETANE SUITS (bold black woodcut outlines, Baroque amphora, star coin, Spanish broadsword, banded gnarly club) ---
static func _coppe_napoletane(ctx: DrawUtils.DrawCtx) -> void:
	var blk := P["inkBlack"]
	var crim := Color(0.84, 0.14, 0.14)
	var gld := Color(0.95, 0.74, 0.16)
	# Twin Baroque S-scroll handles
	for s in [-1.0, 1.0]:
		ctx.bezier([s * 17, -14, s * 28, -16, s * 28, -2, s * 14, 1], blk, 4.5)
		ctx.bezier([s * 17, -14, s * 28, -16, s * 28, -2, s * 14, 1], gld, 2.2)
	# Pedestal foot
	ctx.ellipse_fill(0, 27, 17, 5.5, blk)
	ctx.ellipse_fill(0, 26, 15, 4.0, gld)
	ctx.poly([-6, 14, 6, 14, 9, 25, -9, 25], blk)
	ctx.poly([-4.5, 15, 4.5, 15, 7, 24, -7, 24], crim)
	# Stem & central knop
	ctx.ellipse_fill(0, 11, 8, 4.5, blk)
	ctx.ellipse_fill(0, 11, 6, 3.0, gld)
	# Urn bowl
	ctx.ellipse_fill(0, -6, 19, 15, blk)
	ctx.ellipse_fill(0, -6, 17, 13, gld)
	ctx.poly([-16, -8, 16, -8, 12, 2, -12, 2], crim)
	ctx.line(-16, -8, 16, -8, blk, 1.8)
	# Domed Baroque lid & finial
	ctx.arc_fill(0, -14, 17.5, PI, TAU, blk, 24)
	ctx.arc_fill(0, -14, 15.5, PI, TAU, crim, 24)
	ctx.ellipse_fill(0, -14, 18.5, 4.2, blk)
	ctx.ellipse_fill(0, -14, 16.5, 2.8, gld)
	ctx.circle_fill(0, -31, 4.2, blk)
	ctx.circle_fill(0, -31, 2.7, gld)


static func _denari_napoletane(ctx: DrawUtils.DrawCtx) -> void:
	var blk := P["inkBlack"]
	var crim := Color(0.84, 0.14, 0.14)
	var gld := Color(0.95, 0.74, 0.16)
	ctx.circle_fill(0, 0, 26, blk)
	ctx.circle_fill(0, 0, 24, gld)
	# Bold 16-point star rays
	for i in range(16):
		var a: float = float(i) / 16.0 * TAU
		var a1: float = a - 0.14
		var a2: float = a + 0.14
		var c: Color = crim if i % 2 == 0 else Color(0.16, 0.34, 0.68)
		ctx.poly([cos(a1) * 8, sin(a1) * 8, cos(a) * 22, sin(a) * 22, cos(a2) * 8, sin(a2) * 8], c)
	ctx.circle_line(0, 0, 22, blk, 1.6)
	ctx.circle_fill(0, 0, 10, blk)
	ctx.circle_fill(0, 0, 8.2, gld)
	for i in range(8):
		var a: float = float(i) / 8.0 * TAU
		ctx.circle_fill(cos(a) * 5.2, sin(a) * 5.2, 2.0, crim)
	ctx.circle_fill(0, 0, 2.6, blk)


static func _spade_napoletane(ctx: DrawUtils.DrawCtx, e: float = 0.0) -> void:
	var blk := P["inkBlack"]
	var stl := Color(0.76, 0.84, 0.94)
	var stlD := Color(0.32, 0.42, 0.62)
	var crim := Color(0.84, 0.14, 0.14)
	var gld := Color(0.95, 0.74, 0.16)
	# Broad Spanish diamond-section blade
	ctx.poly([0, -34 - e, 7.5, -22 - e, 7.5, 13, -7.5, 13, -7.5, -22 - e], blk)
	ctx.poly([0, -31 - e, 5.5, -21 - e, 5.5, 12, -5.5, 12, -5.5, -21 - e], stl)
	ctx.poly([0, -31 - e, 5.5, -21 - e, 5.5, 12, 0, 12], stlD)
	ctx.line(0, -29 - e, 0, 12, blk, 1.4)
	# S-curved Spanish knuckle guard + red tassel
	ctx.bezier([-17, 18, -8, 9, 8, 17, 17, 8], blk, 5.5)
	ctx.bezier([-17, 18, -8, 9, 8, 17, 17, 8], gld, 3.0)
	ctx.rect_fill(-4, 15, 8, 13, blk)
	ctx.rect_fill(-2.5, 16, 5, 11, crim)
	ctx.circle_fill(0, 31, 5, blk)
	ctx.circle_fill(0, 31, 3.2, gld)
	ctx.poly([-3, 33, 3, 33, 5, 38, -5, 38], crim)


static func _bastoni_napoletane(ctx: DrawUtils.DrawCtx, e: float = 0.0) -> void:
	var blk := P["inkBlack"]
	var y28: float = _stretch_y(-28.0, e)
	var wood := Color(0.72, 0.48, 0.20)
	var gld := Color(0.94, 0.74, 0.20)
	var grn := Color(0.18, 0.56, 0.24)
	# Stubby branch knots
	for s in [[-8, -14, -1.0], [8.5, -2, 1.0], [-7, 10, -1.0]]:
		var sy: float = _stretch_y(s[1], e)
		ctx.push()
		ctx.translate(s[0], sy)
		ctx.rotate(s[2] * -0.7)
		ctx.rect_fill(-7 if s[2] < 0 else 0, -3, 7, 6, blk)
		ctx.rect_fill(-6 if s[2] < 0 else 0, -2, 6, 4, wood)
		ctx.pop()
	# Thick bludgeon body
	ctx.poly([-10, y28, 10, y28, 6.5, 29, -6.5, 29], blk)
	ctx.poly([-8, y28 + 1.5, 8, y28 + 1.5, 4.8, 27.5, -4.8, 27.5], wood)
	# Green & gold painted folk bands
	for band_y in [-16.0, 2.0, 18.0]:
		var by: float = _stretch_y(band_y, e)
		var bw: float = 7.4 - (band_y + 16.0) * 0.07
		ctx.rect_fill(-bw, by - 3, bw * 2, 6, blk)
		ctx.rect_fill(-bw + 1, by - 2, bw * 2 - 2, 4, grn if band_y != 2.0 else gld)
	ctx.ellipse_fill(0, y28, 10.5, 4.2, blk)
	ctx.ellipse_fill(0, y28, 8.2, 2.6, gld)
	_leaf(ctx, 9, _stretch_y(-18, e), -0.45, 0.95)
	_leaf(ctx, -8, _stretch_y(8, e), PI + 0.45, 0.9)


# --- PIACENTINE SUITS (fluted goblet, compass coin, curved scimitar, ceremonial mace) ---
static func _coppe_piacentine(ctx: DrawUtils.DrawCtx) -> void:
	var gld := P["gold"]
	var gldD := P["goldD"]
	var gldL := P["goldL"]
	var burg := Color(0.58, 0.08, 0.14)
	# Hexagonal tiered base
	ctx.poly([-18, 28, 18, 28, 13, 21, -13, 21], gldD)
	ctx.poly([-16, 27, 16, 27, 12, 22, -12, 22], gld)
	ctx.poly([-4, -2, 4, -2, 5, 22, -5, 22], gldD)
	ctx.poly([-2.5, -2, 2.5, -2, 3.2, 22, -3.2, 22], gld)
	ctx.ellipse_fill(0, 10, 8, 4.5, gldD)
	ctx.ellipse_fill(0, 9.5, 6.2, 3.0, gldL)
	ctx.circle_fill(0, 9.5, 2.0, P["blue"])
	# Tall fluted tulip bowl
	ctx.poly([-20, -24, 20, -24, 14, -3, 6, 3, -6, 3, -14, -3], gldD)
	ctx.poly([-18, -23, 18, -23, 12.5, -3.5, 5, 2, -5, 2, -12.5, -3.5], gld)
	for fx in [-9.0, -3.0, 3.0, 9.0]:
		ctx.line(fx * 1.3, -21, fx * 0.5, 1, gldD, 1.2)
	ctx.ellipse_fill(0, -24, 20, 4.5, gldD)
	ctx.ellipse_fill(0, -24, 17, 2.8, burg)
	ctx.ellipse_line(0, -24, 19, 3.8, gldL, 0.9)


static func _denari_piacentine(ctx: DrawUtils.DrawCtx) -> void:
	var gld := P["gold"]
	var gldD := P["goldD"]
	var gldL := P["goldL"]
	var crim := Color(0.68, 0.10, 0.14)
	ctx.circle_fill(0, 0, 25, gldD)
	ctx.circle_fill(0, 0, 23, gld)
	ctx.circle_line(0, 0, 19, gldD, 1.4)
	# Compass-rose / fleur-de-lis 8-point star
	for i in range(8):
		var a: float = float(i) / 8.0 * TAU
		var r_tip: float = 19.0 if i % 2 == 0 else 14.0
		var c: Color = crim if i % 2 == 0 else gldL
		ctx.poly([cos(a - 0.18) * 6, sin(a - 0.18) * 6, cos(a) * r_tip, sin(a) * r_tip, cos(a + 0.18) * 6, sin(a + 0.18) * 6], c)
	# Central crimson diamond
	ctx.poly([0, -7, 7, 0, 0, 7, -7, 0], gldD)
	ctx.poly([0, -5.5, 5.5, 0, 0, 5.5, -5.5, 0], crim)
	ctx.circle_fill(0, 0, 2.2, gldL)


static func _spade_piacentine(ctx: DrawUtils.DrawCtx, e: float = 0.0) -> void:
	var len_b: float = 46.0 + e
	var L: Array = []
	var R: Array = []
	var N: int = 14
	for i in range(N + 1):
		var t: float = float(i) / float(N)
		var cx: float = 10.0 * sin(PI * t * 0.9)
		var cy: float = 13.0 - len_b * t
		var hw: float = maxf(0.0, 4.0 + 3.2 * t - 7.2 * pow(t, 8))
		L.append(Vector2(cx - hw, cy))
		R.append(Vector2(cx + hw, cy))
	var make_poly := func(scale_x: float, grow: float) -> PackedVector2Array:
		var pts := PackedVector2Array()
		for i in range(N + 1):
			var mid_x: float = (L[i].x + R[i].x) * 0.5
			var hw: float = (R[i].x - L[i].x) * 0.5 * scale_x + grow
			pts.append(Vector2(mid_x - hw, L[i].y))
		for i in range(N, -1, -1):
			var mid_x: float = (L[i].x + R[i].x) * 0.5
			var hw: float = (R[i].x - L[i].x) * 0.5 * scale_x + grow
			pts.append(Vector2(mid_x + hw, R[i].y))
		return pts
	DrawUtils.draw_concave_polygon(ctx.ci, make_poly.call(1.0, 1.4), P["steelD"])
	DrawUtils.draw_concave_polygon(ctx.ci, make_poly.call(1.0, 0.0), P["steel"])
	DrawUtils.draw_concave_polygon(ctx.ci, make_poly.call(0.45, -0.5), P["steelL"])
	_hilt(ctx, P["gold"], P["blue"])


static func _bastoni_piacentine(ctx: DrawUtils.DrawCtx, e: float = 0.0) -> void:
	var y27: float = _stretch_y(-27.0, e)
	var wood := Color(0.48, 0.28, 0.12)
	var woodD := P["woodD"]
	var gld := P["gold"]
	# Ceremonial fluted mace with ornate gold finial & collar rings
	ctx.poly([-7.5, y27 + 4, 7.5, y27 + 4, 5.0, 27, -5.0, 27], woodD)
	ctx.poly([-5.8, y27 + 4, 5.8, y27 + 4, 3.6, 26.5, -3.6, 26.5], wood)
	ctx.line(-2, y27 + 5, -1.2, 26, P["woodL"], 1.4)
	# Ornate gold collar & finial crown
	ctx.rect_fill(-8.5, y27 + 2, 17, 5, P["goldD"], 2.0)
	ctx.rect_fill(-7.5, y27 + 2.8, 15, 3.2, gld, 1.5)
	ctx.ellipse_fill(0, y27 - 1.5, 9, 5, P["goldD"])
	ctx.ellipse_fill(0, y27 - 2.0, 7.2, 3.5, gld)
	ctx.circle_fill(0, y27 - 6.5, 3.2, P["red"])
	ctx.ellipse_fill(0, 27.5, 6.5, 3.5, P["goldD"])
	ctx.ellipse_fill(0, 27.5, 4.8, 2.2, gld)


# --- TREVIGIANE SUITS (Murano striped chalice, Venetian Sun-Wheel, slender rapier, spiral Venetian stave) ---
static func _coppe_trevigiane(ctx: DrawUtils.DrawCtx) -> void:
	var sep := P["inkSepia"]
	var gld := Color(0.92, 0.70, 0.18)
	var teal := P["teal"]
	var crim := Color(0.76, 0.14, 0.14)
	ctx.ellipse_fill(0, 27, 17, 5.5, sep)
	ctx.ellipse_fill(0, 26, 15, 4.0, gld)
	ctx.poly([-5, -2, 5, -2, 7, 25, -7, 25], sep)
	ctx.poly([-3.2, -2, 3.2, -2, 5, 24, -5, 24], gld)
	ctx.ellipse_fill(0, 10, 8, 4.5, sep)
	ctx.ellipse_fill(0, 9.5, 6.2, 3.0, teal)
	ctx.arc_fill(0, -21, 22, 0.0, PI, sep, 26)
	ctx.arc_fill(0, -21, 20, 0.0, PI, gld, 26)
	# Venetian teal & crimson vertical bowl stripes
	for sx in [-10.0, 0.0, 10.0]:
		ctx.rect_fill(sx - 2.2, -20, 4.4, 15, teal if sx != 0.0 else crim)
	ctx.ellipse_fill(0, -21, 22, 5.2, sep)
	ctx.ellipse_fill(0, -21, 18.5, 3.4, crim)
	ctx.ellipse_line(0, -21, 20.5, 4.4, P["goldL"], 1.0)


static func _denari_trevigiane(ctx: DrawUtils.DrawCtx) -> void:
	var sep := P["inkSepia"]
	var gld := Color(0.94, 0.74, 0.20)
	var crim := Color(0.76, 0.14, 0.14)
	ctx.circle_fill(0, 0, 25.5, sep)
	ctx.circle_fill(0, 0, 23.5, gld)
	# Alternating straight & tapered solar rays
	for i in range(16):
		var a: float = float(i) / 16.0 * TAU
		var c: Color = crim if i % 2 == 0 else P["goldL"]
		ctx.poly([cos(a - 0.11) * 10, sin(a - 0.11) * 10, cos(a) * 22, sin(a) * 22, cos(a + 0.11) * 10, sin(a + 0.11) * 10], c)
	# Venetian Sun-Wheel face in center
	ctx.circle_fill(0, 0, 11.5, sep)
	ctx.circle_fill(0, 0, 10.0, P["goldL"])
	ctx.circle_fill(-3.5, -2.2, 1.4, sep)
	ctx.circle_fill(3.5, -2.2, 1.4, sep)
	ctx.line(0, -1.5, -0.8, 2.0, sep, 1.1)
	ctx.bezier([-4.5, 3.5, 0, 6.8, 4.5, 3.5], crim, 1.5, 10)


static func _spade_trevigiane(ctx: DrawUtils.DrawCtx, e: float = 0.0) -> void:
	var sep := P["inkSepia"]
	var stl := Color(0.76, 0.85, 0.96)
	var teal := P["teal"]
	# Long slender Venetian rapier
	ctx.poly([0, -35 - e, 4.0, -24 - e, 3.8, 12, -3.8, 12, -4.0, -24 - e], sep)
	ctx.poly([0, -33 - e, 2.6, -23.5 - e, 2.6, 11.5, -2.6, 11.5, -2.6, -23.5 - e], stl)
	ctx.line(0, -28 - e, 0, 11, P["steelL"], 1.1)
	# Swept-hilt Venetian cup & crossguard
	ctx.arc_line(0, 13, 12, PI, TAU, sep, 3.0, 16)
	ctx.arc_line(0, 13, 12, PI, TAU, P["gold"], 1.5, 16)
	_hilt(ctx, P["goldL"], teal)


static func _bastoni_trevigiane(ctx: DrawUtils.DrawCtx, e: float = 0.0) -> void:
	var sep := P["inkSepia"]
	var y28: float = _stretch_y(-28.0, e)
	var wood := Color(0.62, 0.38, 0.16)
	var teal := P["teal"]
	var gld := P["gold"]
	ctx.poly([-6.8, y28, 6.8, y28, 5.2, 29, -5.2, 29], sep)
	ctx.poly([-5.2, y28 + 1, 5.2, y28 + 1, 3.8, 28, -3.8, 28], wood)
	# Spiral Venetian barber/oarsman stripe bands
	for band_y in [-18.0, -4.0, 10.0]:
		var by1: float = _stretch_y(band_y, e)
		var by2: float = _stretch_y(band_y + 6.0, e)
		ctx.poly([-4.8, by1, 4.8, by1 - 2.0, 4.4, by2 - 2.0, -4.4, by2], teal)
	# Acorn tips top & bottom
	ctx.ellipse_fill(0, y28 - 2, 7.2, 4.5, sep)
	ctx.ellipse_fill(0, y28 - 2, 5.4, 3.0, gld)
	ctx.ellipse_fill(0, 29.5, 5.5, 3.0, sep)
	ctx.ellipse_fill(0, 29.5, 4.0, 2.0, gld)


# -------------------------------------------------------------------------
# Pip cards (2..7)
# -------------------------------------------------------------------------
static func draw_pips(ctx: DrawUtils.DrawCtx, style_id: String, suit: int, rank: int) -> void:
	if not style_id in ["classico", "napoletane", "piacentine", "trevigiane"]:
		DeckPainterRegions.draw_pips(ctx, style_id, suit, rank)
		return
	var st := get_style(style_id)
	if st["sheaf"] and suit >= 3:
		_draw_sheaf(ctx, style_id, suit, rank)
		return
	var s: float = 1.35 if rank <= 3 else 1.12
	if rank >= 6:
		s = 0.98
	if rank == 7:
		s = 0.90
	for pos in PIP_LAYOUTS[rank]:
		ctx.ellipse_fill(pos.x + 2.0, pos.y + 31.0 * s, 16.0 * s, 3.5 * s, Color(0, 0, 0, 0.08))
		draw_symbol(ctx, style_id, suit, pos.x, pos.y, s)


static func _draw_sheaf(ctx: DrawUtils.DrawCtx, style_id: String, suit: int, n: int) -> void:
	if style_id == "piacentine" and suit == 3:
		# Curved scimitars in mirrored pairs nested like oval brackets
		var ext: float = 62.0
		var s: float = 1.18
		var draw_sword := func(x: float, mirror: bool, down: bool, e: float) -> void:
			ctx.push()
			ctx.translate(x, 200.0)
			if down:
				ctx.rotate(PI)
			ctx.scale(-1.0 if mirror else 1.0, 1.0)
			draw_symbol(ctx, style_id, 3, 0.0, e * s * 0.5, s, 0.0, e)
			ctx.pop()
		if n % 2 == 1:
			draw_sword.call(120.0, false, false, ext)
		for j in range(1, int(n / 2) + 1):
			var d: float = 24.0 * float(j) - (12.0 if n % 2 == 0 else 0.0)
			var down: bool = (j % 2) == (n % 2)
			var e: float = ext - 16.0 * float(j - 1)
			draw_sword.call(120.0 - d, not down, down, e)
			draw_sword.call(120.0 + d, down, down, e)
		# Small Tudor flower in the oval center on even cards
		if n % 2 == 0:
			for k in range(6):
				var a: float = float(k) / 6.0 * TAU
				ctx.circle_fill(120 + cos(a) * 6, 200 + sin(a) * 6, 3.2, P["red"])
			ctx.circle_fill(120, 200, 3.2, P["goldL"])
		return

	# Trevigiane rapiers/staves or Piacentine maces crossed through center
	var ext2: float = 64.0
	var s2: float = 1.22
	var spread: float = 0.17 * float(n - 1)
	for i in range(1, n + 1):
		var a: float = 0.0 if n == 1 else (-spread + 2.0 * spread * float(i - 1) / float(n - 1))
		if i % 2 == 0 and suit == 3:
			a += PI
		ctx.push()
		ctx.translate(120.0, 200.0)
		ctx.rotate(a)
		draw_symbol(ctx, style_id, suit, 0.0, ext2 * s2 * 0.5, s2, 0.0, ext2)
		ctx.pop()

	if style_id == "trevigiane" and suit == 4:
		# Scarlet ribbon knot around the bundled staves
		ctx.poly([104, 194, 136, 194, 132, 206, 108, 206], P["redD"])
		ctx.poly([106, 195, 134, 195, 131, 205, 109, 205], P["red"])
		ctx.poly([112, 204, 100, 224, 114, 218], P["red"])
		ctx.poly([128, 204, 140, 224, 126, 218], P["red"])
		ctx.circle_fill(120, 200, 5.5, P["gold"])
	else:
		# Gold floral rosette at crossing
		ctx.circle_fill(120, 200, 11, P["goldD"])
		ctx.circle_fill(120, 200, 9, P["gold"])
		for k in range(8):
			var a: float = float(k) / 8.0 * TAU
			ctx.circle_fill(120 + cos(a) * 5, 200 + sin(a) * 5, 2.0, P["red"])
		ctx.circle_fill(120, 200, 2.4, P["goldL"])


# -------------------------------------------------------------------------
# Aces (unique centerpiece per style)
# -------------------------------------------------------------------------
static func _laurel(ctx: DrawUtils.DrawCtx, cx: float, cy: float, r: float) -> void:
	for side in [-1.0, 1.0]:
		for i in range(10):
			var a: float = PI * 0.5 + side * (0.35 + float(i) * 0.25)
			var x: float = cx + cos(a) * r
			var y: float = cy + sin(a) * r
			ctx.push()
			ctx.translate(x, y)
			ctx.rotate(a + side * 1.2)
			ctx.ellipse_fill(0, 0, 9, 4, P["leafD"])
			ctx.ellipse_fill(0, -0.5, 7, 2.6, P["leaf"])
			ctx.pop()
	ctx.poly([cx - 4, cy + r + 4, cx - 12, cy + r + 20, cx - 2, cy + r + 15], P["redD"])
	ctx.poly([cx + 4, cy + r + 4, cx + 12, cy + r + 20, cx + 2, cy + r + 15], P["redD"])
	ctx.circle_fill(cx, cy + r + 2, 5.0, P["red"])


static func draw_ribbon(ctx: DrawUtils.DrawCtx, font: Font, text: String, y: float, sc: Color, paper: Color) -> void:
	ctx.poly([30, y + 4, 52, y + 4, 52, y + 26, 30, y + 26], ca(sc, 0.9))
	ctx.poly([210, y + 4, 188, y + 4, 188, y + 26, 210, y + 26], ca(sc, 0.9))
	ctx.poly([30, y + 4, 38, y + 15, 30, y + 26], paper)
	ctx.poly([210, y + 4, 202, y + 15, 210, y + 26], paper)
	ctx.rect_fill(44, y - 2, 152, 28, P["goldD"], 4)
	ctx.rect_fill(46, y, 148, 24, P["goldL"], 3)
	DrawUtils.draw_text_centered(ctx.ci, font, 16, text, Rect2(46, y, 148, 24), P["ink"])


static func draw_ace(ctx: DrawUtils.DrawCtx, style_id: String, suit: int, font_banner: Font) -> void:
	if not style_id in ["classico", "napoletane", "piacentine", "trevigiane"]:
		DeckPainterRegions.draw_ace(ctx, style_id, suit, font_banner)
		return
	var st := get_style(style_id)
	var sc := SUIT_COLOR[suit]
	var paper: Color = st["paper"]

	if style_id == "napoletane":
		if suit == 2:
			# Iconic Napoletane crowned heraldic eagle clutching the Ace of Coins!
			var blk := P["inkBlack"]
			var gld := Color(0.95, 0.74, 0.16)
			var crim := Color(0.84, 0.14, 0.14)
			# Spread wings (feathers)
			for side in [-1.0, 1.0]:
				ctx.poly([120, 175, 120 + side * 86, 128, 120 + side * 78, 165, 120 + side * 52, 198, 120 + side * 20, 205], blk)
				ctx.poly([120, 178, 120 + side * 78, 138, 120 + side * 70, 165, 120 + side * 46, 192, 120 + side * 20, 198], gld)
				for f in range(4):
					var fy: float = 148.0 + f * 12.0
					ctx.line(120 + side * 34, fy, 120 + side * (74 - f * 6), fy - 5, blk, 2.0)
			# Tail feathers
			ctx.poly([104, 245, 136, 245, 148, 298, 120, 310, 92, 298], blk)
			ctx.poly([108, 250, 132, 250, 140, 294, 120, 304, 100, 294], crim)
			# Neck & proud eagle head
			ctx.poly([108, 152, 132, 152, 127, 114, 113, 114], blk)
			ctx.circle_fill(120, 112, 14, blk)
			ctx.circle_fill(120, 112, 11.5, gld)
			ctx.poly([128, 106, 144, 110, 131, 118], crim) # hooked beak
			ctx.circle_fill(122, 110, 2.4, blk)
			# Royal crown above eagle
			ctx.poly([106, 98, 134, 98, 138, 82, 126, 90, 120, 78, 114, 90, 102, 82], blk)
			ctx.poly([108, 96, 132, 96, 135, 85, 125, 92, 120, 82, 115, 92, 105, 85], gld)
			# Coin shield on chest
			ctx.circle_fill(120, 206, 48, paper)
			ctx.circle_line(120, 206, 48, blk, 2.5)
			draw_symbol(ctx, style_id, 2, 120, 206, 1.85)
			return
		# Sunburst medallion for other Napoletane Aces + suit-specific ornament
		for i in range(40):
			var a: float = float(i) / 40.0 * TAU
			var c: Color = ca(sc if i % 2 == 0 else P["gold"], 0.34 if i % 2 == 0 else 0.48)
			ctx.poly([120, 200, 120 + cos(a - 0.05) * 95, 200 + sin(a - 0.05) * 95, 120 + cos(a + 0.05) * 95, 200 + sin(a + 0.05) * 95], c)
		ctx.circle_fill(120, 200, 62, paper)
		ctx.circle_line(120, 200, 62, P["inkBlack"], 2.5)
		if suit == 1:
			draw_symbol(ctx, style_id, 1, 120, 200, 1.95)
		elif suit == 3:
			draw_symbol(ctx, style_id, 3, 120, 218, 1.65, 0.0, 28.0)
		else:
			draw_symbol(ctx, style_id, 4, 120, 200, 1.9)
		return

	if style_id == "piacentine":
		ctx.ellipse_fill(120, 194, 84, 118, ca(sc, 0.09))
		ctx.ellipse_line(120, 194, 84, 118, ca(P["goldD"], 0.7), 1.8)
		ctx.ellipse_line(120, 194, 78, 112, ca(sc, 0.35), 1.0)
		if suit >= 3:
			draw_symbol(ctx, style_id, suit, 120, 194 + 54 * 1.45 * 0.5 - 6, 1.45, 0.0, 54.0)
		else:
			draw_symbol(ctx, style_id, suit, 120, 182, 2.25)
		var motto := "PIACENTINE" if suit == 2 else ("COPPE" if suit == 1 else ("SPADE" if suit == 3 else "BASTONI"))
		draw_ribbon(ctx, font_banner, motto, 294, sc, paper)
		return

	if style_id == "trevigiane":
		ctx.ellipse_fill(120, 192, 86, 122, ca(sc, 0.08))
		ctx.ellipse_line(120, 192, 86, 122, P["inkSepia"], 1.5)
		ctx.ellipse_line(120, 192, 81, 117, ca(P["gold"], 0.7), 1.0)
		if suit >= 3:
			draw_symbol(ctx, style_id, suit, 120, 192 + 56 * 1.45 * 0.5 - 6, 1.45, 0.0, 56.0)
		else:
			draw_symbol(ctx, style_id, suit, 120, 180, 2.25)
		var scroll_txt := "TREVIGIANE" if suit == 2 else ("ALLA SALUTE!" if suit == 1 else ("NON TI FIDAR" if suit == 3 else "FORZA E ONORE"))
		draw_ribbon(ctx, font_banner, scroll_txt, 294, sc, paper)
		return

	# Classico: laurel wreath
	ctx.circle_fill(120, 200, 92, ca(sc, 0.10))
	ctx.circle_line(120, 200, 92, ca(P["goldD"], 0.7), 1.5)
	for i in range(36):
		var a: float = float(i) / 36.0 * TAU
		ctx.line(120 + cos(a) * 60, 200 + sin(a) * 60, 120 + cos(a) * 88, 200 + sin(a) * 88, ca(P["gold"], 0.35), 1.0)
	_laurel(ctx, 120, 200, 80)
	draw_symbol(ctx, style_id, suit, 120, 200, 2.2)


# -------------------------------------------------------------------------
# Card Backs (4 distinct styles)
# -------------------------------------------------------------------------
static func draw_back_bg(ctx: DrawUtils.DrawCtx, style_id: String) -> void:
	if not style_id in ["classico", "napoletane", "piacentine", "trevigiane"]:
		DeckPainterRegions.draw_back_bg(ctx, style_id)
		return
	match style_id:
		"napoletane":
			ctx.rect_fill(0, 0, W, H, P["goldD"], 18)
			ctx.rect_fill(4, 4, W - 8, H - 8, Color(0.10, 0.17, 0.40), 15)
			ctx.rect_fill(16, 16, W - 32, H - 32, Color(0.12, 0.22, 0.50), 8)
		"piacentine":
			ctx.rect_fill(0, 0, W, H, P["goldD"], 18)
			ctx.rect_fill(4, 4, W - 8, H - 8, Color(0.40, 0.14, 0.06), 15)
			ctx.rect_fill(16, 16, W - 32, H - 32, Color(0.56, 0.22, 0.10), 8)
		"trevigiane":
			ctx.rect_fill(0, 0, W, H, P["goldD"], 18)
			ctx.rect_fill(4, 4, W - 8, H - 8, Color(0.22, 0.07, 0.25), 15)
			ctx.rect_fill(16, 16, W - 32, H - 32, Color(0.32, 0.12, 0.36), 8)
		_:
			ctx.rect_fill(0, 0, W, H, P["goldD"], 18)
			ctx.rect_fill(4, 4, W - 8, H - 8, Color(0.38, 0.05, 0.09), 15)
			ctx.rect_fill(16, 16, W - 32, H - 32, Color(0.52, 0.08, 0.12), 8)


static func draw_back_pattern_clipped(ctx: DrawUtils.DrawCtx, style_id: String) -> void:
	if not style_id in ["classico", "napoletane", "piacentine", "trevigiane"]:
		DeckPainterRegions.draw_back_pattern_clipped(ctx, style_id)
		return
	# Drawn inside clip container at (16, 16, 208, 368); coordinates shifted by (-16, -16)
	ctx.push()
	ctx.translate(-16.0, -16.0)
	match style_id:
		"napoletane":
			var x: float = 0.0
			while x <= W:
				ctx.rect_fill(x, 0, 12, H, Color(1, 1, 1, 0.10))
				ctx.rect_fill(x + 20, 0, 2, H, Color(0.85, 0.15, 0.18, 0.55))
				x += 30.0
			var y: float = 0.0
			while y <= H:
				ctx.rect_fill(0, y, W, 12, Color(1, 1, 1, 0.10))
				ctx.rect_fill(0, y + 20, W, 2, Color(0.85, 0.15, 0.18, 0.55))
				y += 30.0
			x = 0.0
			while x <= W:
				y = 0.0
				while y <= H:
					ctx.rect_fill(x, y, 12, 12, Color(1, 1, 1, 0.12))
					y += 30.0
				x += 30.0
		"piacentine":
			var r: float = 16.0
			for i in range(-1, 13):
				for j in range(-1, 21):
					var px: float = float(i) * r * 1.25 + (0.0 if j % 2 == 0 else r * 0.625)
					var py: float = float(j) * r * 1.1
					ctx.circle_line(px, py, r, ca(P["gold"], 0.45), 2.0)
					ctx.circle_fill(px, py, 1.6, ca(P["goldL"], 0.7))
		"trevigiane":
			var dw: float = 24.0
			var dh: float = 36.0
			for i in range(-1, 12):
				for j in range(-1, 25):
					var px: float = float(i) * dw + (0.0 if j % 2 == 0 else dw * 0.5)
					var py: float = float(j) * dh * 0.5
					if (i + j) % 2 == 0:
						ctx.poly([px, py - dh * 0.5, px + dw * 0.5, py, px, py + dh * 0.5, px - dw * 0.5, py], Color(0.42, 0.18, 0.46))
					ctx.circle_fill(px, py - dh * 0.5, 1.8, ca(P["gold"], 0.8))
		_:
			var step: float = 26.0
			var back_d := Color(0.38, 0.05, 0.09)
			for i in range(-20, 21):
				ctx.line(float(i) * step, 0, float(i) * step + H, H, ca(P["gold"], 0.4), 1.5)
				ctx.line(float(i) * step + H, 0, float(i) * step, H, ca(P["gold"], 0.4), 1.5)
			for i in range(-20, 21):
				for j in range(-20, 21):
					var px: float = float(i + j) * step * 0.5
					var py: float = float(j - i) * step * 0.5
					if px > 0 and px < W and py > 0 and py < H:
						ctx.circle_fill(px, py, 2.0, ca(P["goldL"], 0.85))
						ctx.circle_fill(px + step * 0.5, py, 3.2, back_d)
						ctx.circle_line(px + step * 0.5, py, 3.2, ca(P["gold"], 0.7), 1.0)
	ctx.pop()


static func draw_flourish(ctx: DrawUtils.DrawCtx, x: float, y: float, sx: float, sy: float, c: Color) -> void:
	ctx.push()
	ctx.translate(x, y)
	ctx.scale(sx, sy)
	ctx.bezier([0, 0, 18, 0, 22, 10, 12, 14], c, 2.0)
	ctx.bezier([0, 0, 0, 18, 10, 22, 14, 12], c, 2.0)
	ctx.circle_fill(12, 14, 2.2, c)
	ctx.circle_fill(14, 12, 2.2, c)
	ctx.circle_fill(4, 4, 2.6, c)
	ctx.pop()


static func draw_back_fg(ctx: DrawUtils.DrawCtx, style_id: String) -> void:
	if not style_id in ["classico", "napoletane", "piacentine", "trevigiane"]:
		DeckPainterRegions.draw_back_fg(ctx, style_id)
		return
	match style_id:
		"napoletane":
			ctx.rect_line(12, 12, W - 24, H - 24, Color(0.96, 0.94, 0.88), 3.0, 10)
			ctx.rect_line(20, 20, W - 40, H - 40, P["gold"], 1.2, 6)
			ctx.ellipse_fill(W * 0.5, H * 0.5, 46, 30, Color(0.08, 0.12, 0.30))
			ctx.ellipse_line(W * 0.5, H * 0.5, 46, 30, Color(0.96, 0.94, 0.88), 2.5)
			ctx.ellipse_line(W * 0.5, H * 0.5, 40, 24, P["gold"], 1.0)
			draw_symbol(ctx, style_id, 2, W * 0.5, H * 0.5, 0.55)
		"piacentine":
			ctx.rect_line(12, 12, W - 24, H - 24, P["gold"], 3.0, 10)
			ctx.rect_line(20, 20, W - 40, H - 40, P["goldL"], 1.2, 6)
			draw_flourish(ctx, 24, 24, 1, 1, P["gold"])
			draw_flourish(ctx, W - 24, 24, -1, 1, P["gold"])
			draw_flourish(ctx, 24, H - 24, 1, -1, P["gold"])
			draw_flourish(ctx, W - 24, H - 24, -1, -1, P["gold"])
		"trevigiane":
			ctx.rect_line(12, 12, W - 24, H - 24, P["gold"], 3.0, 10)
			ctx.rect_line(20, 20, W - 40, H - 40, P["goldL"], 1.2, 6)
			ctx.circle_fill(W * 0.5, H * 0.5, 30, Color(0.18, 0.05, 0.20))
			ctx.circle_line(W * 0.5, H * 0.5, 30, P["gold"], 2.5)
			draw_symbol(ctx, style_id, 1, W * 0.5, H * 0.5, 0.55)
		_:
			for r in range(1, 9):
				ctx.rect_line(16 + r * 3, 16 + r * 3, W - 32 - r * 6, H - 32 - r * 6, Color(0.18, 0.0, 0.03, 0.06), 6.0, 8)
			ctx.rect_line(12, 12, W - 24, H - 24, P["gold"], 3.0, 10)
			ctx.rect_line(20, 20, W - 40, H - 40, P["goldL"], 1.2, 6)
			draw_flourish(ctx, 24, 24, 1, 1, P["gold"])
			draw_flourish(ctx, W - 24, 24, -1, 1, P["gold"])
			draw_flourish(ctx, 24, H - 24, 1, -1, P["gold"])
			draw_flourish(ctx, W - 24, H - 24, -1, -1, P["gold"])
			var cx: float = W * 0.5
			var cy: float = H * 0.5
			ctx.circle_fill(cx, cy, 66, Color(0.25, 0.02, 0.05))
			ctx.circle_line(cx, cy, 66, P["gold"], 3.0)
			ctx.circle_line(cx, cy, 60, P["goldL"], 1.0)
			for i in range(16):
				var a: float = (float(i) + 0.5) / 16.0 * TAU
				ctx.push()
				ctx.translate(cx, cy)
				ctx.rotate(a)
				ctx.ellipse_fill(48, 0, 9, 3.5, ca(P["gold"] if i % 2 == 0 else P["goldD"], 0.9))
				ctx.pop()
			draw_symbol(ctx, style_id, 1, cx, cy - 22, 0.5)
			draw_symbol(ctx, style_id, 2, cx + 22, cy, 0.5)
			draw_symbol(ctx, style_id, 3, cx, cy + 22, 0.5)
			draw_symbol(ctx, style_id, 4, cx - 22, cy, 0.5)
			for y in [62.0, H - 62.0]:
				ctx.ellipse_fill(cx, y, 42, 17, Color(0.25, 0.02, 0.05))
				ctx.ellipse_line(cx, y, 42, 17, P["gold"], 2.0)
				ctx.circle_fill(cx, y, 5, P["goldL"])
				ctx.circle_fill(cx, y, 2.5, P["red"])
				ctx.circle_fill(cx - 22, y, 3, P["gold"])
				ctx.circle_fill(cx + 22, y, 3, P["gold"])
				ctx.circle_fill(cx - 32, y, 2, ca(P["gold"], 0.8))
				ctx.circle_fill(cx + 32, y, 2, ca(P["gold"], 0.8))
