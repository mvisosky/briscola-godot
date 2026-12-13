extends Node
## Win/loss/draw record per difficulty and mode, saved in user://stats.cfg.

const STATS_PATH := "user://stats.cfg"
const LEVELS: Array[String] = ["easy", "medium", "hard", "insane"]

var data: Dictionary = {}


func _ready() -> void:
	_init_defaults()
	load_stats()


func _init_defaults() -> void:
	for prefix in ["", "team_"]:
		for lvl in LEVELS:
			data[prefix + lvl] = { "w": 0, "l": 0, "d": 0 }


static func key(level: String, n: int) -> String:
	return ("team_" if n == 4 else "") + level


func load_stats() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(STATS_PATH) != OK:
		return
	for k in data.keys():
		data[k] = {
			"w": int(cfg.get_value(k, "w", 0)),
			"l": int(cfg.get_value(k, "l", 0)),
			"d": int(cfg.get_value(k, "d", 0)),
		}


func save_stats() -> void:
	var cfg := ConfigFile.new()
	for k in data.keys():
		var r: Dictionary = data[k]
		cfg.set_value(k, "w", r["w"])
		cfg.set_value(k, "l", r["l"])
		cfg.set_value(k, "d", r["d"])
	cfg.save(STATS_PATH)


## outcome: "w" | "l" | "d"
func record(p_key: String, outcome: String) -> void:
	if not data.has(p_key):
		return
	data[p_key][outcome] = int(data[p_key][outcome]) + 1
	save_stats()


func line(p_key: String) -> String:
	var r: Dictionary = data.get(p_key, { "w": 0, "l": 0, "d": 0 })
	return "Won %d  ·  Lost %d  ·  Drawn %d" % [r["w"], r["l"], r["d"]]
