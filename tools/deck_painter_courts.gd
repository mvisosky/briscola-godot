class_name DeckPainterCourts
extends RefCounted
## Vector painters for court cards (Fante = 8, Cavallo = 9, Re = 10) across all 4 styles.

const P := DeckPainterSuits.P
const SUIT_COLOR := DeckPainterSuits.SUIT_COLOR


static func _head(ctx: DrawUtils.DrawCtx, x: float, y: float, r: float, beard: Color = Color(0, 0, 0, 0), outline: Color = P["skinD"]) -> void:
	ctx.circle_fill(x, y, r + 1.4, outline)
	ctx.circle_fill(x, y, r, P["skin"])
	ctx.circle_fill(x - r * 0.55, y + r * 0.3, r * 0.2, DeckPainterSuits.ca(P["red"], 0.25))
	ctx.circle_fill(x + r * 0.55, y + r * 0.3, r * 0.2, DeckPainterSuits.ca(P["red"], 0.25))
	ctx.circle_fill(x - r * 0.35, y - r * 0.1, 1.5, P["ink"])
	ctx.circle_fill(x + r * 0.35, y - r * 0.1, 1.5, P["ink"])
	ctx.line(x, y, x - 1.5, y + r * 0.3, P["skinD"], 1.2)
	if beard.a > 0.01:
		ctx.poly([x - r * 0.95, y + r * 0.15, x + r * 0.95, y + r * 0.15, x + r * 0.55, y + r * 1.35, x, y + r * 1.8, x - r * 0.55, y + r * 1.35], beard)
		ctx.ellipse_fill(x, y + r * 0.5, r * 0.3, r * 0.12, DeckPainterSuits.ca(P["redD"], 0.8))
	else:
		ctx.line(x - r * 0.25, y + r * 0.5, x + r * 0.25, y + r * 0.5, DeckPainterSuits.ca(P["redD"], 0.8), 1.2)


static func _banner(ctx: DrawUtils.DrawCtx, font: Font, text: String, sc: Color, paper: Color) -> void:
	var y: float = 318.0
	ctx.poly([34, y, 52, y, 52, y + 26, 34, y + 26], P["redD"])
	ctx.poly([206, y, 188, y, 188, y + 26, 206, y + 26], P["redD"])
	ctx.poly([34, y, 42, y + 13, 34, y + 26], paper)
	ctx.poly([206, y, 198, y + 13, 206, y + 26], paper)
	ctx.rect_fill(48, y - 4, 144, 30, sc, 3)
	ctx.rect_line(51, y - 1, 138, 24, P["goldL"], 1.5, 2)
	DrawUtils.draw_text_centered(ctx.ci, font, 16, text, Rect2(49, y - 2, 144, 24), Color(P["ink"].r, P["ink"].g, P["ink"].b, 0.5))
	DrawUtils.draw_text_centered(ctx.ci, font, 16, text, Rect2(48, y - 3, 144, 24), paper)


static func _panel(ctx: DrawUtils.DrawCtx, sc: Color, top_y: float = 40.0) -> void:
	ctx.rect_fill(34, top_y, 172, 312.0 - top_y, DeckPainterSuits.ca(sc, 0.16), 8)
	ctx.arc_fill(120, 150, 84, PI, TAU, DeckPainterSuits.ca(sc, 0.22), 30)
	ctx.rect_fill(36, 150, 168, 136, DeckPainterSuits.ca(sc, 0.22))
	for i in range(6):
		var c: Color = P["paperD"] if i % 2 == 0 else Color(0.8, 0.7, 0.55)
		ctx.rect_fill(35 + float(i) * 28.33, 286, 28.33, 25, DeckPainterSuits.ca(c, 0.9))
	ctx.rect_line(34, top_y, 172, 312.0 - top_y, P["goldD"], 2.0, 8)


# -------------------------------------------------------------------------
# 1. CLASSICO COURTS
# -------------------------------------------------------------------------
static func draw_full_classico(ctx: DrawUtils.DrawCtx, suit: int, rank: int, font_banner: Font, paper: Color) -> void:
	var sc := SUIT_COLOR[suit]
	_panel(ctx, sc, 40.0)
	match rank:
		8:
			_classico_fante(ctx, suit, sc)
			_banner(ctx, font_banner, "FANTE", sc, paper)
		9:
			_classico_cavallo(ctx, suit, sc)
			_banner(ctx, font_banner, "CAVALLO", sc, paper)
		10:
			_classico_re(ctx, suit, sc)
			_banner(ctx, font_banner, "RE", sc, paper)


static func _classico_fante(ctx: DrawUtils.DrawCtx, suit: int, sc: Color) -> void:
	var tunic: Color = [Color(), P["blue"], P["green"], P["red"], P["purple"]][suit]
	ctx.rect_fill(104, 230, 12, 56, P["ink"])
	ctx.rect_fill(124, 230, 12, 56, P["ink"])
	ctx.rect_fill(105, 232, 10, 50, sc)
	ctx.rect_fill(125, 232, 10, 50, P["goldL"])
	ctx.ellipse_fill(108, 287, 10, 4, P["ink"])
	ctx.ellipse_fill(132, 287, 10, 4, P["ink"])
	ctx.poly([96, 150, 144, 150, 156, 240, 84, 240], P["ink"])
	ctx.poly([98, 152, 142, 152, 153, 237, 87, 237], tunic)
	for x in range(92, 147, 8):
		ctx.rect_fill(x, 230, 4, 6, DeckPainterSuits.ca(P["goldL"], 0.8))
	ctx.rect_fill(92, 196, 56, 7, P["gold"])
	ctx.rect_fill(115, 195, 10, 9, P["goldD"])
	ctx.poly([104, 148, 136, 148, 128, 162, 112, 162], P["paper"])
	ctx.line(98, 160, 84, 210, tunic, 11.0)
	ctx.line(142, 160, 162, 140, tunic, 11.0)
	ctx.circle_fill(84, 213, 6, P["skin"])
	ctx.circle_fill(164, 136, 6, P["skin"])
	ctx.arc_fill(120, 126, 18, PI, TAU, P["woodD"])
	ctx.rect_fill(102, 124, 6, 16, P["woodD"])
	ctx.rect_fill(132, 124, 6, 16, P["woodD"])
	_head(ctx, 120, 130, 16)
	ctx.arc_fill(120, 124, 16, PI * 1.1, PI * 1.9, P["woodD"])
	ctx.ellipse_fill(118, 112, 22, 7, sc)
	ctx.arc_fill(118, 112, 15, PI, TAU, tunic)
	ctx.bezier([128, 106, 150, 90, 156, 72, 146, 58], P["paper"], 6.0)
	ctx.bezier([128, 106, 150, 90, 156, 72, 146, 58], P["red"], 2.0)
	DeckPainterSuits.draw_symbol(ctx, "classico", suit, 170, 108, 0.85)


static func _classico_cavallo(ctx: DrawUtils.DrawCtx, suit: int, sc: Color) -> void:
	var coat: Color = [Color(), Color(0.93, 0.90, 0.84), Color(0.55, 0.35, 0.20), Color(0.36, 0.30, 0.30), Color(0.75, 0.55, 0.35)][suit]
	var coat_d := Color(coat.r * 0.7, coat.g * 0.7, coat.b * 0.7)
	ctx.rect_fill(72, 238, 9, 46, coat_d)
	ctx.rect_fill(90, 240, 9, 44, coat_d)
	ctx.rect_fill(140, 240, 9, 44, coat_d)
	ctx.rect_fill(158, 236, 9, 40, coat_d)
	for x in [72, 90, 140, 158]:
		ctx.rect_fill(x - 1, 274 if x == 158 else 282, 11, 6, P["ink"])
	ctx.bezier([66, 212, 44, 220, 50, 252, 40, 270], P["ink"], 7.0)
	ctx.ellipse_fill(118, 224, 56, 26, coat_d)
	ctx.ellipse_fill(118, 222, 53, 23, coat)
	ctx.poly([148, 216, 170, 148, 192, 154, 178, 224], coat_d)
	ctx.poly([150, 214, 172, 150, 190, 156, 176, 222], coat)
	ctx.push()
	ctx.translate(186, 150)
	ctx.rotate(0.6)
	ctx.ellipse_fill(0, 10, 10, 22, coat_d)
	ctx.ellipse_fill(-0.5, 9, 8.5, 20.5, coat)
	ctx.circle_fill(-3, -2, 2, P["ink"])
	ctx.circle_fill(1, 26, 1.5, P["ink"])
	ctx.poly([-6, -14, -2, -26, 2, -12], coat_d)
	ctx.pop()
	for i in range(6):
		var mx: float = 168.0 - float(i) * 3.2
		var my: float = 148.0 + float(i) * 12.0
		ctx.line(mx, my, mx - 9, my + 6, P["ink"], 5.0)
	ctx.line(194, 170, 152, 182, P["redD"], 2.0)
	ctx.poly([92, 200, 140, 200, 136, 246, 96, 246], sc)
	ctx.line(96, 242, 136, 242, P["gold"], 2.0)
	for x in range(98, 135, 6):
		ctx.circle_fill(x, 246, 2, P["gold"])
	var cloak: Color = [Color(), P["blue"], P["red"], P["green"], P["purple"]][suit]
	ctx.rect_fill(108, 210, 10, 34, P["ink"])
	ctx.poly([100, 150, 132, 150, 138, 214, 96, 214], cloak)
	ctx.rect_fill(98, 196, 40, 5, P["gold"])
	ctx.line(130, 160, 150, 178, cloak, 9.0)
	ctx.line(102, 160, 88, 130, cloak, 9.0)
	ctx.circle_fill(152, 180, 5, P["skin"])
	ctx.circle_fill(87, 126, 5, P["skin"])
	_head(ctx, 116, 134, 14, P["woodD"])
	ctx.ellipse_fill(116, 121, 22, 5, P["ink"])
	ctx.poly([104, 121, 128, 121, 124, 102, 108, 102], sc)
	ctx.rect_fill(105, 115, 22, 4, P["gold"])
	DeckPainterSuits.draw_symbol(ctx, "classico", suit, 84, 96, 0.8)


static func _classico_re(ctx: DrawUtils.DrawCtx, suit: int, sc: Color) -> void:
	var robe: Color = [Color(), P["red"], P["purple"], P["blue"], P["green"]][suit]
	ctx.rect_fill(76, 112, 88, 140, P["goldD"], 10)
	ctx.rect_fill(80, 116, 80, 132, P["gold"], 8)
	ctx.rect_fill(86, 122, 68, 120, P["redD"], 6)
	ctx.circle_fill(78, 112, 6, P["gold"])
	ctx.circle_fill(162, 112, 6, P["gold"])
	ctx.poly([98, 150, 142, 150, 170, 286, 70, 286], P["ink"])
	ctx.poly([100, 152, 140, 152, 167, 284, 73, 284], robe)
	ctx.poly([114, 152, 126, 152, 130, 284, 110, 284], P["paper"])
	ctx.rect_fill(72, 272, 96, 13, P["paper"], 4)
	for y in range(166, 263, 14):
		ctx.rect_fill(118.5, y, 3, 5, P["ink"])
	for x in range(78, 163, 12):
		ctx.rect_fill(x, 276, 3, 5, P["ink"])
	ctx.line(100, 164, 86, 206, robe, 12.0)
	ctx.line(140, 164, 156, 204, robe, 12.0)
	ctx.circle_fill(86, 210, 6.5, P["skin"])
	ctx.circle_fill(156, 208, 6.5, P["skin"])
	ctx.ellipse_fill(120, 154, 30, 10, P["paper"])
	for x in range(96, 145, 9):
		ctx.rect_fill(x, 152, 2.5, 4, P["ink"])
	ctx.line(156, 150, 156, 262, P["goldD"], 4.0)
	ctx.line(156, 150, 156, 262, P["gold"], 2.5)
	ctx.circle_fill(156, 146, 6, P["gold"])
	ctx.circle_fill(156, 146, 3, P["red"])
	ctx.circle_fill(156, 208, 6.5, P["skin"])
	ctx.arc_fill(120, 128, 19, PI, TAU, P["paperD"])
	ctx.rect_fill(101, 126, 6, 14, P["paperD"])
	ctx.rect_fill(133, 126, 6, 14, P["paperD"])
	_head(ctx, 120, 130, 16, Color(0.82, 0.78, 0.70))
	ctx.poly([101, 118, 139, 118, 141, 98, 99, 98], P["goldD"])
	ctx.poly([102, 117, 138, 117, 138, 102, 102, 102], P["gold"])
	for i in range(4):
		var cx: float = 102.0 + float(i) * 9.0
		ctx.poly([cx, 103, cx + 4.5, 88, cx + 9, 103], P["gold"])
		ctx.circle_fill(cx + 4.5, 88, 2, P["goldL"])
	ctx.circle_fill(111, 110, 2.4, P["red"])
	ctx.circle_fill(129, 110, 2.4, P["red"])
	ctx.circle_fill(120, 110, 2.8, P["blue"])
	DeckPainterSuits.draw_symbol(ctx, "classico", suit, 84, 230, 0.75)


# -------------------------------------------------------------------------
# 2. NAPOLETANE COURTS (Spanish woodcut full-length, open ground, left-facing Cavallo, standing Re)
# -------------------------------------------------------------------------
static func draw_full_napoletane(ctx: DrawUtils.DrawCtx, suit: int, rank: int) -> void:
	var blk := P["inkBlack"]
	var crim := Color(0.84, 0.14, 0.14)
	var cob := Color(0.14, 0.30, 0.68)
	var gld := Color(0.95, 0.74, 0.16)
	var grn := Color(0.18, 0.56, 0.24)
	# Simple warm earthy ground strip (open card style, no enclosed box!)
	ctx.ellipse_fill(120, 326, 72, 11, Color(0.76, 0.68, 0.44))
	ctx.line(48, 324, 192, 324, blk, 2.0)
	match rank:
		8:
			# Spanish Doublet Fante
			var doublet := crim if suit % 2 == 1 else cob
			var trim := gld if suit % 2 == 1 else crim
			# Striped hose legs
			ctx.rect_fill(102, 238, 13, 84, blk)
			ctx.rect_fill(125, 238, 13, 84, blk)
			ctx.rect_fill(104, 240, 9, 78, gld)
			ctx.rect_fill(127, 240, 9, 78, crim)
			ctx.ellipse_fill(107, 321, 11, 5, blk)
			ctx.ellipse_fill(133, 321, 11, 5, blk)
			# Puffed Spanish breeches & doublet
			ctx.poly([90, 152, 150, 152, 162, 244, 78, 244], blk)
			ctx.poly([93, 155, 147, 155, 158, 241, 82, 241], doublet)
			ctx.rect_fill(86, 206, 68, 10, blk)
			ctx.rect_fill(88, 208, 64, 6, trim)
			# White Spanish ruffled collar
			ctx.ellipse_fill(120, 152, 24, 8, blk)
			ctx.ellipse_fill(120, 152, 21, 6, Color(0.98, 0.97, 0.94))
			# Arms: left on hip, right raised holding Napoletane suit
			ctx.line(92, 166, 74, 212, blk, 13.0)
			ctx.line(92, 166, 74, 212, doublet, 9.0)
			ctx.line(148, 166, 174, 132, blk, 13.0)
			ctx.line(148, 166, 174, 132, doublet, 9.0)
			ctx.circle_fill(74, 214, 6.5, blk)
			ctx.circle_fill(74, 214, 4.8, P["skin"])
			ctx.circle_fill(175, 130, 6.5, blk)
			ctx.circle_fill(175, 130, 4.8, P["skin"])
			# Head & Spanish feathered beret
			ctx.arc_fill(120, 126, 20, PI, TAU, blk)
			_head(ctx, 120, 130, 16.5, Color(0, 0, 0, 0), blk)
			ctx.ellipse_fill(116, 110, 26, 8, blk)
			ctx.ellipse_fill(116, 110, 23, 6, doublet)
			ctx.bezier([128, 105, 152, 86, 160, 68, 146, 56], blk, 6.5)
			ctx.bezier([128, 105, 152, 86, 160, 68, 146, 56], gld, 3.0)
			DeckPainterSuits.draw_symbol(ctx, "napoletane", suit, 176, 98, 0.92)
		9:
			# Left-facing prancing steed with Spanish morion rider!
			var horse := Color(0.94, 0.92, 0.88) if suit == 1 else (Color(0.68, 0.44, 0.24) if suit == 2 else (Color(0.32, 0.28, 0.30) if suit == 3 else Color(0.82, 0.64, 0.38)))
			var horse_d := Color(horse.r * 0.72, horse.g * 0.72, horse.b * 0.72)
			# Rear & raised front legs (facing LEFT)
			ctx.rect_fill(142, 246, 12, 74, blk)
			ctx.rect_fill(160, 244, 12, 76, blk)
			ctx.rect_fill(144, 248, 8, 70, horse_d)
			ctx.rect_fill(162, 246, 8, 72, horse)
			ctx.line(82, 246, 62, 294, blk, 12.0) # raised prancing foreleg
			ctx.line(82, 246, 62, 294, horse, 8.0)
			ctx.line(98, 250, 96, 320, blk, 12.0)
			ctx.line(98, 250, 96, 320, horse_d, 8.0)
			# Tail flowing right
			ctx.bezier([172, 222, 198, 226, 192, 260, 202, 284], blk, 8.0)
			ctx.bezier([172, 222, 198, 226, 192, 260, 202, 284], horse_d, 4.0)
			# Body & neck facing left
			ctx.ellipse_fill(124, 232, 56, 27, blk)
			ctx.ellipse_fill(124, 232, 53, 24, horse)
			ctx.poly([94, 220, 72, 148, 52, 154, 68, 232], blk)
			ctx.poly([92, 218, 72, 152, 55, 156, 70, 228], horse)
			ctx.push()
			ctx.translate(56, 154)
			ctx.rotate(-0.62)
			ctx.ellipse_fill(0, 10, 11, 22, blk)
			ctx.ellipse_fill(0, 10, 8.5, 19.5, horse)
			ctx.circle_fill(3, -1, 2.2, blk)
			ctx.pop()
			# Saddle cloth & bridle
			ctx.poly([102, 208, 150, 208, 146, 254, 106, 254], blk)
			ctx.poly([105, 210, 147, 210, 143, 251, 109, 251], crim if suit != 3 else cob)
			ctx.line(48, 174, 90, 188, crim, 2.5)
			# Flowing cloak + rider with Spanish morion helmet
			var cloak := cob if suit % 2 == 1 else crim
			ctx.poly([128, 160, 168, 184, 156, 222, 122, 206], blk)
			ctx.poly([130, 164, 164, 184, 154, 218, 124, 204], cloak)
			ctx.poly([106, 154, 140, 154, 144, 218, 104, 218], blk)
			ctx.poly([109, 157, 137, 157, 141, 215, 107, 215], grn if suit == 4 else gld)
			ctx.line(110, 168, 86, 184, cloak, 10.0)
			ctx.line(136, 164, 160, 134, cloak, 10.0)
			ctx.circle_fill(162, 130, 5.5, P["skin"])
			_head(ctx, 124, 138, 14.5, blk, blk)
			# Spanish morion crest helmet
			ctx.poly([102, 128, 146, 128, 136, 104, 124, 96, 112, 104], blk)
			ctx.poly([106, 126, 142, 126, 133, 107, 124, 100, 115, 107], P["steel"])
			DeckPainterSuits.draw_symbol(ctx, "napoletane", suit, 174, 96, 0.85)
		10:
			# Standing bearded Spanish Monarch Re
			var robe := crim if suit % 2 == 1 else cob
			ctx.poly([72, 156, 168, 156, 184, 318, 56, 318], blk)
			ctx.poly([76, 159, 164, 159, 179, 315, 61, 315], robe)
			# Gold tunic front & ermine border
			ctx.poly([104, 159, 136, 159, 144, 315, 96, 315], gld)
			ctx.rect_fill(60, 302, 120, 14, Color(0.98, 0.97, 0.94))
			for x in range(68, 174, 14):
				ctx.circle_fill(x, 309, 2.2, blk)
			# Ermine collar capelet
			ctx.ellipse_fill(120, 158, 36, 12, blk)
			ctx.ellipse_fill(120, 158, 33, 10, Color(0.98, 0.97, 0.94))
			for x in range(94, 148, 10):
				ctx.circle_fill(x, 158, 1.8, blk)
			# Left hand holds scepter down; right hand lifts suit aloft
			ctx.line(94, 168, 76, 224, robe, 13.0)
			ctx.line(146, 168, 172, 134, robe, 13.0)
			ctx.line(76, 156, 76, 316, blk, 5.0)
			ctx.line(76, 156, 76, 316, gld, 2.6)
			ctx.circle_fill(76, 150, 7, blk)
			ctx.circle_fill(76, 150, 5, gld)
			ctx.circle_fill(76, 226, 6.5, P["skin"])
			ctx.circle_fill(174, 130, 6.5, P["skin"])
			# Bearded king + tall imperial crown
			ctx.arc_fill(120, 128, 20, PI, TAU, blk)
			_head(ctx, 120, 130, 16.5, Color(0.24, 0.16, 0.10), blk)
			ctx.poly([99, 118, 141, 118, 144, 94, 130, 104, 120, 88, 110, 104, 96, 94], blk)
			ctx.poly([101, 116, 139, 116, 141, 98, 129, 107, 120, 92, 111, 107, 99, 98], gld)
			ctx.circle_fill(120, 86, 4.0, crim)
			DeckPainterSuits.draw_symbol(ctx, "napoletane", suit, 174, 96, 0.85)


# -------------------------------------------------------------------------
# 3. PIACENTINE COURTS (Two-headed mirrored Baroque figures)
# -------------------------------------------------------------------------
static func draw_half_piacentine(ctx: DrawUtils.DrawCtx, suit: int, rank: int) -> void:
	var sc := SUIT_COLOR[suit]
	var gld := P["gold"]
	var gldL := P["goldL"]
	var burg := Color(0.58, 0.08, 0.14)
	var prus := Color(0.14, 0.26, 0.52)
	var coat := burg if suit % 2 == 1 else prus

	match rank:
		8:
			# Plumed Baroque Musketeer/Cavalier Fante with white lace ruff
			ctx.poly([92, 148, 148, 148, 156, 202, 84, 202], P["ink"])
			ctx.poly([95, 150, 145, 150, 152, 200, 88, 200], coat)
			# Gold shoulder sash
			ctx.poly([100, 150, 116, 150, 146, 200, 130, 200], gld)
			# White fluted lace ruff collar
			ctx.ellipse_fill(120, 148, 24, 7.5, P["paperD"])
			ctx.ellipse_fill(120, 147, 22, 6, Color(0.99, 0.98, 0.95))
			# Raised arm holding suit
			ctx.line(146, 156, 166, 128, coat, 11.0)
			ctx.circle_fill(167, 125, 5.5, P["skin"])
			_head(ctx, 120, 126, 15, Color(0, 0, 0, 0))
			# Broad Cavalier plumed hat
			ctx.ellipse_fill(120, 110, 26, 6.5, P["ink"])
			ctx.poly([104, 110, 136, 110, 130, 92, 110, 92], coat)
			ctx.bezier([128, 96, 152, 82, 160, 68, 142, 62], P["paper"], 6.0)
			ctx.bezier([128, 96, 152, 82, 160, 68, 142, 62], gld, 2.5)
			DeckPainterSuits.draw_symbol(ctx, "piacentine", suit, 170, 96, 0.72)
		9:
			# Armored Baroque Knight on caparisoned charger with pennant
			var horse := Color(0.88, 0.85, 0.78) if suit % 2 == 1 else Color(0.56, 0.40, 0.30)
			var horse_d := Color(horse.r * 0.72, horse.g * 0.72, horse.b * 0.72)
			# Horse chest, neck, and proper head + muzzle + ears
			ctx.ellipse_fill(124, 198, 42, 16, horse_d)
			ctx.poly([144, 198, 164, 138, 184, 144, 172, 202], P["ink"])
			ctx.poly([146, 198, 165, 141, 181, 146, 170, 200], horse)
			ctx.push()
			ctx.translate(178, 142)
			ctx.rotate(0.55)
			ctx.ellipse_fill(0, 8, 9, 18, P["ink"])
			ctx.ellipse_fill(0, 8, 7.2, 16, horse)
			ctx.circle_fill(-2, -1, 1.8, P["ink"])
			ctx.poly([-5, -10, -1, -22, 3, -9], horse_d)
			ctx.pop()
			ctx.line(186, 160, 152, 172, P["redD"], 2.0)
			ctx.poly([96, 148, 138, 148, 144, 202, 92, 202], P["steelD"])
			ctx.poly([99, 150, 135, 150, 140, 200, 96, 200], P["steel"])
			ctx.line(102, 154, 80, 128, coat, 9.0)
			ctx.circle_fill(78, 124, 5, P["skin"])
			# Lance pennant
			ctx.line(76, 94, 76, 200, P["woodD"], 3.0)
			ctx.poly([76, 94, 50, 104, 76, 114], sc)
			_head(ctx, 118, 130, 14, P["woodD"])
			# Plumed knight helm
			ctx.arc_fill(118, 120, 17, PI, TAU, P["steelD"])
			ctx.bezier([118, 102, 104, 84, 88, 86, 82, 98], coat, 5.5)
			DeckPainterSuits.draw_symbol(ctx, "piacentine", suit, 166, 98, 0.65)
		10:
			# Baroque Wigged Sovereign with velvet cap inside crown + gold chain of office
			ctx.poly([88, 148, 152, 148, 166, 202, 74, 202], P["ink"])
			ctx.poly([91, 150, 149, 150, 162, 200, 78, 200], coat)
			# Gold chain of office
			for i in range(-3, 4):
				ctx.circle_fill(120 + i * 7.5, 166 - absf(float(i)) * 2.0, 3.2, gldL)
			ctx.ellipse_fill(120, 149, 28, 8, Color(0.98, 0.96, 0.90))
			# Curled white Baroque wig
			for wy in [120.0, 132.0, 142.0]:
				ctx.circle_fill(100, wy, 7.5, Color(0.90, 0.88, 0.82))
				ctx.circle_fill(140, wy, 7.5, Color(0.90, 0.88, 0.82))
			_head(ctx, 120, 126, 15.5, Color(0.86, 0.84, 0.78))
			# Velvet cap + fleur-de-lis crown
			ctx.arc_fill(120, 114, 16, PI, TAU, coat)
			ctx.poly([100, 114, 140, 114, 142, 95, 130, 104, 120, 88, 110, 104, 98, 95], gld)
			ctx.circle_fill(120, 88, 3.2, gldL)
			ctx.line(146, 156, 164, 126, coat, 10.0)
			ctx.circle_fill(166, 123, 5.5, P["skin"])
			DeckPainterSuits.draw_symbol(ctx, "piacentine", suit, 168, 96, 0.66)


# -------------------------------------------------------------------------
# 4. TREVIGIANE COURTS (Two-headed Venetian Renaissance + Doge corno ducale!)
# -------------------------------------------------------------------------
static func draw_half_trevigiane(ctx: DrawUtils.DrawCtx, suit: int, rank: int) -> void:
	var sep := P["inkSepia"]
	var teal := P["teal"]
	var crim := Color(0.76, 0.14, 0.14)
	var gld := Color(0.92, 0.70, 0.18)
	var mar := Color(0.90, 0.62, 0.12)

	match rank:
		8:
			# Venetian Gondolier / Page Fante with striped doublet & red berretta
			ctx.poly([92, 148, 148, 148, 156, 202, 84, 202], sep)
			ctx.poly([95, 150, 145, 150, 152, 200, 88, 200], teal if suit % 2 == 1 else crim)
			for sx in [104.0, 120.0, 136.0]:
				ctx.rect_fill(sx - 3, 152, 6, 48, Color(0.97, 0.95, 0.88))
			ctx.rect_fill(90, 186, 60, 7, gld)
			ctx.line(146, 156, 166, 128, crim, 10.0)
			ctx.circle_fill(167, 125, 5.5, P["skin"])
			_head(ctx, 120, 126, 15, Color(0, 0, 0, 0), sep)
			# Venetian red berretta cap
			ctx.poly([102, 114, 138, 114, 144, 96, 100, 98], sep)
			ctx.poly([104, 113, 136, 113, 141, 98, 103, 100], crim)
			DeckPainterSuits.draw_symbol(ctx, "trevigiane", suit, 170, 96, 0.70)
		9:
			# Venetian Condottiere Horseman with winged-crest helm
			var horse := Color(0.92, 0.88, 0.78) if suit % 2 == 0 else Color(0.58, 0.42, 0.28)
			var horse_d := Color(horse.r * 0.72, horse.g * 0.72, horse.b * 0.72)
			ctx.ellipse_fill(124, 198, 42, 16, horse_d)
			ctx.poly([144, 198, 164, 138, 184, 144, 172, 202], sep)
			ctx.poly([146, 198, 165, 141, 181, 146, 170, 200], horse)
			ctx.push()
			ctx.translate(178, 142)
			ctx.rotate(0.55)
			ctx.ellipse_fill(0, 8, 9, 18, sep)
			ctx.ellipse_fill(0, 8, 7.2, 16, horse)
			ctx.circle_fill(-2, -1, 1.8, sep)
			ctx.poly([-5, -10, -1, -22, 3, -9], horse_d)
			ctx.pop()
			ctx.line(186, 160, 152, 172, crim, 2.0)
			ctx.poly([96, 148, 138, 148, 144, 202, 92, 202], sep)
			ctx.poly([99, 150, 135, 150, 140, 200, 96, 200], teal if suit != 1 else crim)
			ctx.line(102, 154, 80, 128, mar, 9.0)
			ctx.circle_fill(78, 124, 5, P["skin"])
			_head(ctx, 118, 130, 14, P["woodD"], sep)
			# Winged Venetian crest helm
			ctx.arc_fill(118, 120, 16.5, PI, TAU, P["steel"])
			ctx.poly([104, 112, 86, 86, 112, 104], gld)
			ctx.poly([132, 112, 150, 86, 124, 104], gld)
			DeckPainterSuits.draw_symbol(ctx, "trevigiane", suit, 166, 98, 0.65)
		10:
			# VENETIAN DOGE wearing the iconic Corno Ducale & gold brocade mantle!
			var mantle := crim if suit % 2 == 1 else teal
			ctx.poly([84, 148, 156, 148, 168, 202, 72, 202], sep)
			ctx.poly([87, 150, 153, 150, 164, 200, 76, 200], mantle)
			# Gold brocade ermine capelet with Doge's buttons
			ctx.poly([92, 148, 148, 148, 156, 176, 84, 176], gld)
			for bx in [106.0, 120.0, 134.0]:
				ctx.circle_fill(bx, 164, 3.0, crim)
			# White linen camauro (Doge's coif) under the corno
			ctx.arc_fill(120, 126, 19.5, PI * 0.9, TAU + 0.3, Color(0.98, 0.97, 0.93))
			_head(ctx, 120, 128, 15, Color(0.84, 0.80, 0.72), sep)
			# Iconic curved Corno Ducale (Venetian Doge's horn-crown)
			ctx.poly([101, 116, 139, 116, 136, 94, 125, 76, 114, 92, 103, 98], sep)
			ctx.poly([103, 114, 137, 114, 134, 96, 125, 80, 116, 94, 105, 100], gld)
			ctx.rect_fill(101, 110, 38, 6, crim)
			ctx.circle_fill(111, 113, 2.0, P["goldL"])
			ctx.circle_fill(120, 113, 2.0, P["goldL"])
			ctx.circle_fill(129, 113, 2.0, P["goldL"])
			ctx.line(148, 156, 166, 126, mantle, 10.0)
			ctx.circle_fill(167, 123, 5.5, P["skin"])
			DeckPainterSuits.draw_symbol(ctx, "trevigiane", suit, 168, 96, 0.66)
