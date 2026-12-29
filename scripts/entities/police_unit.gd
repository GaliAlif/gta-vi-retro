class_name PoliceUnit
extends CharacterBody3D

## Multi-domain VCPD unit: cruiser, moto, SUV, Coast Guard boat, SWAT van, or foot officer.

var unit_kind: String = "cruiser"
var target_ref: Node3D = null
var hp: float = 120.0
var move_speed: float = 16.0
var _fire_cd: float = 1.2
var _model_root: Node3D = null
var _patrol_dir := Vector3.FORWARD

func configure(kind: String, target: Node3D) -> void:
	unit_kind = kind
	target_ref = target
	var model_name := "veh_police"
	match kind:
		"moto":
			model_name = "veh_moto_cop"
			hp = 90.0
			move_speed = 21.0
		"suv":
			model_name = "veh_suv"
			hp = 230.0
			move_speed = 18.0
		"swat":
			model_name = "veh_swat_van"
			hp = 340.0
			move_speed = 15.0
		"boat":
			model_name = "veh_speedboat"
			hp = 160.0
			move_speed = 20.0
		"foot":
			model_name = "char_cop"
			hp = 70.0
			move_speed = 6.2
		_:
			model_name = "veh_police"
			hp = 140.0
			move_speed = 17.5

	collision_layer = 2
	collision_mask = 1 | 2
	if _model_root != null:
		_model_root.queue_free()
	var tint := Color(0.10, 0.25, 0.55) if kind == "boat" else Color.TRANSPARENT
	_model_root = ModelLoader.instantiate_model(model_name, tint)
	add_child(_model_root)
	if get_node_or_null("CollisionShape3D") == null:
		var cs := CollisionShape3D.new()
		cs.name = "CollisionShape3D"
		var bs := BoxShape3D.new()
		bs.size = Vector3(1.2, 1.7, 1.2) if kind == "foot" else Vector3(2.2, 1.6, 4.4)
		cs.shape = bs
		cs.position.y = 0.85
		add_child(cs)

func take_damage(amount: float) -> void:
	hp -= amount
	if hp <= 0.0:
		DispatchManager.register_crime(maxi(GameState.wanted_stars, 2), global_position)
		RadioAudio.play_sfx("sfx_explosion" if unit_kind != "foot" else "sfx_crash", -8.0)
		GameState.add_cash(120)
		queue_free()

func _physics_process(delta: float) -> void:
	if not GameState.is_game_started or GameState.is_paused or target_ref == null:
		return
	if GameState.wanted_stars <= 0:
		velocity = _patrol_dir * 7.5
		move_and_slide()
		if randf() < 0.01:
			_patrol_dir = _patrol_dir.rotated(Vector3.UP, randf_range(-1.2, 1.2))
		return

	var to_t := target_ref.global_position - global_position
	to_t.y = 0.0
	var dist := to_t.length()
	if dist > 0.5:
		var dir := to_t.normalized()
		rotation.y = atan2(-dir.x, -dir.z)
		velocity = dir * move_speed
		var next_s := MiniLeonidaLayout.is_drivable_surface(global_position + velocity * 0.15)
		if unit_kind == "boat" and next_s in ["land", "bridge"]:
			velocity = Vector3.ZERO
		elif unit_kind != "boat" and next_s == "water":
			velocity = Vector3.ZERO
		velocity.y = 0.0
		move_and_slide()
		position.y = -0.15 if unit_kind == "boat" else 0.0

	_fire_cd -= delta
	if _fire_cd <= 0.0 and dist < 26.0 and GameState.wanted_stars >= 2:
		_fire_cd = 1.15 if GameState.wanted_stars >= 4 else 1.65
		if target_ref.has_method("take_damage") and randf() < 0.45:
			target_ref.take_damage(7.0 + GameState.wanted_stars * 2.0)
