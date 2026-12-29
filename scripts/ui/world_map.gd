class_name WorldMapUI
extends Control

## Readable 640x360 pixel-art Full 5x5 Mini-Leonida World Map ([M]):
## arterial roads, bridges, biome names, icon legend, live GPS route, player arrow, and Fast Travel.

signal gps_selected(world_pos: Vector3)
signal gps_cleared
signal fast_travel_requested(sh_id: String)

var player_ref: Node3D = null
var story_ref: StoryDirector = null
var player_pos_override: Vector2 = Vector2(-1, -1)
var player_angle_override: float = 0.0
var active_nav_pos: Vector3 = Vector3.ZERO
var active_nav_label: String = ""
var active_nav_color: Color = Color(1.0, 0.20, 0.68)
var gps_points: Array[Vector3] = []
var filter_jobs: bool = true
var filter_collectibles: bool = true
var _map_rect := Rect2(Vector2(246, 20), Vector2(320, 320))
var _font: Font

func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_preset(Control.PRESET_FULL_RECT)
	if ResourceLoader.exists("res://assets/fonts/retro_pixel.fnt"):
		_font = load("res://assets/fonts/retro_pixel.fnt") as Font
	_build_buttons()

func _build_buttons() -> void:
	var vb := VBoxContainer.new()
	vb.position = Vector2(18, 18)
	vb.custom_minimum_size = Vector2(204, 320)
	vb.add_theme_constant_override("separation", 3)
	add_child(vb)

	var title := Label.new()
	title.text = "MINI-LEONIDA [M]"
	_style_label(title, Color(0.0, 0.96, 1.0))
	vb.add_child(title)

	var btn_jobs := CheckButton.new()
	btn_jobs.text = "JOBS & SHOPS"
	btn_jobs.button_pressed = true
	_style_btn(btn_jobs)
	btn_jobs.toggled.connect(func(on): filter_jobs = on; queue_redraw())
	vb.add_child(btn_jobs)

	var btn_col := CheckButton.new()
	btn_col.text = "TOWERS & STASH"
	btn_col.button_pressed = true
	_style_btn(btn_col)
	btn_col.toggled.connect(func(on): filter_collectibles = on; queue_redraw())
	vb.add_child(btn_col)

	var clear_b := Button.new()
	clear_b.text = "GPS -> MISSION"
	_style_btn(clear_b)
	clear_b.pressed.connect(func(): gps_cleared.emit(); queue_redraw())
	vb.add_child(clear_b)

	var lbl := Label.new()
	lbl.text = "FAST TRAVEL (0*):"
	_style_label(lbl, Color(0.35, 1.0, 0.56))
	vb.add_child(lbl)

	for sh in MiniLeonidaLayout.get_safehouses():
		var b := Button.new()
		b.text = sh["name"]
		_style_btn(b)
		b.pressed.connect(func(): fast_travel_requested.emit(sh["id"]))
		vb.add_child(b)

	var close_b := Button.new()
	close_b.text = "CLOSE [M]"
	_style_btn(close_b)
	close_b.pressed.connect(func(): visible = false)
	vb.add_child(close_b)

func _style_label(l: Label, col: Color) -> void:
	if _font != null:
		l.add_theme_font_override("font", _font)
		l.add_theme_font_size_override("font_size", 8)
	l.add_theme_color_override("font_color", col)

func _style_btn(b: Button) -> void:
	if _font != null:
		b.add_theme_font_override("font", _font)
		b.add_theme_font_size_override("font_size", 8)
	b.custom_minimum_size = Vector2(180, 18)

func _process(_delta: float) -> void:
	if visible:
		queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var mp: Vector2 = event.position
		if _map_rect.has_point(mp):
			var uv := (mp - _map_rect.position) / _map_rect.size
			var target := Vector3(uv.x * MiniLeonidaLayout.WORLD_SIZE, 0.0, uv.y * MiniLeonidaLayout.WORLD_SIZE)
			gps_selected.emit(target)
			queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.03, 0.04, 0.10, 0.94), true)
	draw_rect(Rect2(_map_rect.position - Vector2(2, 2), _map_rect.size + Vector2(4, 4)), Color(0.0, 0.94, 1.0), false, 2.0)

	var cell := _map_rect.size.x / MiniLeonidaLayout.GRID_CHUNKS
	for rz in range(MiniLeonidaLayout.GRID_CHUNKS):
		for cx in range(MiniLeonidaLayout.GRID_CHUNKS):
			var cc := Vector2i(cx, rz)
			var biome := MiniLeonidaLayout.get_biome(cc)
			var r := Rect2(_map_rect.position + Vector2(cx * cell, rz * cell), Vector2(cell, cell))
			draw_rect(r, MiniLeonidaLayout.biome_color(biome), true)
			draw_rect(r, Color(0, 0, 0, 0.25), false, 1.0)
			var mid := r.get_center()
			if biome in [MiniLeonidaLayout.Biome.VICE_BEACH, MiniLeonidaLayout.Biome.DOWNTOWN, MiniLeonidaLayout.Biome.LITTLE_HAVANA, MiniLeonidaLayout.Biome.PORT_AIRSTRIP, MiniLeonidaLayout.Biome.VICE_KEYS]:
				draw_rect(Rect2(mid.x - 2.0, r.position.y, 4.0, cell), Color(0.14, 0.15, 0.19), true)
				draw_rect(Rect2(r.position.x, mid.y - 2.0, cell, 4.0), Color(0.14, 0.15, 0.19), true)
			if MiniLeonidaLayout.is_bridge_chunk(cc):
				if cc == Vector2i(3, 3):
					draw_line(Vector2(mid.x, r.position.y), Vector2(mid.x, r.end.y), Color(0.95, 0.95, 0.95), 4.0)
				else:
					draw_line(Vector2(r.position.x, mid.y), Vector2(r.end.x, mid.y), Color(0.95, 0.95, 0.95), 4.0)
			if cc == Vector2i(4, 2):
				draw_line(Vector2(r.position.x, mid.y), Vector2(mid.x + 6, mid.y), Color(0.76, 0.56, 0.36), 4.0)

	# District labels on the map for instant readability
	if _font != null:
		var labels := [
			[Vector2(0.10, 0.12), "DOWNTOWN"],
			[Vector2(0.04, 0.39), "HAVANA"],
			[Vector2(0.05, 0.72), "PORT/AIR"],
			[Vector2(0.24, 0.72), "SWAMP"],
			[Vector2(0.62, 0.25), "VICE BCH"],
			[Vector2(0.81, 0.12), "PRISON"],
			[Vector2(0.68, 0.88), "VICE KEYS"],
			[Vector2(0.82, 0.50), "PIER"],
		]
		for lb in labels:
			var lp := _map_rect.position + (lb[0] as Vector2) * _map_rect.size
			draw_string(_font, lp + Vector2(1, 1), lb[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(0, 0, 0, 0.85))
			draw_string(_font, lp, lb[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(1, 1, 1, 0.9))

	var to_px := func(wp: Vector3) -> Vector2:
		return _map_rect.position + Vector2(wp.x / MiniLeonidaLayout.WORLD_SIZE, wp.z / MiniLeonidaLayout.WORLD_SIZE) * _map_rect.size

	# GPS route polyline
	if gps_points.size() >= 2:
		var pts := PackedVector2Array()
		for gp in gps_points:
			pts.append(to_px.call(gp))
		draw_polyline(pts, Color(0.0, 0.0, 0.0, 0.6), 4.0)
		draw_polyline(pts, Color(1.0, 0.92, 0.20), 2.5)

	for sh in MiniLeonidaLayout.get_safehouses():
		var col := Color(0.2, 1.0, 0.45) if sh["id"] in GameState.unlocked_safehouses else Color(0.55, 0.6, 0.55)
		var p: Vector2 = to_px.call(sh["pos"])
		draw_rect(Rect2(p - Vector2(4, 4), Vector2(8, 8)), col, true)
		if _font != null:
			draw_string(_font, p + Vector2(-2, 3), "H", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color.BLACK)

	if filter_jobs:
		for biz in MiniLeonidaLayout.get_businesses():
			var p: Vector2 = to_px.call(biz["pos"])
			draw_circle(p, 4.0, Color(0.0, 0.95, 1.0))
		for sp_d in MiniLeonidaLayout.get_spray_shops():
			var p: Vector2 = to_px.call(sp_d["pos"])
			draw_rect(Rect2(p - Vector2(3, 3), Vector2(6, 6)), Color(1.0, 0.92, 0.28), true)
		for sj in MiniLeonidaLayout.get_side_jobs():
			var p: Vector2 = to_px.call(sj["pos"])
			draw_circle(p, 3.5, Color(0.68, 0.35, 1.0))

	if filter_collectibles:
		for tw in MiniLeonidaLayout.get_signal_towers():
			if not (tw["id"] in GameState.collected_towers):
				draw_circle(to_px.call(tw["pos"]), 3.0, Color(0.95, 0.95, 0.25))
		if GameState.collected_towers.size() > 0:
			for st in MiniLeonidaLayout.get_stashes():
				if not (st["id"] in GameState.collected_stashes):
					draw_circle(to_px.call(st["pos"]), 2.5, Color(0.55, 1.0, 0.92))

	# Active mission / nav target pulsing beacon
	var nav_p := active_nav_pos
	var nav_col := active_nav_color
	if active_nav_label == "" and story_ref != null:
		var nm := story_ref.get_next_mission_id()
		if nm != "":
			nav_p = story_ref.get_mission_world_pos(nm)
	if nav_p != Vector3.ZERO:
		var np: Vector2 = to_px.call(nav_p)
		var pr := 6.5 if fmod(Time.get_ticks_msec() * 0.008, 2.0) < 1.0 else 4.5
		draw_circle(np, pr, nav_col)
		draw_arc(np, pr + 2.0, 0, TAU, 14, Color.WHITE, 1.0)

	# Player directional triangle
	var pp := Vector2.ZERO
	if player_pos_override.x >= 0.0:
		pp = _map_rect.position + Vector2(player_pos_override.x / MiniLeonidaLayout.WORLD_SIZE, player_pos_override.y / MiniLeonidaLayout.WORLD_SIZE) * _map_rect.size
	elif player_ref != null:
		pp = to_px.call(player_ref.global_position)
	if pp != Vector2.ZERO:
		var fwd := Vector2.from_angle(player_angle_override)
		var orth := fwd.orthogonal()
		draw_colored_polygon(PackedVector2Array([pp + fwd * 6.0, pp - fwd * 4.0 - orth * 4.0, pp - fwd * 4.0 + orth * 4.0]), Color.WHITE)

	# Compact pixel legend on bottom-left
	if _font != null:
		var lg := [
			[Color(1.0, 0.20, 0.68), "MISSION"],
			[Color(1.0, 0.92, 0.22), "GPS / SPRAY"],
			[Color(0.20, 1.0, 0.45), "H SAFEHOUSE"],
			[Color(0.0, 0.95, 1.0), "BUSINESS"],
			[Color(0.68, 0.35, 1.0), "SIDE JOB"],
		]
		var ly := 236.0
		for row in lg:
			draw_rect(Rect2(20, ly, 7, 7), row[0], true)
			draw_string(_font, Vector2(32, ly + 7), row[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(0.92, 0.94, 0.98))
			ly += 12.0
		draw_string(_font, Vector2(20, 318), "CLICK MAP TO SET GPS", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(1.0, 0.92, 0.35))
