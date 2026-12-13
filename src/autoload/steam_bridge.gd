extends Node
## Optional Steamworks wrapper (GodotSteam). Clean no-op when Steam is absent.

var available: bool = false
var initialized: bool = false
var _steam: Object = null


func _ready() -> void:
	if OS.has_feature("windows") or OS.has_feature("linux") or OS.has_feature("macos"):
		if Engine.has_singleton("Steam"):
			_steam = Engine.get_singleton("Steam")
			available = true
			var res = _steam.call("steamInitEx")
			if typeof(res) == TYPE_DICTIONARY and res.get("status", 1) == 0:
				initialized = true


func _process(_delta: float) -> void:
	if initialized and _steam != null:
		_steam.call("run_callbacks")


func set_rich_presence(status_text: String) -> void:
	if initialized and _steam != null:
		_steam.call("setRichPresence", "status", status_text)
