class_name WorldMapUI
extends Control

## Full 5x5 interactive Mini-Leonida World Map ([M]): biome shading, icon filters,
## click-to-set GPS waypoint, and Safe House Fast Travel at 0★.

signal gps_selected(world_pos: Vector3)
signal fast_travel_requested(sh_id: String)

var player_ref: Node3D = null
var story_ref: StoryDirector = null
var gps_points: Array[Vector3] = []
var filter_jobs: bool = true
var filter_collectibles: bool = true
var _map_rect := Rect2(Vector2(300, 90), Vector2(540, 540))

func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build_buttons()

func _build_buttons() -> void:
	var vb := VBoxContainer.new()
	vb.position = Vector2(40, 100)
	vb.custom_minimum_size = Vector2(220, 420)
	add_child(vb)

	var title := Label.new()
	title.text = "MINI-LEONIDA [M]"
	vb.add_child(title)

	var btn_jobs := CheckButton.new()
	btn_jobs.text = "Show Jobs & Shops"
	btn_jobs.button_pressed = true
	btn_jobs.toggled.connect(func(on): filter_jobs = on; queue_redraw())
	vb.add_child(btn_jobs)

	var btn_col := CheckButton.new()
	btn_col.text = "Show Towers & Stashes"
	btn_col.button_pressed = true
	btn_col.toggled.connect(func(on): filter_collectibles = on; queue_redraw())
	vb.add_child(btn_col)

	var lbl := Label.new()
	lbl.text = "\nFAST TRAVEL (0★):"
	vb.add_child(lbl)

	for sh in MiniLeonidaLayout.get_safehouses():
		var b := Button.new()
		b.text = sh["name"]
		b.pressed.connect(func(): fast_travel_requested.emit(sh["id"]))
		vb.add_child(b)

	var close_b := Button.new()
	close_b.text = "CLOSE [M]"
	close_b.pressed.connect(func(): visible = false)
	vb.add_child(close_b)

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
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.03, 0.05, 0.10, 0.90), true)
	var cell := _map_rect.size.x / MiniLeonidaLayout.GRID_CHUNKS
	for rz in range(MiniLeonidaLayout.GRID_CHUNKS):
		for cx in range(MiniLeonidaLayout.GRID_CHUNKS):
			var cc := Vector2i(cx, rz)
			var r := Rect2(_map_rect.position + Vector2(cx * cell, rz * cell), Vector2(cell, cell))
			draw_rect(r, Minimap._biome_color(MiniLeonidaLayout.get_biome(cc)), true)
			draw_rect(r, Color(1, 1, 1, 0.2), false, 1.0)
			if MiniLeonidaLayout.is_bridge_chunk(cc):
				if cc == Vector2i(3, 3):
					draw_line(r.position + Vector2(cell * 0.5, 0), r.position + Vector2(cell * 0.5, cell), Color(0.85, 0.85, 0.85), 4.0)
				else:
					draw_line(r.position + Vector2(0, cell * 0.5), r.position + Vector2(cell, cell * 0.5), Color(0.85, 0.85, 0.85), 4.0)

	var to_px := func(wp: Vector3) -> Vector2:
		return _map_rect.position + Vector2(wp.x / MiniLeonidaLayout.WORLD_SIZE, wp.z / MiniLeonidaLayout.WORLD_SIZE) * _map_rect.size

	if gps_points.size() >= 2:
		var pts := PackedVector2Array()
		for gp in gps_points:
			pts.append(to_px.call(gp))
		draw_polyline(pts, Color(1.0, 0.92, 0.18), 3.0)

	for sh in MiniLeonidaLayout.get_safehouses():
		var col := Color(0.2, 1.0, 0.45) if sh["id"] in GameState.unlocked_safehouses else Color(0.6, 0.6, 0.6)
		draw_circle(to_px.call(sh["pos"]), 7.0, col)

	if filter_jobs:
		for biz in MiniLeonidaLayout.get_businesses():
			draw_circle(to_px.call(biz["pos"]), 5.0, Color(0.0, 0.95, 1.0))
		for sj in MiniLeonidaLayout.get_side_jobs():
			draw_circle(to_px.call(sj["pos"]), 5.0, Color(1.0, 0.62, 0.15))

	if filter_collectibles:
		var show_all_stashes := GameState.collected_towers.size() > 0
		for tw in MiniLeonidaLayout.get_signal_towers():
			if not (tw["id"] in GameState.collected_towers):
				draw_circle(to_px.call(tw["pos"]), 4.0, Color(0.95, 0.95, 0.25))
		if show_all_stashes:
			for st in MiniLeonidaLayout.get_stashes():
				if not (st["id"] in GameState.collected_stashes):
					draw_circle(to_px.call(st["pos"]), 3.0, Color(0.55, 1.0, 0.92))

	if story_ref != null:
		var nm := story_ref.get_next_mission_id()
		if nm != "":
			draw_circle(to_px.call(story_ref.get_mission_world_pos(nm)), 8.0, Color(1.0, 0.15, 0.65))

	if player_ref != null:
		draw_circle(to_px.call(player_ref.global_position), 6.0, Color(1, 1, 1))
