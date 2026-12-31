extends Node
## Persistent user options, window sizing presets, and global audio/visual toggles.

signal settings_changed
signal deck_changed(style_id: String)
signal tracker_toggled(enabled: bool)
signal quips_toggled(enabled: bool)
signal card_tooltip_toggled(enabled: bool)
signal language_changed(locale: String)

const CFG_PATH := "user://options.cfg"
const PRESETS: Array[Vector2i] = [
	Vector2i(960, 600),
	Vector2i(1120, 700),
	Vector2i(1280, 800),
	Vector2i(1440, 900),
	Vector2i(1600, 1000),
	Vector2i(1680, 1050),
	Vector2i(1920, 1200),
	Vector2i(2560, 1600),
]

var music_volume: float = 1.0
var sfx_volume: float = 1.0
var muted: bool = false
var music_enabled: bool = true
var fullscreen: bool = false
var window_width: int = 1280
var window_height: int = 800
var tracker_enabled: bool = false
var quips_enabled: bool = true
var card_tooltip_enabled: bool = false
var deck_id: String = "classico"
var players_mode: int = 2
var match_best_of: int = 1
var language_pref: String = "auto" # "auto" (OS locale) or a supported code from Locales.ALL
var active_locale: String = Locales.DEFAULT_LOCALE
var ignore_saved_window: bool = false
var _override_locale: String = ""


func is_embedded_in_editor() -> bool:
	return Engine.has_method("is_embedded_in_editor") and bool(Engine.call("is_embedded_in_editor"))


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--verify-shots") or a.begins_with("--simulate-device=") or a == "--verify-window":
			ignore_saved_window = true
		elif a.begins_with("--verify-lang="):
			var raw: String = a.substr("--verify-lang=".length())
			if not raw.is_empty() and raw != "saved":
				_override_locale = Locales.resolve_os_locale(raw)
	load_settings()
	apply_language(false)
	apply_volumes()
	get_tree().root.size_changed.connect(_on_root_size_changed)
	if not ignore_saved_window and not LayoutMetrics.is_mobile and not is_embedded_in_editor():
		apply_window()


func _on_root_size_changed() -> void:
	settings_changed.emit()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		remember_window()


func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(CFG_PATH) == OK:
		music_volume = clampf(float(cfg.get_value("audio", "music_volume", 1.0)), 0.0, 1.0)
		sfx_volume = clampf(float(cfg.get_value("audio", "sfx_volume", 1.0)), 0.0, 1.0)
		muted = bool(cfg.get_value("audio", "muted", false))
		music_enabled = bool(cfg.get_value("audio", "music_enabled", true))
		fullscreen = bool(cfg.get_value("display", "fullscreen", false))
		window_width = maxi(800, int(cfg.get_value("display", "width", 1280)))
		window_height = maxi(500, int(cfg.get_value("display", "height", 800)))
		tracker_enabled = bool(cfg.get_value("gameplay", "tracker", false))
		quips_enabled = bool(cfg.get_value("gameplay", "quips", true))
		card_tooltip_enabled = bool(cfg.get_value("gameplay", "card_tooltip", false))
		deck_id = String(cfg.get_value("gameplay", "deck", "classico"))
		if deck_id.ends_with("_v2"):
			deck_id = deck_id.substr(0, deck_id.length() - 3)
		var pm: int = int(cfg.get_value("gameplay", "players", 2))
		players_mode = 4 if pm == 4 else 2
		var bo: int = int(cfg.get_value("gameplay", "best_of", 1))
		match_best_of = bo if bo in MatchState.LENGTHS else 1
		var saved_lang: String = String(cfg.get_value("general", "language", "auto"))
		language_pref = "auto" if saved_lang == "auto" else Locales.resolve_os_locale(saved_lang)


func save_settings() -> void:
	if ignore_saved_window or not _override_locale.is_empty():
		return
	var cfg := ConfigFile.new()
	cfg.set_value("general", "language", language_pref)
	cfg.set_value("audio", "music_volume", snappedf(music_volume, 0.01))
	cfg.set_value("audio", "sfx_volume", snappedf(sfx_volume, 0.01))
	cfg.set_value("audio", "muted", muted)
	cfg.set_value("audio", "music_enabled", music_enabled)
	cfg.set_value("display", "fullscreen", fullscreen)
	cfg.set_value("display", "width", window_width)
	cfg.set_value("display", "height", window_height)
	cfg.set_value("gameplay", "tracker", tracker_enabled)
	cfg.set_value("gameplay", "quips", quips_enabled)
	cfg.set_value("gameplay", "card_tooltip", card_tooltip_enabled)
	cfg.set_value("gameplay", "deck", deck_id)
	cfg.set_value("gameplay", "players", players_mode)
	cfg.set_value("gameplay", "best_of", match_best_of)
	cfg.save(CFG_PATH)


func apply_volumes() -> void:
	var master_idx: int = AudioServer.get_bus_index("Master")
	var sfx_idx: int = AudioServer.get_bus_index("SFX")
	var music_idx: int = AudioServer.get_bus_index("Music")
	if master_idx >= 0:
		AudioServer.set_bus_mute(master_idx, muted)
	if sfx_idx >= 0:
		AudioServer.set_bus_volume_db(sfx_idx, linear_to_db(maxf(0.0001, sfx_volume)))
		AudioServer.set_bus_mute(sfx_idx, sfx_volume <= 0.001)
	if music_idx >= 0:
		AudioServer.set_bus_volume_db(music_idx, linear_to_db(maxf(0.0001, music_volume)))
		AudioServer.set_bus_mute(music_idx, (not music_enabled) or music_volume <= 0.001)


func set_music_volume(v: float) -> void:
	music_volume = clampf(snappedf(v, 0.05), 0.0, 1.0)
	apply_volumes()
	settings_changed.emit()


func set_sfx_volume(v: float) -> void:
	sfx_volume = clampf(snappedf(v, 0.05), 0.0, 1.0)
	apply_volumes()
	settings_changed.emit()


func toggle_mute() -> void:
	muted = not muted
	apply_volumes()
	save_settings()
	settings_changed.emit()


func toggle_music() -> void:
	music_enabled = not music_enabled
	apply_volumes()
	save_settings()
	settings_changed.emit()


func toggle_tracker() -> void:
	tracker_enabled = not tracker_enabled
	save_settings()
	tracker_toggled.emit(tracker_enabled)
	settings_changed.emit()


func toggle_quips() -> void:
	quips_enabled = not quips_enabled
	save_settings()
	quips_toggled.emit(quips_enabled)
	settings_changed.emit()


func toggle_card_tooltip() -> void:
	card_tooltip_enabled = not card_tooltip_enabled
	save_settings()
	card_tooltip_toggled.emit(card_tooltip_enabled)
	settings_changed.emit()


func set_deck(id: String) -> void:
	if deck_id != id:
		deck_id = id
		DeckManager.set_style(id)
		save_settings()
		deck_changed.emit(id)
		settings_changed.emit()


func set_players_mode(n: int) -> void:
	players_mode = 4 if n == 4 else 2
	save_settings()


func cycle_match_length() -> void:
	var idx: int = MatchState.LENGTHS.find(match_best_of)
	match_best_of = MatchState.LENGTHS[(idx + 1) % MatchState.LENGTHS.size()]
	save_settings()


func apply_language(emit_signals: bool = true) -> void:
	var next_loc: String
	if not _override_locale.is_empty():
		next_loc = _override_locale
	elif language_pref == "auto":
		next_loc = Locales.resolve_os_locale(OS.get_locale())
	else:
		next_loc = Locales.resolve_os_locale(language_pref)
	active_locale = next_loc
	TranslationServer.set_locale(active_locale)
	# Refresh locale-prioritized CJK SystemFont fallback order.
	DrawUtils.ui_font()
	CrashReporter.set_key_string("app_locale", active_locale)
	if emit_signals:
		language_changed.emit(active_locale)
		settings_changed.emit()


func set_language(pref: String) -> void:
	var next_pref: String = "auto" if pref == "auto" else Locales.resolve_os_locale(pref)
	var prev_loc: String = active_locale
	var prev_pref: String = language_pref
	_override_locale = ""
	language_pref = next_pref
	apply_language(false)
	save_settings()
	if active_locale != prev_loc or language_pref != prev_pref:
		language_changed.emit(active_locale)
		settings_changed.emit()


func step_language(dir: int) -> void:
	var opts: Array[String] = ["auto"]
	opts.append_array(Locales.codes())
	var idx: int = opts.find(language_pref)
	if idx < 0:
		idx = 0
	idx = (idx + dir + opts.size()) % opts.size()
	set_language(opts[idx])


func is_fullscreen() -> bool:
	var win := get_window()
	if win != null:
		return win.mode == Window.MODE_FULLSCREEN or win.mode == Window.MODE_EXCLUSIVE_FULLSCREEN
	var mode := DisplayServer.window_get_mode()
	return mode == DisplayServer.WINDOW_MODE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN


func set_fullscreen(on: bool) -> void:
	if LayoutMetrics.is_mobile or is_embedded_in_editor():
		return
	var win := get_window()
	if on and win != null and win.mode == Window.MODE_WINDOWED:
		var cur_sz := win.size
		if cur_sz.x >= 800 and cur_sz.y >= 500:
			window_width = cur_sz.x
			window_height = cur_sz.y
	fullscreen = on
	if on:
		if win != null:
			win.mode = Window.MODE_FULLSCREEN
		else:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	else:
		if win != null:
			win.mode = Window.MODE_WINDOWED
		else:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		call_deferred("_apply_windowed_size", window_width, window_height)
	save_settings()
	settings_changed.emit()
	call_deferred("_post_window_change_sync")


func toggle_fullscreen() -> void:
	set_fullscreen(not is_fullscreen())


func fitting_presets() -> Array[Vector2i]:
	var win := get_window()
	var scr: int = win.current_screen if win != null else DisplayServer.window_get_current_screen()
	var usable: Rect2i = DisplayServer.screen_get_usable_rect(scr)
	var out: Array[Vector2i] = []
	for p in PRESETS:
		if p.x <= usable.size.x and p.y <= usable.size.y - 32:
			out.append(p)
	if out.is_empty():
		out.append(PRESETS[0])
	return out


func _apply_windowed_size(w: int, h: int) -> void:
	if LayoutMetrics.is_mobile or is_embedded_in_editor():
		return
	var win := get_window()
	if win != null:
		if win.mode == Window.MODE_MAXIMIZED or win.mode == Window.MODE_FULLSCREEN or win.mode == Window.MODE_EXCLUSIVE_FULLSCREEN:
			win.mode = Window.MODE_WINDOWED
		var usable: Rect2i = DisplayServer.screen_get_usable_rect(win.current_screen)
		win.size = Vector2i(w, h)
		win.position = Vector2i(
			usable.position.x + maxi(0, int((usable.size.x - w) / 2)),
			usable.position.y + maxi(24, int((usable.size.y - h) / 2))
		)
	else:
		var scr: int = DisplayServer.window_get_current_screen()
		var usable: Rect2i = DisplayServer.screen_get_usable_rect(scr)
		DisplayServer.window_set_size(Vector2i(w, h))
		DisplayServer.window_set_position(Vector2i(
			usable.position.x + maxi(0, int((usable.size.x - w) / 2)),
			usable.position.y + maxi(24, int((usable.size.y - h) / 2))
		))
	LayoutMetrics.recompute()
	settings_changed.emit()


func _post_window_change_sync() -> void:
	if not is_inside_tree():
		return
	await get_tree().process_frame
	LayoutMetrics.recompute()
	settings_changed.emit()


func set_window_size(w: int, h: int) -> void:
	if LayoutMetrics.is_mobile or is_embedded_in_editor() or is_fullscreen():
		return
	window_width = w
	window_height = h
	var win := get_window()
	if win != null and win.mode == Window.MODE_MAXIMIZED:
		win.mode = Window.MODE_WINDOWED
	_apply_windowed_size(w, h)
	save_settings()
	call_deferred("_post_window_change_sync")


func _next_window_preset(dir: int) -> Vector2i:
	var win := get_window()
	var cur: Vector2i = win.size if win != null else DisplayServer.window_get_size()
	var list := fitting_presets()
	if dir > 0:
		for p in list:
			if p.x > cur.x:
				return p
	else:
		for i in range(list.size() - 1, -1, -1):
			if list[i].x < cur.x:
				return list[i]
	return Vector2i.ZERO


func can_step_window_size(dir: int) -> bool:
	if LayoutMetrics.is_mobile or is_embedded_in_editor() or is_fullscreen():
		return false
	return _next_window_preset(dir) != Vector2i.ZERO


func step_window_size(dir: int) -> void:
	if LayoutMetrics.is_mobile or is_embedded_in_editor() or is_fullscreen():
		return
	var pick := _next_window_preset(dir)
	if pick != Vector2i.ZERO:
		set_window_size(pick.x, pick.y)


func apply_window() -> void:
	if LayoutMetrics.is_mobile or is_embedded_in_editor():
		return
	var win := get_window()
	var scr: int = win.current_screen if win != null else DisplayServer.window_get_current_screen()
	var usable: Rect2i = DisplayServer.screen_get_usable_rect(scr)
	if window_width <= usable.size.x and window_height <= usable.size.y:
		set_window_size(window_width, window_height)
	if fullscreen:
		set_fullscreen(true)


func remember_window() -> void:
	if ignore_saved_window or LayoutMetrics.is_mobile or is_embedded_in_editor() or is_fullscreen():
		return
	var win := get_window()
	var sz := win.size if win != null else DisplayServer.window_get_size()
	if sz.x >= 800 and sz.y >= 500:
		window_width = sz.x
		window_height = sz.y
		save_settings()
