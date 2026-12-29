extends Node

## Modern 5-star Wanted Manager: LoS cones, storm reduction, search perimeter,
## Coast Guard boats (3★), SWAT + bridge barricades + searchlight heli (4★-5★).

const BASE_LOS_RANGE := 32.0
const LOS_HALF_ANGLE_DEG := 70.0
const LAND_PERIMETER_RADIUS := 48.0
const SEA_AIR_PERIMETER_RADIUS := 64.0

var active_units: Array[Node3D] = []
var latest_unit_positions: Array[Vector3] = []
var active_roadblocks: Array[Dictionary] = []
var active_heli_pos: Vector3 = Vector3.ZERO
var heli_active: bool = false
var heli_angle: float = 0.0
var heli_telegraph_pos: Vector3 = Vector3.ZERO
var heli_fire_cooldown: float = 2.6
var search_perimeter_radius: float = LAND_PERIMETER_RADIUS
var _spawn_timer: float = 0.0
var _player_ref: Node3D = null
var _world_root: Node3D = null
var _police_scene: PackedScene = null
var _unit_container: Node3D = null

func bind_world(world_root: Node3D, player: Node3D) -> void:
	_world_root = world_root
	_player_ref = player
	if ResourceLoader.exists("res://scenes/entities/police_unit.tscn"):
		_police_scene = load("res://scenes/entities/police_unit.tscn")
	if _unit_container == null and world_root != null:
		_unit_container = Node3D.new()
		_unit_container.name = "PoliceUnits"
		world_root.add_child(_unit_container)

func register_crime(stars_min: int, pos: Vector3) -> void:
	var target := maxi(GameState.wanted_stars, stars_min)
	if GameState.aggressive_post_game_heat and target >= 1:
		target = mini(5, target + 1)
	GameState.set_wanted(target, true, pos)
	_refresh_roadblocks(pos)

func get_effective_los_range() -> float:
	var r := BASE_LOS_RANGE
	if GameState.weather_state == "TROPICAL_STORM":
		r *= 0.75
	elif GameState.weather_state == "OVERCAST":
		r *= 0.90
	return r

func can_use_spray_and_pay(shop_pos: Vector3) -> Dictionary:
	if GameState.wanted_stars == 0:
		return {"ok": true, "cost": 0, "reason": "REPAIR"}
	if GameState.wanted_stars > 3:
		return {"ok": false, "cost": 0, "reason": "TOO HOT (4-5★)"}
	for u in active_units:
		if is_instance_valid(u) and u.global_position.distance_to(shop_pos) < 15.0:
			return {"ok": false, "cost": 0, "reason": "COPS TOO CLOSE"}
	for up in latest_unit_positions:
		if up.distance_to(shop_pos) < 15.0:
			return {"ok": false, "cost": 0, "reason": "COPS TOO CLOSE"}
	var cost := GameState.get_spray_cost()
	return {"ok": true, "cost": cost, "reason": "CLEAR WANTED"}

func apply_spray_and_pay(shop_pos: Vector3) -> bool:
	var check := can_use_spray_and_pay(shop_pos)
	if not check["ok"]:
		GameState.toast.emit(check["reason"])
		return false
	if check["cost"] > 0:
		GameState.spend_cash(int(check["cost"]))
	GameState.set_wanted(0, false)
	clear_temp_entities()
	RadioAudio.play_sfx("sfx_cash")
	GameState.save_game()
	return true

func get_target_unit_count(stars: int) -> int:
	match stars:
		0: return 1 # Ambient cruiser
		1: return 2
		2: return 3
		3: return 4
		4: return 5
		5: return 6
		_: return 0

func get_perimeter_radius(domain: String) -> float:
	return SEA_AIR_PERIMETER_RADIUS if domain in ["water", "air"] else LAND_PERIMETER_RADIUS

func update_wanted_logic(delta: float, player_pos: Vector3, domain: String, unit_positions: Array, unit_forwards: Array) -> void:
	latest_unit_positions.clear()
	for up in unit_positions:
		latest_unit_positions.append(up)
	search_perimeter_radius = get_perimeter_radius(domain)
	if GameState.wanted_stars <= 0:
		heli_active = false
		active_roadblocks.clear()
		return

	var eff_range := get_effective_los_range()
	var spotted := false
	for i in range(unit_positions.size()):
		var upos: Vector3 = unit_positions[i]
		var uf: Vector3 = unit_forwards[i] if i < unit_forwards.size() else Vector3.FORWARD
		var to_p := player_pos - upos
		to_p.y = 0.0
		var dist := to_p.length()
		if dist <= eff_range:
			var ang := rad_to_deg(acos(clampf(uf.normalized().dot(to_p.normalized()), -1.0, 1.0))) if dist > 0.05 else 0.0
			if ang <= LOS_HALF_ANGLE_DEG or dist < 10.0:
				spotted = true
				break

	# Helicopter aerial spotlight at 4★-5★
	if GameState.wanted_stars >= 4:
		heli_active = true
		var target := player_pos if spotted else GameState.last_known_pos
		active_heli_pos = active_heli_pos.lerp(target + Vector3(cos(heli_angle) * 14.0, 29.0, sin(heli_angle) * 14.0), minf(1.0, delta * 1.4))
		heli_angle += delta * 0.55
		var flat_d := Vector2(active_heli_pos.x - player_pos.x, active_heli_pos.z - player_pos.z).length()
		if flat_d <= (eff_range * 0.68):
			spotted = true
		heli_fire_cooldown -= delta
		if heli_fire_cooldown <= 0.0 and GameState.wanted_stars >= 4 and spotted:
			heli_telegraph_pos = player_pos
			heli_fire_cooldown = 3.0 if GameState.wanted_stars == 5 else 4.2
			GameState.world_event.emit("heli_telegraph", {"pos": heli_telegraph_pos})
	else:
		heli_active = false

	if spotted:
		GameState.wanted_spotted = true
		GameState.last_known_pos = player_pos
		GameState.escape_timer = float(GameState.get_escape_duration(GameState.wanted_stars))
		GameState.wanted_changed.emit(GameState.wanted_stars, true)
	else:
		GameState.wanted_spotted = false
		var dist_from_lkp := player_pos.distance_to(GameState.last_known_pos)
		var rate := 2.0 if dist_from_lkp > search_perimeter_radius else 1.0
		GameState.escape_timer = maxf(0.0, GameState.escape_timer - delta * rate)
		GameState.wanted_changed.emit(GameState.wanted_stars, false)
		if GameState.escape_timer <= 0.0:
			var bonus := GameState.wanted_stars * 150
			GameState.set_wanted(0, false)
			clear_temp_entities()
			GameState.add_cash(bonus)
			GameState.toast.emit("ESCAPED! +$%d" % bonus)
			RadioAudio.play_sfx("sfx_cash")

func _refresh_roadblocks(player_pos: Vector3) -> void:
	active_roadblocks.clear()
	if GameState.wanted_stars < 3:
		return
	var anchors := MiniLeonidaLayout.get_roadblock_anchors()
	anchors.sort_custom(func(a, b):
		return player_pos.distance_to(a["pos"]) < player_pos.distance_to(b["pos"])
	)
	var max_rb := 2 if GameState.wanted_stars == 3 else (3 if GameState.wanted_stars == 4 else 4)
	for i in range(mini(max_rb, anchors.size())):
		var a: Dictionary = anchors[i]
		if GameState.wanted_stars >= 4 or not a["is_bridge"]:
			active_roadblocks.append(a)

func _physics_process(delta: float) -> void:
	if not GameState.is_game_started or GameState.is_paused or _player_ref == null:
		return
	# Prune freed units
	active_units = active_units.filter(func(u): return is_instance_valid(u))

	var ppos := _player_ref.global_position
	var domain := str(_player_ref.call("get_current_domain")) if _player_ref.has_method("get_current_domain") else "land"

	var positions: Array = []
	var forwards: Array = []
	for u in active_units:
		positions.append(u.global_position)
		forwards.append(-u.global_transform.basis.z)

	update_wanted_logic(delta, ppos, domain, positions, forwards)

	_spawn_timer -= delta
	if _spawn_timer <= 0.0 and _police_scene != null and _unit_container != null:
		_spawn_timer = 2.0
		var desired := get_target_unit_count(GameState.wanted_stars)
		if active_units.size() < desired:
			_spawn_unit_near(ppos, domain)

func _spawn_unit_near(ppos: Vector3, domain: String) -> void:
	var ang := randf() * TAU
	var dist := randf_range(52.0, 88.0)
	var sp := ppos + Vector3(cos(ang) * dist, 0.1, sin(ang) * dist)
	sp.x = clampf(sp.x, 24.0, MiniLeonidaLayout.WORLD_SIZE - 24.0)
	sp.z = clampf(sp.z, 24.0, MiniLeonidaLayout.WORLD_SIZE - 24.0)
	var surf := MiniLeonidaLayout.is_drivable_surface(sp)
	var unit := _police_scene.instantiate() as Node3D
	var kind := "cruiser"
	if GameState.wanted_stars >= 3 and (domain == "water" or surf in ["water", "swamp"]):
		kind = "boat"
	elif GameState.wanted_stars >= 4 and randf() < 0.45:
		kind = "swat"
	elif GameState.wanted_stars >= 3 and randf() < 0.55:
		kind = "suv"
	elif GameState.wanted_stars >= 1 and randf() < 0.30:
		kind = "moto"
	unit.position = sp
	if unit.has_method("configure"):
		unit.configure(kind, _player_ref)
	_unit_container.add_child(unit)
	active_units.append(unit)

func clear_temp_entities() -> void:
	active_roadblocks.clear()
	heli_active = false
	for u in active_units:
		if is_instance_valid(u):
			u.queue_free()
	active_units.clear()

func is_point_blocked_by_roadblock(pos: Vector3, radius: float = 16.0) -> bool:
	for rb in active_roadblocks:
		if pos.distance_to(rb["pos"]) < radius:
			return true
	return false
