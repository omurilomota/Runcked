extends RefCounted
## Grafo de waypoints com busca A*. Usado pelo vigia e pelos bots.

var nodes: Dictionary = {}
var adj: Dictionary = {} # id -> Array de {to, door, cost}
var edge_door: Dictionary = {} # "a|b" (ordenado) -> door id
var _cache: Dictionary = {} # "start>goal>blocked" -> Array

func setup(waypoints: Dictionary, edges: Array) -> void:
	nodes = waypoints
	adj.clear()
	edge_door.clear()
	for id in nodes.keys():
		adj[id] = []
	for e in edges:
		var a: String = e["a"]
		var b: String = e["b"]
		var door: String = e.get("door", "")
		if not adj.has(a) or not adj.has(b):
			push_warning("Aresta de navegação inválida: %s - %s" % [a, b])
			continue
		var cost: float = _dxz(nodes[a], nodes[b]) + (0.6 if door != "" else 0.0)
		adj[a].append({"to": b, "door": door, "cost": cost})
		adj[b].append({"to": a, "door": door, "cost": cost})
		var key := _edge_key(a, b)
		edge_door[key] = door

static func _edge_key(a: String, b: String) -> String:
	return (a + "|" + b) if a < b else (b + "|" + a)

static func _dxz(a: Vector3, b: Vector3) -> float:
	var dx := a.x - b.x
	var dz := a.z - b.z
	return sqrt(dx * dx + dz * dz)

func door_between(a: String, b: String) -> String:
	return edge_door.get(_edge_key(a, b), "")

## Retorna a lista de ids de waypoints (incluindo início e fim) ou [] se não houver caminho.
func find_path(start_id: String, goal_id: String, blocked_doors: Dictionary) -> Array:
	if start_id == goal_id:
		return [start_id]
	if not nodes.has(start_id) or not nodes.has(goal_id):
		return []
	var open: Array = [start_id]
	var came: Dictionary = {}
	var g_score: Dictionary = {start_id: 0.0}
	var f_score: Dictionary = {start_id: _dxz(nodes[start_id], nodes[goal_id])}
	var closed: Dictionary = {}
	while not open.is_empty():
		var best_i := 0
		var best_f: float = f_score.get(open[0], INF)
		for i in range(1, open.size()):
			var fi: float = f_score.get(open[i], INF)
			if fi < best_f:
				best_f = fi
				best_i = i
		var cur: String = open[best_i]
		if cur == goal_id:
			var path: Array = [cur]
			while came.has(cur):
				cur = came[cur]
				path.push_front(cur)
			return path
		open.remove_at(best_i)
		closed[cur] = true
		for edge in adj[cur]:
			var nxt: String = edge["to"]
			if closed.has(nxt):
				continue
			var door: String = edge["door"]
			if door != "" and blocked_doors.get(door, false):
				continue
			var tentative: float = g_score.get(cur, INF) + float(edge["cost"])
			if tentative < g_score.get(nxt, INF):
				came[nxt] = cur
				g_score[nxt] = tentative
				f_score[nxt] = tentative + _dxz(nodes[nxt], nodes[goal_id])
				if not open.has(nxt):
					open.append(nxt)
	return []

## Id do waypoint mais próximo (sem teste de visibilidade).
func nearest_id(pos: Vector3) -> String:
	var best := ""
	var best_d := INF
	for id in nodes.keys():
		var d := _dxz(pos, nodes[id])
		if d < best_d:
			best_d = d
			best = id
	return best

## Id do waypoint mais próximo com linha de visão XZ livre até ele.
func nearest_visible_id(pos: Vector3, boxes: Array, geom_script) -> String:
	var best := ""
	var best_d := INF
	var fallback := ""
	var fallback_d := INF
	for id in nodes.keys():
		var wp: Vector3 = nodes[id]
		var d := _dxz(pos, wp)
		if d < fallback_d:
			fallback_d = d
			fallback = id
		if d >= best_d:
			continue
		if geom_script.los_clear_xz(pos, wp, boxes):
			best_d = d
			best = id
	if best != "":
		return best
	return fallback

func random_neighbor_within(id: String, max_dist: float, rng) -> String:
	var options: Array = []
	if not adj.has(id):
		return ""
	var base: Vector3 = nodes[id]
	for edge in adj[id]:
		var to: String = edge["to"]
		if edge["door"] != "":
			continue
		if _dxz(base, nodes[to]) <= max_dist:
			options.append(to)
	if options.is_empty():
		return ""
	return options[rng.randi() % options.size()]

func path_length(path: Array) -> float:
	var total := 0.0
	for i in range(1, path.size()):
		total += _dxz(nodes[path[i - 1]], nodes[path[i]])
	return total
