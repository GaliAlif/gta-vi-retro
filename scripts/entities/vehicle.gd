class_name ArcadeVehicle
extends CharacterBody3D

## Unified 3-domain arcade vehicle physics: Land (drift/upgrades), Water (speedboat/airboat),
## and Air (seaplane/heli locked cruise altitude with ground shadow & auto-land).

const SPECS := {
	"veh_coupe": {"domain": "land", "max_speed": 34.0, "accel": 28.0, "turn": 2.9, "grip_n": 8.5, "grip_d": 2.1, "hp": 140.0, "name": "COUPE"},
	"veh_sedan": {"domain": "land", "max_speed": 28.0, "accel": 22.0, "turn": 2.5, "grip_n": 9.2, "grip_d": 2.6, "hp": 170.0, "name": "SEDAN"},
	"veh_police": {"domain": "land", "max_speed": 32.0, "accel": 26.0, "turn": 2.8, "grip_n": 9.5, "grip_d": 2.6, "hp": 190.0, "name": "VCPD CRUISER"},
	"veh_suv": {"domain": "land", "max_speed": 26.0, "accel": 20.0, "turn": 2.1, "grip_n": 8.8, "grip_d": 3.0, "hp": 290.0, "name": "TACTICAL SUV"},
	"veh_swat_van": {"domain": "land", "max_speed": 24.0, "accel": 17.0, "turn": 1.8, "grip_n": 9.5, "grip_d": 3.5, "hp": 420.0, "name": "SWAT VAN"},
	"veh_cash_van": {"domain": "land", "max_speed": 25.0, "accel": 16.0, "turn": 1.9, "grip_n": 9.0, "grip_d": 3.0, "hp": 320.0, "name": "CASH VAN"},
	"veh_offroad": {"domain": "land", "max_speed": 29.0, "accel": 24.0, "turn": 2.6, "grip_n": 8.2, "grip_d": 2.4, "hp": 240.0, "name": "BAYOU 4X4"},
	"veh_sport_moto": {"domain": "land", "max_speed": 38.0, "accel": 34.0, "turn": 3.4, "grip_n": 10.2, "grip_d": 2.8, "hp": 90.0, "name": "STREET MOTO"},
	"veh_moto_cop": {"domain": "land", "max_speed": 36.0, "accel": 32.0, "turn": 3.2, "grip_n": 10.0, "grip_d": 2.8, "hp": 110.0, "name": "MOTO COP"},
	"veh_speedboat": {"domain": "water", "max_speed": 33.0, "accel": 22.0, "turn": 2.4, "grip_n": 5.2, "grip_d": 1.8, "hp": 180.0, "name": "SPEEDBOAT"},
	"veh_airboat": {"domain": "water", "max_speed": 28.0, "accel": 20.0, "turn": 3.1, "grip_n": 4.2, "grip_d": 1.4, "hp": 160.0, "name": "AIRBOAT"},
	"veh_seaplane": {"domain": "air", "max_speed": 48.0, "accel": 24.0, "turn": 1.7, "grip_n": 4.0, "grip_d": 2.0, "hp": 220.0, "name": "SEAPLANE"},
	"veh_heli": {"domain": "air", "max_speed": 38.0, "accel": 26.0, "turn": 2.5, "grip_n": 6.5, "grip_d": 4.5, "hp": 260.0, "name": "HELICOPTER"},
}

var model_id: String = "veh_coupe"
var paint_color: Color = Color.TRANSPARENT
var domain: String = "land"
var max_speed: float = 34.0
var accel: float = 28.0
var turn_rate: float = 2.9
var grip_normal: float = 8.5
var grip_drift: float = 2.1
var max_hp: float = 140.0
var hp: float = 140.0
var is_exploded: bool = false
var explosion_fuse: float = -1.0
var occupied_by: Node3D = null
var ai_driver_active: bool = false
var is_airborne: bool = false
var current_speed: float = 0.0
var engine_tier: int = 0
var armor_tier: int = 0
var handling_tier: int = 0
var weather_ref: WeatherSystem = null
var _model_root: Node3D = null
var _shadow_disc: MeshInstance3D = null
var _rotor_node: Node3D = null
var _air_vy: float = 0.0
var _stunt_cooldown: float = 0.0

func _ready() -> void:
	collision_layer = 2
	collision_mask = 1 | 2
	configure(model_id, paint_color)

func configure(new_model: String, tint: Color = Color.TRANSPARENT, upgrades: Dictionary = {}) -> void:
	model_id = new_model if SPECS.has(new_model) else "veh_coupe"
	paint_color = tint
	var sp: Dictionary = SPECS[model_id]
	domain = sp["domain"]
	engine_tier = int(upgrades.get("engine", 0))
	armor_tier = int(upgrades.get("armor", 0))
	handling_tier = int(upgrades.get("handling", 0))
	max_speed = float(sp["max_speed"]) * (1.0 + 0.08 * engine_tier)
	accel = float(sp["accel"]) * (1.0 + 0.08 * engine_tier)
	turn_rate = float(sp["turn"]) * (1.0 + 0.06 * handling_tier)
	grip_normal = float(sp["grip_n"]) * (1.0 + 0.10 * handling_tier)
	grip_drift = float(sp["grip_d"])
	max_hp = float(sp["hp"]) * (1.0 + 0.25 * armor_tier)
	hp = max_hp
	is_exploded = false
	explosion_fuse = -1.0

	if _model_root != null:
		_model_root.queue_free()
	_model_root = ModelLoader.instantiate_model(model_id, paint_color)
	add_child(_model_root)
	_rotor_node = _find_node_part(_model_root, "rotor")
	if _rotor_node == null:
		_rotor_node = _find_node_part(_model_root, "propeller")

	if _shadow_disc == null and domain == "air":
		_shadow_disc = MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 2.8
		cm.bottom_radius = 2.8
		cm.height = 0.08
		var sm := StandardMaterial3D.new()
		sm.albedo_color = Color(0.0, 0.0, 0.0, 0.45)
		sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		cm.material = sm
		_shadow_disc.mesh = cm
		add_child(_shadow_disc)

	# Ensure collider exists
	if get_node_or_null("CollisionShape3D") == null:
		var cs := CollisionShape3D.new()
		cs.name = "CollisionShape3D"
		var bs := BoxShape3D.new()
		bs.size = Vector3(2.2, 1.5, 4.6) if domain != "air" else Vector3(3.0, 2.0, 5.2)
		cs.shape = bs
		cs.position.y = 0.8
		add_child(cs)

func _find_node_part(root: Node, key: String) -> Node3D:
	for c in root.get_children():
		if key in c.name.to_lower() and c is Node3D:
			return c as Node3D
		var found := _find_node_part(c, key)
		if found != null:
			return found
	return null

func get_display_name() -> String:
	return str(SPECS.get(model_id, {}).get("name", "VEHICLE"))

func get_rear_trunk_pos() -> Vector3:
	return global_position + global_transform.basis.z * 2.8

func repair_and_repaint(new_color: Color) -> void:
	hp = max_hp
	is_exploded = false
	explosion_fuse = -1.0
	paint_color = new_color
	if _model_root != null:
		ModelLoader.tint_named_mesh(_model_root, ["body"], new_color)

func take_damage(amount: float) -> void:
	if is_exploded:
		return
	hp -= amount
	if hp <= 0.0 and explosion_fuse < 0.0:
		hp = 0.0
		explosion_fuse = 2.0
		GameState.toast.emit("VEHICLE CRITICAL — BAIL [E]!")

func drive_step(delta: float, throttle: float, steer: float, handbrake: bool) -> void:
	if is_exploded:
		return
	_stunt_cooldown = maxf(0.0, _stunt_cooldown - delta)
	var fwd := -global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var right := global_transform.basis.x
	right.y = 0.0
	right = right.normalized()

	var spd_fwd := velocity.dot(fwd)
	var spd_lat := velocity.dot(right)

	var grip_mult := 1.0
	if domain == "land" and weather_ref != null:
		grip_mult = weather_ref.get_land_grip_mult()
	var grip := (grip_drift if handbrake else grip_normal) * grip_mult

	if domain == "air":
		_step_air(delta, throttle, steer, handbrake, fwd, right, spd_fwd, spd_lat)
		return

	# Land & Water shared arcade drift model
	if absf(throttle) > 0.01:
		spd_fwd += throttle * accel * delta
	else:
		spd_fwd *= maxf(0.0, 1.0 - 2.4 * delta)

	# Water & Shoreline surface enforcement
	var surf := MiniLeonidaLayout.is_drivable_surface(global_position)
	if domain == "water":
		if surf == "swamp" and model_id == "veh_speedboat":
			# Speedboat grounds gently in shallow Everglades swamp
			spd_fwd *= 0.35
		global_position.y = sin(Time.get_ticks_msec() * 0.004) * 0.10 - 0.15
	elif surf == "swamp":
		# Off-road handles swamp better than sports cars
		spd_fwd *= 0.92 if model_id == "veh_offroad" else 0.72

	spd_fwd = clampf(spd_fwd, -max_speed * 0.4, max_speed)
	spd_lat *= exp(-grip * delta)

	if absf(spd_fwd) > 0.4 or domain == "water":
		var turn_scale := clampf(absf(spd_fwd) / 8.0, 0.25, 1.0)
		var rev := -1.0 if spd_fwd < -0.5 else 1.0
		rotation.y -= steer * turn_rate * turn_scale * rev * delta

	var drift_vec := weather_ref.get_wind_drift(domain) if weather_ref != null else Vector3.ZERO
	velocity = fwd * spd_fwd + right * spd_lat + drift_vec
	# Prevent land vehicles from entering deep ocean & boats from driving onto city land
	var next_surf := MiniLeonidaLayout.is_drivable_surface(global_position + velocity * 0.18)
	if domain == "land" and surf != "water" and next_surf == "water" and position.y <= 0.2:
		velocity = -velocity * 0.25
		spd_fwd = 0.0
	elif domain == "water" and surf in ["water", "swamp"] and next_surf in ["land", "bridge"]:
		velocity = -velocity * 0.25
		spd_fwd = 0.0
	if domain == "land":
		# Stunt ramp jump boost
		if _stunt_cooldown <= 0.0 and absf(spd_fwd) > 12.0:
			for ramp in MiniLeonidaLayout.get_stunt_ramps():
				if global_position.distance_to(ramp["pos"]) < 6.0:
					_air_vy = 11.5
					_stunt_cooldown = 3.0
					RadioAudio.play_sfx("sfx_stunt")
					if not (ramp["id"] in GameState.completed_stunts):
						GameState.completed_stunts.append(ramp["id"])
						GameState.add_cash(int(ramp["reward"]))
						GameState.toast.emit("STUNT JUMP! +$%d" % int(ramp["reward"]))
					break
		if position.y > 0.05 or _air_vy > 0.0:
			velocity.y = _air_vy
			_air_vy -= 24.0 * delta
		else:
			position.y = 0.0
			velocity.y = 0.0
			_air_vy = 0.0

	current_speed = Vector2(velocity.x, velocity.z).length()
	move_and_slide()
	position.x = clampf(position.x, 12.0, MiniLeonidaLayout.WORLD_SIZE - 12.0)
	position.z = clampf(position.z, 12.0, MiniLeonidaLayout.WORLD_SIZE - 12.0)

	if _rotor_node != null:
		_rotor_node.rotation.z += delta * (12.0 + current_speed * 0.6)

func _step_air(delta: float, throttle: float, steer: float, brake_land: bool, fwd: Vector3, right: Vector3, spd_fwd: float, spd_lat: float) -> void:
	if brake_land:
		spd_fwd *= maxf(0.0, 1.0 - 2.6 * delta)
		position.y = maxf(0.0, position.y - 11.0 * delta)
		is_airborne = position.y > 1.2
	elif absf(throttle) > 0.1:
		spd_fwd = clampf(spd_fwd + throttle * accel * delta, -10.0, max_speed)
		if (model_id == "veh_heli" or absf(spd_fwd) > 12.0):
			position.y = minf(MiniLeonidaLayout.CRUISE_ALTITUDE, position.y + 10.5 * delta)
			is_airborne = position.y > 1.5
	else:
		spd_fwd *= maxf(0.0, 1.0 - 1.2 * delta)

	rotation.y -= steer * turn_rate * delta
	spd_lat *= exp(-grip_normal * delta)
	var wind := weather_ref.get_wind_drift("air") if (weather_ref != null and is_airborne) else Vector3.ZERO
	velocity = fwd * spd_fwd + right * spd_lat + wind
	velocity.y = 0.0
	current_speed = Vector2(velocity.x, velocity.z).length()
	# Simple altitude-safe motion without colliding ground walls while airborne
	if is_airborne:
		global_position += velocity * delta
		global_position.x = clampf(global_position.x, 14.0, MiniLeonidaLayout.WORLD_SIZE - 14.0)
		global_position.z = clampf(global_position.z, 14.0, MiniLeonidaLayout.WORLD_SIZE - 14.0)
	else:
		move_and_slide()
	if _shadow_disc != null:
		_shadow_disc.global_position = Vector3(global_position.x, 0.15, global_position.z)
	if _rotor_node != null:
		_rotor_node.rotation.y += delta * 26.0

func _physics_process(delta: float) -> void:
	if explosion_fuse >= 0.0 and not is_exploded:
		explosion_fuse -= delta
		if explosion_fuse <= 0.0:
			is_exploded = true
			RadioAudio.play_sfx("sfx_explosion")
			ModelLoader.tint_named_mesh(_model_root, ["body"], Color(0.12, 0.10, 0.10))
			if occupied_by != null and occupied_by.has_method("on_vehicle_exploded"):
				occupied_by.on_vehicle_exploded()
	if occupied_by == null and not ai_driver_active and not is_exploded:
		velocity = velocity.move_toward(Vector3.ZERO, 12.0 * delta)
		current_speed = Vector2(velocity.x, velocity.z).length()
