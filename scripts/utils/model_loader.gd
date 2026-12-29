class_name ModelLoader
extends RefCounted

## Loads Sculta-exported multi-part GLB meshes with runtime flat-color tinting & safe fallbacks.

static var _scene_cache: Dictionary = {}

static func instantiate_model(model_name: String, tint_body: Color = Color.TRANSPARENT) -> Node3D:
	var path := "res://assets/models/%s.glb" % model_name
	var node: Node3D = null
	if ResourceLoader.exists(path):
		var res = _scene_cache.get(path)
		if res == null:
			res = load(path)
			if res != null:
				_scene_cache[path] = res
		if res is PackedScene:
			node = (res as PackedScene).instantiate() as Node3D
	if node == null:
		# Safe fallback box so headless or missing model never crashes
		node = Node3D.new()
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(1.8, 1.2, 3.6) if model_name.begins_with("veh_") else Vector3(0.7, 1.7, 0.5)
		mi.mesh = bm
		mi.position.y = bm.size.y * 0.5
		node.add_child(mi)
	if tint_body != Color.TRANSPARENT:
		tint_named_mesh(node, ["body", "torso"], tint_body)
	return node

static func tint_named_mesh(root: Node, target_names: Array, col: Color) -> void:
	for child in root.get_children():
		if child is MeshInstance3D:
			var nm := child.name.to_lower()
			var matched := false
			for t in target_names:
				if t in nm:
					matched = true
					break
			var mat := StandardMaterial3D.new()
			mat.albedo_color = col
			mat.roughness = 0.45
			if matched:
				child.material_override = mat
			elif child.mesh != null:
				for surf in range(child.mesh.get_surface_count()):
					var sm = child.mesh.surface_get_material(surf)
					if sm != null:
						var sname: String = str(sm.resource_name).to_lower()
						for t in target_names:
							if t in sname:
								child.set_surface_override_material(surf, mat)
								break
		tint_named_mesh(child, target_names, col)
