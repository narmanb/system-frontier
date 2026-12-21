extends Node
## Autoload "Sound": effects with distance and panning, interface clicks, layered music.

const VOICES := 22
var _bank := {}
var _pool: Array[AudioStreamPlayer2D] = []
var _flat: Array[AudioStreamPlayer] = []
var _pi := 0
var _fi := 0
var _last := {}
var _music: AudioStreamPlayer
var _old: AudioStreamPlayer
var _track := ""
var _sync: AudioStreamSynchronized
var _mix := 0.0
var _want := 0.0
var _duck := 0.0
var _engine: AudioStreamPlayer
var _alarm: AudioStreamPlayer
var engine_power := 0.0
var alarm := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for b in ["Music", "Effects", "Interface"]:
		if AudioServer.get_bus_index(b) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, b)
			AudioServer.set_bus_send(AudioServer.bus_count - 1, "Master")
	var lim := AudioEffectHardLimiter.new()
	lim.ceiling_db = -0.8
	AudioServer.add_bus_effect(0, lim)
	for f in ResourceLoader.list_directory("res://art/sound"):
		if f.ends_with(".wav"):
			_bank[f.trim_suffix(".wav")] = load("res://art/sound/" + f)
	for i in VOICES:
		var p := AudioStreamPlayer2D.new()
		p.bus = "Effects"
		p.max_distance = 100000.0
		p.attenuation = 0.0001
		p.panning_strength = 0.7
		add_child(p)
		_pool.append(p)
	for i in 8:
		var p := AudioStreamPlayer.new()
		p.bus = "Effects"
		add_child(p)
		_flat.append(p)
	_music = AudioStreamPlayer.new()
	_old = AudioStreamPlayer.new()
	for p in [_music, _old]:
		p.bus = "Music"
		add_child(p)
	_engine = _loop("engine_loop")
	_alarm = _loop("alarm_loop")


func _loop(id: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = "Effects"
	add_child(p)
	if _bank.has(id):
		var s: AudioStreamWAV = (_bank[id] as AudioStreamWAV).duplicate()
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_begin = 0
		s.loop_end = int(s.get_length() * s.mix_rate)
		p.stream = s
	p.volume_db = -80.0
	return p


func has(id: String) -> bool:
	return _bank.has(id)


func _busy(id: String, gap := 35) -> bool:
	var t := Time.get_ticks_msec()
	if t - int(_last.get(id, -1000)) < gap:
		return true
	_last[id] = t
	return false


## Positioned effect. `off` is the offset from the camera in simulation pixels.
func at(id: String, off: Vector2, vol := 1.0, pitch := 1.0) -> void:
	if not _bank.has(id):
		return
	var v := vol * pow(clampf(1.12 - off.length() / 1150.0, 0.0, 1.0), 1.3)
	if v < 0.03 or _busy(id):
		return
	var p := _pool[_pi]
	_pi = (_pi + 1) % VOICES
	p.stream = _bank[id]
	p.pitch_scale = pitch
	p.volume_db = linear_to_db(v)
	var mid := get_viewport().get_visible_rect().size * 0.5
	p.position = mid + Vector2(clampf(off.x, -700.0, 700.0), 0.0)
	p.play()


## Centred effect.
func play(id: String, vol := 1.0, pitch := 1.0) -> void:
	if not _bank.has(id) or _busy(id, 25):
		return
	var p := _flat[_fi]
	_fi = (_fi + 1) % _flat.size()
	p.bus = "Interface" if id.begins_with("ui_") or id in ["boot", "shutdown"] else "Effects"
	p.stream = _bank[id]
	p.pitch_scale = pitch
	p.volume_db = linear_to_db(maxf(0.001, vol))
	p.play()


func ui(id := "ui_click") -> void:
	play(id, 0.7)


# ------------------------------------------------------------------ music

## Tracks: "desktop", "blot", "race", or the layered pairs "space" and "planet".
func music(track: String) -> void:
	if track == _track:
		return
	_track = track
	var swap := _old
	_old = _music
	_music = swap
	_sync = null
	if track == "":
		_music.stop()
		return
	if track in ["space", "planet"]:
		_sync = AudioStreamSynchronized.new()
		_sync.stream_count = 2
		for i in 2:
			_sync.set_sync_stream(i, _song(track + ["_calm", "_combat"][i]))
		_mix = 0.0
		_want = 0.0
		_sync.set_sync_stream_volume(0, 0.0)
		_sync.set_sync_stream_volume(1, -60.0)
		_music.stream = _sync
	else:
		_music.stream = _song(track)
	_music.volume_db = -40.0
	_music.play()


func _song(id: String) -> AudioStream:
	var s: AudioStreamOggVorbis = load("res://art/music/%s.ogg" % id)
	s.loop = true
	return s


func intensity(x: float) -> void:
	_want = clampf(x, 0.0, 1.0)


## Pull the music down for a moment (dialogs, defeat).
func duck(amount: float) -> void:
	_duck = amount


func _process(dt: float) -> void:
	if _music.playing:
		_music.volume_db = move_toward(_music.volume_db, -14.0 * _duck, dt * 40.0)
	if _old.playing:
		_old.volume_db -= dt * 45.0
		if _old.volume_db < -45.0:
			_old.stop()
	if _sync:
		_mix = move_toward(_mix, _want, dt * 0.8)
		_sync.set_sync_stream_volume(1, linear_to_db(maxf(0.001, pow(_mix, 0.7))))
		_sync.set_sync_stream_volume(0, linear_to_db(1.0 - 0.25 * _mix))
	_hum(_engine, engine_power * 0.34, 0.80 + engine_power * 0.45, dt)
	_hum(_alarm, 0.30 if alarm else 0.0, 1.0, dt)


func _hum(p: AudioStreamPlayer, vol: float, pitch: float, dt: float) -> void:
	if p.stream == null:
		return
	var v := move_toward(db_to_linear(p.volume_db), vol, dt * 2.5)
	if v > 0.004 and not p.playing:
		p.play()
	elif v <= 0.004 and p.playing:
		p.stop()
	p.volume_db = linear_to_db(maxf(0.0001, v))
	p.pitch_scale = lerpf(p.pitch_scale, pitch, minf(1.0, dt * 6.0))


func quiet_loops() -> void:
	engine_power = 0.0
	alarm = false


func volumes(master: float, music_: float, effects: float) -> void:
	for q in [["Master", master], ["Music", music_], ["Effects", effects], ["Interface", effects]]:
		var i := AudioServer.get_bus_index(q[0])
		AudioServer.set_bus_volume_db(i, linear_to_db(maxf(0.0001, q[1])))
		AudioServer.set_bus_mute(i, q[1] <= 0.001)


## Playing streams would otherwise be reported as leaks when the program closes.
func _exit_tree() -> void:
	for p in get_children():
		if p.has_method("stop"):
			p.call("stop")
			p.set("stream", null)
