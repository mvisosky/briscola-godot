class_name PortraitNode
extends Node2D
## Opponent / partner illustrated vector portrait with smooth expression blending,
## points-spread mood tracking, natural blinking, breathing, plaque, and speech bubbles.

const P := DrawUtils.PALETTE

const EXPR := {
	"neutral":     { "raise": 0.0,   "tilt": 0.0,   "open": 1.0,  "lx": 0.0,  "ly": 0.0,  "curve": 0.1,   "mopen": 0.0 },
	"thinking":    { "raise": 0.55,  "tilt": -0.2,  "open": 0.9,  "lx": 0.8,  "ly": -0.8, "curve": -0.15, "mopen": 0.0 },
	"pleased":     { "raise": 0.3,   "tilt": 0.0,   "open": 0.72, "lx": 0.0,  "ly": 0.0,  "curve": 0.85,  "mopen": 0.15 },
	"annoyed":     { "raise": -0.35, "tilt": 0.95,  "open": 0.85, "lx": -0.3, "ly": 0.3,  "curve": -0.65, "mopen": 0.0 },
	"delighted":   { "raise": 0.65,  "tilt": -0.1,  "open": 0.5,  "lx": 0.0,  "ly": 0.0,  "curve": 1.05,  "mopen": 0.65 },
	"crestfallen": { "raise": 0.3,   "tilt": -0.95, "open": 0.8,  "lx": 0.0,  "ly": 0.8,  "curve": -0.85, "mopen": 0.1 },
}
const KEYS: Array[String] = ["raise", "tilt", "open", "lx", "ly", "curve", "mopen"]

const CAST4 := {
	"easy":   { 2: "easy",   3: "hard",   4: "medium" },
	"medium": { 2: "medium", 3: "insane", 4: "easy" },
	"hard":   { 2: "hard",   3: "medium", 4: "insane" },
	"insane": { 2: "insane", 3: "easy",   4: "hard" },
}
const SHORT := { "easy": "Nonna", "medium": "Beppe", "hard": "Professore", "insane": "Conte" }

const CHARS := {
	"easy": {
		"name": "Nonna Rosa", "blurb": "Plays mostly at random",
		"bg": Color(0.55, 0.24, 0.30), "skin": Color(0.97, 0.82, 0.71), "skinD": Color(0.80, 0.60, 0.50),
		"eye": Color(0.35, 0.25, 0.15), "brow": Color(0.78, 0.78, 0.80), "browW": 2.2,
		"base": { "curve": 0.25 }, "mouthY": 18.0, "nose": 1.0, "skew": 0.0, "browR": 0.0,
		"lines": {
			"start": ["Mangia, mangia... I mean, play!", "Come, sit with Nonna."],
			"bigWin": ["Oh! Grazie, caro.", "Nonna keeps these."],
			"bigLoss": ["Bravo, tesoro!", "Ah, you take after me."],
			"briscola": ["Briscola, amore!", "Sorry, caro... briscola!"],
			"gameWon": ["Nonna still has it!"],
			"gameLost": ["Bravissimo! Now eat something."],
		},
	},
	"medium": {
		"name": "Zio Beppe", "blurb": "Plays sensible, solid cards",
		"bg": Color(0.33, 0.38, 0.20), "skin": Color(0.90, 0.70, 0.55), "skinD": Color(0.72, 0.50, 0.38),
		"eye": Color(0.25, 0.18, 0.10), "brow": Color(0.15, 0.12, 0.10), "browW": 4.0,
		"base": { "curve": 0.05 }, "mouthY": 20.0, "nose": 1.35, "skew": 0.0, "browR": 0.0,
		"lines": {
			"start": ["Allora, let's play!", "Deal 'em, nipote!"],
			"bigWin": ["Ecco fatto!", "Into the pile it goes!"],
			"bigLoss": ["Mannaggia...", "Eh, beginner's luck."],
			"briscola": ["Briscola!", "Ha! Briscola!"],
			"gameWon": ["Espresso's on you!"],
			"gameLost": ["Bah! Lucky cards."],
		},
	},
	"hard": {
		"name": "Il Professore", "blurb": "Counts every card played",
		"bg": Color(0.18, 0.28, 0.42), "skin": Color(0.95, 0.83, 0.73), "skinD": Color(0.78, 0.60, 0.50),
		"eye": Color(0.20, 0.32, 0.45), "brow": Color(0.85, 0.85, 0.85), "browW": 3.2,
		"base": { "curve": -0.05, "tilt": 0.15 }, "mouthY": 18.0, "nose": 1.0, "skew": 0.0, "browR": 0.0,
		"lines": {
			"start": ["Shall we begin?", "A fine game of probability."],
			"bigWin": ["As calculated.", "Precisely."],
			"bigLoss": ["Hmm. Unexpected.", "Interesting choice."],
			"briscola": ["Briscola. Elementary.", "Briscola, of course."],
			"gameWon": ["Probability favors the prepared."],
			"gameLost": ["A statistical anomaly."],
		},
	},
	"insane": {
		"name": "Il Conte", "blurb": "Reads your every move",
		"bg": Color(0.24, 0.09, 0.30), "skin": Color(0.94, 0.87, 0.83), "skinD": Color(0.76, 0.64, 0.60),
		"eye": Color(0.15, 0.10, 0.10), "brow": Color(0.08, 0.06, 0.08), "browW": 2.6,
		"base": { "curve": 0.15, "open": -0.12 }, "mouthY": 18.0, "nose": 1.0, "skew": 0.7, "browR": 0.45,
		"lines": {
			"start": ["I already know your hand.", "Shall we, my friend?"],
			"bigWin": ["Delizioso.", "How predictable."],
			"bigLoss": ["...Enjoy it while it lasts.", "A rare treat for you."],
			"briscola": ["Briscola, naturalmente.", "Did you forget the briscola?"],
			"gameWon": ["As foreseen."],
			"gameLost": ["Impossible!"],
		},
	},
}

var level: String = "medium"
var ch: Dictionary = CHARS["medium"]
var portrait_width: float = 114.0
var show_plaque: bool = false
var sub_text: String = ""
var live_claim_text: String = ""
var bubble_offset: Vector2 = Vector2(-68, 92)
var bubble_tail_offset: Vector2 = Vector2(0, 82)
var bubble_align_right: bool = false
## Phone portrait overrides (0 = use the landscape sizes).
var plaque_name_size: int = 0
var plaque_sub_size: int = 0
var claim_wrap_w: float = 0.0
var bubble_max_w: float = 0.0 # > 0: long quips shrink to fit this width instead of covering neighbours

var base_expr: String = "neutral"
var temp_expr: String = ""
var temp_t: float = 0.0
var cur: Dictionary = {}
var t: float = 0.0
var blink_in: float = 2.0
var blink_t: float = 0.0
var bubble: Dictionary = {} # { text, t, dur, talk }
var mood: float = 0.0
var mood_shown: float = 0.0
var momentum: float = 0.0
var end_said: bool = false
var _rng := RandomNumberGenerator.new()

var _oval_clip: Polygon2D
var _interior: Node2D
var _frame_node: Node2D
var _hud_node: Node2D


func _init(p_level: String = "medium") -> void:
	_rng.randomize()
	setup(p_level)


func setup(p_level: String) -> void:
	level = p_level if CHARS.has(p_level) else "medium"
	ch = CHARS[level]
	base_expr = "neutral"
	temp_expr = ""
	temp_t = 0.0
	cur = EXPR["neutral"].duplicate()
	t = _rng.randf() * 10.0
	blink_in = 1.0 + _rng.randf() * 3.0
	blink_t = 0.0
	bubble = {}
	mood = 0.0
	mood_shown = 0.0
	momentum = 0.0
	end_said = false
	if _oval_clip != null:
		_oval_clip.color = ch["bg"]


func _ready() -> void:
	var s: float = portrait_width / 120.0
	_oval_clip = Polygon2D.new()
	var oval_pts := DrawUtils.ellipse_points(Vector2.ZERO, 60.0, 70.0, 0.0, TAU, 36)
	oval_pts.remove_at(oval_pts.size() - 1)
	_oval_clip.polygon = oval_pts
	_oval_clip.color = ch["bg"]
	_oval_clip.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	_oval_clip.scale = Vector2(s, s)
	add_child(_oval_clip)

	_interior = Node2D.new()
	_oval_clip.add_child(_interior)
	_interior.draw.connect(_draw_interior)

	_frame_node = Node2D.new()
	_frame_node.scale = Vector2(s, s)
	add_child(_frame_node)
	_frame_node.draw.connect(_draw_frame)

	_hud_node = Node2D.new()
	add_child(_hud_node)
	_hud_node.draw.connect(_draw_plaque_and_bubble)


func set_portrait_width(w: float) -> void:
	portrait_width = w
	var s: float = portrait_width / 120.0
	if _oval_clip != null:
		_oval_clip.scale = Vector2(s, s)
	if _frame_node != null:
		_frame_node.scale = Vector2(s, s)


func char_name() -> String:
	return String(ch["name"])


static func blurb(p_level: String) -> String:
	var key := "CHAR_BLURB_" + p_level.to_upper()
	var tr_val := Locales.t(key)
	if tr_val == key:
		return String(CHARS.get(p_level, CHARS["medium"])["blurb"])
	return tr_val


static func quip_lines(p_level: String, ev_name: String) -> Array[String]:
	var src: Array = CHARS.get(p_level, CHARS["medium"])["lines"].get(ev_name, [])
	var out: Array[String] = []
	var ev_key := ""
	match ev_name:
		"start": ev_key = "START"
		"bigWin": ev_key = "BIG_WIN"
		"bigLoss": ev_key = "BIG_LOSS"
		"briscola": ev_key = "BRISCOLA"
		"gameWon": ev_key = "GAME_WON"
		"gameLost": ev_key = "GAME_LOST"
		_: ev_key = ev_name.to_upper()
	for i in range(src.size()):
		var key := "QUIP_%s_%s_%d" % [p_level.to_upper(), ev_key, i + 1]
		var tr_val := Locales.t(key)
		out.append(String(src[i]) if tr_val == key else tr_val)
	return out


func set_base(p_mood: String) -> void:
	base_expr = p_mood


func react(p_mood: String, dur: float = 2.0) -> void:
	temp_expr = p_mood
	temp_t = dur


func say(text: String, dur: float = 2.6) -> void:
	if not AppSettings.quips_enabled or text.is_empty():
		return
	if not bubble.is_empty() and bubble.get("talk", false) and float(bubble["t"]) < float(bubble["dur"]) - 0.4:
		return
	bubble = { "text": text, "t": 0.0, "dur": dur, "talk": false }


func talk(text: String, dur: float = 3.2) -> void:
	bubble = { "text": text, "t": 0.0, "dur": dur, "talk": true }


## Called after every trick with signed points opponent won (negative if human team won)
## and opponent's current score lead.
func trick(signed_pts: int, lead: int) -> void:
	momentum = clampf(momentum * 0.55 + float(signed_pts) / 21.0, -1.5, 1.5)
	var lead_term: float = clampf(float(lead) / 30.0, -1.0, 1.0)
	mood = clampf(0.65 * lead_term + 0.45 * momentum, -1.0, 1.0)


func _shape_mood(m: float) -> float:
	match level:
		"easy":
			return m * 0.75 if m >= 0.0 else m * 0.25
		"hard":
			return m * 0.45
		"insane":
			if m > -0.45:
				return 0.25 + m * 0.15
			return 0.1825 + (m + 0.45) / 0.55 * 1.1825
		_:
			return m


func event(ev_name: String, quiet: bool = false) -> void:
	var arr: Array[String] = quip_lines(level, ev_name)
	var pick: String = ""
	if not quiet and not arr.is_empty():
		pick = arr[_rng.randi_range(0, arr.size() - 1)]
	match ev_name:
		"start":
			say(pick, 2.8)
		"bigWin":
			react("pleased", 2.2)
			if _rng.randf() < 0.5:
				say(pick)
		"briscola":
			react("pleased", 2.2)
			if _rng.randf() < 0.8:
				say(pick)
		"bigLoss":
			react("annoyed", 2.2)
			if _rng.randf() < 0.5:
				say(pick)
		"gameWon", "gameLost":
			set_base("delighted" if ev_name == "gameWon" else "crestfallen")
			temp_expr = ""
			if not pick.is_empty() and not end_said:
				end_said = true
				say(pick, 4.0)


func _process(dt: float) -> void:
	t += dt
	if not temp_expr.is_empty():
		temp_t -= dt
		if temp_t <= 0.0:
			temp_expr = ""

	mood_shown += (_shape_mood(mood) - mood_shown) * minf(1.0, dt * 1.5)
	var target: Dictionary
	if not temp_expr.is_empty():
		target = EXPR[temp_expr]
	elif base_expr == "neutral" or base_expr == "thinking":
		target = {}
		var d: float = mood_shown
		var from_e: Dictionary = EXPR["neutral"]
		var to_e: Dictionary = EXPR["pleased"] if d >= 0.0 else EXPR["crestfallen"]
		var mt: float = absf(d) * 0.85
		for key in KEYS:
			target[key] = lerpf(float(from_e[key]), float(to_e[key]), mt)
		if base_expr == "thinking":
			var th: Dictionary = EXPR["thinking"]
			for key in KEYS:
				target[key] = lerpf(float(target[key]), float(th[key]), 0.7)
	else:
		target = EXPR.get(base_expr, EXPR["neutral"])

	var k: float = minf(1.0, dt * 7.0)
	for key in KEYS:
		cur[key] = lerpf(float(cur[key]), float(target[key]), k)

	if blink_t > 0.0:
		blink_t -= dt
	else:
		blink_in -= dt
		if blink_in <= 0.0:
			blink_t = 0.13
			blink_in = 2.2 + _rng.randf() * 3.5

	if not bubble.is_empty():
		bubble["t"] = float(bubble["t"]) + dt
		if float(bubble["t"]) > float(bubble["dur"]):
			bubble = {}

	if _interior != null:
		_interior.queue_redraw()
	if _hud_node != null:
		_hud_node.queue_redraw()


func _draw_interior() -> void:
	var ctx := DrawUtils.DrawCtx.new(_interior)
	for r in range(5, 0, -1):
		ctx.ellipse_fill(0, -10, 12.0 * r, 13.0 * r, Color(1, 0.95, 0.8, 0.035))

	var breathe: float = sin(t * 1.6) * 0.8
	var tilt_a: float = sin(t * 0.5) * 0.02
	if base_expr == "thinking" and temp_expr.is_empty():
		tilt_a += 0.07

	ctx.push()
	ctx.translate(0.0, 10.0 + breathe)
	ctx.scale(1.16, 1.16)
	_draw_char_back(ctx)
	_draw_char_body(ctx)
	ctx.rect_fill(-8, 22, 16, 18, ch["skinD"])
	ctx.push()
	ctx.translate(0.0, 34.0)
	ctx.rotate(tilt_a)
	ctx.translate(0.0, -34.0)
	_draw_face(ctx)
	_draw_char_front(ctx)
	_draw_char_hair(ctx)
	ctx.pop()
	ctx.pop()

	ctx.ellipse_line(0, 0, 58, 68, Color(0, 0, 0, 0.18), 10.0, 36)


func _draw_frame() -> void:
	var ctx := DrawUtils.DrawCtx.new(_frame_node)
	ctx.ellipse_line(0, 0, 62, 72, P["goldD"], 6.0, 36)
	ctx.ellipse_line(0, 0, 62, 72, P["gold"], 3.5, 36)
	ctx.ellipse_line(0, 0, 59, 69, P["goldL"], 1.0, 36)
	ctx.circle_fill(0, -73, 5, P["gold"])
	ctx.circle_fill(0, -73, 2.5, P["red"])
	for a in [PI * 0.25, PI * 0.75, PI * 1.25, PI * 1.75]:
		ctx.circle_fill(cos(a) * 62.0, sin(a) * 72.0, 2.6, P["gold"])


func _draw_face(ctx: DrawUtils.DrawCtx) -> void:
	var base: Dictionary = ch["base"]
	var curve_v: float = float(cur["curve"]) + float(base.get("curve", 0.0))
	var tilt: float = float(cur["tilt"]) + float(base.get("tilt", 0.0))
	var open: float = maxf(0.05, float(cur["open"]) + float(base.get("open", 0.0)))
	if blink_t > 0.0:
		open = 0.08
	var skin: Color = ch["skin"]
	var skin_d: Color = ch["skinD"]

	ctx.ellipse_fill(-26.5, 3, 5, 8, skin_d)
	ctx.ellipse_fill(26.5, 3, 5, 8, skin_d)
	ctx.ellipse_fill(-26, 3, 4, 7, skin)
	ctx.ellipse_fill(26, 3, 4, 7, skin)
	ctx.ellipse_fill(0, 0, 27.5, 32.5, skin_d)
	ctx.ellipse_fill(0, -0.5, 26.5, 31.5, skin)
	ctx.ellipse_fill(0, 20, 20, 9, DrawUtils.ca(skin_d, 0.25))
	ctx.ellipse_fill(0, 16, 21, 10, skin)
	ctx.ellipse_fill(-15, 9, 5.5, 3.5, Color(0.95, 0.45, 0.45, 0.18))
	ctx.ellipse_fill(15, 9, 5.5, 3.5, Color(0.95, 0.45, 0.45, 0.18))

	for s in [-1.0, 1.0]:
		var ex: float = s * 10.5
		var ey: float = -2.0
		var ry: float = 3.9 * open
		ctx.ellipse_fill(ex, ey, 5.6, maxf(0.4, ry), Color(0.98, 0.96, 0.92))
		if ry > 0.8:
			var ix: float = ex + float(cur["lx"]) * 2.3
			var iy: float = ey + float(cur["ly"]) * 1.3 * minf(1.0, open)
			ctx.ellipse_fill(ix, iy, 2.7, minf(2.7, ry), ch["eye"])
			ctx.ellipse_fill(ix, iy, 1.25, minf(1.25, ry * 0.5), Color(0.05, 0.03, 0.03))
			ctx.circle_fill(ix - 0.8, iy - 0.8, 0.7, Color(1, 1, 1, 0.9))
		ctx.bezier([ex - 5.8, ey + 0.3, ex, ey - ry * 2.0 - 0.4, ex + 5.8, ey + 0.3], Color(0.20, 0.12, 0.10), 1.3, 10)

	var brow_w: float = float(ch["browW"])
	var brow_c: Color = ch["brow"]
	var raise_v: float = float(cur["raise"])
	var brow_r: float = float(ch["browR"])
	for s in [-1.0, 1.0]:
		var by: float = -12.0 - raise_v * 3.0 - (brow_r * 3.0 if s > 0.0 else 0.0)
		var inner: float = by + tilt * 3.0
		var outer: float = by - tilt * 1.2 + 1.0
		ctx.bezier([s * 4.0, inner, s * 11.0, by - 1.8 - tilt * 0.4, s * 17.5, outer], brow_c, brow_w, 10)

	var ns: float = float(ch["nose"])
	ctx.bezier([-0.5, 1.0, -2.5 * ns, 8.0 * ns, -2.5 * ns, 10.0 * ns, 1.5, 11.0 * ns], skin_d, 1.3, 10)
	ctx.circle_fill(-3.0 * ns, 10.5 * ns, 0.8, skin_d)
	ctx.circle_fill(3.0 * ns, 10.5 * ns, 0.8, skin_d)

	var my: float = float(ch["mouthY"])
	var skew: float = float(ch["skew"])
	var c: float = clampf(curve_v, -1.2, 1.2)
	var ly_c: float = my - c * 3.5 + skew * 1.0
	var ry_c: float = my - c * 3.5 - skew * 3.0
	var cy_m: float = my + c * 2.6
	var ctrl_y: float = 2.0 * cy_m - (ly_c + ry_c) * 0.5
	var upper := DrawUtils.bezier_points([Vector2(-9, ly_c), Vector2(0, ctrl_y), Vector2(9, ry_c)], 12)
	var mopen: float = float(cur["mopen"])
	if mopen > 0.06:
		var lower := DrawUtils.bezier_points([Vector2(9, ry_c), Vector2(0, ctrl_y + mopen * 14.0), Vector2(-9, ly_c)], 12)
		var poly_pts := PackedVector2Array()
		poly_pts.append_array(upper)
		for i in range(1, lower.size() - 1):
			poly_pts.append(lower[i])
		DrawUtils.draw_concave_polygon(ctx.ci, poly_pts, Color(0.38, 0.08, 0.08))
		ctx.ci.draw_polyline(upper, Color(0.98, 0.96, 0.92), 1.6, true)
	ctx.ci.draw_polyline(upper, Color(0.62, 0.25, 0.22), 2.0, true)


func _draw_char_back(ctx: DrawUtils.DrawCtx) -> void:
	match level:
		"easy":
			ctx.circle_fill(0, -36, 12, Color(0.80, 0.80, 0.84))
			ctx.circle_line(0, -36, 12, Color(0.68, 0.68, 0.72), 1.0)
			ctx.arc_line(0, -36, 7, 0.4, 2.6, Color(0.68, 0.68, 0.72), 1.0)
			ctx.ellipse_fill(-23, -6, 8, 17, Color(0.80, 0.80, 0.84))
			ctx.ellipse_fill(23, -6, 8, 17, Color(0.80, 0.80, 0.84))
		"medium":
			ctx.ellipse_fill(-25, -4, 6, 11, Color(0.30, 0.28, 0.26))
			ctx.ellipse_fill(25, -4, 6, 11, Color(0.30, 0.28, 0.26))
		"hard":
			ctx.ellipse_fill(-25, -10, 8, 13, Color(0.90, 0.90, 0.90))
			ctx.ellipse_fill(25, -10, 8, 13, Color(0.90, 0.90, 0.90))
			ctx.ellipse_fill(-29, -16, 5, 6, Color(0.90, 0.90, 0.90))
			ctx.ellipse_fill(29, -16, 5, 6, Color(0.90, 0.90, 0.90))
		"insane":
			ctx.poly([-50, 66, -38, 0, -12, 44], Color(0.08, 0.05, 0.08))
			ctx.poly([50, 66, 38, 0, 12, 44], Color(0.08, 0.05, 0.08))
			ctx.poly([-45, 62, -37, 8, -16, 44], Color(0.62, 0.08, 0.12))
			ctx.poly([45, 62, 37, 8, 16, 44], Color(0.62, 0.08, 0.12))


func _draw_char_body(ctx: DrawUtils.DrawCtx) -> void:
	match level:
		"easy":
			ctx.ellipse_fill(0, 74, 54, 34, Color(0.28, 0.20, 0.38))
			ctx.poly([-56, 52, -16, 34, 0, 62, -40, 80], Color(0.74, 0.46, 0.30))
			ctx.poly([56, 52, 16, 34, 0, 62, 40, 80], Color(0.74, 0.46, 0.30))
			for i in range(6):
				ctx.circle_fill(-50 + i * 7.0, 58 + i * 3.4, 1.4, Color(0.90, 0.70, 0.40))
				ctx.circle_fill(50 - i * 7.0, 58 + i * 3.4, 1.4, Color(0.90, 0.70, 0.40))
			for i in range(-4, 5):
				ctx.circle_fill(i * 3.4, 34 + i * i * 0.25, 1.6, Color(0.97, 0.95, 0.90))
		"medium":
			ctx.ellipse_fill(0, 74, 54, 34, Color(0.95, 0.94, 0.90))
			ctx.poly([-54, 60, -10, 36, -4, 72, -6, 110, -50, 100], Color(0.42, 0.26, 0.14))
			ctx.poly([54, 60, 10, 36, 4, 72, 6, 110, 50, 100], Color(0.42, 0.26, 0.14))
			ctx.circle_fill(-6, 62, 1.6, Color(0.85, 0.75, 0.45))
			ctx.circle_fill(-6, 72, 1.6, Color(0.85, 0.75, 0.45))
			ctx.poly([-10, 36, 10, 36, 0, 52], Color(0.95, 0.94, 0.90))
		"hard":
			ctx.ellipse_fill(0, 74, 54, 34, Color(0.40, 0.36, 0.30))
			ctx.poly([-12, 36, -26, 46, -16, 60, -4, 64], Color(0.30, 0.27, 0.22))
			ctx.poly([12, 36, 26, 46, 16, 60, 4, 64], Color(0.30, 0.27, 0.22))
			ctx.poly([-11, 36, 11, 36, 0, 62], Color(0.96, 0.95, 0.92))
			ctx.poly([0, 40, -10, 35, -10, 45], Color(0.70, 0.12, 0.14))
			ctx.poly([0, 40, 10, 35, 10, 45], Color(0.70, 0.12, 0.14))
			ctx.circle_fill(0, 40, 2.4, Color(0.50, 0.08, 0.10))
		"insane":
			ctx.ellipse_fill(0, 76, 56, 34, Color(0.08, 0.05, 0.08))
			ctx.poly([-10, 36, 10, 36, 0, 60], Color(0.96, 0.95, 0.92))
			ctx.ellipse_fill(0, 42, 5, 6, Color(0.62, 0.08, 0.12))
			ctx.poly([-4, 44, 4, 44, 0, 56], Color(0.62, 0.08, 0.12))


func _draw_char_front(ctx: DrawUtils.DrawCtx) -> void:
	match level:
		"easy":
			for s in [-1.0, 1.0]:
				ctx.line(s * 17, -3, s * 20, -5, Color(0.70, 0.50, 0.42, 0.7), 0.8)
				ctx.line(s * 17, -1, s * 20.5, -1, Color(0.70, 0.50, 0.42, 0.7), 0.8)
				ctx.line(s * 11, 10, s * 13, 16, Color(0.70, 0.50, 0.42, 0.7), 0.8)
			ctx.circle_fill(-27, 10, 2.2, P["gold"])
			ctx.circle_fill(27, 10, 2.2, P["gold"])
		"medium":
			ctx.push(); ctx.translate(-6, 14); ctx.rotate(0.22); ctx.ellipse_fill(0, 0, 9.5, 4.2, Color(0.14, 0.11, 0.09)); ctx.pop()
			ctx.push(); ctx.translate(6, 14); ctx.rotate(-0.22); ctx.ellipse_fill(0, 0, 9.5, 4.2, Color(0.14, 0.11, 0.09)); ctx.pop()
			ctx.ellipse_fill(-16, 8, 6, 4, Color(0.85, 0.35, 0.30, 0.3))
			ctx.ellipse_fill(16, 8, 6, 4, Color(0.85, 0.35, 0.30, 0.3))
		"hard":
			ctx.poly([-5, 24, 5, 24, 0, 33], Color(0.86, 0.86, 0.86))
			ctx.bezier([-8, 15, 0, 12.5, 8, 15], Color(0.86, 0.86, 0.86), 2.2, 8)
			ctx.circle_line(-10.5, -2, 7.5, Color(0.22, 0.18, 0.15), 1.4)
			ctx.circle_line(10.5, -2, 7.5, Color(0.22, 0.18, 0.15), 1.4)
			ctx.line(-3, -3, 3, -3, Color(0.22, 0.18, 0.15), 1.4)
			ctx.line(-18, -3, -26, -5, Color(0.22, 0.18, 0.15), 1.4)
			ctx.line(18, -3, 26, -5, Color(0.22, 0.18, 0.15), 1.4)
			ctx.arc_fill(-12.5, -4.5, 3, PI, PI * 1.5, Color(1, 1, 1, 0.25))
			ctx.arc_fill(8.5, -4.5, 3, PI, PI * 1.5, Color(1, 1, 1, 0.25))
		"insane":
			ctx.bezier([-1, 13, -7, 11, -12, 12, -13, 7], Color(0.08, 0.06, 0.08), 1.8, 10)
			ctx.bezier([1, 13, 7, 11, 12, 12, 13, 7], Color(0.08, 0.06, 0.08), 1.8, 10)
			ctx.circle_line(10.5, -2, 7.5, P["gold"], 1.6)
			ctx.arc_fill(8.5, -4.5, 3, PI, PI * 1.5, DrawUtils.ca(P["goldL"], 0.35))
			ctx.bezier([17, 2, 22, 18, 18, 30, 24, 44], P["gold"], 0.8, 12)


func _draw_char_hair(ctx: DrawUtils.DrawCtx) -> void:
	match level:
		"easy":
			var pts := DrawUtils.ellipse_points(Vector2(0, -14), 28.5, 20.0, PI, TAU, 24)
			_interior.draw_colored_polygon(pts, Color(0.82, 0.82, 0.86))
			ctx.bezier([-2, -33, -10, -24, -24, -16], Color(0.68, 0.68, 0.72), 1.0, 10)
			ctx.bezier([2, -33, 10, -24, 24, -16], Color(0.68, 0.68, 0.72), 1.0, 10)
		"medium":
			ctx.ellipse_fill(4, -20, 34, 7.5, Color(0.34, 0.24, 0.16))
			var pts := DrawUtils.ellipse_points(Vector2(-1, -20), 29.0, 17.0, PI, TAU, 24)
			_interior.draw_colored_polygon(pts, Color(0.46, 0.33, 0.22))
			for i in range(-3, 4):
				ctx.line(i * 7.0, -36.0 + absf(float(i)) * 1.6, i * 8.5, -21.0, Color(0.36, 0.25, 0.16, 0.8), 0.8)
			ctx.circle_fill(-1, -36, 2, Color(0.30, 0.20, 0.12))
		"hard":
			ctx.bezier([-12, -28, -4, -33, 6, -30], Color(0.88, 0.88, 0.88), 1.4, 8)
			ctx.bezier([-6, -30, 2, -35, 12, -29], Color(0.88, 0.88, 0.88), 1.4, 8)
		"insane":
			var pts := DrawUtils.ellipse_points(Vector2(0, -15), 28.5, 19.0, PI, TAU, 24)
			_interior.draw_colored_polygon(pts, Color(0.07, 0.05, 0.07))
			ctx.poly([-7, -15.5, 7, -15.5, 0, -8], Color(0.07, 0.05, 0.07))
			ctx.rect_fill(-28, -16, 4, 14, Color(0.07, 0.05, 0.07))
			ctx.rect_fill(24, -16, 4, 14, Color(0.07, 0.05, 0.07))
			ctx.bezier([-4, -32, -14, -26, -24, -18], Color(0.35, 0.30, 0.40, 0.5), 1.0, 10)
			ctx.bezier([4, -32, 14, -26, 24, -18], Color(0.35, 0.30, 0.40, 0.5), 1.0, 10)


func _draw_plaque_and_bubble() -> void:
	var font := DrawUtils.ui_font()
	var pf: float = LayoutMetrics.phone_factor
	if show_plaque and plaque_name_size > 0:
		_draw_plaque_sized(font)
	elif show_plaque:
		var y: float = portrait_width * 7.0 / 12.0 + 4.0
		var name_sz: int = int(roundf(17.0 + 5.0 * pf))
		var sub_sz: int = int(roundf(13.0 + 4.0 * pf))
		var h: float = roundf(26.0 + 6.0 * pf)
		var tw: float = font.get_string_size(char_name(), HORIZONTAL_ALIGNMENT_LEFT, -1, name_sz).x
		var pw: float = maxf(portrait_width * 1.15, tw + 28.0)
		DrawUtils.draw_round_rect_fill(_hud_node, Rect2(-pw * 0.5 + 2, y + 3, pw, h), 5.0, Color(0, 0, 0, 0.3))
		DrawUtils.draw_round_rect_fill(_hud_node, Rect2(-pw * 0.5, y, pw, h), 5.0, P["redD"])
		DrawUtils.draw_round_rect_line(_hud_node, Rect2(-pw * 0.5 + 2, y + 2, pw - 4, h - 4), 4.0, P["gold"], 1.5)
		DrawUtils.draw_text_centered(_hud_node, font, name_sz, char_name(), Rect2(-pw * 0.5, y, pw, h), Color(0.98, 0.95, 0.86), true)
		if not sub_text.is_empty():
			DrawUtils.draw_text_centered(_hud_node, font, sub_sz, sub_text, Rect2(-130, y + h + 2, 260, 22), Color(0.80, 0.86, 0.80))
		if not live_claim_text.is_empty():
			DrawUtils.draw_text_centered(_hud_node, font, sub_sz, live_claim_text, Rect2(-130, y + h + 22 + 4 * pf, 260, 22), Color(0.96, 0.82, 0.42))

	if not bubble.is_empty():
		draw_speech_bubble(_hud_node, font, bubble["text"], float(bubble["t"]), float(bubble["dur"]), bool(bubble.get("talk", false)), bubble_offset, bubble_tail_offset, bubble_align_right, pf, bubble_max_w)


## Plaque with explicit text sizes (phone portrait): name, optional sub line, wrapped live claim.
func _draw_plaque_sized(font: Font) -> void:
	var y: float = portrait_width * 7.0 / 12.0 + 4.0
	var name_sz: int = plaque_name_size
	var sub_sz: int = plaque_sub_size if plaque_sub_size > 0 else name_sz - 4
	var h: float = roundf(float(name_sz) * 1.42)
	var tw: float = font.get_string_size(char_name(), HORIZONTAL_ALIGNMENT_LEFT, -1, name_sz).x
	var pw: float = maxf(portrait_width * 1.15, tw + 24.0)
	DrawUtils.draw_round_rect_fill(_hud_node, Rect2(-pw * 0.5 + 2, y + 3, pw, h), 5.0, Color(0, 0, 0, 0.3))
	DrawUtils.draw_round_rect_fill(_hud_node, Rect2(-pw * 0.5, y, pw, h), 5.0, P["redD"])
	DrawUtils.draw_round_rect_line(_hud_node, Rect2(-pw * 0.5 + 2, y + 2, pw - 4, h - 4), 4.0, P["gold"], 1.5)
	DrawUtils.draw_text_centered(_hud_node, font, name_sz, char_name(), Rect2(-pw * 0.5, y, pw, h), Color(0.98, 0.95, 0.86), true)
	var ny: float = y + h + 3.0
	var line_h: float = font.get_height(sub_sz)
	if not sub_text.is_empty():
		DrawUtils.draw_text_centered(_hud_node, font, sub_sz, sub_text, Rect2(-160, ny, 320, line_h), Color(0.80, 0.86, 0.80), true)
		ny += line_h
	if not live_claim_text.is_empty():
		var wrap_w: float = claim_wrap_w if claim_wrap_w > 0.0 else 320.0
		DrawUtils.draw_text_wrapped(_hud_node, font, sub_sz, live_claim_text, 0.0, ny, wrap_w, Color(0.96, 0.82, 0.42), true)


static func draw_speech_bubble(ci: CanvasItem, font: Font, text: String, bt: float, dur: float, is_talk: bool, box_pos: Vector2, tail_pos: Vector2, align_right: bool, pf: float, max_w: float = 0.0) -> void:
	var a: float = minf(1.0, minf(bt * 6.0, (dur - bt) * 3.0))
	if a <= 0.0:
		return
	var sz: int = 24 if LayoutMetrics.is_portrait else int(roundf(16.0 + 5.0 * pf))
	var eff_max_w: float = max_w if max_w > 0.0 else (380.0 if not LayoutMetrics.is_mobile else 460.0)
	sz = DrawUtils.fit_font_size(font, text, sz, eff_max_w - 26.0, 14 if not LayoutMetrics.is_portrait else 18)
	var bw: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x + 26.0
	var bh: float = font.get_height(sz) + 14.0
	var bx: float = box_pos.x - bw if align_right else box_pos.x
	var by: float = box_pos.y
	var tx: float = tail_pos.x
	var ty: float = tail_pos.y
	var paper := Color(1.0, 0.92, 0.66, a) if is_talk else Color(0.98, 0.95, 0.86, a)
	var border := Color(0.52, 0.36, 0.06, a)
	var pop: float = 0.9 + 0.1 * minf(1.0, bt * 8.0)

	var xf := Transform2D(0.0, tail_pos) * Transform2D.IDENTITY.scaled(Vector2(pop, pop)) * Transform2D(0.0, -tail_pos)
	ci.draw_set_transform_matrix(xf)
	DrawUtils.draw_round_rect_fill(ci, Rect2(bx + 2, by + 4, bw, bh), 10.0, Color(0, 0, 0, 0.25 * a))

	var b1: Vector2
	var b2: Vector2
	var i1: Vector2
	var i2: Vector2
	var d_tip: Vector2
	if ty >= by and ty <= by + bh:
		var side: float = bx if tx < bx else (bx + bw)
		var s: float = 1.0 if tx < bx else -1.0
		var cy: float = clampf(ty, by + 10.0, by + bh - 10.0)
		b1 = Vector2(side, cy - 7.0)
		b2 = Vector2(side, cy + 7.0)
		i1 = Vector2(side + s * 1.5, cy - 5.5)
		i2 = Vector2(side + s * 1.5, cy + 5.5)
		d_tip = Vector2(s * 2.0, 0.0)
	else:
		var rx: float = clampf(tx, bx + 14.0, bx + bw - 14.0)
		var side_y: float = by if ty < by else (by + bh)
		var s: float = 1.0 if ty < by else -1.0
		b1 = Vector2(rx - 8.0, side_y)
		b2 = Vector2(rx + 8.0, side_y)
		i1 = Vector2(rx - 6.5, side_y + s * 1.5)
		i2 = Vector2(rx + 6.5, side_y + s * 1.5)
		d_tip = Vector2(0.0, s * 2.0)

	ci.draw_colored_polygon(PackedVector2Array([b1, b2, tail_pos]), paper)
	DrawUtils.draw_round_rect_fill(ci, Rect2(bx, by, bw, bh), 10.0, paper)
	DrawUtils.draw_round_rect_line(ci, Rect2(bx, by, bw, bh), 10.0, border, 2.2 if is_talk else 1.5)
	ci.draw_colored_polygon(PackedVector2Array([i1, i2, tail_pos + d_tip]), paper)
	ci.draw_polyline(PackedVector2Array([b1, tail_pos, b2]), border, 1.5, true)
	DrawUtils.draw_text_centered(ci, font, sz, text, Rect2(bx, by, bw, bh), Color(0.22, 0.14, 0.08, a))
	ci.draw_set_transform_matrix(Transform2D.IDENTITY)
