class_name Protagonist
extends CharacterBody3D

## Lucia & Jason dual protagonist: twin-stick combat, dodge roll, Q-switch,
## 3-domain vehicle enter/exit, trunk interact, parachute glide, and AI_DRIVE_ESCAPE.

signal interacted(kind: String, target: Node)
signal died(who: String)
signal busted(who: String)

@export var char_id: String = "lucia"

var is_active: bool = false
var current_vehicle: ArcadeVehicle = null
var partner_ref: Protagonist = null
var weather_ref: WeatherSystem = null
var ai_mode: String = "STANDBY" # STANDBY | FOLLOW_FOOT | AI_DRIVE_ESCAPE | WAIT_IN_CAR
var _model_root: Node3D = null
var _chute_node: Node3D = null
var _ring_mesh: MeshInstance3D = null
var _fire_cd: float = 0.0
var _dodge_cd: float = 0.0
var _dodge_timer: float = 0.0
var _dodge_dir := Vector3.ZERO
var _parachuting := false
var _busted_timer := 0.0
var _partner_snap_timer := 0.0
var _escape_target := Vector3.ZERO

func _ready() -> void:
	collision_layer = 4
	collision_mask = 1 | 2
	setup_visuals()

func setup_visuals() -> void:
	if _model_root != null:
		_model_root.queue_free()
	var model_name := "char_lucia" if char_id == "lucia" else "char_jason"
	var outfit: Dictionary = GameState.OUTFIT_PRESETS[clampi(GameState.outfit_idx, 0, GameState.OUTFIT_PRESETS.size() - 1)]
	_model_root = ModelLoader.instantiate_model(model_name, outfit.get(char_id, Color.WHITE))
	add_child(_model_root)

	if _ring_mesh == null:
		_ring_mesh = MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.72
		tm.outer_radius = 0.90
		var rm := StandardMaterial3D.new()
		rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		rm.albedo_color = Color(1.0, 0.35, 0.65) if char_id == "lucia" else Color(0.0, 0.92, 0.95)
		tm.material = rm
		_ring_mesh.mesh = tm
		_ring_mesh.position.y = 0.06
		add_child(_ring_mesh)

	if get_node_or_null("CollisionShape3D") == null:
		var cs := CollisionShape3D.new()
		cs.name = "CollisionShape3D"
		var cap := CapsuleShape3D.new()
		cap.radius = 0.42
		cap.height = 1.65
		cs.shape = cap
		cs.position.y = 0.85
		add_child(cs)

func get_current_domain() -> String:
	if current_vehicle != null and is_instance_valid(current_vehicle):
		return current_vehicle.domain
	return "land"

func is_in_vehicle() -> bool:
	return current_vehicle != null and is_instance_valid(current_vehicle)

func get_move_speed() -> float:
	return 8.2 if char_id == "lucia" else 7.4

func get_aim_world_pos() -> Vector3:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return global_position + (-global_transform.basis.z * 8.0)
	var mp := get_viewport().get_mouse_position()
	var origin := cam.project_ray_origin(mp)
	var dir := cam.project_ray_normal(mp)
	if absf(dir.y) < 0.001:
		return global_position
	var t := (global_position.y - origin.y) / dir.y
	return origin + dir * maxf(0.0, t)

func _set_collider_disabled(disabled_flag: bool) -> void:
	var cs := get_node_or_null("CollisionShape3D")
	if cs is CollisionShape3D:
		(cs as CollisionShape3D).disabled = disabled_flag

func enter_vehicle(veh: ArcadeVehicle, as_passenger: bool = false) -> void:
	if veh == null or veh.is_exploded:
		return
	current_vehicle = veh
	if not as_passenger:
		veh.occupied_by = self
	veh.weather_ref = weather_ref
	visible = false
	_set_collider_disabled(true)
	global_position = veh.global_position
	_parachuting = false
	if _chute_node != null:
		_chute_node.visible = false
	# Auto-board nearby partner into passenger seat so Q-switch AI_DRIVE_ESCAPE works smoothly
	if not as_passenger and partner_ref != null and not partner_ref.is_in_vehicle():
		if partner_ref.global_position.distance_to(veh.global_position) < 22.0 or GameState.active_mission_id != "":
			partner_ref.enter_vehicle(veh, true)

func exit_vehicle() -> void:
	if not is_in_vehicle():
		return
	var veh := current_vehicle
	var was_air := veh.is_airborne and veh.position.y > 4.0
	var side_sign := 1.0 if is_active else -1.0
	var exit_pos := _pick_safe_exit_pos(veh, side_sign)
	if was_air:
		_parachuting = true
		if _chute_node == null:
			_chute_node = ModelLoader.instantiate_model("prop_parachute")
			_chute_node.position = Vector3(0, 1.4, 0)
			add_child(_chute_node)
		_chute_node.visible = true
		exit_pos.y = veh.position.y
	else:
		exit_pos.y = 0.05
	if veh.occupied_by == self:
		veh.occupied_by = null
	veh.ai_driver_active = false
	current_vehicle = null
	visible = true
	_set_collider_disabled(false)
	global_position = exit_pos
	if is_active and partner_ref != null and partner_ref.is_in_vehicle() and partner_ref.current_vehicle == veh:
		partner_ref.exit_vehicle()

func _pick_safe_exit_pos(veh: ArcadeVehicle, preferred_sign: float) -> Vector3:
	var candidates := [
		veh.global_position + veh.global_transform.basis.x * (2.6 * preferred_sign),
		veh.global_position + veh.global_transform.basis.x * (-2.6 * preferred_sign),
		veh.global_position + veh.global_transform.basis.z * 3.2,
		veh.global_position - veh.global_transform.basis.z * 3.2,
	]
	for cand in candidates:
		var s := MiniLeonidaLayout.is_drivable_surface(cand)
		if s != "water" or veh.domain == "water":
			return cand
	return candidates[0]

func on_vehicle_exploded() -> void:
	exit_vehicle()
	take_damage(999.0)

func take_damage(amount: float) -> void:
	if not is_active:
		return # Inactive partner stays protected from off-screen deaths
	var rem := amount
	if GameState.armor > 0.0:
		var abs_d := minf(GameState.armor, rem * 0.6)
		GameState.armor -= abs_d
		rem -= abs_d
	GameState.hp = maxf(0.0, GameState.hp - rem)
	if GameState.hp <= 0.0:
		RadioAudio.play_sfx("sfx_fail_sting")
		died.emit(char_id)

func fire_weapon() -> void:
	var w_id := GameState.active_weapon
	var spec: Dictionary = GameState.DEFAULT_WEAPONS.get(w_id, GameState.DEFAULT_WEAPONS["pistol"])
	if _fire_cd > 0.0:
		return
	if not bool(spec["infinite"]):
		if int(GameState.ammo.get(w_id, 0)) <= 0:
			GameState.active_weapon = "pistol"
			return
		GameState.ammo[w_id] = maxi(0, int(GameState.ammo.get(w_id, 0)) - 1)
	_fire_cd = float(spec["rate"])
	RadioAudio.play_sfx("sfx_%s" % w_id, -6.0, randf_range(0.95, 1.05))
	var spread := float(spec["spread"]) * (0.8 if char_id == "jason" else 1.0)
	var aim := get_aim_world_pos() - global_position
	aim.y = 0.0
	if aim.length() < 0.2:
		aim = -global_transform.basis.z
	aim = aim.normalized()
	rotation.y = atan2(-aim.x, -aim.z)

	var space := get_world_3d().direct_space_state
	var hit_target := false
	for _i in range(int(spec["pellets"])):
		var dir := aim.rotated(Vector3.UP, randf_range(-spread, spread))
		var from := global_position + Vector3(0, 1.2, 0)
		var q := PhysicsRayQueryParameters3D.create(from, from + dir * 42.0)
		q.exclude = [self]
		if is_in_vehicle():
			q.exclude.append(current_vehicle)
		var hit := space.intersect_ray(q)
		if not hit.is_empty():
			var col = hit.get("collider")
			if col != null and col.has_method("take_damage"):
				col.take_damage(float(spec["dmg"]))
				hit_target = true
	var cop_nearby := false
	for u in DispatchManager.active_units:
		if is_instance_valid(u) and u.global_position.distance_to(global_position) < 48.0:
			cop_nearby = true
			break
	if hit_target or cop_nearby or GameState.active_mission_id != "":
		DispatchManager.register_crime(1, global_position)

func _physics_process(delta: float) -> void:
	if not GameState.is_game_started or GameState.is_paused:
		return
	_fire_cd = maxf(0.0, _fire_cd - delta)
	_dodge_cd = maxf(0.0, _dodge_cd - delta)

	if is_active:
		_process_active(delta)
	else:
		_process_partner_ai(delta)

func _process_active(delta: float) -> void:
	var ix := Input.get_axis("move_left", "move_right")
	var iz := Input.get_axis("move_up", "move_down")
	var handbrake := Input.is_action_pressed("handbrake")

	if is_in_vehicle():
		var veh := current_vehicle
		# Check BUSTED (only land/water vehicle pinned slowly near active cop)
		if veh.domain in ["land", "water"] and GameState.wanted_stars > 0 and veh.current_speed < 1.5:
			var pinned := false
			for u in DispatchManager.active_units:
				if is_instance_valid(u) and u.global_position.distance_to(veh.global_position) < 5.5:
					pinned = true
					break
			if pinned:
				_busted_timer += delta
				if _busted_timer >= 3.0:
					_busted_timer = 0.0
					RadioAudio.play_sfx("sfx_fail_sting")
					busted.emit(char_id)
					return
			else:
				_busted_timer = maxf(0.0, _busted_timer - delta * 2.0)
		else:
			_busted_timer = 0.0

		if not veh.ai_driver_active and not GameState.ui_modal_open:
			veh.drive_step(delta, -iz, ix, handbrake)
		global_position = veh.global_position
		if not GameState.ui_modal_open and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			fire_weapon()
		return

	if GameState.ui_modal_open:
		return

	# Parachute descent
	if _parachuting:
		position.y = maxf(0.1, position.y - 8.5 * delta)
		velocity = Vector3(ix, 0.0, iz).normalized() * 11.0
		velocity.y = 0.0
		global_position += velocity * delta
		if position.y <= 0.15:
			_parachuting = false
			if _chute_node != null:
				_chute_node.visible = false
		return

	# On-foot dodge roll
	if Input.is_action_just_pressed("handbrake") and _dodge_cd <= 0.0:
		var mv := Vector3(ix, 0.0, iz)
		_dodge_dir = mv.normalized() if mv.length() > 0.1 else -global_transform.basis.z
		_dodge_timer = 0.22
		_dodge_cd = 0.85

	if _dodge_timer > 0.0:
		_dodge_timer -= delta
		velocity = _dodge_dir * (get_move_speed() * 2.0)
	else:
		var move := Vector3(ix, 0.0, iz)
		if move.length() > 1.0:
			move = move.normalized()
		velocity = move * get_move_speed()

	var aim := get_aim_world_pos() - global_position
	aim.y = 0.0
	if aim.length() > 0.25:
		rotation.y = atan2(-aim.x, -aim.z)

	move_and_slide()
	if not _parachuting and position.y > -10.0:
		position.y = 0.05
	position.x = clampf(position.x, 8.0, MiniLeonidaLayout.WORLD_SIZE - 8.0)
	position.z = clampf(position.z, 8.0, MiniLeonidaLayout.WORLD_SIZE - 8.0)
	# Keep on-foot player out of deep open ocean (bridges & piers remain walkable)
	if position.y > -10.0 and MiniLeonidaLayout.is_drivable_surface(global_position) == "water":
		global_position -= velocity * delta * 1.5

	if not GameState.ui_modal_open and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		fire_weapon()

func _process_partner_ai(delta: float) -> void:
	if partner_ref == null:
		return
	if is_in_vehicle() and ai_mode == "AI_DRIVE_ESCAPE":
		var veh := current_vehicle
		veh.ai_driver_active = true
		var target := _pick_escape_waypoint(veh.global_position)
		var to_t := target - veh.global_position
		to_t.y = 0.0
		var desired_yaw := atan2(-to_t.x, -to_t.z)
		var diff := wrapf(desired_yaw - veh.rotation.y, -PI, PI)
		var steer := clampf(-diff * 2.0, -1.0, 1.0)
		veh.drive_step(delta, 0.82, steer, false)
		global_position = veh.global_position
		return

	if ai_mode == "FOLLOW_FOOT":
		var dist := global_position.distance_to(partner_ref.global_position)
		if dist > 26.0:
			_partner_snap_timer += delta
			if _partner_snap_timer >= GameState.get_partner_snap_delay():
				_partner_snap_timer = 0.0
				global_position = partner_ref.global_position + Vector3(-2.5, 0.0, 2.5)
		elif dist > 3.8:
			_partner_snap_timer = 0.0
			var dir := (partner_ref.global_position - global_position).normalized()
			velocity = dir * (get_move_speed() * 0.92)
			move_and_slide()
		else:
			_partner_snap_timer = 0.0

func _pick_escape_waypoint(from_pos: Vector3) -> Vector3:
	if GameState.wanted_stars == 0:
		var sh := GameState.get_nearest_safehouse_pos(from_pos)
		return sh["pos"]
	var best_pos := from_pos + Vector3(0, 0, -40)
	var best_score := -INF
	var graph := MiniLeonidaLayout.build_road_graph()
	for nid in graph.keys():
		var np: Vector3 = graph[nid]["pos"]
		if DispatchManager.is_point_blocked_by_roadblock(np, 24.0):
			continue
		var d_self := from_pos.distance_to(np)
		if d_self < 18.0 or d_self > 320.0:
			continue
		var min_cop := 999.0
		for u in DispatchManager.active_units:
			if is_instance_valid(u):
				min_cop = minf(min_cop, u.global_position.distance_to(np))
		var score := min_cop - d_self * 0.25
		if score > best_score:
			best_score = score
			best_pos = np
	return best_pos
