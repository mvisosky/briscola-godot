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


## Phone portrait geometry (playfield coordinates), shared by _build_portrait and _draw_result_portrait:
## header text stacked at the top, portraits beneath it, two full-width counting-card panels,
## and the two buttons side by side at the bottom edge.
func _portrait_layout() -> Dictionary:
	var font := ThemeDB.fallback_font
	var txt := _result_text()
	var lf := LayoutMetrics.left
	var top := LayoutMetrics.top
	var bot := LayoutMetrics.bottom
	var cw: float = LayoutMetrics.width - 32.0

	var y: float = top + 14.0
	var title_y: float = y
	y += 72.0
	var score_y: float = y
	y += 46.0
	var info_y: float = y
	y += float(StyledButton._wrap_text(font, txt["info"], 22, cw - 16.0).size()) * font.get_height(22) + 4.0
	var match_y: float = y
	if not String(txt["mline"]).is_empty():
		y += 36.0

	var pw: float = 88.0
	var py: float = y + 12.0 + 54.0
	var panels_top: float = py + 89.0 + 22.0
	var btn_h: float = 88.0
	var btn_y: float = bot - 20.0 - btn_h
	var gap: float = 12.0
	var panel_h: float = (btn_y - 16.0 - panels_top - gap) * 0.5
	return {
		"x": lf + 16.0, "w": cw,
		"title_y": title_y, "score_y": score_y, "info_y": info_y, "match_y": match_y,
		"pw": pw, "py": py,
		"panel_y": [panels_top, panels_top + panel_h + gap], "panel_h": panel_h,
		"btn_y": btn_y, "btn_h": btn_h,
	}


func _build_portrait() -> void:
	var g := _portrait_layout()
	var px: float = g["x"]
	var pw: float = g["w"]
	var two: bool = _partner != null

	# Opponent on the left; in 2 vs 2 the partner mirrors them on the right.
	# Parting quips: beside the portrait in 1 vs 1, on two staggered rows below in 2 vs 2.
	_opp.position = Vector2(px + 104.0, g["py"])
	_opp.set_portrait_width(g["pw"])
	_opp.plaque_name_size = 24
	_opp.bubble_align_right = false
	_opp.bubble_max_w = pw - 190.0
	if two:
		_opp.bubble_offset = Vector2(-96.0, 100.0)
		_opp.bubble_tail_offset = Vector2(-30.0, 90.0)
		_opp.bubble_max_w = pw - 16.0
		_partner.position = Vector2(px + pw - 104.0, g["py"])
		_partner.set_portrait_width(g["pw"])
		_partner.plaque_name_size = 24
		_partner.bubble_align_right = true
		_partner.bubble_max_w = pw - 16.0
		_partner.bubble_offset = Vector2(96.0, 154.0)
		_partner.bubble_tail_offset = Vector2(30.0, 90.0)
	else:
		_opp.bubble_offset = Vector2(66.0, -30.0)
		_opp.bubble_tail_offset = Vector2(52.0, -6.0)

	# Counting cards: as large as the panel allows; a second row once one row would overlap too much.
	var panel_h: float = g["panel_h"]
	var area_h: float = panel_h - 92.0
	for p_idx in range(2):
		var cards: Array = _counting[p_idx]
		var n_cards: int = cards.size()
		if n_cards == 0:
			continue
		var rows: int = 2 if (n_cards > 7 and area_h >= 228.0) else 1
		var cw: float = clampf(floorf((area_h - float(rows - 1) * 8.0) / float(rows) / DeckManager.CARD_RATIO), 56.0, 112.0)
		var ch: float = cw * DeckManager.CARD_RATIO
		var per_row: int = int(ceil(float(n_cards) / float(rows)))
		var area_top: float = float(g["panel_y"][p_idx]) + 48.0
		var block_h: float = float(rows) * ch + float(rows - 1) * 8.0
		var y0: float = area_top + (area_h - block_h) * 0.5 + ch * 0.5
		for i in range(n_cards):
			var row: int = i / per_row
			var in_row: int = mini(per_row, n_cards - row * per_row)
			var step: float = minf(cw + 8.0, (pw - 40.0 - cw) / maxf(1.0, float(in_row - 1)))
			var bx: float = 640.0 - step * float(in_row - 1) * 0.5 + float(i - row * per_row) * step
			var by: float = y0 + float(row) * (ch + 8.0)
			var cs := CardSprite.new()
			cs.setup(cards[i], Vector2(bx, by + 30.0), 0.0, true, cw)
			cs.modulate.a = 0.0
			add_child(cs)
			_card_sprites.append({ "node": cs, "idx": i, "base_x": bx, "base_y": by })

	var mw: int = _match_st.winner() if _match_st != null else 0
	var again_lbl := "Next game" if (_match_st != null and mw == 0) else ("New match" if _match_st != null else "Play again")
	var bw: float = (pw - 16.0) * 0.5
	var specs := [[again_lbl, px, Color(0.16, 0.38, 0.20), _play_again], ["Main menu", px + bw + 16.0, Color(0.45, 0.07, 0.10), func(): _main.switch_scene("menu")]]
	for spec in specs:
		var b := StyledButton.new()
		b.label = spec[0]
		b.position = Vector2(float(spec[1]) - LayoutMetrics.left, float(g["btn_y"]) - LayoutMetrics.top)
		b.size = Vector2(bw, g["btn_h"])
		b.font_size = 30
		b.base_color = spec[2]
		b.clicked.connect(spec[3])
		_ui.add_child(b)
		_buttons.append(b)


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

	if LayoutMetrics.is_portrait:
		_build_portrait()
		return

	# Landscape anchors (re-applied so a foldable switching back from portrait is restored).
	_opp.plaque_name_size = 0
	_opp.bubble_max_w = 0.0
	_opp.bubble_offset = Vector2(-68, 102)
	_opp.bubble_tail_offset = Vector2(0, 92)
	_opp.bubble_align_right = false
	if _partner != null:
		_partner.plaque_name_size = 0
		_partner.bubble_max_w = 0.0
		_partner.bubble_offset = Vector2(68, 102)
		_partner.bubble_tail_offset = Vector2(0, 92)
		_partner.bubble_align_right = true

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


## The result screen's headline strings (same wording in every layout).
func _result_text() -> Dictionary:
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

	var us := ("You & %s" % _short(_partner.level)) if (_n == 4 and _partner != null) else "You"
	var score_str := "%s  %d   —   %d  %s" % [us, _game.scores[1], _game.scores[2], them]

	var info: String = ("2 vs 2   ·   " if _n == 4 else "") + String(BriscolaAI.LABELS[_level]) + " difficulty   ·   " + StatsManager.line(StatsManager.key(_level, _n))
	var unplayed: int = _game.deck.size()
	for p in range(1, _game.n + 1):
		unplayed += _game.hands[p].size()
	if unplayed > 0:
		info = "Ended early — %d cards left unplayed   ·   %s" % [unplayed, info]

	var mline := ""
	if _match_st != null:
		mline = "%s  ·  game %d   ·   Match:  %s %d  –  %d %s" % [
			MatchState.label(_match_st.best_of),
			_match_st.game_no() - 1,
			"Your team" if _n == 4 else "You",
			_match_st.wins[1], _match_st.wins[2], them
		]
	return { "title": title, "col": col, "score": score_str, "info": info, "mline": mline, "them": them }


func _draw_result_portrait() -> void:
	var ox: float = -LayoutMetrics.left
	var oy: float = -LayoutMetrics.top
	var font := ThemeDB.fallback_font
	var txt := _result_text()
	var g := _portrait_layout()
	var px: float = float(g["x"]) + ox
	var pw: float = g["w"]
	var cx: float = 640.0 + ox

	var pop: float = minf(1.0, _t * 3.0)
	var col: Color = txt["col"]
	col.a = pop
	DrawUtils.draw_text_fit(_ui, font, 58, txt["title"], Rect2(px, float(g["title_y"]) + (1.0 - pop) * 20.0 + oy, pw, 72.0), col, true, 30)
	DrawUtils.draw_text_fit(_ui, font, 34, txt["score"], Rect2(px, float(g["score_y"]) + oy, pw, 44.0), CREAM, true, 22)
	DrawUtils.draw_text_wrapped(_ui, font, 22, txt["info"], cx, float(g["info_y"]) + oy, pw - 16.0, DIM)
	if not String(txt["mline"]).is_empty():
		DrawUtils.draw_text_fit(_ui, font, 24, txt["mline"], Rect2(px, float(g["match_y"]) + oy, pw, 34.0), GOLD, false, 18)

	var them: String = txt["them"]
	var labels := [
		"Your team's counting cards" if _n == 4 else "Your counting cards",
		(them + "'s counting cards") if _n == 4 else (_opp.char_name() + "'s counting cards"),
	]
	var panel_h: float = g["panel_h"]
	for i in range(2):
		var team_i: int = i + 1
		var pr := Rect2(px, float(g["panel_y"][i]) + oy, pw, panel_h)
		DrawUtils.draw_round_rect_fill(_ui, pr, 12.0, Color(0.03, 0.08, 0.05, 0.55))
		DrawUtils.draw_round_rect_line(_ui, pr, 12.0, Color(0.86, 0.68, 0.28, 0.85), 2.0)
		var lsz: int = DrawUtils.fit_font_size(font, labels[i], 26, pw - 36.0, 18)
		_ui.draw_string(font, Vector2(pr.position.x + 18.0, pr.position.y + 10.0 + font.get_ascent(lsz)), labels[i], HORIZONTAL_ALIGNMENT_LEFT, -1, lsz, GOLD)
		var foot_txt := "%d pts  ·  %d cards taken" % [_game.scores[team_i], _game.captured[team_i].size()]
		_ui.draw_string(font, Vector2(pr.position.x + 18.0, pr.end.y - 40.0 + font.get_ascent(22)), foot_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, DIM)
		if _counting[i].is_empty():
			DrawUtils.draw_text_centered(_ui, font, 26, "No counting cards", Rect2(px, pr.position.y + 48.0, pw, panel_h - 92.0), DIM)


func _draw_result() -> void:
	if LayoutMetrics.is_portrait:
		_draw_result_portrait()
		return
	var ox: float = -LayoutMetrics.left
	var oy: float = -LayoutMetrics.top
	var pf := LayoutMetrics.phone_factor
	var ex := LayoutMetrics.extra_x
	var font := ThemeDB.fallback_font

	var txt := _result_text()
	var them: String = txt["them"]
	var pop: float = minf(1.0, _t * 3.0)
	var col: Color = txt["col"]
	col.a = pop
	DrawUtils.draw_text_centered(_ui, font, int(roundf(64.0 + 8.0 * pf)), txt["title"], Rect2(640 + ox - 500, 26 + (1.0 - pop) * 20.0 + oy, 1000, 80), col, true)
	DrawUtils.draw_text_centered(_ui, font, int(roundf(34.0 + 6.0 * pf)), txt["score"], Rect2(640 + ox - 500, 110 + oy, 1000, 44), CREAM, true)
	DrawUtils.draw_text_centered(_ui, font, int(roundf(16.0 + 6.0 * pf)), txt["info"], Rect2(640 + ox - 550, 158 + oy, 1100, 28), DIM)
	if _match_st != null:
		DrawUtils.draw_text_centered(_ui, font, int(roundf(18.0 + 6.0 * pf)), txt["mline"], Rect2(640 + ox - 550, 186 + oy, 1100, 28), GOLD)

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
