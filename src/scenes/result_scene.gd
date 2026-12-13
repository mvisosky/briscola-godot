extends Node2D
## Result screen: final scores, captured counting cards reveal, match standing,
## and opponents' / partner's parting expressions and humour dialogue.

const GOLD := Color(0.96, 0.82, 0.42)
const CREAM := Color(0.98, 0.95, 0.86)
const DIM := Color(0.80, 0.86, 0.80)

var _main: Node = null
var _game: GameState = null
var _level: String = "medium"
var _n: int = 2
var _match_st: MatchState = null
var _counting: Array = []
var _opp: PortraitNode = null
var _partner: PortraitNode = null
var _other_opp_level: String = ""
var _t: float = 0.0
var _ui: Control = null
var _buttons: Array[StyledButton] = []
var _card_sprites: Array[Dictionary] = []


func enter(main_node: Node, params: Dictionary = {}) -> void:
	_main = main_node
	_game = params.get("game")
	_level = params.get("level", "medium")
	_n = params.get("n", 2)
	_match_st = params.get("match", null)
	_t = 0.0

	var seats: Dictionary = params.get("seats", {})
	var opp_lvl: String = seats[2]["portrait"].level if seats.has(2) else _level
	_opp = PortraitNode.new(opp_lvl)
	_opp.show_plaque = true
	_opp.bubble_offset = Vector2(-68, 102)
	_opp.bubble_tail_offset = Vector2(0, 92)
	add_child(_opp)

	if _n == 4 and seats.has(3):
		_partner = PortraitNode.new(seats[3]["portrait"].level)
		_partner.show_plaque = true
		_partner.bubble_offset = Vector2(68, 102)
		_partner.bubble_tail_offset = Vector2(0, 92)
		_partner.bubble_align_right = true
		add_child(_partner)

	if _n == 4 and seats.has(4):
		_other_opp_level = seats[4]["portrait"].level

	var r: int = _game.result()
	if r == 2:
		_opp.event("gameWon")
	elif r == 1:
		_opp.event("gameLost")
	else:
		_opp.set_base("neutral")

	if _partner != null:
		if r == 1:
			_partner.event("gameWon")
		elif r == 2:
			_partner.event("gameLost")
		else:
			_partner.set_base("neutral")

	_counting = [_counting_cards(_game.captured[1]), _counting_cards(_game.captured[2])]
	LayoutMetrics.layout_changed.connect(_rebuild)
	_build()


func _exit_tree() -> void:
	if LayoutMetrics.layout_changed.is_connected(_rebuild):
		LayoutMetrics.layout_changed.disconnect(_rebuild)


func _counting_cards(list: Array) -> Array[int]:
	var r: Array[int] = []
	for c in list:
		if Cards.points(c) > 0:
			r.append(c)
	r.sort_custom(func(a: int, b: int) -> bool:
		var pa: int = Cards.points(a)
		var pb: int = Cards.points(b)
		if pa != pb:
			return pa > pb
		return a < b
	)
	return r


func _rebuild() -> void:
	if is_inside_tree():
		_build()


func _build() -> void:
	if _ui != null:
		remove_child(_ui)
		_ui.queue_free()
	for cs in _card_sprites:
		remove_child(cs["node"])
		cs["node"].queue_free()
	_card_sprites.clear()
	_buttons.clear()

	_ui = Control.new()
	_ui.position = Vector2(LayoutMetrics.left, LayoutMetrics.top)
	_ui.size = Vector2(LayoutMetrics.right - LayoutMetrics.left, LayoutMetrics.bottom - LayoutMetrics.top)
	_ui.mouse_filter = Control.MOUSE_FILTER_PASS
	_ui.draw.connect(_draw_result)
	add_child(_ui)
	move_child(_ui, 0)

	var pf := LayoutMetrics.phone_factor
	var ex := LayoutMetrics.extra_x
	var ptw: float = roundf(96.0 + 12.0 * pf)
	var ox_pt: float = floorf(130.0 - ex * 0.5)
	_opp.position = Vector2(ox_pt, 92.0)
	_opp.set_portrait_width(ptw)
	if _partner != null:
		var rx_pt: float = floorf(1150.0 + ex * 0.5)
		_partner.position = Vector2(rx_pt, 92.0)
		_partner.set_portrait_width(ptw)

	# Build card reveal sprites
	var pw: float = floorf(1160.0 + ex * 1.4)
	var row_ys := [330.0, 555.0]
	var cw: float = roundf(74.0 + 24.0 * pf)
	for p_idx in range(2):
		var cards: Array = _counting[p_idx]
		var k: int = cards.size()
		if k > 0:
			var step: float = minf(cw + 8.0, (pw - 60.0) / maxf(1.0, float(k)))
			var cx0: float = 640.0 - step * float(k - 1) * 0.5
			for i in range(k):
				var cs := CardSprite.new()
				cs.setup(cards[i], Vector2(cx0 + float(i) * step, row_ys[p_idx] + 30.0), 0.0, true, cw)
				cs.modulate.a = 0.0
				add_child(cs)
				_card_sprites.append({ "node": cs, "idx": i, "base_x": cx0 + float(i) * step, "base_y": row_ys[p_idx] })

	# Buttons
	var mw: int = _match_st.winner() if _match_st != null else 0
	var bw: float = roundf(230.0 + 50.0 * pf)
	var bh: float = roundf(56.0 + 12.0 * pf)
	var by: float = roundf(708.0 - 10.0 * pf)
	var bsz: int = int(roundf(24.0 + 6.0 * pf))
	var off_x: float = -LayoutMetrics.left
	var off_y: float = -LayoutMetrics.top

	var again_lbl := "Next game" if (_match_st != null and mw == 0) else ("New match" if _match_st != null else "Play again")
	var b1 := StyledButton.new()
	b1.label = again_lbl
	b1.position = Vector2(640.0 - bw - 20.0 + off_x, by + off_y)
	b1.size = Vector2(bw, bh)
	b1.font_size = bsz
	b1.base_color = Color(0.16, 0.38, 0.20)
	b1.clicked.connect(_play_again)
	_ui.add_child(b1)
	_buttons.append(b1)

	var b2 := StyledButton.new()
	b2.label = "Main menu"
	b2.position = Vector2(640.0 + 20.0 + off_x, by + off_y)
	b2.size = Vector2(bw, bh)
	b2.font_size = bsz
	b2.clicked.connect(func(): _main.switch_scene("menu"))
	_ui.add_child(b2)
	_buttons.append(b2)


func _play_again() -> void:
	var next_match: MatchState = null
	if _match_st != null:
		if _match_st.winner() == 0:
			next_match = _match_st
		else:
			next_match = MatchState.create(_match_st.best_of)
	_main.switch_scene("play", { "level": _level, "n": _n, "match": next_match })


func _process(dt: float) -> void:
	_t += dt
	for cs in _card_sprites:
		var i: int = cs["idx"]
		var appear: float = clampf((_t - 0.2 - float(i + 1) * 0.04) * 5.0, 0.0, 1.0)
		var node: CardSprite = cs["node"]
		node.position = Vector2(cs["base_x"], float(cs["base_y"]) + (1.0 - appear) * 30.0)
		node.modulate.a = appear
	if _ui != null:
		_ui.queue_redraw()


func _short(pt_lvl: String) -> String:
	return PortraitNode.SHORT.get(pt_lvl, pt_lvl)


func _draw_result() -> void:
	var ox: float = -LayoutMetrics.left
	var oy: float = -LayoutMetrics.top
	var pf := LayoutMetrics.phone_factor
	var ex := LayoutMetrics.extra_x
	var font := ThemeDB.fallback_font

	var r: int = _game.result()
	var them := ("%s & %s" % [_short(_opp.level), _short(_other_opp_level)]) if _n == 4 else _opp.char_name()
	var title: String
	var col: Color
	if r == 1:
		title = "Your team wins!" if _n == 4 else "You win!"
		col = Color(0.65, 1.0, 0.6, 1.0)
	elif r == 2:
		title = them + (" win" if _n == 4 else " wins")
		col = Color(1.0, 0.6, 0.5, 1.0)
	else:
		title = "A draw — 60 each"
		col = GOLD

	var mw: int = _match_st.winner() if _match_st != null else 0
	if mw == 1:
		title = "Your team wins the match!" if _n == 4 else "You win the match!"
		col = Color(0.65, 1.0, 0.6, 1.0)
	elif mw == 2:
		title = them + (" win the match" if _n == 4 else " wins the match")
		col = Color(1.0, 0.6, 0.5, 1.0)

	var pop: float = minf(1.0, _t * 3.0)
	col.a = pop
	DrawUtils.draw_text_centered(_ui, font, int(roundf(64.0 + 8.0 * pf)), title, Rect2(640 + ox - 500, 26 + (1.0 - pop) * 20.0 + oy, 1000, 80), col, true)

	var us := ("You & %s" % _short(_partner.level)) if (_n == 4 and _partner != null) else "You"
	var score_str := "%s  %d   —   %d  %s" % [us, _game.scores[1], _game.scores[2], them]
	DrawUtils.draw_text_centered(_ui, font, int(roundf(34.0 + 6.0 * pf)), score_str, Rect2(640 + ox - 500, 110 + oy, 1000, 44), CREAM, true)

	var k := StatsManager.key(_level, _n)
	var info: String = ("2 vs 2   ·   " if _n == 4 else "") + String(BriscolaAI.LABELS[_level]) + " difficulty   ·   " + StatsManager.line(k)
	var unplayed: int = _game.deck.size()
	for p in range(1, _game.n + 1):
		unplayed += _game.hands[p].size()
	if unplayed > 0:
		info = "Ended early — %d cards left unplayed   ·   %s" % [unplayed, info]
	DrawUtils.draw_text_centered(_ui, font, int(roundf(16.0 + 6.0 * pf)), info, Rect2(640 + ox - 550, 158 + oy, 1100, 28), DIM)

	if _match_st != null:
		var mline := "%s  ·  game %d   ·   Match:  %s %d  –  %d %s" % [
			MatchState.label(_match_st.best_of),
			_match_st.game_no() - 1,
			"Your team" if _n == 4 else "You",
			_match_st.wins[1], _match_st.wins[2], them
		]
		DrawUtils.draw_text_centered(_ui, font, int(roundf(18.0 + 6.0 * pf)), mline, Rect2(640 + ox - 550, 186 + oy, 1100, 28), GOLD)

	var rows := [
		["Your team's counting cards" if _n == 4 else "Your counting cards", 1, 330.0],
		[them + "'s counting cards" if _n == 4 else (_opp.char_name() + "'s counting cards"), 2, 555.0],
	]
	var px: float = floorf(60.0 - ex * 0.7) + ox
	var pw: float = floorf(1160.0 + ex * 1.4)
	for row in rows:
		var lbl: String = row[0]
		var team_i: int = row[1]
		var ry: float = row[2] + oy
		DrawUtils.draw_round_rect_fill(_ui, Rect2(px, ry - 100.0, pw, 200.0), 12.0, Color(0.03, 0.08, 0.05, 0.55))
		DrawUtils.draw_round_rect_line(_ui, Rect2(px, ry - 100.0, pw, 200.0), 12.0, Color(0.86, 0.68, 0.28, 0.85), 2.0)
		var lsz := int(roundf(18.0 + 6.0 * pf))
		_ui.draw_string(font, Vector2(px + 20, ry - 92 + font.get_ascent(lsz)), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, lsz, GOLD)
		var fsz := int(roundf(15.0 + 5.0 * pf))
		var foot_txt := "%d pts  ·  %d cards taken" % [_game.scores[team_i], _game.captured[team_i].size()]
		_ui.draw_string(font, Vector2(px + 20, ry + 72.0 - 4.0 * pf + font.get_ascent(fsz)), foot_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, DIM)
		if _counting[team_i - 1].is_empty():
			DrawUtils.draw_text_centered(_ui, font, int(roundf(20.0 + 6.0 * pf)), "No counting cards", Rect2(640 + ox - 300, ry - 14, 600, 36), DIM)


func handle_key(key: Key) -> bool:
	if key == KEY_ENTER or key == KEY_KP_ENTER or key == KEY_SPACE:
		_play_again()
		return true
	if key == KEY_ESCAPE:
		_main.switch_scene("menu")
		return true
	return false
