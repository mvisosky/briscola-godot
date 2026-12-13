class_name DeckPainter
extends Node2D
## Orchestrator Node2D that renders any card face, card back, suit icon, or app icon
## into a SubViewport using separate background, clipped middle, and foreground layers.

const W := 240.0
const H := 400.0
const P := DeckPainterSuits.P
const SUIT_COLOR := DeckPainterSuits.SUIT_COLOR

enum Mode { CARD_FACE, CARD_BACK, SUIT_ICON, APP_ICON }

var mode: int = Mode.CARD_FACE
var style_id: String = "classico"
var card_id: int = 1
var suit_id: int = 1

var _bg_layer: Node2D
var _clip_back: Control
var _clip_back_canvas: Node2D
var _clip_top: Control
var _clip_top_canvas: Node2D
var _clip_bot: Control
var _clip_bot_canvas: Node2D
var _fg_layer: Node2D

var _font: Font = ThemeDB.fallback_font


func _ready() -> void:
	_bg_layer = Node2D.new()
	add_child(_bg_layer)
	_bg_layer.draw.connect(_draw_bg)

	_clip_back = Control.new()
	_clip_back.position = Vector2(16, 16)
	_clip_back.size = Vector2(W - 32, H - 32)
	_clip_back.clip_contents = true
	add_child(_clip_back)
	_clip_back_canvas = Node2D.new()
	_clip_back.add_child(_clip_back_canvas)
	_clip_back_canvas.draw.connect(_draw_back_clipped)

	_clip_top = Control.new()
	_clip_top.position = Vector2(34, 40)
	_clip_top.size = Vector2(172, H * 0.5 - 40)
	_clip_top.clip_contents = true
	add_child(_clip_top)
	_clip_top_canvas = Node2D.new()
	_clip_top.add_child(_clip_top_canvas)
	_clip_top_canvas.draw.connect(_draw_double_top)

	_clip_bot = Control.new()
	_clip_bot.position = Vector2(34, H * 0.5)
	_clip_bot.size = Vector2(172, H * 0.5 - 40)
	_clip_bot.clip_contents = true
	add_child(_clip_bot)
	_clip_bot_canvas = Node2D.new()
	_clip_bot.add_child(_clip_bot_canvas)
	_clip_bot_canvas.draw.connect(_draw_double_bot)

	_fg_layer = Node2D.new()
	add_child(_fg_layer)
	_fg_layer.draw.connect(_draw_fg)


func request_render(p_mode: int, p_style: String, p_card: int = 1, p_suit: int = 1) -> void:
	mode = p_mode
	style_id = p_style
	card_id = p_card
	suit_id = p_suit
	var st := DeckPainterSuits.get_style(style_id)
	var is_double := (mode == Mode.CARD_FACE and Cards.rank(card_id) >= 8 and String(st["courts"]).begins_with("double_"))
	_clip_back.visible = (mode == Mode.CARD_BACK)
	_clip_top.visible = is_double
	_clip_bot.visible = is_double
	_bg_layer.queue_redraw()
	_clip_back_canvas.queue_redraw()
	_clip_top_canvas.queue_redraw()
	_clip_bot_canvas.queue_redraw()
	_fg_layer.queue_redraw()


func _draw_bg() -> void:
	var ctx := DrawUtils.DrawCtx.new(_bg_layer)
	if mode == Mode.CARD_BACK:
		DeckPainterSuits.draw_back_bg(ctx, style_id)
	elif mode == Mode.CARD_FACE:
		_draw_template(ctx)
		var r: int = Cards.rank(card_id)
		var st := DeckPainterSuits.get_style(style_id)
		if r == 1:
			DeckPainterSuits.draw_ace(ctx, style_id, Cards.suit(card_id), _font)
		elif r <= 7:
			DeckPainterSuits.draw_pips(ctx, style_id, Cards.suit(card_id), r)
		elif st["courts"] == "full":
			DeckPainterCourts.draw_full_classico(ctx, Cards.suit(card_id), r, _font, st["paper"])
		elif st["courts"] == "full_nap":
			DeckPainterCourts.draw_full_napoletane(ctx, Cards.suit(card_id), r)
		elif String(st["courts"]).begins_with("full_"):
			DeckPainterRegions.draw_full_court(ctx, style_id, Cards.suit(card_id), r, _font, st["paper"])
		else:
			# Two-headed court card backdrop
			var sc := DeckStyles.suit_color(style_id, Cards.suit(card_id))
			ctx.rect_fill(34, 40, 172, 320, DeckPainterSuits.ca(sc, 0.14), 8)
	elif mode == Mode.SUIT_ICON:
		DeckPainterSuits.draw_symbol(ctx, style_id, suit_id, 64.0, 64.0, 1.85)
	elif mode == Mode.APP_ICON:
		_draw_app_icon(ctx)


func _draw_back_clipped() -> void:
	if mode != Mode.CARD_BACK:
		return
	var ctx := DrawUtils.DrawCtx.new(_clip_back_canvas)
	DeckPainterSuits.draw_back_pattern_clipped(ctx, style_id)


func _draw_double_half(ctx: DrawUtils.DrawCtx, bottom: bool) -> void:
	var suit: int = Cards.suit(card_id)
	var r: int = Cards.rank(card_id)
	var st := DeckStyles.get_style(style_id)
	var sc := DeckStyles.suit_color(style_id, suit)
	var is_french := String(st.get("suit_system", "latin")) == "french"
	ctx.push()
	if bottom:
		ctx.translate(W - 34.0, H * 0.5)
		ctx.rotate(PI)
	else:
		ctx.translate(-34.0, -40.0)
	ctx.arc_fill(120, 150, 84, PI, TAU, DeckPainterSuits.ca(sc, 0.12), 30)
	var k: float = 1.15 if (r == 9 and not is_french) else 1.28
	var dx: float = -14.0 if (r == 9 and not is_french) else 0.0
	ctx.translate(120.0 + dx, H * 0.5)
	ctx.scale(k, k)
	ctx.translate(-120.0, -H * 0.5)
	if style_id == "trevigiane":
		DeckPainterCourts.draw_half_trevigiane(ctx, suit, r)
	elif style_id == "piacentine":
		DeckPainterCourts.draw_half_piacentine(ctx, suit, r)
	else:
		DeckPainterRegions.draw_half_court(ctx, style_id, suit, r)
	ctx.pop()


func _draw_double_top() -> void:
	if not _clip_top.visible:
		return
	var ctx := DrawUtils.DrawCtx.new(_clip_top_canvas)
	_draw_double_half(ctx, false)


func _draw_double_bot() -> void:
	if not _clip_bot.visible:
		return
	var ctx := DrawUtils.DrawCtx.new(_clip_bot_canvas)
	_draw_double_half(ctx, true)


func _draw_fg() -> void:
	var ctx := DrawUtils.DrawCtx.new(_fg_layer)
	if mode == Mode.CARD_BACK:
		DeckPainterSuits.draw_back_fg(ctx, style_id)
	elif mode == Mode.CARD_FACE:
		var st := DeckPainterSuits.get_style(style_id)
		var r: int = Cards.rank(card_id)
		var suit: int = Cards.suit(card_id)
		if r >= 8 and String(st["courts"]).begins_with("double_"):
			ctx.line(34, H * 0.5, 206, H * 0.5, P["goldD"], 2.5)
			ctx.line(34, H * 0.5 - 3, 206, H * 0.5 - 3, P["gold"], 1.0)
			ctx.line(34, H * 0.5 + 3, 206, H * 0.5 + 3, P["gold"], 1.0)
			if style_id == "triestine":
				var ctitle := "FANTE" if r == 8 else ("CAVALLO" if r == 9 else "RE")
				ctx.rect_fill(44, H * 0.5 - 12, W - 88, 24, st["paper"], 4)
				ctx.rect_line(44, H * 0.5 - 12, W - 88, 24, P["inkBlack"], 1.5, 4)
				DrawUtils.draw_text_centered(_fg_layer, _font, 15, ctitle, Rect2(44, H * 0.5 - 12, W - 88, 24), DeckStyles.suit_color(style_id, suit))
			else:
				DeckPainterSuits.draw_symbol(ctx, style_id, suit, 58, H * 0.5 - 26, 0.5)
				DeckPainterSuits.draw_symbol(ctx, style_id, suit, W - 58, H * 0.5 + 26, 0.5, PI)
			ctx.rect_line(34, 40, 172, 320, P["goldD"], 2.0, 8)
		_draw_indices(ctx)


func _draw_template(ctx: DrawUtils.DrawCtx) -> void:
	var st := DeckPainterSuits.get_style(style_id)
	var suit: int = Cards.suit(card_id)
	var sc := DeckStyles.suit_color(style_id, suit)
	var paper: Color = st["paper"]
	var paper_d: Color = st["paperD"]

	# Card rounded base
	ctx.rect_fill(0, 0, W, H, paper_d, 18)
	ctx.rect_fill(3, 3, W - 6, H - 6, paper, 16)

	# Seeded paper grain
	var rng := RandomNumberGenerator.new()
	rng.seed = card_id * 31 + style_id.hash()
	for _i in range(220):
		ctx.circle_fill(rng.randf_range(8, W - 8), rng.randf_range(8, H - 8), rng.randf_range(0.6, 1.7), Color(paper_d.r, paper_d.g, paper_d.b, rng.randf() * 0.5))

	# Warm center glow
	for r in range(6, 0, -1):
		ctx.ellipse_fill(W * 0.5, H * 0.5, 16.0 * r, 28.0 * r, Color(1.0, 0.98, 0.9, 0.055))

	match st["frame"]:
		"double":
			ctx.rect_line(12, 12, W - 24, H - 24, sc, 3.0, 10)
			ctx.rect_line(18, 18, W - 36, H - 36, P["goldD"], 1.2, 7)
			DeckPainterSuits.draw_flourish(ctx, 22, 22, 1, 1, P["goldD"])
			DeckPainterSuits.draw_flourish(ctx, W - 22, 22, -1, 1, P["goldD"])
			DeckPainterSuits.draw_flourish(ctx, 22, H - 22, 1, -1, P["goldD"])
			DeckPainterSuits.draw_flourish(ctx, W - 22, H - 22, -1, -1, P["goldD"])
		"pinta":
			# Authentic Spanish/Neapolitan pinta border: breaks on top/bottom!
			# Denari=0 breaks, Coppe=1 break, Spade=2 breaks, Bastoni=3 breaks
			var breaks: int = 0 if suit == 2 else (1 if suit == 1 else (2 if suit == 3 else 3))
			var blk := P["inkBlack"]
			var m: float = 11.0
			ctx.line(m, m, m, H - m, blk, 2.2)
			ctx.line(W - m, m, W - m, H - m, blk, 2.2)
			for by in [m, H - m]:
				if breaks == 0:
					ctx.line(m, by, W - m, by, blk, 2.2)
				else:
					var segs: int = breaks + 1
					var span: float = W - 2.0 * m
					var gap: float = 10.0
					var seg_w: float = (span - gap * float(breaks)) / float(segs)
					for i in range(segs):
						var sx: float = m + float(i) * (seg_w + gap)
						ctx.line(sx, by, sx + seg_w, by, blk, 2.2)
			ctx.rect_line(15, 15, W - 30, H - 30, DeckPainterSuits.ca(sc, 0.55), 1.0, 4)
		"single":
			ctx.rect_line(10, 10, W - 20, H - 20, DeckPainterSuits.ca(sc, 0.85), 2.2, 12)
			for cx in [16.0, W - 16.0]:
				for cy in [16.0, H - 16.0]:
					ctx.circle_fill(cx, cy, 2.5, P["goldD"])
		"thin":
			ctx.rect_line(10, 10, W - 20, H - 20, P["inkSepia"], 1.4, 12)
			ctx.rect_line(14, 14, W - 28, H - 28, DeckPainterSuits.ca(P["goldD"], 0.9), 1.1, 9)
		"double_thin", "alpine_double":
			var fc := Color(0.10, 0.44, 0.26) if st["frame"] == "double_thin" else Color(0.16, 0.46, 0.24)
			ctx.rect_line(10, 10, W - 20, H - 20, DeckPainterSuits.ca(fc, 0.85), 2.2, 12)
			ctx.rect_line(15, 15, W - 30, H - 30, P["goldD"], 1.1, 9)
		"single_terracotta":
			ctx.rect_line(11, 11, W - 22, H - 22, Color(0.72, 0.24, 0.14), 2.5, 10)
			ctx.rect_line(16, 16, W - 32, H - 32, Color(0.14, 0.30, 0.58), 1.0, 7)
		"adriatic":
			ctx.rect_line(10, 10, W - 20, H - 20, Color(0.10, 0.22, 0.46), 2.4, 8)
			ctx.rect_line(15, 15, W - 30, H - 30, DeckPainterSuits.ca(sc, 0.6), 1.0, 5)
		"bolognese":
			ctx.rect_line(10, 10, W - 20, H - 20, Color(0.68, 0.12, 0.14), 2.6, 12)
			ctx.rect_line(16, 16, W - 32, H - 32, P["gold"], 1.4, 9)
		"romagna":
			ctx.rect_line(12, 12, W - 24, H - 24, Color(0.12, 0.42, 0.42), 2.0, 10)
			ctx.rect_line(16, 16, W - 32, H - 32, DeckPainterSuits.ca(P["goldD"], 0.8), 1.0, 7)
		"savoy", "milan_thin", "genoa", "florentine":
			var fcol := Color(0.12, 0.24, 0.56) if st["frame"] == "savoy" else (Color(0.12, 0.40, 0.24) if st["frame"] == "milan_thin" else (Color(0.68, 0.12, 0.14) if st["frame"] == "genoa" else P["goldD"]))
			ctx.rect_line(10, 10, W - 20, H - 20, DeckPainterSuits.ca(fcol, 0.78), 1.8, 12)
			ctx.rect_line(15, 15, W - 30, H - 30, DeckPainterSuits.ca(sc, 0.35), 1.0, 9)
		"tyrol":
			ctx.rect_line(10, 10, W - 20, H - 20, Color(0.14, 0.42, 0.20), 2.8, 12)
			ctx.rect_line(15, 15, W - 30, H - 30, P["goldD"], 1.2, 9)


func _draw_indices(ctx: DrawUtils.DrawCtx) -> void:
	var st := DeckPainterSuits.get_style(style_id)
	var suit: int = Cards.suit(card_id)
	var rank: int = Cards.rank(card_id)
	var sys: String = String(st.get("suit_system", "latin"))
	var sc := DeckStyles.suit_color(style_id, suit)
	var label := str(rank)
	if sys == "french":
		label = "A" if rank == 1 else ("J" if rank == 8 else ("Q" if rank == 9 else ("K" if rank == 10 else str(rank))))
	elif sys == "german":
		label = "A" if rank == 1 else ("U" if rank == 8 else ("O" if rank == 9 else ("K" if rank == 10 else str(rank))))
	var paper: Color = st["paper"]

	var draw_one := func() -> void:
		match st["indices"]:
			"box":
				ctx.rect_fill(21, 22, 38, 70, paper, 6)
				ctx.rect_line(21, 22, 38, 70, DeckPainterSuits.ca(sc, 0.6), 1.0, 6)
				DrawUtils.draw_text_centered(_fg_layer, _font, 28, label, Rect2(16, 22, 48, 36), sc)
				DeckPainterSuits.draw_symbol(ctx, style_id, suit, 40, 73, 0.32)
			"corner":
				var col_idx := P["inkBlack"] if suit == 3 else sc
				DrawUtils.draw_text_centered(_fg_layer, _font, 36, label, Rect2(8, 12, 56, 42), col_idx)
				ctx.line(22, 54, 48, 54, col_idx, 2.2)
			"corner_serif":
				DrawUtils.draw_text_centered(_fg_layer, _font, 34, label, Rect2(10, 12, 52, 40), sc)
				ctx.circle_fill(36, 56, 2.6, sc)
			"boxed":
				ctx.rect_fill(20, 23, 38, 32, paper, 5)
				ctx.rect_line(20, 23, 38, 32, DeckPainterSuits.ca(sc, 0.6), 1.2, 5)
				DrawUtils.draw_text_centered(_fg_layer, _font, 22, label, Rect2(20, 23, 38, 32), sc)
			"diamond":
				var cx: float = 36.0
				var cy: float = 38.0
				ctx.poly([cx, cy - 18, cx + 18, cy, cx, cy + 18, cx - 18, cy], paper)
				ctx.polyline([cx, cy - 18, cx + 18, cy, cx, cy + 18, cx - 18, cy, cx, cy - 18], P["inkSepia"], 1.3)
				DrawUtils.draw_text_centered(_fg_layer, _font, 20, label, Rect2(cx - 18, cy - 14, 36, 28), sc)
			"roman_side":
				ctx.rect_fill(18, 20, 32, 36, paper, 6)
				ctx.rect_line(18, 20, 32, 36, DeckPainterSuits.ca(sc, 0.7), 1.2, 6)
				DrawUtils.draw_text_centered(_fg_layer, _font, 22, label, Rect2(18, 20, 32, 36), sc)
			"dual_bar":
				ctx.rect_fill(18, 18, 34, 52, paper, 5)
				ctx.rect_line(18, 18, 34, 52, DeckPainterSuits.ca(sc, 0.7), 1.2, 5)
				DrawUtils.draw_text_centered(_fg_layer, _font, 21, label, Rect2(18, 18, 34, 28), sc)
				DeckPainterSuits.draw_symbol(ctx, style_id, suit, 35, 56, 0.24)
			"french_corner", "german_corner":
				ctx.rect_fill(16, 17, 36, 58, paper, 6)
				ctx.rect_line(16, 17, 36, 58, DeckPainterSuits.ca(sc, 0.45), 1.0, 6)
				DrawUtils.draw_text_centered(_fg_layer, _font, 24, label, Rect2(16, 17, 36, 32), sc)
				DeckPainterSuits.draw_symbol(ctx, style_id, suit, 34, 59, 0.27)

	draw_one.call()
	ctx.push()
	ctx.translate(W, H)
	ctx.rotate(PI)
	draw_one.call()
	ctx.pop()


func _draw_app_icon(ctx: DrawUtils.DrawCtx) -> void:
	# 256x256 stylized felt + golden Asso di Denari crest icon
	ctx.rect_fill(0, 0, 256, 256, Color(0.04, 0.18, 0.10), 42)
	ctx.rect_line(6, 6, 244, 244, P["gold"], 6.0, 38)
	ctx.circle_fill(128, 128, 92, Color(0.08, 0.30, 0.17))
	ctx.circle_line(128, 128, 92, P["goldD"], 3.0)
	DeckPainterSuits.draw_symbol(ctx, "classico", 2, 128, 128, 3.1)
