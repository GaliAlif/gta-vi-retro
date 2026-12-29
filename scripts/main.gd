extends Node3D

## Root orchestrator for GTA VI Retro — Mini-Leonida (all 5 phases wired natively).

var sun: DirectionalLight3D
var world_env: WorldEnvironment
var day_night: DayNightCycle
var weather: WeatherSystem
var chunk_mgr: ChunkManager
var traffic: TrafficManager
var heist: HeistController
var story: StoryDirector
var economy: EconomyManager
var side_jobs: SideJobManager
var cam_rig: CameraRig
var lucia: Protagonist
var jason: Protagonist
var active_p: Protagonist
var boss_vance: BossVance = null
var hud: GameHUD
var world_map: WorldMapUI
var journal_ui: JournalUI
var garage_ui: GarageUI
var title_ui: TitleScreen
var overlay_ui: StatusOverlay
var _pickups_root: Node3D
var _gps_points: Array[Vector3] = []
var _ped_root: Node3D
var _mission_beacon: MeshInstance3D
var _heli_spot: MeshInstance3D
var _job_beacon: MeshInstance3D
var _m4_waiting := false

func _ready() -> void:
	_setup_env()
	_setup_managers()
	_setup_protagonists()
	_setup_world()
	_setup_ui()
	_spawn_collectibles_and_peds()
	DispatchManager.bind_world(self, active_p)
	_wire_signals()

func _setup_env() -> void:
	world_env = WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.18, 0.24, 0.42)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.45, 0.52, 0.68)
	env.ambient_light_energy = 0.65
	world_env.environment = env
	add_child(world_env)

	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.rotation_degrees = Vector3(-52.0, -35.0, 0.0)
	add_child(sun)

	cam_rig = CameraRig.new()
	add_child(cam_rig)
	cam_rig.make_current()

func _setup_managers() -> void:
	day_night = DayNightCycle.new()
	add_child(day_night)
	day_night.setup(sun, world_env)

	weather = WeatherSystem.new()
	add_child(weather)
	weather.setup(world_env, cam_rig)

	heist = HeistController.new()
	add_child(heist)

	story = StoryDirector.new()
	add_child(story)

	economy = EconomyManager.new()
	add_child(economy)

	side_jobs = SideJobManager.new()
	add_child(side_jobs)

	traffic = TrafficManager.new()
	add_child(traffic)
	traffic.setup(weather)

func _setup_protagonists() -> void:
	var sp := MiniLeonidaLayout.get_player_spawn()
	lucia = Protagonist.new()
	lucia.char_id = "lucia"
	lucia.position = sp
	lucia.weather_ref = weather
	add_child(lucia)

	jason = Protagonist.new()
	jason.char_id = "jason"
	jason.position = sp + Vector3(-2.8, 0.0, 2.0)
	jason.weather_ref = weather
	add_child(jason)

	lucia.partner_ref = jason
	jason.partner_ref = lucia
	_set_active_protagonist(GameState.active_protagonist, false)

func _setup_world() -> void:
	chunk_mgr = ChunkManager.new()
	add_child(chunk_mgr)
	chunk_mgr.setup(active_p, day_night)

	_pickups_root = Node3D.new()
	_pickups_root.name = "Pickups"
	add_child(_pickups_root)

	_ped_root = Node3D.new()
	_ped_root.name = "Pedestrians"
	add_child(_ped_root)

	_mission_beacon = _make_ring_marker(Color(1.0, 0.18, 0.65), 3.6)
	_job_beacon = _make_ring_marker(Color(1.0, 0.88, 0.15), 4.4)
	_job_beacon.visible = false
	_heli_spot = _make_ring_marker(Color(0.95, 0.98, 1.0), 8.0)
	_heli_spot.visible = false

func _make_ring_marker(col: Color, radius: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = radius - 0.6
	tm.outer_radius = radius
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = col
	tm.material = mat
	mi.mesh = tm
	add_child(mi)
	return mi

func _setup_ui() -> void:
	hud = GameHUD.new()
	hud.visible = false
	add_child(hud)
	hud.minimap.player_ref = active_p
	hud.minimap.story_ref = story

	var ui_layer := CanvasLayer.new()
	add_child(ui_layer)

	world_map = WorldMapUI.new()
	world_map.player_ref = active_p
	world_map.story_ref = story
	ui_layer.add_child(world_map)

	journal_ui = JournalUI.new()
	ui_layer.add_child(journal_ui)

	garage_ui = GarageUI.new()
	ui_layer.add_child(garage_ui)

	overlay_ui = StatusOverlay.new()
	ui_layer.add_child(overlay_ui)

	title_ui = TitleScreen.new()
	ui_layer.add_child(title_ui)

func _spawn_collectibles_and_peds() -> void:
	for tw in MiniLeonidaLayout.get_signal_towers():
		if not (tw["id"] in GameState.collected_towers):
			_spawn_pickup(tw["id"], "tower", tw["reward"], tw["pos"])
	for st in MiniLeonidaLayout.get_stashes():
		if not (st["id"] in GameState.collected_stashes):
			_spawn_pickup(st["id"], "stash", st["reward"], st["pos"])
	var cases: Array = MiniLeonidaLayout.get_story_landmarks()["sma_cases"]
	for i in range(cases.size()):
		if not (i in GameState.sm_a_cases):
			_spawn_pickup(str(i), "sma_case", 0, cases[i])
	# Spawn a lively set of Vice Beach pedestrians around spawn
	var sp := MiniLeonidaLayout.get_player_spawn()
	for i in range(10):
		var ped := NpcPed.new()
		ped.position = sp + Vector3(randf_range(-40, 40), 0.1, randf_range(-40, 40))
		_ped_root.add_child(ped)

func _spawn_pickup(pid: String, kind: String, reward: int, pos: Vector3) -> void:
	var p := WorldPickup.new()
	p.position = pos
	_pickups_root.add_child(p)
	p.configure(pid, kind, reward)
	p.collected.connect(func(id, k, rew):
		if k == "sma_case":
			story.check_sma_case(int(id))
		else:
			side_jobs.collect_pickup(id, k, rew)
	)

func _wire_signals() -> void:
	title_ui.play_pressed.connect(func():
		title_ui.visible = false
		hud.visible = true
		cam_rig.orbit_mode = false
		cam_rig.target_node = active_p
		GameState.is_game_started = true
		RadioAudio.set_radio_station(1 if GameState.radio_station == 0 else GameState.radio_station)
		GameState.toast.emit("WELCOME TO MINI-LEONIDA — VISIT OCEAN VIEW DINER (SOUTH)")
	)
	title_ui.reset_pressed.connect(func():
		GameState.reset_save()
		GameState.toast.emit("SAVE RESET")
	)
	title_ui.quit_pressed.connect(func(): get_tree().quit())

	lucia.died.connect(_on_player_wasted)
	jason.died.connect(_on_player_wasted)
	lucia.busted.connect(_on_player_busted)
	jason.busted.connect(_on_player_busted)

	heist.state_changed.connect(_on_heist_state_changed)
	story.story_message.connect(func(t, b):
		var show_end := story.active_stage == "m6_ending"
		overlay_ui.show_card(t, b, Color(0.05, 0.04, 0.10, 0.85), show_end)
	)
	overlay_ui.resume_pressed.connect(func():
		GameState.is_paused = false
	)
	overlay_ui.ending_chosen.connect(func(ch):
		story.choose_epilogue(ch)
	)

	world_map.gps_selected.connect(func(wp):
		var mode := "water" if active_p.get_current_domain() == "water" else "land"
		_gps_points = GpsRouter.compute_route(active_p.global_position, wp, mode)
		hud.minimap.gps_points = _gps_points
		world_map.gps_points = _gps_points
		GameState.toast.emit("GPS ROUTE SET")
	)
	world_map.fast_travel_requested.connect(func(sh_id):
		if economy.fast_travel_to(sh_id, active_p):
			world_map.visible = false
	)
	garage_ui.outfit_changed.connect(func():
		lucia.setup_visuals()
		jason.setup_visuals()
	)
	garage_ui.vehicle_customized.connect(func(col):
		if active_p.is_in_vehicle():
			active_p.current_vehicle.repair_and_repaint(col)
	)

func _set_active_protagonist(who: String, play_arc: bool = true) -> void:
	GameState.active_protagonist = who
	if who == "lucia":
		lucia.is_active = true
		jason.is_active = false
		jason.ai_mode = "FOLLOW_FOOT" if heist.state != HeistController.State.AVAILABLE else "STANDBY"
		active_p = lucia
	else:
		jason.is_active = true
		lucia.is_active = false
		lucia.ai_mode = "FOLLOW_FOOT" if heist.state != HeistController.State.AVAILABLE else "STANDBY"
		active_p = jason
	cam_rig.target_node = active_p
	if hud != null:
		hud.minimap.player_ref = active_p
	if world_map != null:
		world_map.player_ref = active_p
	if play_arc:
		cam_rig.trigger_switch_arc()
	GameState.protagonist_changed.emit(who)

func _unhandled_input(event: InputEvent) -> void:
	if not GameState.is_game_started:
		return
	if event.is_action_pressed("pause"):
		GameState.is_paused = not GameState.is_paused
		overlay_ui.show_card("PAUSED", "Press ESC or Continue to resume.", Color(0.04, 0.04, 0.08, 0.72), false)
		overlay_ui.visible = GameState.is_paused
	elif event.is_action_pressed("map_toggle"):
		world_map.visible = not world_map.visible
		world_map.queue_redraw()
	elif event.is_action_pressed("journal_toggle"):
		journal_ui.visible = not journal_ui.visible
		if journal_ui.visible:
			journal_ui.refresh()
	elif event.is_action_pressed("radio_cycle"):
		var sname := RadioAudio.cycle_radio()
		GameState.toast.emit("RADIO: %s" % sname)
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
		_handle_switch_q()
	elif event.is_action_pressed("interact"):
		_handle_interact()

func _handle_switch_q() -> void:
	var other := jason if active_p == lucia else lucia
	if active_p.is_in_vehicle() and other.is_in_vehicle() and active_p.current_vehicle == other.current_vehicle:
		other.ai_mode = "AI_DRIVE_ESCAPE"
		GameState.toast.emit("%s TAKES THE WHEEL!" % other.char_id.to_upper())
	elif active_p.is_in_vehicle():
		active_p.current_vehicle.ai_driver_active = false
	_set_active_protagonist(other.char_id, true)
	DispatchManager.bind_world(self, active_p)

func _handle_interact() -> void:
	if active_p.is_in_vehicle():
		active_p.exit_vehicle()
		return

	# Check trunk / garage open behind nearest vehicle
	var near_v := traffic.find_nearest_vehicle(active_p.global_position, 6.5)
	if near_v != null:
		if active_p.global_position.distance_to(near_v.get_rear_trunk_pos()) < 2.2:
			garage_ui.visible = true
			garage_ui.refresh()
			return
		active_p.enter_vehicle(near_v)
		GameState.toast.emit("ENTERED %s" % near_v.get_display_name())
		return

	# Safe Houses / Businesses / Spray / Ammu
	var eco := economy.interact_nearby(active_p.global_position, active_p.current_vehicle)
	if not eco.is_empty():
		if eco["kind"] == "safehouse_open":
			garage_ui.visible = true
			garage_ui.refresh()
		elif eco["kind"] in ["biz_bought", "biz_collect"] and eco.has("spawn_vehicle"):
			traffic.spawn_vehicle(eco["spawn_vehicle"], active_p.global_position + Vector3(8, 0, 0), 0.0, GameState.PAINT_SWATCHES[1])
		return

	# M4 underground vault exit trigger & Billie Frechette choice
	if story.vault_teleported:
		var vpos: Vector3 = MiniLeonidaLayout.get_story_landmarks()["m4_vault"]
		if active_p.global_position.distance_to(vpos + Vector3(0, 0, 10)) < 10.0:
			var waited := story.stage_timer <= 0.0
			story.resolve_m4_tunnel(waited)
			story.teleport_m4_vault(active_p)
			return

	# M3 flare ruse trigger
	if story.active_stage == "m3_ruse":
		story.resolve_m3_approach(true)
		return

	# M5 Everglades dumpster drop trigger
	if story.active_stage == "m5_dump":
		var dpos: Vector3 = MiniLeonidaLayout.get_story_landmarks()["m5_dumpster"]
		if active_p.global_position.distance_to(dpos) < 18.0:
			story.resolve_m5_dump(story.stage_timer > 0.0)
			return

	# Next campaign mission marker
	var nm := story.get_next_mission_id()
	if nm != "" and heist.state == HeistController.State.AVAILABLE:
		var mpos := story.get_mission_world_pos(nm)
		if active_p.global_position.distance_to(mpos) < 14.0:
			var m := StoryData.get_mission(nm)
			heist.start_heist(nm, mpos, int(m["payout"]), int(m["stars_on_loot"]), float(m.get("panic_timer", -1.0)), false)
			var intro: String = m["intro_high"] if GameState.duo_trust >= 5 else m["intro_low"]
			GameState.toast.emit("%s: %s" % [m["title"], intro])
			if nm == "M3":
				story.active_stage = "m3_ruse"
				traffic.spawn_vehicle("veh_cash_van", MiniLeonidaLayout.get_story_landmarks()["m3_bridge"], 90.0)
				traffic.spawn_vehicle("veh_moto_cop", MiniLeonidaLayout.get_story_landmarks()["m3_start"] + Vector3(12, 0, 0), 90.0)
				GameState.toast.emit("PRESS [E] TO LIGHT RED FLARE (0★ RUSE) OR SHOOT (2★ LOUD)")
			elif nm == "M4":
				story.teleport_m4_vault(active_p)
				heist.target_pos = MiniLeonidaLayout.get_story_landmarks()["m4_vault"]
			elif nm == "M5":
				story.active_stage = "m5_dump"
				story.stage_timer = 60.0
				GameState.toast.emit("60s TO DUMP WRAPPER AT EVERGLADES DUMPSTER!")
			elif nm == "M6":
				heist.reset_to_available()
				_spawn_boss_vance()
				GameState.toast.emit("DEFEAT CAPT. VANCE AT VICE BEACH PIER!")
			return

	# Free-roam robbable stores
	if heist.state == HeistController.State.AVAILABLE:
		for st in MiniLeonidaLayout.get_robbable_stores():
			if active_p.global_position.distance_to(st["pos"]) < 10.0 and not GameState.store_cooldowns.has(st["id"]):
				heist.start_heist(st["id"], st["pos"], int(st["payout"]), int(st["stars"]), -1.0, true)
				return

	# Side-jobs
	if side_jobs.active_job.is_empty():
		for sj in MiniLeonidaLayout.get_side_jobs():
			if active_p.global_position.distance_to(sj["pos"]) < 12.0:
				side_jobs.start_job(sj)
				return

	# SM-B Ghost Ship check
	var lms := MiniLeonidaLayout.get_story_landmarks()
	if active_p.global_position.distance_to(lms["smb_ghost_ship"]) < 42.0:
		story.check_smb_ghost_ship(day_night.is_neon_night())

func _spawn_boss_vance() -> void:
	if boss_vance != null and is_instance_valid(boss_vance):
		return
	boss_vance = BossVance.new()
	boss_vance.position = MiniLeonidaLayout.get_story_landmarks()["m6_pier"]
	add_child(boss_vance)
	boss_vance.setup(active_p)
	boss_vance.phase_changed.connect(func(_ph, hp_v, max_v): hud.set_boss_hp(true, hp_v, max_v))
	boss_vance.defeated.connect(func():
		hud.set_boss_hp(false)
		heist.reset_to_available()
		story.complete_mission("M6")
	)

func _on_heist_state_changed(new_state: int, mission_id: String) -> void:
	if new_state == HeistController.State.COMPLETED and not heist.is_store_holdup:
		story.complete_mission(mission_id)
		var m := StoryData.get_mission(mission_id)
		if m.has("quiet_beat"):
			story.trigger_quiet_beat(m["quiet_beat"])
		heist.reset_to_available()
	elif new_state == HeistController.State.COMPLETED and heist.is_store_holdup:
		heist.reset_to_available()

func _on_player_wasted(_who: String) -> void:
	var res := GameState.reset_on_fail()
	active_p.global_position = res["respawn"]
	heist.reset_to_available()
	DispatchManager.clear_temp_entities()
	overlay_ui.show_card("WASTED", "Respawned at %s (-$%d)." % [res["safehouse"], res["penalty"]], Color(0.45, 0.05, 0.08, 0.80), false)

func _on_player_busted(_who: String) -> void:
	var res := GameState.reset_on_fail()
	if active_p.is_in_vehicle():
		active_p.exit_vehicle()
	active_p.global_position = res["respawn"]
	heist.reset_to_available()
	DispatchManager.clear_temp_entities()
	overlay_ui.show_card("BUSTED", "Released near %s (-$%d)." % [res["safehouse"], res["penalty"]], Color(0.05, 0.14, 0.45, 0.80), false)

func _process(delta: float) -> void:
	GameState.ui_modal_open = title_ui.visible or world_map.visible or journal_ui.visible or garage_ui.visible or overlay_ui.visible
	if not GameState.is_game_started or GameState.is_paused:
		return
	var other := jason if active_p == lucia else lucia
	weather.update_local_fog(active_p.global_position)
	heist.tick(delta, active_p.global_position, other.global_position, Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT))
	side_jobs.tick(delta, active_p.global_position)

	var eng_mode := ""
	var spd_r := 0.0
	if active_p.is_in_vehicle():
		eng_mode = active_p.current_vehicle.domain
		spd_r = active_p.current_vehicle.current_speed / maxf(active_p.current_vehicle.max_speed, 1.0)
	RadioAudio.update_loops(GameState.wanted_stars, eng_mode, spd_r, GameState.weather_state == "TROPICAL_STORM")

	var obj := heist.get_objective_text()
	if obj == "" and not side_jobs.active_job.is_empty():
		obj = "%s  (%ds)" % [side_jobs.active_job["name"], int(side_jobs.job_timer)]
	if story.active_stage == "m4_tunnel" and story.stage_timer > 0.0:
		obj = "HOLD TUNNEL GATE: %.1fs ([E] AT EXIT)" % story.stage_timer
	elif story.active_stage == "m5_dump":
		obj = "DUMP EVIDENCE IN EVERGLADES: %ds" % int(story.stage_timer)

	# Update floating ground beacons
	var nm := story.get_next_mission_id()
	if nm != "" and _mission_beacon != null:
		_mission_beacon.visible = true
		var mp := story.get_mission_world_pos(nm)
		_mission_beacon.position = Vector3(mp.x, mp.y + 0.35 + sin(Time.get_ticks_msec() * 0.005) * 0.15, mp.z)
	elif _mission_beacon != null:
		_mission_beacon.visible = false

	if _job_beacon != null:
		if not side_jobs.checkpoints.is_empty():
			_job_beacon.visible = true
			var cp := side_jobs.checkpoints[0]
			_job_beacon.position = Vector3(cp.x, cp.y + 0.4, cp.z)
		else:
			_job_beacon.visible = false

	if _heli_spot != null:
		_heli_spot.visible = DispatchManager.heli_active
		if DispatchManager.heli_active:
			_heli_spot.position = Vector3(DispatchManager.active_heli_pos.x, 0.25, DispatchManager.active_heli_pos.z)

	# M5 Mansion laser hazard feedback
	if story.active_stage == "m5_dump" and story.laser_on:
		var mpos: Vector3 = MiniLeonidaLayout.get_story_landmarks()["m5_mansion"]
		if active_p.global_position.distance_to(mpos) < 10.0:
			DispatchManager.register_crime(3, active_p.global_position)

	var prompt := _compute_prompt()
	hud.update_hud(active_p, day_night, obj, prompt, delta)

func _compute_prompt() -> String:
	if story.vault_teleported:
		var vpos: Vector3 = MiniLeonidaLayout.get_story_landmarks()["m4_vault"]
		if active_p.global_position.distance_to(vpos + Vector3(0, 0, 10)) < 10.0:
			return "[E] EXIT VAULT TO VCPD HQ"
	if story.active_stage == "m3_ruse":
		return "[E] LIGHT RED FLARE (0★ RUSE)"
	if story.active_stage == "m5_dump":
		var dpos: Vector3 = MiniLeonidaLayout.get_story_landmarks()["m5_dumpster"]
		if active_p.global_position.distance_to(dpos) < 18.0:
			return "[E] DUMP SALAMI WRAPPER (+$2,000)"
	if active_p.is_in_vehicle():
		return "[E] EXIT / PARACHUTE" if active_p.current_vehicle.is_airborne else "[E] EXIT %s" % active_p.current_vehicle.get_display_name()
	var nv := traffic.find_nearest_vehicle(active_p.global_position, 6.5)
	if nv != null:
		if active_p.global_position.distance_to(nv.get_rear_trunk_pos()) < 2.2:
			return "[E] OPEN TRUNK"
		return "[E] ENTER %s" % nv.get_display_name()
	var nm := story.get_next_mission_id()
	if nm != "" and active_p.global_position.distance_to(story.get_mission_world_pos(nm)) < 14.0:
		return "[E] START %s — %s" % [nm, StoryData.get_mission(nm)["title"]]
	for sh in MiniLeonidaLayout.get_safehouses():
		if active_p.global_position.distance_to(sh["pos"]) < 10.0:
			return "[E] %s" % (sh["name"] if sh["id"] in GameState.unlocked_safehouses else "BUY %s ($%d)" % [sh["name"], sh["cost"]])
	for biz in MiniLeonidaLayout.get_businesses():
		if active_p.global_position.distance_to(biz["pos"]) < 11.0:
			return "[E] %s" % ("COLLECT %s" % biz["name"] if biz["id"] in GameState.owned_properties else "BUY %s ($%d)" % [biz["name"], biz["cost"]])
	for sp in MiniLeonidaLayout.get_spray_shops():
		if active_p.global_position.distance_to(sp["pos"]) < 10.0:
			return "[E] SPRAY & PAY ($%d)" % GameState.get_spray_cost()
	for sj in MiniLeonidaLayout.get_side_jobs():
		if active_p.global_position.distance_to(sj["pos"]) < 12.0:
			return "[E] JOB: %s ($%d)" % [sj["name"], sj["reward"]]
	return ""
