class_name WorldPickup
extends Area3D

## Reusable glowing pickup for hidden stashes, 4625 signal towers, ammo drops, and SM-A suitcases.

signal collected(pickup_id: String, kind: String, reward: int)

var pickup_id: String = ""
var kind: String = "stash" # stash | tower | ammo | sma_case
var reward: int = 400
var _mesh: Node3D = null

func configure(pid: String, pkind: String, preward: int) -> void:
	pickup_id = pid
	kind = pkind
	reward = preward
	collision_layer = 0
	collision_mask = 2 | 4 # Detect both Protagonist (layer 4) and driven ArcadeVehicle (layer 2)
	monitoring = true
	var model := "prop_suitcase"
	match pkind:
		"tower": model = "prop_radio_tower"
		"stash": model = "prop_cash_pallet"
		"ammo": model = "prop_diamond_case"
		"sma_case": model = "prop_suitcase"
	_mesh = ModelLoader.instantiate_model(model)
	add_child(_mesh)
	if pkind != "tower":
		_mesh.scale = Vector3.ONE * 0.9
	var cs := CollisionShape3D.new()
	var ss := SphereShape3D.new()
	ss.radius = 4.2 if pkind == "tower" else 2.5
	cs.shape = ss
	add_child(cs)
	body_entered.connect(_on_body_entered)

func _process(delta: float) -> void:
	if _mesh != null and kind != "tower":
		_mesh.rotation.y += delta * 1.4

func _on_body_entered(body: Node3D) -> void:
	var valid := false
	if body is Protagonist and (body as Protagonist).is_active:
		valid = true
	elif body is ArcadeVehicle:
		var occ := (body as ArcadeVehicle).occupied_by
		if occ is Protagonist and (occ as Protagonist).is_active:
			valid = true
	if valid:
		collected.emit(pickup_id, kind, reward)
		queue_free()
