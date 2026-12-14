class_name CardTrackerPanel
extends Control
## Bottom-left reference panel: switches between CARD POINTS legend and CARD TRACKER grid.
## Clicking/tapping the panel (or pressing C) toggles between the two views.

const LEGEND := [
	["Asso (1)", "11"],
	["Tre (3)", "10"],
	["Re (10)", "4"],
	["Cavallo (9)", "3"],
	["Fante (8)", "2"],
	["7  6  5  4  2", "0"],
]

const TRACK_ROWS := [
	[1, "Asso (1)", "11"],
	[3, "Tre (3)", "10"],
	[10, "Re (10)", "4"],
	[9, "Cavallo (9)", "3"],
	[8, "Fante (8)", "2"],
]

const GOLD := Color(0.96, 0.82, 0.42)
const CREAM := Color(0.98, 0.95, 0.86)
const DIM := Color(0.80, 0.86, 0.80)

var game: GameState = null
var hud_scale: float = 1.0
var bottom_y: float = 736.0
var left_x: float = 18.0
## Phone portrait: no room for an always-on legend, so the panel collapses to a chip when the tracker is off.
var compact: bool = false

const CHIP_SIZE := Vector2(196.0, 72.0)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	AppSettings.tracker_toggled.connect(func(_on: bool): refresh_layout())
	AppSettings.deck_changed.connect(func(_id: String): queue_redraw())


func update_state(p_game: GameState, p_left_x: float, p_hud_scale: float, p_bottom_y: float) -> void:
	game = p_game
	left_x = p_left_x
	hud_scale = p_hud_scale
	bottom_y = p_bottom_y
	refresh_layout()


func refresh_layout() -> void:
	var hs: float = hud_scale
	var row_h: float = roundf(19.0 * hs)
	var head_h: float = roundf((28.0 if LayoutMetrics.is_mobile else 30.0) * hs)
	if compact and not AppSettings.tracker_enabled:
		position = Vector2(left_x, bottom_y - CHIP_SIZE.y)
		size = CHIP_SIZE
	elif AppSettings.tracker_enabled:
		var w: float = roundf(320.0 * hs)
		var suit_h: float = roundf((22.0 if LayoutMetrics.is_mobile else 24.0) * hs)
		var foot_h: float = roundf((44.0 if LayoutMetrics.is_mobile else 50.0) * hs)
		var h: float = head_h + suit_h + 6.0 * row_h + foot_h
		position = Vector2(left_x, bottom_y - h)
		size = Vector2(w, h)
	else:
		var w: float = roundf(230.0 * hs)
		var foot_h: float = roundf(26.0 * hs)
		var h: float = head_h + 6.0 * row_h + foot_h
		var py: float = (bottom_y - h) if LayoutMetrics.is_mobile else 556.0
		position = Vector2(left_x, py)
		size = Vector2(w, h)
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		AppSettings.toggle_tracker()
		accept_event()
	elif event is InputEventScreenTouch and event.pressed:
		AppSettings.toggle_tracker()
		accept_event()


func _draw() -> void:
	if AppSettings.tracker_enabled and game != null:
		_draw_tracker()
	elif compact:
		_draw_chip()
	else:
		_draw_legend()


func _draw_chip() -> void:
	var font := ThemeDB.fallback_font
	DrawUtils.draw_round_rect_fill(self, Rect2(Vector2(3.0, 5.0), size), 10.0, Color(0, 0, 0, 0.35))
	DrawUtils.draw_round_rect_fill(self, Rect2(Vector2.ZERO, size), 10.0, Color(0.03, 0.08, 0.05, 0.82))
	DrawUtils.draw_round_rect_line(self, Rect2(Vector2.ZERO, size), 10.0, Color(0.86, 0.68, 0.28, 0.85), 2.0)
	var cy: float = size.y * 0.5
	draw_circle(Vector2(24.0, cy - 9.0), 6.5, Color(0.95, 0.76, 0.32, 1.0))
	DrawUtils.draw_ellipse_line(self, Vector2(24.0, cy + 9.0), 6.0, 6.0, Color(0.98, 0.94, 0.84, 1.0), 2.0, 20)
	DrawUtils.draw_text_centered(self, font, 24, "Card tracker", Rect2(36.0, 0.0, size.x - 40.0, size.y), CREAM, true)


func _draw_legend() -> void:
	var hs: float = hud_scale
	var row_h: float = roundf(19.0 * hs)
	var head_h: float = roundf(30.0 * hs)
	var sz_title: int = int(roundf(15.0 * hs))
	var sz_sub: int = int(roundf(12.0 * hs))
	var sz_row: int = int(roundf(16.0 * hs))
	var sz_foot: int = int(roundf(13.0 * hs))
	var font := ThemeDB.fallback_font

	DrawUtils.draw_round_rect_fill(self, Rect2(Vector2.ZERO, size), 12.0, Color(0.03, 0.08, 0.05, 0.70))
	DrawUtils.draw_round_rect_line(self, Rect2(Vector2.ZERO, size), 12.0, Color(0.86, 0.68, 0.28, 0.85), 2.0)

	_draw_str(font, "CARD POINTS", Vector2(12.0 * hs, 8.0 * hs), sz_title, GOLD, HORIZONTAL_ALIGNMENT_LEFT, -1)
	var hint := "Tap for tracker" if LayoutMetrics.is_mobile else "strongest first"
	_draw_str(font, hint, Vector2(0.0, 10.0 * hs), sz_sub, DIM, HORIZONTAL_ALIGNMENT_RIGHT, size.x - 12.0 * hs)

	var trows := DeckManager.tracker_rows()
	for i in range(6):
		var lbl: String = String(trows[i][1]) if i < trows.size() else "7  6  5  4  2"
		var pts: String = String(trows[i][2]) if i < trows.size() else "0"
		var ry: float = head_h + float(i) * row_h
		if i % 2 == 0:
			draw_rect(Rect2(6, ry - 1, size.x - 12, row_h), Color(1, 1, 1, 0.05))
		_draw_str(font, lbl, Vector2(14.0 * hs, ry), sz_row, CREAM, HORIZONTAL_ALIGNMENT_LEFT, -1)
		_draw_str(font, pts, Vector2(0.0, ry), sz_row, DIM if pts == "0" else GOLD, HORIZONTAL_ALIGNMENT_RIGHT, size.x - 14.0 * hs)

	_draw_str(font, "120 in total  ·  61 to win", Vector2(0.0, size.y - roundf(22.0 * hs)), sz_foot, DIM, HORIZONTAL_ALIGNMENT_CENTER, size.x)


func _draw_tracker() -> void:
	var info := Tracker.summary(game, 1)
	var st: PackedStringArray = info["status"]
	var hs: float = hud_scale
	var row_h: float = roundf(19.0 * hs)
	var head_h: float = roundf((28.0 if LayoutMetrics.is_mobile else 30.0) * hs)
	var suit_h: float = roundf((22.0 if LayoutMetrics.is_mobile else 24.0) * hs)
	var sz_title: int = int(roundf(15.0 * hs))
	var sz_sub: int = int(roundf(12.0 * hs))
	var sz_row: int = int(roundf(16.0 * hs))
	var sz_sum: int = int(roundf(14.0 * hs))
	var sz_key: int = int(roundf(13.0 * hs))
	var font := ThemeDB.fallback_font

	DrawUtils.draw_round_rect_fill(self, Rect2(Vector2.ZERO, size), 12.0, Color(0.03, 0.08, 0.05, 0.75))
	DrawUtils.draw_round_rect_line(self, Rect2(Vector2.ZERO, size), 12.0, Color(0.86, 0.68, 0.28, 0.85), 2.0)

	_draw_str(font, "CARD TRACKER", Vector2(12.0 * hs, 8.0 * hs), sz_title, GOLD, HORIZONTAL_ALIGNMENT_LEFT, -1)
	var hide_txt := "Tap to hide" if LayoutMetrics.is_mobile else "C hides"
	_draw_str(font, hide_txt, Vector2(0.0, 10.0 * hs), sz_sub, DIM, HORIZONTAL_ALIGNMENT_RIGHT, size.x - 12.0 * hs)

	var col_x := func(s: int) -> float: return (172.0 + float(s - 1) * 38.0) * hs
	var hy: float = head_h

	# Highlight briscola column
	DrawUtils.draw_round_rect_fill(self, Rect2(col_x.call(game.trump_suit) - 17.0 * hs, hy - 2.0, 34.0 * hs, suit_h + 6.0 * row_h + 4.0), 6.0, Color(0.86, 0.68, 0.28, 0.16))

	var icon_sz: float = 20.0 * hs
	for s in range(1, 5):
		var tex: Texture2D = DeckManager.get_suit_icon(s)
		if tex != null:
			var cx: float = col_x.call(s)
			var cy: float = hy + 10.0 * hs
			draw_texture_rect(tex, Rect2(cx - icon_sz * 0.5, cy - icon_sz * 0.5, icon_sz, icon_sz), false)

	var trows := DeckManager.tracker_rows()
	for i in range(6):
		var ry: float = hy + suit_h + float(i) * row_h
		if i % 2 == 0:
			draw_rect(Rect2(6, ry - 1, size.x - 12, row_h), Color(1, 1, 1, 0.05))
		if i < trows.size():
			var row: Array = trows[i]
			_draw_str(font, row[1], Vector2(14.0 * hs, ry), sz_row, CREAM, HORIZONTAL_ALIGNMENT_LEFT, -1)
			_draw_str(font, row[2], Vector2(0.0, ry), sz_row, GOLD, HORIZONTAL_ALIGNMENT_RIGHT, 140.0 * hs)
			for s in range(1, 5):
				_draw_marker(st[Cards.id(s, int(row[0]))], Vector2(col_x.call(s), ry + row_h * 0.5), hs)
		else:
			_draw_str(font, "7 6 5 4 2", Vector2(14.0 * hs, ry), sz_row, DIM, HORIZONTAL_ALIGNMENT_LEFT, -1)
			_draw_str(font, "0", Vector2(0.0, ry), sz_row, DIM, HORIZONTAL_ALIGNMENT_RIGHT, 140.0 * hs)
			for s in range(1, 5):
				var k: int = info["low"][s]
				_draw_str(font, str(k), Vector2(col_x.call(s) - 15.0 * hs, ry), sz_row, CREAM if k > 0 else DIM, HORIZONTAL_ALIGNMENT_CENTER, 30.0 * hs)

	var fy: float = hy + suit_h + 6.0 * row_h + 4.0
	var tr_cnt: int = int(info["trumps"])
	var tr_lbl := DeckManager.suit_name(game.trump_suit)
	var sum_str := "%d pts  ·  %d %s still out" % [info["points"], tr_cnt, tr_lbl]
	_draw_str(font, sum_str, Vector2(0.0, fy), sz_sum, CREAM, HORIZONTAL_ALIGNMENT_CENTER, size.x)

	var ky: float = fy + roundf((19.0 if LayoutMetrics.is_mobile else 22.0) * hs)
	_draw_marker("out", Vector2(40.0 * hs, ky + 7.0 * hs), hs)
	_draw_str(font, "still out", Vector2(50.0 * hs, ky), sz_key, DIM, HORIZONTAL_ALIGNMENT_LEFT, -1)
	_draw_marker("hand", Vector2(134.0 * hs, ky + 7.0 * hs), hs)
	_draw_str(font, "in your hand", Vector2(144.0 * hs, ky), sz_key, DIM, HORIZONTAL_ALIGNMENT_LEFT, -1)
	_draw_marker("played", Vector2(248.0 * hs, ky + 7.0 * hs), hs)
	_draw_str(font, "played", Vector2(256.0 * hs, ky), sz_key, DIM, HORIZONTAL_ALIGNMENT_LEFT, -1)


func _draw_marker(kind: String, c: Vector2, hs: float) -> void:
	if kind == "out":
		draw_circle(c, 6.0 * hs, Color(0.95, 0.76, 0.32, 1.0))
	elif kind == "hand":
		DrawUtils.draw_ellipse_line(self, c, 5.5 * hs, 5.5 * hs, Color(0.98, 0.94, 0.84, 1.0), 2.0, 20)
	else:
		draw_circle(c, 2.2 * hs, Color(1.0, 1.0, 1.0, 0.22))


func _draw_str(font: Font, text: String, pos: Vector2, sz: int, col: Color, align: HorizontalAlignment, width: float) -> void:
	draw_string(font, Vector2(pos.x, pos.y + font.get_ascent(sz)), text, align, width, sz, col)
