class_name TrafficManager
extends Node3D

## Spawns signature parked vehicles across biomes (land, water, air) plus ambient traffic.

var vehicles: Array[ArcadeVehicle] = []
var _veh_scene: PackedScene = null
var _weather_ref: WeatherSystem = null

func setup(weather: WeatherSystem) -> void:
	_weather_ref = weather
	if ResourceLoader.exists("res://scenes/entities/vehicle.tscn"):
		_veh_scene = load("res://scenes/entities/vehicle.tscn")
	_spawn_signature_fleet()

func spawn_vehicle(model_id: String, pos: Vector3, yaw_deg: float = 0.0, tint: Color = Color.TRANSPARENT, upgrades: Dictionary = {}) -> ArcadeVehicle:
	var v: ArcadeVehicle
	if _veh_scene != null:
		v = _veh_scene.instantiate() as ArcadeVehicle
	else:
		v = ArcadeVehicle.new()
	v.position = pos
	v.rotation_degrees.y = yaw_deg
	v.weather_ref = _weather_ref
	add_child(v)
	v.configure(model_id, tint, upgrades)
	vehicles.append(v)
	return v

func _spawn_signature_fleet() -> void:
	var cs := MiniLeonidaLayout.CHUNK_SIZE
	var sp := MiniLeonidaLayout.get_player_spawn()
	# Starter Vice Beach vehicles
	spawn_vehicle("veh_coupe", sp + Vector3(8.0, 0.0, 0.0), 0.0, GameState.PAINT_SWATCHES[0])
	spawn_vehicle("veh_sedan", sp + Vector3(-12.0, 0.0, 6.0), 90.0, GameState.PAINT_SWATCHES[1])
	spawn_vehicle("veh_sport_moto", sp + Vector3(4.0, 0.0, -10.0), 180.0, Color(1.0, 0.25, 0.20))
	spawn_vehicle("veh_suv", Vector3(3.45 * cs, 0.0, 0.45 * cs), 0.0, Color(0.14, 0.16, 0.20))
	# Downtown
	spawn_vehicle("veh_coupe", Vector3(1.48 * cs, 0.0, 1.44 * cs), 90.0, GameState.PAINT_SWATCHES[6])
	spawn_vehicle("veh_heli", Vector3(0.55 * cs, 0.0, 0.58 * cs), 0.0, Color(0.20, 0.85, 0.90))
	# Little Havana
	spawn_vehicle("veh_sedan", Vector3(0.45 * cs, 0.0, 1.50 * cs), 0.0, Color(0.90, 0.22, 0.24))
	spawn_vehicle("veh_offroad", Vector3(0.50 * cs, 0.0, 2.40 * cs), 90.0, Color(0.76, 0.58, 0.28))
	# Port & Airstrip (seaplane on runway, speedboat in Biscayne Bay / Sea Channel)
	spawn_vehicle("veh_seaplane", Vector3(0.50 * cs, 0.0, 3.45 * cs), 90.0, Color(0.98, 0.95, 0.85))
	spawn_vehicle("veh_speedboat", Vector3(2.15 * cs, -0.15, 2.55 * cs), 90.0, Color(0.0, 0.92, 0.96))
	# Everglades
	spawn_vehicle("veh_airboat", Vector3(1.50 * cs, -0.15, 3.55 * cs), 90.0, Color(0.46, 0.56, 0.28))
	spawn_vehicle("veh_airboat", Vector3(2.38 * cs, -0.15, 3.52 * cs), 0.0, Color(0.82, 0.56, 0.22))
	# Vice Beach Pier / Boat Dock / Vice Keys coastal waters
	spawn_vehicle("veh_speedboat", Vector3(4.16 * cs, -0.15, 2.68 * cs), 90.0, Color(1.0, 0.35, 0.65))
	spawn_vehicle("veh_speedboat", Vector3(2.85 * cs, -0.15, 4.50 * cs), 0.0, Color(0.96, 0.96, 0.98))
	spawn_vehicle("veh_heli", Vector3(4.32 * cs, 0.0, 0.62 * cs), 0.0, Color(0.18, 0.22, 0.28))

func find_nearest_vehicle(pos: Vector3, max_dist: float = 6.5) -> ArcadeVehicle:
	var best: ArcadeVehicle = null
	var best_d := max_dist
	for v in vehicles:
		if is_instance_valid(v) and not v.is_exploded and v.occupied_by == null:
			var d := pos.distance_to(v.global_position)
			if d < best_d:
				best_d = d
				best = v
	return best
