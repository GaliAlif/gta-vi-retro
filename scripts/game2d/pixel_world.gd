class_name PixelWorld
extends Node2D

## Authentic GTA 1 / GTA 2 top-down 2D pixel world with fake-3D perspective-extruded
## stacked buildings, neon signage, night lighting cones, palms, roads, bridges, and M4 vault.

const PPM := 8.0 # 8 pixels per meter -> 256 m chunk = 2048 px, car = ~38x20 px
const PARALLAX_K := 0.0026 # GTA 2 extruded roof projection factor

var buildings: Array[Dictionary] = [] # {rect: Rect2 (world m), h: float, color, roof, emit, chunk}
var palms: Array[Dictionary] = [] # {pos: Vector2 (m), chunk}
var signs: Array[Dictionary] = [] # {pos: Vector2 (m), text: String, col: Color, chunk}
var cam_center_px: Vector2 = Vector2.ZERO
var _tex: Dictionary = {}
var _palm_tex: Texture2D
var _ship_tex: Texture2D
var _prop_tex: Dictionary = {}
var _font: Font
var in_vault_mode: bool = false

func _ready() -> void:
	z_index = 0
	for k in [
		"road_asphalt", "road_bridge", "sidewalk_tile", "ground_sand", "ground_grass",
		"ground_water", "ground_swamp", "ground_runway", "ground_boardwalk",
		"floor_diner", "floor_gallery_marble", "billboard_max_1", "billboard_max_reveal",
		"container_rust", "container_blue", "container_teal",
	]:
		var p := "res://assets/textures/%s.png" % k
		if ResourceLoader.exists(p):
			_tex[k] = load(p) as Texture2D
	for pk in ["cash_bag", "suitcase", "diamond_case", "painting_frame", "trash_bag", "tower", "stash", "cone"]:
		var pp := "res://assets/sprites/prop_%s.png" % pk
		if ResourceLoader.exists(pp):
			_prop_tex[pk] = load(pp) as Texture2D
	_palm_tex = load("res://assets/sprites/prop_palm.png") as Texture2D if ResourceLoader.exists("res://assets/sprites/prop_palm.png") else null
	_ship_tex = load("res://assets/sprites/prop_ghost_ship.png") as Texture2D if ResourceLoader.exists("res://assets/sprites/prop_ghost_ship.png") else null
	_font = load("res://assets/fonts/retro_pixel.fnt") as Font if ResourceLoader.exists("res://assets/fonts/retro_pixel.fnt") else null
	_build_city_data()

func _build_city_data() -> void:
	buildings.clear()
	palms.clear()
	signs.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = 4625

	for row in range(MiniLeonidaLayout.GRID_CHUNKS):
		for col in range(MiniLeonidaLayout.GRID_CHUNKS):
			var cc := Vector2i(col, row)
			var biome := MiniLeonidaLayout.get_biome(cc)
			var ox := col * MiniLeonidaLayout.CHUNK_SIZE
			var oz := row * MiniLeonidaLayout.CHUNK_SIZE

			if biome in [MiniLeonidaLayout.Biome.VICE_BEACH, MiniLeonidaLayout.Biome.DOWNTOWN, MiniLeonidaLayout.Biome.LITTLE_HAVANA]:
				var slots := [Vector2(40, 40), Vector2(180, 40), Vector2(40, 180), Vector2(180, 180)]
				for i in range(slots.size()):
					var sz := Vector2(36, 36) if biome != MiniLeonidaLayout.Biome.DOWNTOWN else Vector2(40, 40)
					var bp: Vector2 = Vector2(ox, oz) + slots[i] - sz * 0.5
					var h := 52.0
					var wall := Color(1.0, 0.48, 0.64)
					var roof := Color(0.95, 0.88, 0.78)
					var emit := Color(0.0, 0.96, 1.0)
					if biome == MiniLeonidaLayout.Biome.VICE_BEACH:
						var p := (i + row) % 3
						wall = [Color(1.0, 0.48, 0.64), Color(0.18, 0.88, 0.84), Color(0.95, 0.88, 0.72)][p]
						emit = [Color(1.0, 0.22, 0.70), Color(0.0, 0.96, 1.0), Color(1.0, 0.88, 0.42)][p]
						h = rng.randf_range(44.0, 74.0)
					elif biome == MiniLeonidaLayout.Biome.DOWNTOWN:
						wall = Color(0.16, 0.24, 0.42) if i % 2 == 0 else Color(0.22, 0.16, 0.34)
						roof = Color(0.28, 0.32, 0.44)
						emit = Color(0.0, 0.94, 1.0) if i % 2 == 0 else Color(1.0, 0.26, 0.72)
						h = rng.randf_range(84.0, 132.0)
					else:
						wall = Color(0.86, 0.44, 0.28) if i % 2 == 0 else Color(0.52, 0.78, 0.40)
						roof = Color(0.68, 0.36, 0.24)
						emit = Color(1.0, 0.78, 0.36)
						h = rng.randf_range(34.0, 56.0)
					buildings.append({"rect": Rect2(bp, sz), "h": h, "color": wall, "roof": roof, "emit": emit, "chunk": cc})
			elif biome == MiniLeonidaLayout.Biome.PORT_AIRSTRIP:
				if cc == Vector2i(0, 3):
					buildings.append({"rect": Rect2(Vector2(ox + 106, oz + 49), Vector2(44, 26)), "h": 46.0, "color": Color(0.38, 0.36, 0.34), "roof": Color(0.52, 0.40, 0.30), "emit": Color(1.0, 0.65, 0.22), "chunk": cc})
				else:
					for i in range(6):
						var cx := ox + 36 + (i % 3) * 52
						var cz := oz + 48 + (i / 3) * 86
						var ccol: Color = [Color(0.66, 0.30, 0.18), Color(0.16, 0.38, 0.56), Color(0.14, 0.48, 0.44)][i % 3]
						buildings.append({"rect": Rect2(Vector2(cx, cz), Vector2(18, 8)), "h": 20.0, "color": ccol, "roof": ccol.lightened(0.18), "emit": Color(1.0, 0.85, 0.4), "chunk": cc})
			elif biome == MiniLeonidaLayout.Biome.VICE_KEYS:
				if cc == Vector2i(3, 4):
					buildings.append({"rect": Rect2(Vector2(ox + 72, oz + 72), Vector2(24, 24)), "h": 42.0, "color": Color(0.95, 0.92, 0.84), "roof": Color(0.20, 0.78, 0.72), "emit": Color(0.3, 1.0, 0.9), "chunk": cc})
					buildings.append({"rect": Rect2(Vector2(ox + 174, oz + 174), Vector2(10, 10)), "h": 92.0, "color": Color(0.96, 0.94, 0.88), "roof": Color(1.0, 0.92, 0.45), "emit": Color(1.0, 0.95, 0.45), "chunk": cc})
			elif biome == MiniLeonidaLayout.Biome.PRISON_ISLAND:
				buildings.append({"rect": Rect2(Vector2(ox + 94, oz + 104), Vector2(68, 48)), "h": 54.0, "color": Color(0.42, 0.44, 0.48), "roof": Color(0.28, 0.30, 0.34), "emit": Color(1.0, 0.55, 0.18), "chunk": cc})

			# Palms / trees away from center roads
			var tree_n := 14 if biome in [MiniLeonidaLayout.Biome.VICE_BEACH, MiniLeonidaLayout.Biome.VICE_KEYS, MiniLeonidaLayout.Biome.EVERGLADES] else (6 if biome != MiniLeonidaLayout.Biome.OCEAN else 0)
			for _t in range(tree_n):
				var px := ox + rng.randf_range(16.0, 240.0)
				var pz := oz + rng.randf_range(16.0, 240.0)
				if absf(fmod(px, 256.0) - 128.0) < 20.0 or absf(fmod(pz, 256.0) - 128.0) < 20.0:
					continue
				if _point_in_any_building(Vector2(px, pz)):
					continue
				palms.append({"pos": Vector2(px, pz), "chunk": cc})

	# Neon rooftop signs
	signs = [
		{"pos": Vector2(3.35 * 256, 0.30 * 256), "text": "STARLITE MOTEL", "col": Color(1.0, 0.30, 0.72)},
		{"pos": Vector2(3.62 * 256, 0.42 * 256), "text": "PAWN & GAS", "col": Color(1.0, 0.65, 0.22)},
		{"pos": Vector2(3.32 * 256, 1.44 * 256), "text": "NEON CLUB", "col": Color(0.0, 0.96, 1.0)},
		{"pos": Vector2(3.46 * 256, 2.40 * 256), "text": "OCEAN DINER", "col": Color(1.0, 0.48, 0.68)},
		{"pos": Vector2(1.45 * 256, 0.32 * 256), "text": "VCPD HQ", "col": Color(0.32, 0.68, 1.0)},
		{"pos": Vector2(1.36 * 256, 1.35 * 256), "text": "SYNTH TURF", "col": Color(0.35, 1.0, 0.62)},
		{"pos": Vector2(0.50 * 256, 3.30 * 256), "text": "AIRSTRIP", "col": Color(1.0, 0.92, 0.35)},
	]

func _point_in_any_building(p: Vector2) -> bool:
	for b in buildings:
		if (b["rect"] as Rect2).grow(4.0).has_point(p):
			return true
	return false

func resolve_circle_building_collision(pos_m: Vector2, radius_m: float) -> Vector2:
	if in_vault_mode:
		var vc := Vector2(1.5 * 256.0, 0.5 * 256.0)
		return Vector2(clampf(pos_m.x, vc.x - 16.0, vc.x + 16.0), clampf(pos_m.y, vc.y - 16.0, vc.y + 16.0))
	var out := pos_m
	for b in buildings:
		var r: Rect2 = b["rect"]
		if absf(r.get_center().x - out.x) > 80.0 or absf(r.get_center().y - out.y) > 80.0:
			continue
		var cx := clampf(out.x, r.position.x, r.end.x)
		var cy := clampf(out.y, r.position.y, r.end.y)
		var diff := out - Vector2(cx, cy)
		var d := diff.length()
		if d < radius_m:
			if d > 0.001:
				out += diff.normalized() * (radius_m - d)
			else:
				out.y = r.end.y + radius_m
	return out

func draw_ground_layer(canvas: CanvasItem, cam_px: Vector2, view_half_px: Vector2) -> void:
	if in_vault_mode:
		var vc := Vector2(1.5 * 256.0, 0.5 * 256.0) * PPM
		canvas.draw_rect(Rect2(vc - Vector2(360, 260), Vector2(720, 520)), Color(0.05, 0.06, 0.10), true)
		var room := Rect2(vc - Vector2(144, 144), Vector2(288, 288))
		if _tex.has("floor_gallery_marble"):
			canvas.draw_texture_rect(_tex["floor_gallery_marble"], room, true)
		else:
			canvas.draw_rect(room, Color(0.28, 0.30, 0.34), true)
		canvas.draw_rect(room, Color(0.0, 0.96, 1.0), false, 3.0)
		# M4 vault cash pallet & glowing exit manhole
		var pallet := Rect2(vc + Vector2(-26, -72), Vector2(52, 28))
		canvas.draw_rect(pallet, Color(0.46, 0.30, 0.16), true)
		canvas.draw_rect(pallet, Color(0.18, 0.10, 0.05), false, 2.0)
		if _prop_tex.has("cash_bag"):
			for ox in [-22.0, -6.0, 10.0]:
				canvas.draw_texture(_prop_tex["cash_bag"], vc + Vector2(ox, -68))
		if _font != null:
			canvas.draw_string(_font, vc + Vector2(-28, -76), "CASH PALLET", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(0.38, 1.0, 0.56))
		canvas.draw_circle(vc + Vector2(0, 80), 14.0, Color(0.0, 0.96, 1.0, 0.35))
		canvas.draw_arc(vc + Vector2(0, 80), 12.0, 0, TAU, 16, Color(0.0, 0.96, 1.0), 2.0)
		if _font != null:
			canvas.draw_string(_font, vc + Vector2(-24, 102), "[E] EXIT", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(0.0, 0.96, 1.0))
		return

	var vis := Rect2(cam_px - view_half_px - Vector2(128, 128), (view_half_px + Vector2(128, 128)) * 2.0)
	var cs_px := MiniLeonidaLayout.CHUNK_SIZE * PPM

	# Visible chunks only
	var c0x := maxi(0, int(floor(vis.position.x / cs_px)) - 1)
	var c1x := mini(MiniLeonidaLayout.GRID_CHUNKS - 1, int(floor(vis.end.x / cs_px)) + 1)
	var c0y := maxi(0, int(floor(vis.position.y / cs_px)) - 1)
	var c1y := mini(MiniLeonidaLayout.GRID_CHUNKS - 1, int(floor(vis.end.y / cs_px)) + 1)

	# Ocean backdrop
	canvas.draw_rect(vis, Color(0.07, 0.44, 0.58), true)

	for ry in range(c0y, c1y + 1):
		for cx in range(c0x, c1x + 1):
			var cc := Vector2i(cx, ry)
			var biome := MiniLeonidaLayout.get_biome(cc)
			var crect := Rect2(Vector2(cx * cs_px, ry * cs_px), Vector2(cs_px, cs_px))
			var mid := crect.get_center()

			if biome == MiniLeonidaLayout.Biome.OCEAN:
				if _tex.has("ground_water"):
					canvas.draw_texture_rect(_tex["ground_water"], crect, true)
				if MiniLeonidaLayout.is_bridge_chunk(cc):
					var br := Rect2(mid.x - 72, crect.position.y, 144, cs_px) if cc == Vector2i(3, 3) else Rect2(crect.position.x, mid.y - 72, cs_px, 144)
					if _tex.has("road_bridge"):
						canvas.draw_texture_rect(_tex["road_bridge"], br, true)
					else:
						canvas.draw_rect(br, Color(0.36, 0.39, 0.44), true)
					# Bridge guardrails
					canvas.draw_rect(br, Color(0.84, 0.86, 0.88), false, 4.0)
			elif biome == MiniLeonidaLayout.Biome.EVERGLADES:
				if _tex.has("ground_swamp"):
					canvas.draw_texture_rect(_tex["ground_swamp"], crect, true)
				var bw1 := Rect2(mid.x - 48, crect.position.y, 96, cs_px)
				var bw2 := Rect2(crect.position.x, mid.y - 48, cs_px, 96)
				if _tex.has("ground_boardwalk"):
					canvas.draw_texture_rect(_tex["ground_boardwalk"], bw1, true)
					canvas.draw_texture_rect(_tex["ground_boardwalk"], bw2, true)
			elif biome == MiniLeonidaLayout.Biome.PRISON_ISLAND:
				if _tex.has("ground_water"):
					canvas.draw_texture_rect(_tex["ground_water"], crect, true)
				var isl := Rect2(mid - Vector2(78, 78) * PPM, Vector2(156, 156) * PPM)
				canvas.draw_rect(isl, Color(0.76, 0.72, 0.62), true)
				canvas.draw_rect(Rect2(crect.position.x + 78 * PPM, crect.position.y + 139 * PPM, 14 * PPM, 44 * PPM), Color(0.55, 0.38, 0.24), true)
			else:
				var gkey := "ground_sand" if biome in [MiniLeonidaLayout.Biome.VICE_BEACH, MiniLeonidaLayout.Biome.VICE_KEYS] else "ground_grass"
				if _tex.has(gkey):
					canvas.draw_texture_rect(_tex[gkey], crect, true)
				# Sidewalks & cross arterial roads (14 m = 112 px)
				var sw1 := Rect2(mid.x - 80, crect.position.y, 160, cs_px)
				var sw2 := Rect2(crect.position.x, mid.y - 80, cs_px, 160)
				if _tex.has("sidewalk_tile"):
					canvas.draw_texture_rect(_tex["sidewalk_tile"], sw1, true)
					canvas.draw_texture_rect(_tex["sidewalk_tile"], sw2, true)
				var r1 := Rect2(mid.x - 56, crect.position.y, 112, cs_px)
				var r2 := Rect2(crect.position.x, mid.y - 56, cs_px, 112)
				canvas.draw_rect(r1, Color(0.16, 0.17, 0.21), true)
				canvas.draw_rect(r2, Color(0.16, 0.17, 0.21), true)
				# Crisp yellow dashed lane dividers
				for k in range(0, int(cs_px), 48):
					canvas.draw_line(Vector2(mid.x, crect.position.y + k), Vector2(mid.x, crect.position.y + k + 24), Color(0.95, 0.80, 0.28), 2.0)
					canvas.draw_line(Vector2(crect.position.x + k, mid.y), Vector2(crect.position.x + k + 24, mid.y), Color(0.95, 0.80, 0.28), 2.0)
				# Zebra crosswalks around central intersection
				for s in range(-44, 48, 14):
					canvas.draw_rect(Rect2(mid.x + s, mid.y - 72, 7, 14), Color(0.92, 0.92, 0.90), true)
					canvas.draw_rect(Rect2(mid.x + s, mid.y + 58, 7, 14), Color(0.92, 0.92, 0.90), true)
					canvas.draw_rect(Rect2(mid.x - 72, mid.y + s, 14, 7), Color(0.92, 0.92, 0.90), true)
					canvas.draw_rect(Rect2(mid.x + 58, mid.y + s, 14, 7), Color(0.92, 0.92, 0.90), true)
				# Special biome markings
				if cc == Vector2i(0, 3) and _tex.has("ground_runway"):
					canvas.draw_texture_rect(_tex["ground_runway"], Rect2(crect.position.x + 18 * PPM, crect.position.y + 100 * PPM, 220 * PPM, 28 * PPM), false)
				if cc == Vector2i(3, 0):
					_draw_parking_bays(canvas, crect.position + Vector2(76, 86) * PPM, 4)
				if cc == Vector2i(3, 2) and _tex.has("floor_diner"):
					canvas.draw_texture_rect(_tex["floor_diner"], Rect2(crect.position + Vector2(107, 107) * PPM, Vector2(22, 22) * PPM), true)
					_draw_parking_bays(canvas, crect.position + Vector2(90, 134) * PPM, 4)
				if cc == Vector2i(1, 0) and _tex.has("floor_gallery_marble"):
					canvas.draw_texture_rect(_tex["floor_gallery_marble"], Rect2(crect.position + Vector2(146, 146) * PPM, Vector2(28, 28) * PPM), true)
				if biome == MiniLeonidaLayout.Biome.VICE_BEACH:
					canvas.draw_rect(Rect2(crect.end.x - 140, crect.position.y, 140, cs_px), Color(0.62, 0.43, 0.27), true)

			# Pier deck on [4,2]
			if cc == Vector2i(4, 2):
				var pier := Rect2(crect.position.x, mid.y - 14 * PPM, 142 * PPM, 28 * PPM)
				if _tex.has("ground_boardwalk"):
					canvas.draw_texture_rect(_tex["ground_boardwalk"], pier, true)
				canvas.draw_rect(pier, Color(0.28, 0.18, 0.10), false, 3.0)
			# Ghost ship SS Meda Star on [4,3]
			if cc == Vector2i(4, 3) and _ship_tex != null:
				canvas.draw_texture_rect(_ship_tex, Rect2(crect.position + Vector2(100, 128) * PPM, Vector2(128, 48)), false)

	# Stunt ramps (chevron neon arrows)
	for ramp in MiniLeonidaLayout.get_stunt_ramps():
		var rp: Vector2 = Vector2(ramp["pos"].x, ramp["pos"].z) * PPM
		if vis.has_point(rp):
			canvas.draw_rect(Rect2(rp - Vector2(24, 18), Vector2(48, 36)), Color(1.0, 0.34, 0.62), true)
			canvas.draw_rect(Rect2(rp - Vector2(24, 18), Vector2(48, 36)), Color(1.0, 0.94, 0.32), false, 2.0)

	# Hub beacon rings
	for sh in MiniLeonidaLayout.get_safehouses():
		_draw_hub_ring(canvas, sh["pos"], Color(0.20, 1.0, 0.45), "H")
	for biz in MiniLeonidaLayout.get_businesses():
		_draw_hub_ring(canvas, biz["pos"], Color(0.0, 0.94, 1.0), "$")
	for sp in MiniLeonidaLayout.get_spray_shops():
		_draw_hub_ring(canvas, sp["pos"], Color(1.0, 0.92, 0.28), "S")
	for am in MiniLeonidaLayout.get_ammu_shops():
		_draw_hub_ring(canvas, am["pos"], Color(1.0, 0.28, 0.28), "A")
	for st in MiniLeonidaLayout.get_robbable_stores():
		_draw_hub_ring(canvas, st["pos"], Color(1.0, 0.56, 0.20), "!")
	for sj in MiniLeonidaLayout.get_side_jobs():
		_draw_hub_ring(canvas, sj["pos"], Color(0.68, 0.35, 1.0), "J")

	# Render visible collectible & story world sprites
	for tw in MiniLeonidaLayout.get_signal_towers():
		var tp: Vector2 = Vector2(tw["pos"].x, tw["pos"].z) * PPM
		if vis.has_point(tp) and not (tw["id"] in GameState.collected_towers) and _prop_tex.has("tower"):
			canvas.draw_texture(_prop_tex["tower"], tp - Vector2(12, 12))
	for st in MiniLeonidaLayout.get_stashes():
		var sp: Vector2 = Vector2(st["pos"].x, st["pos"].z) * PPM
		if vis.has_point(sp) and not (st["id"] in GameState.collected_stashes) and _prop_tex.has("stash"):
			canvas.draw_texture(_prop_tex["stash"], sp - Vector2(8, 8))
	var lms := MiniLeonidaLayout.get_story_landmarks()
	var cases: Array = lms["sma_cases"]
	for i in range(cases.size()):
		var cp: Vector2 = Vector2(cases[i].x, cases[i].z) * PPM
		if vis.has_point(cp) and not (i in GameState.sm_a_cases) and _prop_tex.has("suitcase"):
			canvas.draw_texture(_prop_tex["suitcase"], cp - Vector2(8, 8))
	var dp: Vector2 = Vector2(lms["m5_dumpster"].x, lms["m5_dumpster"].z) * PPM
	if vis.has_point(dp) and _prop_tex.has("trash_bag"):
		canvas.draw_texture(_prop_tex["trash_bag"], dp - Vector2(7, 7))
	var mp5: Vector2 = Vector2(lms["m5_mansion"].x, lms["m5_mansion"].z) * PPM
	if vis.has_point(mp5) and _prop_tex.has("diamond_case"):
		canvas.draw_texture(_prop_tex["diamond_case"], mp5 - Vector2(8, 8))
	var mp6: Vector2 = Vector2(lms["m6_gallery"].x, lms["m6_gallery"].z) * PPM
	if vis.has_point(mp6) and _prop_tex.has("painting_frame"):
		canvas.draw_texture(_prop_tex["painting_frame"], mp6 - Vector2(10, 8))

	# Active 3★-5★ police roadblocks & hazard cones
	for rb in DispatchManager.active_roadblocks:
		var rp: Vector2 = Vector2(rb["pos"].x, rb["pos"].z) * PPM
		if vis.has_point(rp):
			canvas.draw_rect(Rect2(rp - Vector2(36, 5), Vector2(72, 10)), Color(0.95, 0.72, 0.16), true)
			canvas.draw_rect(Rect2(rp - Vector2(36, 5), Vector2(72, 10)), Color.BLACK, false, 1.5)
			if _prop_tex.has("cone"):
				for ox in [-30.0, -10.0, 10.0, 30.0]:
					canvas.draw_texture(_prop_tex["cone"], rp + Vector2(ox - 5, 8))

func _draw_parking_bays(canvas: CanvasItem, origin_px: Vector2, bays: int) -> void:
	var lot := Rect2(origin_px, Vector2(bays * 28.0, 40.0))
	canvas.draw_rect(lot, Color(0.18, 0.19, 0.23), true)
	canvas.draw_rect(lot, Color(0.88, 0.90, 0.94), false, 1.5)
	for i in range(1, bays):
		var lx := origin_px.x + i * 28.0
		canvas.draw_line(Vector2(lx, origin_px.y + 2.0), Vector2(lx, origin_px.y + 38.0), Color(0.95, 0.88, 0.35), 1.5)

func _draw_hub_ring(canvas: CanvasItem, wp: Vector3, col: Color, glyph: String) -> void:
	var p := Vector2(wp.x, wp.z) * PPM
	var pulse := 18.0 + sin(Time.get_ticks_msec() * 0.006) * 3.0
	canvas.draw_arc(p, pulse, 0, TAU, 16, col, 2.0)
	if _font != null:
		canvas.draw_string(_font, p + Vector2(-3, 3), glyph, HORIZONTAL_ALIGNMENT_CENTER, -1, 8, col)

func draw_buildings_and_props(canvas: CanvasItem, cam_px: Vector2, neon_factor: float) -> void:
	if in_vault_mode:
		return
	var cull := Rect2(cam_px - Vector2(560, 380), Vector2(1120, 760))
	# Trees below roofs
	if _palm_tex != null:
		for t in palms:
			var tp: Vector2 = t["pos"] * PPM
			if cull.has_point(tp):
				canvas.draw_texture(_palm_tex, tp - Vector2(16, 16))

	# GTA 2 Fake-3D Extruded Buildings (sorted far-to-near from camera for proper overlap!)
	var visible_b: Array[Dictionary] = []
	for b in buildings:
		var r: Rect2 = b["rect"]
		var rp := Rect2(r.position * PPM, r.size * PPM)
		if cull.intersects(rp):
			visible_b.append({"b": b, "rp": rp, "d": rp.get_center().distance_squared_to(cam_px)})
	visible_b.sort_custom(func(a, b): return a["d"] > b["d"])

	for item in visible_b:
		var b: Dictionary = item["b"]
		var base: Rect2 = item["rp"]
		var h: float = b["h"]
		var b_pts := [
			base.position,
			Vector2(base.end.x, base.position.y),
			base.end,
			Vector2(base.position.x, base.end.y),
		]
		var r_pts: Array[Vector2] = []
		for bp in b_pts:
			r_pts.append(bp + (bp - cam_px) * (h * PARALLAX_K))

		# Hard directional shadow
		var sh_off := Vector2(h * 0.24, h * 0.20)
		canvas.draw_colored_polygon(PackedVector2Array([b_pts[0] + sh_off, b_pts[1] + sh_off, b_pts[2] + sh_off, b_pts[3] + sh_off]), Color(0.03, 0.02, 0.07, 0.36))

		# 4 Side facade trapezoids
		var wall_col: Color = b["color"]
		for i in range(4):
			var j := (i + 1) % 4
			var shade := 0.72 if i in [1, 2] else 0.90
			var wc := wall_col.darkened(1.0 - shade)
			canvas.draw_colored_polygon(PackedVector2Array([b_pts[i], b_pts[j], r_pts[j], r_pts[i]]), wc)
			canvas.draw_line(b_pts[i], r_pts[i], Color(0.07, 0.05, 0.11), 1.5)
			# Lit neon window dots at sunset/night
			if neon_factor > 0.25:
				var emit: Color = b["emit"]
				emit.a = clampf(neon_factor * 0.55, 0.0, 0.95)
				for wi in range(1, 4):
					var f := float(wi) / 4.0
					var p0: Vector2 = (b_pts[i] as Vector2).lerp(b_pts[j], f)
					var p1: Vector2 = (r_pts[i] as Vector2).lerp(r_pts[j], f)
					canvas.draw_line(p0.lerp(p1, 0.3), p0.lerp(p1, 0.45), emit, 3.0)
					canvas.draw_line(p0.lerp(p1, 0.65), p0.lerp(p1, 0.80), emit, 3.0)

		# Roof top with parapet outline & rooftop AC box
		var roof_poly := PackedVector2Array(r_pts)
		canvas.draw_colored_polygon(roof_poly, b["roof"])
		for i in range(4):
			var j := (i + 1) % 4
			var trim: Color = b["emit"] if neon_factor > 0.5 else Color(0.10, 0.08, 0.14)
			canvas.draw_line(r_pts[i], r_pts[j], trim, 2.0)
		var rc := (r_pts[0] + r_pts[2]) * 0.5
		canvas.draw_rect(Rect2(rc - Vector2(10, 8), Vector2(20, 16)), Color(0.32, 0.34, 0.38), true)
		canvas.draw_rect(Rect2(rc - Vector2(10, 8), Vector2(20, 16)), Color(0.12, 0.12, 0.16), false, 1.0)

	# Glowing rooftop signs
	if _font != null:
		for sg in signs:
			var sp: Vector2 = sg["pos"] * PPM
			if cull.has_point(sp):
				var tw := str(sg["text"]).length() * 6 + 8
				canvas.draw_rect(Rect2(sp - Vector2(tw * 0.5, 7), Vector2(tw, 13)), Color(0.06, 0.04, 0.12, 0.85), true)
				canvas.draw_rect(Rect2(sp - Vector2(tw * 0.5, 7), Vector2(tw, 13)), sg["col"], false, 1.0)
				canvas.draw_string(_font, sp + Vector2(-tw * 0.5 + 4, 3), sg["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, 8, sg["col"])

	# Night streetlights (poles + warm gold / neon cyan halos) along arterial roads
	if neon_factor > 0.35:
		for row in range(MiniLeonidaLayout.GRID_CHUNKS):
			for col in range(MiniLeonidaLayout.GRID_CHUNKS):
				var cc := Vector2i(col, row)
				if MiniLeonidaLayout.is_water_chunk(cc) or MiniLeonidaLayout.is_swamp_chunk(cc):
					continue
				var biome := MiniLeonidaLayout.get_biome(cc)
				var mid := Vector2(col * 256.0 + 128.0, row * 256.0 + 128.0) * PPM
				var idx := 0
				for off in [Vector2(-68, -68), Vector2(68, -68), Vector2(-68, 68), Vector2(68, 68), Vector2(-68, -420), Vector2(68, 420), Vector2(-420, -68), Vector2(420, 68)]:
					var lp: Vector2 = mid + off
					idx += 1
					if cull.has_point(lp):
						var use_cyan := biome in [MiniLeonidaLayout.Biome.VICE_BEACH, MiniLeonidaLayout.Biome.DOWNTOWN] and (idx % 2 == 0)
						var halo := Color(0.0, 0.92, 1.0, 0.13 * neon_factor) if use_cyan else Color(1.0, 0.88, 0.45, 0.13 * neon_factor)
						var bulb := Color(0.55, 1.0, 1.0) if use_cyan else Color(1.0, 0.96, 0.72)
						canvas.draw_line(lp + Vector2(0, 8), lp, Color(0.28, 0.30, 0.36), 2.0)
						canvas.draw_circle(lp, 34.0, halo)
						canvas.draw_circle(lp, 3.0, bulb)
