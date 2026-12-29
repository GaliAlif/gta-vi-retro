class_name ChunkBuilder
extends RefCounted

## Procedural biome chunk builder for Mini-Leonida (256x256 m chunks, MultiMesh props,
## cutaway open-roof interiors, bridges, runway, docks, containers, and stunt ramps).

static var _mat_cache: Dictionary = {}
static var _tex_cache: Dictionary = {}

static func _load_tex(name_key: String) -> Texture2D:
	if _tex_cache.has(name_key):
		return _tex_cache[name_key]
	var path := "res://assets/textures/%s.png" % name_key
	if ResourceLoader.exists(path):
		var t := load(path) as Texture2D
		if t != null:
			_tex_cache[name_key] = t
			return t
	return null

static func _make_mat(key: String, tex_name: String, emit_name: String = "", color: Color = Color.WHITE, uv_scale: Vector3 = Vector3.ONE, dnc: DayNightCycle = null) -> StandardMaterial3D:
	var cache_id := "%s_%s_%.1f_%.1f" % [key, emit_name, uv_scale.x, uv_scale.y]
	if _mat_cache.has(cache_id):
		return _mat_cache[cache_id]
	var mat := StandardMaterial3D.new()
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.albedo_color = color
	mat.uv1_scale = uv_scale
	mat.roughness = 0.85
	var t := _load_tex(tex_name)
	if t != null:
		mat.albedo_texture = t
	if emit_name != "":
		var et := _load_tex(emit_name)
		if et != null:
			mat.emission_enabled = true
			mat.emission_texture = et
			mat.emission_energy_multiplier = 0.2
			if dnc != null:
				dnc.register_neon_material(mat)
	_mat_cache[cache_id] = mat
	return mat

static func build_chunk(coord: Vector2i, dnc: DayNightCycle = null) -> Node3D:
	var root := Node3D.new()
	root.name = "Chunk_%d_%d" % [coord.x, coord.y]
	var origin := Vector3(coord.x * MiniLeonidaLayout.CHUNK_SIZE, 0.0, coord.y * MiniLeonidaLayout.CHUNK_SIZE)
	root.position = origin

	var biome := MiniLeonidaLayout.get_biome(coord)
	var cs := MiniLeonidaLayout.CHUNK_SIZE
	var half := cs * 0.5

	# Base ground/water plane
	if biome == MiniLeonidaLayout.Biome.OCEAN:
		_add_plane(root, Vector3(half, -0.35, half), Vector2(cs, cs), _make_mat("water", "ground_water", "", Color.WHITE, Vector3(12, 12, 1)), false)
		if MiniLeonidaLayout.is_bridge_chunk(coord):
			_build_bridge(root, coord, dnc)
	elif biome == MiniLeonidaLayout.Biome.EVERGLADES:
		_add_plane(root, Vector3(half, -0.10, half), Vector2(cs, cs), _make_mat("swamp", "ground_swamp", "", Color.WHITE, Vector3(12, 12, 1)), false)
		_build_swamp_chunk(root, coord)
	elif biome == MiniLeonidaLayout.Biome.PRISON_ISLAND:
		_add_plane(root, Vector3(half, -0.35, half), Vector2(cs, cs), _make_mat("water", "ground_water", "", Color.WHITE, Vector3(12, 12, 1)), false)
		# Flush at Y=0.0 (no blocking step wall!)
		_add_box(root, Vector3(half, -0.20, half), Vector3(156, 0.4, 156), _make_mat("sand_p", "ground_sand", "", Color(0.84, 0.80, 0.72), Vector3(8, 8, 1)), false)
		_build_prison_island(root, dnc)
	else:
		var gtex := "ground_sand" if biome in [MiniLeonidaLayout.Biome.VICE_BEACH, MiniLeonidaLayout.Biome.VICE_KEYS] else "ground_grass"
		_add_plane(root, Vector3(half, 0.0, half), Vector2(cs, cs), _make_mat(gtex, gtex, "", Color.WHITE, Vector3(16, 16, 1)), false)
		_build_roads(root, cs)
		match biome:
			MiniLeonidaLayout.Biome.VICE_BEACH:
				_build_vice_beach(root, coord, dnc)
			MiniLeonidaLayout.Biome.DOWNTOWN:
				_build_downtown(root, coord, dnc)
			MiniLeonidaLayout.Biome.LITTLE_HAVANA:
				_build_little_havana(root, coord, dnc)
			MiniLeonidaLayout.Biome.PORT_AIRSTRIP:
				_build_port_airstrip(root, coord, dnc)
			MiniLeonidaLayout.Biome.VICE_KEYS:
				_build_vice_keys(root, coord, dnc)

	# Pier structure on [4,2] — flush deck at Y=0.0 so cars/players roll smoothly onto the Pier
	if coord == Vector2i(4, 2):
		_add_box(root, Vector3(68, -0.18, half), Vector3(144, 0.4, 28), _make_mat("boardwalk", "ground_boardwalk", "", Color.WHITE, Vector3(10, 3, 1)), false)
		_add_sign(root, Vector3(110, 4.5, half - 14), Vector3(8, 4, 0.3), "sign_vice_club", dnc)

	# Ghost ship SS Meda Star on [4,3]
	if coord == Vector2i(4, 3):
		var ship := ModelLoader.instantiate_model("prop_ghost_ship")
		ship.name = "GhostShip"
		ship.position = Vector3(132.0, -0.2, 140.0)
		ship.rotation_degrees.y = -28.0
		root.add_child(ship)

	# Add stunt ramps belonging to this chunk
	for ramp in MiniLeonidaLayout.get_stunt_ramps():
		if ramp["chunk"] == coord:
			_add_ramp(root, ramp["pos"] - origin, float(ramp["yaw"]))

	# Add story billboards (MAX ZERO on Neon Club chunk [3,1])
	if coord == Vector2i(3, 1):
		var bb_tex := "billboard_max_reveal" if GameState.max_zero_revealed else "billboard_max_1"
		_add_sign(root, Vector3(82, 9.0, 90), Vector3(18, 9, 0.5), bb_tex, dnc)

	# M4 off-map vault room (Y = -20 m) under VCPD HQ / Downtown Core [1,0]
	if coord == Vector2i(1, 0):
		var vpos := Vector3(128.0, -20.0, 128.0)
		_add_box(root, vpos + Vector3(0, -0.5, 0), Vector3(36, 1.0, 36), _make_mat("vault_fl", "floor_gallery_marble"), true)
		for wall in [Vector3(0, 3, -18), Vector3(0, 3, 18), Vector3(-18, 3, 0), Vector3(18, 3, 0)]:
			var wsz := Vector3(36, 6, 1) if absf(wall.z) > 1 else Vector3(1, 6, 36)
			_add_box(root, vpos + wall, wsz, _make_mat("vault_w", "facade_prison"), true)
		var pallet := ModelLoader.instantiate_model("prop_cash_pallet")
		pallet.position = vpos + Vector3(0, 0.1, -6)
		root.add_child(pallet)
		var exit_mh := ModelLoader.instantiate_model("prop_manhole_tunnel")
		exit_mh.position = vpos + Vector3(0, 0.1, 10)
		root.add_child(exit_mh)
		_add_beacon(root, vpos + Vector3(0, 0.12, 10), Color(0.0, 0.96, 1.0))
		var paint := ModelLoader.instantiate_model("prop_painting_frame")
		paint.position = Vector3(160, 0.2, 158)
		root.add_child(paint)

	# Story props in Vice Beach, Everglades, and Vice Keys
	if coord == Vector2i(3, 2):
		var phone := ModelLoader.instantiate_model("prop_payphone")
		phone.position = Vector3(215, 0.0, 38)
		root.add_child(phone)
	elif coord == Vector2i(2, 3):
		var bag := ModelLoader.instantiate_model("prop_trash_bag")
		bag.position = Vector3(90, 0.0, 90)
		root.add_child(bag)
		_add_beacon(root, Vector3(90, 0.15, 90), Color(1.0, 0.62, 0.15))
	elif coord == Vector2i(4, 4):
		var dcase := ModelLoader.instantiate_model("prop_diamond_case")
		dcase.position = Vector3(141, 0.2, 108)
		root.add_child(dcase)
	elif coord == Vector2i(1, 1):
		var mh := ModelLoader.instantiate_model("prop_manhole_tunnel")
		mh.position = Vector3(92, 0.06, 97)
		root.add_child(mh)

	# Visible world ground beacons for interactive hubs inside this chunk
	for sh in MiniLeonidaLayout.get_safehouses():
		if sh["chunk"] == coord:
			_add_beacon(root, sh["pos"] - origin, Color(0.20, 1.0, 0.45))
	for biz in MiniLeonidaLayout.get_businesses():
		if biz["chunk"] == coord:
			_add_beacon(root, biz["pos"] - origin, Color(0.0, 0.94, 1.0))
	for sp in MiniLeonidaLayout.get_spray_shops():
		if sp["chunk"] == coord:
			_add_beacon(root, sp["pos"] - origin, Color(0.98, 0.92, 0.30))
	for am in MiniLeonidaLayout.get_ammu_shops():
		if am["chunk"] == coord:
			_add_beacon(root, am["pos"] - origin, Color(1.0, 0.28, 0.28))
	for st in MiniLeonidaLayout.get_robbable_stores():
		if st["chunk"] == coord:
			_add_beacon(root, st["pos"] - origin, Color(1.0, 0.56, 0.20))
	for sj in MiniLeonidaLayout.get_side_jobs():
		if sj["chunk"] == coord:
			_add_beacon(root, sj["pos"] - origin, Color(0.66, 0.34, 1.0))

	return root

static func _build_roads(root: Node3D, cs: float) -> void:
	var rmat := _make_mat("asphalt", "road_asphalt", "", Color.WHITE, Vector3(1, 14, 1))
	var rmat_x := _make_mat("asphalt_x", "road_asphalt", "", Color.WHITE, Vector3(1, 14, 1))
	# Cross arterial streets centered in chunk
	_add_plane(root, Vector3(cs * 0.5, 0.03, cs * 0.5), Vector2(14.0, cs), rmat, false)
	var p := _add_plane(root, Vector3(cs * 0.5, 0.035, cs * 0.5), Vector2(14.0, cs), rmat_x, false)
	p.rotation_degrees.y = 90.0
	# Sidewalk collar
	_add_plane(root, Vector3(cs * 0.5, 0.02, cs * 0.5), Vector2(20.0, cs), _make_mat("sw", "sidewalk_tile", "", Color.WHITE, Vector3(2, 22, 1)), false)

static func _build_bridge(root: Node3D, coord: Vector2i, dnc: DayNightCycle) -> void:
	# Flush bridge deck (top at Y=+0.04, collide=false) with solid side guardrails so vehicles cross seamlessly
	var bmat := _make_mat("bridge", "road_bridge", "", Color.WHITE, Vector3(1, 14, 1))
	var bmat_ew := _make_mat("bridge_ew", "road_bridge", "", Color.WHITE, Vector3(14, 1, 1))
	var cs := MiniLeonidaLayout.CHUNK_SIZE
	if coord == Vector2i(3, 3):
		_add_box(root, Vector3(cs * 0.5, -0.21, cs * 0.5), Vector3(18.0, 0.5, cs + 4.0), bmat, false)
		_add_box(root, Vector3(cs * 0.5 - 9.6, 0.65, cs * 0.5), Vector3(0.8, 1.3, cs), _make_mat("rail", "sidewalk_tile"), true)
		_add_box(root, Vector3(cs * 0.5 + 9.6, 0.65, cs * 0.5), Vector3(0.8, 1.3, cs), _make_mat("rail", "sidewalk_tile"), true)
		_add_neon_strip(root, Vector3(cs * 0.5 - 9.6, 1.45, cs * 0.5), Vector3(0.5, 0.3, 18.0), Color(0.0, 0.95, 1.0), dnc)
		_add_neon_strip(root, Vector3(cs * 0.5 + 9.6, 1.45, cs * 0.5), Vector3(0.5, 0.3, 18.0), Color(1.0, 0.22, 0.68), dnc)
	else:
		_add_box(root, Vector3(cs * 0.5, -0.21, cs * 0.5), Vector3(cs + 4.0, 0.5, 18.0), bmat_ew, false)
		_add_box(root, Vector3(cs * 0.5, 0.65, cs * 0.5 - 9.6), Vector3(cs, 1.3, 0.8), _make_mat("rail", "sidewalk_tile"), true)
		_add_box(root, Vector3(cs * 0.5, 0.65, cs * 0.5 + 9.6), Vector3(cs, 1.3, 0.8), _make_mat("rail", "sidewalk_tile"), true)
		_add_neon_strip(root, Vector3(cs * 0.5, 1.45, cs * 0.5 - 9.6), Vector3(18.0, 0.3, 0.5), Color(0.0, 0.95, 1.0), dnc)
		_add_neon_strip(root, Vector3(cs * 0.5, 1.45, cs * 0.5 + 9.6), Vector3(18.0, 0.3, 0.5), Color(1.0, 0.22, 0.68), dnc)

static func _build_vice_beach(root: Node3D, coord: Vector2i, dnc: DayNightCycle) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3100 + coord.x * 13 + coord.y * 7
	var facades := [["coral", "facade_coral", "facade_coral_emit"], ["aqua", "facade_aqua", "facade_aqua_emit"], ["cream", "facade_cream", "facade_cream_emit"]]
	var slots := [Vector3(58, 0, 58), Vector3(198, 0, 58), Vector3(58, 0, 198), Vector3(198, 0, 198)]
	for i in range(slots.size()):
		var f = facades[(i + coord.y) % facades.size()]
		var h := rng.randf_range(9.0, 16.0)
		_add_box(root, slots[i] + Vector3(0, h * 0.5, 0), Vector3(36, h, 36), _make_mat(f[0], f[1], f[2], Color.WHITE, Vector3(2, 2, 1), dnc), true)
		_add_neon_strip(root, slots[i] + Vector3(0, h + 0.4, 18.2), Vector3(26, 0.8, 0.6), Color(1.0, 0.18, 0.65) if i % 2 == 0 else Color(0.0, 0.95, 1.0), dnc)
	# Boardwalk strip along East edge
	_add_box(root, Vector3(244, 0.12, 128), Vector3(24, 0.3, 256), _make_mat("bw", "ground_boardwalk", "", Color.WHITE, Vector3(3, 18, 1)), false)
	if coord == Vector2i(3, 0):
		_add_sign(root, Vector3(88, 6.0, 88), Vector3(10, 5, 0.4), "sign_motel", dnc)
		_add_sign(root, Vector3(160, 6.0, 114), Vector3(10, 5, 0.4), "sign_pawn", dnc)
	elif coord == Vector2i(3, 1):
		_add_sign(root, Vector3(82, 5.5, 114), Vector3(10, 5, 0.4), "sign_vice_club", dnc)
		_add_sign(root, Vector3(174, 5.5, 82), Vector3(9, 4.5, 0.4), "sign_ammu", dnc)
	elif coord == Vector2i(3, 2):
		_add_sign(root, Vector3(114, 5.0, 114), Vector3(10, 5, 0.4), "sign_diner", dnc)
		_add_plane(root, Vector3(118, 0.06, 118), Vector2(22, 22), _make_mat("diner_fl", "floor_diner", "", Color.WHITE, Vector3(5, 5, 1)), false)
		_add_sign(root, Vector3(76, 5.0, 174), Vector3(10, 5, 0.4), "sign_spray", dnc)
	_scatter_trees_multimesh(root, 18, rng, Color(0.17, 0.64, 0.35), 7.0)

static func _build_downtown(root: Node3D, coord: Vector2i, dnc: DayNightCycle) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1100 + coord.x * 17 + coord.y * 23
	var slots := [Vector3(56, 0, 56), Vector3(200, 0, 56), Vector3(56, 0, 200), Vector3(200, 0, 200)]
	for i in range(slots.size()):
		var dark := (i + coord.x) % 2 == 0
		var mat := _make_mat("dt_d" if dark else "dt_g", "facade_downtown_dark" if dark else "facade_downtown_glass", "facade_downtown_dark_emit" if dark else "facade_downtown_glass_emit", Color.WHITE, Vector3(2, 3, 1), dnc)
		var h := rng.randf_range(20.0, 34.0)
		_add_box(root, slots[i] + Vector3(0, h * 0.5, 0), Vector3(40, h, 40), mat, true)
		_add_neon_strip(root, slots[i] + Vector3(0, h + 0.5, 20.2), Vector3(32, 0.9, 0.6), Color(0.0, 0.95, 1.0) if dark else Color(1.0, 0.25, 0.72), dnc)
	if coord == Vector2i(1, 0):
		_add_sign(root, Vector3(114, 7.0, 88), Vector3(12, 6, 0.4), "sign_vcpd", dnc)
		_add_plane(root, Vector3(160, 0.06, 160), Vector2(28, 28), _make_mat("marble", "floor_gallery_marble", "", Color.WHITE, Vector3(6, 6, 1)), false)
	elif coord == Vector2i(1, 1):
		_add_sign(root, Vector3(92, 6.0, 96), Vector3(11, 5, 0.4), "sign_turf", dnc)
		var twr := ModelLoader.instantiate_model("prop_radio_tower")
		twr.position = Vector3(196, 0.0, 60)
		root.add_child(twr)
	_scatter_trees_multimesh(root, 8, rng, Color(0.16, 0.52, 0.34), 6.0)

static func _build_little_havana(root: Node3D, coord: Vector2i, dnc: DayNightCycle) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2100 + coord.y * 19
	var slots := [Vector3(56, 0, 56), Vector3(198, 0, 56), Vector3(56, 0, 198), Vector3(198, 0, 198)]
	for i in range(slots.size()):
		var warm := i % 2 == 0
		var mat := _make_mat("lh_t" if warm else "lh_l", "facade_havana_terracotta" if warm else "facade_havana_lime", "facade_havana_terracotta_emit" if warm else "facade_havana_lime_emit", Color.WHITE, Vector3(2, 2, 1), dnc)
		var h := rng.randf_range(7.0, 11.0)
		_add_box(root, slots[i] + Vector3(0, h * 0.5, 0), Vector3(36, h, 36), mat, true)
	if coord == Vector2i(0, 2):
		_add_sign(root, Vector3(174, 5.0, 102), Vector3(10, 5, 0.4), "sign_spray", dnc)
	_scatter_trees_multimesh(root, 14, rng, Color(0.24, 0.62, 0.28), 6.5)

static func _build_port_airstrip(root: Node3D, coord: Vector2i, dnc: DayNightCycle) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4100 + coord.y * 31
	if coord == Vector2i(0, 3):
		# Airstrip Runway + Hangar
		_add_plane(root, Vector3(128, 0.05, 114), Vector2(220, 28), _make_mat("runway", "ground_runway", "", Color.WHITE, Vector3(1, 10, 1)), false).rotation_degrees.y = 90.0
		_add_box(root, Vector3(128, 6.0, 62), Vector3(44, 12, 26), _make_mat("ind", "facade_industrial", "facade_industrial_emit", Color.WHITE, Vector3(2, 1, 1), dnc), true)
	else:
		# Shipping containers maze
		var ccolors := ["container_rust", "container_blue", "container_teal"]
		for i in range(6):
			var pos := Vector3(42 + (i % 3) * 52, 2.2, 54 + (i / 3) * 86)
			_add_box(root, pos, Vector3(18, 4.4, 7.0), _make_mat(ccolors[i % 3], ccolors[i % 3]), true)
	_scatter_trees_multimesh(root, 5, rng, Color(0.28, 0.42, 0.24), 5.0)

static func _build_swamp_chunk(root: Node3D, coord: Vector2i) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5100 + coord.x * 11 + coord.y * 17
	# Cross wooden boardwalk trails (N-S and E-W) flush at Y=0.0
	_add_box(root, Vector3(128, -0.18, 128), Vector3(12, 0.4, 256), _make_mat("bw_s", "ground_boardwalk", "", Color.WHITE, Vector3(2, 20, 1)), false)
	_add_box(root, Vector3(128, -0.17, 128), Vector3(256, 0.4, 12), _make_mat("bw_s2", "ground_boardwalk", "", Color.WHITE, Vector3(20, 2, 1)), false)
	if coord == Vector2i(1, 3):
		_add_box(root, Vector3(72, 3.0, 72), Vector3(16, 6, 14), _make_mat("cabin", "facade_industrial"), true)
	_scatter_trees_multimesh(root, 32, rng, Color(0.18, 0.34, 0.20), 9.0)

static func _build_vice_keys(root: Node3D, coord: Vector2i, dnc: DayNightCycle) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 6100 + coord.x * 7
	var mat := _make_mat("keys", "facade_keys_white", "facade_keys_white_emit", Color.WHITE, Vector3(2, 1, 1), dnc)
	if coord == Vector2i(3, 4):
		_add_box(root, Vector3(84, 5.0, 84), Vector3(24, 10, 24), mat, true)
		_add_box(root, Vector3(178, 12.0, 178), Vector3(8, 24, 8), mat, true) # Lighthouse tower
		_add_neon_strip(root, Vector3(178, 24.5, 178), Vector3(6, 1.5, 6), Color(1.0, 0.96, 0.55), dnc)
	else:
		# Vice Keys Mansion (M5 open-roof cutaway court with south entrance)
		_add_plane(root, Vector3(140, 0.06, 108), Vector2(40, 30), _make_mat("marble_k", "floor_gallery_marble", "", Color.WHITE, Vector3(6, 5, 1)), false)
		_add_box(root, Vector3(140, 3.5, 92), Vector3(44, 7, 2), mat, true)   # North wall
		_add_box(root, Vector3(119, 3.5, 108), Vector3(2, 7, 34), mat, true)  # West wall
		_add_box(root, Vector3(161, 3.5, 108), Vector3(2, 7, 34), mat, true)  # East wall
		_add_box(root, Vector3(127, 3.5, 124), Vector3(14, 7, 2), mat, true)  # South-left wall (door gap at center)
		_add_box(root, Vector3(153, 3.5, 124), Vector3(14, 7, 2), mat, true)  # South-right wall
		_add_box(root, Vector3(166, -0.18, 178), Vector3(24, 0.4, 42), _make_mat("dock_k", "ground_boardwalk"), false)
	_scatter_trees_multimesh(root, 20, rng, Color(0.20, 0.68, 0.38), 7.5)

static func _build_prison_island(root: Node3D, dnc: DayNightCycle) -> void:
	var pmat := _make_mat("prison", "facade_prison", "facade_prison_emit", Color.WHITE, Vector3(3, 2, 1), dnc)
	_add_box(root, Vector3(128, 5.5, 128), Vector3(68, 11, 48), pmat, true)
	for wx in [78, 178]:
		for wz in [78, 178]:
			_add_box(root, Vector3(wx, 8.0, wz), Vector3(7, 16, 7), pmat, true)
			_add_neon_strip(root, Vector3(wx, 16.4, wz), Vector3(5, 0.6, 5), Color(1.0, 0.55, 0.18), dnc)
	# South jetty flush at Y=0.0 for speedboat landing
	_add_box(root, Vector3(84, -0.18, 160), Vector3(14, 0.4, 42), _make_mat("jetty", "ground_boardwalk"), false)

static func _scatter_trees_multimesh(root: Node3D, count: int, rng: RandomNumberGenerator, leaf_color: Color, height: float) -> void:
	var mm_trunk := MultiMesh.new()
	mm_trunk.transform_format = MultiMesh.TRANSFORM_3D
	mm_trunk.instance_count = count
	var trunk_mesh := CylinderMesh.new()
	trunk_mesh.top_radius = 0.28
	trunk_mesh.bottom_radius = 0.42
	trunk_mesh.height = height
	trunk_mesh.radial_segments = 6
	var tmat := StandardMaterial3D.new()
	tmat.albedo_color = Color(0.42, 0.28, 0.16)
	trunk_mesh.material = tmat
	mm_trunk.mesh = trunk_mesh

	var mm_canopy := MultiMesh.new()
	mm_canopy.transform_format = MultiMesh.TRANSFORM_3D
	mm_canopy.instance_count = count
	var canopy_mesh := SphereMesh.new()
	canopy_mesh.radius = 2.6
	canopy_mesh.height = 2.4
	canopy_mesh.radial_segments = 7
	canopy_mesh.rings = 4
	var cmat := StandardMaterial3D.new()
	cmat.albedo_color = leaf_color
	canopy_mesh.material = cmat
	mm_canopy.mesh = canopy_mesh

	for i in range(count):
		var px := rng.randf_range(16.0, 240.0)
		var pz := rng.randf_range(16.0, 240.0)
		# Keep road center clear
		if absf(px - 128.0) < 16.0 or absf(pz - 128.0) < 16.0:
			px = 26.0 + fmod(px, 80.0)
		var s := rng.randf_range(0.75, 1.35)
		mm_trunk.set_instance_transform(i, Transform3D(Basis().scaled(Vector3(s, s, s)), Vector3(px, height * s * 0.5, pz)))
		mm_canopy.set_instance_transform(i, Transform3D(Basis().scaled(Vector3(s, s, s)), Vector3(px, height * s + 0.5, pz)))

	var mmi_t := MultiMeshInstance3D.new()
	mmi_t.multimesh = mm_trunk
	root.add_child(mmi_t)
	var mmi_c := MultiMeshInstance3D.new()
	mmi_c.multimesh = mm_canopy
	root.add_child(mmi_c)

static func _add_ramp(root: Node3D, pos: Vector3, yaw_deg: float) -> void:
	var r := Node3D.new()
	r.name = "StuntRamp"
	r.position = pos
	r.rotation_degrees.y = yaw_deg
	# Visual-only ramp (collide=false) so cars launch cleanly via ArcadeVehicle stunt trigger
	var body := _add_box(r, Vector3(0, 0.55, 0), Vector3(6.5, 1.1, 9.0), _make_mat("ramp", "awning_coral"), false)
	body.rotation_degrees.x = -16.0
	root.add_child(r)

static func _add_plane(root: Node3D, pos: Vector3, size: Vector2, mat: Material, collide: bool) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = size
	mi.mesh = pm
	mi.material_override = mat
	mi.position = pos
	root.add_child(mi)
	if collide:
		var sb := StaticBody3D.new()
		sb.position = pos
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(size.x, 0.2, size.y)
		cs.shape = bs
		sb.add_child(cs)
		root.add_child(sb)
	return mi

static func _add_box(root: Node3D, pos: Vector3, size: Vector3, mat: Material, collide: bool) -> Node3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	root.add_child(mi)
	if collide:
		var sb := StaticBody3D.new()
		sb.position = pos
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = size
		cs.shape = bs
		sb.add_child(cs)
		root.add_child(sb)
	return mi

static func _add_sign(root: Node3D, pos: Vector3, size: Vector3, tex_name: String, dnc: DayNightCycle) -> void:
	var mat := _make_mat("sign_%s" % tex_name, tex_name, tex_name, Color.WHITE, Vector3.ONE, dnc)
	_add_box(root, pos, size, mat, false)

static func _add_neon_strip(root: Node3D, pos: Vector3, size: Vector3, col: Color, dnc: DayNightCycle) -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 1.4
	if dnc != null:
		dnc.register_neon_material(mat)
	_add_box(root, pos, size, mat, false)

static func _add_beacon(root: Node3D, local_pos: Vector3, col: Color) -> void:
	var mi := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 2.6
	tm.outer_radius = 3.2
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = col
	tm.material = mat
	mi.mesh = tm
	mi.position = Vector3(local_pos.x, local_pos.y + 0.14, local_pos.z)
	root.add_child(mi)
