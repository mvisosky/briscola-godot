extends Node
## Procedurally synthesized card sound effects: shuffle riffle, deal swish, card snap, and trick sweep.

const RATE := 44100

var _pools: Dictionary = {}
var _pitch_rng := RandomNumberGenerator.new()


func _ready() -> void:
	_pitch_rng.randomize()
	if OS.has_feature("headless") or DisplayServer.get_name() == "headless":
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 1234
	_pools["play"] = _make_pool(_make_play(rng), 4)
	_pools["deal"] = _make_pool(_make_deal(rng), 6)
	_pools["sweep"] = _make_pool(_make_sweep(rng), 2)
	_pools["shuffle"] = _make_pool(_make_shuffle(rng), 1)


func play(sfx_name: String, volume: float = 1.0) -> void:
	if AppSettings.muted or AppSettings.sfx_volume <= 0.001:
		return
	var p: Dictionary = _pools.get(sfx_name, {})
	if p.is_empty():
		return
	var players: Array = p["players"]
	var idx: int = int(p["idx"]) % players.size()
	p["idx"] = idx + 1
	var player: AudioStreamPlayer = players[idx]
	player.stop()
	player.volume_db = linear_to_db(clampf(volume, 0.01, 1.0))
	player.pitch_scale = 1.0 + (_pitch_rng.randf() - 0.5) * 0.12
	player.play()


func _make_pool(wav: AudioStreamWAV, count: int) -> Dictionary:
	var players: Array[AudioStreamPlayer] = []
	for _i in range(count):
		var ap := AudioStreamPlayer.new()
		ap.stream = wav
		ap.bus = &"SFX"
		add_child(ap)
		players.append(ap)
	return { "idx": 0, "players": players }


static func _noise(rng: RandomNumberGenerator) -> float:
	return rng.randf() * 2.0 - 1.0


static func _bandpass(buf: PackedFloat32Array, hp_a: float, lp_a: float) -> void:
	var hp: float = 0.0
	var prev_x: float = 0.0
	var lp: float = 0.0
	for i in range(buf.size()):
		var x: float = buf[i]
		hp = hp_a * (hp + x - prev_x)
		prev_x = x
		lp = lp + (hp - lp) * lp_a
		buf[i] = lp


static func _zeros(dur: float) -> PackedFloat32Array:
	var b := PackedFloat32Array()
	b.resize(int(dur * RATE))
	return b


static func _add_click(buf: PackedFloat32Array, rng: RandomNumberGenerator, t: float, amp: float, decay: float, length: float = 0.02) -> void:
	var start: int = int(t * RATE)
	var n: int = int(length * RATE)
	var sz: int = buf.size()
	for j in range(n):
		var i: int = start + j
		if i >= sz:
			break
		buf[i] += _noise(rng) * amp * exp(-(float(j) / float(RATE)) * decay)


static func _to_wav(buf: PackedFloat32Array, gain: float) -> AudioStreamWAV:
	var peak: float = 0.0001
	for i in range(buf.size()):
		var a: float = absf(buf[i])
		if a > peak:
			peak = a
	var k: float = gain / peak
	var pcm := PackedByteArray()
	pcm.resize(buf.size() * 2)
	for i in range(buf.size()):
		var v: float = clampf(buf[i] * k, -1.0, 1.0)
		pcm.encode_s16(i * 2, int(v * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = pcm
	return wav


func _make_play(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var buf := _zeros(0.20)
	for i in range(buf.size()):
		var t: float = float(i) / float(RATE)
		var env: float = minf(1.0, t / 0.0015) * exp(-t * 42.0)
		buf[i] = _noise(rng) * env
	_bandpass(buf, 0.86, 0.45)
	for i in range(buf.size()):
		var t: float = float(i) / float(RATE)
		buf[i] += sin(TAU * 120.0 * t) * exp(-t * 55.0) * 0.35
	return _to_wav(buf, 0.75)


func _make_deal(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var buf := _zeros(0.14)
	for i in range(buf.size()):
		var t: float = float(i) / float(RATE)
		var env: float = pow(t / 0.05, 2.0) if t < 0.05 else exp(-(t - 0.05) * 38.0)
		buf[i] = _noise(rng) * env * 0.5
	_add_click(buf, rng, 0.085, 0.9, 260.0, 0.03)
	_bandpass(buf, 0.93, 0.30)
	return _to_wav(buf, 0.55)


func _make_sweep(rng: RandomNumberGenerator) -> AudioStreamWAV:
	# Multi-card felt sweep: soft brushed cloth swoosh + gentle two-card gather tap
	var buf := _zeros(0.36)
	for i in range(buf.size()):
		var t: float = float(i) / float(RATE)
		var env: float = sin(clampf(t / 0.30, 0.0, 1.0) * PI) * 0.55
		buf[i] = _noise(rng) * env
	_add_click(buf, rng, 0.14, 0.45, 190.0, 0.035)
	_add_click(buf, rng, 0.21, 0.55, 220.0, 0.030)
	_bandpass(buf, 0.88, 0.24)
	for i in range(buf.size()):
		var t: float = float(i) / float(RATE)
		if t > 0.18:
			var dt: float = t - 0.18
			buf[i] += sin(TAU * 95.0 * dt) * exp(-dt * 42.0) * 0.18
	return _to_wav(buf, 0.52)


func _make_shuffle(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var buf := _zeros(1.35)
	var t: float = 0.04
	for k in range(1, 49):
		var p: float = float(k) / 48.0
		var amp: float = 0.35 + rng.randf() * 0.35
		_add_click(buf, rng, t, amp, 420.0, 0.015)
		t += 0.022 - 0.010 * sin(p * PI) + rng.randf() * 0.004
	var bed_n: int = int(0.85 * RATE)
	for i in range(bed_n):
		var tt: float = float(i) / float(RATE)
		buf[i] += _noise(rng) * 0.06 * sin(minf(1.0, tt / 0.85) * PI)
	var bt: float = 0.92
	while bt < 1.30:
		var p: float = (bt - 0.92) / 0.38
		_add_click(buf, rng, bt, 0.45 * (1.0 - p) + 0.05, 600.0, 0.01)
		bt += 0.0055 + rng.randf() * 0.002
	_bandpass(buf, 0.90, 0.40)
	return _to_wav(buf, 0.60)
