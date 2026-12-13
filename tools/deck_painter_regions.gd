class_name DeckPainterRegions
extends RefCounted
## Vector painters for the 13 additional Italian regional playing card styles
## from Wikipedia's "Italian playing cards" (Northern Italian, Spanish, French, German).

const W := 240.0
const H := 400.0
const P := DrawUtils.PALETTE

const PIP_LAYOUTS := {
	2: [Vector2(120, 128), Vector2(120, 272)],
	3: [Vector2(120, 108), Vector2(120, 200), Vector2(120, 292)],
	4: [Vector2(84, 130), Vector2(156, 130), Vector2(84, 270), Vector2(156, 270)],
	5: [Vector2(84, 118), Vector2(156, 118), Vector2(120, 200), Vector2(84, 282), Vector2(156, 282)],
	6: [Vector2(84, 112), Vector2(156, 112), Vector2(84, 200), Vector2(156, 200), Vector2(84, 288), Vector2(156, 288)],
	7: [Vector2(84, 108), Vector2(156, 108), Vector2(120, 158), Vector2(84, 214), Vector2(156, 214), Vector2(84, 296), Vector2(156, 296)],
}


static func _stretch_y(y: float, e: float) -> float:
	return y - e * (29.0 - y) / 56.0


static func _ca(c: Color, a: float) -> Color:
	return DrawUtils.ca(c, a)


# =========================================================================
# SUIT SYMBOLS (around origin in approx -28..28 box)
# =========================================================================
static func draw_symbol(ctx: DrawUtils.DrawCtx, style_id: String, suit: int, ext: float = 0.0) -> void:
	var st := DeckStyles.get_style(style_id)
	var sys: String = String(st.get("suit_system", "latin"))
	if sys == "french":
		_draw_french_symbol(ctx, style_id, suit)
		return
	if sys == "german":
		_draw_german_symbol(ctx, suit)
		return
	if style_id in ["siciliane", "sarde", "romagnole"]:
		_draw_spanish_variant_symbol(ctx, style_id, suit, ext)
		return
	_draw_northern_italian_symbol(ctx, style_id, suit, ext)


# --- NORTHERN ITALIAN SUITS (bergamasche, bresciane, trentine, triestine, bolognesi) ---
static func _draw_northern_italian_symbol(ctx: DrawUtils.DrawCtx, style_id: String, suit: int, e: float) -> void:
	var sc := DeckStyles.suit_color(style_id, suit)
	var ink := P["inkBlack"] if style_id in ["bresciane", "triestine"] else P["inkSepia"]
	var accent := Color(0.10, 0.45, 0.28) if style_id == "bergamasche" else (Color(0.14, 0.30, 0.60) if style_id == "bresciane" else (Color(0.18, 0.48, 0.22) if style_id == "trentine" else (Color(0.12, 0.28, 0.52) if style_id == "triestine" else Color(0.72, 0.12, 0.14))))
	var gld := P["gold"]
	var gldL := P["goldL"]

	match suit:
		1: # Faceted Northern Italian chalice
			ctx.ellipse_fill(0, 27, 17, 5.5, ink)
			ctx.ellipse_fill(0, 26, 15, 4.0, gld)
			ctx.poly([-5, 2, 5, 2, 7, 25, -7, 25], ink)
			ctx.poly([-3.2, 2, 3.2, 2, 5, 24, -5, 24], gld)
			ctx.ellipse_fill(0, 12, 8.2, 4.4, ink)
			ctx.ellipse_fill(0, 11.5, 6.4, 3.0, accent)
			if style_id in ["bergamasche", "triestine"]:
				ctx.poly([-21, -22, 21, -22, 14, 0, 5, 4, -5, 4, -14, 0], ink)
				ctx.poly([-19, -21, 19, -21, 12.5, -1, 4, 3, -4, 3, -12.5, -1], gld)
				for fx in [-8.0, 0.0, 8.0]:
					ctx.line(fx * 1.4, -19, fx * 0.6, 1, accent if fx == 0.0 else ink, 1.8)
			else:
				ctx.arc_fill(0, -20, 21, 0.0, PI, ink, 26)
				ctx.arc_fill(0, -20, 19, 0.0, PI, gld, 26)
				ctx.rect_fill(-18, -14, 36, 5, accent)
			ctx.ellipse_fill(0, -21, 21, 5.0, ink)
			ctx.ellipse_fill(0, -21, 18, 3.2, sc)
			ctx.ellipse_line(0, -21, 20, 4.2, gldL, 0.9)
		2: # Ornate Northern Italian Denari
			ctx.circle_fill(0, 0, 25.5, ink)
			ctx.circle_fill(0, 0, 23.5, gld)
			var rays: int = 12 if style_id == "triestine" else 16
			for i in range(rays):
				var a: float = float(i) / float(rays) * TAU
				var col: Color = accent if i % 2 == 0 else gldL
				ctx.poly([cos(a - 0.12) * 8, sin(a - 0.12) * 8, cos(a) * 21.5, sin(a) * 21.5, cos(a + 0.12) * 8, sin(a + 0.12) * 8], col)
			if style_id == "bergamasche":
				var pts := PackedVector2Array()
				for i in range(8):
					var a := float(i) * PI * 0.25 + PI * 0.125
					pts.append(Vector2(cos(a) * 12.0, sin(a) * 12.0))
				ctx.ci.draw_colored_polygon(pts, accent)
				ctx.circle_fill(0, 0, 5.0, gldL)
			else:
				ctx.circle_fill(0, 0, 9.0, ink)
				ctx.circle_fill(0, 0, 7.2, accent)
				ctx.circle_fill(0, 0, 3.2, gldL)
		3: # Curved Italian saber / cutlass
			var len_b: float = 47.0 + e
			var L: Array = []
			var R: Array = []
			var N: int = 14
			var curve_amt: float = 11.5 if style_id in ["bergamasche", "triestine"] else 8.5
			for i in range(N + 1):
				var t: float = float(i) / float(N)
				var cx: float = curve_amt * sin(PI * t * 0.92)
				var cy: float = 13.0 - len_b * t
				var hw: float = maxf(0.0, 4.2 + 2.8 * t - 7.0 * pow(t, 8))
				L.append(Vector2(cx - hw, cy))
				R.append(Vector2(cx + hw, cy))
			var mk := func(sx: float, gr: float) -> PackedVector2Array:
				var pts := PackedVector2Array()
				for i in range(N + 1):
					var mx: float = (L[i].x + R[i].x) * 0.5
					var hw: float = (R[i].x - L[i].x) * 0.5 * sx + gr
					pts.append(Vector2(mx - hw, L[i].y))
				for i in range(N, -1, -1):
					var mx: float = (L[i].x + R[i].x) * 0.5
					var hw: float = (R[i].x - L[i].x) * 0.5 * sx + gr
					pts.append(Vector2(mx + hw, R[i].y))
				return pts
			DrawUtils.draw_concave_polygon(ctx.ci, mk.call(1.0, 1.5), ink)
			DrawUtils.draw_concave_polygon(ctx.ci, mk.call(1.0, 0.0), P["steel"])
			DrawUtils.draw_concave_polygon(ctx.ci, mk.call(0.45, -0.4), P["steelL"])
			ctx.rect_fill(-14, 12, 28, 5.5, ink, 2.0)
			ctx.rect_fill(-13, 12.8, 26, 3.8, gld, 1.5)
			ctx.rect_fill(-3.5, 17, 7, 11, accent)
			ctx.circle_fill(0, 31, 4.5, ink)
			ctx.circle_fill(0, 31, 3.0, gld)
		4: # Straight Italian ceremonial baton
			var y27: float = _stretch_y(-27.0, e)
			ctx.poly([-7.5, y27 + 2, 7.5, y27 + 2, 5.2, 28, -5.2, 28], ink)
			ctx.poly([-5.6, y27 + 3, 5.6, y27 + 3, 3.6, 27, -3.6, 27], P["wood"])
			ctx.rect_fill(-1.5, y27 + 4, 2.5, 22 - y27, P["woodL"])
			for by in [-15.0, 2.0, 17.0]:
				var yy: float = _stretch_y(by, e)
				ctx.rect_fill(-7.5, yy - 2.5, 15, 5, ink, 1.5)
				ctx.rect_fill(-6.5, yy - 1.5, 13, 3, gld if by == 2.0 else accent, 1.0)
			ctx.ellipse_fill(0, y27, 8.5, 4.2, ink)
			ctx.ellipse_fill(0, y27, 6.5, 2.6, gld)
			if style_id == "trentine":
				for side in [-1.0, 1.0]:
					ctx.push()
					ctx.translate(side * 6.5, _stretch_y(-12.0, e))
					ctx.rotate(side * -0.5)
					ctx.ellipse_fill(side * 4.5, 0, 5.5, 2.4, P["leafD"])
					ctx.ellipse_fill(side * 4.5, -0.3, 4.2, 1.5, P["leaf"])
					ctx.pop()


# --- SPANISH VARIANT SUITS (siciliane, sarde, romagnole) ---
static func _draw_spanish_variant_symbol(ctx: DrawUtils.DrawCtx, style_id: String, suit: int, e: float) -> void:
	var blk := P["inkBlack"]
	var accent := Color(0.14, 0.34, 0.68) if style_id == "siciliane" else (Color(0.68, 0.16, 0.14) if style_id == "sarde" else Color(0.12, 0.44, 0.44))
	var main_col := Color(0.92, 0.70, 0.16) if style_id != "romagnole" else Color(0.84, 0.62, 0.22)
	var trim := Color(0.82, 0.14, 0.14) if style_id != "romagnole" else Color(0.56, 0.10, 0.16)

	match suit:
		1:
			ctx.ellipse_fill(0, 27, 17, 5.2, blk)
			ctx.ellipse_fill(0, 26, 15, 3.8, main_col)
			ctx.poly([-5, 4, 5, 4, 8, 25, -8, 25], blk)
			ctx.poly([-3.5, 5, 3.5, 5, 6, 24, -6, 24], accent)
			ctx.arc_fill(0, -18, 20, 0.0, PI, blk, 26)
			ctx.arc_fill(0, -18, 18, 0.0, PI, main_col, 26)
			ctx.rect_fill(-16, -12, 32, 6, trim)
			if style_id == "siciliane":
				ctx.arc_fill(0, -19, 17, PI, TAU, trim, 20)
				ctx.circle_fill(0, -34, 3.5, main_col)
			ctx.ellipse_fill(0, -18, 20, 4.6, blk)
			ctx.ellipse_fill(0, -18, 17, 3.0, accent)
		2:
			ctx.circle_fill(0, 0, 25.5, blk)
			ctx.circle_fill(0, 0, 23.5, main_col)
			for i in range(12):
				var a := float(i) / 12.0 * TAU
				var col: Color = trim if i % 2 == 0 else accent
				ctx.poly([cos(a - 0.15) * 8, sin(a - 0.15) * 8, cos(a) * 21, sin(a) * 21, cos(a + 0.15) * 8, sin(a + 0.15) * 8], col)
			ctx.circle_fill(0, 0, 9.5, blk)
			ctx.circle_fill(0, 0, 7.6, P["paper"])
			ctx.circle_fill(0, 0, 4.2, trim)
		3:
			ctx.poly([0, -34 - e, 6.5, -22 - e, 6.5, 13, -6.5, 13, -6.5, -22 - e], blk)
			ctx.poly([0, -31 - e, 4.8, -21 - e, 4.8, 12, -4.8, 12, -4.8, -21 - e], P["steel"])
			ctx.poly([0, -31 - e, 4.8, -21 - e, 4.8, 12, 0, 12], P["steelD"])
			ctx.bezier([-16, 16, -8, 10, 8, 10, 16, 16], blk, 5.2)
			ctx.bezier([-16, 16, -8, 10, 8, 10, 16, 16], main_col, 2.8)
			ctx.rect_fill(-3.5, 14, 7, 13, accent)
			ctx.circle_fill(0, 30, 4.8, blk)
			ctx.circle_fill(0, 30, 3.2, trim)
		4:
			var y28: float = _stretch_y(-28.0, e)
			ctx.poly([-9.5, y28, 9.5, y28, 6.0, 29, -6.0, 29], blk)
			ctx.poly([-7.5, y28 + 1.5, 7.5, y28 + 1.5, 4.4, 27.5, -4.4, 27.5], Color(0.66, 0.42, 0.18))
			for by in [-15.0, 3.0, 18.0]:
				var yy: float = _stretch_y(by, e)
				ctx.rect_fill(-8.0, yy - 2.5, 16, 5, trim if by != 3.0 else accent, 1.5)
			ctx.ellipse_fill(0, y28, 9.5, 4.0, blk)
			ctx.ellipse_fill(0, y28, 7.2, 2.5, main_col)
			for side in [-1.0, 1.0]:
				ctx.circle_fill(side * 8.0, _stretch_y(-8.0 if side < 0 else 10.0, e), 3.0, blk)
				ctx.circle_fill(side * 8.0, _stretch_y(-8.0 if side < 0 else 10.0, e), 1.8, P["leaf"])


# --- FRENCH SUITS (piemontesi, lombarde, genovesi, toscane) ---
static func _draw_french_symbol(ctx: DrawUtils.DrawCtx, style_id: String, suit: int) -> void:
	var c: Color = DeckStyles.suit_color(style_id, suit)
	var hi: Color = _ca(Color(1.0, 0.85, 0.82), 0.38) if suit <= 2 else _ca(Color(0.55, 0.62, 0.78), 0.30)
	var border := P["inkSepia"] if style_id == "toscane" else c
	match suit:
		1: # Cuori / Heart
			var pts := PackedVector2Array()
			var segs := 28
			for i in range(segs):
				var t: float = float(i) / float(segs) * TAU
				var hx: float = 16.0 * pow(sin(t), 3) * 1.45
				var hy: float = -(13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t)) * 1.45 - 3.5
				pts.append(Vector2(hx, hy))
			DrawUtils.draw_concave_polygon(ctx.ci, pts, c)
			if style_id == "toscane":
				var ring := pts.duplicate()
				ring.append(pts[0])
				ctx.ci.draw_polyline(ring, border, 1.4, true)
			ctx.circle_fill(-8.0, -9.0, 4.2, hi)
		2: # Quadri / Diamond
			var dx: float = 19.0 if style_id != "toscane" else 20.5
			var dy: float = 25.0
			if style_id == "piemontesi" or style_id == "genovesi":
				# Slightly pinched Baroque rhombus
				ctx.poly([0, -dy, dx * 0.45, -dy * 0.4, dx, 0, dx * 0.45, dy * 0.4, 0, dy, -dx * 0.45, dy * 0.4, -dx, 0, -dx * 0.45, -dy * 0.4], c)
			else:
				ctx.poly([0, -dy, dx, 0, 0, dy, -dx, 0], c)
			ctx.poly([0, -dy * 0.65, dx * 0.55, 0, 0, dy * 0.65, -dx * 0.55, 0], hi)
			if style_id == "toscane":
				ctx.polyline([0, -dy, dx, 0, 0, dy, -dx, 0, 0, -dy], border, 1.4)
		3: # Picche / Spade
			var pts := PackedVector2Array()
			var segs := 28
			for i in range(segs):
				var t: float = float(i) / float(segs) * TAU
				var sx: float = 16.0 * pow(sin(t), 3) * 1.38
				var sy: float = (13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t)) * 1.35 - 4.0
				pts.append(Vector2(sx, sy))
			DrawUtils.draw_concave_polygon(ctx.ci, pts, c)
			ctx.poly([-2.5, 4, 2.5, 4, 10.5, 25, 0, 22, -10.5, 25], c)
			ctx.ellipse_fill(-6.5, -3.0, 3.2, 5.2, hi)
		4: # Fiori / Club
			ctx.circle_fill(0.0, -13.5, 10.8, c)
			ctx.circle_fill(-12.5, 5.5, 10.8, c)
			ctx.circle_fill(12.5, 5.5, 10.8, c)
			ctx.circle_fill(0.0, 1.0, 6.5, c)
			ctx.poly([-3.0, 4, 3.0, 4, 10.5, 26, 0, 23, -10.5, 26], c)
			ctx.circle_fill(-3.0, -15.5, 3.5, hi)


# --- GERMAN SUITS (salisburghesi: Cuori, Campane, Foglie, Ghiande) ---
static func _draw_german_symbol(ctx: DrawUtils.DrawCtx, suit: int) -> void:
	var blk := P["inkBlack"]
	match suit:
		1: # Alpine Heart (split dark/light crimson + gold pip)
			var pts := PackedVector2Array()
			for i in range(28):
				var t: float = float(i) / 28.0 * TAU
				var hx: float = 16.0 * pow(sin(t), 3) * 1.45
				var hy: float = -(13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t)) * 1.45 - 3.0
				pts.append(Vector2(hx, hy))
			DrawUtils.draw_concave_polygon(ctx.ci, pts, Color(0.84, 0.14, 0.14))
			var ring := pts.duplicate()
			ring.append(pts[0])
			ctx.ci.draw_polyline(ring, blk, 2.2, true)
			ctx.poly([-1.5, -14, 1.5, -14, 1.0, 20, -1.0, 20], Color(0.55, 0.06, 0.08))
			ctx.circle_fill(-9.0, -9.0, 3.5, P["goldL"])
		2: # Schellen / Hawk-Bell
			ctx.arc_line(0, -22, 6.0, PI, TAU, blk, 3.0, 12)
			ctx.circle_fill(0, 2, 22.5, blk)
			ctx.circle_fill(0, 2, 20.2, Color(0.95, 0.74, 0.18))
			ctx.arc_fill(-3, -1, 14.0, PI * 0.8, PI * 1.6, P["goldL"], 14)
			# Red equatorial belt & black clapper slit
			ctx.rect_fill(-20, -2, 40, 7, blk)
			ctx.rect_fill(-18.5, -0.5, 37, 4.2, Color(0.82, 0.16, 0.14))
			ctx.circle_fill(-9, 13, 3.6, blk)
			ctx.circle_fill(9, 13, 3.6, blk)
			ctx.rect_fill(-9, 11.8, 18, 2.6, blk)
		3: # Laub / Green Linden Leaf
			ctx.poly([0, 20, 3, 29, -3, 29], blk)
			var pts := PackedVector2Array([
				Vector2(0, -28), Vector2(12, -16), Vector2(21, -8), Vector2(18, 0),
				Vector2(22, 8), Vector2(14, 18), Vector2(0, 21),
				Vector2(-14, 18), Vector2(-22, 8), Vector2(-18, 0),
				Vector2(-21, -8), Vector2(-12, -16),
			])
			DrawUtils.draw_concave_polygon(ctx.ci, pts, Color(0.18, 0.56, 0.24))
			var ring := pts.duplicate()
			ring.append(pts[0])
			ctx.ci.draw_polyline(ring, blk, 2.2, true)
			ctx.line(0, -24, 0, 24, P["goldL"], 1.8)
			for vy in [-10.0, 0.0, 10.0]:
				ctx.line(0, vy, 13, vy - 7, P["goldL"], 1.2)
				ctx.line(0, vy, -13, vy - 7, P["goldL"], 1.2)
		4: # Eichel / Oak Acorn
			ctx.bezier([0, -18, 2, -26, 8, -28], blk, 3.5)
			ctx.ellipse_fill(0, 6, 15.5, 19.5, blk)
			ctx.ellipse_fill(0, 6, 13.5, 17.5, Color(0.68, 0.44, 0.20))
			ctx.ellipse_fill(-4.5, 7, 4.5, 11.0, Color(0.88, 0.68, 0.36))
			# Cross-hatched cupule cap
			ctx.arc_fill(0, -3, 18.0, PI, TAU, blk, 24)
			ctx.arc_fill(0, -3, 15.8, PI, TAU, Color(0.46, 0.30, 0.16), 24)
			for sx in [-10.0, -4.0, 2.0, 8.0]:
				ctx.line(sx, -16, sx + 4, -4, Color(0.24, 0.14, 0.08), 1.3)
				ctx.line(sx + 4, -16, sx, -4, Color(0.24, 0.14, 0.08), 1.3)
			ctx.rect_fill(-17.5, -5, 35, 4, blk)
			ctx.rect_fill(-15.5, -4, 31, 2, P["gold"])


# =========================================================================
# PIP CARDS (2..7)
# =========================================================================
static func draw_pips(ctx: DrawUtils.DrawCtx, style_id: String, suit: int, rank: int) -> void:
	var st := DeckStyles.get_style(style_id)
	var sys: String = String(st.get("suit_system", "latin"))
	if st["sheaf"] and suit >= 3:
		_draw_sheaf(ctx, style_id, suit, rank)
		return

	var s: float = 1.32 if rank <= 3 else 1.08
	if rank >= 6:
		s = 0.96
	if rank == 7:
		s = 0.88

	if sys == "german" and rank >= 3:
		# Connect German pips with subtle curved vine tendrils
		var vine := Color(0.22, 0.50, 0.24, 0.45)
		ctx.bezier([84, 130, 120, 200, 156, 270], vine, 2.2)
		ctx.bezier([156, 130, 120, 200, 84, 270], vine, 2.2)

	for pos in PIP_LAYOUTS[rank]:
		var rot: float = PI if (sys == "french" and pos.y > 210.0) else 0.0
		ctx.ellipse_fill(pos.x + 2.0, pos.y + 30.0 * s, 15.0 * s, 3.2 * s, Color(0, 0, 0, 0.08))
		ctx.push()
		ctx.translate(pos.x, pos.y)
		if rot != 0.0:
			ctx.rotate(rot)
		ctx.scale(s, s)
		draw_symbol(ctx, style_id, suit)
		ctx.pop()


static func _draw_sheaf(ctx: DrawUtils.DrawCtx, style_id: String, suit: int, n: int) -> void:
	var ext: float = 64.0
	var s: float = 1.20
	var spread: float = 0.17 * float(n - 1)
	if suit == 3:
		# Curved Northern Italian sabers interlocking around oval core
		var draw_sword := func(x: float, mirror: bool, down: bool, e: float) -> void:
			ctx.push()
			ctx.translate(x, 200.0)
			if down:
				ctx.rotate(PI)
			ctx.scale(-1.0 if mirror else 1.0, 1.0)
			ctx.scale(1.16, 1.16)
			ctx.translate(0.0, e * 1.16 * 0.5)
			draw_symbol(ctx, style_id, 3, e)
			ctx.pop()
		if n % 2 == 1:
			draw_sword.call(120.0, false, false, ext)
		for j in range(1, int(n / 2) + 1):
			var d: float = 24.0 * float(j) - (12.0 if n % 2 == 0 else 0.0)
			var down: bool = (j % 2) == (n % 2)
			var e: float = ext - 16.0 * float(j - 1)
			draw_sword.call(120.0 - d, not down, down, e)
			draw_sword.call(120.0 + d, down, down, e)
		if n % 2 == 0:
			var c_col := Color(0.14, 0.45, 0.28) if style_id == "bergamasche" else Color(0.74, 0.14, 0.16)
			for k in range(6):
				var a: float = float(k) / 6.0 * TAU
				ctx.circle_fill(120 + cos(a) * 6, 200 + sin(a) * 6, 3.0, c_col)
			ctx.circle_fill(120, 200, 3.2, P["goldL"])
		return

	# Crossed batons with regional center tie
	for i in range(1, n + 1):
		var a: float = 0.0 if n == 1 else (-spread + 2.0 * spread * float(i - 1) / float(n - 1))
		ctx.push()
		ctx.translate(120.0, 200.0)
		ctx.rotate(a)
		ctx.scale(s, s)
		ctx.translate(0.0, ext * s * 0.5)
		draw_symbol(ctx, style_id, suit, ext)
		ctx.pop()
	var tie_col := Color(0.10, 0.45, 0.28) if style_id == "bergamasche" else (Color(0.14, 0.30, 0.60) if style_id == "bresciane" else (Color(0.18, 0.50, 0.24) if style_id == "trentine" else (Color(0.12, 0.28, 0.52) if style_id == "triestine" else Color(0.72, 0.12, 0.14))))
	ctx.poly([105, 194, 135, 194, 131, 206, 109, 206], P["inkBlack"])
	ctx.poly([107, 195, 133, 195, 130, 205, 110, 205], tie_col)
	ctx.circle_fill(120, 200, 5.0, P["goldL"])


# =========================================================================
# ACES (unique centerpiece per style)
# =========================================================================
static func _draw_sym_at(ctx: DrawUtils.DrawCtx, style_id: String, suit: int, x: float, y: float, s: float, ext: float = 0.0) -> void:
	ctx.push()
	ctx.translate(x, y)
	ctx.scale(s, s)
	draw_symbol(ctx, style_id, suit, ext)
	ctx.pop()


static func draw_ace(ctx: DrawUtils.DrawCtx, style_id: String, suit: int, font: Font) -> void:
	var st := DeckStyles.get_style(style_id)
	var paper: Color = st["paper"]
	var sc := DeckStyles.suit_color(style_id, suit)
	var sys: String = String(st.get("suit_system", "latin"))

	if sys == "german":
		# Salisburghesi German Daus (Ace): twin suit emblems inside an alpine oak-and-scroll arch!
		ctx.rect_fill(34, 48, 172, 304, _ca(sc, 0.10), 14)
		ctx.rect_line(34, 48, 172, 304, P["inkBlack"], 2.0, 14)
		for side in [-1.0, 1.0]:
			for i in range(9):
				var ly: float = 76.0 + float(i) * 28.0
				ctx.push()
				ctx.translate(120 + side * 66.0, ly)
				ctx.rotate(side * -0.45)
				ctx.ellipse_fill(0, 0, 11, 5, P["leafD"])
				ctx.ellipse_fill(0, -0.5, 8.5, 3.2, P["leaf"])
				ctx.pop()
		_draw_sym_at(ctx, style_id, suit, 120, 130, 1.45)
		_draw_sym_at(ctx, style_id, suit, 120, 260, 1.45)
		DeckPainterSuits.draw_ribbon(ctx, font, "DAUS", 184, sc, paper)
		return

	if sys == "french":
		# Unique French-region Aces
		match style_id:
			"piemontesi":
				# Twin Savoy knots framing giant pip
				ctx.circle_line(120, 200, 86, Color(0.12, 0.24, 0.56), 2.0)
				for yk in [94.0, 306.0]:
					ctx.circle_line(106, yk, 10, P["goldD"], 2.4)
					ctx.circle_line(134, yk, 10, P["goldD"], 2.4)
					ctx.circle_fill(120, yk, 4.0, Color(0.12, 0.24, 0.56))
				_draw_sym_at(ctx, style_id, suit, 120, 200, 2.35)
			"lombarde":
				var pts := PackedVector2Array()
				for i in range(8):
					var a := float(i) * PI * 0.25 + PI * 0.125
					pts.append(Vector2(120.0 + cos(a) * 86.0, 200.0 + sin(a) * 86.0))
				ctx.ci.draw_colored_polygon(pts, _ca(Color(0.12, 0.40, 0.24), 0.12))
				pts.append(pts[0])
				ctx.ci.draw_polyline(pts, P["goldD"], 2.0, true)
				_draw_sym_at(ctx, style_id, suit, 120, 200, 2.35)
			"genovesi":
				# St. George cross shields top & bottom + rope ring
				ctx.circle_line(120, 200, 86, P["wood"], 4.0)
				ctx.circle_line(120, 200, 86, P["gold"], 1.4)
				for yc in [92.0, 308.0]:
					ctx.rect_fill(104, yc - 12, 32, 24, P["paper"], 3)
					ctx.rect_line(104, yc - 12, 32, 24, P["inkBlack"], 1.5, 3)
					ctx.rect_fill(117, yc - 10, 6, 20, P["red"])
					ctx.rect_fill(106, yc - 3, 28, 6, P["red"])
				_draw_sym_at(ctx, style_id, suit, 120, 200, 2.25)
			_: # toscane: Florentine Medici Giglio
				ctx.ellipse_fill(120, 200, 82, 114, _ca(sc, 0.08))
				ctx.ellipse_line(120, 200, 82, 114, P["goldD"], 1.8)
				for yg in [90.0, 310.0]:
					ctx.poly([120, yg - 14, 126, yg, 120, yg + 12, 114, yg], Color(0.68, 0.12, 0.16))
					ctx.bezier([116, yg + 2, 102, yg - 8, 106, yg + 10], Color(0.68, 0.12, 0.16), 3.0)
					ctx.bezier([124, yg + 2, 138, yg - 8, 134, yg + 10], Color(0.68, 0.12, 0.16), 3.0)
				_draw_sym_at(ctx, style_id, suit, 120, 200, 2.25)
		return

	if style_id == "romagnole":
		if suit == 2:
			# Authentic Romagnole bare Ace of Coins (historically empty circle for tax stamp!)
			ctx.circle_line(120, 200, 66, _ca(P["goldD"], 0.85), 2.2)
			ctx.circle_line(120, 200, 58, _ca(Color(0.12, 0.44, 0.44), 0.55), 1.4)
			for i in range(24):
				var a := float(i) / 24.0 * TAU
				ctx.circle_fill(120 + cos(a) * 62.0, 200 + sin(a) * 62.0, 1.5, P["goldD"])
			return
		_draw_sym_at(ctx, style_id, suit, 120, 184, 1.75 if suit >= 3 else 2.2, 42.0 if suit >= 3 else 0.0)
		DeckPainterSuits.draw_ribbon(ctx, font, "ROMAGNA", 294, sc, paper)
		return

	if style_id == "siciliane":
		if suit == 2:
			# Sicilian crowned Trinacria Eagle Ace of Coins
			var blk := P["inkBlack"]
			var gld := Color(0.95, 0.74, 0.16)
			var crim := Color(0.84, 0.14, 0.14)
			for side in [-1.0, 1.0]:
				ctx.poly([120, 175, 120 + side * 86, 126, 120 + side * 78, 166, 120 + side * 52, 198, 120 + side * 20, 206], blk)
				ctx.poly([120, 178, 120 + side * 76, 136, 120 + side * 70, 166, 120 + side * 46, 192, 120 + side * 20, 198], Color(0.14, 0.34, 0.68))
			ctx.poly([104, 246, 136, 246, 148, 300, 120, 312, 92, 300], crim)
			ctx.circle_fill(120, 112, 13, blk)
			ctx.circle_fill(120, 112, 10.5, gld)
			ctx.poly([104, 98, 136, 98, 138, 82, 126, 90, 120, 76, 114, 90, 102, 82], gld)
			ctx.circle_fill(120, 206, 48, paper)
			ctx.circle_line(120, 206, 48, blk, 2.5)
			_draw_sym_at(ctx, style_id, 2, 120, 206, 1.8)
			return
		for i in range(32):
			var a := float(i) / 32.0 * TAU
			ctx.poly([120, 200, 120 + cos(a - 0.05) * 90, 200 + sin(a - 0.05) * 90, 120 + cos(a + 0.05) * 90, 200 + sin(a + 0.05) * 90], _ca(Color(0.14, 0.34, 0.68) if i % 2 == 0 else P["gold"], 0.35))
		ctx.circle_fill(120, 200, 58, paper)
		ctx.circle_line(120, 200, 58, P["inkBlack"], 2.2)
		_draw_sym_at(ctx, style_id, suit, 120, 200 if suit != 3 else 216, 1.85 if suit != 3 else 1.55, 26.0 if suit == 3 else 0.0)
		return

	if style_id == "sarde":
		ctx.circle_fill(120, 200, 82, _ca(Color(0.68, 0.16, 0.14), 0.12))
		ctx.circle_line(120, 200, 82, P["inkBlack"], 2.0)
		ctx.circle_line(120, 200, 72, P["gold"], 1.5)
		_draw_sym_at(ctx, style_id, suit, 120, 194 if suit != 3 else 210, 1.9 if suit != 3 else 1.6, 28.0 if suit == 3 else 0.0)
		DeckPainterSuits.draw_ribbon(ctx, font, "SARDEGNA", 296, sc, paper)
		return

	# Northern Italian regional Aces (bergamasche, bresciane, trentine, triestine, bolognesi)
	var mot := "BERGAMO" if style_id == "bergamasche" else ("BRESCIA" if style_id == "bresciane" else ("TRENTO" if style_id == "trentine" else ("TRIESTE" if style_id == "triestine" else "LIBERTAS")))
	ctx.ellipse_fill(120, 190, 84, 114, _ca(sc, 0.10))
	ctx.ellipse_line(120, 190, 84, 114, P["goldD"], 1.8)
	ctx.ellipse_line(120, 190, 77, 107, _ca(sc, 0.45), 1.2)
	_draw_sym_at(ctx, style_id, suit, 120, 180 if suit < 3 else 210, 2.05 if suit < 3 else 1.45, 50.0 if suit >= 3 else 0.0)
	DeckPainterSuits.draw_ribbon(ctx, font, mot, 294, sc, paper)


# =========================================================================
# COURT CARDS (full-length single-headed + double-headed halves)
# =========================================================================
static func _head(ctx: DrawUtils.DrawCtx, x: float, y: float, r: float, beard: Color = Color(0, 0, 0, 0), outline: Color = P["skinD"]) -> void:
	ctx.circle_fill(x, y, r + 1.4, outline)
	ctx.circle_fill(x, y, r, P["skin"])
	ctx.circle_fill(x - r * 0.52, y + r * 0.28, r * 0.2, _ca(P["red"], 0.24))
	ctx.circle_fill(x + r * 0.52, y + r * 0.28, r * 0.2, _ca(P["red"], 0.24))
	ctx.circle_fill(x - r * 0.34, y - r * 0.1, 1.5, P["inkBlack"])
	ctx.circle_fill(x + r * 0.34, y - r * 0.1, 1.5, P["inkBlack"])
	ctx.line(x, y, x - 1.4, y + r * 0.28, P["skinD"], 1.1)
	if beard.a > 0.01:
		ctx.poly([x - r * 0.92, y + r * 0.15, x + r * 0.92, y + r * 0.15, x + r * 0.52, y + r * 1.32, x, y + r * 1.75, x - r * 0.52, y + r * 1.32], beard)
		ctx.ellipse_fill(x, y + r * 0.48, r * 0.28, r * 0.12, _ca(P["redD"], 0.85))
	else:
		ctx.line(x - r * 0.25, y + r * 0.48, x + r * 0.25, y + r * 0.48, _ca(P["redD"], 0.85), 1.2)


static func draw_full_court(ctx: DrawUtils.DrawCtx, style_id: String, suit: int, rank: int, font: Font, paper: Color) -> void:
	var blk := P["inkBlack"]
	var gld := P["gold"]
	var sys: String = String(DeckStyles.get_style(style_id).get("suit_system", "latin"))

	var pal_a := Color(0.68, 0.18, 0.14)
	var pal_b := Color(0.16, 0.32, 0.62)
	match style_id:
		"bresciane":
			pal_a = Color(0.74, 0.24, 0.14); pal_b = Color(0.14, 0.32, 0.58)
		"trentine":
			pal_a = Color(0.16, 0.44, 0.24); pal_b = Color(0.68, 0.16, 0.14)
		"siciliane":
			pal_a = Color(0.84, 0.16, 0.14); pal_b = Color(0.14, 0.36, 0.70)
		"sarde":
			pal_a = Color(0.72, 0.14, 0.14); pal_b = Color(0.72, 0.48, 0.12)
		"romagnole":
			pal_a = Color(0.12, 0.44, 0.44); pal_b = Color(0.56, 0.10, 0.16)
		"toscane":
			pal_a = Color(0.54, 0.12, 0.18); pal_b = Color(0.18, 0.40, 0.28)
		"salisburghesi":
			pal_a = Color(0.16, 0.48, 0.22); pal_b = Color(0.78, 0.16, 0.14)

	var tunic := pal_a if suit % 2 == 1 else pal_b
	var cloak := pal_b if suit % 2 == 1 else pal_a

	# Ground strip
	ctx.ellipse_fill(120, 326, 72, 10, _ca(tunic, 0.16))
	ctx.line(48, 324, 192, 324, blk, 1.8)

	if style_id == "salisburghesi":
		# Authentic German Unter (8: holds emblem LOW), Ober (9: holds emblem HIGH), Konig (10: seated crowned)
		if rank == 8 or rank == 9:
			var is_ober := (rank == 9)
			ctx.rect_fill(102, 238, 12, 82, blk)
			ctx.rect_fill(126, 238, 12, 82, blk)
			ctx.rect_fill(104, 240, 8, 78, cloak)
			ctx.rect_fill(128, 240, 8, 78, gld)
			ctx.poly([88, 154, 152, 154, 160, 244, 80, 244], blk)
			ctx.poly([91, 157, 149, 157, 156, 241, 84, 241], tunic)
			if is_ober:
				ctx.ellipse_fill(120, 156, 32, 10, Color(0.95, 0.92, 0.84))
			ctx.rect_fill(86, 206, 68, 8, gld)
			ctx.line(94, 166, 74, 212, cloak, 10.0)
			ctx.circle_fill(74, 215, 5.5, P["skin"])
			var hand_y: float = 128.0 if is_ober else 224.0
			ctx.line(146, 166, 174, hand_y, tunic, 10.0)
			ctx.circle_fill(175, hand_y, 5.5, P["skin"])
			ctx.arc_fill(120, 126, 19, PI, TAU, P["woodD"])
			_head(ctx, 120, 130, 16, P["woodD"] if is_ober else Color(0, 0, 0, 0), blk)
			# Feathered Tyrolean huntsman hat
			ctx.ellipse_fill(118, 112, 25, 7, blk)
			ctx.poly([104, 112, 134, 112, 128, 94, 110, 94], tunic)
			ctx.bezier([126, 102, 150, 86, 154, 68, 142, 60], paper, 5.5)
			ctx.bezier([126, 102, 150, 86, 154, 68, 142, 60], cloak, 2.2)
			_draw_sym_at(ctx, style_id, suit, 176, hand_y - 24.0, 0.85)
			DeckPainterCourts._banner(ctx, font, "OBER" if is_ober else "UNTER", tunic, paper)
			return

	match rank:
		8:
			# Fante (female figure for Siciliane, berritta wool cap for Sarde, etc.)
			var is_female := (style_id == "siciliane")
			ctx.rect_fill(102, 238, 12, 82, blk)
			ctx.rect_fill(126, 238, 12, 82, blk)
			ctx.rect_fill(104, 240, 8, 78, gld)
			ctx.rect_fill(128, 240, 8, 78, cloak)
			if is_female:
				ctx.poly([96, 152, 144, 152, 168, 304, 72, 304], blk)
				ctx.poly([99, 155, 141, 155, 164, 300, 76, 300], tunic)
				ctx.poly([106, 155, 134, 155, 140, 300, 100, 300], cloak)
				ctx.arc_fill(120, 126, 20, PI * 0.85, TAU + 0.4, Color(0.10, 0.08, 0.08))
				ctx.circle_fill(102, 142, 5.0, Color(0.10, 0.08, 0.08))
				ctx.circle_fill(138, 142, 5.0, Color(0.10, 0.08, 0.08))
				ctx.circle_fill(102, 139, 2.5, gld)
				ctx.circle_fill(138, 139, 2.5, gld)
			else:
				ctx.poly([90, 152, 150, 152, 158, 244, 82, 244], blk)
				ctx.poly([93, 155, 147, 155, 154, 241, 86, 241], tunic)
				ctx.rect_fill(86, 206, 68, 8, gld)
			ctx.line(94, 166, 74, 214, tunic, 11.0)
			ctx.line(146, 166, 174, 132, tunic, 11.0)
			ctx.circle_fill(74, 216, 5.5, P["skin"])
			ctx.circle_fill(175, 130, 5.5, P["skin"])
			_head(ctx, 120, 130, 16, Color(0, 0, 0, 0), blk)
			if not is_female:
				if style_id == "sarde":
					# Traditional Sardinian black wool berritta hanging to side
					ctx.poly([102, 120, 138, 120, 146, 94, 114, 96, 100, 110], blk)
				else:
					ctx.ellipse_fill(116, 110, 24, 7, blk)
					ctx.ellipse_fill(116, 110, 21, 5.2, cloak)
					ctx.bezier([128, 104, 152, 86, 156, 66, 142, 56], gld, 3.0)
			_draw_sym_at(ctx, style_id, suit, 174, 98, 0.85)
			if style_id == "toscane":
				DeckPainterCourts._banner(ctx, font, "FANTE", tunic, paper)
		9:
			if sys == "french":
				# Full-length Toscane Queen (Donna) in Florentine Medici gown!
				ctx.poly([94, 152, 146, 152, 178, 314, 62, 314], blk)
				ctx.poly([97, 155, 143, 155, 174, 311, 66, 311], tunic)
				ctx.poly([106, 155, 134, 155, 148, 311, 92, 311], P["paper"])
				ctx.ellipse_fill(120, 152, 26, 7, gld)
				ctx.line(94, 164, 74, 210, tunic, 10.0)
				ctx.line(146, 164, 172, 134, tunic, 10.0)
				ctx.circle_fill(74, 212, 5.5, P["skin"])
				ctx.circle_fill(174, 130, 5.5, P["skin"])
				ctx.arc_fill(120, 126, 19, PI, TAU, Color(0.45, 0.26, 0.14))
				_head(ctx, 120, 130, 15.5, Color(0, 0, 0, 0), blk)
				ctx.poly([104, 115, 136, 115, 132, 98, 120, 104, 108, 98], gld)
				ctx.circle_fill(120, 96, 3.0, cloak)
				_draw_sym_at(ctx, style_id, suit, 174, 98, 0.82)
				DeckPainterCourts._banner(ctx, font, "DONNA", tunic, paper)
			else:
				# Single-headed Cavalry Rider (Cavallo)
				var horse := Color(0.93, 0.90, 0.84) if suit == 1 else (Color(0.64, 0.42, 0.22) if suit == 2 else (Color(0.32, 0.28, 0.30) if suit == 3 else Color(0.80, 0.62, 0.36)))
				var horse_d := Color(horse.r * 0.72, horse.g * 0.72, horse.b * 0.72)
				for lx in [76, 94, 144, 162]:
					ctx.rect_fill(lx, 244, 10, 74, blk)
					ctx.rect_fill(lx + 1.5, 246, 7, 70, horse_d if lx < 120 else horse)
				ctx.ellipse_fill(118, 230, 55, 26, blk)
				ctx.ellipse_fill(118, 230, 52, 23, horse)
				ctx.poly([148, 216, 170, 148, 192, 154, 176, 224], blk)
				ctx.poly([150, 214, 170, 150, 188, 156, 174, 220], horse)
				ctx.push()
				ctx.translate(186, 150)
				ctx.rotate(0.6)
				ctx.ellipse_fill(0, 10, 10, 21, blk)
				ctx.ellipse_fill(0, 10, 8, 19, horse)
				ctx.pop()
				ctx.poly([96, 208, 144, 208, 140, 254, 100, 254], cloak)
				ctx.poly([102, 152, 138, 152, 142, 216, 100, 216], tunic)
				ctx.line(134, 164, 160, 134, tunic, 9.5)
				ctx.circle_fill(162, 130, 5.2, P["skin"])
				_head(ctx, 118, 136, 14.5, P["woodD"], blk)
				ctx.ellipse_fill(118, 122, 22, 6, blk)
				ctx.poly([106, 122, 130, 122, 126, 102, 110, 102], cloak)
				_draw_sym_at(ctx, style_id, suit, 82, 98, 0.82)
		10:
			# Standing Crowned King (Re / Konig)
			ctx.poly([72, 156, 168, 156, 184, 318, 56, 318], blk)
			ctx.poly([76, 159, 164, 159, 179, 315, 61, 315], tunic)
			ctx.poly([104, 159, 136, 159, 144, 315, 96, 315], gld)
			ctx.ellipse_fill(120, 158, 34, 11, paper)
			ctx.line(94, 168, 76, 224, tunic, 12.0)
			ctx.line(146, 168, 172, 134, tunic, 12.0)
			ctx.line(76, 154, 76, 316, gld, 3.2)
			ctx.circle_fill(76, 150, 5.5, cloak)
			ctx.circle_fill(76, 226, 6.0, P["skin"])
			ctx.circle_fill(174, 130, 6.0, P["skin"])
			ctx.arc_fill(120, 128, 19, PI, TAU, blk)
			_head(ctx, 120, 130, 16, Color(0.75, 0.72, 0.66), blk)
			ctx.poly([100, 116, 140, 116, 142, 92, 130, 102, 120, 86, 110, 102, 98, 92], gld)
			_draw_sym_at(ctx, style_id, suit, 174, 96, 0.85)
			if style_id == "toscane" or style_id == "salisburghesi":
				DeckPainterCourts._banner(ctx, font, "KONIG" if style_id == "salisburghesi" else "RE", tunic, paper)


static func draw_half_court(ctx: DrawUtils.DrawCtx, style_id: String, suit: int, rank: int) -> void:
	var sys: String = String(DeckStyles.get_style(style_id).get("suit_system", "latin"))
	var ink := P["inkBlack"]
	var gld := P["gold"]
	var c1 := Color(0.10, 0.44, 0.28)
	var c2 := Color(0.72, 0.14, 0.14)
	match style_id:
		"bergamasche": c1 = Color(0.10, 0.44, 0.28); c2 = Color(0.74, 0.16, 0.14)
		"triestine":   c1 = Color(0.12, 0.28, 0.56); c2 = Color(0.74, 0.14, 0.14)
		"bolognesi":   c1 = Color(0.72, 0.12, 0.14); c2 = Color(0.18, 0.30, 0.58)
		"piemontesi":  c1 = Color(0.12, 0.26, 0.58); c2 = Color(0.76, 0.14, 0.16)
		"lombarde":    c1 = Color(0.14, 0.44, 0.26); c2 = Color(0.62, 0.14, 0.20)
		"genovesi":    c1 = Color(0.76, 0.14, 0.14); c2 = Color(0.14, 0.26, 0.52)

	var coat := c1 if suit % 2 == 1 else c2
	var sash := c2 if suit % 2 == 1 else c1
	match rank:
		8:
			ctx.poly([92, 148, 148, 148, 156, 202, 84, 202], ink)
			ctx.poly([95, 150, 145, 150, 152, 200, 88, 200], coat)
			ctx.poly([102, 150, 118, 150, 146, 200, 130, 200], gld)
			ctx.line(146, 156, 166, 128, coat, 10.0)
			ctx.circle_fill(167, 125, 5.5, P["skin"])
			_head(ctx, 120, 126, 15, Color(0, 0, 0, 0), ink)
			ctx.ellipse_fill(120, 111, 24, 6, ink)
			ctx.poly([104, 111, 136, 111, 130, 94, 110, 94], sash)
			_draw_sym_at(ctx, style_id, suit, 170, 96, 0.68)
		9:
			if sys == "french":
				# Double-headed French Queen (Donna) wearing diadem + veil
				ctx.poly([90, 148, 150, 148, 160, 202, 80, 202], ink)
				ctx.poly([93, 150, 147, 150, 156, 200, 84, 200], coat)
				ctx.poly([110, 150, 130, 150, 136, 200, 104, 200], P["paper"])
				ctx.arc_fill(120, 124, 19, PI, TAU, Color(0.42, 0.24, 0.14))
				_head(ctx, 120, 126, 14.5, Color(0, 0, 0, 0), ink)
				ctx.poly([104, 112, 136, 112, 130, 94, 120, 102, 110, 94], gld)
				ctx.line(146, 156, 164, 128, coat, 9.0)
				ctx.circle_fill(165, 125, 5.0, P["skin"])
				ctx.circle_fill(165, 118, 4.0, sash)
				_draw_sym_at(ctx, style_id, suit, 170, 96, 0.66)
			else:
				# Double-headed Latin Cavallo
				var horse := Color(0.90, 0.87, 0.80) if suit % 2 == 1 else Color(0.58, 0.40, 0.28)
				ctx.ellipse_fill(124, 198, 42, 16, horse)
				ctx.poly([144, 198, 164, 138, 184, 144, 172, 202], ink)
				ctx.poly([146, 198, 165, 141, 181, 146, 170, 200], horse)
				ctx.poly([96, 148, 138, 148, 144, 202, 92, 202], coat)
				ctx.line(102, 154, 80, 128, sash, 9.0)
				ctx.circle_fill(78, 124, 5.0, P["skin"])
				_head(ctx, 118, 130, 14, P["woodD"], ink)
				ctx.arc_fill(118, 118, 16, PI, TAU, P["steelD"])
				_draw_sym_at(ctx, style_id, suit, 168, 96, 0.64)
		10:
			# Double-headed Sovereign Re
			ctx.poly([88, 148, 152, 148, 164, 202, 76, 202], ink)
			ctx.poly([91, 150, 149, 150, 160, 200, 80, 200], coat)
			ctx.ellipse_fill(120, 149, 28, 8, Color(0.98, 0.96, 0.90))
			_head(ctx, 120, 126, 15, Color(0.84, 0.80, 0.72), ink)
			ctx.poly([100, 114, 140, 114, 142, 92, 130, 102, 120, 86, 110, 102, 98, 92], gld)
			ctx.circle_fill(120, 86, 3.0, sash)
			ctx.line(146, 156, 164, 126, coat, 10.0)
			ctx.circle_fill(166, 123, 5.2, P["skin"])
			_draw_sym_at(ctx, style_id, suit, 168, 96, 0.66)


# =========================================================================
# CARD BACKS (13 bespoke regional designs)
# =========================================================================
static func _back_colors(style_id: String) -> Array[Color]:
	match style_id:
		"bergamasche":   return [Color(0.06, 0.24, 0.16), Color(0.10, 0.36, 0.24), P["gold"]]
		"bresciane":     return [Color(0.44, 0.14, 0.08), Color(0.62, 0.22, 0.12), Color(0.96, 0.90, 0.76)]
		"trentine":      return [Color(0.09, 0.24, 0.12), Color(0.14, 0.36, 0.18), Color(0.94, 0.94, 0.86)]
		"triestine":     return [Color(0.07, 0.16, 0.34), Color(0.12, 0.25, 0.48), Color(0.86, 0.22, 0.20)]
		"bolognesi":     return [Color(0.44, 0.06, 0.10), Color(0.62, 0.10, 0.14), Color(0.94, 0.74, 0.20)]
		"siciliane":     return [Color(0.08, 0.20, 0.46), Color(0.14, 0.30, 0.62), Color(0.96, 0.78, 0.20)]
		"sarde":         return [Color(0.32, 0.10, 0.08), Color(0.48, 0.16, 0.12), Color(0.90, 0.72, 0.26)]
		"romagnole":     return [Color(0.06, 0.24, 0.26), Color(0.10, 0.38, 0.38), P["goldL"]]
		"piemontesi":    return [Color(0.08, 0.15, 0.36), Color(0.14, 0.24, 0.54), Color(0.86, 0.88, 0.94)]
		"lombarde":      return [Color(0.06, 0.20, 0.12), Color(0.10, 0.30, 0.18), P["goldL"]]
		"genovesi":      return [Color(0.46, 0.06, 0.08), Color(0.66, 0.10, 0.12), Color(0.97, 0.95, 0.90)]
		"toscane":       return [Color(0.32, 0.05, 0.12), Color(0.48, 0.10, 0.18), P["gold"]]
		"salisburghesi": return [Color(0.10, 0.26, 0.14), Color(0.16, 0.38, 0.20), Color(0.95, 0.92, 0.82)]
		_:               return [Color(0.25, 0.10, 0.10), Color(0.40, 0.16, 0.16), P["gold"]]


static func draw_back_bg(ctx: DrawUtils.DrawCtx, style_id: String) -> void:
	var cols := _back_colors(style_id)
	ctx.rect_fill(0, 0, W, H, P["goldD"], 18)
	ctx.rect_fill(4, 4, W - 8, H - 8, cols[0], 15)
	ctx.rect_fill(16, 16, W - 32, H - 32, cols[1], 8)


static func draw_back_pattern_clipped(ctx: DrawUtils.DrawCtx, style_id: String) -> void:
	var cols := _back_colors(style_id)
	var acc := cols[2]
	ctx.push()
	ctx.translate(-16.0, -16.0)
	match style_id:
		"bergamasche", "lombarde":
			# Fine emerald/gold lattice + petal rosettes
			var step := 24.0
			for i in range(-18, 20):
				ctx.line(float(i) * step, 0, float(i) * step + H, H, _ca(acc, 0.36), 1.3)
				ctx.line(float(i) * step + H, 0, float(i) * step, H, _ca(acc, 0.36), 1.3)
			for x in range(24, 220, 36):
				for y in range(28, 380, 36):
					ctx.circle_fill(x, y, 3.2, _ca(acc, 0.55))
		"bresciane", "siciliane":
			# Tile mosaic 8-point stars / majolica tiles
			var ts := 36.0
			for ix in range(1, 7):
				for iy in range(1, 11):
					var px := float(ix) * ts
					var py := float(iy) * ts
					ctx.rect_line(px - 16, py - 16, 32, 32, _ca(acc, 0.45), 1.2)
					ctx.poly([px, py - 10, px + 10, py, px, py + 10, px - 10, py], _ca(acc, 0.35))
					ctx.circle_fill(px, py, 2.2, acc)
		"trentine", "salisburghesi":
			# Alpine check + snowflake/edelweiss florets
			var step := 28.0
			for ix in range(0, 10):
				for iy in range(0, 16):
					var px := float(ix) * step
					var py := float(iy) * step
					if (ix + iy) % 2 == 0:
						ctx.rect_fill(px, py, step, step, _ca(acc, 0.14))
					ctx.circle_fill(px + step * 0.5, py + step * 0.5, 2.4, _ca(acc, 0.6))
		"triestine", "piemontesi":
			# Naval / Savoy dotted grid
			for x in range(20, 224, 22):
				for y in range(20, 384, 22):
					ctx.circle_line(x, y, 7.5, _ca(acc, 0.42), 1.3)
					ctx.circle_fill(x, y, 2.0, _ca(acc, 0.7))
		"bolognesi":
			# Crimson & saffron chevron herringbone weave
			for y in range(0, 420, 18):
				for x in range(0, 240, 32):
					ctx.line(x, y, x + 16, y + 10, _ca(acc, 0.48), 2.0)
					ctx.line(x + 16, y + 10, x + 32, y, _ca(acc, 0.48), 2.0)
		"sarde":
			# Woven Sardinian tapestry zigzag bands
			for y in range(24, 380, 28):
				ctx.line(16, y, W - 16, y, _ca(acc, 0.35), 1.5)
				for x in range(20, 210, 20):
					ctx.poly([x, y - 6, x + 10, y + 6, x + 20, y - 6], _ca(acc, 0.45))
		"romagnole":
			# Byzantine radial gold weave
			for x in range(24, 220, 26):
				for y in range(24, 380, 26):
					ctx.rect_fill(x - 6, y - 6, 12, 12, _ca(acc, 0.22), 3)
					ctx.circle_fill(x, y, 2.2, _ca(acc, 0.65))
		"genovesi":
			# Crisp St. George cross grid
			for x in range(30, 220, 38):
				for y in range(30, 380, 38):
					ctx.rect_fill(x - 10, y - 2.5, 20, 5, _ca(acc, 0.42))
					ctx.rect_fill(x - 2.5, y - 10, 5, 20, _ca(acc, 0.42))
		_: # toscane
			# Medici dots & vertical stripes
			for x in range(24, 220, 26):
				ctx.line(x, 16, x, H - 16, _ca(acc, 0.25), 1.2)
				for y in range(26, 380, 30):
					ctx.poly([x, y - 6, x + 5, y, x, y + 6, x - 5, y], _ca(acc, 0.55))
	ctx.pop()


static func draw_back_fg(ctx: DrawUtils.DrawCtx, style_id: String) -> void:
	var cols := _back_colors(style_id)
	var acc := cols[2]
	ctx.rect_line(12, 12, W - 24, H - 24, acc, 2.8, 10)
	ctx.rect_line(20, 20, W - 40, H - 40, _ca(acc, 0.7), 1.2, 6)
	DeckPainterSuits.draw_flourish(ctx, 24, 24, 1, 1, acc)
	DeckPainterSuits.draw_flourish(ctx, W - 24, 24, -1, 1, acc)
	DeckPainterSuits.draw_flourish(ctx, 24, H - 24, 1, -1, acc)
	DeckPainterSuits.draw_flourish(ctx, W - 24, H - 24, -1, -1, acc)

	var cx := W * 0.5
	var cy := H * 0.5
	ctx.circle_fill(cx, cy, 42, cols[0])
	ctx.circle_line(cx, cy, 42, acc, 2.5)
	ctx.circle_line(cx, cy, 36, _ca(acc, 0.65), 1.0)
	_draw_sym_at(ctx, style_id, 2 if style_id != "toscane" else 1, cx, cy, 0.75)
