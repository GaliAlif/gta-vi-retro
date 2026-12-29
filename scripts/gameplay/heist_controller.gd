class_name HeistController
extends Node

## Shared Bonnie & Clyde FSM for campaign heists and 6+ free-roam robbable stores.

enum State {
	AVAILABLE,
	APPROACH,
	INTIMIDATE_CLERK,
	GRAB_CASH,
	ESCAPE_WANTED,
	RETURN_SAFEHOUSE,
	COMPLETED,
}

signal state_changed(new_state: int, mission_id: String)
signal store_robbed(store_id: String, payout: int)

var state: int = State.AVAILABLE
var current_id: String = ""
var current_payout: int = 0
var intimidation: float = 0.0
var is_store_holdup: bool = false
var target_pos: Vector3 = Vector3.ZERO
var panic_timer: float = -1.0
var stars_on_loot: int = 1
var _partner_bonus_used: bool = false

func start_heist(id: String, pos: Vector3, payout: int, loot_stars: int, panic_sec: float = -1.0, store_mode: bool = false) -> void:
	current_id = id
	target_pos = pos
	current_payout = payout
	stars_on_loot = loot_stars
	panic_timer = panic_sec
	is_store_holdup = store_mode
	intimidation = 0.0
	_partner_bonus_used = false
	state = State.APPROACH
	GameState.active_mission_id = id
	state_changed.emit(state, id)

func tick(delta: float, player_pos: Vector3, partner_pos: Vector3, intimidating_input: bool) -> void:
	if state in [State.AVAILABLE, State.COMPLETED]:
		return

	if panic_timer > 0.0 and state in [State.APPROACH, State.INTIMIDATE_CLERK]:
		panic_timer -= delta
		if panic_timer <= 0.0:
			panic_timer = -1.0
			DispatchManager.register_crime(3, player_pos)
			GameState.toast.emit("PANIC ALARM! 3★ DISPATCHED!")

	match state:
		State.APPROACH:
			if player_pos.distance_to(target_pos) < 11.0:
				state = State.INTIMIDATE_CLERK
				state_changed.emit(state, current_id)
		State.INTIMIDATE_CLERK:
			var near_p := player_pos.distance_to(partner_pos) < 8.0
			if intimidating_input and player_pos.distance_to(target_pos) < 13.0:
				var fill_rate := 44.0 * GameState.get_intimidation_mult(near_p)
				intimidation = minf(100.0, intimidation + fill_rate * delta)
				if near_p and not _partner_bonus_used:
					_partner_bonus_used = true
					GameState.add_trust(1)
				if intimidation >= 100.0:
					RadioAudio.play_sfx("sfx_intimidate")
					state = State.GRAB_CASH
					state_changed.emit(state, current_id)
		State.GRAB_CASH:
			if player_pos.distance_to(target_pos) < 9.0:
				DispatchManager.register_crime(stars_on_loot, player_pos)
				RadioAudio.play_sfx("sfx_cash")
				if is_store_holdup:
					GameState.add_cash(current_payout)
					GameState.store_cooldowns[current_id] = 300.0
					store_robbed.emit(current_id, current_payout)
					GameState.toast.emit("ROBBERY +$%d!" % current_payout)
					state = State.COMPLETED
					GameState.active_mission_id = ""
					state_changed.emit(state, current_id)
				else:
					state = State.ESCAPE_WANTED
					state_changed.emit(state, current_id)
		State.ESCAPE_WANTED:
			if GameState.wanted_stars == 0:
				state = State.RETURN_SAFEHOUSE
				state_changed.emit(state, current_id)
		State.RETURN_SAFEHOUSE:
			var sh := GameState.get_nearest_safehouse_pos(player_pos)
			if player_pos.distance_to(sh["pos"]) < 14.0 and GameState.wanted_stars == 0:
				GameState.add_cash(current_payout)
				RadioAudio.play_sfx("sfx_mission_pass")
				state = State.COMPLETED
				GameState.active_mission_id = ""
				state_changed.emit(state, current_id)

func get_objective_text() -> String:
	match state:
		State.APPROACH: return "GO TO %s" % current_id
		State.INTIMIDATE_CLERK: return "HOLD [RMB] INTIMIDATE (%d%%)" % int(intimidation)
		State.GRAB_CASH: return "GRAB LOOT BAG"
		State.ESCAPE_WANTED: return "LOSE THE COPS (%d★)" % GameState.wanted_stars
		State.RETURN_SAFEHOUSE: return "RETURN TO SAFE HOUSE"
		_: return ""

func reset_to_available() -> void:
	state = State.AVAILABLE
	current_id = ""
	intimidation = 0.0
	panic_timer = -1.0
