class_name MiniLeonidaLayout
extends RefCounted

## Deterministic 5x5 streaming chunk layout (1280x1280 m) across 7 Mini-Leonida biomes.

const GRID_CHUNKS := 5
const CHUNK_SIZE := 256.0
const WORLD_SIZE := 1280.0
const ROAD_SPACING := 64.0
const ROAD_WIDTH := 14.0
const CRUISE_ALTITUDE := 26.0

enum Biome {
	VICE_BEACH,
	DOWNTOWN,
	LITTLE_HAVANA,
	PORT_AIRSTRIP,
	EVERGLADES,
	VICE_KEYS,
	PRISON_ISLAND,
	OCEAN,
}

const BIOME_NAMES := {
	Biome.VICE_BEACH: "VICE BEACH",
	Biome.DOWNTOWN: "DOWNTOWN VICE",
	Biome.LITTLE_HAVANA: "LITTLE HAVANA",
	Biome.PORT_AIRSTRIP: "PORT & AIRSTRIP",
	Biome.EVERGLADES: "EVERGLADES",
	Biome.VICE_KEYS: "VICE KEYS",
	Biome.PRISON_ISLAND: "PRISON ISLAND",
	Biome.OCEAN: "OPEN OCEAN",
}

const VEHICLE_SPECS := {
	"veh_coupe": {"domain": "land", "max_speed": 34.0, "accel": 28.0, "turn": 2.9, "grip_n": 8.5, "grip_d": 2.1, "hp": 140.0, "name": "COUPE"},
	"veh_sedan": {"domain": "land", "max_speed": 28.0, "accel": 22.0, "turn": 2.5, "grip_n": 9.2, "grip_d": 2.6, "hp": 170.0, "name": "SEDAN"},
	"veh_police": {"domain": "land", "max_speed": 32.0, "accel": 26.0, "turn": 2.8, "grip_n": 9.5, "grip_d": 2.6, "hp": 190.0, "name": "VCPD CRUISER"},
	"veh_suv": {"domain": "land", "max_speed": 26.0, "accel": 20.0, "turn": 2.1, "grip_n": 8.8, "grip_d": 3.0, "hp": 290.0, "name": "TACTICAL SUV"},
	"veh_swat_van": {"domain": "land", "max_speed": 24.0, "accel": 17.0, "turn": 1.8, "grip_n": 9.5, "grip_d": 3.5, "hp": 420.0, "name": "SWAT VAN"},
	"veh_cash_van": {"domain": "land", "max_speed": 25.0, "accel": 16.0, "turn": 1.9, "grip_n": 9.0, "grip_d": 3.0, "hp": 320.0, "name": "CASH VAN"},
	"veh_offroad": {"domain": "land", "max_speed": 29.0, "accel": 24.0, "turn": 2.6, "grip_n": 8.2, "grip_d": 2.4, "hp": 240.0, "name": "BAYOU 4X4"},
	"veh_sport_moto": {"domain": "land", "max_speed": 38.0, "accel": 34.0, "turn": 3.4, "grip_n": 10.2, "grip_d": 2.8, "hp": 90.0, "name": "STREET MOTO"},
	"veh_moto_cop": {"domain": "land", "max_speed": 36.0, "accel": 32.0, "turn": 3.2, "grip_n": 10.0, "grip_d": 2.8, "hp": 110.0, "name": "MOTO COP"},
	"veh_speedboat": {"domain": "water", "max_speed": 33.0, "accel": 22.0, "turn": 2.4, "grip_n": 5.2, "grip_d": 1.8, "hp": 180.0, "name": "SPEEDBOAT"},
	"veh_airboat": {"domain": "water", "max_speed": 28.0, "accel": 20.0, "turn": 3.1, "grip_n": 4.2, "grip_d": 1.4, "hp": 160.0, "name": "AIRBOAT"},
	"veh_seaplane": {"domain": "air", "max_speed": 48.0, "accel": 24.0, "turn": 1.7, "grip_n": 4.0, "grip_d": 2.0, "hp": 220.0, "name": "SEAPLANE"},
	"veh_heli": {"domain": "air", "max_speed": 38.0, "accel": 26.0, "turn": 2.5, "grip_n": 6.5, "grip_d": 4.5, "hp": 260.0, "name": "HELICOPTER"},
}

static func biome_color(b: int) -> Color:
	match b:
		Biome.VICE_BEACH: return Color(0.92, 0.62, 0.68, 0.85)
		Biome.DOWNTOWN: return Color(0.22, 0.26, 0.42, 0.90)
		Biome.LITTLE_HAVANA: return Color(0.76, 0.44, 0.28, 0.88)
		Biome.PORT_AIRSTRIP: return Color(0.38, 0.38, 0.40, 0.90)
		Biome.EVERGLADES: return Color(0.18, 0.36, 0.22, 0.92)
		Biome.VICE_KEYS: return Color(0.26, 0.72, 0.64, 0.88)
		Biome.PRISON_ISLAND: return Color(0.42, 0.44, 0.48, 0.92)
		_: return Color(0.08, 0.44, 0.60, 0.92)

const CHUNK_BIOMES := [
	# Row 0 (North)
	[Biome.DOWNTOWN, Biome.DOWNTOWN, Biome.OCEAN, Biome.VICE_BEACH, Biome.PRISON_ISLAND],
	# Row 1 (Mid-N)
	[Biome.LITTLE_HAVANA, Biome.DOWNTOWN, Biome.OCEAN, Biome.VICE_BEACH, Biome.OCEAN],
	# Row 2 (Center)
	[Biome.LITTLE_HAVANA, Biome.DOWNTOWN, Biome.OCEAN, Biome.VICE_BEACH, Biome.OCEAN],
	# Row 3 (Mid-S)
	[Biome.PORT_AIRSTRIP, Biome.EVERGLADES, Biome.EVERGLADES, Biome.OCEAN, Biome.OCEAN],
	# Row 4 (South)
	[Biome.PORT_AIRSTRIP, Biome.EVERGLADES, Biome.OCEAN, Biome.VICE_KEYS, Biome.VICE_KEYS],
]

const CHUNK_LABELS := {
	Vector2i(0, 0): "Downtown N — Loft SH#2",
	Vector2i(1, 0): "Downtown Core — VCPD HQ & Gallery",
	Vector2i(2, 0): "North Bay Bridge",
	Vector2i(3, 0): "Vice Beach N — Motel SH#1 & Pawn",
	Vector2i(4, 0): "Prison Island",
	Vector2i(0, 1): "Little Havana N — Los Solis",
	Vector2i(1, 1): "Downtown S — Arcade & Radio Twr",
	Vector2i(2, 1): "Biscayne Bridge E-W",
	Vector2i(3, 1): "Vice Beach Core — Neon Club",
	Vector2i(4, 1): "Atlantic Ocean N",
	Vector2i(0, 2): "Little Havana S — Suburbia",
	Vector2i(1, 2): "Causeway West Hub",
	Vector2i(2, 2): "Biscayne Bay C",
	Vector2i(3, 2): "Vice Beach S — Ocean Diner",
	Vector2i(4, 2): "Vice Beach Pier",
	Vector2i(0, 3): "Port & Airstrip — Hangar",
	Vector2i(1, 3): "Everglades W — Cabin SH#3",
	Vector2i(2, 3): "Everglades E — Airboat Trails",
	Vector2i(3, 3): "Causeway South Bridge",
	Vector2i(4, 3): "Atlantic Ocean S — Ghost Ship",
	Vector2i(0, 4): "Industrial Bay — Docks",
	Vector2i(1, 4): "Everglades Deep",
	Vector2i(2, 4): "Sea Channel",
	Vector2i(3, 4): "Vice Keys W — Lighthouse",
	Vector2i(4, 4): "Vice Keys E — Mansion",
}

static func chunk_center(coord: Vector2i) -> Vector3:
	return Vector3((coord.x + 0.5) * CHUNK_SIZE, 0.0, (coord.y + 0.5) * CHUNK_SIZE)

static func world_to_chunk(pos: Vector3) -> Vector2i:
	var cx := clampi(int(floor(pos.x / CHUNK_SIZE)), 0, GRID_CHUNKS - 1)
	var cz := clampi(int(floor(pos.z / CHUNK_SIZE)), 0, GRID_CHUNKS - 1)
	return Vector2i(cx, cz)

static func get_biome(coord: Vector2i) -> int:
	if coord.x < 0 or coord.x >= GRID_CHUNKS or coord.y < 0 or coord.y >= GRID_CHUNKS:
		return Biome.OCEAN
	return CHUNK_BIOMES[coord.y][coord.x]

static func get_biome_name_at(pos: Vector3) -> String:
	var b := get_biome(world_to_chunk(pos))
	return BIOME_NAMES.get(b, "MINI-LEONIDA")

static func is_water_chunk(coord: Vector2i) -> bool:
	return get_biome(coord) == Biome.OCEAN

static func is_swamp_chunk(coord: Vector2i) -> bool:
	return get_biome(coord) == Biome.EVERGLADES

static func is_bridge_chunk(coord: Vector2i) -> bool:
	return coord in [Vector2i(2, 0), Vector2i(2, 1), Vector2i(3, 3)]

static func is_drivable_surface(pos: Vector3) -> String:
	var c := world_to_chunk(pos)
	var local_x := pos.x - c.x * CHUNK_SIZE
	var local_z := pos.z - c.y * CHUNK_SIZE
	if is_bridge_chunk(c):
		if c == Vector2i(3, 3) and absf(local_x - 128.0) <= 10.5:
			return "bridge"
		if c in [Vector2i(2, 0), Vector2i(2, 1)] and absf(local_z - 128.0) <= 10.5:
			return "bridge"
		return "water"
	if c == Vector2i(4, 2) and local_x <= 142.0 and absf(local_z - 128.0) <= 16.0:
		return "bridge" # Vice Beach Pier deck
	if c == Vector2i(4, 0):
		if absf(local_x - 128.0) <= 78.0 and absf(local_z - 128.0) <= 78.0:
			return "land"
		if absf(local_x - 84.0) <= 10.0 and local_z >= 135.0 and local_z <= 185.0:
			return "bridge" # Prison south jetty
		return "water"
	var b := get_biome(c)
	if b == Biome.OCEAN:
		return "water"
	if b == Biome.EVERGLADES:
		return "swamp"
	return "land"

static func get_player_spawn() -> Vector3:
	return Vector3(3.5 * CHUNK_SIZE, 0.2, 1.5 * CHUNK_SIZE + 36.0)

static func get_safehouses() -> Array[Dictionary]:
	return [
		{
			"id": "sh_motel",
			"name": "STARLITE MOTEL",
			"chunk": Vector2i(3, 0),
			"pos": Vector3(3.35 * CHUNK_SIZE, 0.1, 0.35 * CHUNK_SIZE),
			"cost": 0,
			"biome": "VICE BEACH",
		},
		{
			"id": "sh_loft",
			"name": "DOWNTOWN LOFT",
			"chunk": Vector2i(0, 0),
			"pos": Vector3(0.55 * CHUNK_SIZE, 0.1, 0.45 * CHUNK_SIZE),
			"cost": 15000,
			"biome": "DOWNTOWN VICE",
		},
		{
			"id": "sh_cabin",
			"name": "EVERGLADES CABIN",
			"chunk": Vector2i(1, 3),
			"pos": Vector3(1.40 * CHUNK_SIZE, 0.1, 3.45 * CHUNK_SIZE),
			"cost": 10000,
			"biome": "EVERGLADES",
		},
	]

static func get_businesses() -> Array[Dictionary]:
	return [
		{
			"id": "biz_boat_dock",
			"name": "BOAT DOCK",
			"chunk": Vector2i(4, 2),
			"pos": Vector3(4.18 * CHUNK_SIZE, 0.1, 2.55 * CHUNK_SIZE),
			"cost": 12000,
			"income": 600,
			"spawn_vehicle": "veh_speedboat",
			"perk": "FREE SPEEDBOAT",
		},
		{
			"id": "biz_neon_club",
			"name": "NEON CLUB",
			"chunk": Vector2i(3, 1),
			"pos": Vector3(3.32 * CHUNK_SIZE, 0.1, 1.48 * CHUNK_SIZE),
			"cost": 20000,
			"income": 1000,
			"spawn_vehicle": "veh_coupe",
			"perk": "-50% SPRAY & PAY",
		},
		{
			"id": "biz_hangar",
			"name": "AIRSTRIP HANGAR",
			"chunk": Vector2i(0, 3),
			"pos": Vector3(0.50 * CHUNK_SIZE, 0.1, 3.45 * CHUNK_SIZE),
			"cost": 25000,
			"income": 1200,
			"spawn_vehicle": "veh_seaplane",
			"perk": "FREE SEAPLANE",
		},
	]

static func get_spray_shops() -> Array[Dictionary]:
	return [
		{"id": "spray_vb", "name": "SPRAY & PAY VB", "chunk": Vector2i(3, 2), "pos": Vector3(3.30 * CHUNK_SIZE, 0.1, 2.68 * CHUNK_SIZE)},
		{"id": "spray_dt", "name": "SPRAY & PAY DT", "chunk": Vector2i(1, 0), "pos": Vector3(1.28 * CHUNK_SIZE, 0.1, 0.72 * CHUNK_SIZE)},
		{"id": "spray_lh", "name": "SPRAY & PAY LH", "chunk": Vector2i(0, 2), "pos": Vector3(0.68 * CHUNK_SIZE, 0.1, 2.40 * CHUNK_SIZE)},
	]

static func get_ammu_shops() -> Array[Dictionary]:
	return [
		{"id": "ammu_vb", "name": "AMMU-BAY VB", "chunk": Vector2i(3, 1), "pos": Vector3(3.68 * CHUNK_SIZE, 0.1, 1.32 * CHUNK_SIZE)},
		{"id": "ammu_dt", "name": "AMMU-BAY DT", "chunk": Vector2i(1, 1), "pos": Vector3(1.72 * CHUNK_SIZE, 0.1, 1.38 * CHUNK_SIZE)},
		{"id": "ammu_lh", "name": "AMMU-BAY LH", "chunk": Vector2i(0, 1), "pos": Vector3(0.72 * CHUNK_SIZE, 0.1, 1.62 * CHUNK_SIZE)},
	]

static func get_robbable_stores() -> Array[Dictionary]:
	return [
		{"id": "store_bodega_lh", "name": "SOLIS BODEGA", "chunk": Vector2i(0, 2), "pos": Vector3(0.32 * CHUNK_SIZE, 0.1, 2.35 * CHUNK_SIZE), "payout": 650, "stars": 1},
		{"id": "store_kiosk_vb", "name": "SUNSET KIOSK", "chunk": Vector2i(3, 2), "pos": Vector3(3.72 * CHUNK_SIZE, 0.1, 2.35 * CHUNK_SIZE), "payout": 500, "stars": 1},
		{"id": "store_market_dt", "name": "METRO MART", "chunk": Vector2i(1, 1), "pos": Vector3(1.32 * CHUNK_SIZE, 0.1, 1.68 * CHUNK_SIZE), "payout": 900, "stars": 2},
		{"id": "store_bait_eg", "name": "GATOR BAIT SHOP", "chunk": Vector2i(1, 3), "pos": Vector3(1.66 * CHUNK_SIZE, 0.1, 3.68 * CHUNK_SIZE), "payout": 750, "stars": 1},
		{"id": "store_cargo_pt", "name": "DOCK PAWN", "chunk": Vector2i(0, 4), "pos": Vector3(0.60 * CHUNK_SIZE, 0.1, 4.35 * CHUNK_SIZE), "payout": 1100, "stars": 2},
		{"id": "store_keys_gift", "name": "KEYS SHELL SHOP", "chunk": Vector2i(3, 4), "pos": Vector3(3.45 * CHUNK_SIZE, 0.1, 4.45 * CHUNK_SIZE), "payout": 850, "stars": 1},
	]

static func get_side_jobs() -> Array[Dictionary]:
	return [
		{"id": "job_street_race", "type": "street_race", "name": "DOWNTOWN DRIFT", "chunk": Vector2i(1, 1), "pos": Vector3(1.48 * CHUNK_SIZE, 0.1, 1.50 * CHUNK_SIZE), "reward": 2000},
		{"id": "job_airboat_race", "type": "airboat_race", "name": "BAYOU SLALOM", "chunk": Vector2i(2, 3), "pos": Vector3(2.38 * CHUNK_SIZE, 0.1, 3.50 * CHUNK_SIZE), "reward": 2400},
		{"id": "job_smuggler", "type": "smuggler_courier", "name": "KEYS DROP RUN", "chunk": Vector2i(0, 4), "pos": Vector3(0.82 * CHUNK_SIZE, 0.1, 4.62 * CHUNK_SIZE), "reward": 3000},
		{"id": "job_gang_contract", "type": "gang_contract", "name": "SOLIS CONTRACT", "chunk": Vector2i(0, 1), "pos": Vector3(0.35 * CHUNK_SIZE, 0.1, 1.48 * CHUNK_SIZE), "reward": 2600},
		{"id": "job_vigilante", "type": "vigilante_rescue", "name": "COASTAL INTERCEPT", "chunk": Vector2i(1, 0), "pos": Vector3(1.62 * CHUNK_SIZE, 0.1, 0.48 * CHUNK_SIZE), "reward": 1800},
	]

static func get_signal_towers() -> Array[Dictionary]:
	# Placed at clear intersection-adjacent plazas (local 156, 98) away from building blocks
	var pts := [
		Vector2i(0, 0), Vector2i(1, 1), Vector2i(3, 0), Vector2i(4, 0),
		Vector2i(0, 2), Vector2i(0, 4), Vector2i(1, 4), Vector2i(4, 4),
	]
	var out: Array[Dictionary] = []
	for i in range(pts.size()):
		var c: Vector2i = pts[i]
		var offset := Vector3(28.0, 0.1, -30.0) if c != Vector2i(4, 0) else Vector3(-44.0, 0.1, 46.0)
		out.append({
			"id": "tower_%d" % i,
			"chunk": c,
			"pos": chunk_center(c) + offset,
			"reward": 500,
		})
	return out

static func get_stashes() -> Array[Dictionary]:
	# All coordinates verified clear of building colliders across all 7 biomes
	var coords := [
		Vector3(3.56 * CHUNK_SIZE, 0.2, 0.62 * CHUNK_SIZE),
		Vector3(3.36 * CHUNK_SIZE, 0.2, 1.38 * CHUNK_SIZE),
		Vector3(3.88 * CHUNK_SIZE, 0.2, 2.58 * CHUNK_SIZE),
		Vector3(4.30 * CHUNK_SIZE, 0.2, 1.35 * CHUNK_SIZE),
		Vector3(4.33 * CHUNK_SIZE, 0.2, 0.66 * CHUNK_SIZE), # Prison Island south jetty
		Vector3(1.40 * CHUNK_SIZE, 0.2, 0.36 * CHUNK_SIZE),
		Vector3(0.40 * CHUNK_SIZE, 0.2, 0.60 * CHUNK_SIZE),
		Vector3(0.38 * CHUNK_SIZE, 0.2, 1.38 * CHUNK_SIZE),
		Vector3(0.62 * CHUNK_SIZE, 0.2, 2.62 * CHUNK_SIZE),
		Vector3(0.22 * CHUNK_SIZE, 0.2, 3.66 * CHUNK_SIZE),
		Vector3(1.25 * CHUNK_SIZE, 0.2, 4.70 * CHUNK_SIZE),
		Vector3(2.68 * CHUNK_SIZE, 0.2, 3.22 * CHUNK_SIZE),
		Vector3(2.45 * CHUNK_SIZE, 0.2, 2.45 * CHUNK_SIZE),
		Vector3(3.62 * CHUNK_SIZE, 0.2, 4.35 * CHUNK_SIZE),
		Vector3(4.78 * CHUNK_SIZE, 0.2, 4.65 * CHUNK_SIZE),
	]
	var out: Array[Dictionary] = []
	for i in range(coords.size()):
		out.append({
			"id": "stash_%d" % i,
			"chunk": world_to_chunk(coords[i]),
			"pos": coords[i],
			"reward": 400,
		})
	return out

static func get_stunt_ramps() -> Array[Dictionary]:
	var specs := [
		[Vector3(2.25 * CHUNK_SIZE, 0.0, 1.50 * CHUNK_SIZE), 90.0],
		[Vector3(2.75 * CHUNK_SIZE, 0.0, 0.50 * CHUNK_SIZE), -90.0],
		[Vector3(3.50 * CHUNK_SIZE, 0.0, 3.22 * CHUNK_SIZE), 180.0],
		[Vector3(3.50 * CHUNK_SIZE, 0.0, 3.78 * CHUNK_SIZE), 0.0],
		[Vector3(3.82 * CHUNK_SIZE, 0.0, 1.50 * CHUNK_SIZE), 0.0],
		[Vector3(3.82 * CHUNK_SIZE, 0.0, 2.15 * CHUNK_SIZE), 180.0],
		[Vector3(1.50 * CHUNK_SIZE, 0.0, 1.22 * CHUNK_SIZE), 90.0],
		[Vector3(0.50 * CHUNK_SIZE, 0.0, 2.15 * CHUNK_SIZE), 0.0],
		[Vector3(0.70 * CHUNK_SIZE, 0.0, 3.65 * CHUNK_SIZE), 90.0],
		[Vector3(0.45 * CHUNK_SIZE, 0.0, 4.55 * CHUNK_SIZE), -90.0],
		[Vector3(3.25 * CHUNK_SIZE, 0.0, 4.50 * CHUNK_SIZE), 90.0],
		[Vector3(4.25 * CHUNK_SIZE, 0.0, 4.50 * CHUNK_SIZE), 0.0],
	]
	var out: Array[Dictionary] = []
	for i in range(specs.size()):
		var p: Vector3 = specs[i][0]
		out.append({
			"id": "stunt_%d" % i,
			"chunk": world_to_chunk(p),
			"pos": p,
			"yaw": specs[i][1],
			"reward": 350 + (i % 4) * 150,
		})
	return out

static func get_roadblock_anchors() -> Array[Dictionary]:
	return [
		{"id": "rb_vb_n", "pos": Vector3(3.5 * CHUNK_SIZE, 0.0, 0.85 * CHUNK_SIZE), "yaw": 0.0, "is_bridge": false},
		{"id": "rb_vb_s", "pos": Vector3(3.5 * CHUNK_SIZE, 0.0, 2.15 * CHUNK_SIZE), "yaw": 0.0, "is_bridge": false},
		{"id": "rb_dt_core", "pos": Vector3(1.5 * CHUNK_SIZE, 0.0, 0.80 * CHUNK_SIZE), "yaw": 0.0, "is_bridge": false},
		{"id": "rb_lh", "pos": Vector3(0.5 * CHUNK_SIZE, 0.0, 1.80 * CHUNK_SIZE), "yaw": 0.0, "is_bridge": false},
		{"id": "br_ew_n", "pos": Vector3(2.5 * CHUNK_SIZE, 0.0, 0.5 * CHUNK_SIZE), "yaw": 90.0, "is_bridge": true},
		{"id": "br_ew_mid", "pos": Vector3(2.5 * CHUNK_SIZE, 0.0, 1.5 * CHUNK_SIZE), "yaw": 90.0, "is_bridge": true},
		{"id": "br_keys", "pos": Vector3(3.5 * CHUNK_SIZE, 0.0, 3.5 * CHUNK_SIZE), "yaw": 0.0, "is_bridge": true},
	]

static func get_story_landmarks() -> Dictionary:
	return {
		"m1_diner": Vector3(3.46 * CHUNK_SIZE, 0.1, 2.45 * CHUNK_SIZE),
		"m2_pawn": Vector3(3.62 * CHUNK_SIZE, 0.1, 0.45 * CHUNK_SIZE),
		"m3_start": Vector3(0.52 * CHUNK_SIZE, 0.1, 2.55 * CHUNK_SIZE),
		"m3_bridge": Vector3(2.50 * CHUNK_SIZE, 0.1, 1.50 * CHUNK_SIZE),
		"m3_drop": Vector3(1.42 * CHUNK_SIZE, 0.1, 1.52 * CHUNK_SIZE),
		"m4_arcade": Vector3(1.36 * CHUNK_SIZE, 0.1, 1.38 * CHUNK_SIZE),
		"m4_vault": Vector3(1.50 * CHUNK_SIZE, -20.0, 0.50 * CHUNK_SIZE),
		"m4_vcpd": Vector3(1.45 * CHUNK_SIZE, 0.1, 0.35 * CHUNK_SIZE),
		"m5_mansion": Vector3(4.55 * CHUNK_SIZE, 0.1, 4.42 * CHUNK_SIZE),
		"m5_dumpster": Vector3(2.35 * CHUNK_SIZE, 0.1, 3.35 * CHUNK_SIZE),
		"m6_gallery": Vector3(1.62 * CHUNK_SIZE, 0.1, 0.62 * CHUNK_SIZE),
		"m6_pier": Vector3(4.40 * CHUNK_SIZE, 0.1, 2.50 * CHUNK_SIZE),
		"ending_a_tower": Vector3(1.50 * CHUNK_SIZE + 68.0, 0.1, 1.50 * CHUNK_SIZE - 68.0),
		"ending_b_dock": Vector3(4.65 * CHUNK_SIZE, 0.1, 4.68 * CHUNK_SIZE),
		"sma_cases": [
			Vector3(3.72 * CHUNK_SIZE, 0.15, 2.75 * CHUNK_SIZE),
			Vector3(4.32 * CHUNK_SIZE, 0.15, 0.62 * CHUNK_SIZE), # Prison Island jetty
			Vector3(3.38 * CHUNK_SIZE, 0.15, 4.65 * CHUNK_SIZE), # Vice Keys W
		],
		"sma_payphone": Vector3(3.84 * CHUNK_SIZE, 0.1, 2.15 * CHUNK_SIZE),
		"smb_lifeguard": Vector3(4.12 * CHUNK_SIZE, 0.1, 2.65 * CHUNK_SIZE),
		"smb_ghost_ship": Vector3(4.52 * CHUNK_SIZE, 0.15, 3.55 * CHUNK_SIZE),
		"neon_billboard": Vector3(3.32 * CHUNK_SIZE, 7.5, 1.35 * CHUNK_SIZE),
	}

static func build_road_graph() -> Dictionary:
	# Node id -> {pos: Vector3, neighbors: Array[String], kind: String}
	var graph: Dictionary = {}
	for row in range(GRID_CHUNKS):
		for col in range(GRID_CHUNKS):
			var c := Vector2i(col, row)
			if is_water_chunk(c) and not is_bridge_chunk(c):
				continue
			var nid := "r_%d_%d" % [col, row]
			var kind := "bridge" if is_bridge_chunk(c) else ("swamp" if is_swamp_chunk(c) else "land")
			graph[nid] = {"pos": chunk_center(c), "neighbors": [], "kind": kind, "chunk": c}
	for nid in graph.keys():
		var c: Vector2i = graph[nid]["chunk"]
		for dir in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nb := "r_%d_%d" % [c.x + dir.x, c.y + dir.y]
			if graph.has(nb):
				graph[nid]["neighbors"].append(nb)
	return graph

static func build_water_graph() -> Dictionary:
	var graph: Dictionary = {}
	for row in range(GRID_CHUNKS):
		for col in range(GRID_CHUNKS):
			var c := Vector2i(col, row)
			var b := get_biome(c)
			if b in [Biome.OCEAN, Biome.EVERGLADES, Biome.PORT_AIRSTRIP, Biome.VICE_KEYS, Biome.PRISON_ISLAND]:
				var nid := "w_%d_%d" % [col, row]
				graph[nid] = {
					"pos": chunk_center(c),
					"neighbors": [],
					"kind": "swamp" if b == Biome.EVERGLADES else "water",
					"chunk": c,
				}
	for nid in graph.keys():
		var c: Vector2i = graph[nid]["chunk"]
		for dir in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nb := "w_%d_%d" % [c.x + dir.x, c.y + dir.y]
			if graph.has(nb):
				graph[nid]["neighbors"].append(nb)
	return graph
