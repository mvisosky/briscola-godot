extends Node
## Registry and cached texture loader for all 11 card decks.

const CARD_W := 240.0
const CARD_H := 400.0
const CARD_PAD := 8.0
const SHADOW_PAD := 24.0
const CARD_RATIO := CARD_H / CARD_W
const MAX_CACHED_DECKS := 6

var styles: Array[Dictionary] = []
var current_id: String = "classico"
var _cache: Dictionary = {} # style_id -> { "back": Texture2D, "faces": Array[Texture2D], "suits": Array[Texture2D] }
var _cache_lru: Array[String] = []
var _preview_cache: Dictionary = {} # style_id -> { key: Variant -> Texture2D }

var _preload_styles: Array[String] = []
var _staging_id: String = ""
var _staging_idx: int = 0
var _staging_back: Texture2D = null
var _staging_faces: Array[Texture2D] = []
var _staging_suits: Array[Texture2D] = []
var _soft_card_tex: Texture2D = null


func _ready() -> void:
	styles = DeckStyles.get_all_styles()
	if not set_style(AppSettings.deck_id):
		AppSettings.deck_id = "classico"
		set_style("classico")
	if OS.has_feature("headless") or DisplayServer.get_name() == "headless":
		set_process(false)
		return
	_schedule_neighbor_preload()


func _schedule_neighbor_preload() -> void:
	if OS.has_feature("headless") or DisplayServer.get_name() == "headless":
		return
	if styles.is_empty():
		return
	var idx: int = style_index(current_id)
	var next_id: String = styles[(idx + 1) % styles.size()]["id"]
	var prev_id: String = styles[(idx - 1 + styles.size()) % styles.size()]["id"]
	_preload_styles.clear()
	for cand in [next_id, prev_id]:
		if not _cache.has(cand) and cand != _staging_id and not _preload_styles.has(cand):
			_preload_styles.append(cand)
	set_process(not _preload_styles.is_empty() or not _staging_id.is_empty())


func _process(_dt: float) -> void:
	if _staging_id.is_empty():
		while not _preload_styles.is_empty():
			var next_id: String = _preload_styles.pop_front()
			if not _cache.has(next_id):
				_begin_staging(next_id)
				break
		if _staging_id.is_empty():
			set_process(false)
			return

	var base := "res://assets/decks/%s" % _staging_id
	var loaded_this_frame: int = 0
	while loaded_this_frame < 4 and _staging_idx < 45:
		_load_staging_step(base)
		loaded_this_frame += 1

	if _staging_idx >= 45:
		_store_cached(_staging_id, _staging_back, _staging_faces, _staging_suits)
		_staging_id = ""
		_staging_back = null


func _begin_staging(style_id: String) -> void:
	var base := "res://assets/decks/%s" % style_id
	if not ResourceLoader.exists("%s/back.png" % base):
		return
	_staging_id = style_id
	_staging_idx = 0
	_staging_back = null
	_staging_faces = [null]
	_staging_faces.resize(41)
	_staging_suits = [null]
	_staging_suits.resize(5)


func _load_staging_step(base: String) -> void:
	if _staging_idx == 0:
		_staging_back = load("%s/back.png" % base)
	elif _staging_idx <= 40:
		_staging_faces[_staging_idx] = load("%s/card_%02d.png" % [base, _staging_idx])
	else:
		var s_idx: int = _staging_idx - 40
		_staging_suits[s_idx] = load("%s/suit_%d.png" % [base, s_idx])
	_staging_idx += 1


func _touch_cache(style_id: String) -> void:
	_cache_lru.erase(style_id)
	_cache_lru.append(style_id)
	while _cache_lru.size() > MAX_CACHED_DECKS:
		var evict_id: String = ""
		for candidate in _cache_lru:
			if candidate != current_id and candidate != style_id:
				evict_id = candidate
				break
		if evict_id.is_empty():
			break
		_cache_lru.erase(evict_id)
		_cache.erase(evict_id)


func _store_cached(style_id: String, back_tex: Texture2D, faces: Array[Texture2D], suits: Array[Texture2D]) -> void:
	_cache[style_id] = {
		"back": back_tex,
		"faces": faces,
		"suits": suits,
	}
	_preview_cache.erase(style_id)
	_touch_cache(style_id)


func get_styles() -> Array[Dictionary]:
	return styles


func style_index(style_id: String = "") -> int:
	var sid: String = current_id if style_id.is_empty() else style_id
	for i in range(styles.size()):
		if styles[i]["id"] == sid:
			return i
	return 0


func current_style() -> Dictionary:
	for s in styles:
		if s["id"] == current_id:
			return s
	return styles[0]


func get_style_info(style_id: String) -> Dictionary:
	for s in styles:
		if s["id"] == style_id:
			return s
	return styles[0]


func suit_name(suit: int, style_id: String = "") -> String:
	var sid: String = current_id if style_id.is_empty() else style_id
	return DeckStyles.suit_names(sid)[clampi(suit - 1, 0, 3)]


func suit_name_en(suit: int, style_id: String = "") -> String:
	var sid: String = current_id if style_id.is_empty() else style_id
	return DeckStyles.suit_names_en(sid)[clampi(suit - 1, 0, 3)]


func suit_name_gloss(suit: int, style_id: String = "") -> String:
	var sid: String = current_id if style_id.is_empty() else style_id
	return DeckStyles.suit_names_gloss(sid)[clampi(suit - 1, 0, 3)]


func deck_blurb(style_id: String = "") -> String:
	var sid: String = current_id if style_id.is_empty() else style_id
	return DeckStyles.blurb(sid)


func country_code(style_id: String = "") -> String:
	var sid: String = current_id if style_id.is_empty() else style_id
	return DeckStyles.country_code(sid)


func rank_name(rank: int, style_id: String = "") -> String:
	var sid: String = current_id if style_id.is_empty() else style_id
	return DeckStyles.rank_names(sid)[clampi(rank - 1, 0, 9)]


func tracker_rows(style_id: String = "") -> Array:
	var sid: String = current_id if style_id.is_empty() else style_id
	return DeckStyles.tracker_rows(sid)


func card_name(card_id: int, style_id: String = "") -> String:
	var sid: String = current_id if style_id.is_empty() else style_id
	return DeckStyles.card_name(card_id, sid)


func set_style(style_id: String) -> bool:
	for s in styles:
		if s["id"] == style_id:
			current_id = style_id
			_ensure_loaded(style_id)
			_schedule_neighbor_preload()
			return true
	return false


func step_style(dir: int) -> String:
	var idx: int = style_index(current_id)
	idx = (idx + dir + styles.size()) % styles.size()
	var next_id: String = styles[idx]["id"]
	AppSettings.set_deck(next_id)
	return next_id


func _ensure_loaded(style_id: String) -> void:
	if _cache.has(style_id):
		_touch_cache(style_id)
		return
	var base := "res://assets/decks/%s" % style_id
	if _staging_id == style_id:
		while _staging_idx < 45:
			_load_staging_step(base)
		_store_cached(style_id, _staging_back, _staging_faces, _staging_suits)
		_staging_id = ""
		_staging_back = null
		return
	if not ResourceLoader.exists("%s/back.png" % base):
		return
	var back_tex: Texture2D = load("%s/back.png" % base)
	var faces: Array[Texture2D] = [null]
	for c in range(1, 41):
		faces.append(load("%s/card_%02d.png" % [base, c]))
	var suits: Array[Texture2D] = [null]
	for s in range(1, 5):
		suits.append(load("%s/suit_%d.png" % [base, s]))
	_store_cached(style_id, back_tex, faces, suits)


func get_face(card_id: int, style_id: String = "") -> Texture2D:
	var sid: String = current_id if style_id.is_empty() else style_id
	_ensure_loaded(sid)
	if not _cache.has(sid):
		return null
	return _cache[sid]["faces"][card_id]


func get_back(style_id: String = "") -> Texture2D:
	var sid: String = current_id if style_id.is_empty() else style_id
	_ensure_loaded(sid)
	if not _cache.has(sid):
		return null
	return _cache[sid]["back"]


func get_suit_icon(suit: int, style_id: String = "") -> Texture2D:
	var sid: String = current_id if style_id.is_empty() else style_id
	_ensure_loaded(sid)
	if not _cache.has(sid):
		return null
	return _cache[sid]["suits"][suit]


func get_preview_face(card_id: int, style_id: String) -> Texture2D:
	if _cache.has(style_id):
		return _cache[style_id]["faces"][card_id]
	var bucket: Dictionary = _preview_cache.get(style_id, {})
	if not bucket.has(card_id):
		var path := "res://assets/decks/%s/card_%02d.png" % [style_id, card_id]
		if not ResourceLoader.exists(path):
			return null
		bucket[card_id] = load(path)
		_preview_cache[style_id] = bucket
	return bucket[card_id]


static func padded_card_rect(card_rect: Rect2) -> Rect2:
	var px: float = card_rect.size.x * (CARD_PAD / CARD_W)
	var py: float = card_rect.size.y * (CARD_PAD / CARD_H)
	return Rect2(card_rect.position.x - px, card_rect.position.y - py, card_rect.size.x + px * 2.0, card_rect.size.y + py * 2.0)


static func shadow_card_rect(card_rect: Rect2) -> Rect2:
	var px: float = card_rect.size.x * (SHADOW_PAD / CARD_W)
	var py: float = card_rect.size.y * (SHADOW_PAD / CARD_H)
	return Rect2(card_rect.position.x - px, card_rect.position.y - py, card_rect.size.x + px * 2.0, card_rect.size.y + py * 2.0)


func get_soft_card_tex() -> Texture2D:
	if _soft_card_tex != null:
		return _soft_card_tex
	if OS.has_feature("headless") or DisplayServer.get_name() == "headless":
		return null
	var half_w: float = CARD_W * 0.5 + SHADOW_PAD
	var half_h: float = CARD_H * 0.5 + SHADOW_PAD
	var iw: int = int(half_w)
	var ih: int = int(half_h)
	var img := Image.create(iw, ih, false, Image.FORMAT_RGBA8)
	var r: float = 18.0
	var bx: float = CARD_W * 0.5 - r
	var by: float = CARD_H * 0.5 - r
	for py_i in range(ih):
		var cy: float = (float(py_i) + 0.5) * 2.0 - half_h
		var qy: float = absf(cy) - by
		for px_i in range(iw):
			var cx: float = (float(px_i) + 0.5) * 2.0 - half_w
			var qx: float = absf(cx) - bx
			var d: float = Vector2(maxf(qx, 0.0), maxf(qy, 0.0)).length() + minf(maxf(qx, qy), 0.0) - r
			var t: float = clampf((d + 3.0) / 17.0, 0.0, 1.0)
			var a: float = 1.0 - t * t * (3.0 - 2.0 * t)
			img.set_pixel(px_i, py_i, Color(1.0, 1.0, 1.0, a))
	img.generate_mipmaps()
	_soft_card_tex = ImageTexture.create_from_image(img)
	return _soft_card_tex


func get_preview_back(style_id: String) -> Texture2D:
	if _cache.has(style_id):
		return _cache[style_id]["back"]
	var bucket: Dictionary = _preview_cache.get(style_id, {})
	if not bucket.has(0):
		var path := "res://assets/decks/%s/back.png" % style_id
		if not ResourceLoader.exists(path):
			return null
		bucket[0] = load(path)
		_preview_cache[style_id] = bucket
	return bucket[0]
