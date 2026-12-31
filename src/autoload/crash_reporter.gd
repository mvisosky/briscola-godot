extends Node
## Safe GDScript bridge to the Android BriscolaCrashlytics plugin (no-op on desktop/headless).

var _plugin: Object = null


func _ready() -> void:
	if Engine.has_singleton("BriscolaCrashlytics"):
		_plugin = Engine.get_singleton("BriscolaCrashlytics")
		print("CrashReporter: BriscolaCrashlytics singleton active")
		_sync_environment_keys()
		LayoutMetrics.layout_changed.connect(_sync_layout_keys)


func is_active() -> bool:
	return _plugin != null


func log_breadcrumb(message: String) -> void:
	if _plugin != null and not message.is_empty():
		_plugin.call("log", message)


func set_key_string(key: String, value: String) -> void:
	if _plugin != null and not key.is_empty():
		_plugin.call("setCustomKeyString", key, value)


func set_key_bool(key: String, value: bool) -> void:
	if _plugin != null and not key.is_empty():
		_plugin.call("setCustomKeyBool", key, value)


func set_key_int(key: String, value: int) -> void:
	if _plugin != null and not key.is_empty():
		_plugin.call("setCustomKeyInt", key, value)


func record_non_fatal(message: String) -> void:
	if _plugin != null:
		_plugin.call("recordNonFatal", message)


func set_collection_enabled(enabled: bool) -> void:
	if _plugin != null:
		_plugin.call("setCrashlyticsCollectionEnabled", enabled)


func log_event(event_name: String, param_key: String = "", param_value: String = "") -> void:
	if _plugin != null and not event_name.is_empty():
		_plugin.call("logAnalyticsEvent", event_name, param_key, param_value)


func trigger_test_crash() -> void:
	if not OS.is_debug_build():
		return
	if _plugin != null:
		_plugin.call("forceTestCrash")


func _sync_environment_keys() -> void:
	set_key_string("platform", OS.get_name())
	set_key_string("deck_id", AppSettings.deck_id)
	set_key_string("app_locale", AppSettings.active_locale)
	_sync_layout_keys()


func _sync_layout_keys() -> void:
	var layout_mode: String = "phone" if LayoutMetrics.is_portrait else ("tablet" if LayoutMetrics.is_mobile else "desktop")
	set_key_string("layout_mode", layout_mode)
	set_key_string("viewport_size", "%dx%d" % [int(LayoutMetrics.viewport_size.x), int(LayoutMetrics.viewport_size.y)])
