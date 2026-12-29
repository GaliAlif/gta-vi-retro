class_name GpsRouter
extends RefCounted

## Lightweight A* pathfinder across road/bridge & water/swamp chunk graphs.

static func compute_route(from_pos: Vector3, to_pos: Vector3, mode: String = "land") -> Array[Vector3]:
	var graph := MiniLeonidaLayout.build_water_graph() if mode == "water" else MiniLeonidaLayout.build_road_graph()
	var start_id := _nearest_node(graph, from_pos)
	var goal_id := _nearest_node(graph, to_pos)
	if start_id == "" or goal_id == "":
		return [from_pos, to_pos]
	if start_id == goal_id:
		return [from_pos, to_pos]

	var open: Array[String] = [start_id]
	var came_from: Dictionary = {}
	var g_score: Dictionary = {start_id: 0.0}
	var f_score: Dictionary = {start_id: _heur(graph, start_id, goal_id)}

	while not open.is_empty():
		var best_idx := 0
		var best_f := float(f_score.get(open[0], INF))
		for i in range(1, open.size()):
			var f := float(f_score.get(open[i], INF))
			if f < best_f:
				best_f = f
				best_idx = i
		var cur: String = open[best_idx]
		if cur == goal_id:
			return _reconstruct(graph, came_from, cur, from_pos, to_pos)
		open.remove_at(best_idx)
		for nb in graph[cur]["neighbors"]:
			var step_cost: float = graph[cur]["pos"].distance_to(graph[nb]["pos"])
			var tent_g := float(g_score.get(cur, INF)) + step_cost
			if tent_g < float(g_score.get(nb, INF)):
				came_from[nb] = cur
				g_score[nb] = tent_g
				f_score[nb] = tent_g + _heur(graph, nb, goal_id)
				if not (nb in open):
					open.append(nb)

	# Fallback direct line if disconnected (e.g. Prison Island over water)
	return [from_pos, to_pos]

static func _nearest_node(graph: Dictionary, pos: Vector3) -> String:
	var best_id := ""
	var best_d := INF
	for nid in graph.keys():
		var d: float = pos.distance_to(graph[nid]["pos"])
		if d < best_d:
			best_d = d
			best_id = nid
	return best_id

static func _heur(graph: Dictionary, a: String, b: String) -> float:
	return graph[a]["pos"].distance_to(graph[b]["pos"])

static func _reconstruct(graph: Dictionary, came_from: Dictionary, cur: String, from_pos: Vector3, to_pos: Vector3) -> Array[Vector3]:
	var pts: Array[Vector3] = [to_pos]
	var node := cur
	while came_from.has(node):
		pts.append(graph[node]["pos"])
		node = came_from[node]
	pts.append(from_pos)
	pts.reverse()
	return pts
