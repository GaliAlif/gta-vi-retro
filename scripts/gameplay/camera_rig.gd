class_name CameraRig
extends Camera3D

## Chinatown Wars style top-down 2.5D camera with domain-adaptive height,
## velocity look-ahead, Q-switch arc zoom, and title orbit mode.

var target_node: Node3D = null
var orbit_mode: bool = true
var orbit_center: Vector3 = Vector3(3.5 * 256.0, 0.0, 1.5 * 256.0)
var _orbit_angle: float = 0.0
var _switch_arc: float = 0.0
var _shake: float = 0.0

func _ready() -> void:
	fov = 42.0
	near = 0.5
	far = 900.0
	rotation_degrees = Vector3(-70.0, 0.0, 0.0)

func trigger_switch_arc() -> void:
	_switch_arc = 1.0

func add_shake(amount: float) -> void:
	_shake = minf(1.2, _shake + amount)

func _process(delta: float) -> void:
	if orbit_mode:
		_orbit_angle += delta * 0.16
		var pos := orbit_center + Vector3(cos(_orbit_angle) * 65.0, 56.0, sin(_orbit_angle) * 65.0 + 30.0)
		global_position = pos
		look_at(orbit_center, Vector3.UP)
		return

	if target_node == null:
		return

	var base_h := 24.0
	var look_ahead := Vector3.ZERO
	if target_node is Protagonist:
		var p := target_node as Protagonist
		if p.is_in_vehicle():
			var v := p.current_vehicle
			var spd_t := clampf(v.current_speed / maxf(v.max_speed, 1.0), 0.0, 1.0)
			if v.domain == "air":
				base_h = lerpf(54.0, 68.0, spd_t) + v.position.y * 0.65
			elif v.domain == "water":
				base_h = lerpf(34.0, 50.0, spd_t)
			else:
				base_h = lerpf(28.0, 44.0, spd_t)
			look_ahead = Vector3(v.velocity.x, 0.0, v.velocity.z).limit_length(6.5)
		else:
			var aim := p.get_aim_world_pos() - p.global_position
			aim.y = 0.0
			look_ahead = aim.limit_length(3.5)

	_switch_arc = maxf(0.0, _switch_arc - delta * 2.2)
	var arc_lift := sin(_switch_arc * PI) * 25.0
	_shake = maxf(0.0, _shake - delta * 3.8)
	var jitter := Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * _shake * 0.6

	var tpos := target_node.global_position + look_ahead
	var desired := Vector3(tpos.x, base_h + arc_lift, tpos.z + base_h * 0.36) + jitter
	global_position = global_position.lerp(desired, minf(1.0, delta * 6.5))
	rotation_degrees = Vector3(-70.0, 0.0, 0.0)
