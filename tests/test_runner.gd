extends SceneTree
## Headless test suite and AI tournament runner.
## Run: Godot_v4.7.2-stable_win64_console.exe --headless --path f:\Projects\briscola-godot --script res://tests/test_runner.gd

var passed: int = 0
var failed: int = 0
var move_time: Dictionary = {}
var move_count: Dictionary = {}
var sample_count: Dictionary = {}
var rng := RandomNumberGenerator.new()


func _init() -> void:
	rng.seed = 12345
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var opt: Dictionary = {}
	for a in args:
		if a.begins_with("--") and "=" in a:
			var parts: PackedStringArray = a.substr(2).split("=", false, 1)
			opt[parts[0]] = parts[1]
		elif a.begins_with("--"):
			opt[a.substr(2)] = "1"

	if opt.has("seed"):
		rng.seed = int(opt["seed"])

	if opt.has("match"):
		var pair: PackedStringArray = String(opt["match"]).split(",")
		var deals: int = int(opt.get("deals", "10"))
		var offset: int = int(opt.get("offset", "0"))
		var budget: float = float(opt.get("budget", "1.0"))
		_tournament(pair[0], pair[1], deals, offset, budget)
	elif opt.has("match4"):
		var pair4: PackedStringArray = String(opt["match4"]).split(",")
		var deals4: int = int(opt.get("deals", "10"))
		var offset4: int = int(opt.get("offset", "0"))
		var budget4: float = float(opt.get("budget", "0.9"))
		_tournament4(pair4[0], pair4[1], deals4, offset4, budget4)
	else:
		_unit_tests()
		_deck_styles_tests()
		_localization_tests()
		_solver_test()
		_four_player_tests()
		_audio_synth_test()
		print("Unit tests: %d passed, %d failed" % [passed, failed])
		var games: int = int(opt.get("games", "40"))
		var deals: int = int(games / 2)
		if deals > 0:
			_tournament("medium", "easy", deals, 0, 1.0)
			_tournament("hard", "easy", deals, 0, 1.0)
			_tournament("hard", "medium", deals, 0, 1.0)
		if opt.has("insane"):
			var i_deals: int = int(opt.get("insane_deals", "6"))
			_tournament("insane", "hard", i_deals, 100, float(opt.get("budget", "0.35")))

	for lvl in move_time.keys():
		var avg_ms: float = 1000.0 * float(move_time[lvl]) / float(move_count[lvl])
		var extra: String = ""
		if sample_count.has(lvl):
			extra = ", %.0f worlds/move" % (float(sample_count[lvl]) / float(move_count[lvl]))
		print("TIME %s %.1f ms/move%s" % [lvl, avg_ms, extra])

	quit(0 if failed == 0 else 1)


func _check(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		print("FAIL: " + msg)


func _unit_tests() -> void:
	# Deck invariants
	var d: Array[int] = Cards.new_deck()
	var seen: Dictionary = {}
	var total: int = 0
	for c in d:
		seen[c] = true
		total += Cards.points(c)
	_check(d.size() == 40 and seen.size() == 40, "deck has 40 unique cards")
	_check(total == 120, "deck totals 120 points (got %d)" % total)

	# Beats
	var trump: int = 4 # Bastoni
	_check(Cards.beats(Cards.id(1, 1), Cards.id(1, 3), trump), "Asso beats 3 same suit")
	_check(Cards.beats(Cards.id(1, 3), Cards.id(1, 10), trump), "3 beats Re")
	_check(Cards.beats(Cards.id(1, 10), Cards.id(1, 9), trump), "Re beats Cavallo")
	_check(Cards.beats(Cards.id(1, 9), Cards.id(1, 8), trump), "Cavallo beats Fante")
	_check(Cards.beats(Cards.id(1, 8), Cards.id(1, 7), trump), "Fante beats 7")
	_check(Cards.beats(Cards.id(1, 4), Cards.id(1, 2), trump), "4 beats 2")
	_check(not Cards.beats(Cards.id(1, 2), Cards.id(1, 4), trump), "2 loses to 4")
	_check(not Cards.beats(Cards.id(2, 1), Cards.id(1, 2), trump), "off-suit Asso loses to led 2")
	_check(Cards.beats(Cards.id(4, 2), Cards.id(1, 1), trump), "2 of trump beats led Asso")
	_check(not Cards.beats(Cards.id(1, 1), Cards.id(4, 2), trump), "Asso doesn't beat led trump 2")

	# 200 full random 1v1 games
	for seed_val in range(1, 201):
		var g := GameState.create(seed_val, (seed_val % 2) + 1, 2)
		_check(g.hands[1].size() == 3 and g.hands[2].size() == 3 and g.deck.size() == 34, "initial deal")
		_check(g.deck[0] == g.trump_card, "trump at bottom of pile")
		var tricks: int = 0
		var last_draw_ok: bool = true
		while not g.is_over():
			var p: int = g.turn
			g.play(p, rng.randi_range(0, g.hands[p].size() - 1))
			if g.table.size() == 2:
				var res: Dictionary = g.resolve()
				var w: int = res["winner"]
				var draws: Array = g.draw_phase()
				tricks += 1
				if draws.size() == 2:
					if draws[0]["p"] != w:
						last_draw_ok = false
					if g.deck.is_empty() and draws[1]["c"] != g.trump_card:
						last_draw_ok = false
		_check(tricks == 20, "20 tricks per game")
		_check(last_draw_ok, "winner draws first; trick loser draws the trump last")
		_check(g.scores[1] + g.scores[2] == 120, "scores sum to 120")
		_check(g.captured[1].size() + g.captured[2].size() == 40, "all cards captured")

	# Card tracker consistency across 30 games (2p & 4p)
	for seed_val in range(1, 31):
		var n_p: int = 4 if seed_val % 2 == 0 else 2
		var g := GameState.create(seed_val, 1, n_p)
		var ok: bool = true
		var verify := func() -> void:
			var s: Dictionary = Tracker.summary(g, 1)
			var st: PackedStringArray = s["status"]
			var pts: int = 0
			var out_n: int = 0
			var trumps: int = 0
			for c in range(1, 41):
				if st[c] == "out":
					pts += Cards.points(c)
					out_n += 1
					if Cards.suit(c) == g.trump_suit:
						trumps += 1
			var hidden: int = g.deck.size()
			for p in range(2, n_p + 1):
				hidden += g.hands[p].size()
			if out_n != hidden or pts != s["points"] or trumps != s["trumps"]:
				ok = false
			for c in g.hands[1]:
				if st[c] != "hand":
					ok = false
			for c in g.played:
				if st[c] != "played":
					ok = false
			var low_sum: int = 0
			for suit_i in range(1, 5):
				low_sum += s["low"][suit_i]
			var low_out: int = 0
			for c in range(1, 41):
				if st[c] == "out" and Cards.points(c) == 0:
					low_out += 1
			if low_sum != low_out:
				ok = false
		verify.call()
		while not g.is_over():
			var p: int = g.turn
			g.play(p, rng.randi_range(0, g.hands[p].size() - 1))
			verify.call()
			if g.table.size() == n_p:
				g.resolve()
				g.draw_phase()
				verify.call()
		var s_end: Dictionary = Tracker.summary(g, 1)
		_check(ok and s_end["points"] == 0 and s_end["trumps"] == 0, "tracker stays consistent through game (seed %d)" % seed_val)

	var g0 := GameState.create(7, 1, 2)
	var s0: Dictionary = Tracker.summary(g0, 1)
	var hand_pts: int = 0
	for c in g0.hands[1]:
		hand_pts += Cards.points(c)
	_check(s0["points"] == 120 - hand_pts, "at the deal, everything but your hand is still out")

	# Match play
	_check(MatchState.create(1) == null and MatchState.create(0) == null, "a single game is not a match")
	var m := MatchState.create(3)
	_check(m.need == 2 and m.game_no() == 1 and m.winner() == 0, "best of 3 needs 2 wins")
	m.record(1)
	m.record(0)
	_check(m.winner() == 0 and m.game_no() == 3, "a draw counts for neither side")
	m.record(2)
	_check(m.winner() == 0, "1-1 is not decided")
	m.record(2)
	_check(m.winner() == 2 and m.wins[1] == 1 and m.wins[2] == 2, "2-1 decides the match")
	var m5 := MatchState.create(5)
	m5.record(1)
	m5.record(1)
	_check(m5.winner() == 0, "best of 5: 2 wins is not enough")
	m5.record(1)
	_check(m5.winner() == 1, "best of 5: 3 wins decides it")
	_check(MatchState.label(1) == "Single game" and MatchState.label(3) == "Best of 3", "match labels")

	# Determinization consistency
	var gd := GameState.create(42, 2, 2)
	gd.play(gd.turn, 0)
	var w := BriscolaAI.determinize(gd, gd.turn, rng)
	var all_cards: Array[int] = []
	for c in w.deck:
		all_cards.append(c)
	for p in range(1, 3):
		for c in w.hands[p]:
			all_cards.append(c)
	for c in w.played:
		all_cards.append(c)
	var s2: Dictionary = {}
	for c in all_cards:
		s2[c] = true
	_check(all_cards.size() == 40 and s2.size() == 40, "determinized world has all 40 cards exactly once")


func _deck_styles_tests() -> void:
	var all := DeckStyles.get_all_styles()
	_check(all.size() == 11, "DeckStyles defines all 11 decks (got %d)" % all.size())
	var expected := [
		"classico", "napoletane", "piacentine",
		"trevisane", "bergamasche", "bresciane", "trentine", "triestine", "primiera_bolognese",
		"sarde", "milanesi",
	]
	var removed := [
		"bolognesi", "salisburghesi", "toscane",
		"genovesi", "lombarde", "piemontesi", "romagnole", "siciliane",
	]
	var ids: Array[String] = []
	for s in all:
		ids.append(String(s["id"]))
		_check(not String(s["blurb"]).begins_with("Illustrated "), "no 'Illustrated ' prefix on '%s'" % String(s["id"]))
	for rem in removed:
		_check(not ids.has(rem), "removed deck '%s' is absent" % rem)
	for req in expected:
		_check(ids.has(req), "deck style '%s' registered" % req)
		var base := "res://assets/decks/%s" % req
		var all_files_ok: bool = FileAccess.file_exists("%s/back.png" % base)
		for c in range(1, 41):
			if not FileAccess.file_exists("%s/card_%02d.png" % [base, c]):
				all_files_ok = false
		for su in range(1, 5):
			if not FileAccess.file_exists("%s/suit_%d.png" % [base, su]):
				all_files_ok = false
		_check(all_files_ok, "all 45 PNG assets exist for deck '%s'" % req)
	_check(DeckStyles.suit_names("classico")[0] == "Coppe" and DeckStyles.suit_names_en("bergamasche")[1] == "Coins", "latin suit names intact")
	_check(DeckStyles.country_code("classico") == "EARTH" and DeckStyles.country_code("trevisane") == "IT" and DeckStyles.country_code("napoletane") == "ES" and DeckStyles.country_code("primiera_bolognese") == "IT" and DeckStyles.country_code("sarde") == "ES" and DeckStyles.country_code("milanesi") == "FR", "country codes mapped")
	_check(DeckStyles.suit_names("milanesi") == ["Picche", "Fiore", "Quadri", "Cuori"] and DeckStyles.suit_names_en("milanesi") == ["Pikes", "Flowers", "Squares", "Hearts"], "milanesi french suit names mapped")
	_check(DeckStyles.rank_names("bergamasche")[8] == "Cavallo" and DeckStyles.rank_names("primiera_bolognese")[0] == "Asso" and DeckStyles.rank_names("milanesi")[8] == "Donna", "rank names mapped")
	_check(DeckStyles.tracker_rows("napoletane")[3][1] == "Cavallo (9)" and DeckStyles.tracker_rows("classico")[0][1] == "Asso (1)" and DeckStyles.tracker_rows("milanesi")[3][1] == "Donna (Q)", "tracker rows mapped")
	_check(Cards.card_name(Cards.id(2, 9), "bergamasche") == "Cavallo di Denari" and DeckStyles.card_name(Cards.id(4, 1), "sarde") == "Asso di Bastoni" and Cards.card_name(Cards.id(3, 9), "milanesi") == "Donna di Quadri", "card names adapt to deck")


func _localization_tests() -> void:
	var orig_locale := TranslationServer.get_locale()
	var codes := Locales.codes()
	_check(codes.size() == 36, "Locales defines all 36 languages (got %d)" % codes.size())

	# OS locale normalization & fallbacks
	_check(Locales.resolve_os_locale("en_US") == "en", "en_US -> en")
	_check(Locales.resolve_os_locale("it-IT") == "it", "it-IT -> it")
	_check(Locales.resolve_os_locale("zh_Hans_CN") == "zh_CN", "zh_Hans_CN -> zh_CN")
	_check(Locales.resolve_os_locale("zh-CN") == "zh_CN", "zh-CN -> zh_CN")
	_check(Locales.resolve_os_locale("zh") == "zh_CN", "zh -> zh_CN")
	_check(Locales.resolve_os_locale("pt_BR") == "pt", "pt_BR -> pt")
	_check(Locales.resolve_os_locale("es_419") == "es", "es_419 -> es")
	_check(Locales.resolve_os_locale("nb_NO") == "nb", "nb_NO -> nb")
	_check(Locales.resolve_os_locale("nn_NO") == "nb", "nn_NO -> nb")
	_check(Locales.resolve_os_locale("no") == "nb", "no -> nb")
	_check(Locales.resolve_os_locale("iw_IL") == "he", "legacy Android iw_IL -> he")
	_check(Locales.resolve_os_locale("jp") == "ja", "alias jp -> ja")
	_check(Locales.resolve_os_locale("xx_ZZ") == "en", "unknown locale falls back to en")

	# RTL & Italian gloss rules
	_check(Locales.is_rtl("ar") and Locales.is_rtl("he") and not Locales.is_rtl("en") and not Locales.is_rtl("it"), "RTL flags accurate")
	_check(Locales.hide_suit_gloss("it") and not Locales.hide_suit_gloss("en") and not Locales.hide_suit_gloss("de"), "Italian hides redundant suit gloss")

	# Verify every locale loads in TranslationServer and key formatting / plurals succeed
	var loaded := TranslationServer.get_loaded_locales()
	var sample_keys := [
		"UI_CLOSE", "MENU_SUBTITLE", "OPT_LANGUAGE", "DECKS_TITLE",
		"RULE_1V1_2", "TRACKER_HEADER", "TALK_HEADER", "QUIP_EASY_START_1",
		"QUIP_INSANE_GAME_LOST_1", "DECK_BLURB_CLASSICO", "DECK_BLURB_MILANESI",
	]
	var plural_samples := [0, 1, 2, 3, 5, 11, 21, 100]
	var all_loaded_ok: bool = true
	var all_keys_ok: bool = true
	var all_fmt_ok: bool = true

	for code in codes:
		if not loaded.has(code):
			all_loaded_ok = false
			print("FAIL: locale '%s' not loaded in TranslationServer" % code)
			continue
		TranslationServer.set_locale(code)
		for k in sample_keys:
			var v := Locales.t(k)
			if v.is_empty() or v == k:
				all_keys_ok = false
				print("FAIL: locale '%s' missing translation for '%s'" % [code, k])
		# Exercise formatted strings & plural rules across edge counts
		var s_match := MatchState.label(3)
		var s_talk := Talk.say_text("ace", "classico", 1)
		var m_talk := Talk.menu_entry("three", "milanesi", 2)
		var s_blurb := DeckStyles.blurb("napoletane")
		if s_match.is_empty() or s_talk.is_empty() or String(m_talk[0]).is_empty() or s_blurb.is_empty():
			all_fmt_ok = false
		for n_val in plural_samples:
			var c_left := Locales.tn("PLAY_CARDS_LEFT", "PLAY_CARDS_LEFT_PLURAL", n_val) % n_val
			var c_taken := Locales.tn("RES_CARDS_TAKEN", "RES_CARDS_TAKEN_PLURAL", n_val) % [61, n_val]
			var c_early := Locales.tn("RES_ENDED_EARLY", "RES_ENDED_EARLY_PLURAL", n_val) % n_val
			var c_scroll := Locales.tn("DECKS_SCROLL_HINT", "DECKS_SCROLL_HINT_PLURAL", n_val) % n_val
			if c_left.is_empty() or c_taken.is_empty() or c_early.is_empty() or c_scroll.is_empty():
				all_fmt_ok = false

	_check(all_loaded_ok, "all 36 .po locales registered and loaded in TranslationServer")
	_check(all_keys_ok, "all 36 locales translate core UI, rules, blurbs, and quips")
	_check(all_fmt_ok, "all 36 locales format match, talk, deck blurb, and plural counts cleanly")

	# Verify Italian suppresses suit gloss while English returns localized gloss
	TranslationServer.set_locale("it")
	_check(DeckStyles.suit_names_gloss("classico") == ["", "", "", ""], "Italian suppresses redundant suit glosses")
	TranslationServer.set_locale("en")
	_check(DeckStyles.suit_names_gloss("classico") == ["Cups", "Coins", "Swords", "Clubs"], "English returns Cups/Coins/Swords/Clubs glosses")

	TranslationServer.set_locale(orig_locale)
	_check(Talk.say_text("ace", "primiera_bolognese", 2) == "I have the Asso di Denari!" and Talk.say_text("ace", "milanesi", 1) == "I have the Asso di Picche!", "table talk uses deck suit and rank names")


func _solver_test() -> void:
	for seed_val in range(1, 151):
		var g := GameState.create(1000 + seed_val, 1, 2)
		while not g.deck.is_empty():
			var p: int = g.turn
			g.play(p, rng.randi_range(0, g.hands[p].size() - 1))
			if g.table.size() == 2:
				g.resolve()
				g.draw_phase()
		if seed_val % 2 == 0:
			g.play(g.turn, 0)
		var me: int = g.turn
		var v1: int = int(BriscolaAI.minimax(g.clone(false), me, -INF, INF)[0])
		var v2: int = BriscolaAI.solve(g.clone(false), me)
		_check(v1 == v2, "fast solver matches minimax (seed %d: %d vs %d)" % [seed_val, v1, v2])

	# Penultimate trick (deck.size() == 2) exact enumeration in insane()
	var gp := GameState.create(1234, 1, 2)
	while gp.deck.size() > 2:
		var p: int = gp.turn
		gp.play(p, BriscolaAI.medium(gp, p))
		if gp.table.size() == 2:
			gp.resolve()
			gp.draw_phase()
	var r_lead_a := RandomNumberGenerator.new()
	r_lead_a.seed = 11
	var r_lead_b := RandomNumberGenerator.new()
	r_lead_b.seed = 99
	var res_lead_a: Dictionary = BriscolaAI.insane(gp.clone(true), gp.turn, r_lead_a)
	var res_lead_b: Dictionary = BriscolaAI.insane(gp.clone(true), gp.turn, r_lead_b)
	_check(int(res_lead_a["samples"]) == 4 and res_lead_a["choice"] == res_lead_b["choice"], "insane deck==2 lead enumerates all 4 worlds deterministically")
	gp.play(gp.turn, int(res_lead_a["choice"]))
	var res_fol_a: Dictionary = BriscolaAI.insane(gp.clone(true), gp.turn, r_lead_a)
	var res_fol_b: Dictionary = BriscolaAI.insane(gp.clone(true), gp.turn, r_lead_b)
	_check(int(res_fol_a["samples"]) == 3 and res_fol_a["choice"] == res_fol_b["choice"], "insane deck==2 follow enumerates all 3 worlds deterministically")

	# Threshold-aware medium(): spend big trump when taking locks >= 61 or stops opp >= 61
	var gt_win := GameState.create(55, 2, 2)
	gt_win.trump_suit = 4
	gt_win.scores = PackedInt32Array([0, 52, 30])
	gt_win.table = [{ "p": 2, "c": Cards.id(1, 10) }] # Re (4 pts)
	gt_win.hands[1] = [Cards.id(2, 2), Cards.id(4, 1), Cards.id(3, 4)] # Asso di briscola at index 1
	gt_win.turn = 1
	_check(BriscolaAI.medium(gt_win, 1) == 1, "medium spends big trump to cross 61 immediately")

	var gt_def := GameState.create(56, 2, 2)
	gt_def.trump_suit = 4
	gt_def.scores = PackedInt32Array([0, 35, 57])
	gt_def.table = [{ "p": 2, "c": Cards.id(1, 10) }] # Re (4 pts -> opp reaches 61)
	gt_def.hands[1] = [Cards.id(2, 2), Cards.id(4, 1), Cards.id(3, 4)]
	gt_def.turn = 1
	_check(BriscolaAI.medium(gt_def, 1) == 1, "medium spends big trump to stop opponent crossing 61")


func _minimax4(g: GameState, team: int) -> float:
	if g.is_over():
		return float(g.scores[team] - g.scores[3 - team])
	var p: int = g.turn
	var maximizing: bool = (g.team(p) == team)
	var best: float = -INF if maximizing else INF
	for i in range(g.hands[p].size()):
		var g2: GameState = g.clone(false)
		g2.play(p, i)
		if g2.table.size() == 4:
			g2.resolve()
			g2.draw_phase()
		var v: float = _minimax4(g2, team)
		if maximizing:
			best = maxf(best, v)
		else:
			best = minf(best, v)
	return best


func _four_player_tests() -> void:
	for seed_val in range(1, 201):
		var g := GameState.create(seed_val, (seed_val % 4) + 1, 4)
		var ok: bool = g.deck.size() == 28
		for p in range(1, 5):
			ok = ok and g.hands[p].size() == 3
		_check(ok, "4p initial deal: 3 each, 28 in the pile")
		_check(g.turn == (g.dealer % 4) + 1, "4p: player after the dealer leads")
		var tricks: int = 0
		var draw_ok: bool = true
		var order_ok: bool = true
		while not g.is_over():
			var p: int = g.turn
			var before: int = g.table.size()
			g.play(p, rng.randi_range(0, g.hands[p].size() - 1))
			if before > 0 and (g.table[before - 1]["p"] % 4) + 1 != p:
				order_ok = false
			if g.table.size() == 4:
				var w: int = g.resolve()["winner"]
				var draws: Array = g.draw_phase()
				tricks += 1
				if draws.size() == 4:
					if draws[0]["p"] != w:
						draw_ok = false
					if g.deck.is_empty() and draws[3]["c"] != g.trump_card:
						draw_ok = false
		_check(order_ok, "4p: play passes to the next seat")
		_check(tricks == 10, "4p: 10 tricks per game")
		_check(draw_ok, "4p: winner draws first; last drawer takes face-up briscola")
		_check(g.scores[1] + g.scores[2] == 120, "4p: team scores sum to 120")
		_check(g.captured[1].size() + g.captured[2].size() == 40, "4p: all cards captured")

	# Trick winner across four cards
	var gt := GameState.create(7, 4, 4)
	gt.trump_suit = 4
	gt.table = [
		{ "p": 1, "c": Cards.id(1, 2) },
		{ "p": 2, "c": Cards.id(1, 1) },
		{ "p": 3, "c": Cards.id(4, 2) },
		{ "p": 4, "c": Cards.id(1, 3) },
	]
	_check(gt.trick_winner() == 3, "4p: lone low trump wins the trick")
	gt.table[2]["c"] = Cards.id(2, 1)
	_check(gt.trick_winner() == 2, "4p: highest of led suit wins without trumps")

	# Fast 4p endgame solver vs plain minimax
	for seed_val in range(1, 61):
		var g2 := GameState.create(2000 + seed_val, 1, 4)
		while not g2.deck.is_empty():
			var p: int = g2.turn
			g2.play(p, rng.randi_range(0, g2.hands[p].size() - 1))
			if g2.table.size() == 4:
				g2.resolve()
				g2.draw_phase()
		for _k in range(seed_val % 4):
			g2.play(g2.turn, 0)
		var team: int = g2.team(g2.turn)
		var v1: int = int(_minimax4(g2.clone(false), team))
		var v2: int = BriscolaAI4.solve(g2.clone(false), team)
		var roots: PackedInt32Array = BriscolaAI4.solve_root(g2.clone(false))
		var vmax: int = -10000
		for v in roots:
			vmax = maxi(vmax, v)
		_check(v1 == v2 and v1 == vmax, "4p solver matches minimax (seed %d: %d vs %d / %d)" % [seed_val, v1, v2, vmax])

	# Talk constraints
	var g3 := GameState.create(99, 4, 4)
	var ts: int = g3.trump_suit
	var ace: int = Cards.id(ts, 1)
	if ace != g3.trump_card:
		var hp: int = -1
		var hi: int = -1
		for p in range(1, 5):
			for i in range(g3.hands[p].size()):
				if g3.hands[p][i] == ace:
					hp = p
					hi = i
		for i in range(g3.deck.size()):
			if g3.deck[i] == ace:
				hp = 0
				hi = i
		var mine: int = g3.hands[2][0]
		if hp == 0:
			g3.deck[hi] = mine
		else:
			g3.hands[hp][hi] = mine
		g3.hands[2][0] = ace
		_check(Talk.is_true("ace", g3.hands[2], ts), "talk: seat holding trump ace may claim it")
		_check(not Talk.is_true("ace", g3.hands[3], ts), "talk: others may not")
		g3.say(2, "ace")
		var ok_all: bool = true
		for _t in range(50):
			var w := BriscolaAI4.determinize(g3, 1, rng)
			if not w.hands[2].has(ace):
				ok_all = false
		_check(ok_all, "talk: sampled worlds put announced ace in speaker hand")
		_check(not Talk.allowed(g3, 2, "ace"), "talk: one statement per trick, no repeats")

	var g4 := GameState.create(123, 4, 4)
	var ts4: int = g4.trump_suit
	for p in range(2, 5):
		if Talk.is_true("none", g4.hands[p], ts4):
			g4.say(p, "none")
			var ok_none: bool = true
			for _t in range(30):
				var w4 := BriscolaAI4.determinize(g4, 1, rng)
				for x in w4.hands[p]:
					if Cards.suit(x) == ts4:
						ok_none = false
			_check(ok_none, "talk: 'no briscole' claim respected in sampled worlds")
			break

	# Talk: "none" claim + 1 draw + 1 trump played => 0 trumps remain in hand
	var gn := GameState.create(124, 4, 4)
	var tsn: int = gn.trump_suit
	# Pick a trump not in seat 1's hand and not the face-up bottom trump_card.
	var played_trump: int = 0
	for r in range(2, 8):
		var cand: int = Cards.id(tsn, r)
		if cand != gn.trump_card and not gn.hands[1].has(cand):
			played_trump = cand
			break
	gn.say(2, "none")
	# Simulate 1 draw + 1 trump play while keeping the 40-card partition valid.
	gn.deck.pop_back()
	gn.played.append(played_trump)
	gn.history.append({ "t": "d", "p": 2, "c": 0 })
	gn.history.append({ "t": "p", "p": 2, "c": played_trump, "deck_n": gn.deck.size(), "lead": 0 })
	var ok_none_played: bool = true
	for _t in range(40):
		var wn := BriscolaAI4.determinize(gn, 1, rng)
		for x in wn.hands[2]:
			if Cards.suit(x) == tsn:
				ok_none_played = false
	_check(ok_none_played, "talk: 'none' + 1 draw + 1 trump played leaves 0 trumps in sampled hand")

	# Claims stay true after speaker plays
	var claims: int = 0
	var stale: int = 0
	var lvls: Array[String] = ["easy", "medium", "hard"]
	for seed_val in range(1, 151):
		var gc := GameState.create(7000 + seed_val, (seed_val % 4) + 1, 4)
		var lvl: String = lvls[seed_val % 3]
		while not gc.is_over():
			var p: int = gc.turn
			var idx: int = BriscolaAI4.choose(gc.clone(true), p, "medium" if lvl == "hard" else lvl, rng)
			var kind: String = BriscolaAI4.speak(gc, p, idx, lvl, rng)
			if kind != "":
				gc.say(p, kind)
			gc.play(p, idx)
			if kind != "" and Talk.CLAIM.has(kind):
				claims += 1
				if not Talk.is_true(kind, gc.hands[p], gc.trump_suit):
					stale += 1
			if gc.table.size() == 4:
				gc.resolve()
				gc.draw_phase()
	_check(claims > 50 and stale == 0, "talk: claims stay true after speaker plays (%d of %d stale)" % [stale, claims])

	# Every level returns legal move mid-game
	for lvl in ["easy", "medium", "hard"]:
		var g5 := GameState.create(555, 4, 4)
		for _k in range(6):
			g5.play(g5.turn, 0)
			if g5.table.size() == 4:
				g5.resolve()
				g5.draw_phase()
		var p: int = g5.turn
		var idx: int = BriscolaAI4.choose(g5.clone(true), p, lvl, rng)
		_check(idx >= 0 and idx < g5.hands[p].size(), "4p %s returns a legal move" % lvl)


func _audio_synth_test() -> void:
	var mm: Node = (load("res://src/autoload/music_manager.gd") as GDScript).new()
	for i in range(4):
		var stats: Dictionary = mm.benchmark_render(60.0, i)
		_check(float(stats["peak"]) > 0.05 and float(stats["peak"]) <= 1.0, "music song %d peak valid (%.3f)" % [i, stats["peak"]])
		_check(float(stats["rms"]) > 0.01, "music song %d rms non-zero (%.3f)" % [i, stats["rms"]])
		_check(float(stats["realtime_ratio"]) < 0.20, "music song %d renders fast over 60s (ratio %.3f)" % [i, stats["realtime_ratio"]])
		_check(int(stats["max_voices"]) <= mm.MAX_VOICES, "music song %d max voices bounded (%d <= %d)" % [i, stats["max_voices"], mm.MAX_VOICES])
		print("MUSIC song %d (%s): 60s render %.3fs (ratio %.3f), max_voices %d, peak %.3f, rms %.3f" % [
			i, mm.STYLES[i]["name"], stats["render_seconds"], stats["realtime_ratio"], stats["max_voices"], stats["peak"], stats["rms"]
		])
	mm.free()


func _play_match(l1: String, l2: String, seed_val: int, budget: float) -> Dictionary:
	var g := GameState.create(seed_val, (seed_val % 2) + 1, 2)
	var levels: Array[String] = ["", l1, l2]
	while not g.is_over():
		var p: int = g.turn
		var lvl: String = levels[p]
		var t0: int = Time.get_ticks_usec()
		var idx: int
		if lvl == "insane":
			var res: Dictionary = BriscolaAI.insane(g.clone(true), p, rng, { "budget": budget })
			idx = res["choice"]
			sample_count[lvl] = sample_count.get(lvl, 0) + int(res["samples"])
		else:
			idx = BriscolaAI.choose(g.clone(true), p, lvl, rng)
		var dt: float = float(Time.get_ticks_usec() - t0) / 1_000_000.0
		move_time[lvl] = move_time.get(lvl, 0.0) + dt
		move_count[lvl] = move_count.get(lvl, 0) + 1
		g.play(p, idx)
		if g.table.size() == 2:
			g.resolve()
			g.draw_phase()
	return { "result": g.result(), "scores": g.scores }


func _tournament(a: String, b: String, deals: int, offset: int, budget: float) -> void:
	var wa: int = 0
	var wb: int = 0
	var dr: int = 0
	var diff: int = 0
	for s in range(offset + 1, offset + deals + 1):
		for swap in range(2):
			var out: Dictionary
			var r: int
			if swap == 0:
				out = _play_match(a, b, s, budget)
				r = out["result"]
				diff += out["scores"][1] - out["scores"][2]
			else:
				out = _play_match(b, a, s, budget)
				r = out["result"]
				if r != 0:
					r = 3 - r
				diff += out["scores"][2] - out["scores"][1]
			if r == 1:
				wa += 1
			elif r == 2:
				wb += 1
			else:
				dr += 1
	var total_g: int = deals * 2
	print("%-7s vs %-7s  %3d-%3d-%2d  win%% %5.1f  avg diff %+.1f" % [a, b, wa, wb, dr, 100.0 * wa / float(total_g), float(diff) / float(total_g)])


func _play_match4(la: String, lb: String, seed_val: int, budget: float) -> Dictionary:
	var g := GameState.create(seed_val, (seed_val % 4) + 1, 4)
	var levels: Array[String] = ["", la, lb, la, lb]
	while not g.is_over():
		var p: int = g.turn
		var lvl: String = levels[p]
		var t0: int = Time.get_ticks_usec()
		var idx: int = BriscolaAI4.choose(g.clone(true), p, lvl, rng, budget)
		var dt: float = float(Time.get_ticks_usec() - t0) / 1_000_000.0
		var key: String = lvl + "(4p)"
		move_time[key] = move_time.get(key, 0.0) + dt
		move_count[key] = move_count.get(key, 0) + 1
		var kind: String = BriscolaAI4.speak(g, p, idx, lvl, rng)
		if kind != "":
			g.say(p, kind)
		g.play(p, idx)
		if g.table.size() == 4:
			g.resolve()
			g.draw_phase()
	return { "result": g.result(), "scores": g.scores }


func _tournament4(a: String, b: String, deals: int, offset: int, budget: float) -> void:
	var wa: int = 0
	var wb: int = 0
	var dr: int = 0
	var diff: int = 0
	for s in range(offset + 1, offset + deals + 1):
		for swap in range(2):
			var out: Dictionary
			var r: int
			if swap == 0:
				out = _play_match4(a, b, s, budget)
				r = out["result"]
				diff += out["scores"][1] - out["scores"][2]
			else:
				out = _play_match4(b, a, s, budget)
				r = out["result"]
				if r != 0:
					r = 3 - r
				diff += out["scores"][2] - out["scores"][1]
			if r == 1:
				wa += 1
			elif r == 2:
				wb += 1
			else:
				dr += 1
	var total_g: int = deals * 2
	print("4p %-7s vs %-7s  %3d-%3d-%2d  win%% %5.1f  avg diff %+.1f" % [a, b, wa, wb, dr, 100.0 * wa / float(total_g), float(diff) / float(total_g)])
