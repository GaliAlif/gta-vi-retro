class_name Minimap
extends Control

## Zoom-adaptive 180x180 square radar showing biomes, GPS line, LoS, perimeter, rivals & 4625 pings.

var player_ref: Node3D = null
var story_ref: StoryDirector = null
var gps_points: Array[Vector3] = []

func _ready() -> void:
	custom_minimum_size = Vector2(180, 180)
	size = Vector2(180, 180)

func _process(_delta: float) -> void:
	if visible:
		queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.08, 0.14, 0.92), true)
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.0, 0.94, 1.0, 0.85), false, 2.0)
	if player_ref == null:
		return

	var ppos := player_ref.global_position
	var view_range := 220.0
	if player_ref is Protagonist and (player_ref as Protagonist).is_in_vehicle():
		var d := (player_ref as Protagonist).get_current_domain()
		view_range = 380.0 if d == "air" else (300.0 if d == "water" else 250.0)
	var scale_px := size.x / (view_range * 2.0)
	var center := size * 0.5

	# Draw biome cells around player
	for rz in range(MiniLeonidaLayout.GRID_CHUNKS):
		for cx in range(MiniLeonidaLayout.GRID_CHUNKS):
			var cc := Vector2i(cx, rz)
			var w0 := Vector2(cx * 256.0, rz * 256.0)
			var tl := center + (w0 - Vector2(ppos.x, ppos.z)) * scale_px
			var rect := Rect2(tl, Vector2(256.0, 256.0) * scale_px).intersection(Rect2(Vector2.ZERO, size))
			if rect.size.x > 0 and rect.size.y > 0:
				draw_rect(rect, _biome_color(MiniLeonidaLayout.get_biome(cc)), true)
				if MiniLeonidaLayout.is_bridge_chunk(cc):
					if cc == Vector2i(3, 3):
						draw_line(rect.get_center() - Vector2(0, rect.size.y * 0.5), rect.get_center() + Vector2(0, rect.size.y * 0.5), Color(0.82, 0.84, 0.88), 3.0)
					else:
						draw_line(rect.get_center() - Vector2(rect.size.x * 0.5, 0), rect.get_center() + Vector2(rect.size.x * 0.5, 0), Color(0.82, 0.84, 0.88), 3.0)

	# GPS route
	if gps_points.size() >= 2:
		var pts := PackedVector2Array()
		for gp in gps_points:
			pts.append((center + Vector2(gp.x - ppos.x, gp.z - ppos.z) * scale_px).clamp(Vector2.ZERO, size))
		draw_polyline(pts, Color(1.0, 0.90, 0.15, 0.95), 2.5)

	# Search perimeter when wanted & hidden
	if GameState.wanted_stars > 0 and not GameState.wanted_spotted:
		var lp := center + Vector2(GameState.last_known_pos.x - ppos.x, GameState.last_known_pos.z - ppos.z) * scale_px
		draw_arc(lp, DispatchManager.search_perimeter_radius * scale_px, 0, TAU, 32, Color(1.0, 0.85, 0.2, 0.9), 2.0)

	# Safe Houses (green H)
	for sh in MiniLeonidaLayout.get_safehouses():
		var mp := center + Vector2(sh["pos"].x - ppos.x, sh["pos"].z - ppos.z) * scale_px
		if Rect2(Vector2.ZERO, size).has_point(mp):
			var col := Color(0.2, 1.0, 0.45) if sh["id"] in GameState.unlocked_safehouses else Color(0.55, 0.65, 0.60)
			draw_circle(mp, 4.0, col)

	# Next Mission marker
	if story_ref != null:
		var nm := story_ref.get_next_mission_id()
		if nm != "":
			var mpos := story_ref.get_mission_world_pos(nm)
			var mp := (center + Vector2(mpos.x - ppos.x, mpos.z - ppos.z) * scale_px).clamp(Vector2(6, 6), size - Vector2(6, 6))
			draw_circle(mp, 5.0, Color(1.0, 0.18, 0.65))

	# 4625 BUZZ secret radar pings
	if story_ref != null:
		for hp in story_ref.get_4625_radar_hint(ppos):
			var mp := center + Vector2(hp.x - ppos.x, hp.z - ppos.z) * scale_px
			if Rect2(Vector2.ZERO, size).has_point(mp):
				draw_circle(mp, 5.0, Color(1.0, 0.92, 0.18))

	# Rival faction dots
	for p in FactionManager.patrols:
		var mp := center + Vector2(p["pos"].x - ppos.x, p["pos"].z - ppos.z) * scale_px
		if Rect2(Vector2.ZERO, size).has_point(mp):
			draw_circle(mp, 2.5, Color(1.0, 0.55, 0.12))

	# Police units
	for u in DispatchManager.active_units:
		if is_instance_valid(u):
			var mp := center + Vector2(u.global_position.x - ppos.x, u.global_position.z - ppos.z) * scale_px
			if Rect2(Vector2.ZERO, size).has_point(mp):
				draw_circle(mp, 3.2, Color(0.25, 0.55, 1.0) if fmod(Time.get_ticks_msec() * 0.01, 2.0) < 1.0 else Color(1.0, 0.18, 0.22))

	# Player arrow
	draw_circle(center, 4.0, Color(1.0, 1.0, 1.0))

static func _biome_color(b: int) -> Color:
	match b:
		MiniLeonidaLayout.Biome.VICE_BEACH: return Color(0.92, 0.62, 0.68, 0.85)
		MiniLeonidaLayout.Biome.DOWNTOWN: return Color(0.22, 0.26, 0.42, 0.90)
		MiniLeonidaLayout.Biome.LITTLE_HAVANA: return Color(0.76, 0.44, 0.28, 0.88)
		MiniLeonidaLayout.Biome.PORT_AIRSTRIP: return Color(0.38, 0.38, 0.40, 0.90)
		MiniLeonidaLayout.Biome.EVERGLADES: return Color(0.18, 0.36, 0.22, 0.92)
		MiniLeonidaLayout.Biome.VICE_KEYS: return Color(0.26, 0.72, 0.64, 0.88)
		MiniLeonidaLayout.Biome.PRISON_ISLAND: return Color(0.42, 0.44, 0.48, 0.92)
		_: return Color(0.08, 0.44, 0.60, 0.92)
