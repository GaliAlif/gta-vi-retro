extends Node2D

## GTA VI Retro — Mini-Leonida (True 2D Pixel Art Engine, 640x360 crisp nearest-neighbor).
## Includes fake-3D stacked buildings, road-lane AI traffic, vehicle-to-vehicle collisions,
## Q-switch AI_DRIVE_ESCAPE, M1-M6 clerks/convoy/lasers/fake cops, 5★ heli & roadblocks,
## rival gangs, wake spray, combo/Frenzy, auto-GPS, and 9-portrait pixel cutscenes.

const PPM := PixelWorld.PPM

var world: PixelWorld
var fx: PixelFX
var hud: PixelHUD
var dialog: PixelDialog
var day_night: DayNightCycle
var weather: WeatherSystem
var story: StoryDirector
var heist: HeistController
var economy: EconomyManager
var side_jobs: SideJobManager
var cam: Camera2D
var world_map: WorldMapUI
var journal_ui: JournalUI
var garage_ui: GarageUI
var ending_ui: StatusOverlay

# Player & partner (world meters as Vector2(x, z))
var player_pos_m := Vector2(3.5 * 256.0, 1.5 * 256.0 + 36.0)
var partner_pos_m := Vector2(3.5 * 256.0 - 3.0, 1.5 * 256.0 + 38.0)
var player_angle: float = 0.0
var player_vel := Vector2.ZERO
var player_vehicle = null
var ai_getaway_driving: bool = false
var _parachuting := false
var _alt_m := 0.0

# Entities
var vehicles: Array[Dictionary] = []
var peds: Array[Dictionary] = []
var cops: Array[Dictionary] = []
var fake_cops: Array[Dictionary] = []
var mission_clerk: Dictionary = {} # {pos: Vector2, active: bool}
var mission_guard: Dictionary = {} # {pos: Vector2, hp: float, fire_cd: float}
var _garage_paint: Color = Color.WHITE
var _heli_telegraph_pos := Vector2.ZERO
var _heli_telegraph_t: float = 0.0
var boss_active: bool = false
var boss_pos_m := Vector2.ZERO
var boss_hp: float = 420.0
var boss_max_hp: float = 420.0
var boss_phase: int = 1
var boss_fire_cd: float = 1.0

# Juice & Arcade
var combo_mult: int = 1
var combo_timer: float = 0.0
var arcade_score: int = 0
var frenzy_timer: float = 0.0
var frenzy_kills: int = 0
var frenzy_goal: int = 6
var banner_text: String = ""
var banner_color: Color = Color.WHITE
var banner_timer: float = 0.0
var _shake: float = 0.0
var _fire_cd: float = 0.0
var _dodge_cd: float = 0.0
var _dodge_t: float = 0.0
var _dodge_dir := Vector2.RIGHT
var _screech_cd: float = 0.0
var _crash_cd: float = 0.0
var _wake_cd: float = 0.0
var _thunder_cd: float = 9.0
var _cop_spawn_cd: float = 1.5
var _gps_points: Array[Vector3] = []
var _manual_gps_active: bool = false
var _manual_gps_target := Vector3.ZERO
var _nav_target := Vector2.ZERO
var _nav_label: String = ""
var _nav_color: Color = Color(1.0, 0.22, 0.72)
var _nav_refresh_cd: float = 0.0
var _cam_look := Vector2.ZERO
var _walk_anim: float = 0.0
var _sprites: Dictionary = {}
var _canvas: _WorldCanvas
var _intro_played := false
var _font_world: Font
var _laser_alarm_cd := 0.0

func _ready() -> void:
	_load_sprites()
	if ResourceLoader.exists("res://assets/fonts/retro_pixel.fnt"):
		_font_world = load("res://assets/fonts/retro_pixel.fnt") as Font
	world = PixelWorld.new()
	add_child(world)
	_canvas = _WorldCanvas.new(self)
	_canvas.z_index = 10
	add_child(_canvas)
	fx = PixelFX.new()
	add_child(fx)

	cam = Camera2D.new()
	cam.position_smoothing_enabled = true
	cam.position_smoothing_speed = 9.0
	add_child(cam)
	cam.make_current()

	day_night = DayNightCycle.new()
	add_child(day_night)
	weather = WeatherSystem.new()
	add_child(weather)
	story = StoryDirector.new()
	add_child(story)
	heist = HeistController.new()
	add_child(heist)
	economy = EconomyManager.new()
	add_child(economy)
	side_jobs = SideJobManager.new()
	add_child(side_jobs)

	hud = PixelHUD.new()
	hud.main_ref = self
	add_child(hud)
	dialog = PixelDialog.new()
	add_child(dialog)

	_setup_modals()
	_spawn_initial_entities()
	_wire_signals()
	cam.position = player_pos_m * PPM
	_refresh_gps_route()

func _load_sprites() -> void:
	for k in [
		"veh_coupe", "veh_sedan", "veh_police", "veh_police_b", "veh_suv",
		"veh_swat_van", "veh_cash_van", "veh_offroad", "veh_sport_moto",
		"veh_moto_cop", "veh_speedboat", "veh_airboat", "veh_seaplane",
		"veh_heli", "veh_heli_rotor",
		"char_lucia", "char_jason", "char_civ", "char_cop", "char_tac",
		"prop_cash_bag", "prop_suitcase", "prop_diamond_case", "prop_painting_frame",
	]:
		var p := "res://assets/sprites/%s.png" % k
		if ResourceLoader.exists(p):
			_sprites[k] = load(p) as Texture2D

func _setup_modals() -> void:
	var ui := CanvasLayer.new()
	ui.layer = 25
	add_child(ui)
	world_map = WorldMapUI.new()
	world_map.story_ref = story
	ui.add_child(world_map)
	journal_ui = JournalUI.new()
	ui.add_child(journal_ui)
	garage_ui = GarageUI.new()
	ui.add_child(garage_ui)
	ending_ui = StatusOverlay.new()
	ui.add_child(ending_ui)

func _wire_signals() -> void:
	heist.state_changed.connect(func(st, mid):
		if st == HeistController.State.APPROACH:
			var tp := Vector2(heist.target_pos.x, heist.target_pos.z)
			mission_clerk = {"pos": tp, "active": true}
			mission_guard = {"pos": tp + Vector2(3.5, -2.0), "hp": 60.0, "fire_cd": 1.3}
		elif st == HeistController.State.COMPLETED:
			mission_clerk = {}
			mission_guard = {}
			if not heist.is_store_holdup:
				story.complete_mission(mid)
				var m := StoryData.get_mission(mid)
				if m.has("quiet_beat"):
					story.trigger_quiet_beat(m["quiet_beat"])
				heist.reset_to_available()
				_play_mission_outro_cutscene(mid)
			else:
				heist.reset_to_available()
		_refresh_gps_route()
	)
	world_map.gps_selected.connect(func(wp3):
		_manual_gps_target = wp3
		_manual_gps_active = true
		_refresh_gps_route()
		_show_banner("GPS WAYPOINT SET", Color(1.0, 0.92, 0.28))
	)
	world_map.gps_cleared.connect(func():
		_manual_gps_active = false
		_refresh_gps_route()
		_show_banner("GPS -> MISSION", Color(1.0, 0.34, 0.72))
	)
	world_map.fast_travel_requested.connect(func(sh_id):
		if GameState.wanted_stars > 0:
			_show_banner("LOSE WANTED FIRST!", Color(1.0, 0.35, 0.35))
			return
		for sh in MiniLeonidaLayout.get_safehouses():
			if sh["id"] == sh_id and sh_id in GameState.unlocked_safehouses:
				player_vehicle = null
				ai_getaway_driving = false
				player_pos_m = Vector2(sh["pos"].x, sh["pos"].z) + Vector2(0, 6)
				partner_pos_m = player_pos_m + Vector2(-3, 2)
				world_map.visible = false
				_refresh_gps_route()
				_show_banner("ARRIVED: %s" % sh["name"], Color(0.35, 1.0, 0.56))
				break
	)
	garage_ui.vehicle_customized.connect(func(col: Color):
		_garage_paint = col
		var tv = _get_garage_target_vehicle()
		if tv != null:
			tv["tint"] = col
			_apply_garage_upgrades(tv)
			_show_banner("PAINT APPLIED!", col)
	)
	garage_ui.upgrade_applied.connect(func(_stat: String):
		var tv = _get_garage_target_vehicle()
		if tv != null:
			_apply_garage_upgrades(tv)
	)
	garage_ui.outfit_changed.connect(func():
		_show_banner("OUTFIT UPDATED!", Color(1.0, 0.42, 0.72))
	)
	GameState.world_event.connect(func(ev_name: String, payload: Dictionary):
		if ev_name == "heli_telegraph" and payload.has("pos"):
			var hp3: Vector3 = payload["pos"]
			_heli_telegraph_pos = Vector2(hp3.x, hp3.z)
			_heli_telegraph_t = 0.90
	)
	ending_ui.ending_chosen.connect(func(ch):
		var eid := story.choose_epilogue(ch)
		var ep: Dictionary = StoryData.ENDINGS[eid]
		var port := "chief_red" if ch == "B" else "lucia"
		dialog.play_lines([
			{"speaker": "CHIEF RED" if ch == "B" else "LUCIA", "portrait": port, "text": ep["title"], "color": Color(1.0, 0.32, 0.68)},
			{"speaker": "JASON", "portrait": "jason", "text": ep["text"], "color": Color(0.0, 0.94, 1.0)},
		])
	)
	ending_ui.resume_pressed.connect(func(): GameState.is_paused = false)

func _get_garage_target_vehicle():
	if player_vehicle != null:
		return player_vehicle
	var best = null
	var best_d := 18.0
	for v in vehicles:
		if not v["exploded"] and not v["ai"]:
			var d := player_pos_m.distance_to(v["pos"])
			if d < best_d:
				best_d = d
				best = v
	return best

func _is_near_garage_access() -> bool:
	if player_vehicle != null:
		return true
	for sh in MiniLeonidaLayout.get_safehouses():
		if player_pos_m.distance_to(Vector2(sh["pos"].x, sh["pos"].z)) < 28.0:
			return true
	for v in vehicles:
		if not v["exploded"] and player_pos_m.distance_to(v["pos"]) < 12.0:
			return true
	return false

func _apply_garage_upgrades(v: Dictionary) -> void:
	var sp: Dictionary = MiniLeonidaLayout.VEHICLE_SPECS.get(v["model"], MiniLeonidaLayout.VEHICLE_SPECS["veh_coupe"])
	var list: Array = GameState.garages.get(GameState.active_safehouse, [])
	if list.is_empty():
		return
	var u: Dictionary = list[0]
	var eng := int(u.get("engine", 0))
	var arm := int(u.get("armor", 0))
	var hnd := int(u.get("handling", 0))
	v["max_speed"] = float(sp["max_speed"]) * (1.0 + 0.08 * eng)
	v["accel"] = float(sp["accel"]) * (1.0 + 0.08 * eng)
	v["turn"] = float(sp["turn"]) * (1.0 + 0.06 * hnd)
	v["max_hp"] = float(sp["hp"]) * (1.0 + 0.25 * arm)
	v["hp"] = v["max_hp"]

func _spawn_initial_entities() -> void:
	vehicles.clear()
	peds.clear()
	cops.clear()
	fake_cops.clear()
	var sp := player_pos_m
	var fleet := [
		["veh_coupe", sp + Vector2(10, 0), 0.0],
		["veh_sedan", sp + Vector2(-12, 8), PI * 0.5],
		["veh_sport_moto", sp + Vector2(6, -10), -PI * 0.5],
		["veh_suv", Vector2(3.45 * 256, 0.45 * 256), 0.0],
		["veh_coupe", Vector2(1.48 * 256, 1.44 * 256), 0.0],
		["veh_heli", Vector2(0.55 * 256, 0.58 * 256), 0.0],
		["veh_offroad", Vector2(0.50 * 256, 2.40 * 256), 0.0],
		["veh_seaplane", Vector2(0.50 * 256, 3.45 * 256), 0.0],
		["veh_speedboat", Vector2(2.15 * 256, 2.55 * 256), 0.0],
		["veh_airboat", Vector2(1.50 * 256, 3.55 * 256), 0.0],
		["veh_speedboat", Vector2(4.16 * 256, 2.68 * 256), 0.0],
		["veh_speedboat", Vector2(2.85 * 256, 4.50 * 256), 0.0],
		["veh_heli", Vector2(4.32 * 256, 0.62 * 256), 0.0],
	]
	for f in fleet:
		_add_vehicle(f[0], f[1], f[2], false)
	# Road-lane AI traffic spawned strictly along valid chunk arterial lanes
	var t_models := ["veh_coupe", "veh_sedan", "veh_offroad", "veh_sport_moto"]
	for i in range(14):
		var lane := _pick_road_lane_near(sp)
		_add_vehicle(t_models[i % t_models.size()], lane["pos"], lane["angle"], true)
	for i in range(28):
		var pp := sp + Vector2(randf_range(-75, 75), randf_range(-65, 65))
		peds.append({"pos": pp, "dir": Vector2(randf_range(-1, 1), randf_range(-1, 1)).normalized(), "hp": 30.0, "panic": 0.0, "color": [Color(1, 0.88, 0.4), Color(1, 0.5, 0.72), Color(0.4, 0.95, 0.85)][i % 3], "turn_t": randf_range(2.0, 5.0)})

func _pick_road_lane_near(center_m: Vector2) -> Dictionary:
	var c := MiniLeonidaLayout.world_to_chunk(Vector3(center_m.x, 0, center_m.y))
	var valid_chunks: Array[Vector2i] = []
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var cc := Vector2i(clampi(c.x + dx, 0, 4), clampi(c.y + dy, 0, 4))
			if not MiniLeonidaLayout.is_water_chunk(cc) and not MiniLeonidaLayout.is_swamp_chunk(cc) and MiniLeonidaLayout.get_biome(cc) != MiniLeonidaLayout.Biome.PRISON_ISLAND:
				valid_chunks.append(cc)
	var chosen: Vector2i = valid_chunks[randi() % valid_chunks.size()] if not valid_chunks.is_empty() else Vector2i(3, 1)
	var mid := Vector2(chosen.x * 256.0 + 128.0, chosen.y * 256.0 + 128.0)
	for _attempt in range(8):
		var horiz := randf() < 0.5
		var cand: Vector2
		var ang: float
		if horiz:
			var sign_dir := 1.0 if randf() < 0.5 else -1.0
			cand = Vector2(mid.x + randf_range(-95, 95), mid.y + 3.5 * sign_dir)
			ang = 0.0 if sign_dir > 0 else PI
		else:
			var sign_v := 1.0 if randf() < 0.5 else -1.0
			cand = Vector2(mid.x - 3.5 * sign_v, mid.y + randf_range(-95, 95))
			ang = PI * 0.5 if sign_v > 0 else -PI * 0.5
		if world.resolve_circle_building_collision(cand, 3.0).distance_to(cand) < 0.1:
			return {"pos": cand, "angle": ang}
	return {"pos": Vector2(mid.x + 12.0, mid.y + 3.5), "angle": 0.0}

func _add_vehicle(model_id: String, pos_m: Vector2, ang: float, is_ai: bool) -> Dictionary:
	var sp: Dictionary = MiniLeonidaLayout.VEHICLE_SPECS.get(model_id, MiniLeonidaLayout.VEHICLE_SPECS["veh_coupe"])
	var v := {
		"model": model_id,
		"name": sp["name"],
		"domain": sp["domain"],
		"pos": pos_m,
		"angle": ang,
		"vel": Vector2.ZERO,
		"speed": 0.0,
		"max_speed": float(sp["max_speed"]),
		"accel": float(sp["accel"]),
		"turn": float(sp["turn"]),
		"hp": float(sp["hp"]),
		"max_hp": float(sp["hp"]),
		"exploded": false,
		"ai": is_ai,
		"turn_cd": 0.0,
		"alt": 0.0,
		"tint": Color.WHITE,
	}
	vehicles.append(v)
	return v

func _start_game() -> void:
	GameState.is_game_started = true
	GameState.ui_modal_open = false
	RadioAudio.set_radio_station(1)
	if not _intro_played:
		_intro_played = true
		dialog.play_lines([
			{"speaker": "LUCIA", "portrait": "lucia", "text": "Fresh out and broke at Starlite Motel. One quick hit at Ocean Diner pays the rent.", "color": Color(1.0, 0.34, 0.72)},
			{"speaker": "JASON", "portrait": "jason", "text": "Easy, Lucia. Grab the coupe outside and stay close. I got the door.", "color": Color(0.0, 0.94, 1.0)},
			{"speaker": "MAX ZERO [4625]", "portrait": "max_zero", "text": "STATIC... Everyone in Leonida stole something. Tune to 4625 when you find the receipt.", "color": Color(0.55, 1.0, 0.68)},
		])

func _play_mission_intro_cutscene(mid: String) -> void:
	match mid:
		"M1":
			dialog.play_lines([
				{"speaker": "LUCIA", "portrait": "lucia", "text": "Ocean View Diner. Keep it loud enough they drop the till, quiet enough nobody dies.", "color": Color(1.0, 0.34, 0.72)},
				{"speaker": "CLERK", "portrait": "clerk", "text": "Whoa! Hands up, hands up! Don't shoot the neon sign!", "color": Color(1.0, 0.92, 0.32)},
				{"speaker": "JASON", "portrait": "jason", "text": "Hold RMB on him, Lucia! Grab the bag and check that old suitcase under the counter.", "color": Color(0.0, 0.94, 1.0)},
			])
		"M2":
			dialog.play_lines([
				{"speaker": "JASON", "portrait": "jason", "text": "Pawn & Gas has a 15-second panic button. We shouldn't push our luck twice in one week, Lucia.", "color": Color(0.0, 0.94, 1.0)},
				{"speaker": "LUCIA", "portrait": "lucia", "text": "Rent doesn't pay itself. That locker ticket says CHIEF RED—shipwreck gold beats folding motel sheets.", "color": Color(1.0, 0.34, 0.72)},
				{"speaker": "MAX ZERO [4625]", "portrait": "max_zero", "text": "CLOCK TICKING... Grab the ticket before Vice Beach lights up.", "color": Color(0.55, 1.0, 0.68)},
			])
		"M3":
			dialog.play_lines([
				{"speaker": "MAX ZERO [4625]", "portrait": "max_zero", "text": "VCPD wash-van rolls across Biscayne Bridge. Drop a red flare [F] for a clean 0-star switch.", "color": Color(0.0, 0.96, 1.0)},
				{"speaker": "LUCIA", "portrait": "lucia", "text": "Zero bullets, full cash van. Sounds like the cleanest heist we've ever run.", "color": Color(1.0, 0.34, 0.72)},
				{"speaker": "JASON", "portrait": "jason", "text": "Or shoot the escort bikes if you feel like waking Downtown.", "color": Color(0.0, 0.94, 1.0)},
			])
		"M4":
			dialog.play_lines([
				{"speaker": "UNCLE BOB", "portrait": "uncle_bob", "text": "Hear that? Crypto & Razz are tripping over cables above VCPD HQ! Dive into the tunnel!", "color": Color(0.35, 1.0, 0.62)},
				{"speaker": "CRYPTO & RAZZ", "portrait": "crypto_razz", "text": "Wait—was the WiFi password '4625'?! Babe, record this for our comeback stream!", "color": Color(1.0, 0.34, 0.92)},
				{"speaker": "JASON", "portrait": "jason", "text": "Hold the tunnel gate 8 seconds like Billie Frechette—don't leave me sealed in the dark!", "color": Color(0.0, 0.94, 1.0)},
			])
		"M5":
			dialog.play_lines([
				{"speaker": "LUCIA", "portrait": "lucia", "text": "Keys Mansion laser grid blinks every 2.2 seconds. Those diamonds are tagged OPERATION CONCH.", "color": Color(1.0, 0.34, 0.72)},
				{"speaker": "JASON", "portrait": "jason", "text": "Touch a beam and 3-stars roll in. And dump that salami wrapper in the Everglades within 60 seconds!", "color": Color(0.0, 0.94, 1.0)},
			])
		"M6":
			dialog.play_lines([
				{"speaker": "CAPT. VANCE", "portrait": "vance", "text": "Two Fake Cops stole Frame #13 from my gallery—and now you think you can finish me at the Pier?!", "color": Color(1.0, 0.82, 0.25)},
				{"speaker": "LUCIA", "portrait": "lucia", "text": "No more running, Jason. End Vance tonight.", "color": Color(1.0, 0.34, 0.72)},
			])

func _play_mission_outro_cutscene(mid: String) -> void:
	var m := StoryData.get_mission(mid)
	if m.is_empty():
		return
	var lines: Array = []
	match mid:
		"M1":
			lines = [
				{"speaker": "JANE VESPER [NOTE]", "portrait": "jane_vesper", "text": "Torn cipher slip inside the suitcase: 'IT IS DONE — 4625'. Radio channel unlocked.", "color": Color(0.92, 0.82, 0.58)},
				{"speaker": "MAX ZERO [4625]", "portrait": "max_zero", "text": m["outro"], "color": Color(0.0, 0.96, 1.0)},
			]
		"M2":
			lines = [
				{"speaker": "LUCIA", "portrait": "lucia", "text": "Look at Neon Club's billboard—'WHO'S WATCHING 4625?' Whoever Max Zero is, they saw us.", "color": Color(1.0, 0.34, 0.72)},
				{"speaker": "JASON", "portrait": "jason", "text": "Shipwreck gold tied to Chief Red... we're way past motel rent now.", "color": Color(0.0, 0.94, 1.0)},
				{"speaker": "MAX ZERO [4625]", "portrait": "max_zero", "text": m["outro"], "color": Color(0.0, 0.96, 1.0)},
			]
		"M3":
			lines = [
				{"speaker": "JASON", "portrait": "jason", "text": "Only a former city insider knew that exact Biscayne Bridge schedule.", "color": Color(0.0, 0.94, 1.0)},
				{"speaker": "MAX ZERO [4625]", "portrait": "max_zero", "text": m["outro"], "color": Color(0.0, 0.96, 1.0)},
			]
		"M4":
			lines = [
				{"speaker": "UNCLE BOB", "portrait": "uncle_bob", "text": "Vance's black ledger proves he framed Chief Red years ago!", "color": Color(0.35, 1.0, 0.62)},
				{"speaker": "MAX ZERO [4625]", "portrait": "max_zero", "text": "Heh... Red always beats blue. Meet me on the frequency before Keys Mansion.", "color": Color(0.0, 0.96, 1.0)},
			]
		"M5":
			lines = [
				{"speaker": "LUCIA", "portrait": "lucia", "text": "Operation Conch—Vance kept Chief Red's evidence case locked in his own mansion.", "color": Color(1.0, 0.34, 0.72)},
				{"speaker": "MAX ZERO [4625]", "portrait": "max_zero", "text": m["outro"], "color": Color(0.0, 0.96, 1.0)},
			]
		"M6":
			dialog.play_lines([
				{"speaker": "CAPT. VANCE", "portrait": "vance", "text": "Impossible! Taking me down won't save you from The Enterprise!", "color": Color(1.0, 0.82, 0.25)},
				{"speaker": "MAX ZERO [4625]", "portrait": "max_zero", "text": "Static cracks the visor... crimson suit collar... pink shades...", "color": Color(0.0, 0.96, 1.0)},
				{"speaker": "CHIEF 'RED' NAVARRO", "portrait": "chief_red", "text": "Red always beats blue, kids. Broadcast the ledger or sell Frame #13!", "color": Color(1.0, 0.22, 0.30)},
			], func():
				ending_ui.show_card("M6 — FINAL CHOICE", "Choose Mini-Leonida's fate:", Color(0.06, 0.03, 0.12, 0.88), true)
			)
			return
	if m.has("quiet_beat") and StoryData.QUIET_BEATS.has(m["quiet_beat"]):
		var qb: Dictionary = StoryData.QUIET_BEATS[m["quiet_beat"]]
		lines.append({"speaker": qb["title"], "portrait": "lucia", "text": qb["text"], "color": Color(1.0, 0.62, 0.85)})
		lines.append({"speaker": "JASON", "portrait": "jason", "text": "Trust tier: %s (%d/10). Whatever comes next on 4625, we face it together." % [StoryData.get_trust_tier(GameState.duo_trust), GameState.duo_trust], "color": Color(0.0, 0.94, 1.0)})
	if not lines.is_empty():
		dialog.play_lines(lines)

func _show_banner(msg: String, col: Color = Color(1.0, 0.92, 0.30)) -> void:
	banner_text = msg
	banner_color = col
	banner_timer = 2.0

func _add_combo(points: int, pos_m: Vector2, label: String = "") -> void:
	combo_timer = 5.0
	combo_mult = mini(8, combo_mult + 1)
	arcade_score += points * combo_mult
	if label != "":
		fx.add_popup(pos_m * PPM, "%s X%d" % [label, combo_mult], Color(1.0, 0.94, 0.28))

func _unhandled_input(event: InputEvent) -> void:
	if not GameState.is_game_started:
		if event.is_action_pressed("handbrake") or (event is InputEventMouseButton and event.pressed):
			_start_game()
		return
	if dialog.active:
		return
	if event.is_action_pressed("pause"):
		GameState.is_paused = not GameState.is_paused
		ending_ui.show_card("PAUSED", "Press ESC or Continue.", Color(0.05, 0.03, 0.12, 0.82), false)
		ending_ui.visible = GameState.is_paused
	elif event.is_action_pressed("map_toggle"):
		world_map.visible = not world_map.visible
		world_map.queue_redraw()
	elif event.is_action_pressed("journal_toggle"):
		journal_ui.visible = not journal_ui.visible
		if journal_ui.visible:
			journal_ui.refresh()
	elif event is InputEventKey and event.pressed and event.keycode == KEY_G:
		if garage_ui.visible:
			garage_ui.visible = false
		elif _is_near_garage_access():
			garage_ui.visible = true
			garage_ui.refresh()
		else:
			_show_banner("NEAR SAFE HOUSE OR CAR FOR [G]", Color(1.0, 0.55, 0.25))
	elif event.is_action_pressed("radio_cycle"):
		_show_banner("RADIO: %s" % RadioAudio.cycle_radio(), Color(0.0, 0.96, 1.0))
	elif event.is_action_pressed("debug_time"):
		day_night.cycle_debug_time()
	elif event.is_action_pressed("debug_weather"):
		weather.cycle_weather()
	elif event.is_action_pressed("weapon_1"):
		GameState.active_weapon = "pistol"
	elif event.is_action_pressed("weapon_2"):
		GameState.active_weapon = "smg"
	elif event.is_action_pressed("weapon_3"):
		GameState.active_weapon = "shotgun"
	elif event.is_action_pressed("switch_char"):
		_handle_q_switch()
	elif event.is_action_pressed("frenzy_flare"):
		if story.active_stage == "m3_ruse":
			story.resolve_m3_approach(true)
			heist.stars_on_loot = 0
			_show_banner("RED FLARE! 0* RUSE", Color(1.0, 0.55, 0.25))
		elif frenzy_timer <= 0.0:
			frenzy_timer = 30.0
			frenzy_kills = 0
			_show_banner("KILL FRENZY! 6 KILLS / 30S", Color(1.0, 0.55, 0.14))
	elif event.is_action_pressed("interact"):
		_handle_interact()

func _handle_q_switch() -> void:
	GameState.active_protagonist = "jason" if GameState.active_protagonist == "lucia" else "lucia"
	if player_vehicle != null:
		# True Q in-vehicle switch: toggle partner AI getaway driving vs player steering!
		ai_getaway_driving = not ai_getaway_driving
		_show_banner("AI GETAWAY DRIVE!" if ai_getaway_driving else "MANUAL STEERING", Color(0.0, 0.96, 1.0) if ai_getaway_driving else Color(1.0, 0.42, 0.72))
	else:
		var tmp := player_pos_m
		player_pos_m = partner_pos_m
		partner_pos_m = tmp
		_show_banner("SWITCH: %s" % GameState.active_protagonist.to_upper(), Color(1.0, 0.42, 0.72))

func _handle_interact() -> void:
	if player_vehicle != null:
		if player_vehicle["domain"] == "air" and player_vehicle["alt"] > 4.0:
			_parachuting = true
			_alt_m = player_vehicle["alt"]
			_show_banner("PARACHUTE DEPLOYED!", Color(1.0, 0.34, 0.72))
		player_vehicle = null
		ai_getaway_driving = false
		return
	var best_v = null
	var best_d := 6.0
	for v in vehicles:
		if not v["exploded"]:
			var d := player_pos_m.distance_to(v["pos"])
			if d < best_d:
				best_d = d
				best_v = v
	if best_v != null:
		player_vehicle = best_v
		ai_getaway_driving = false
		if not best_v["ai"]:
			_apply_garage_upgrades(best_v)
			if _garage_paint != Color.WHITE:
				best_v["tint"] = _garage_paint
		best_v["ai"] = false
		_show_banner("JACKED: %s" % best_v["name"], Color(0.0, 0.96, 1.0))
		return

	if story.vault_teleported:
		story.resolve_m4_tunnel(story.stage_timer <= 0.0)
		story.vault_teleported = false
		world.in_vault_mode = false
		player_pos_m = Vector2(1.45 * 256, 0.35 * 256)
		_refresh_gps_route()
		_show_banner("EXITED VAULT TO VCPD HQ", Color(0.0, 0.96, 1.0))
		return

	if story.active_stage == "m5_dump":
		var dm: Vector3 = MiniLeonidaLayout.get_story_landmarks()["m5_dumpster"]
		if player_pos_m.distance_to(Vector2(dm.x, dm.z)) < 18.0:
			story.resolve_m5_dump(story.stage_timer > 0.0)
			_refresh_gps_route()
			_show_banner("EVIDENCE DUMPED +$2,000", Color(0.35, 1.0, 0.56))
			return

	var eco := economy.interact_nearby(Vector3(player_pos_m.x, 0, player_pos_m.y), player_vehicle)
	if not eco.is_empty():
		if eco["kind"] == "safehouse_open":
			garage_ui.visible = true
			garage_ui.refresh()
		elif eco["kind"] == "spray":
			cops.clear()
		_show_banner(str(eco["kind"]).to_upper(), Color(0.35, 1.0, 0.56))
		return

	var nm := story.get_next_mission_id()
	if nm != "" and heist.state == HeistController.State.AVAILABLE:
		var mp3 := story.get_mission_world_pos(nm)
		if player_pos_m.distance_to(Vector2(mp3.x, mp3.z)) < 14.0:
			var m := StoryData.get_mission(nm)
			heist.start_heist(nm, mp3, int(m["payout"]), int(m["stars_on_loot"]), float(m.get("panic_timer", -1.0)), false)
			_play_mission_intro_cutscene(nm)
			if nm == "M3":
				story.active_stage = "m3_ruse"
				var br: Vector3 = MiniLeonidaLayout.get_story_landmarks()["m3_bridge"]
				_add_vehicle("veh_cash_van", Vector2(br.x, br.z), PI, false)
				_add_vehicle("veh_moto_cop", Vector2(br.x + 12, br.z - 4), PI, true)
				_add_vehicle("veh_moto_cop", Vector2(br.x + 12, br.z + 4), PI, true)
			elif nm == "M4":
				story.vault_teleported = true
				story.active_stage = "m4_tunnel"
				story.stage_timer = 8.0
				world.in_vault_mode = true
				player_pos_m = Vector2(1.5 * 256, 0.5 * 256)
			elif nm == "M5":
				story.active_stage = "m5_dump"
				story.stage_timer = 60.0
			elif nm == "M6":
				heist.reset_to_available()
				var gal: Vector3 = MiniLeonidaLayout.get_story_landmarks()["m6_gallery"]
				fake_cops = [
					{"pos": Vector2(gal.x - 6, gal.z + 5), "hp": 80.0, "fire_cd": 1.2},
					{"pos": Vector2(gal.x + 6, gal.z + 5), "hp": 80.0, "fire_cd": 1.5},
				]
				boss_active = true
				boss_phase = 1
				boss_max_hp = 420.0
				boss_hp = 420.0
				boss_pos_m = Vector2(4.40 * 256, 2.50 * 256)
			_refresh_gps_route()
			return

	for st in MiniLeonidaLayout.get_robbable_stores():
		if player_pos_m.distance_to(Vector2(st["pos"].x, st["pos"].z)) < 10.0 and not GameState.store_cooldowns.has(st["id"]):
			heist.start_heist(st["id"], st["pos"], int(st["payout"]), int(st["stars"]), -1.0, true)
			_show_banner("HOLD-UP: %s" % st["name"], Color(1.0, 0.62, 0.18))
			return
	for sj in MiniLeonidaLayout.get_side_jobs():
		if player_pos_m.distance_to(Vector2(sj["pos"].x, sj["pos"].z)) < 12.0 and side_jobs.active_job.is_empty():
			side_jobs.start_job(sj)
			_refresh_gps_route()
			return

	var gs3: Vector3 = MiniLeonidaLayout.get_story_landmarks()["smb_ghost_ship"]
	if player_pos_m.distance_to(Vector2(gs3.x, gs3.z)) < 44.0:
		if story.check_smb_ghost_ship(day_night.is_neon_night()):
			dialog.play_lines([
				{"speaker": "UNCLE BOB", "portrait": "uncle_bob", "text": "SS Meda Star's SOS on 4625 was a smuggler decoy beacon all along!", "color": Color(0.35, 1.0, 0.62)},
				{"speaker": "JASON", "portrait": "jason", "text": "No ghosts out here—just $7,500 in smugglers' crypto and a badge.", "color": Color(0.0, 0.94, 1.0)},
			])

func _fire_weapon() -> void:
	if _fire_cd > 0.0:
		return
	var w := GameState.active_weapon
	var spec: Dictionary = GameState.DEFAULT_WEAPONS.get(w, GameState.DEFAULT_WEAPONS["pistol"])
	if not bool(spec["infinite"]):
		if int(GameState.ammo.get(w, 0)) <= 0:
			GameState.active_weapon = "pistol"
			return
		GameState.ammo[w] = maxi(0, int(GameState.ammo[w]) - 1)
	_fire_cd = float(spec["rate"])
	RadioAudio.play_sfx("sfx_%s" % w, -6.0, randf_range(0.95, 1.06))
	_shake = minf(6.0, _shake + (2.5 if w == "shotgun" else 1.1))
	var mouse_w := _canvas.get_local_mouse_position() / PPM
	var dir := (mouse_w - player_pos_m).normalized()
	player_angle = dir.angle()
	var dmg := float(spec["dmg"])
	var spread := float(spec["spread"]) * (0.8 if GameState.active_protagonist == "jason" else 1.0)
	var hit_any := false

	for _i in range(int(spec["pellets"])):
		var rdir := dir.rotated(randf_range(-spread, spread))
		var end_m := player_pos_m + rdir * 38.0
		fx.add_tracer(player_pos_m * PPM + rdir * 8.0, end_m * PPM)
		for p in peds:
			if p["hp"] > 0.0 and _seg_circle_hit(player_pos_m, end_m, p["pos"], 1.3):
				p["hp"] -= dmg
				p["panic"] = 6.0
				hit_any = true
				fx.add_blood(p["pos"] * PPM)
				if p["hp"] <= 0.0:
					_register_kill(p["pos"], 50, "KO!")
		if not mission_guard.is_empty() and float(mission_guard["hp"]) > 0.0 and _seg_circle_hit(player_pos_m, end_m, mission_guard["pos"], 1.5):
			mission_guard["hp"] = float(mission_guard["hp"]) - dmg
			hit_any = true
			fx.add_blood((mission_guard["pos"] as Vector2) * PPM)
			if float(mission_guard["hp"]) <= 0.0:
				_register_kill(mission_guard["pos"], 120, "GUARD DOWN!")
				mission_guard = {}
		for gp in FactionManager.patrols:
			var gpos := Vector2(gp["pos"].x, gp["pos"].z)
			if float(gp["hp"]) > 0.0 and _seg_circle_hit(player_pos_m, end_m, gpos, 1.6):
				gp["hp"] = float(gp["hp"]) - dmg
				hit_any = true
				fx.add_blood(gpos * PPM)
				FactionManager.provoke_nearby(gp["pos"], 55.0)
				if float(gp["hp"]) <= 0.0:
					_register_kill(gpos, 100, "RIVAL KO!")
					gp["hp"] = 100.0
					gp["pos"] = MiniLeonidaLayout.chunk_center(gp["chunk"]) + Vector3(randf_range(-65, 65), 0.1, randf_range(-65, 65))
		for fc in fake_cops:
			if fc["hp"] > 0.0 and _seg_circle_hit(player_pos_m, end_m, fc["pos"], 1.8):
				fc["hp"] -= dmg
				hit_any = true
				fx.add_blood(fc["pos"] * PPM)
				if fc["hp"] <= 0.0:
					_register_kill(fc["pos"], 200, "FAKE COP!")
		for c in cops:
			if _seg_circle_hit(player_pos_m, end_m, c["pos"], 2.2):
				c["hp"] -= dmg
				hit_any = true
				if c["hp"] <= 0.0:
					_explode_at(c["pos"], 1.4)
					_register_kill(c["pos"], 150, "VCPD DOWN!")
				DispatchManager.register_crime(maxi(GameState.wanted_stars, 2), Vector3(player_pos_m.x, 0, player_pos_m.y))
		if boss_active and _seg_circle_hit(player_pos_m, end_m, boss_pos_m, 3.0):
			boss_hp -= dmg
			hit_any = true
			if boss_phase == 1 and boss_hp <= boss_max_hp * 0.35:
				boss_phase = 2
				boss_max_hp = 260.0
				boss_hp = 260.0
				_explode_at(boss_pos_m, 1.8)
				_show_banner("VANCE EXITS SUV!", Color(1.0, 0.35, 0.25))
			elif boss_phase == 2 and boss_hp <= 0.0:
				boss_active = false
				_explode_at(boss_pos_m, 2.2)
				story.complete_mission("M6")
				_play_mission_outro_cutscene("M6")
		for v in vehicles:
			if v == player_vehicle or v["exploded"]:
				continue
			if _seg_circle_hit(player_pos_m, end_m, v["pos"], 2.5):
				v["hp"] -= dmg
				hit_any = true
				fx.add_smoke(v["pos"] * PPM, Color(0.95, 0.90, 0.45, 0.8))
				if v["hp"] <= 0.0:
					_explode_vehicle(v)
	fake_cops = fake_cops.filter(func(f): return f["hp"] > 0.0)
	if hit_any or GameState.active_mission_id != "":
		if story.active_stage == "m3_ruse":
			story.resolve_m3_approach(false)
		else:
			DispatchManager.register_crime(maxi(GameState.wanted_stars, 1), Vector3(player_pos_m.x, 0, player_pos_m.y))

func _seg_circle_hit(a: Vector2, b: Vector2, c: Vector2, r: float) -> bool:
	var ab := b - a
	var t := clampf((c - a).dot(ab) / maxf(ab.length_squared(), 0.001), 0.0, 1.0)
	return (a + ab * t).distance_to(c) <= r

func _register_kill(pos_m: Vector2, cash_rew: int, label: String) -> void:
	GameState.add_cash(cash_rew)
	_add_combo(cash_rew, pos_m, label)
	if frenzy_timer > 0.0:
		frenzy_kills += 1
		if frenzy_kills >= frenzy_goal:
			var bonus := 1500 * combo_mult
			GameState.add_cash(bonus)
			_show_banner("FRENZY DONE! +$%d" % bonus, Color(1.0, 0.92, 0.25))
			RadioAudio.play_sfx("sfx_mission_pass")
			frenzy_timer = 0.0

func _explode_vehicle(v: Dictionary) -> void:
	if v["exploded"]:
		return
	v["exploded"] = true
	v["speed"] = 0.0
	_explode_at(v["pos"], 2.0)
	if player_vehicle == v:
		player_vehicle = null
		ai_getaway_driving = false
		_take_player_damage(45.0)
	for other in vehicles:
		if other != v and not other["exploded"] and (other["pos"] as Vector2).distance_to(v["pos"]) < 10.0:
			other["hp"] -= 95.0
			if other["hp"] <= 0.0:
				_explode_vehicle(other)

func _explode_at(pos_m: Vector2, scale_f: float = 1.6) -> void:
	fx.add_explosion(pos_m * PPM, scale_f)
	RadioAudio.play_sfx("sfx_explosion", -3.0)
	_shake = minf(9.0, _shake + 6.0)
	for p in peds:
		if (p["pos"] as Vector2).distance_to(pos_m) < 10.0:
			p["hp"] = 0.0
			fx.add_blood(p["pos"] * PPM)

func _take_player_damage(amount: float) -> void:
	GameState.hp -= amount
	_shake = minf(7.0, _shake + 3.0)
	if GameState.hp <= 0.0:
		var res := GameState.reset_on_fail()
		player_vehicle = null
		ai_getaway_driving = false
		player_pos_m = Vector2(res["respawn"].x, res["respawn"].z)
		cops.clear()
		fake_cops.clear()
		mission_clerk = {}
		mission_guard = {}
		_heli_telegraph_t = 0.0
		heist.reset_to_available()
		_show_banner("WASTED! -$%d" % res["penalty"], Color(1.0, 0.22, 0.28))
		RadioAudio.play_sfx("sfx_fail_sting")

func _process(delta: float) -> void:
	GameState.ui_modal_open = (not GameState.is_game_started) or dialog.active or world_map.visible or journal_ui.visible or garage_ui.visible or ending_ui.visible
	banner_timer = maxf(0.0, banner_timer - delta)
	_fire_cd = maxf(0.0, _fire_cd - delta)
	_dodge_cd = maxf(0.0, _dodge_cd - delta)
	_screech_cd = maxf(0.0, _screech_cd - delta)
	_crash_cd = maxf(0.0, _crash_cd - delta)
	_wake_cd = maxf(0.0, _wake_cd - delta)
	_laser_alarm_cd = maxf(0.0, _laser_alarm_cd - delta)
	if combo_timer > 0.0:
		combo_timer -= delta
		if combo_timer <= 0.0:
			combo_mult = 1
	if frenzy_timer > 0.0:
		frenzy_timer = maxf(0.0, frenzy_timer - delta)
	fx.tick(delta)

	if not GameState.is_game_started or GameState.is_paused or dialog.active:
		_canvas.queue_redraw()
		return

	if GameState.weather_state == "TROPICAL_STORM":
		_thunder_cd -= delta
		if _thunder_cd <= 0.0:
			_thunder_cd = randf_range(6.0, 11.0)
			fx.trigger_lightning()
			RadioAudio.play_sfx("sfx_thunder", -8.0)

	_update_player(delta)
	_update_vehicles_and_traffic(delta)
	_resolve_vehicle_collisions()
	_update_peds(delta)
	_update_cops_and_boss(delta)
	_check_pickups()

	# M5 Laser grid check
	if story.active_stage == "m5_dump" and story.laser_on and _laser_alarm_cd <= 0.0:
		var lm5: Vector3 = MiniLeonidaLayout.get_story_landmarks()["m5_mansion"]
		if player_pos_m.distance_to(Vector2(lm5.x, lm5.z)) < 12.0:
			_laser_alarm_cd = 3.0
			DispatchManager.register_crime(3, Vector3(player_pos_m.x, 0, player_pos_m.y))
			RadioAudio.play_sfx("sfx_static_glitch")
			_show_banner("LASER TRIPPED! 3*!", Color(1.0, 0.22, 0.28))

	var p3 := Vector3(player_pos_m.x, 0, player_pos_m.y)
	heist.tick(delta, p3, Vector3(partner_pos_m.x, 0, partner_pos_m.y), Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT))
	side_jobs.tick(delta, p3)
	var cop_pos3: Array = []
	var cop_fwd3: Array = []
	for c in cops:
		cop_pos3.append(Vector3(c["pos"].x, 0, c["pos"].y))
		cop_fwd3.append(Vector3(cos(c["angle"]), 0, sin(c["angle"])))
	DispatchManager.update_wanted_logic(delta, p3, player_vehicle["domain"] if player_vehicle != null else "land", cop_pos3, cop_fwd3)

	_nav_refresh_cd -= delta
	if _nav_refresh_cd <= 0.0:
		_nav_refresh_cd = 0.35
		_refresh_gps_route()

	world_map.player_pos_override = player_pos_m
	world_map.player_angle_override = player_angle
	world_map.active_nav_label = _nav_label
	world_map.active_nav_pos = Vector3(_nav_target.x, 0.0, _nav_target.y)
	world_map.active_nav_color = _nav_color

	# Forward look-ahead camera
	var desired_look := Vector2.ZERO
	var target_zoom := 1.0
	if player_vehicle != null:
		var spd: float = float(player_vehicle["speed"])
		var max_spd: float = maxf(float(player_vehicle["max_speed"]), 1.0)
		var spd_ratio := clampf(absf(spd) / max_spd, 0.0, 1.0)
		var vel_v: Vector2 = player_vehicle["vel"]
		var lead_dir := (vel_v.normalized() if vel_v.length() > 3.5 else Vector2.from_angle(float(player_vehicle["angle"])))
		var look_dist := lerpf(30.0, 112.0, spd_ratio)
		if player_vehicle["domain"] == "air":
			look_dist *= 1.25
			target_zoom = 0.60
		elif player_vehicle["domain"] == "water":
			target_zoom = 0.74
		else:
			target_zoom = lerpf(0.94, 0.70, spd_ratio)
		desired_look = lead_dir * look_dist
	else:
		var lead_foot := player_vel.normalized() if player_vel.length() > 1.0 else Vector2.from_angle(player_angle)
		desired_look = lead_foot * (38.0 if player_vel.length() > 1.0 else 22.0)
	_cam_look = _cam_look.lerp(desired_look, minf(1.0, delta * 4.2))
	cam.zoom = cam.zoom.lerp(Vector2(target_zoom, target_zoom), minf(1.0, delta * 5.0))
	_shake = maxf(0.0, _shake - delta * 18.0)
	cam.position = player_pos_m * PPM + _cam_look + Vector2(randf_range(-1, 1), randf_range(-1, 1)) * _shake
	world.cam_center_px = cam.position
	_canvas.queue_redraw()

func _update_player(delta: float) -> void:
	if GameState.ui_modal_open:
		return
	var ix := Input.get_axis("move_left", "move_right")
	var iy := Input.get_axis("move_up", "move_down")
	var hb := Input.is_action_pressed("handbrake")

	if player_vehicle != null:
		var v: Dictionary = player_vehicle
		var throttle := -iy
		var steer := ix
		if ai_getaway_driving:
			var vpos: Vector2 = v["pos"]
			var target_pt := _nav_target if _nav_label != "" else (vpos + Vector2.from_angle(float(v["angle"])) * 60.0)
			if _gps_points.size() >= 2:
				target_pt = Vector2(_gps_points[1].x, _gps_points[1].z)
			elif GameState.wanted_stars > 0 and not cops.is_empty():
				var near_c: Vector2 = cops[0]["pos"]
				target_pt = vpos + (vpos - near_c).normalized() * 75.0
			var desired_dir := (target_pt - vpos).normalized()
			var fwd_probe := vpos + Vector2.from_angle(float(v["angle"])) * 11.0
			var blocked := world.resolve_circle_building_collision(fwd_probe, 3.0).distance_to(fwd_probe) > 0.2 or MiniLeonidaLayout.is_drivable_surface(Vector3(fwd_probe.x, 0, fwd_probe.y)) == "water"
			if blocked:
				var left_probe := vpos + Vector2.from_angle(float(v["angle"]) - 0.85) * 11.0
				var left_ok := world.resolve_circle_building_collision(left_probe, 3.0).distance_to(left_probe) < 0.2 and MiniLeonidaLayout.is_drivable_surface(Vector3(left_probe.x, 0, left_probe.y)) != "water"
				desired_dir = Vector2.from_angle(float(v["angle"]) + (-1.1 if left_ok else 1.1))
			var ang_diff := wrapf(desired_dir.angle() - float(v["angle"]), -PI, PI)
			steer = clampf(ang_diff * 2.4, -1.0, 1.0)
			throttle = 0.75
			hb = false
		var dom: String = v["domain"]
		if dom == "air":
			if hb:
				v["speed"] = maxf(0.0, float(v["speed"]) - 18.0 * delta)
				v["alt"] = maxf(0.0, float(v["alt"]) - 12.0 * delta)
			elif absf(throttle) > 0.1:
				v["speed"] = clampf(float(v["speed"]) + throttle * float(v["accel"]) * delta, -8.0, float(v["max_speed"]))
				if v["model"] == "veh_heli" or float(v["speed"]) > 10.0:
					v["alt"] = minf(26.0, float(v["alt"]) + 12.0 * delta)
			else:
				v["speed"] = float(v["speed"]) * maxf(0.0, 1.0 - 1.2 * delta)
			v["angle"] = float(v["angle"]) + steer * float(v["turn"]) * delta
			var wind := weather.get_wind_drift("air")
			v["vel"] = Vector2.from_angle(float(v["angle"])) * float(v["speed"]) + Vector2(wind.x, wind.z)
			v["pos"] = (v["pos"] as Vector2) + (v["vel"] as Vector2) * delta
		else:
			if absf(throttle) > 0.05:
				v["speed"] = clampf(float(v["speed"]) + throttle * float(v["accel"]) * delta, -float(v["max_speed"]) * 0.4, float(v["max_speed"]))
			else:
				v["speed"] = float(v["speed"]) * maxf(0.0, 1.0 - 2.6 * delta)
			if absf(float(v["speed"])) > 0.4 or dom == "water":
				var rev := -1.0 if float(v["speed"]) < -0.5 else 1.0
				v["angle"] = float(v["angle"]) + steer * float(v["turn"]) * clampf(absf(float(v["speed"])) / 9.0, 0.28, 1.0) * rev * delta
			var fwd := Vector2.from_angle(float(v["angle"]))
			var grip := (2.0 if hb else 7.8) * weather.get_land_grip_mult()
			var target_vel: Vector2 = fwd * float(v["speed"])
			v["vel"] = (v["vel"] as Vector2).lerp(target_vel, minf(1.0, grip * delta))
			if dom == "water" and absf(float(v["speed"])) > 4.0 and _wake_cd <= 0.0:
				_wake_cd = 0.09
				fx.add_wake(((v["pos"] as Vector2) - fwd * 2.5) * PPM, float(v["angle"]))
			if dom == "land" and (hb or absf((v["vel"] as Vector2).dot(fwd.orthogonal())) > 4.5) and absf(float(v["speed"])) > 8.0:
				var rear: Vector2 = (v["pos"] as Vector2) - fwd * 2.0
				fx.add_skid((rear + fwd.orthogonal() * 0.9) * PPM, (rear - fwd * 0.6 + fwd.orthogonal() * 0.9) * PPM)
				fx.add_skid((rear - fwd.orthogonal() * 0.9) * PPM, (rear - fwd * 0.6 - fwd.orthogonal() * 0.9) * PPM)
				fx.add_smoke(rear * PPM)
				if _screech_cd <= 0.0:
					_screech_cd = 0.45
					RadioAudio.play_sfx("sfx_screech", -12.0)
			for r in MiniLeonidaLayout.get_stunt_ramps():
				if dom == "land" and absf(float(v["speed"])) > 16.0 and (v["pos"] as Vector2).distance_to(Vector2(r["pos"].x, r["pos"].z)) < 5.5:
					if not (r["id"] in GameState.completed_stunts):
						GameState.completed_stunts.append(r["id"])
						GameState.add_cash(int(r["reward"]))
						RadioAudio.play_sfx("sfx_stunt")
						_add_combo(int(r["reward"]), v["pos"], "STUNT!")
			var next_pos: Vector2 = (v["pos"] as Vector2) + (v["vel"] as Vector2) * delta
			var ns := MiniLeonidaLayout.is_drivable_surface(Vector3(next_pos.x, 0, next_pos.y))
			if dom == "land" and ns == "water":
				v["speed"] = float(v["speed"]) * -0.2
				RadioAudio.play_sfx("sfx_crash", -9.0)
			elif dom == "water" and ns in ["land", "bridge"]:
				v["speed"] = float(v["speed"]) * -0.2
			else:
				v["pos"] = world.resolve_circle_building_collision(next_pos, 2.2)
		v["pos"].x = clampf(v["pos"].x, 10.0, MiniLeonidaLayout.WORLD_SIZE - 10.0)
		v["pos"].y = clampf(v["pos"].y, 10.0, MiniLeonidaLayout.WORLD_SIZE - 10.0)
		player_pos_m = v["pos"]
		partner_pos_m = player_pos_m + Vector2(-2.5, 2.0)
		if not ai_getaway_driving:
			player_angle = float(v["angle"])
		if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			_fire_weapon()
		return

	if _parachuting:
		_alt_m = maxf(0.0, _alt_m - 9.0 * delta)
		player_pos_m += Vector2(ix, iy).normalized() * 11.0 * delta
		if _alt_m <= 0.1:
			_parachuting = false
		return

	var spd := 9.2 if GameState.active_protagonist == "lucia" else 8.4
	var mv := Vector2(ix, iy)
	if Input.is_action_just_pressed("handbrake") and _dodge_cd <= 0.0:
		_dodge_dir = mv.normalized() if mv.length() > 0.1 else Vector2.from_angle(player_angle)
		_dodge_t = 0.22
		_dodge_cd = 0.85
	if _dodge_t > 0.0:
		_dodge_t -= delta
		player_vel = _dodge_dir * (spd * 2.0)
	else:
		player_vel = mv.normalized() * spd if mv.length() > 0.1 else Vector2.ZERO
	if player_vel.length() > 0.5:
		_walk_anim += delta * 10.0
	var np := world.resolve_circle_building_collision(player_pos_m + player_vel * delta, 1.0)
	if MiniLeonidaLayout.is_drivable_surface(Vector3(np.x, 0, np.y)) != "water" or world.in_vault_mode:
		player_pos_m = np
	var aim := (_canvas.get_local_mouse_position() / PPM) - player_pos_m
	if aim.length() > 0.3:
		player_angle = aim.angle()
	var dp := player_pos_m - partner_pos_m
	if dp.length() > 4.2:
		partner_pos_m += dp.normalized() * minf(dp.length(), spd * 0.9 * delta)
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_fire_weapon()

func _update_vehicles_and_traffic(delta: float) -> void:
	for v in vehicles:
		if v["exploded"]:
			continue
		if float(v["hp"]) < float(v["max_hp"]) * 0.45 and randf() < 0.25:
			fx.add_smoke((v["pos"] as Vector2) * PPM, Color(0.16, 0.14, 0.16, 0.7))
		if v["ai"] and v != player_vehicle:
			v["turn_cd"] = maxf(0.0, float(v.get("turn_cd", 0.0)) - delta)
			var pos_v: Vector2 = v["pos"]
			# Smooth intersection turning along chunk cross-roads
			if float(v["turn_cd"]) <= 0.0 and absf(fmod(pos_v.x, 256.0) - 128.0) < 4.5 and absf(fmod(pos_v.y, 256.0) - 128.0) < 4.5:
				v["turn_cd"] = 4.0
				if randf() < 0.45:
					var turn_ang: float = float(v["angle"]) + (PI * 0.5 if randf() < 0.5 else -PI * 0.5)
					var tp: Vector2 = pos_v + Vector2.from_angle(turn_ang) * 16.0
					if MiniLeonidaLayout.is_drivable_surface(Vector3(tp.x, 0, tp.y)) != "water":
						v["angle"] = turn_ang
			var vel_ai := Vector2.from_angle(float(v["angle"])) * 9.5
			v["vel"] = vel_ai
			v["speed"] = 9.5
			var np: Vector2 = pos_v + vel_ai * delta
			var ns := MiniLeonidaLayout.is_drivable_surface(Vector3(np.x, 0, np.y))
			if ns == "water" or world.resolve_circle_building_collision(np, 2.5).distance_to(np) > 0.2:
				v["angle"] = float(v["angle"]) + PI * 0.5
			else:
				v["pos"] = np
			if (v["pos"] as Vector2).distance_to(player_pos_m) > 190.0:
				var lane := _pick_road_lane_near(player_pos_m)
				v["pos"] = lane["pos"]
				v["angle"] = lane["angle"]

func _resolve_vehicle_collisions() -> void:
	var n := vehicles.size()
	for i in range(n):
		var a: Dictionary = vehicles[i]
		if a["domain"] == "air" and float(a["alt"]) > 3.0:
			continue
		for j in range(i + 1, n):
			var b: Dictionary = vehicles[j]
			if b["domain"] == "air" and float(b["alt"]) > 3.0:
				continue
			var diff: Vector2 = (b["pos"] as Vector2) - (a["pos"] as Vector2)
			var dist := diff.length()
			if dist > 0.01 and dist < 3.8:
				var normal := diff / dist
				var overlap := (3.8 - dist) * 0.5
				a["pos"] = (a["pos"] as Vector2) - normal * overlap
				b["pos"] = (b["pos"] as Vector2) + normal * overlap
				var va_v: Vector2 = a["vel"] if (a["vel"] as Vector2).length() > 0.1 else Vector2.from_angle(float(a["angle"])) * float(a["speed"])
				var vb_v: Vector2 = b["vel"] if (b["vel"] as Vector2).length() > 0.1 else Vector2.from_angle(float(b["angle"])) * float(b["speed"])
				var rel := va_v - vb_v
				var impact := rel.length()
				if impact > 5.0:
					# Elastic bounce impulse along collision normal
					var j_imp := maxf(impact * 0.55, 3.5)
					a["vel"] = va_v - normal * j_imp
					b["vel"] = vb_v + normal * j_imp
					a["speed"] = float((a["vel"] as Vector2).dot(Vector2.from_angle(float(a["angle"]))))
					b["speed"] = float((b["vel"] as Vector2).dot(Vector2.from_angle(float(b["angle"]))))
					a["hp"] = float(a["hp"]) - impact * 0.65
					b["hp"] = float(b["hp"]) - impact * 0.65
					if _crash_cd <= 0.0:
						_crash_cd = 0.22
						RadioAudio.play_sfx("sfx_crash", -8.0)
						_shake = minf(6.0, _shake + 2.2)
						fx.add_smoke(((a["pos"] as Vector2) + (b["pos"] as Vector2)) * 0.5 * PPM, Color(1.0, 0.85, 0.35, 0.9))
					if float(a["hp"]) <= 0.0 and not a["exploded"]:
						_explode_vehicle(a)
					if float(b["hp"]) <= 0.0 and not b["exploded"]:
						_explode_vehicle(b)

func _update_peds(delta: float) -> void:
	for p in peds:
		if float(p["hp"]) <= 0.0:
			p["pos"] = player_pos_m + Vector2(randf_range(-110, 110), randf_range(-80, 80))
			p["hp"] = 30.0
			p["panic"] = 0.0
			continue
		p["turn_t"] = float(p["turn_t"]) - delta
		if float(p["turn_t"]) <= 0.0:
			p["turn_t"] = randf_range(2.0, 5.5)
			p["dir"] = (p["dir"] as Vector2).rotated(randf_range(-1.4, 1.4))
		var spd := 6.5 if float(p["panic"]) > 0.0 else 2.2
		p["panic"] = maxf(0.0, float(p["panic"]) - delta)
		var np: Vector2 = world.resolve_circle_building_collision((p["pos"] as Vector2) + (p["dir"] as Vector2) * spd * delta, 0.6)
		if MiniLeonidaLayout.is_drivable_surface(Vector3(np.x, 0, np.y)) != "water":
			p["pos"] = np
		if player_vehicle != null and absf(float(player_vehicle["speed"])) > 9.0 and (p["pos"] as Vector2).distance_to(player_pos_m) < 2.6:
			p["hp"] = 0.0
			fx.add_blood((p["pos"] as Vector2) * PPM)
			RadioAudio.play_sfx("sfx_crash", -8.0)
			_register_kill(p["pos"], 40, "SPLAT!")
			DispatchManager.register_crime(1, Vector3(player_pos_m.x, 0, player_pos_m.y))
		if (p["pos"] as Vector2).distance_to(player_pos_m) > 125.0:
			p["pos"] = player_pos_m + Vector2(randf_range(-90, 90), randf_range(-70, 70))

func _update_cops_and_boss(delta: float) -> void:
	_cop_spawn_cd -= delta
	if _cop_spawn_cd <= 0.0 and GameState.wanted_stars > 0 and cops.size() < mini(6, GameState.wanted_stars + 1):
		_cop_spawn_cd = 2.0
		var ang := randf() * TAU
		var cp := player_pos_m + Vector2.from_angle(ang) * 58.0
		var p_dom: String = str(player_vehicle["domain"]) if player_vehicle != null else "land"
		var p_surf := MiniLeonidaLayout.is_drivable_surface(Vector3(player_pos_m.x, 0, player_pos_m.y))
		var is_boat := GameState.wanted_stars >= 3 and (p_dom == "water" or p_surf in ["water", "swamp"])
		var kind := "veh_speedboat" if is_boat else ("veh_swat_van" if GameState.wanted_stars >= 4 else ("veh_suv" if GameState.wanted_stars >= 3 else "veh_police"))
		cops.append({"pos": cp, "angle": 0.0, "model": kind, "hp": 110.0, "fire_cd": 1.4, "tint": Color(0.22, 0.42, 0.92) if is_boat else Color.WHITE})
	cops = cops.filter(func(c): return float(c["hp"]) > 0.0)
	for c in cops:
		var d: Vector2 = player_pos_m - (c["pos"] as Vector2)
		if d.length() > 4.0:
			c["angle"] = d.angle()
			c["pos"] = world.resolve_circle_building_collision((c["pos"] as Vector2) + d.normalized() * 14.5 * delta, 2.0)
			if c["model"] == "veh_speedboat" and randf() < 0.25:
				fx.add_wake(((c["pos"] as Vector2) - Vector2.from_angle(float(c["angle"])) * 2.4) * PPM, float(c["angle"]))
		c["fire_cd"] = float(c["fire_cd"]) - delta
		if float(c["fire_cd"]) <= 0.0 and d.length() < 30.0 and GameState.wanted_stars >= 2:
			c["fire_cd"] = 1.6
			fx.add_tracer((c["pos"] as Vector2) * PPM, player_pos_m * PPM, Color(1.0, 0.4, 0.4))
			_take_player_damage(4.0 + GameState.wanted_stars)
		# Rival gang skirmish tracers vs VCPD!
		for gp in FactionManager.patrols:
			var gpos := Vector2(gp["pos"].x, gp["pos"].z)
			if (c["pos"] as Vector2).distance_to(gpos) < 34.0 and randf() < 0.04:
				gp["hostile"] = true
				fx.add_tracer((c["pos"] as Vector2) * PPM, gpos * PPM, Color(1.0, 0.65, 0.20))
				fx.add_tracer(gpos * PPM, (c["pos"] as Vector2) * PPM, Color(1.0, 0.35, 0.22))

	# Hostile rival gangs return fire on player
	for gp in FactionManager.patrols:
		if bool(gp.get("hostile", false)):
			var gpos := Vector2(gp["pos"].x, gp["pos"].z)
			if gpos.distance_to(player_pos_m) < 28.0 and randf() < 0.018:
				fx.add_tracer(gpos * PPM, player_pos_m * PPM, Color(1.0, 0.58, 0.18))
				_take_player_damage(3.0)

	# 4★-5★ Police Helicopter red telegraph -> live burst shot
	if _heli_telegraph_t > 0.0:
		_heli_telegraph_t = maxf(0.0, _heli_telegraph_t - delta)
		if _heli_telegraph_t == 0.0 and DispatchManager.heli_active:
			var hp2 := Vector2(DispatchManager.active_heli_pos.x, DispatchManager.active_heli_pos.z)
			fx.add_tracer(hp2 * PPM, _heli_telegraph_pos * PPM, Color(1.0, 0.24, 0.24))
			RadioAudio.play_sfx("sfx_smg", -8.0, 0.85)
			if player_pos_m.distance_to(_heli_telegraph_pos) < 7.0:
				_take_player_damage(9.0)

	# Mission guard defends clerk once loot/alarm starts
	if not mission_guard.is_empty() and float(mission_guard["hp"]) > 0.0:
		if heist.state == HeistController.State.GRAB_CASH or GameState.wanted_stars > 0:
			mission_guard["fire_cd"] = float(mission_guard["fire_cd"]) - delta
			var gd: Vector2 = player_pos_m - (mission_guard["pos"] as Vector2)
			if float(mission_guard["fire_cd"]) <= 0.0 and gd.length() < 26.0:
				mission_guard["fire_cd"] = 1.4
				fx.add_tracer((mission_guard["pos"] as Vector2) * PPM, player_pos_m * PPM, Color(1.0, 0.78, 0.25))
				_take_player_damage(4.0)

	for fc in fake_cops:
		fc["fire_cd"] = float(fc["fire_cd"]) - delta
		var fd: Vector2 = player_pos_m - (fc["pos"] as Vector2)
		if float(fc["fire_cd"]) <= 0.0 and fd.length() < 28.0:
			fc["fire_cd"] = 1.5
			fx.add_tracer((fc["pos"] as Vector2) * PPM, player_pos_m * PPM, Color(0.85, 0.35, 1.0))
			_take_player_damage(5.0)

	if boss_active:
		var d := player_pos_m - boss_pos_m
		if d.length() > 6.0:
			boss_pos_m += d.normalized() * (12.0 if boss_phase == 1 else 6.0) * delta
		boss_fire_cd -= delta
		if boss_fire_cd <= 0.0 and d.length() < 32.0:
			boss_fire_cd = 1.1
			fx.add_tracer(boss_pos_m * PPM, player_pos_m * PPM, Color(1.0, 0.2, 0.2))
			_take_player_damage(8.0)

func _check_pickups() -> void:
	for tw in MiniLeonidaLayout.get_signal_towers():
		if not (tw["id"] in GameState.collected_towers) and player_pos_m.distance_to(Vector2(tw["pos"].x, tw["pos"].z)) < 5.0:
			side_jobs.collect_pickup(tw["id"], "tower", int(tw["reward"]))
			_add_combo(500, player_pos_m, "TOWER!")
	for st in MiniLeonidaLayout.get_stashes():
		if not (st["id"] in GameState.collected_stashes) and player_pos_m.distance_to(Vector2(st["pos"].x, st["pos"].z)) < 4.5:
			side_jobs.collect_pickup(st["id"], "stash", int(st["reward"]))
			_add_combo(400, player_pos_m, "STASH!")
	var cases: Array = MiniLeonidaLayout.get_story_landmarks()["sma_cases"]
	for i in range(cases.size()):
		if not (i in GameState.sm_a_cases) and player_pos_m.distance_to(Vector2(cases[i].x, cases[i].z)) < 4.5:
			story.check_sma_case(i)
			if GameState.sm_a_done:
				dialog.play_lines([
					{"speaker": "JANE VESPER [LOG]", "portrait": "jane_vesper", "text": "Three unlabelled suitcases, zero fingerprints—just the cipher 4625 stitched inside.", "color": Color(0.92, 0.82, 0.58)},
					{"speaker": "LUCIA", "portrait": "lucia", "text": "Plus $5,000 and Vesper's vintage trench coat. Check Garage [G], Jason.", "color": Color(1.0, 0.34, 0.72)},
				])

func _get_active_nav_info() -> Dictionary:
	if _manual_gps_active:
		var mt := Vector2(_manual_gps_target.x, _manual_gps_target.z)
		if player_pos_m.distance_to(mt) < 16.0:
			_manual_gps_active = false
		else:
			return {"pos": mt, "label": "GPS PIN", "color": Color(1.0, 0.92, 0.22)}
	if boss_active:
		return {"pos": boss_pos_m, "label": "CAPT. VANCE", "color": Color(1.0, 0.20, 0.28)}
	if story.active_stage == "m4_tunnel":
		var vp: Vector3 = MiniLeonidaLayout.get_story_landmarks()["m4_vault"]
		return {"pos": Vector2(vp.x, vp.z + 10.0), "label": "VAULT EXIT", "color": Color(0.0, 0.96, 1.0)}
	if story.active_stage == "m5_dump":
		var dp: Vector3 = MiniLeonidaLayout.get_story_landmarks()["m5_dumpster"]
		return {"pos": Vector2(dp.x, dp.z), "label": "DUMP EVIDENCE", "color": Color(1.0, 0.62, 0.15)}
	if not side_jobs.checkpoints.is_empty():
		var cp: Vector3 = side_jobs.checkpoints[0]
		return {"pos": Vector2(cp.x, cp.z), "label": "CHECKPOINT", "color": Color(0.68, 0.35, 1.0)}
	if heist.state == HeistController.State.ESCAPE_WANTED and GameState.wanted_stars <= 3:
		var best_sp := Vector2.ZERO
		var best_d := INF
		for sp in MiniLeonidaLayout.get_spray_shops():
			var sv := Vector2(sp["pos"].x, sp["pos"].z)
			var d := player_pos_m.distance_to(sv)
			if d < best_d:
				best_d = d
				best_sp = sv
		if best_d < INF:
			return {"pos": best_sp, "label": "SPRAY & PAY", "color": Color(1.0, 0.92, 0.28)}
	elif heist.state == HeistController.State.RETURN_SAFEHOUSE:
		var sh := GameState.get_nearest_safehouse_pos(Vector3(player_pos_m.x, 0, player_pos_m.y))
		return {"pos": Vector2(sh["pos"].x, sh["pos"].z), "label": "SAFE HOUSE", "color": Color(0.24, 1.0, 0.48)}
	elif heist.state in [HeistController.State.APPROACH, HeistController.State.INTIMIDATE_CLERK, HeistController.State.GRAB_CASH]:
		var lbl := "LOOT!" if heist.state == HeistController.State.GRAB_CASH else ("INTIMIDATE" if heist.state == HeistController.State.INTIMIDATE_CLERK else heist.current_id)
		return {"pos": Vector2(heist.target_pos.x, heist.target_pos.z), "label": lbl, "color": Color(1.0, 0.34, 0.72)}
	var nm := story.get_next_mission_id()
	if nm != "":
		var mp3 := story.get_mission_world_pos(nm)
		var m := StoryData.get_mission(nm)
		return {"pos": Vector2(mp3.x, mp3.z), "label": "%s %s" % [nm, m.get("title", "")], "color": Color(1.0, 0.20, 0.68)}
	return {}

func _refresh_gps_route() -> void:
	var info := _get_active_nav_info()
	if info.is_empty():
		_nav_label = ""
		_gps_points.clear()
		world_map.gps_points = _gps_points
		return
	_nav_target = info["pos"]
	_nav_label = info["label"]
	_nav_color = info["color"]
	var mode := "water" if (player_vehicle != null and player_vehicle["domain"] == "water") else "land"
	_gps_points = GpsRouter.compute_route(Vector3(player_pos_m.x, 0, player_pos_m.y), Vector3(_nav_target.x, 0, _nav_target.y), mode)
	world_map.gps_points = _gps_points

func _compass_dir(v: Vector2) -> String:
	var ang := rad_to_deg(v.angle())
	if ang >= -22.5 and ang < 22.5: return "E"
	if ang >= 22.5 and ang < 67.5: return "SE"
	if ang >= 67.5 and ang < 112.5: return "S"
	if ang >= 112.5 and ang < 157.5: return "SW"
	if ang >= -67.5 and ang < -22.5: return "NE"
	if ang >= -112.5 and ang < -67.5: return "N"
	if ang >= -157.5 and ang < -112.5: return "NW"
	return "W"

func get_pager_text() -> String:
	var dist_tag := ""
	if _nav_label != "":
		var dv := _nav_target - player_pos_m
		dist_tag = "  [%s %dM]" % [_compass_dir(dv), int(dv.length())]
	var obj := heist.get_objective_text()
	if obj != "":
		return obj + dist_tag
	if story.active_stage == "m3_ruse":
		return "[F] RED FLARE (0*) OR SHOOT" + dist_tag
	if story.active_stage == "m4_tunnel":
		return "HOLD TUNNEL %.0fS [E] EXIT" % story.stage_timer + dist_tag
	if story.active_stage == "m5_dump":
		return "DUMP EVIDENCE %dS" % int(story.stage_timer) + dist_tag
	var nm := story.get_next_mission_id()
	if nm != "":
		return "%s: %s%s" % [nm, StoryData.get_mission(nm)["title"], dist_tag]
	return "FREE ROAM - [F]FRENZY [G]GARAGE [M]MAP"

func get_prompt_text() -> String:
	if player_vehicle != null:
		return "[E] EXIT / CHUTE" if (player_vehicle["domain"] == "air" and float(player_vehicle["alt"]) > 4.0) else "[E] EXIT %s  [Q] AI DRIVE" % player_vehicle["name"]
	for v in vehicles:
		if not v["exploded"] and player_pos_m.distance_to(v["pos"]) < 6.0:
			return "[E] JACK %s" % v["name"]
	var nm := story.get_next_mission_id()
	if nm != "":
		var mp3 := story.get_mission_world_pos(nm)
		if player_pos_m.distance_to(Vector2(mp3.x, mp3.z)) < 14.0:
			return "[E] START %s - %s" % [nm, StoryData.get_mission(nm)["title"]]
	return ""

class _WorldCanvas extends Node2D:
	var m
	func _init(owner_main) -> void:
		m = owner_main
	func _draw() -> void:
		var cam_px: Vector2 = m.cam.position
		var half_px: Vector2 = Vector2(360, 220) / m.cam.zoom
		var neon_f := 1.4 if (m.day_night.is_neon_night() or GameState.weather_state == "TROPICAL_STORM") else (0.7 if GameState.time_of_day >= 0.55 else 0.05)

		m.world.draw_ground_layer(self, cam_px, half_px)

		# GPS route polyline + moving chevrons on asphalt/water
		if m._gps_points.size() >= 2:
			var pts := PackedVector2Array()
			for gp in m._gps_points:
				pts.append(Vector2(gp.x, gp.z) * PPM)
			draw_polyline(pts, Color(0.0, 0.0, 0.0, 0.45), 6.0)
			draw_polyline(pts, Color(1.0, 0.92, 0.22, 0.85), 3.0)
			var anim_off := fmod(Time.get_ticks_msec() * 0.08, 48.0)
			for si in range(pts.size() - 1):
				var a: Vector2 = pts[si]
				var b: Vector2 = pts[si + 1]
				var seg := b - a
				var slen := seg.length()
				if slen < 12.0:
					continue
				var sdir := seg / slen
				var d := anim_off
				while d < slen - 10.0:
					var cp := a + sdir * d
					var orth := sdir.orthogonal()
					draw_polyline(PackedVector2Array([cp - sdir * 6 - orth * 6, cp + sdir * 4, cp - sdir * 6 + orth * 6]), Color(1.0, 1.0, 0.65), 2.0)
					d += 48.0

		# M5 Mansion laser grid (blinks every 2.2s)
		if m.story.active_stage == "m5_dump":
			var lm5: Vector3 = MiniLeonidaLayout.get_story_landmarks()["m5_mansion"]
			var lp5 := Vector2(lm5.x, lm5.z) * PPM
			var lcol := Color(1.0, 0.12, 0.22, 0.9) if m.story.laser_on else Color(1.0, 0.2, 0.2, 0.18)
			for oy in [-40, -16, 12, 36]:
				draw_line(lp5 + Vector2(-72, oy), lp5 + Vector2(72, oy), lcol, 2.0)

		# Active destination beacon
		if m._nav_label != "":
			var tp: Vector2 = m._nav_target * PPM
			var pr := 26.0 + sin(Time.get_ticks_msec() * 0.008) * 6.0
			draw_arc(tp, pr, 0, TAU, 24, m._nav_color, 3.0)
			if m._font_world != null:
				var tw := str(m._nav_label).length() * 6 + 10
				draw_rect(Rect2(tp - Vector2(tw * 0.5, 42), Vector2(tw, 13)), Color(0.05, 0.02, 0.10, 0.9), true)
				draw_rect(Rect2(tp - Vector2(tw * 0.5, 42), Vector2(tw, 13)), m._nav_color, false, 1.0)
				draw_string(m._font_world, tp + Vector2(-tw * 0.5 + 5, -32), m._nav_label.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color.WHITE)

		m.fx.draw_ground_decals(self)

		# Mission Clerk + Guard + diegetic intimidation bar + Cash bag sprite
		if not m.mission_clerk.is_empty():
			var cp: Vector2 = (m.mission_clerk["pos"] as Vector2) * PPM
			var ctex: Texture2D = m._sprites.get("char_civ")
			if ctex != null:
				draw_circle(cp + Vector2(3, 3), 6.0, Color(0, 0, 0, 0.28))
				draw_texture_rect_region(ctex, Rect2(cp - Vector2(8, 8), Vector2(16, 16)), Rect2(0, 0, 16, 16), Color(0.28, 0.96, 0.72))
			if m.heist.state == HeistController.State.INTIMIDATE_CLERK:
				var frac: float = clampf(m.heist.intimidation / 100.0, 0.0, 1.0)
				draw_rect(Rect2(cp + Vector2(-16, -20), Vector2(32, 5)), Color.BLACK, true)
				draw_rect(Rect2(cp + Vector2(-15, -19), Vector2(30 * frac, 3)), Color(1.0, 0.88, 0.25), true)
			elif m.heist.state == HeistController.State.GRAB_CASH and m._sprites.has("prop_cash_bag"):
				draw_texture(m._sprites["prop_cash_bag"], cp + Vector2(10, -8))
		if not m.mission_guard.is_empty() and float(m.mission_guard["hp"]) > 0.0:
			var gp_pos: Vector2 = (m.mission_guard["pos"] as Vector2) * PPM
			var gtex: Texture2D = m._sprites.get("char_cop")
			if gtex != null:
				draw_circle(gp_pos + Vector2(3, 3), 6.0, Color(0, 0, 0, 0.28))
				draw_texture_rect_region(gtex, Rect2(gp_pos - Vector2(8, 8), Vector2(16, 16)), Rect2(0, 0, 16, 16), Color(0.95, 0.82, 0.35))

		# Rival gang patrols (Los Solis red/gold & Bayou Runners olive/orange)
		var civ_tex: Texture2D = m._sprites.get("char_civ")
		for gp in FactionManager.patrols:
			var gpos: Vector2 = Vector2(gp["pos"].x, gp["pos"].z) * PPM
			if absf(gpos.x - cam_px.x) < 420 and absf(gpos.y - cam_px.y) < 300 and civ_tex != null:
				var is_solis: bool = gp["faction"] == "los_solis"
				var gcol := Color(0.95, 0.24, 0.24) if is_solis else Color(0.55, 0.78, 0.28)
				var acc := Color(0.98, 0.78, 0.18) if is_solis else Color(0.95, 0.56, 0.16)
				draw_circle(gpos + Vector2(3, 3), 6.0, Color(0, 0, 0, 0.28))
				draw_texture_rect_region(civ_tex, Rect2(gpos - Vector2(8, 8), Vector2(16, 16)), Rect2(0, 0, 16, 16), gcol)
				draw_rect(Rect2(gpos + Vector2(-4, -10), Vector2(8, 2)), acc, true)

		# Night headlights
		if neon_f > 0.35:
			for v in m.vehicles:
				if not v["exploded"]:
					var p: Vector2 = (v["pos"] as Vector2) * PPM
					var fwd := Vector2.from_angle(float(v["angle"]))
					var orth := fwd.orthogonal()
					draw_colored_polygon(PackedVector2Array([p + fwd * 12, p + fwd * 76 + orth * 26, p + fwd * 76 - orth * 26]), Color(1.0, 0.96, 0.72, 0.14 * neon_f))

		# Pedestrians with ground shadow
		for p in m.peds:
			if float(p["hp"]) <= 0.0:
				continue
			var pp: Vector2 = (p["pos"] as Vector2) * PPM
			if civ_tex != null:
				draw_circle(pp + Vector2(3, 3), 6.0, Color(0, 0, 0, 0.28))
				draw_set_transform(pp, (p["dir"] as Vector2).angle(), Vector2.ONE)
				draw_texture_rect_region(civ_tex, Rect2(-8, -8, 16, 16), Rect2((int(Time.get_ticks_msec() * 0.008) % 2) * 16, 0, 16, 16), p["color"])
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		# Vehicles with ground shadow & custom paint tint
		for v in m.vehicles:
			var vp: Vector2 = (v["pos"] as Vector2) * PPM
			var tex: Texture2D = m._sprites.get(v["model"])
			if tex == null:
				continue
			var sc := 1.0 + float(v["alt"]) * 0.015
			draw_circle(vp + Vector2(float(v["alt"]) * 1.4 + 4.0, float(v["alt"]) * 1.1 + 4.0), 16.0 if v["domain"] != "air" else 22.0, Color(0, 0, 0, 0.30))
			draw_set_transform(vp, float(v["angle"]), Vector2(sc, sc))
			var col: Color = Color(0.18, 0.16, 0.16) if v["exploded"] else (v["tint"] as Color)
			draw_texture(tex, -tex.get_size() * 0.5, col)
			if v["model"] == "veh_heli" and m._sprites.has("veh_heli_rotor"):
				draw_set_transform(vp, Time.get_ticks_msec() * 0.025, Vector2(sc, sc))
				var rt: Texture2D = m._sprites["veh_heli_rotor"]
				draw_texture(rt, -rt.get_size() * 0.5)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		# Police units + flashing strobes
		var flash_b := fmod(Time.get_ticks_msec() * 0.012, 2.0) < 1.0
		for c in m.cops:
			var cp: Vector2 = (c["pos"] as Vector2) * PPM
			var key: String = "veh_police_b" if (c["model"] == "veh_police" and flash_b) else str(c["model"])
			var ctex: Texture2D = m._sprites.get(key)
			if ctex != null:
				draw_circle(cp, 26.0, Color(1.0, 0.14, 0.22, 0.18) if flash_b else Color(0.18, 0.45, 1.0, 0.18))
				draw_set_transform(cp, float(c["angle"]), Vector2.ONE)
				draw_texture(ctex, -ctex.get_size() * 0.5, c.get("tint", Color.WHITE))
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		# M6 Fake Cops
		for fc in m.fake_cops:
			var fcp: Vector2 = (fc["pos"] as Vector2) * PPM
			var ftex: Texture2D = m._sprites.get("char_cop")
			if ftex != null:
				draw_texture_rect_region(ftex, Rect2(fcp - Vector2(8, 8), Vector2(16, 16)), Rect2(0, 0, 16, 16), Color(0.88, 0.45, 1.0))

		# Boss Capt. Vance
		if m.boss_active:
			var btex: Texture2D = m._sprites.get("veh_suv" if m.boss_phase == 1 else "char_tac")
			if btex != null:
				draw_circle(m.boss_pos_m * PPM, 24.0, Color(1.0, 0.20, 0.28, 0.28))
				draw_texture(btex, m.boss_pos_m * PPM - btex.get_size() * 0.5, Color(1.0, 0.85, 0.35))

		# Lucia & Jason on foot with outfit tint
		if m.player_vehicle == null:
			var frame_x := (int(m._walk_anim) % 2) * 16
			var pkey := "char_lucia" if GameState.active_protagonist == "lucia" else "char_jason"
			var qkey := "char_jason" if GameState.active_protagonist == "lucia" else "char_lucia"
			var outfit: Dictionary = GameState.OUTFIT_PRESETS[clampi(GameState.outfit_idx, 0, GameState.OUTFIT_PRESETS.size() - 1)]
			var ptex: Texture2D = m._sprites.get(pkey)
			var qtex: Texture2D = m._sprites.get(qkey)
			if qtex != null:
				draw_circle(m.partner_pos_m * PPM + Vector2(3, 3), 6.0, Color(0, 0, 0, 0.30))
				draw_set_transform(m.partner_pos_m * PPM, (m.player_pos_m - m.partner_pos_m).angle(), Vector2.ONE)
				draw_texture_rect_region(qtex, Rect2(-8, -8, 16, 16), Rect2(0, 0, 16, 16), outfit.get("jason" if pkey == "char_lucia" else "lucia", Color.WHITE))
			if ptex != null:
				draw_circle(m.player_pos_m * PPM + Vector2(3, 3), 6.0, Color(0, 0, 0, 0.30))
				draw_set_transform(m.player_pos_m * PPM, m.player_angle, Vector2.ONE)
				draw_texture_rect_region(ptex, Rect2(-8, -8, 16, 16), Rect2(frame_x, 0, 16, 16), outfit.get(GameState.active_protagonist, Color.WHITE))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		# 4★-5★ Police Helicopter spotlight sweep + red firing telegraph
		if DispatchManager.heli_active:
			var hp := Vector2(DispatchManager.active_heli_pos.x, DispatchManager.active_heli_pos.z) * PPM
			draw_circle(hp, 54.0, Color(0.95, 0.98, 1.0, 0.22))
			draw_arc(hp, 54.0, 0, TAU, 24, Color(1.0, 1.0, 1.0, 0.65), 2.0)
			if m._heli_telegraph_t > 0.0:
				var tp_h: Vector2 = m._heli_telegraph_pos * PPM
				var r_tel := lerpf(12.0, 34.0, m._heli_telegraph_t / 0.90)
				draw_circle(tp_h, r_tel, Color(1.0, 0.12, 0.18, 0.26))
				draw_arc(tp_h, r_tel, 0, TAU, 20, Color(1.0, 0.18, 0.22, 0.95), 2.5)
				draw_line(tp_h + Vector2(-10, 0), tp_h + Vector2(10, 0), Color(1.0, 0.2, 0.2), 1.5)
				draw_line(tp_h + Vector2(0, -10), tp_h + Vector2(0, 10), Color(1.0, 0.2, 0.2), 1.5)
			if m._sprites.has("veh_heli"):
				var htex: Texture2D = m._sprites["veh_heli"]
				var hpos := hp + Vector2(18, -28)
				draw_texture(htex, hpos - htex.get_size() * 0.5, Color(0.22, 0.28, 0.42))
				if m._sprites.has("veh_heli_rotor"):
					draw_set_transform(hpos, Time.get_ticks_msec() * 0.032, Vector2.ONE)
					var rtex: Texture2D = m._sprites["veh_heli_rotor"]
					draw_texture(rtex, -rtex.get_size() * 0.5)
					draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		m.world.draw_buildings_and_props(self, cam_px, neon_f)

		# Diegetic directional GPS arrow above roofs
		if m._nav_label != "":
			var to_n: Vector2 = m._nav_target - m.player_pos_m
			var dist_m := to_n.length()
			if dist_m > 10.0:
				var ndir := to_n / dist_m
				var rad_px := 40.0 if m.player_vehicle != null else 28.0
				var tip: Vector2 = m.player_pos_m * PPM + ndir * (rad_px + 9.0)
				var base: Vector2 = m.player_pos_m * PPM + ndir * rad_px
				var orth := ndir.orthogonal()
				var arrow := PackedVector2Array([tip, base - orth * 6.5, base + orth * 6.5])
				draw_colored_polygon(arrow, m._nav_color)
				draw_polyline(PackedVector2Array([tip, base - orth * 6.5, base + orth * 6.5, tip]), Color.BLACK, 1.5)
				if m._font_world != null:
					draw_string(m._font_world, tip + ndir * 6.0 + Vector2(-10, 3), "%dM" % int(dist_m), HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(1.0, 0.96, 0.50))
