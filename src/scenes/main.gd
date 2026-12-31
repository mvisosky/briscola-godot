extends Control
## Root shell hosting the procedural felt background, active scene, global overlays,
## hotkeys (F2, F11, M, N), and automated verification/autoplay CLI runners.

const MENU_SCENE := preload("res://src/scenes/menu_scene.tscn")
const DECKS_SCENE := preload("res://src/scenes/decks_scene.tscn")
const PLAY_SCENE := preload("res://src/scenes/play_scene.tscn")
const RESULT_SCENE := preload("res://src/scenes/result_scene.tscn")

@onready var playfield: Control = $Playfield
@onready var scene_container: Node2D = $Playfield/SceneContainer
@onready var overlay_playfield: Control = $OverlayCanvas/OverlayPlayfield
@onready var options_overlay: OptionsOverlay = $OverlayCanvas/OverlayPlayfield/OptionsOverlay
@onready var gallery_overlay: DeckGalleryOverlay = $OverlayCanvas/OverlayPlayfield/DeckGalleryOverlay

var current_scene: Node = null
var autoplay_speed: float = 0.0
var _verify_dir: String = ""
var _verify_deck: String = ""
var _verify_card_tooltip: bool = false
var _verify_no_card_tooltip: bool = false
var _verify_window: bool = false
var _test_crash: bool = false


func _ready() -> void:
	# All UI coordinates are computed manually in playfield space; prevent Godot's automatic
	# Control RTL mirroring from shifting manually placed controls off-screen in ar/he.
	layout_direction = Control.LAYOUT_DIRECTION_LTR
	playfield.layout_direction = Control.LAYOUT_DIRECTION_LTR
	overlay_playfield.layout_direction = Control.LAYOUT_DIRECTION_LTR
	LayoutMetrics.layout_changed.connect(_on_layout_changed)
	_on_layout_changed()

	options_overlay.browse_decks_requested.connect(func(): switch_scene("decks"))

	for a in OS.get_cmdline_user_args():
		if a.begins_with("--verify-shots="):
			_verify_dir = a.substr("--verify-shots=".length())
		elif a.begins_with("--verify-deck="):
			_verify_deck = a.substr("--verify-deck=".length())
		elif a == "--verify-card-tooltip":
			_verify_card_tooltip = true
		elif a == "--verify-no-card-tooltip":
			_verify_no_card_tooltip = true
		elif a == "--verify-window":
			_verify_window = true
		elif a == "--autoplay":
			autoplay_speed = 3.0
		elif a == "--autoplay4":
			autoplay_speed = 3.0
		elif a == "--test-crash" and OS.is_debug_build():
			_test_crash = true

	if not _verify_deck.is_empty() and DeckManager.set_style(_verify_deck):
		AppSettings.deck_id = DeckManager.current_id
	if _verify_card_tooltip:
		AppSettings.card_tooltip_enabled = true
	elif _verify_no_card_tooltip:
		AppSettings.card_tooltip_enabled = false

	switch_scene("menu")

	_announce_ready()

	if _verify_window:
		call_deferred("_run_verify_window")
	elif not _verify_dir.is_empty():
		call_deferred("_run_verify_shots")
	elif _test_crash and OS.is_debug_build():
		CrashReporter.call_deferred("trigger_test_crash")


## One log line for device checks (adb logcat), printed once the menu is really on screen: the first
## frame can take seconds on a device (shader compilation), and touches sent before it are lost.
## It also states the layout the device was given and the visible bounds it lays out against.
func _announce_ready() -> void:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	print("Briscola ready: %s layout, canvas %dx%d, bounds left=%d top=%d right=%d bottom=%d" % [
		"phone" if LayoutMetrics.is_portrait else ("tablet" if LayoutMetrics.is_mobile else "desktop"),
		int(LayoutMetrics.viewport_size.x), int(LayoutMetrics.viewport_size.y),
		int(LayoutMetrics.left), int(LayoutMetrics.top), int(LayoutMetrics.right), int(LayoutMetrics.bottom)])


func _on_layout_changed() -> void:
	playfield.position = LayoutMetrics.playfield_offset
	overlay_playfield.position = LayoutMetrics.playfield_offset


func switch_scene(scene_name: String, params: Dictionary = {}) -> void:
	if current_scene != null:
		current_scene.queue_free()
		current_scene = null

	var packed: PackedScene
	match scene_name:
		"menu": packed = MENU_SCENE
		"decks": packed = DECKS_SCENE
		"play": packed = PLAY_SCENE
		"result": packed = RESULT_SCENE
		_: packed = MENU_SCENE

	current_scene = packed.instantiate()
	scene_container.add_child(current_scene)
	CrashReporter.log_breadcrumb("scene:" + scene_name)
	CrashReporter.set_key_string("active_scene", scene_name)
	if scene_name == "play":
		var mode_str: String = "%dv%d" % [int(AppSettings.players_mode / 2), int(AppSettings.players_mode / 2)]
		var diff_str: String = str(params.get("difficulty", "medium"))
		CrashReporter.set_key_string("game_mode", mode_str)
		CrashReporter.set_key_string("difficulty", diff_str)
		CrashReporter.set_key_int("match_target", AppSettings.match_best_of)
		CrashReporter.set_key_string("deck_id", AppSettings.deck_id)
		CrashReporter.log_event("match_started", "mode", mode_str)
	if current_scene.has_method("enter"):
		current_scene.enter(self, params)


func open_options() -> void:
	options_overlay.open()


func open_gallery(style_id: String = "") -> void:
	gallery_overlay.open(style_id)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var k: Key = event.keycode
		if k == KEY_F2:
			if gallery_overlay.is_open:
				gallery_overlay.close()
			else:
				gallery_overlay.open()
			get_viewport().set_input_as_handled()
			return
		if k == KEY_F11:
			AppSettings.toggle_fullscreen()
			get_viewport().set_input_as_handled()
			return
		if k == KEY_M:
			AppSettings.toggle_mute()
			get_viewport().set_input_as_handled()
			return
		if k == KEY_N:
			AppSettings.toggle_music()
			get_viewport().set_input_as_handled()
			return

		if gallery_overlay.is_open:
			if k == KEY_ESCAPE:
				gallery_overlay.close()
			elif k == KEY_LEFT:
				gallery_overlay.step_style(-1)
			elif k == KEY_RIGHT:
				gallery_overlay.step_style(1)
			get_viewport().set_input_as_handled()
			return

		if options_overlay.is_open:
			if options_overlay.handle_key(k):
				get_viewport().set_input_as_handled()
			return

		if current_scene != null and current_scene.has_method("handle_key"):
			if current_scene.handle_key(k):
				get_viewport().set_input_as_handled()


func _save_shot(filename: String) -> void:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(_verify_dir)
	img.save_png(_verify_dir.path_join(filename))


func _run_verify_shots() -> void:
	var dev: String = LayoutMetrics.simulated_device if not LayoutMetrics.simulated_device.is_empty() else "desktop"
	var phone: bool = (dev == "phone")
	StyledButton.hover_enabled = false
	await get_tree().create_timer(0.4).timeout
	await _save_shot("%s_menu.png" % dev)

	if phone:
		AppSettings.players_mode = 4
		current_scene._build()
		await _save_shot("%s_menu2v2.png" % dev)
		AppSettings.players_mode = 2
		current_scene._build()

	if dev == "desktop" or phone:
		current_scene.open_how_to_play()
		await _save_shot("%s_rules.png" % dev)
		current_scene.close_how_to_play()

		open_gallery("primiera_bolognese")
		await _save_shot("%s_gallery.png" % dev)
		gallery_overlay.close()

	switch_scene("decks")
	await get_tree().create_timer(0.15).timeout
	await _save_shot("%s_decks.png" % dev)

	open_options()
	await get_tree().create_timer(0.15).timeout
	await _save_shot("%s_options.png" % dev)
	options_overlay.open_language_picker()
	await get_tree().create_timer(0.15).timeout
	await _save_shot("%s_options_lang.png" % dev)
	options_overlay.close()

	# 1v1 gameplay + card tracker screenshot
	AppSettings.tracker_enabled = true
	autoplay_speed = 4.0
	switch_scene("play", { "level": "hard", "n": 2, "match": MatchState.create(3) })
	await get_tree().create_timer(3.2).timeout
	await _save_shot("%s_play1v1_tracker.png" % dev)

	# Tracker closed, pause menu, and the 61-point prompt.
	AppSettings.toggle_tracker()
	await _save_shot("%s_play1v1.png" % dev)
	current_scene._set_paused(true)
	await _save_shot("%s_play1v1_pause.png" % dev)
	current_scene._set_paused(false)
	current_scene._prompt_data = { "winner": 1, "t": 1.0 }
	for pb in current_scene._prompt_buttons:
		pb.visible = true
	current_scene._ui_layer.queue_redraw()
	await _save_shot("%s_play1v1_prompt.png" % dev)
	current_scene._prompt_data = {}
	for pb in current_scene._prompt_buttons:
		pb.visible = false
	current_scene._ui_layer.queue_redraw()
	AppSettings.toggle_tracker()

	if dev == "desktop":
		open_options()
		DeckManager.step_style(1)
		await get_tree().create_timer(0.15).timeout
		await _save_shot("%s_play1v1_options.png" % dev)
		options_overlay.close()
		DeckManager.step_style(-1)

	# 2v2 gameplay screenshot
	AppSettings.tracker_enabled = false
	switch_scene("play", { "level": "hard", "n": 4 })
	await get_tree().create_timer(3.0).timeout
	await _save_shot("%s_play2v2.png" % dev)

	# Stop autoplay, wait for the human turn, then capture the table-talk menu and speech bubble.
	autoplay_speed = 0.0
	Engine.time_scale = 4.0
	for _i in range(2400):
		if current_scene._awaiting:
			break
		await get_tree().process_frame
	Engine.time_scale = 1.0
	if current_scene._awaiting:
		await _save_shot("%s_play2v2_turn.png" % dev)
		current_scene._talk_open = true
		current_scene._ui_layer.queue_redraw()
		await _save_shot("%s_play2v2_talk.png" % dev)
		# Say the first thing the rules allow, to capture the human speech bubble.
		for ki in range(Talk.KINDS.size()):
			if current_scene._choose_talk(ki):
				break
		await get_tree().create_timer(0.4).timeout
		await _save_shot("%s_play2v2_bubble.png" % dev)
		current_scene._talk_open = false
	autoplay_speed = 4.0

	if dev == "desktop":
		open_options()
		await get_tree().create_timer(0.15).timeout
		await _save_shot("%s_play2v2_options.png" % dev)
		options_overlay.close()

	# Result screen screenshot with simulated finished game
	var g := GameState.create(77, 2, 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	while not g.is_over():
		g.play(g.turn, rng.randi_range(0, g.hands[g.turn].size() - 1))
		if g.table.size() == 2:
			g.resolve()
			g.draw_phase()
	var seats := { 2: { "portrait": PortraitNode.new("easy"), "name": "Nonna Rosa", "partner": false } }
	switch_scene("result", { "game": g, "level": "easy", "n": 2, "seats": seats, "match": null })
	await get_tree().create_timer(0.8).timeout
	await _save_shot("%s_result.png" % dev)

	print("Captured verification shots for '%s' in %s" % [dev, _verify_dir])
	get_tree().quit(0)


func _wait_frames(n: int) -> void:
	for _i in range(n):
		await get_tree().process_frame


func _run_verify_window() -> void:
	await _wait_frames(4)
	var win := get_window()
	var ok: bool = true
	var embedded := AppSettings.is_embedded_in_editor()
	if embedded:
		print("FAIL: running embedded during standalone verify")
		get_tree().quit(1)
		return

	var sz0 := win.size
	print("WINDOW initial size=%s fullscreen=%s" % [str(sz0), str(AppSettings.is_fullscreen())])

	var dir1: int = 1 if AppSettings.can_step_window_size(1) else -1
	AppSettings.step_window_size(dir1)
	await _wait_frames(5)
	var sz1 := win.size
	print("WINDOW after step(%d) size=%s" % [dir1, str(sz1)])
	if (dir1 > 0 and sz1.x <= sz0.x) or (dir1 < 0 and sz1.x >= sz0.x):
		print("FAIL: step(%d) did not change size cleanly (%s -> %s)" % [dir1, str(sz0), str(sz1)])
		ok = false

	AppSettings.step_window_size(-dir1)
	await _wait_frames(5)
	var sz2 := win.size
	print("WINDOW after step(%d) size=%s" % [-dir1, str(sz2)])
	if (dir1 > 0 and sz2.x >= sz1.x) or (dir1 < 0 and sz2.x <= sz1.x):
		print("FAIL: step(%d) did not restore size (%s -> %s)" % [-dir1, str(sz1), str(sz2)])
		ok = false

	AppSettings.set_fullscreen(true)
	await _wait_frames(5)
	var fs1 := AppSettings.is_fullscreen()
	print("WINDOW after set_fullscreen(true) fullscreen=%s size=%s" % [str(fs1), str(win.size)])
	if not fs1:
		print("FAIL: set_fullscreen(true) did not enter fullscreen")
		ok = false

	AppSettings.set_fullscreen(false)
	await _wait_frames(5)
	var fs2 := AppSettings.is_fullscreen()
	var sz3 := win.size
	print("WINDOW after set_fullscreen(false) fullscreen=%s size=%s expected=(%d, %d)" % [str(fs2), str(sz3), AppSettings.window_width, AppSettings.window_height])
	if fs2 or sz3.x != AppSettings.window_width or sz3.y != AppSettings.window_height:
		print("FAIL: set_fullscreen(false) did not exit fullscreen and restore %dx%d" % [AppSettings.window_width, AppSettings.window_height])
		ok = false

	print("WINDOW_VERIFY %s" % ("PASS" if ok else "FAIL"))
	get_tree().quit(0 if ok else 1)
