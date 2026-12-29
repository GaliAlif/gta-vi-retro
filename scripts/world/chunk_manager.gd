class_name ChunkManager
extends Node3D

## Streams a 3x3 window of 256x256 m chunks around the focus point with 1-chunk hysteresis.

var active_chunks: Dictionary = {} # Vector2i -> Node3D
var center_chunk := Vector2i(-99, -99)
var day_night: DayNightCycle = null
var _focus_node: Node3D = null
var _ocean_base: MeshInstance3D = null

func setup(focus: Node3D, dnc: DayNightCycle) -> void:
	_focus_node = focus
	day_night = dnc
	# Wide ocean backdrop below all chunks so borders never reveal void
	_ocean_base = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(3600.0, 3600.0)
	_ocean_base.mesh = pm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.06, 0.36, 0.52)
	m.roughness = 0.7
	_ocean_base.material_override = m
	_ocean_base.position = Vector3(MiniLeonidaLayout.WORLD_SIZE * 0.5, -0.7, MiniLeonidaLayout.WORLD_SIZE * 0.5)
	add_child(_ocean_base)
	if _focus_node != null:
		update_streaming(_focus_node.global_position, true)

func _process(_delta: float) -> void:
	if _focus_node != null:
		update_streaming(_focus_node.global_position, false)

func update_streaming(world_pos: Vector3, force: bool = false) -> void:
	var cc := MiniLeonidaLayout.world_to_chunk(world_pos)
	if not force and cc == center_chunk:
		return
	center_chunk = cc
	var needed: Dictionary = {}
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			var c := Vector2i(cc.x + dx, cc.y + dz)
			if c.x >= 0 and c.x < MiniLeonidaLayout.GRID_CHUNKS and c.y >= 0 and c.y < MiniLeonidaLayout.GRID_CHUNKS:
				needed[c] = true
				if not active_chunks.has(c):
					var node := ChunkBuilder.build_chunk(c, day_night)
					add_child(node)
					active_chunks[c] = node
	# 1-chunk hysteresis unload (>2 Chebyshev distance)
	var to_unload: Array[Vector2i] = []
	for c in active_chunks.keys():
		if maxi(absi(c.x - cc.x), absi(c.y - cc.y)) > 2:
			to_unload.append(c)
	for c in to_unload:
		var node: Node3D = active_chunks[c]
		if is_instance_valid(node):
			node.queue_free()
		active_chunks.erase(c)
