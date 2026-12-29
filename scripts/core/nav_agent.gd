extends RefCounted
## Controlador de navegação por waypoints (usado pelo vigia e pelos bots).
## O "actor" é o dicionário do personagem e guarda o cache do caminho
## nas chaves nav_goal, nav_path, nav_key, nav_prev.

const Geom = preload("res://scripts/core/geom.gd")

static func reset(actor: Dictionary) -> void:
	actor["nav_key"] = ""
	actor["nav_path"] = []
	actor["nav_prev"] = ""
	actor["nav_goal_key"] = ""
	actor["nav_goal_pos"] = Vector3.ZERO

## Move o ator em direção a target. Retorna true ao chegar em stop_dist do alvo.
## actor_kind: "guard" ou "player" (para abertura de portas normais).
static func move_to(sim, actor: Dictionary, actor_kind: String, target: Vector3, speed: float, dt: float, stop_dist: float) -> bool:
	var pos: Vector3 = actor["pos"]
	var dist_goal := Geom.dxz(pos, target)
	if dist_goal <= stop_dist:
		actor["nav_path"] = []
		return true

	var goal_id: String = sim.nav.nearest_visible_id(target, sim.blocking, Geom)
	var goal_key := goal_id + "@" + str(int(target.x * 10.0)) + "," + str(int(target.z * 10.0))

	# Recalcula o caminho se o alvo mudou ou o caminho acabou.
	if actor["nav_goal_key"] != goal_key or actor["nav_path"].is_empty():
		var start_id: String = sim.nav.nearest_visible_id(pos, sim.blocking, Geom)
		var path: Array = sim.nav.find_path(start_id, goal_id, sim.blocked_doors())
		if path.size() > 0 and path[0] == start_id:
			path.remove_at(0)
		actor["nav_path"] = path
		actor["nav_prev"] = start_id
		actor["nav_goal_key"] = goal_key

	var path: Array = actor["nav_path"]
	var moved := false
	# Consome waypoints já alcançados e abre portas normais no caminho.
	var guard_iters := 0
	while not path.is_empty() and guard_iters < 4:
		guard_iters += 1
		var next_id: String = path[0]
		var wp: Vector3 = sim.waypoints[next_id]
		var prev_id: String = actor["nav_prev"]
		var door_id: String = sim.nav.door_between(prev_id, next_id)
		if door_id != "":
			var door: Dictionary = sim.door_by_id[door_id]
			if not door["open"]:
				if door["locked"]:
					# Caminho inválido (porta trancada). Recalcula no próximo passo.
					actor["nav_path"] = []
					actor["nav_goal_key"] = ""
					break
				var dpos := Vector3(door["x"], 0.0, door["z"])
				if Geom.dxz(pos, dpos) < 2.4 + float(door["w"]) * 0.3:
					sim.force_open_door(door_id, actor_kind)
		var d_wp := Geom.dxz(pos, wp)
		if d_wp < 0.5:
			path.remove_at(0)
			actor["nav_prev"] = next_id
			continue
		# Se o próximo waypoint já é visível, vai direto (caminho mais curto).
		var dir := Vector3(wp.x - pos.x, 0.0, wp.z - pos.z)
		var dyaw := Geom.yaw_from_dir(dir)
		_move_actor(sim, actor, dir.normalized(), speed, dt, dyaw)
		moved = true
		break

	if not moved and path.is_empty():
		# Último trecho: direto até o ponto alvo.
		var dir2 := Vector3(target.x - pos.x, 0.0, target.z - pos.z)
		if dir2.length() > 0.01:
			_move_actor(sim, actor, dir2.normalized(), speed, dt, Geom.yaw_from_dir(dir2))
	return Geom.dxz(actor["pos"], target) <= stop_dist

static func _move_actor(sim, actor: Dictionary, dir: Vector3, speed: float, dt: float, yaw: float) -> void:
	var radius: float = actor.get("radius", 0.35)
	var before: Vector3 = actor["pos"]
	# Jogadores (dicts com "id") respeitam a própria rota reivindicada; o vigia usa -1.
	var pid: int = int(actor.get("id", -1))
	var new_pos: Vector3 = sim.move_pos(before, dir * speed * dt, radius, pid)
	actor["pos"] = new_pos
	var turn_speed: float = actor.get("turn_speed", 10.0)
	actor["yaw"] = Geom.turn_toward(actor["yaw"], yaw, turn_speed * dt)
	if Geom.dxz(before, new_pos) > 0.0001:
		actor["moving"] = true
