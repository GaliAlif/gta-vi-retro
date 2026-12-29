extends Node

## Central persistent state (save schema v2), economy, garages, trunk, story, and wanted metadata.

signal cash_changed(value: int)
signal wanted_changed(stars: int, spotted: bool)
signal protagonist_changed(name_id: String)
signal trust_changed(value: int, tier: String)
signal mission_banner(text: String, progress: float)
signal toast(text: String)
signal world_event(event_name: String, payload: Dictionary)
signal save_loaded

const SAVE_PATH := "user://save.cfg"
const SCHEMA_VERSION := 2

const DEFAULT_WEAPONS := {
	"pistol": {"dmg": 25, "rate": 0.28, "spread": 0.03, "pellets": 1, "infinite": true},
	"smg": {"dmg": 14, "rate": 0.09, "spread": 0.08, "pellets": 1, "infinite": false},
	"shotgun": {"dmg": 13, "rate": 0.65, "spread": 0.20, "pellets": 6, "infinite": false},
}

const PAINT_SWATCHES := [
	Color(1.00, 0.35, 0.65), # Flamingo Pink
	Color(0.00, 0.90, 0.95), # Vice Cyan
	Color(1.00, 0.88, 0.30), # Sunburst Gold
	Color(0.95, 0.94, 0.90), # Art Deco Cream
	Color(0.18, 0.85, 0.60), # Palm Mint
	Color(1.00, 0.45, 0.20), # Sunset Coral
	Color(0.56, 0.28, 0.96), # Neon Violet
	Color(0.10, 0.11, 0.14), # Midnight Obsidian
]

const OUTFIT_PRESETS := [
	{"id": "default", "name": "CLASSIC VICE", "lucia": Color(1.0, 0.45, 0.64), "jason": Color(0.18, 0.85, 0.80)},
	{"id": "night", "name": "NEON NOIR", "lucia": Color(0.52, 0.18, 0.72), "jason": Color(0.15, 0.18, 0.28)},
	{"id": "coastal", "name": "KEYS LINEN", "lucia": Color(0.96, 0.92, 0.80), "jason": Color(0.32, 0.76, 0.92)},
	{"id": "bayou", "name": "BAYOU CAMO", "lucia": Color(0.42, 0.54, 0.30), "jason": Color(0.62, 0.48, 0.28)},
	{"id": "solis", "name": "SOLIS CRIMSON", "lucia": Color(0.88, 0.18, 0.24), "jason": Color(0.92, 0.66, 0.18)},
	{"id": "gold", "name": "HIGH ROLLER", "lucia": Color(0.95, 0.78, 0.22), "jason": Color(0.95, 0.95, 0.95)},
	{"id": "vesper", "name": "VESPER TRENCH (SM-A)", "lucia": Color(0.24, 0.22, 0.28), "jason": Color(0.30, 0.26, 0.22)},
]

# Core player state
var cash: int = 1000
var active_protagonist: String = "lucia"
var active_weapon: String = "pistol"
var ammo: Dictionary = {"pistol": 999, "smg": 120, "shotgun": 24}
var trunk_ammo: Dictionary = {"smg": 120, "shotgun": 24}
var equipped_slots: Array[String] = ["pistol", "smg", "shotgun"]
var hp: float = 100.0
var armor: float = 50.0
var outfit_idx: int = 0
var secret_jacket_unlocked: bool = false

# World & atmosphere
var time_of_day: float = 0.64 # Start near golden Sunset -> Neon Night
var weather_state: String = "CLEAR" # CLEAR | OVERCAST | TROPICAL_STORM
var radio_station: int = 0 # 0=OFF, 1..5
var radio_4625_unlocked: bool = false
var day_cycle_count: int = 0
var gps_target: Vector3 = Vector3.ZERO
var gps_active: bool = false

# Wanted state
var wanted_stars: int = 0
var wanted_spotted: bool = false
var last_known_pos: Vector3 = Vector3.ZERO
var escape_timer: float = 0.0
var aggressive_post_game_heat: bool = false

# Story & duo_trust
var duo_trust: int = 5
var completed_heists: Array[String] = []
var active_mission_id: String = ""
var clues: Array[String] = []
var quiet_beats_done: Array[String] = []
var epilogue_id: String = ""
var sm_a_cases: Array[int] = []
var sm_a_done: bool = false
var sm_b_stage: int = 0
var sm_b_done: bool = false
var m5_dump_missed: bool = false
var max_zero_revealed: bool = false
var badges: Array[String] = []

# Economy, garages, collectibles
var unlocked_safehouses: Array[String] = ["sh_motel"]
var active_safehouse: String = "sh_motel"
var owned_properties: Array[String] = []
var property_bank: Dictionary = {} # biz_id -> stored cash (max 5 cycles)
var garages: Dictionary = {
	"sh_motel": [
		{"model": "veh_coupe", "paint": 0, "engine": 0, "armor": 0, "handling": 0},
	],
	"sh_loft": [],
	"sh_cabin": [],
}
var store_cooldowns: Dictionary = {} # store_id -> seconds remaining
var completed_side_jobs: Dictionary = {} # job_id -> count
var collected_towers: Array[String] = []
var collected_stashes: Array[String] = []
var completed_stunts: Array[String] = []
var is_game_started: bool = false
var is_paused: bool = false
var ui_modal_open: bool = true

func _ready() -> void:
	load_game()

func _process(delta: float) -> void:
	if not is_game_started or is_paused:
		return
	for sid in store_cooldowns.keys():
		store_cooldowns[sid] = maxf(0.0, float(store_cooldowns[sid]) - delta)
		if store_cooldowns[sid] <= 0.0:
			store_cooldowns.erase(sid)

func add_cash(amount: int) -> void:
	cash = maxi(0, cash + amount)
	cash_changed.emit(cash)

func spend_cash(amount: int) -> bool:
	if cash < amount:
		return false
	cash -= amount
	cash_changed.emit(cash)
	return true

func add_trust(delta: int) -> void:
	duo_trust = clampi(duo_trust + delta, 0, 10)
	trust_changed.emit(duo_trust, StoryData.get_trust_tier(duo_trust))

func get_max_hp(who: String = active_protagonist) -> float:
	return 120.0 if who == "jason" else 100.0

func get_intimidation_mult(near_partner: bool) -> float:
	var m := 1.25 if active_protagonist == "lucia" else 1.0
	if near_partner and duo_trust >= 7:
		m *= 1.15
	return m

func get_partner_snap_delay() -> float:
	return 3.0 if duo_trust >= 7 else 4.0

func get_spray_cost() -> int:
	var base := 300
	if "biz_neon_club" in owned_properties:
		base = 150
	return mini(cash, base)

func set_wanted(stars: int, spotted: bool = true, lkp: Vector3 = Vector3.INF) -> void:
	var max_s := 5
	wanted_stars = clampi(stars, 0, max_s)
	wanted_spotted = spotted and wanted_stars > 0
	if lkp != Vector3.INF:
		last_known_pos = lkp
	if wanted_stars == 0:
		escape_timer = 0.0
		wanted_spotted = false
	elif wanted_spotted:
		escape_timer = float(get_escape_duration(wanted_stars))
	wanted_changed.emit(wanted_stars, wanted_spotted)

func get_escape_duration(stars: int) -> int:
	match stars:
		1: return 12
		2: return 18
		3: return 24
		4: return 30
		5: return 36
		_: return 0

func get_nearest_safehouse_pos(from_pos: Vector3) -> Dictionary:
	var best: Dictionary = {}
	var best_d := INF
	for sh in MiniLeonidaLayout.get_safehouses():
		if sh["id"] in unlocked_safehouses:
			var d := from_pos.distance_to(sh["pos"])
			if d < best_d:
				best_d = d
				best = sh
	if best.is_empty():
		best = MiniLeonidaLayout.get_safehouses()[0]
	return best

func unlock_safehouse(sh_id: String) -> bool:
	if sh_id in unlocked_safehouses:
		return true
	for sh in MiniLeonidaLayout.get_safehouses():
		if sh["id"] == sh_id:
			if spend_cash(int(sh["cost"])):
				unlocked_safehouses.append(sh_id)
				active_safehouse = sh_id
				toast.emit("SAFE HOUSE UNLOCKED: %s" % sh["name"])
				save_game()
				return true
			return false
	return false

func buy_business(biz_id: String) -> bool:
	if biz_id in owned_properties:
		return true
	for biz in MiniLeonidaLayout.get_businesses():
		if biz["id"] == biz_id:
			if spend_cash(int(biz["cost"])):
				owned_properties.append(biz_id)
				property_bank[biz_id] = 0
				toast.emit("BUSINESS ACQUIRED: %s (%s)" % [biz["name"], biz["perk"]])
				save_game()
				return true
			return false
	return false

func accrue_business_income() -> void:
	day_cycle_count += 1
	for biz in MiniLeonidaLayout.get_businesses():
		var id: String = biz["id"]
		if id in owned_properties:
			var inc := int(biz["income"])
			var cap := inc * 5
			property_bank[id] = mini(cap, int(property_bank.get(id, 0)) + inc)

func collect_business_income(biz_id: String) -> int:
	var val := int(property_bank.get(biz_id, 0))
	if val > 0:
		property_bank[biz_id] = 0
		add_cash(val)
		toast.emit("COLLECTED $%d" % val)
		save_game()
	return val

func store_vehicle_in_garage(sh_id: String, entry: Dictionary) -> bool:
	if not (sh_id in unlocked_safehouses):
		return false
	var list: Array = garages.get(sh_id, [])
	if list.size() >= 2:
		list[1] = entry
	else:
		list.append(entry)
	garages[sh_id] = list
	save_game()
	return true

func upgrade_garage_vehicle(sh_id: String, slot: int, stat: String) -> bool:
	var list: Array = garages.get(sh_id, [])
	if slot < 0 or slot >= list.size():
		return false
	var entry: Dictionary = list[slot]
	var cur := int(entry.get(stat, 0))
	if cur >= 3:
		return false
	var price := 750 * (cur + 1)
	if not spend_cash(price):
		return false
	entry[stat] = cur + 1
	list[slot] = entry
	garages[sh_id] = list
	save_game()
	return true

func swap_trunk_ammo(weapon: String, to_trunk: bool, amount: int = 30) -> bool:
	if not (weapon in ["smg", "shotgun"]):
		return false
	if to_trunk:
		var take := mini(amount, int(ammo.get(weapon, 0)))
		if take <= 0:
			return false
		ammo[weapon] = int(ammo.get(weapon, 0)) - take
		trunk_ammo[weapon] = int(trunk_ammo.get(weapon, 0)) + take
	else:
		var take := mini(amount, int(trunk_ammo.get(weapon, 0)))
		if take <= 0:
			return false
		trunk_ammo[weapon] = int(trunk_ammo.get(weapon, 0)) - take
		ammo[weapon] = int(ammo.get(weapon, 0)) + take
	return true

func reset_on_fail() -> Dictionary:
	var penalty := mini(750, int(round(cash * 0.15)))
	cash = maxi(0, cash - penalty)
	cash_changed.emit(cash)
	set_wanted(0, false)
	ammo["pistol"] = 999
	ammo["smg"] = mini(int(ammo.get("smg", 0)), 30)
	ammo["shotgun"] = mini(int(ammo.get("shotgun", 0)), 6)
	active_weapon = "pistol"
	hp = get_max_hp()
	armor = 50.0
	active_mission_id = ""
	var sh := get_nearest_safehouse_pos(last_known_pos)
	save_game()
	return {"penalty": penalty, "respawn": sh["pos"], "safehouse": sh["name"]}

func save_game() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("meta", "schema_version", SCHEMA_VERSION)
	cfg.set_value("player", "cash", cash)
	cfg.set_value("player", "active_protagonist", active_protagonist)
	cfg.set_value("player", "ammo", ammo)
	cfg.set_value("player", "trunk_ammo", trunk_ammo)
	cfg.set_value("player", "outfit_idx", outfit_idx)
	cfg.set_value("player", "secret_jacket_unlocked", secret_jacket_unlocked)
	cfg.set_value("world", "time_of_day", time_of_day)
	cfg.set_value("world", "weather_state", weather_state)
	cfg.set_value("world", "radio_station", radio_station)
	cfg.set_value("world", "radio_4625_unlocked", radio_4625_unlocked)
	cfg.set_value("world", "day_cycle_count", day_cycle_count)
	cfg.set_value("story", "duo_trust", duo_trust)
	cfg.set_value("story", "completed_heists", completed_heists)
	cfg.set_value("story", "clues", clues)
	cfg.set_value("story", "quiet_beats_done", quiet_beats_done)
	cfg.set_value("story", "epilogue_id", epilogue_id)
	cfg.set_value("story", "sm_a_cases", sm_a_cases)
	cfg.set_value("story", "sm_a_done", sm_a_done)
	cfg.set_value("story", "sm_b_stage", sm_b_stage)
	cfg.set_value("story", "sm_b_done", sm_b_done)
	cfg.set_value("story", "m5_dump_missed", m5_dump_missed)
	cfg.set_value("story", "max_zero_revealed", max_zero_revealed)
	cfg.set_value("story", "badges", badges)
	cfg.set_value("story", "aggressive_post_game_heat", aggressive_post_game_heat)
	cfg.set_value("economy", "unlocked_safehouses", unlocked_safehouses)
	cfg.set_value("economy", "active_safehouse", active_safehouse)
	cfg.set_value("economy", "owned_properties", owned_properties)
	cfg.set_value("economy", "property_bank", property_bank)
	cfg.set_value("garages", "slots", garages)
	cfg.set_value("collectibles", "towers", collected_towers)
	cfg.set_value("collectibles", "stashes", collected_stashes)
	cfg.set_value("collectibles", "stunts", completed_stunts)
	cfg.set_value("collectibles", "side_jobs", completed_side_jobs)
	cfg.save(SAVE_PATH)

func load_game() -> bool:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return false
	if int(cfg.get_value("meta", "schema_version", -1)) != SCHEMA_VERSION:
		return false
	cash = int(cfg.get_value("player", "cash", 1000))
	active_protagonist = str(cfg.get_value("player", "active_protagonist", "lucia"))
	var loaded_ammo = cfg.get_value("player", "ammo", ammo)
	if typeof(loaded_ammo) == TYPE_DICTIONARY:
		ammo = loaded_ammo
	var loaded_trunk = cfg.get_value("player", "trunk_ammo", trunk_ammo)
	if typeof(loaded_trunk) == TYPE_DICTIONARY:
		trunk_ammo = loaded_trunk
	outfit_idx = int(cfg.get_value("player", "outfit_idx", 0))
	secret_jacket_unlocked = bool(cfg.get_value("player", "secret_jacket_unlocked", false))
	time_of_day = clampf(float(cfg.get_value("world", "time_of_day", 0.64)), 0.0, 1.0)
	weather_state = str(cfg.get_value("world", "weather_state", "CLEAR"))
	radio_station = int(cfg.get_value("world", "radio_station", 0))
	radio_4625_unlocked = bool(cfg.get_value("world", "radio_4625_unlocked", false))
	day_cycle_count = int(cfg.get_value("world", "day_cycle_count", 0))
	duo_trust = clampi(int(cfg.get_value("story", "duo_trust", 5)), 0, 10)
	completed_heists = _to_str_array(cfg.get_value("story", "completed_heists", []))
	clues = _to_str_array(cfg.get_value("story", "clues", []))
	quiet_beats_done = _to_str_array(cfg.get_value("story", "quiet_beats_done", []))
	epilogue_id = str(cfg.get_value("story", "epilogue_id", ""))
	sm_a_cases = _to_int_array(cfg.get_value("story", "sm_a_cases", []))
	sm_a_done = bool(cfg.get_value("story", "sm_a_done", false))
	sm_b_stage = int(cfg.get_value("story", "sm_b_stage", 0))
	sm_b_done = bool(cfg.get_value("story", "sm_b_done", false))
	m5_dump_missed = bool(cfg.get_value("story", "m5_dump_missed", false))
	max_zero_revealed = bool(cfg.get_value("story", "max_zero_revealed", false))
	badges = _to_str_array(cfg.get_value("story", "badges", []))
	aggressive_post_game_heat = bool(cfg.get_value("story", "aggressive_post_game_heat", false))
	unlocked_safehouses = _to_str_array(cfg.get_value("economy", "unlocked_safehouses", ["sh_motel"]))
	if unlocked_safehouses.is_empty():
		unlocked_safehouses = ["sh_motel"]
	active_safehouse = str(cfg.get_value("economy", "active_safehouse", "sh_motel"))
	owned_properties = _to_str_array(cfg.get_value("economy", "owned_properties", []))
	var pb = cfg.get_value("economy", "property_bank", {})
	if typeof(pb) == TYPE_DICTIONARY:
		property_bank = pb
	var gs = cfg.get_value("garages", "slots", garages)
	if typeof(gs) == TYPE_DICTIONARY:
		garages = gs
	collected_towers = _to_str_array(cfg.get_value("collectibles", "towers", []))
	collected_stashes = _to_str_array(cfg.get_value("collectibles", "stashes", []))
	completed_stunts = _to_str_array(cfg.get_value("collectibles", "stunts", []))
	var sj = cfg.get_value("collectibles", "side_jobs", {})
	if typeof(sj) == TYPE_DICTIONARY:
		completed_side_jobs = sj
	save_loaded.emit()
	return true

func reset_save() -> void:
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(SAVE_PATH)
	cash = 1000
	active_protagonist = "lucia"
	active_weapon = "pistol"
	ammo = {"pistol": 999, "smg": 120, "shotgun": 24}
	trunk_ammo = {"smg": 120, "shotgun": 24}
	duo_trust = 5
	completed_heists = []
	clues = []
	quiet_beats_done = []
	epilogue_id = ""
	sm_a_cases = []
	sm_a_done = false
	sm_b_stage = 0
	sm_b_done = false
	radio_4625_unlocked = false
	max_zero_revealed = false
	secret_jacket_unlocked = false
	aggressive_post_game_heat = false
	m5_dump_missed = false
	badges = []
	unlocked_safehouses = ["sh_motel"]
	active_safehouse = "sh_motel"
	owned_properties = []
	property_bank = {}
	collected_towers = []
	collected_stashes = []
	completed_stunts = []
	completed_side_jobs = {}
	garages = {"sh_motel": [{"model": "veh_coupe", "paint": 0, "engine": 0, "armor": 0, "handling": 0}], "sh_loft": [], "sh_cabin": []}
	set_wanted(0, false)
	cash_changed.emit(cash)
	trust_changed.emit(duo_trust, StoryData.get_trust_tier(duo_trust))

func _to_str_array(val) -> Array[String]:
	var out: Array[String] = []
	if typeof(val) == TYPE_ARRAY:
		for x in val:
			out.append(str(x))
	return out

func _to_int_array(val) -> Array[int]:
	var out: Array[int] = []
	if typeof(val) == TYPE_ARRAY:
		for x in val:
			out.append(int(x))
	return out
