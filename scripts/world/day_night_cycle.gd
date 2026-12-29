class_name DayNightCycle
extends Node

## 240 s Day -> Sunset -> Neon Night lighting loop with automatic emissive neon ramp.

const LOOP_SECONDS := 240.0

var sun: DirectionalLight3D
var env: Environment
var neon_materials: Array[StandardMaterial3D] = []
var fast_forward_idx: int = 0
var _last_wrapped_time: float = 0.0

func setup(sun_node: DirectionalLight3D, world_env: WorldEnvironment) -> void:
	sun = sun_node
	if world_env != null:
		env = world_env.environment
	_last_wrapped_time = GameState.time_of_day
	apply_time(GameState.time_of_day)

func register_neon_material(mat: StandardMaterial3D) -> void:
	if mat != null and not (mat in neon_materials):
		neon_materials.append(mat)

func cycle_debug_time() -> void:
	const PRESETS := [0.25, 0.64, 0.88] # Day, Sunset, Neon Night
	fast_forward_idx = (fast_forward_idx + 1) % PRESETS.size()
	GameState.time_of_day = PRESETS[fast_forward_idx]
	apply_time(GameState.time_of_day)
	GameState.toast.emit("TIME: %s" % get_phase_name())

func get_phase_name() -> String:
	if GameState.time_of_day < 0.55:
		return "DAY"
	if GameState.time_of_day < 0.75:
		return "SUNSET"
	return "NEON NIGHT"

func get_clock_text() -> String:
	var mins_total := int(GameState.time_of_day * 1440.0) % 1440
	return "%02d:%02d" % [mins_total / 60, mins_total % 60]

func is_neon_night() -> bool:
	return GameState.time_of_day >= 0.75

func _process(delta: float) -> void:
	if not GameState.is_game_started or GameState.is_paused:
		return
	var next_t := GameState.time_of_day + delta / LOOP_SECONDS
	if next_t >= 1.0:
		next_t -= 1.0
		GameState.accrue_business_income()
	GameState.time_of_day = next_t
	apply_time(next_t)

func apply_time(t: float) -> void:
	var neon_factor := 0.0
	var sky_col := Color(0.28, 0.72, 0.92)
	var sun_col := Color(1.0, 0.95, 0.84)
	var sun_energy := 1.25
	var ambient_energy := 0.65

	if t < 0.55:
		# Day
		neon_factor = 0.05
		sky_col = Color(0.28, 0.72, 0.92)
		sun_col = Color(1.0, 0.95, 0.84)
		sun_energy = 1.25
		ambient_energy = 0.65
	elif t < 0.75:
		# Sunset blend
		var k := (t - 0.55) / 0.20
		neon_factor = lerpf(0.05, 1.0, k)
		sky_col = Color(0.28, 0.72, 0.92).lerp(Color(0.95, 0.42, 0.55), sin(k * PI))
		if k > 0.5:
			sky_col = sky_col.lerp(Color(0.09, 0.07, 0.20), (k - 0.5) * 2.0)
		sun_col = Color(1.0, 0.62, 0.42).lerp(Color(0.45, 0.50, 0.92), k)
		sun_energy = lerpf(1.25, 0.35, k)
		ambient_energy = lerpf(0.65, 0.32, k)
	else:
		# Neon Night
		neon_factor = 1.6
		sky_col = Color(0.07, 0.06, 0.17)
		sun_col = Color(0.38, 0.48, 0.90)
		sun_energy = 0.30
		ambient_energy = 0.28

	# Storm darkening
	if GameState.weather_state == "TROPICAL_STORM":
		sky_col = sky_col.darkened(0.45)
		sun_energy *= 0.55
		neon_factor = maxf(neon_factor, 1.25)
	elif GameState.weather_state == "OVERCAST":
		sky_col = sky_col.darkened(0.20)
		sun_energy *= 0.80

	if sun != null:
		sun.light_color = sun_col
		sun.light_energy = sun_energy
		sun.rotation_degrees = Vector3(lerpf(-62.0, -28.0, clampf(t, 0.0, 1.0)), lerpf(-45.0, 50.0, t), 0.0)
	if env != null:
		env.background_color = sky_col
		env.ambient_light_color = sky_col.lightened(0.18)
		env.ambient_light_energy = ambient_energy
	for m in neon_materials:
		if is_instance_valid(m):
			m.emission_energy_multiplier = neon_factor
