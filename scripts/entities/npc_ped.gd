class_name NpcPed
extends CharacterBody3D

## Ambient pedestrian: walks along chunk lanes, panics and sprints away from nearby gunshots.

var hp := 40.0
var speed := 2.6
var move_dir := Vector3.FORWARD
var panic_timer := 0.0
var _turn_timer := 3.0

func _ready() -> void:
	collision_layer = 8
	collision_mask = 1
	var palette := [Color(0.95, 0.85, 0.45), Color(0.95, 0.50, 0.72), Color(0.32, 0.88, 0.80), Color(0.98, 0.96, 0.92)]
	var m := ModelLoader.instantiate_model("char_civ", palette[randi() % palette.size()])
	add_child(m)
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.36
	cap.height = 1.55
	cs.shape = cap
	cs.position.y = 0.8
	add_child(cs)
	move_dir = Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized()

func take_damage(dmg: float) -> void:
	hp -= dmg
	panic_timer = 6.0
	if hp <= 0.0:
		DispatchManager.register_crime(1, global_position)
		queue_free()

func _physics_process(delta: float) -> void:
	if not GameState.is_game_started or GameState.is_paused:
		return
	_turn_timer -= delta
	if panic_timer > 0.0:
		panic_timer -= delta
	elif _turn_timer <= 0.0:
		_turn_timer = randf_range(2.5, 6.0)
		move_dir = move_dir.rotated(Vector3.UP, randf_range(-1.4, 1.4))
	var spd := speed * (2.2 if panic_timer > 0.0 else 1.0)
	velocity = move_dir * spd
	velocity.y = 0.0
	if MiniLeonidaLayout.is_drivable_surface(global_position + velocity * 0.25) == "water":
		move_dir = -move_dir
		velocity = move_dir * spd
	rotation.y = atan2(-move_dir.x, -move_dir.z)
	move_and_slide()
	position.y = 0.05
