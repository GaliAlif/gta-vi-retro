extends Node

## Dynamic rival gang simulation: Los Solis (Little Havana) & Bayou Runners (Everglades/Port).

const FACTIONS := {
	"los_solis": {
		"name": "LOS SOLIS",
		"color": Color(0.92, 0.22, 0.24),
		"accent": Color(0.95, 0.72, 0.18),
		"chunks": [Vector2i(0, 1), Vector2i(0, 2)],
		"vehicle": "veh_sedan",
	},
	"bayou_runners": {
		"name": "BAYOU RUNNERS",
		"color": Color(0.45, 0.56, 0.26),
		"accent": Color(0.90, 0.58, 0.18),
		"chunks": [Vector2i(1, 3), Vector2i(2, 3), Vector2i(0, 4)],
		"vehicle": "veh_airboat",
	},
}

var patrols: Array[Dictionary] = [] # lightweight global coords for minimap & encounters
var clash_active: bool = false
var last_clash_pos: Vector3 = Vector3.ZERO
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	_rng.seed = 462502
	_init_patrols()

func _init_patrols() -> void:
	patrols.clear()
	for fid in FACTIONS.keys():
		var f: Dictionary = FACTIONS[fid]
		for c in f["chunks"]:
			for i in range(2):
				var base := MiniLeonidaLayout.chunk_center(c)
				var offset := Vector3(_rng.randf_range(-70, 70), 0.1, _rng.randf_range(-70, 70))
				patrols.append({
					"faction": fid,
					"pos": base + offset,
					"dir": Vector3(_rng.randf_range(-1, 1), 0, _rng.randf_range(-1, 1)).normalized(),
					"chunk": c,
					"hostile": false,
					"hp": 100.0,
				})

func _process(delta: float) -> void:
	if not GameState.is_game_started or GameState.is_paused:
		return
	clash_active = false
	for p in patrols:
		var c: Vector2i = p["chunk"]
		var center := MiniLeonidaLayout.chunk_center(c)
		var pos: Vector3 = p["pos"] + p["dir"] * delta * 6.5
		if pos.distance_to(center) > 95.0:
			p["dir"] = (center - pos).normalized().rotated(Vector3.UP, _rng.randf_range(-0.4, 0.4))
		p["pos"] = pos
		# Dynamic clash check against active VCPD units
		for u in DispatchManager.active_units:
			if is_instance_valid(u) and u.global_position.distance_to(pos) < 30.0:
				clash_active = true
				last_clash_pos = pos
				p["hostile"] = true
				break

func get_faction_at(pos: Vector3) -> String:
	var c := MiniLeonidaLayout.world_to_chunk(pos)
	for fid in FACTIONS.keys():
		if c in FACTIONS[fid]["chunks"]:
			return fid
	return ""

func provoke_nearby(pos: Vector3, radius: float = 40.0) -> int:
	var count := 0
	for p in patrols:
		if p["pos"].distance_to(pos) <= radius:
			p["hostile"] = true
			count += 1
	return count
