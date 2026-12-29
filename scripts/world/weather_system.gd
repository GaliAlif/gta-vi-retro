class_name WeatherSystem
extends Node

## Extreme tropical weather: CLEAR -> OVERCAST -> TROPICAL_STORM, Everglades fog,
## lightning flash, land grip penalty, LoS reduction, and clamped wave/wind drift.

const STATES := ["CLEAR", "OVERCAST", "TROPICAL_STORM"]
const CYCLE_SECONDS := 75.0
const MAX_WIND_DRIFT := 5.5
const MAX_WAVE_DRIFT := 3.6

var wind_dir := Vector2(0.86, 0.51).normalized()
var env: Environment
var _cycle_timer := CYCLE_SECONDS
var _lightning_timer := 6.0
var _flash_energy := 0.0
var _rain_overlay: GPUParticles3D = null

func setup(world_env: WorldEnvironment, parent_cam: Node3D = null) -> void:
	if world_env != null:
		env = world_env.environment
	if env != null:
		env.fog_enabled = true
		env.fog_light_color = Color(0.24, 0.34, 0.38)
		env.fog_density = 0.0012
	_setup_rain_particles(parent_cam)

func _setup_rain_particles(parent_cam: Node3D) -> void:
	if parent_cam == null or DisplayServer.get_name() == "headless":
		return
	var p := GPUParticles3D.new()
	p.amount = 140
	p.lifetime = 0.8
	p.emitting = GameState.weather_state == "TROPICAL_STORM"
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(45, 2, 45)
	pm.direction = Vector3(0.3, -1.0, 0.15)
	pm.spread = 8.0
	pm.initial_velocity_min = 34.0
	pm.initial_velocity_max = 42.0
	p.process_material = pm
	var quad := BoxMesh.new()
	quad.size = Vector3(0.06, 1.4, 0.06)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.72, 0.90, 1.0, 0.55)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	quad.material = mat
	p.draw_pass_1 = quad
	p.position = Vector3(0, 2, -22)
	parent_cam.add_child(p)
	_rain_overlay = p

func cycle_weather() -> void:
	var idx := STATES.find(GameState.weather_state)
	idx = (idx + 1) % STATES.size()
	GameState.weather_state = STATES[idx]
	_cycle_timer = CYCLE_SECONDS
	if _rain_overlay != null:
		_rain_overlay.emitting = GameState.weather_state == "TROPICAL_STORM"
	GameState.toast.emit("WEATHER: %s" % GameState.weather_state.replace("_", " "))

func get_land_grip_mult() -> float:
	return 0.80 if GameState.weather_state == "TROPICAL_STORM" else (0.92 if GameState.weather_state == "OVERCAST" else 1.0)

func get_wind_drift(domain: String) -> Vector3:
	if GameState.weather_state != "TROPICAL_STORM":
		if GameState.weather_state == "OVERCAST" and domain == "air":
			return Vector3(wind_dir.x, 0.0, wind_dir.y) * 1.1
		return Vector3.ZERO
	var mag := MAX_WIND_DRIFT if domain == "air" else (MAX_WAVE_DRIFT if domain == "water" else 0.0)
	mag = clampf(mag, 0.0, MAX_WIND_DRIFT)
	return Vector3(wind_dir.x * mag, 0.0, wind_dir.y * mag)

func _process(delta: float) -> void:
	if not GameState.is_game_started or GameState.is_paused:
		return
	_cycle_timer -= delta
	if _cycle_timer <= 0.0:
		_cycle_timer = CYCLE_SECONDS
		cycle_weather()
	wind_dir = wind_dir.rotated(delta * 0.04)

	if _rain_overlay != null:
		_rain_overlay.emitting = GameState.weather_state == "TROPICAL_STORM"

	if GameState.weather_state == "TROPICAL_STORM":
		_lightning_timer -= delta
		if _lightning_timer <= 0.0:
			_lightning_timer = randf_range(5.5, 11.0)
			_flash_energy = 1.0
			RadioAudio.play_sfx("sfx_thunder", -8.0)
	_flash_energy = maxf(0.0, _flash_energy - delta * 4.5)

func update_local_fog(player_pos: Vector3) -> void:
	if env == null:
		return
	var in_swamp := MiniLeonidaLayout.is_swamp_chunk(MiniLeonidaLayout.world_to_chunk(player_pos))
	var base := 0.0010
	if in_swamp:
		base = 0.0095 if GameState.time_of_day >= 0.75 else 0.0055
	elif GameState.weather_state == "TROPICAL_STORM":
		base = 0.0050
	elif GameState.weather_state == "OVERCAST":
		base = 0.0025
	env.fog_density = lerpf(env.fog_density, base, 0.08)
	if in_swamp:
		env.fog_light_color = Color(0.18, 0.28, 0.20)
	elif GameState.weather_state == "TROPICAL_STORM":
		env.fog_light_color = Color(0.14, 0.19, 0.28).lerp(Color(0.88, 0.94, 1.0), _flash_energy * 0.6)
	else:
		env.fog_light_color = Color(0.28, 0.42, 0.56)
