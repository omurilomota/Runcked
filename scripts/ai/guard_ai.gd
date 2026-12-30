extends RefCounted
## IA do vigia: máquina de estados com percepção limitada.
## Estados: patrol, investigate, search, chase, capture, return.
## O vigia só sabe o que vê (cone + linha de visão), ouve (ruídos) e investiga.
## Ele não atravessa portas trancadas e não tem conhecimento mágico dos jogadores.

const CFG = preload("res://scripts/autoload/game_config.gd")
const Geom = preload("res://scripts/core/geom.gd")
const NavAgent = preload("res://scripts/core/nav_agent.gd")

var state_changes: Array = [] # [{t, from, to}] — útil para testes e depuração
var _last_logged_state := ""

func init(sim) -> void:
	var g: Dictionary = sim.guard
	var route: Array = sim.patrol_routes[int(g["route_idx"])]
	var best_i := 0
	var best_d := INF
	for i in route.size():
		var d := Geom.dxz(g["pos"], sim.waypoints[route[i]])
		if d < best_d:
			best_d = d
			best_i = i
	g["patrol_idx"] = (best_i + 1) % route.size()
	_last_logged_state = g["state"]

func _alerted(sim) -> bool:
	return sim.time < float(sim.guard.get("alert_until", 0.0))

func _set_state(sim, new_state: String) -> void:
	var g: Dictionary = sim.guard
	var old: String = g["state"]
	g["state"] = new_state
	g["state_timer"] = 0.0
	g["return_post"] = false
	NavAgent.reset(g)
	if new_state == "return":
		# Alterna a rota de patrulha ao retomar.
		g["route_idx"] = (int(g["route_idx"]) + 1) % sim.patrol_routes.size()
		g["patrol_idx"] = 0
		g["search_target"] = null
	if new_state == "chase":
		g["investigate_kind"] = ""
		g["investigate_region"] = ""
	if old != new_state:
		state_changes.append({"t": sim.time, "from": old, "to": new_state})
		if state_changes.size() > 200:
			state_changes.pop_front()
		_last_logged_state = new_state

## O vigia veria este ponto agora? (usado quando um jogador entra num esconderijo)
func guard_would_see(sim, target_pos: Vector3, crouch: bool) -> bool:
	var g: Dictionary = sim.guard
	var t: float = sim.time
	if t < float(g["stun_until"]):
		return false
	if g["state"] == "chase":
		# Em perseguição, o vigia tem certeza se o jogador estava visível.
		var tp = sim.player_by_id(int(g["target_pid"]))
		if not tp.is_empty():
			var d2 := Geom.dxz(g["pos"], target_pos)
			if d2 < 14.0 and t - float(g["last_seen_time"]) < 0.5:
				return true
	var dist := Geom.dxz(g["pos"], target_pos)
	var range_lim: float = CFG.GUARD_VIEW_RANGE
	if crouch:
		range_lim *= CFG.GUARD_VIEW_RANGE_CROUCH_FACTOR
	if _alerted(sim):
		range_lim *= CFG.ALERT_VIEW_MULT
	if sim.is_blackout():
		range_lim *= CFG.GUARD_VIEW_BLACKOUT_MULT
	if dist > range_lim:
		return false
	if dist > 0.001:
		var fwd := Geom.dir_from_yaw(g["yaw"])
		var dir := Vector3(target_pos.x - g["pos"].x, 0.0, target_pos.z - g["pos"].z) / dist
		if absf(fwd.angle_to(dir)) > deg_to_rad(CFG.GUARD_FOV_DEG) * 0.5:
			return false
	var eye := Vector3(g["pos"].x, CFG.GUARD_EYE_HEIGHT, g["pos"].z)
	var target := Vector3(target_pos.x, 0.85 if crouch else 1.25, target_pos.z)
	return sim.has_los(eye, target)

func _can_see(sim, p: Dictionary) -> bool:
	var g: Dictionary = sim.guard
	var t: float = sim.time
	if t < float(g["stun_until"]):
		return false
	if p["mode"] != "free" or p["hidden"] >= 0:
		return false
	var dist := Geom.dxz(g["pos"], p["pos"])
	var range_lim: float = CFG.GUARD_VIEW_RANGE
	if p["crouch"]:
		range_lim = CFG.GUARD_VIEW_RANGE * CFG.GUARD_VIEW_RANGE_CROUCH_FACTOR
	elif p["run"]:
		range_lim = CFG.GUARD_VIEW_RANGE_RUN
	if g["state"] == "chase":
		range_lim *= 1.15
	if _alerted(sim):
		range_lim *= CFG.ALERT_VIEW_MULT
	if sim.is_blackout():
		range_lim *= CFG.GUARD_VIEW_BLACKOUT_MULT
	if dist > range_lim:
		return false
	var fov: float = deg_to_rad(CFG.GUARD_CHASE_FOV_DEG) if g["state"] == "chase" else deg_to_rad(CFG.GUARD_FOV_DEG)
	if dist > 0.001:
		var fwd := Geom.dir_from_yaw(g["yaw"])
		var dir := Vector3(p["pos"].x - g["pos"].x, 0.0, p["pos"].z - g["pos"].z) / dist
		if absf(fwd.angle_to(dir)) > fov * 0.5:
			return false
	var eye := Vector3(g["pos"].x, CFG.GUARD_EYE_HEIGHT, g["pos"].z)
	var target := Vector3(p["pos"].x, 0.85 if p["crouch"] else 1.25, p["pos"].z)
	return sim.has_los(eye, target)

func step(sim, dt: float) -> void:
	var g: Dictionary = sim.guard
	var t: float = sim.time
	g["moving"] = false

	# --- Atordoado ---
	if t < float(g["stun_until"]):
		g["stun_prev"] = true
		g["pause_timer"] = 0.0
		return
	if g["stun_prev"]:
		g["stun_prev"] = false
		g["target_pid"] = -1
		g["suspect_hideout"] = ""
		g["investigate_kind"] = ""
		g["investigate_region"] = ""
		_start_search_at(sim, g["pos"], 2.5, false)
	g["state_timer"] = float(g["state_timer"]) + dt

	if g["suspect_hideout"] != "":
		if t > float(g["suspect_until"]):
			g["suspect_hideout"] = ""
		else:
			var h = sim.hideout_by_id.get(g["suspect_hideout"])
			if h != null:
				var hd := Geom.dxz(g["pos"], Vector3(h["x"], 0.0, h["z"]))
				if hd < 1.75:
					var occ: int = sim._hideout_occupant(h["id"])
					if occ != -1:
						sim.capture_player(occ)
						return
					g["suspect_hideout"] = ""

	# --- Percepção visual ---
	var seen: Array = []
	for p in sim.players:
		if _can_see(sim, p):
			seen.append(p)

	# --- Audição (ruídos novos desde o último tick) ---
	var noises: Array = sim.take_guard_noises()
	for n in noises:
		if str(n["kind"]) == "alarm" and str(n["source"]) != "guard":
			g["alert_until"] = maxf(float(g.get("alert_until", 0.0)), t + CFG.ALERT_TIME)

	var state: String = g["state"]
	var best_alarm = null
	var best_other = null
	for n in noises:
		if str(n["source"]) == "guard":
			continue
		var is_alarm: bool = str(n["kind"]) == "alarm"
		var nd := Geom.dxz(g["pos"], n["pos"])
		# O alarme de uma rota de fuga é global: o vigia sempre vai investigar.
		if not is_alarm and nd > float(n["radius"]):
			continue
		var region: String = sim.nav.nearest_id(n["pos"])
		if n["kind"] == "bottle":
			# Aprendeu que garrafas naquela região costumam ser distração.
			if t < float(g["decoy_ignore"].get(region, 0.0)):
				continue
		if is_alarm:
			if best_alarm == null or int(n["seq"]) > int(best_alarm["seq"]):
				best_alarm = n
		elif best_other == null or int(n["seq"]) > int(best_other["seq"]):
			best_other = n
	var best_n = best_alarm if best_alarm != null else best_other
	var seen_best = null
	var seen_dist := INF
	for p in seen:
		var dds := Geom.dxz(g["pos"], p["pos"])
		if dds < seen_dist:
			seen_dist = dds
			seen_best = p
	# O alarme de rota tem prioridade: vence até uma perseguição em andamento,
	# a menos que o fugitivo esteja colado no vigia.
	var alarm_focus: bool = best_alarm != null and state != "capture" and seen_dist > CFG.GUARD_ALARM_FOCUS_RANGE
	if alarm_focus:
		g["investigate_pos"] = best_alarm["pos"]
		g["investigate_kind"] = best_alarm["kind"]
		g["investigate_region"] = sim.nav.nearest_id(best_alarm["pos"])
		g["suspect_hideout"] = ""
		_set_state(sim, "investigate")
		state = "investigate"
	elif best_n != null and state != "capture" and state != "chase":
		g["investigate_pos"] = best_n["pos"]
		g["investigate_kind"] = best_n["kind"]
		g["investigate_region"] = sim.nav.nearest_id(best_n["pos"])
		g["suspect_hideout"] = ""
		_set_state(sim, "investigate")
		state = "investigate"

	if state == "chase":
		if not seen.is_empty():
			var target_pid: int = int(g["target_pid"])
			var chosen = null
			for p in seen:
				if int(p["id"]) == target_pid:
					chosen = p
					break
			if chosen == null:
				# Outro jogador apareceu: persegue o mais próximo.
				var bd := INF
				for p in seen:
					var dd := Geom.dxz(g["pos"], p["pos"])
					if dd < bd:
						bd = dd
						chosen = p
			g["target_pid"] = int(chosen["id"])
			g["last_seen_pos"] = chosen["pos"]
			g["last_seen_time"] = t
	elif not seen.is_empty():
		# A caminho de um alarme de rota o vigia não larga o portão por quem está longe.
		var pursuing_alarm: bool = state == "investigate" and str(g["investigate_kind"]) == "alarm" and seen_dist > CFG.GUARD_ALARM_FOCUS_RANGE
		if not pursuing_alarm:
			g["target_pid"] = int(seen_best["id"])
			g["last_seen_pos"] = seen_best["pos"]
			g["last_seen_time"] = t
			_set_state(sim, "chase")
			state = "chase"

	match state:
		"patrol":
			_state_patrol(sim, dt)
		"investigate":
			_state_investigate(sim, dt)
		"search":
			_state_search(sim, dt)
		"chase":
			_state_chase(sim, dt)
		"capture":
			_state_capture(sim, dt)
		"return":
			_state_return(sim, dt)

# ---------------------------------------------------------------------------

func _state_patrol(sim, dt: float) -> void:
	var g: Dictionary = sim.guard
	var route: Array = sim.patrol_routes[int(g["route_idx"])]
	if float(g["pause_timer"]) > 0.0:
		g["pause_timer"] = float(g["pause_timer"]) - dt
		g["yaw"] = Geom.wrap_angle(float(g["yaw"]) + float(g["scan_dir"]) * CFG.GUARD_TURN_SPEED * 0.7 * dt)
		if float(g["pause_timer"]) <= 0.0:
			NavAgent.reset(g)
		return
	var idx: int = int(g["patrol_idx"]) % route.size()
	var target_id: String = route[idx]
	var target: Vector3 = sim.waypoints[target_id]
	var speed: float = CFG.GUARD_WALK_SPEED * (CFG.ALERT_PATROL_MULT if _alerted(sim) else 1.0)
	var arrived: bool = NavAgent.move_to(sim, g, "guard", target, speed, dt, 0.55)
	if arrived:
		g["patrol_idx"] = (idx + 1) % route.size()
		g["pause_timer"] = CFG.GUARD_PATROL_PAUSE
		g["scan_dir"] = -float(g["scan_dir"])

func _state_investigate(sim, dt: float) -> void:
	var g: Dictionary = sim.guard
	var target: Vector3 = g["investigate_pos"]
	var is_alarm: bool = str(g["investigate_kind"]) == "alarm"
	# Alarme de rota: vai direto ao local na velocidade de perseguição e busca por 8 s.
	var speed: float = CFG.GUARD_CHASE_SPEED if is_alarm else CFG.GUARD_INVESTIGATE_SPEED * (CFG.ALERT_PATROL_MULT if _alerted(sim) else 1.0)
	var stop: float = 2.0 if is_alarm else 0.85
	var arrived: bool = NavAgent.move_to(sim, g, "guard", target, speed, dt, stop)
	if arrived or float(g["state_timer"]) > CFG.GUARD_INVESTIGATE_TIMEOUT:
		var center: Vector3 = target if arrived else g["pos"]
		var dur: float = CFG.GUARD_ALARM_SEARCH if is_alarm else (2.6 if g["investigate_kind"] == "bottle" else 4.2)
		_start_search_at(sim, center, dur, true)

func _start_search_at(sim, center: Vector3, duration: float, keep_decoy_info: bool) -> void:
	var g: Dictionary = sim.guard
	g["target_pid"] = -1
	if not keep_decoy_info:
		g["investigate_kind"] = ""
		g["investigate_region"] = ""
	g["search_center"] = center
	g["search_until"] = sim.time + duration
	g["search_next"] = sim.time
	g["search_visited"] = []
	g["search_target"] = null
	_set_state(sim, "search")

func _state_search(sim, dt: float) -> void:
	var g: Dictionary = sim.guard
	var t: float = sim.time
	if t >= float(g["search_until"]):
		_finish_search(sim)
		return
	if g["search_target"] == null and t >= float(g["search_next"]):
		g["search_next"] = t + 1.2
		var center_id: String = sim.nav.nearest_id(g["search_center"])
		var nb: String = sim.nav.random_neighbor_within(center_id, 7.0, sim.rng)
		if nb != "" and not g["search_visited"].has(nb):
			g["search_visited"].append(nb)
			g["search_target"] = sim.waypoints[nb]
			NavAgent.reset(g)
		else:
			g["scan_dir"] = -float(g["scan_dir"])
	if g["search_target"] != null:
		var arrived: bool = NavAgent.move_to(sim, g, "guard", g["search_target"], CFG.GUARD_SEARCH_SPEED, dt, 0.5)
		if arrived:
			g["search_target"] = null
			g["search_next"] = t + 0.9
	else:
		g["yaw"] = Geom.wrap_angle(float(g["yaw"]) + float(g["scan_dir"]) * CFG.GUARD_TURN_SPEED * dt)

func _finish_search(sim) -> void:
	var g: Dictionary = sim.guard
	var kind: String = g["investigate_kind"]
	var region: String = g["investigate_region"]
	if region != "":
		if kind == "bottle":
			var c: int = int(g["decoy_counts"].get(region, 0)) + 1
			if c >= CFG.GUARD_DECOY_LEARN_COUNT:
				g["decoy_ignore"][region] = sim.time + CFG.GUARD_DECOY_IGNORE_TIME
				g["decoy_counts"][region] = 0
			else:
				g["decoy_counts"][region] = c
		else:
			g["decoy_counts"][region] = 0
			g["decoy_ignore"].erase(region)
	g["investigate_kind"] = ""
	g["investigate_region"] = ""
	g["search_target"] = null
	_set_state(sim, "return")
	# Depois de checar o alarme de uma rota, o vigia volta ao posto antes de retomar a ronda.
	g["return_post"] = kind == "alarm"

func _state_chase(sim, dt: float) -> void:
	var g: Dictionary = sim.guard
	var t: float = sim.time
	var target = sim.player_by_id(int(g["target_pid"]))
	if target.is_empty() or target["mode"] != "free" or target["hidden"] >= 0:
		_start_search_at(sim, g["last_seen_pos"], CFG.GUARD_SEARCH_TIME * 0.7, false)
		return
	var d := Geom.dxz(g["pos"], target["pos"])
	if d < CFG.CAPTURE_RANGE:
		var eye := Vector3(g["pos"].x, CFG.GUARD_EYE_HEIGHT, g["pos"].z)
		var chest := Vector3(target["pos"].x, 1.1, target["pos"].z)
		if sim.has_los(eye, chest):
			sim.capture_player(int(target["id"]))
			return
	if t - float(g["last_seen_time"]) > CFG.GUARD_LOSE_SIGHT_TIME:
		_start_search_at(sim, g["last_seen_pos"], CFG.GUARD_SEARCH_TIME, false)
		return
	var goal: Vector3 = g["last_seen_pos"]
	var arrived: bool = NavAgent.move_to(sim, g, "guard", goal, CFG.GUARD_CHASE_SPEED, dt, 0.25)
	if arrived and t - float(g["last_seen_time"]) > 0.35:
		_start_search_at(sim, g["last_seen_pos"], CFG.GUARD_SEARCH_TIME, false)

func _state_capture(sim, dt: float) -> void:
	var g: Dictionary = sim.guard
	if float(g["state_timer"]) >= CFG.GUARD_CAPTURE_TIME:
		g["pause_timer"] = 0.0
		_set_state(sim, "return")

func _state_return(sim, dt: float) -> void:
	var g: Dictionary = sim.guard
	var route: Array = sim.patrol_routes[int(g["route_idx"])]
	var to_post: bool = bool(g.get("return_post", false))
	var anchor: Vector3 = sim.spawns["guard"] if to_post else g["pos"]
	var best_i := 0
	var best_d := INF
	for i in route.size():
		var d := Geom.dxz(anchor, sim.waypoints[route[i]])
		if d < best_d:
			best_d = d
			best_i = i
	var target: Vector3 = sim.spawns["guard"] if to_post else sim.waypoints[route[best_i]]
	var speed: float = CFG.GUARD_INVESTIGATE_SPEED * (CFG.ALERT_PATROL_MULT if _alerted(sim) else 1.0)
	var arrived: bool = NavAgent.move_to(sim, g, "guard", target, speed, dt, 0.6)
	if arrived:
		g["patrol_idx"] = (best_i + 1) % route.size()
		if int(g["patrol_idx"]) == 0:
			g["route_idx"] = (int(g["route_idx"]) + 1) % sim.patrol_routes.size()
		_set_state(sim, "patrol")
		g["pause_timer"] = 0.0
