extends Node

## Pre-generated 22.05 kHz WAV audio manager: SFX pool, dynamic loops, and 5 radio channels + OFF.

const RADIO_STATIONS := [
	{"id": 0, "name": "OFF", "file": ""},
	{"id": 1, "name": "VICE WAVE 106.9", "file": "res://assets/audio/radio_vice_wave.wav"},
	{"id": 2, "name": "PALM DRIVE FM", "file": "res://assets/audio/radio_palm_drive.wav"},
	{"id": 3, "name": "SOLIS 98.3", "file": "res://assets/audio/radio_solis_98.wav"},
	{"id": 4, "name": "BAYOU 89.5", "file": "res://assets/audio/radio_bayou_89.wav"},
	{"id": 5, "name": "4625 BUZZ", "file": "res://assets/audio/radio_4625_buzz.wav"},
]

var _sfx_cache: Dictionary = {}
var _radio_player: AudioStreamPlayer
var _siren_player: AudioStreamPlayer
var _engine_player: AudioStreamPlayer
var _rain_player: AudioStreamPlayer
var _pool: Array[AudioStreamPlayer] = []
var _headless := false

func _ready() -> void:
	_headless = DisplayServer.get_name() == "headless"
	_radio_player = AudioStreamPlayer.new()
	_radio_player.volume_db = -10.0
	add_child(_radio_player)

	_siren_player = AudioStreamPlayer.new()
	_siren_player.volume_db = -16.0
	add_child(_siren_player)

	_engine_player = AudioStreamPlayer.new()
	_engine_player.volume_db = -18.0
	add_child(_engine_player)

	_rain_player = AudioStreamPlayer.new()
	_rain_player.volume_db = -14.0
	add_child(_rain_player)

	for i in range(8):
		var p := AudioStreamPlayer.new()
		add_child(p)
		_pool.append(p)

	if not _headless:
		set_radio_station(GameState.radio_station)

func _load_wav(path: String) -> AudioStream:
	if path == "":
		return null
	if _sfx_cache.has(path):
		return _sfx_cache[path]
	if not ResourceLoader.exists(path):
		return null
	var st := load(path) as AudioStream
	if st != null:
		_sfx_cache[path] = st
	return st

func play_sfx(name_key: String, vol_db: float = -4.0, pitch: float = 1.0) -> void:
	if _headless:
		return
	var st := _load_wav("res://assets/audio/%s.wav" % name_key)
	if st == null:
		return
	for p in _pool:
		if not p.playing:
			p.stream = st
			p.volume_db = vol_db
			p.pitch_scale = pitch
			p.play()
			return
	_pool[0].stream = st
	_pool[0].volume_db = vol_db
	_pool[0].pitch_scale = pitch
	_pool[0].play()

func cycle_radio() -> String:
	var idx := GameState.radio_station
	for _i in range(RADIO_STATIONS.size()):
		idx = (idx + 1) % RADIO_STATIONS.size()
		if idx == 5 and not GameState.radio_4625_unlocked:
			continue
		set_radio_station(idx)
		return get_station_name()
	return "OFF"

func set_radio_station(idx: int) -> void:
	if idx == 5 and not GameState.radio_4625_unlocked:
		idx = 0
	GameState.radio_station = clampi(idx, 0, RADIO_STATIONS.size() - 1)
	if _headless:
		return
	var entry: Dictionary = RADIO_STATIONS[GameState.radio_station]
	if entry["file"] == "":
		_radio_player.stop()
		return
	var st := _load_wav(entry["file"])
	if st is AudioStreamWAV:
		(st as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD
	_radio_player.stream = st
	if st != null:
		_radio_player.play()

func get_station_name() -> String:
	return str(RADIO_STATIONS[clampi(GameState.radio_station, 0, RADIO_STATIONS.size() - 1)]["name"])

func is_4625_active() -> bool:
	return GameState.radio_station == 5 and GameState.radio_4625_unlocked

func update_loops(wanted_stars: int, engine_mode: String, speed_ratio: float, is_storm: bool) -> void:
	if _headless:
		return
	# Siren
	if wanted_stars > 0 and GameState.is_game_started and not GameState.is_paused:
		if not _siren_player.playing:
			var s := _load_wav("res://assets/audio/sfx_siren.wav")
			if s is AudioStreamWAV:
				(s as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD
			_siren_player.stream = s
			if s != null:
				_siren_player.play()
		_siren_player.volume_db = -18.0 + minf(wanted_stars, 5) * 1.4
	else:
		_siren_player.stop()

	# Domain engine loop
	var eng_file := ""
	if engine_mode == "land":
		eng_file = "res://assets/audio/sfx_engine.wav"
	elif engine_mode == "water":
		eng_file = "res://assets/audio/sfx_water_wake.wav"
	elif engine_mode == "air":
		eng_file = "res://assets/audio/sfx_heli_rotor.wav"

	if eng_file != "" and GameState.is_game_started and not GameState.is_paused:
		var est := _load_wav(eng_file)
		if _engine_player.stream != est:
			if est is AudioStreamWAV:
				(est as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD
			_engine_player.stream = est
			if est != null:
				_engine_player.play()
		_engine_player.pitch_scale = lerpf(0.82, 1.55, clampf(speed_ratio, 0.0, 1.0))
	else:
		_engine_player.stop()

	# Storm rain loop
	if is_storm and GameState.is_game_started and not GameState.is_paused:
		if not _rain_player.playing:
			var rst := _load_wav("res://assets/audio/sfx_rain_loop.wav")
			if rst is AudioStreamWAV:
				(rst as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD
			_rain_player.stream = rst
			if rst != null:
				_rain_player.play()
	else:
		_rain_player.stop()
