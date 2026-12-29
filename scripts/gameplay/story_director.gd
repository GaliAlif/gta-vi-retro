class_name StoryDirector
extends Node

## Orchestrates the "FREQUENCY 4625" campaign across Mini-Leonida (M1-M6, Boss Vance,
## Quiet Beats #1-#4 with Starlite fallback, 3 epilogues, SM-A, and SM-B).

signal story_message(title: String, body: String)
signal boss_spawn_requested(pos: Vector3)

var active_stage: String = "" # "" | m3_ruse | m4_tunnel | m5_dump | m6_boss | m6_ending
var stage_timer: float = 0.0
var vault_teleported: bool = false
var laser_on: bool = false
var _laser_clock: float = 0.0

func get_next_mission_id() -> String:
	for m in StoryData.MISSIONS:
		if not (m["id"] in GameState.completed_heists):
			return m["id"]
	return ""

func get_mission_world_pos(mission_id: String) -> Vector3:
	var m := StoryData.get_mission(mission_id)
	if m.is_empty():
		return Vector3.ZERO
	var lms := MiniLeonidaLayout.get_story_landmarks()
	return lms.get(m["location_key"], Vector3.ZERO)

func complete_mission(mission_id: String) -> void:
	if mission_id in GameState.completed_heists:
		return
	GameState.completed_heists.append(mission_id)
	var m := StoryData.get_mission(mission_id)
	if not m.is_empty():
		var clue: String = m.get("clue", "")
		if clue != "" and not (clue in GameState.clues):
			GameState.clues.append(clue)
		story_message.emit("%s — COMPLETE" % m["title"], m["outro"])
	if mission_id == "M1":
		GameState.radio_4625_unlocked = true
		RadioAudio.set_radio_station(5)
		GameState.toast.emit("4625 BUZZ RADIO UNLOCKED!")
	elif mission_id == "M2":
		RadioAudio.play_sfx("sfx_static_glitch")
	elif mission_id == "M6":
		GameState.max_zero_revealed = true
		GameState.set_wanted(0, false)
		active_stage = "m6_ending"
	GameState.save_game()

func trigger_quiet_beat(qb_id: String) -> bool:
	if qb_id in GameState.quiet_beats_done:
		return false
	if not StoryData.QUIET_BEATS.has(qb_id):
		return false
	var qb: Dictionary = StoryData.QUIET_BEATS[qb_id]
	GameState.quiet_beats_done.append(qb_id)
	GameState.add_trust(1)
	var used_sh: String = qb["safehouse_pref"]
	if not (used_sh in GameState.unlocked_safehouses):
		used_sh = "sh_motel" # Safe fallback to Starlite Motel
	story_message.emit(qb["title"], qb["text"] + " (%s)" % used_sh.to_upper())
	GameState.save_game()
	return true

func resolve_m3_approach(used_flare: bool) -> void:
	if used_flare:
		RadioAudio.play_sfx("sfx_flare")
		GameState.add_trust(1)
		GameState.toast.emit("RUSE SUCCESS! 0★ CLEAN SWITCH (+1 TRUST)")
		active_stage = ""
	else:
		DispatchManager.register_crime(2, MiniLeonidaLayout.get_story_landmarks()["m3_bridge"])
		GameState.toast.emit("LOUD HEIST! 2★ PURSUIT!")

func resolve_m4_tunnel(waited_for_partner: bool) -> void:
	if waited_for_partner:
		GameState.add_trust(2)
		GameState.toast.emit("COVERED PARTNER! (+2 TRUST)")
	else:
		GameState.add_trust(-1)
		GameState.toast.emit("FLED ALONE (-1 TRUST)")
	active_stage = ""

func teleport_m4_vault(player: Protagonist) -> void:
	var lms := MiniLeonidaLayout.get_story_landmarks()
	if not vault_teleported:
		vault_teleported = true
		player.global_position = lms["m4_vault"]
		active_stage = "m4_tunnel"
		stage_timer = 8.0
		GameState.toast.emit("VAULT BREACHED — HOLD GATE 8s!")
	else:
		vault_teleported = false
		player.global_position = lms["m4_vcpd"]

func resolve_m5_dump(in_time: bool) -> void:
	if in_time:
		GameState.add_cash(2000)
		GameState.add_trust(1)
		GameState.m5_dump_missed = false
		GameState.toast.emit("EVIDENCE DUMPED +$2,000 (+1 TRUST)")
	else:
		GameState.add_trust(-1)
		GameState.m5_dump_missed = true
		GameState.toast.emit("WRAPPER LEFT BEHIND (-1 TRUST)")
	active_stage = ""

func choose_epilogue(choice: String) -> String:
	var eid := "ames_fracture"
	if choice == "A":
		eid = "true_ghosts" if GameState.duo_trust >= 7 else "bittersweet"
	else:
		GameState.aggressive_post_game_heat = true
	GameState.epilogue_id = eid
	var ep: Dictionary = StoryData.ENDINGS[eid]
	GameState.add_cash(int(ep["reward"]))
	story_message.emit(ep["title"], ep["text"])
	RadioAudio.play_sfx("sfx_mission_pass")
	active_stage = ""
	GameState.save_game()
	return eid

func check_sma_case(idx: int) -> bool:
	if not (idx in GameState.sm_a_cases):
		GameState.sm_a_cases.append(idx)
		RadioAudio.play_sfx("sfx_cash")
		GameState.toast.emit("VESPER SUITCASE %d/3 FOUND" % GameState.sm_a_cases.size())
		if GameState.sm_a_cases.size() >= 3 and not GameState.sm_a_done:
			GameState.sm_a_done = true
			GameState.secret_jacket_unlocked = true
			GameState.add_cash(5000)
			GameState.add_trust(1)
			story_message.emit("SM-A COMPLETE — VESPER'S SUITCASES", "All 3 unlabelled cases recovered (+$5,000, +1 Trust, Vesper Trench outfit unlocked!).")
		GameState.save_game()
		return true
	return false

func check_smb_ghost_ship(is_night: bool) -> bool:
	if not is_night:
		GameState.toast.emit("SIGNAL SILENT — RETURN AT NEON NIGHT")
		return false
	if GameState.sm_b_done:
		return false
	GameState.sm_b_done = true
	GameState.add_cash(7500)
	if not ("GHOST OF '87" in GameState.badges):
		GameState.badges.append("GHOST OF '87")
	RadioAudio.play_sfx("sfx_morse_sos")
	story_message.emit("SM-B COMPLETE — GHOST OF '87", "SS Meda Star broadcast was a smuggler decoy beacon (+$7,500, badge earned!).")
	GameState.save_game()
	return true

func get_4625_radar_hint(player_pos: Vector3) -> Array[Vector3]:
	var hits: Array[Vector3] = []
	if not RadioAudio.is_4625_active():
		return hits
	var lms := MiniLeonidaLayout.get_story_landmarks()
	var cases: Array = lms["sma_cases"]
	for i in range(cases.size()):
		if not (i in GameState.sm_a_cases) and player_pos.distance_to(cases[i]) < 35.0:
			hits.append(cases[i])
	if GameState.time_of_day >= 0.75 and not GameState.sm_b_done:
		if player_pos.distance_to(lms["smb_ghost_ship"]) < 65.0:
			hits.append(lms["smb_ghost_ship"])
	return hits

func _process(delta: float) -> void:
	if not GameState.is_game_started or GameState.is_paused:
		return
	_laser_clock += delta
	laser_on = fmod(_laser_clock, 4.4) < 2.2
	if stage_timer > 0.0:
		stage_timer = maxf(0.0, stage_timer - delta)
		if stage_timer == 0.0 and active_stage == "m5_dump":
			resolve_m5_dump(false)
