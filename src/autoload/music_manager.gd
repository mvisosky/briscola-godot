extends Node
## Procedural background music: 4 original "elevator music" songs synthesized on a background thread
## into an AudioStreamGeneratorPlayback buffer with zero main-thread frame hitching.

const RATE := 22050
const CHUNK := 1024
const BASE_VOLUME := 0.42
const TN := 4096
const MAX_VOICES := 40
const MAX_QUEUED_CHUNKS := 20


class Voice extends RefCounted:
	var kind: int = 0
	var age: int = 0
	var ph: float = 0.0
	var inc: float = 0.0
	var amp: float = 0.0
	var env: float = 0.0
	var pl: float = 0.7071
	var pr: float = 0.7071
	var rel: bool = false
	var att: float = 0.0
	var rel_mul: float = 0.0
	var lp: float = 0.0
	var pc: float = 0.0
	var pm: float = 0.0
	var dec_mul: float = 0.0
	var idx: float = 0.0
	var idx_mul: float = 0.0
	var vlen: int = 0
	var vibes: bool = false
	var hp: float = 0.0
	var prev: float = 0.0


const STYLES := [
	{
		"name": "Lounge in D minor", "gain": 1.0, "bpm": 72.0, "beats": 4, "swing": 0.30, "echo": 0.75,
		"bass": "lounge", "drums": "lounge", "lead": "sine", "ep_decay": 1.3,
		"prog": [
			{ "root": 38, "notes": [53, 57, 60, 64] },
			{ "root": 43, "notes": [58, 62, 65, 69] },
			{ "root": 36, "notes": [52, 55, 57, 62] },
			{ "root": 45, "notes": [55, 59, 61, 66] },
			{ "root": 38, "notes": [53, 57, 60, 64] },
			{ "root": 46, "notes": [57, 62, 65, 69] },
			{ "root": 43, "notes": [53, 58, 62, 65] },
			{ "root": 45, "notes": [55, 58, 61, 64] },
		],
		"scale": [62, 64, 65, 67, 69, 72, 74, 76],
		"endings": [69, 64, 74],
		"ep": [[2, 5], [1, 4], [3, 6], [2, 4, 7], [0, 3], [5], [3, 7]],
	},
	{
		"name": "Bossa in F", "gain": 0.78, "bpm": 118.0, "beats": 4, "swing": 0.0, "echo": 0.75,
		"bass": "bossa", "drums": "bossa", "lead": "vibes", "ep_decay": 0.7,
		"prog": [
			{ "root": 41, "notes": [57, 60, 64, 67] },
			{ "root": 43, "notes": [58, 62, 65, 69] },
			{ "root": 45, "notes": [60, 64, 67, 71] },
			{ "root": 38, "notes": [54, 57, 60, 63] },
			{ "root": 43, "notes": [58, 62, 65, 69] },
			{ "root": 36, "notes": [52, 58, 62, 67] },
			{ "root": 41, "notes": [53, 57, 60, 64] },
			{ "root": 36, "notes": [53, 58, 62, 67] },
		],
		"scale": [65, 67, 69, 72, 74, 77, 79, 81],
		"endings": [69, 72, 77],
		"ep": [[1, 3, 6], [0, 3, 5], [2, 5], [1, 4, 6], [0, 3, 6]],
	},
	{
		"name": "Waltz in G", "gain": 0.77, "bpm": 126.0, "beats": 3, "swing": 0.28, "echo": 1.0,
		"bass": "waltz", "drums": "waltz", "lead": "vibes", "ep_decay": 1.0,
		"prog": [
			{ "root": 43, "notes": [54, 57, 59, 62] },
			{ "root": 40, "notes": [55, 59, 62, 66] },
			{ "root": 45, "notes": [55, 59, 60, 64] },
			{ "root": 38, "notes": [54, 59, 60, 64] },
			{ "root": 47, "notes": [54, 57, 62, 64] },
			{ "root": 40, "notes": [56, 59, 62, 65] },
			{ "root": 45, "notes": [55, 60, 64, 67] },
			{ "root": 38, "notes": [55, 60, 62, 64] },
		],
		"scale": [62, 64, 67, 69, 71, 74, 76, 79],
		"endings": [67, 71, 74],
		"ep": [[2, 4], [2, 5], [3], [1, 4], [2, 4, 5]],
	},
	{
		"name": "Easy swing in Bb", "gain": 0.86, "bpm": 100.0, "beats": 4, "swing": 0.36, "echo": 0.667,
		"bass": "walk", "drums": "swing", "lead": "sine", "ep_decay": 0.9,
		"prog": [
			{ "root": 46, "notes": [57, 60, 62, 65] },
			{ "root": 43, "notes": [53, 56, 59, 62] },
			{ "root": 36, "notes": [51, 55, 58, 62], "minor": true },
			{ "root": 41, "notes": [51, 55, 57, 62] },
			{ "root": 38, "notes": [53, 57, 60, 64], "minor": true },
			{ "root": 43, "notes": [53, 57, 59, 64] },
			{ "root": 36, "notes": [55, 58, 62, 63], "minor": true },
			{ "root": 41, "notes": [51, 55, 57, 60] },
		],
		"scale": [62, 65, 67, 70, 72, 74, 77, 79],
		"endings": [70, 74, 65],
		"ep": [[0, 3], [1, 4], [3, 6], [2, 7], [5], [3, 7]],
	},
]

var _sin_tab := PackedFloat32Array()
var _saw_tab := PackedFloat32Array()

var _song_idx: int = 0
var _style: Dictionary = STYLES[0]
var _transpose: int = 0
var _spb: float = 0.0
var _eighth: float = 0.0
var _swing: float = 0.0
var _steps: int = 8
var _gain: float = 1.5
var _rng := RandomNumberGenerator.new()
var _voices: Array[Voice] = []
var _clock: int = 0
var _step: int = 0
var _next_step_at: int = 0
var _melody: Dictionary = {}
var _ep_pattern: Array = []
var _wph1: float = 0.0
var _wph2: float = 0.0
var _noise_seed: int = 12345
var _dl_l := PackedFloat32Array()
var _dl_r := PackedFloat32Array()
var _d_size: int = 1
var _d_idx: int = 0
var _fb_l: float = 0.0
var _fb_r: float = 0.0
var _mlp_l: float = 0.0
var _mlp_r: float = 0.0
var _buf_l := PackedFloat32Array()
var _buf_r := PackedFloat32Array()
var _buf_send := PackedFloat32Array()
var _buf_wob := PackedFloat32Array()
var _max_voices: int = 0

var _player: AudioStreamPlayer
var _playback: AudioStreamGeneratorPlayback
var _thread: Thread
var _mutex := Mutex.new()
var _thread_running: bool = false
var _synth_active: bool = false
var _thread_synth_active: bool = false
var _reset_pending: bool = false
var _reset_idx: int = 0
var _reset_shift: int = 0
var _reset_gen: int = 0
var _free_chunks: Array[PackedVector2Array] = []
var _ready_chunks: Array[PackedVector2Array] = []
var _fade_vol: float = 0.0
var _target_vol: float = 0.0
var _pending: Dictionary = {}
var _song_rng := RandomNumberGenerator.new()


func _ensure_scratch(n: int) -> void:
	if _buf_l.size() < n:
		_buf_l.resize(n)
		_buf_r.resize(n)
		_buf_send.resize(n)
		_buf_wob.resize(n)


func _ready() -> void:
	_build_wavetables()
	_ensure_scratch(CHUNK)
	_song_rng.randomize()
	_reset_synth(0, 0)

	if OS.has_feature("headless") or DisplayServer.get_name() == "headless":
		return

	for _i in range(24):
		var buf := PackedVector2Array()
		buf.resize(CHUNK)
		_free_chunks.append(buf)

	var gen := AudioStreamGenerator.new()
	gen.mix_rate = RATE
	gen.buffer_length = 1.0

	_player = AudioStreamPlayer.new()
	_player.stream = gen
	_player.bus = &"Music"
	_player.volume_db = linear_to_db(0.0001)
	add_child(_player)
	_player.play()
	_playback = _player.get_stream_playback() as AudioStreamGeneratorPlayback

	_thread_running = true
	_thread = Thread.new()
	_thread.start(_audio_thread_loop)


func _exit_tree() -> void:
	_mutex.lock()
	_thread_running = false
	_synth_active = false
	_mutex.unlock()
	if _thread != null and _thread.is_started():
		_thread.wait_to_finish()


func _build_wavetables() -> void:
	_sin_tab.resize(TN + 1)
	_saw_tab.resize(TN + 1)
	for i in range(TN + 1):
		var x: float = float(i) / float(TN)
		_sin_tab[i] = sin(TAU * x)
		var s: float = 0.0
		for h in range(1, 11):
			s += sin(TAU * float(h) * x) / float(h) * (1.0 - float(h - 1) / 12.0)
		_saw_tab[i] = s * 0.55


func _mtof(n: int) -> float:
	return 440.0 * pow(2.0, float(n + _transpose - 69) / 12.0)


func _reset_synth(idx: int, shift: int) -> void:
	_song_idx = clampi(idx, 0, STYLES.size() - 1)
	_style = STYLES[_song_idx]
	_transpose = shift
	_spb = float(RATE) * 60.0 / float(_style["bpm"])
	_eighth = _spb * 0.5
	_swing = float(_style["swing"])
	_steps = int(_style["beats"]) * 2
	_gain = 1.5 * float(_style.get("gain", 1.0))
	_rng.seed = int(Time.get_unix_time_from_system()) + _song_idx + 17
	_voices.clear()
	_clock = 0
	_step = 0
	_next_step_at = 0
	_melody.clear()
	_ep_pattern = []
	_wph1 = 0.0
	_wph2 = 0.0
	_noise_seed = 12345
	_d_size = maxi(1, int(_spb * float(_style["echo"])))
	_dl_l.resize(_d_size)
	_dl_r.resize(_d_size)
	_dl_l.fill(0.0)
	_dl_r.fill(0.0)
	_d_idx = 0
	_fb_l = 0.0
	_fb_r = 0.0
	_mlp_l = 0.0
	_mlp_r = 0.0


func _request_worker_reset(idx: int, shift: int) -> void:
	_song_idx = clampi(idx, 0, STYLES.size() - 1)
	_style = STYLES[_song_idx]
	_mutex.lock()
	_synth_active = false
	_thread_synth_active = false
	_reset_pending = true
	_reset_idx = _song_idx
	_reset_shift = shift
	_reset_gen += 1
	for c in _ready_chunks:
		_free_chunks.append(c)
	_ready_chunks.clear()
	_mutex.unlock()


func new_song() -> void:
	var idx: int = _song_idx
	if STYLES.size() > 1:
		while idx == _song_idx:
			idx = _song_rng.randi_range(0, STYLES.size() - 1)
	var shift: int = _song_rng.randi_range(-2, 2)
	if _player != null and _fade_vol > 0.01:
		_pending = { "idx": idx, "shift": shift }
	else:
		_pending = {}
		if _thread != null and _thread.is_started():
			_request_worker_reset(idx, shift)
		else:
			_reset_synth(idx, shift)


func song_name() -> String:
	return String(_style["name"])


func set_playing(on: bool) -> void:
	_target_vol = 1.0 if on else 0.0


func _process(dt: float) -> void:
	if _player == null:
		return
	var settings: Node = get_node_or_null("/root/AppSettings")
	var m_en: bool = true if settings == null else bool(settings.get("music_enabled"))
	var muted: bool = false if settings == null else bool(settings.get("muted"))
	var m_vol: float = 1.0 if settings == null else float(settings.get("music_volume"))
	var can_play: bool = m_en and not muted and m_vol > 0.001 and _pending.is_empty()
	var goal: float = _target_vol if can_play else 0.0
	var rate: float = 0.5 if goal > _fade_vol else (1.6 if not _pending.is_empty() else 1.2)
	if _fade_vol < goal:
		_fade_vol = minf(goal, _fade_vol + dt * rate)
	elif _fade_vol > goal:
		_fade_vol = maxf(goal, _fade_vol - dt * rate)

	if _fade_vol <= 0.0005:
		if not _pending.is_empty():
			var p_idx: int = int(_pending["idx"])
			var p_shift: int = int(_pending["shift"])
			_pending = {}
			_request_worker_reset(p_idx, p_shift)
			_player.stop()
			_player.play()
			_playback = _player.get_stream_playback() as AudioStreamGeneratorPlayback
			return
		if _thread_synth_active:
			_mutex.lock()
			_synth_active = false
			_thread_synth_active = false
			_mutex.unlock()
		_player.volume_db = -80.0
		return

	_player.volume_db = linear_to_db(maxf(0.0001, _fade_vol * BASE_VOLUME))
	if not _thread_synth_active:
		_mutex.lock()
		_synth_active = true
		_thread_synth_active = true
		_mutex.unlock()

	if _playback != null:
		var avail: int = _playback.get_frames_available()
		var need: int = int(avail / CHUNK)
		if need > 0:
			var batch: Array[PackedVector2Array] = []
			_mutex.lock()
			while batch.size() < need and not _ready_chunks.is_empty():
				batch.append(_ready_chunks.pop_front())
			_mutex.unlock()
			if not batch.is_empty():
				for chunk in batch:
					_playback.push_buffer(chunk)
				_mutex.lock()
				for chunk in batch:
					_free_chunks.append(chunk)
				_mutex.unlock()


func _audio_thread_loop() -> void:
	while true:
		var buf: PackedVector2Array
		var gen_id: int = 0
		_mutex.lock()
		var running: bool = _thread_running
		if _reset_pending:
			_reset_synth(_reset_idx, _reset_shift)
			_reset_pending = false
		var active: bool = _synth_active
		var q_size: int = _ready_chunks.size()
		if running and active and q_size < MAX_QUEUED_CHUNKS:
			gen_id = _reset_gen
			if not _free_chunks.is_empty():
				buf = _free_chunks.pop_back()
			else:
				buf = PackedVector2Array()
				buf.resize(CHUNK)
		_mutex.unlock()

		if not running:
			break
		if buf.is_empty():
			OS.delay_msec(10)
			continue

		_render_chunk(CHUNK, buf)

		_mutex.lock()
		if _reset_gen == gen_id and not _reset_pending and _thread_running:
			_ready_chunks.append(buf)
		else:
			_free_chunks.append(buf)
		_mutex.unlock()


func _step_time(k: int) -> int:
	var t: float = float(k) * _eighth
	if k % 2 == 1:
		t += _swing * _eighth
	return int(t)


func _new_voice(kind: int, pan: float = 0.0, delay: int = 0) -> Voice:
	if _voices.size() >= MAX_VOICES:
		var evict_idx: int = 0
		var best_score: float = 1e9
		for i in range(_voices.size()):
			var ev: Voice = _voices[i]
			var score: float = ev.env * ev.amp
			if ev.kind == 1 and ev.rel:
				score -= 10.0
			if score < best_score:
				best_score = score
				evict_idx = i
		var last_idx: int = _voices.size() - 1
		if evict_idx != last_idx:
			_voices[evict_idx] = _voices[last_idx]
		_voices.pop_back()

	var v := Voice.new()
	v.kind = kind
	v.age = -delay
	v.pl = sqrt(0.5 - pan * 0.5)
	v.pr = sqrt(0.5 + pan * 0.5)
	_voices.append(v)
	return v


func _jitter() -> int:
	return int(_rng.randf() * 0.012 * float(RATE))


func _make_motif(start_idx: int) -> Array:
	var scale: Array = _style["scale"]
	var m: Array = []
	var pos: int = 0
	var idx: int = start_idx
	var lens := [1, 1, 2, 2, 3]
	var steps := [-2, -1, -1, 1, 1, 2]
	while pos < _steps:
		if _rng.randf() < 0.55:
			var l: int = lens[_rng.randi_range(0, 4)]
			m.append({ "pos": pos, "idx": idx, "len": l })
			idx = clampi(idx + steps[_rng.randi_range(0, 5)], 0, scale.size() - 1)
			pos += l
		else:
			pos += 1
	return m


func _write_motif(m: Array, bar_step: int, shift: int) -> void:
	var scale: Array = _style["scale"]
	for n in m:
		var idx: int = clampi(int(n["idx"]) + shift, 0, scale.size() - 1)
		_melody[bar_step + int(n["pos"])] = [scale[idx], n["len"]]


func _compose_phrase(first_step: int) -> void:
	var a := _make_motif(_rng.randi_range(2, 5))
	_write_motif(a, first_step, 0)
	var shifts := [-1, 1, 2]
	_write_motif(a, first_step + _steps, shifts[_rng.randi_range(0, 2)])
	_write_motif(_make_motif(_rng.randi_range(1, 6)), first_step + 2 * _steps, 0)
	var endings: Array = _style["endings"]
	_melody[first_step + 3 * _steps + _rng.randi_range(0, 1)] = [endings[_rng.randi_range(0, endings.size() - 1)], 5]


func _bass_note(note: int, amp: float, beats: float) -> void:
	var v := _new_voice(3, 0.0, _jitter())
	v.inc = _mtof(note) / float(RATE)
	v.amp = amp
	v.vlen = int(_spb * beats)


func _kick(amp: float) -> void:
	var v := _new_voice(5, 0.0, _jitter())
	v.amp = amp


func _rim(amp: float) -> void:
	var v := _new_voice(7, -0.2, _jitter())
	v.amp = amp


func _hat(amp: float) -> void:
	var v := _new_voice(6, 0.35, _jitter())
	v.amp = amp


func _fire_step(k: int) -> void:
	var bar: int = int(k / _steps)
	var pos: int = k % _steps
	var cyc: int = bar % 32
	var prog: Array = _style["prog"]
	var chord: Dictionary = prog[bar % prog.size()]
	var next_root: int = int(prog[(bar + 1) % prog.size()]["root"])
	var drums: bool = cyc >= 8 and cyc < 28
	var kick_on: bool = drums and cyc < 24
	var melodic: bool = (cyc >= 12 and cyc < 16) or (cyc >= 20 and cyc < 24) or cyc >= 28

	if pos == 0:
		var fast_rel_mul: float = exp(-1.0 / (0.25 * float(RATE)))
		for v in _voices:
			if v.kind == 1:
				if v.rel:
					v.rel_mul = fast_rel_mul
				else:
					v.rel = true
		var notes: Array = chord["notes"]
		for j in range(notes.size()):
			var n: int = int(notes[j])
			for side in [-1.0, 1.0]:
				var f: float = _mtof(n) * (1.0 + side * 0.0035)
				var v := _new_voice(1, side * 0.6, (j + 1) * 40)
				v.inc = f / float(RATE)
				v.ph = _rng.randf()
				v.amp = 0.055
				v.att = 1.0 / (0.9 * float(RATE))
				v.rel_mul = exp(-1.0 / (0.7 * float(RATE)))
		var eps: Array = _style["ep"]
		_ep_pattern = eps[_rng.randi_range(0, eps.size() - 1)]
		if melodic and (cyc % 4 == 0):
			_compose_phrase(k)

	var root: int = int(chord["root"])
	match _style["bass"]:
		"lounge":
			if pos == 0:
				_bass_note(root, 0.30, 2.3)
			elif pos == 5 and _rng.randf() < 0.7:
				_bass_note(root + 7, 0.22, 0.7)
			elif pos == 7 and _rng.randf() < 0.4:
				_bass_note(next_root + (-1 if _rng.randf() < 0.5 else 1), 0.18, 0.4)
		"bossa":
			if pos == 0:
				_bass_note(root, 0.30, 1.4)
			elif pos == 3:
				_bass_note(root + 7, 0.20, 0.45)
			elif pos == 4:
				_bass_note(root + 7, 0.24, 1.4)
			elif pos == 7:
				_bass_note(root, 0.18, 0.45)
		"waltz":
			if pos == 0:
				_bass_note(root, 0.30, 1.8)
			elif pos == 4 and _rng.randf() < 0.75:
				_bass_note(root + 7, 0.21, 0.9)
			elif pos == 5 and _rng.randf() < 0.25:
				_bass_note(next_root - 1, 0.16, 0.4)
		"walk":
			if pos == 0:
				_bass_note(root, 0.27, 0.9)
			elif pos == 2:
				var third: int = 3 if chord.get("minor", false) else 4
				_bass_note(root + (third if _rng.randf() < 0.6 else 2), 0.21, 0.9)
			elif pos == 4:
				_bass_note(root + (7 if _rng.randf() < 0.7 else 5), 0.22, 0.9)
			elif pos == 6:
				_bass_note(next_root + (-1 if _rng.randf() < 0.5 else 1), 0.19, 0.9)

	for p_step in _ep_pattern:
		if int(p_step) == pos and (cyc >= 4 or _rng.randf() < 0.5):
			var vel: float = 0.06 + _rng.randf() * 0.05
			var strum: int = _jitter()
			var notes: Array = chord["notes"]
			var dec_m: float = exp(-1.0 / (float(_style["ep_decay"]) * float(RATE)))
			var idx_m: float = exp(-1.0 / (0.18 * float(RATE)))
			for j in range(notes.size()):
				var v := _new_voice(2, (float(j) - 1.5) * 0.25, strum + (j + 1) * 70)
				v.inc = _mtof(int(notes[j]) + 12) / float(RATE)
				v.amp = vel
				v.dec_mul = dec_m
				v.idx = 1.6
				v.idx_mul = idx_m

	if drums:
		match _style["drums"]:
			"lounge":
				if kick_on and (pos == 0 or (pos == 5 and _rng.randf() < 0.6) or (pos == 3 and _rng.randf() < 0.3)):
					_kick(0.42 if pos == 0 else 0.28)
				if pos == 2 or pos == 6:
					_rim(0.055)
				_hat(0.030 if pos % 2 == 0 else 0.020)
			"bossa":
				if kick_on and (pos == 0 or pos == 4):
					_kick(0.34 if pos == 0 else 0.26)
				elif kick_on and (pos == 3 or pos == 7) and _rng.randf() < 0.5:
					_kick(0.16)
				var is_clave: bool = (pos in [0, 3, 6]) if bar % 2 == 0 else (pos in [2, 4])
				if is_clave:
					_rim(0.05)
				_hat(0.022 if pos % 2 == 0 else 0.016)
			"waltz":
				if kick_on and pos == 0:
					_kick(0.34)
				if pos == 2 or pos == 4:
					_rim(0.042)
				_hat(0.026 if pos % 2 == 0 else 0.016)
			"swing":
				if kick_on and (pos == 0 or pos == 4):
					_kick(0.24 if pos == 0 else 0.18)
				if pos == 2 or pos == 6:
					_rim(0.040)
				if pos % 2 == 0:
					_hat(0.032)
				elif pos == 3 or pos == 7:
					_hat(0.020)

	if _melody.has(k):
		var m: Array = _melody[k]
		_melody.erase(k)
		var note_num: int = int(m[0])
		var dur_steps: float = float(m[1])
		if _style["lead"] == "vibes":
			var v := _new_voice(4, 0.15, _jitter())
			v.vibes = true
			v.inc = _mtof(note_num) / float(RATE)
			v.amp = 0.15
			v.dec_mul = exp(-1.0 / ((0.45 + 0.25 * dur_steps) * float(RATE)))
		else:
			var v := _new_voice(4, 0.1, _jitter())
			v.vibes = false
			v.inc = _mtof(note_num) / float(RATE)
			v.amp = 0.13
			v.vlen = int(dur_steps * _eighth * 0.92)


func _render_chunk(n: int, out_buf: PackedVector2Array) -> void:
	_ensure_scratch(n)
	var rate_f: float = float(RATE)
	var inv_rate: float = 1.0 / rate_f
	var sin_t: PackedFloat32Array = _sin_tab
	var saw_t: PackedFloat32Array = _saw_tab
	var dl_l: PackedFloat32Array = _dl_l
	var dl_r: PackedFloat32Array = _dl_r
	var d_sz: int = _d_size
	var tn_f: float = float(TN)
	var voices: Array[Voice] = _voices
	var buf_l: PackedFloat32Array = _buf_l
	var buf_r: PackedFloat32Array = _buf_r
	var buf_send: PackedFloat32Array = _buf_send
	var buf_wob: PackedFloat32Array = _buf_wob

	var att_bass_n: int = int(0.008 * rate_f)
	var att_bass_f: float = float(att_bass_n)
	var att_ep_n: float = 0.003 * rate_f
	var att_vibes_n: float = 0.002 * rate_f
	var att_lead_n: int = int(0.040 * rate_f)
	var att_lead_f: float = float(att_lead_n)
	var bass_dec_mul: float = exp(-1.0 / (0.9 * rate_f))
	var wob1_inc: float = 0.31 * inv_rate
	var wob2_inc: float = 5.3 * inv_rate
	var trem_rate: float = 5.5 * inv_rate
	var vib_rate: float = 5.2 * inv_rate
	var lead_vib_att: float = 1.0 / (0.3 * rate_f)
	var rim_inc: float = 1750.0 * inv_rate

	var pos: int = 0
	while pos < n:
		while _clock >= _next_step_at:
			_fire_step(_step)
			_step += 1
			_next_step_at = _step_time(_step)
		if voices.size() > _max_voices:
			_max_voices = voices.size()

		var block_len: int = mini(n - pos, maxi(1, _next_step_at - _clock))
		var block_end: int = pos + block_len

		var w1: float = _wph1
		var w2: float = _wph2
		for i in range(pos, block_end):
			w1 += wob1_inc
			if w1 >= 1.0:
				w1 -= 1.0
			w2 += wob2_inc
			if w2 >= 1.0:
				w2 -= 1.0
			buf_wob[i] = 1.0 + 0.0028 * sin_t[int(w1 * tn_f) & 4095] + 0.0006 * sin_t[int(w2 * tn_f) & 4095]
			buf_l[i] = 0.0
			buf_r[i] = 0.0
			buf_send[i] = 0.0
		_wph1 = w1
		_wph2 = w2

		var j: int = 0
		var v_cnt: int = voices.size()
		while j < v_cnt:
			var v: Voice = voices[j]
			var age0: int = v.age
			if age0 + block_len <= 0:
				v.age = age0 + block_len
				j += 1
				continue

			var skip: int = maxi(0, -age0)
			var start_i: int = pos + skip
			var age: int = age0 + skip
			var amp: float = v.amp
			var v_pl: float = v.pl
			var v_pr: float = v.pr
			var kind: int = v.kind
			var dead: bool = false

			if kind == 1:
				var env: float = v.env
				var ph: float = v.ph
				var inc: float = v.inc
				var lp: float = v.lp
				if v.rel:
					var rel_mul: float = v.rel_mul
					for i in range(start_i, block_end):
						env *= rel_mul
						ph += inc * buf_wob[i]
						if ph >= 1.0:
							ph -= 1.0
						lp += (saw_t[int(ph * tn_f) & 4095] - lp) * 0.14
						var s: float = lp * env * amp
						buf_l[i] += s * v_pl
						buf_r[i] += s * v_pr
						if env < 0.004:
							dead = true
							break
				else:
					var att: float = v.att
					for i in range(start_i, block_end):
						env = minf(1.0, env + att)
						ph += inc * buf_wob[i]
						if ph >= 1.0:
							ph -= 1.0
						lp += (saw_t[int(ph * tn_f) & 4095] - lp) * 0.14
						var s: float = lp * env * amp
						buf_l[i] += s * v_pl
						buf_r[i] += s * v_pr
				v.env = env
				v.ph = ph
				v.lp = lp
			elif kind == 2:
				var env: float = v.env
				var dec_mul: float = v.dec_mul
				var idx_v: float = v.idx
				var idx_mul: float = v.idx_mul
				var inc: float = v.inc
				var pm: float = v.pm
				var pc: float = v.pc
				for i in range(start_i, block_end):
					var a: float = minf(1.0, float(age) / att_ep_n)
					env = (1.0 if env == 0.0 else env) * dec_mul
					idx_v *= idx_mul
					var inc_w: float = inc * buf_wob[i]
					pm += inc_w
					if pm >= 1.0:
						pm -= 1.0
					pc += inc_w
					if pc >= 1.0:
						pc -= 1.0
					var p_mod: float = pc + (0.18 + idx_v * 0.25) * sin_t[int(pm * tn_f) & 4095]
					p_mod -= floor(p_mod)
					if p_mod < 0.0:
						p_mod += 1.0
					var s: float = sin_t[int(p_mod * tn_f) & 4095] * env * a * amp
					buf_l[i] += s * v_pl
					buf_r[i] += s * v_pr
					buf_send[i] += s * 0.25
					age += 1
					if env < 0.006:
						dead = true
						break
				v.env = env
				v.idx = idx_v
				v.pm = pm
				v.pc = pc
			elif kind == 3:
				var env: float = v.env
				var ph: float = v.ph
				var inc: float = v.inc
				var vlen: int = v.vlen
				for i in range(start_i, block_end):
					var cur_age: int = age
					if cur_age < att_bass_n:
						env = float(cur_age) / att_bass_f
					elif cur_age < vlen:
						env = (1.0 if cur_age == att_bass_n else env) * bass_dec_mul
					else:
						env *= 0.9995
					ph += inc
					if ph >= 1.0:
						ph -= 1.0
					var p2: float = ph * 2.0
					if p2 >= 1.0:
						p2 -= 1.0
					var s: float = (sin_t[int(ph * tn_f) & 4095] + 0.22 * sin_t[int(p2 * tn_f) & 4095]) * env * amp
					buf_l[i] += s * v_pl
					buf_r[i] += s * v_pr
					age += 1
					if cur_age > vlen and env < 0.004:
						dead = true
						break
				v.env = env
				v.ph = ph
			elif kind == 4 and v.vibes:
				var env: float = v.env
				var dec_mul: float = v.dec_mul
				var ph: float = v.ph
				var inc: float = v.inc
				for i in range(start_i, block_end):
					var a: float = minf(1.0, float(age) / att_vibes_n)
					env = (1.0 if env == 0.0 else env) * dec_mul
					var trem_ph: float = float(age) * trem_rate
					trem_ph -= floor(trem_ph)
					var trem: float = 1.0 - 0.22 * (0.5 + 0.5 * sin_t[int(trem_ph * tn_f) & 4095])
					ph += inc * buf_wob[i]
					if ph >= 1.0:
						ph -= 1.0
					var p4: float = ph * 4.0
					p4 -= floor(p4)
					var s: float = (sin_t[int(ph * tn_f) & 4095] + 0.06 * sin_t[int(p4 * tn_f) & 4095] * env) * env * a * trem * amp
					buf_l[i] += s * v_pl
					buf_r[i] += s * v_pr
					buf_send[i] += s * 0.5
					age += 1
					if env < 0.004:
						dead = true
						break
				v.env = env
				v.ph = ph
			elif kind == 4:
				var env: float = v.env
				var ph: float = v.ph
				var inc: float = v.inc
				var vlen: int = v.vlen
				for i in range(start_i, block_end):
					var cur_age: int = age
					if cur_age < att_lead_n:
						env = float(cur_age) / att_lead_f
					elif cur_age < vlen:
						env = 1.0
					else:
						env *= 0.9996
					var vib_ph: float = float(cur_age) * vib_rate
					vib_ph -= floor(vib_ph)
					var vib: float = 1.0 + 0.0045 * sin_t[int(vib_ph * tn_f) & 4095] * minf(1.0, float(cur_age) * lead_vib_att)
					ph += inc * buf_wob[i] * vib
					if ph >= 1.0:
						ph -= 1.0
					var ti_l: int = int(ph * tn_f) & 4095
					var s: float = (sin_t[ti_l] * 0.88 + saw_t[ti_l] * 0.10) * env * amp
					buf_l[i] += s * v_pl
					buf_r[i] += s * v_pr
					buf_send[i] += s * 0.55
					age += 1
					if cur_age > vlen and env < 0.004:
						dead = true
						break
				v.env = env
				v.ph = ph
			elif kind == 5:
				var ph: float = v.ph
				for i in range(start_i, block_end):
					var t: float = float(age) * inv_rate
					var f: float = 46.0 + 75.0 * exp(-t * 32.0)
					ph += f * inv_rate
					if ph >= 1.0:
						ph -= 1.0
					var s: float = sin_t[int(ph * tn_f) & 4095] * exp(-t * 9.0) * amp
					buf_l[i] += s * v_pl
					buf_r[i] += s * v_pr
					age += 1
					if t > 0.5:
						dead = true
						break
				v.ph = ph
			elif kind == 6:
				var hp: float = v.hp
				var prev: float = v.prev
				var ns: int = _noise_seed
				for i in range(start_i, block_end):
					ns = (ns * 1103515245 + 12345) & 0x7FFFFFFF
					var nz: float = float(ns) / 1073741824.0 - 1.0
					var t: float = float(age) * inv_rate
					hp = 0.92 * (hp + nz - prev)
					prev = nz
					var s: float = hp * exp(-t * 75.0) * amp
					buf_l[i] += s * v_pl
					buf_r[i] += s * v_pr
					age += 1
					if t > 0.12:
						dead = true
						break
				_noise_seed = ns
				v.hp = hp
				v.prev = prev
			else:
				var hp: float = v.hp
				var prev: float = v.prev
				var lp: float = v.lp
				var ph: float = v.ph
				var ns: int = _noise_seed
				for i in range(start_i, block_end):
					ns = (ns * 1103515245 + 12345) & 0x7FFFFFFF
					var nz: float = float(ns) / 1073741824.0 - 1.0
					var t: float = float(age) * inv_rate
					hp = 0.92 * (hp + nz - prev)
					prev = nz
					lp += (hp - lp) * 0.25
					ph += rim_inc
					if ph >= 1.0:
						ph -= 1.0
					var s: float = (lp * 1.6 + sin_t[int(ph * tn_f) & 4095] * 0.35) * exp(-t * 45.0) * amp
					buf_l[i] += s * v_pl
					buf_r[i] += s * v_pr
					age += 1
					if t > 0.2:
						dead = true
						break
				_noise_seed = ns
				v.hp = hp
				v.prev = prev
				v.lp = lp
				v.ph = ph

			if dead:
				v_cnt -= 1
				if j != v_cnt:
					voices[j] = voices[v_cnt]
				voices.pop_back()
			else:
				v.age = age0 + block_len
				j += 1

		_clock += block_len
		pos = block_end

	var d_idx: int = _d_idx
	var fb_l: float = _fb_l
	var fb_r: float = _fb_r
	var mlp_l: float = _mlp_l
	var mlp_r: float = _mlp_r
	var gain: float = _gain
	for i in range(n):
		var e_l: float = dl_l[d_idx]
		var e_r: float = dl_r[d_idx]
		fb_l += (e_r - fb_l) * 0.35
		fb_r += (e_l - fb_r) * 0.35
		dl_l[d_idx] = buf_send[i] + fb_l * 0.38
		dl_r[d_idx] = fb_r * 0.38
		d_idx += 1
		if d_idx >= d_sz:
			d_idx = 0
		var l_sum: float = buf_l[i] + e_l * 0.55
		var r_sum: float = buf_r[i] + e_r * 0.55
		mlp_l += (l_sum - mlp_l) * 0.55
		mlp_r += (r_sum - mlp_r) * 0.55
		var o_l: float = mlp_l * gain
		o_l = o_l / (1.0 + absf(o_l))
		var o_r: float = mlp_r * gain
		o_r = o_r / (1.0 + absf(o_r))
		out_buf[i] = Vector2(o_l, o_r)
	_d_idx = d_idx
	_fb_l = fb_l
	_fb_r = fb_r
	_mlp_l = mlp_l
	_mlp_r = mlp_r


func benchmark_render(seconds: float, song_idx: int) -> Dictionary:
	_build_wavetables()
	_ensure_scratch(CHUNK)
	_reset_synth(song_idx, 0)
	_max_voices = 0
	var total_frames: int = int(seconds * float(RATE))
	var buf := PackedVector2Array()
	buf.resize(CHUNK)
	var t0: int = Time.get_ticks_usec()
	var peak: float = 0.0
	var sq_sum: float = 0.0
	var rem: int = total_frames
	while rem > 0:
		var n: int = mini(CHUNK, rem)
		_render_chunk(n, buf)
		for i in range(n):
			var v: Vector2 = buf[i]
			peak = maxf(peak, maxf(absf(v.x), absf(v.y)))
			sq_sum += v.x * v.x
		rem -= n
	var secs: float = float(Time.get_ticks_usec() - t0) / 1_000_000.0
	return {
		"render_seconds": secs,
		"peak": peak,
		"rms": sqrt(sq_sum / float(total_frames)),
		"realtime_ratio": secs / seconds,
		"max_voices": _max_voices,
	}
