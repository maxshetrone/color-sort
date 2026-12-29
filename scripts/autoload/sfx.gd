extends Node
## Autoload "Sfx": tiny synthesized sound effects + a looping ambient music
## track (no audio assets needed).

const MIX_RATE := 22050
const MUSIC_RATE := 8000
const MUSIC_LOOP_LEN := 12.0

var _streams: Dictionary = {}
var _players: Dictionary = {}
var _music_player: AudioStreamPlayer = null


func _ready() -> void:
	# Keep audio running while the game tree is paused (pause menu).
	process_mode = Node.PROCESS_MODE_ALWAYS
	_streams["select"] = _make_tone(560.0, 700.0, 0.07, 0.30)
	_streams["deselect"] = _make_tone(480.0, 380.0, 0.06, 0.22)
	_streams["pour"] = _make_tone(340.0, 165.0, 0.16, 0.42)
	_streams["deny"] = _make_tone(150.0, 110.0, 0.14, 0.38)
	_streams["undo"] = _make_tone(400.0, 300.0, 0.09, 0.26)
	_streams["hint"] = _make_tone(880.0, 1020.0, 0.12, 0.26)
	_streams["click"] = _make_tone(680.0, 640.0, 0.04, 0.20)
	_streams["save"] = _make_melody([660.0, 880.0], 0.08, 0.28)
	_streams["win"] = _make_melody([523.25, 659.25, 783.99, 1046.5], 0.115, 0.36)
	# Build the music track shortly after startup so it never delays the menu.
	_build_music.call_deferred()


func play(key: String, pitch_jitter: float = 0.0) -> void:
	if not App.sound_on:
		return
	if not _streams.has(key):
		return
	var player: AudioStreamPlayer = _get_player(key)
	player.stream = _streams[key]
	player.volume_db = -7.0 + linear_to_db(clampf(App.sfx_volume, 0.01, 1.0))
	player.pitch_scale = 1.0 + (randf_range(-pitch_jitter, pitch_jitter) if pitch_jitter > 0.0 else 0.0)
	player.play()


func _get_player(key: String) -> AudioStreamPlayer:
	var pool: Array = _players.get(key, [])
	for p in pool:
		if not (p as AudioStreamPlayer).playing:
			return p
	if pool.size() < 6:
		var player := AudioStreamPlayer.new()
		player.volume_db = -7.0
		add_child(player)
		pool.append(player)
		_players[key] = pool
		return player
	return pool[0]


func _make_tone(f0: float, f1: float, duration: float, volume: float) -> AudioStreamWAV:
	var n: int = int(duration * MIX_RATE)
	var data := PackedByteArray()
	data.resize(n * 2)
	var phase: float = 0.0
	var attack_n: float = maxf(1.0, 0.004 * MIX_RATE)
	for i in n:
		var t: float = float(i) / float(n)
		var f: float = lerpf(f0, f1, t)
		phase += TAU * f / float(MIX_RATE)
		var env: float = minf(1.0, float(i) / attack_n) * pow(1.0 - t, 1.5)
		var s: float = sin(phase) * env * volume
		data.encode_s16(i * 2, int(clampf(s, -1.0, 1.0) * 32767.0))
	return _wrap_wav(data)


func _make_melody(notes: Array, note_dur: float, volume: float) -> AudioStreamWAV:
	var per_note: int = int(note_dur * MIX_RATE)
	var total: int = per_note * notes.size() + int(0.12 * MIX_RATE)
	var data := PackedByteArray()
	data.resize(total * 2)
	for ni in notes.size():
		var f: float = float(notes[ni])
		var base: int = ni * per_note
		for i in per_note:
			var t: float = float(i) / float(per_note)
			var env: float = minf(1.0, float(i) / 60.0) * pow(1.0 - t, 1.1)
			var s: float = (sin(TAU * f * float(i) / float(MIX_RATE)) + 0.35 * sin(TAU * f * 2.0 * float(i) / float(MIX_RATE))) * env * volume * 0.75
			var pos: int = (base + i) * 2
			var cur: int = data.decode_s16(pos)
			data.encode_s16(pos, clampi(cur + int(s * 32767.0), -32767, 32767))
	return _wrap_wav(data)


func _wrap_wav(data: PackedByteArray, rate: int = MIX_RATE) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.stereo = false
	wav.data = data
	return wav


# ------------------------------------------------------------------- music

## Builds a gentle, seamlessly looping 12 s ambient track (C - Am - F - G):
## soft pad chords plus a quiet arpeggio. Frequencies are snapped to whole
## cycles per loop so the loop point is inaudible.
func _build_music() -> void:
	var n: int = int(MUSIC_LOOP_LEN * MUSIC_RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	buf.fill(0.0)
	var chords: Array = [
		[130.81, 261.63, 329.63, 392.0],
		[110.0, 220.0, 261.63, 329.63],
		[87.31, 174.61, 220.0, 261.63],
		[98.0, 196.0, 246.94, 293.66],
	]
	var arps: Array = [
		[523.25, 659.25, 783.99, 659.25, 523.25, 783.99, 659.25, 587.33],
		[523.25, 659.25, 880.0, 659.25, 523.25, 880.0, 659.25, 587.33],
		[523.25, 698.46, 880.0, 698.46, 523.25, 880.0, 698.46, 622.25],
		[587.33, 783.99, 987.77, 783.99, 587.33, 987.77, 783.99, 739.99],
	]
	for ci in 4:
		var chord_start: float = float(ci) * 3.0
		for f in chords[ci]:
			_add_music_note(buf, n, float(f), chord_start, 3.0, 0.14, 0.50, 0.80)
		for ai in 8:
			var note_start: float = chord_start + float(ai) * 0.375
			_add_music_note(buf, n, float(arps[ci][ai]), note_start, 0.45, 0.10, 0.02, 0.30)
	var peak: float = 0.001
	for v in buf:
		peak = maxf(peak, absf(v))
	var gain: float = 0.85 / peak
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		data.encode_s16(i * 2, int(clampf(buf[i] * gain, -1.0, 1.0) * 32767.0))
	var wav: AudioStreamWAV = _wrap_wav(data, MUSIC_RATE)
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = n
	_music_player = AudioStreamPlayer.new()
	_music_player.stream = wav
	add_child(_music_player)
	_apply_music_volume()
	_music_player.play()


func _add_music_note(buf: PackedFloat32Array, n: int, freq: float, start_t: float, dur: float, amp: float, attack_s: float, release_s: float) -> void:
	# Snap the frequency to a whole number of cycles per loop (seamless loop).
	var loop_len: float = float(n) / float(MUSIC_RATE)
	var snapped: float = maxf(1.0, round(freq * loop_len)) / loop_len
	var start_i: int = int(start_t * MUSIC_RATE)
	var count: int = int(dur * MUSIC_RATE)
	var attack: float = maxf(1.0, attack_s * MUSIC_RATE)
	var release: float = maxf(1.0, release_s * MUSIC_RATE)
	var w: float = TAU * snapped / float(MUSIC_RATE)
	var phase: float = fposmod(TAU * snapped * float(start_i) / float(MUSIC_RATE), TAU)
	for i in count:
		var env: float = 1.0
		if float(i) < attack:
			env = float(i) / attack
		var from_end: float = float(count - i)
		if from_end < release:
			var rel: float = from_end / release
			env = minf(env, rel * rel * (3.0 - 2.0 * rel))
		buf[(start_i + i) % n] += sin(phase) * env * amp
		phase += w


func set_music_volume() -> void:
	_apply_music_volume()


func _apply_music_volume() -> void:
	if _music_player == null:
		return
	_music_player.volume_db = linear_to_db(clampf(App.music_volume, 0.0001, 1.0)) - 12.0
