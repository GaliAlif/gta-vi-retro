class_name BossVance
extends CharacterBody3D

## M6 Mini-Boss: Capt. Vance — Phase A obsidian Tactical SUV (420 HP) -> Phase B foot duel (260 HP).

signal phase_changed(phase: int, hp: float, max_hp: float)
signal defeated

const MAX_HP_PHASE_A := 420.0
const MAX_HP_PHASE_B := 260.0

var phase: int = 1
var hp: float = MAX_HP_PHASE_A
var target_ref: Node3D = null
var _model_root: Node3D = null
var _fire_cd: float = 0.9

func _ready() -> void:
	collision_layer = 2
	collision_mask = 1 | 2
	_load_phase_model()

func setup(target: Node3D) -> void:
	target_ref = target
	phase = 1
	hp = MAX_HP_PHASE_A
	_load_phase_model()
	phase_changed.emit(phase, hp, MAX_HP_PHASE_A)

func _load_phase_model() -> void:
	if _model_root != null:
		_model_root.queue_free()
	if phase == 1:
		_model_root = ModelLoader.instantiate_model("veh_suv", Color(0.08, 0.09, 0.12))
	else:
		_model_root = ModelLoader.instantiate_model("char_tac", Color(0.88, 0.72, 0.22))
	add_child(_model_root)
	if get_node_or_null("CollisionShape3D") == null:
		var cs := CollisionShape3D.new()
		cs.name = "CollisionShape3D"
		var bs := BoxShape3D.new()
		bs.size = Vector3(2.4, 2.0, 5.0)
		cs.shape = bs
		cs.position.y = 1.0
		add_child(cs)

func take_damage(amount: float) -> void:
	hp = maxf(0.0, hp - amount)
	if phase == 1:
		# Transitions to Phase B when SUV drops below 35% HP
		if hp <= MAX_HP_PHASE_A * 0.35:
			phase = 2
			hp = MAX_HP_PHASE_B
			_load_phase_model()
			RadioAudio.play_sfx("sfx_explosion")
			GameState.toast.emit("CAPT. VANCE EXITS HIS SUV — FINISH HIM!")
			phase_changed.emit(phase, hp, MAX_HP_PHASE_B)
		else:
			phase_changed.emit(phase, hp, MAX_HP_PHASE_A)
	else:
		phase_changed.emit(phase, hp, MAX_HP_PHASE_B)
		if hp <= 0.0:
			RadioAudio.play_sfx("sfx_static_glitch")
			defeated.emit()
			queue_free()

func _physics_process(delta: float) -> void:
	if target_ref == null or GameState.is_paused:
		return
	var to_t := target_ref.global_position - global_position
	to_t.y = 0.0
	var dist := to_t.length()
	if dist > 2.5:
		var dir := to_t.normalized()
		rotation.y = atan2(-dir.x, -dir.z)
		velocity = dir * (16.5 if phase == 1 else 7.2)
		move_and_slide()
	_fire_cd -= delta
	if _fire_cd <= 0.0 and dist < 28.0:
		_fire_cd = 1.05 if phase == 1 else 0.72
		if target_ref.has_method("take_damage") and randf() < 0.65:
			target_ref.take_damage(10.0 if phase == 1 else 14.0)
