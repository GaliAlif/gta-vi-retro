class_name SideJobManager
extends Node

## 5 biome side-job archetypes + idempotent Signal Towers (8) and Hidden Stashes (15).

signal job_completed(job_id: String, reward: int)

var active_job: Dictionary = {}
var checkpoints: Array[Vector3] = []
var job_timer: float = 0.0

func start_job(job_def: Dictionary) -> void:
	active_job = job_def.duplicate(true)
	checkpoints.clear()
	var p: Vector3 = job_def["pos"]
	match job_def["type"]:
		"street_race":
			checkpoints = [p + Vector3(80, 0, 0), p + Vector3(80, 0, 80), p + Vector3(0, 0, 80), p]
			job_timer = 70.0
		"airboat_race":
			checkpoints = [p + Vector3(0, 0, 75), p + Vector3(-70, 0, 110), p + Vector3(-75, 0, 20), p]
			job_timer = 75.0
		"smuggler_courier":
			checkpoints = [Vector3(4.2 * 256.0, 0, 4.5 * 256.0), Vector3(4.3 * 256.0, 0, 0.7 * 256.0)]
			job_timer = 110.0
		"gang_contract":
			checkpoints = [p + Vector3(45, 0, 45), p + Vector3(-40, 0, 55)]
			job_timer = 80.0
		"vigilante_rescue":
			checkpoints = [p + Vector3(95, 0, 10), p + Vector3(140, 0, 85)]
			job_timer = 75.0
	GameState.toast.emit("JOB STARTED: %s" % job_def["name"])

func tick(delta: float, player_pos: Vector3) -> void:
	if active_job.is_empty():
		return
	job_timer -= delta
	if job_timer <= 0.0:
		GameState.toast.emit("JOB FAILED — TIME UP")
		active_job.clear()
		checkpoints.clear()
		return
	if checkpoints.is_empty():
		return
	if player_pos.distance_to(checkpoints[0]) < 16.0:
		checkpoints.remove_at(0)
		RadioAudio.play_sfx("sfx_ui_click")
		if checkpoints.is_empty():
			var jid: String = active_job["id"]
			var rew := int(active_job["reward"])
			GameState.add_cash(rew)
			GameState.completed_side_jobs[jid] = int(GameState.completed_side_jobs.get(jid, 0)) + 1
			RadioAudio.play_sfx("sfx_mission_pass")
			GameState.toast.emit("JOB PASSED: %s +$%d" % [active_job["name"], rew])
			job_completed.emit(jid, rew)
			active_job.clear()
			GameState.save_game()

func collect_pickup(pickup_id: String, kind: String, reward: int) -> bool:
	if kind == "tower":
		if pickup_id in GameState.collected_towers:
			return false
		GameState.collected_towers.append(pickup_id)
		GameState.add_cash(reward)
		RadioAudio.play_sfx("sfx_cash")
		GameState.toast.emit("SIGNAL TOWER %d/8 (+$%d) — STASHES REVEALED" % [GameState.collected_towers.size(), reward])
		GameState.save_game()
		return true
	if kind == "stash":
		if pickup_id in GameState.collected_stashes:
			return false
		GameState.collected_stashes.append(pickup_id)
		GameState.add_cash(reward)
		GameState.ammo["smg"] = int(GameState.ammo.get("smg", 0)) + 30
		RadioAudio.play_sfx("sfx_cash")
		GameState.toast.emit("STASH %d/15 (+$%d)" % [GameState.collected_stashes.size(), reward])
		GameState.save_game()
		return true
	if kind == "ammo":
		GameState.ammo["smg"] = int(GameState.ammo.get("smg", 0)) + 30
		GameState.ammo["shotgun"] = int(GameState.ammo.get("shotgun", 0)) + 6
		RadioAudio.play_sfx("sfx_ui_click")
		return true
	return false
