extends RefCounted
## IA dos bots fugitivos.
## Percepção limitada: os bots só conhecem itens, o vigia e ruídos que
## efetivamente veem ou ouvem. Navegam pelo grafo de waypoints, abrem portas
## normais, arrombam/destrancam rotas com os itens do time, resgatam aliados,
## se escondem, usam garrafas e tentam escapar.

const CFG = preload("res://scripts/autoload/game_config.gd")
const Geom = preload("res://scripts/core/geom.gd")
const NavAgent = preload("res://scripts/core/nav_agent.gd")

var sim
var ctl: Dictionary = {} # pid -> estado do controlador do bot
var _shared_noises: Array = []

func init(sim_ref) -> void:
	sim = sim_ref
	ctl.clear()

func forget(pid: int) -> void:
	ctl.erase(pid)

# ---------------------------------------------------------------------------
# Loop
# ---------------------------------------------------------------------------

func step(sim_ref, dt: float) -> void:
	var t: float = sim.time
	_shared_noises = sim.take_bot_noises()
	for p in sim.players:
		if not p["is_bot"]:
			continue
		if p["mode"] == "escaped":
			continue
		if p["mode"] == "detained":
			sim.set_input(int(p["id"]), Vector2.ZERO, false, false, false)
			continue
		var c: Dictionary = _ensure_ctl(p)
		if p["hidden"] < 0:
			_observe(p, c)
		elif c["state"] != "hidden":
			c["state"] = "hidden"
			c["hide_until"] = t + 3.0
		c["think_timer"] = float(c["think_timer"]) - dt
		if float(c["think_timer"]) <= 0.0:
			c["think_timer"] = CFG.BOT_THINK_INTERVAL + float(sim.rng.randi() % 5) * 0.12
			_think(p, c)
		_act(p, c, dt)

func _ensure_ctl(p: Dictionary) -> Dictionary:
	var pid: int = int(p["id"])
	if ctl.has(pid):
		return ctl[pid]
	var c := {
		"think_timer": 1.5 + float(sim.rng.randi() % 20) * 0.15,
		"state": "idle",
		"target_pos": p["pos"],
		"run": false,
		"plan": "",
		"plan_switch_cd": 0.0,
		"visited": {},
		"known_items": {},
		"guard_seen_pos": Vector3.ZERO, "guard_seen_time": -100.0,
		"guard_heard_pos": Vector3.ZERO, "guard_heard_time": -100.0,
		"guard_visible": false,
		"throw_cd": 0.0, "hide_cd": 0.0, "use_cd": 0.0,
		"evade_until": 0.0,
		"hideout_id": "", "hide_until": 0.0,
		"item_id": "", "poi_key": "", "poi_type": "", "door_id": "", "zone_id": "",
		"rescue_target": -1,
		"wait_until": 0.0,
		"poi_done_at": 0.0,
		"lure_done": false,
		"last_pos": p["pos"], "stuck_timer": 0.0, "stuck_hits": 0,
		"fallback_toggle": 0,
	}
	ctl[pid] = c
	_choose_plan(p, c, true)
	return c

# ---------------------------------------------------------------------------
# Percepção
# ---------------------------------------------------------------------------

func _observe(p: Dictionary, c: Dictionary) -> void:
	var t: float = sim.time
	var eye_h: float = CFG.CROUCH_EYE_HEIGHT if p["crouch"] else CFG.EYE_HEIGHT
	var eye: Vector3 = Vector3(p["pos"].x, eye_h, p["pos"].z)
	var fwd := Geom.dir_from_yaw(p["yaw"])
	var half_fov: float = deg_to_rad(CFG.BOT_FOV_DEG) * 0.5

	# --- Vigia (visão) ---
	c["guard_visible"] = false
	var g: Dictionary = sim.guard
	var dg := Geom.dxz(p["pos"], g["pos"])
	if dg < CFG.BOT_VIEW_RANGE:
		var dirg := Vector3(g["pos"].x - p["pos"].x, 0.0, g["pos"].z - p["pos"].z)
		var ang_ok: bool = dg < 0.01 or absf(fwd.angle_to(dirg / dg)) <= half_fov
		if ang_ok and sim.has_los(eye, Vector3(g["pos"].x, 1.3, g["pos"].z)):
			c["guard_seen_pos"] = g["pos"]
			c["guard_seen_time"] = t
			c["guard_visible"] = true

	# --- Ruídos (vigia e outros) ---
	for n in _shared_noises:
		var src = n["source"]
		if str(src) == "guard":
			var d: float = Geom.dxz(p["pos"], n["pos"])
			if d <= float(n["radius"]) * 1.15:
				if t - float(c["guard_seen_time"]) > 0.15:
					c["guard_heard_pos"] = n["pos"]
					c["guard_heard_time"] = t

	# --- Itens no chão ---
	for it in sim.items:
		if not it["available"]:
			continue
		if c["known_items"].has(it["id"]):
			continue
		var d2: float = Geom.dxz(p["pos"], it["pos"])
		if d2 > CFG.BOT_ITEM_VIEW_RANGE:
			continue
		if d2 > 0.01:
			var diri := Vector3(it["pos"].x - p["pos"].x, 0.0, it["pos"].z - p["pos"].z)
			if absf(fwd.angle_to(diri / d2)) > half_fov:
				continue
		if d2 > 1.6 and not sim.has_los(eye, Vector3(it["pos"].x, 0.5, it["pos"].z)):
			continue
		c["known_items"][it["id"]] = true

## Retorna [conhece, pos, idade, é_visão] sobre o vigia.
func _guard_info(p: Dictionary, c: Dictionary) -> Array:
	var t: float = sim.time
	if t - float(c["guard_seen_time"]) < 1.2:
		return [true, c["guard_seen_pos"], t - float(c["guard_seen_time"]), true]
	if t - float(c["guard_heard_time"]) < 2.8:
		return [true, c["guard_heard_pos"], t - float(c["guard_heard_time"]), false]
	return [false, Vector3.ZERO, 999.0, false]

func _guard_has_los_to(p: Dictionary, guard_pos: Vector3) -> bool:
	var geye := Vector3(guard_pos.x, CFG.GUARD_EYE_HEIGHT, guard_pos.z)
	var chest: Vector3 = Vector3(p["pos"].x, 0.85 if p["crouch"] else 1.25, p["pos"].z)
	return sim.has_los(geye, chest)

# ---------------------------------------------------------------------------
# Decisão
# ---------------------------------------------------------------------------

func _think(p: Dictionary, c: Dictionary) -> void:
	var t: float = sim.time
	var pid: int = int(p["id"])
	var team: int = int(p["team"])
	var ally = _teammate(p)
	var gi: Array = _guard_info(p, c)
	var know_guard: bool = gi[0]
	var guard_pos: Vector3 = gi[1]
	var guard_age: float = gi[2]
	var guard_is_visual: bool = gi[3]
	var gdist := 999.0
	if know_guard:
		gdist = Geom.dxz(p["pos"], guard_pos)

	# ---- Em esconderijo ----
	if p["hidden"] >= 0:
		c["state"] = "hidden"
		return

	# ---- Evasão ----
	if know_guard and gdist < CFG.BOT_GUARD_EVADE_DIST:
		if c["state"] != "evade" and c["state"] != "hide":
			_begin_evade(p, c, guard_pos, gdist, guard_age, guard_is_visual)
		elif c["state"] == "evade" and t >= float(c["evade_until"]):
			_begin_evade(p, c, guard_pos, gdist, guard_age, guard_is_visual)
		return
	if c["state"] == "evade" and t < float(c["evade_until"]):
		return
	if c["state"] == "hide" and c["hideout_id"] != "":
		return

	# ---- Rota aberta? Ir para a zona de extração ----
	var open_zone: String = sim.nearest_open_zone(p["pos"])
	if open_zone != "":
		var zc: Vector3 = sim.zone_center(open_zone)
		var zdist_guard := 999.0
		if know_guard:
			zdist_guard = Geom.dxz(zc, guard_pos)
		if zdist_guard < 11.0 and sim.time_left > 25.0:
			if c["state"] != "wait" or str(c["zone_id"]) != "escape:" + open_zone:
				var wp := _wait_point(zc, 10.0, guard_pos, know_guard)
				c["state"] = "wait"
				c["zone_id"] = "escape:" + open_zone
				c["target_pos"] = wp
				c["run"] = true
				c["wait_until"] = t + 9.0
				NavAgent.reset(p)
			elif t > float(c["wait_until"]):
				c["state"] = "zone"
				c["zone_id"] = open_zone
				c["target_pos"] = zc
				c["run"] = true
				NavAgent.reset(p)
			return
		if c["state"] != "zone" or str(c["zone_id"]) != open_zone:
			c["state"] = "zone"
			c["zone_id"] = open_zone
			c["target_pos"] = zc
			c["run"] = true
			NavAgent.reset(p)
		return

	# ---- Resgate de aliado detido ----
	if ally != null and ally["mode"] == "detained":
		var det: Vector3 = sim.detain_pos
		var gd_det := 999.0
		if know_guard:
			gd_det = Geom.dxz(guard_pos, det)
		if gd_det > CFG.BOT_RESCUE_SAFE_GUARD_DIST or not know_guard:
			if c["state"] != "rescue":
				c["state"] = "rescue"
				c["target_pos"] = det
				c["run"] = true
				c["rescue_target"] = int(ally["id"])
				c["lure_done"] = false
				NavAgent.reset(p)
			return
		# Vigia perto do posto: esperar em segurança e tentar atrair com garrafa.
		var has_bottle: bool = sim.find_inv(p, "bottle") >= 0
		if has_bottle and t >= float(c["throw_cd"]) and not c["lure_done"]:
			if c["state"] != "lure":
				var lp := _wait_point(det, 11.0, guard_pos, know_guard)
				if Geom.dxz(lp, det) > 30.0:
					lp = det + Vector3(0.0, 0.0, 9.0)
				c["state"] = "lure"
				c["target_pos"] = lp
				c["run"] = true
				NavAgent.reset(p)
		else:
			if c["state"] != "wait" or str(c["zone_id"]) != "rescue_wait":
				var wp2 := _wait_point(det, 11.0, guard_pos, know_guard)
				c["state"] = "wait"
				c["zone_id"] = "rescue_wait"
				c["target_pos"] = wp2
				c["run"] = true
				c["wait_until"] = t + 2.0
				NavAgent.reset(p)
		return
	elif c["state"] == "rescue":
		c["state"] = "idle"
		c["think_timer"] = 0.0

	# ---- Plano para abrir uma rota ----
	if str(c["plan"]) == "":
		_choose_plan(p, c, true)
	var plan: String = c["plan"]
	var need_type: String = "key" if plan == "A" else "crowbar"
	var i_have: bool = sim.find_inv(p, need_type) >= 0
	var ally_has: bool = ally != null and ally["mode"] == "free" and sim.find_inv(ally, need_type) >= 0

	if i_have:
		var door_id := "portao_principal" if plan == "A" else "portao_servico"
		if c["state"] != "door" or str(c["door_id"]) != door_id:
			c["state"] = "door"
			c["door_id"] = door_id
			c["target_pos"] = _door_approach(door_id)
			c["run"] = false
			NavAgent.reset(p)
		return

	if ally_has:
		var zid := "A" if plan == "A" else "B"
		if c["state"] != "wait" or str(c["zone_id"]) != "ally:" + zid:
			var zc2: Vector3 = sim.zone_center(zid)
			c["state"] = "wait"
			c["zone_id"] = "ally:" + zid
			c["target_pos"] = _wait_point(zc2, 6.0, Vector3.ZERO, false)
			c["run"] = false
			c["wait_until"] = t + 999.0
			NavAgent.reset(p)
		return

	# Item do plano já visível/conhecido?
	var known_id: String = _nearest_known_item_of_type(p, c, need_type)
	if known_id != "":
		var it: Dictionary = _item_by_id(known_id)
		if it != null and not it["available"]:
			c["known_items"].erase(known_id)
			known_id = ""
	var it2: Dictionary = {}
	if known_id != "":
		it2 = _item_by_id(known_id)
		if _yield_to_human(p, ally, it2):
			known_id = ""
	if known_id != "":
		if c["state"] != "item" or str(c["item_id"]) != known_id:
			c["state"] = "item"
			c["item_id"] = known_id
			c["target_pos"] = it2["pos"]
			c["run"] = false
			NavAgent.reset(p)
		return

	# Próximo ponto de surgimento não visitado do tipo necessário.
	var poi_idx: int = _next_poi_index(p, c, need_type, ally)
	if poi_idx >= 0:
		var key := "%s:%d" % [need_type, poi_idx]
		if c["state"] != "poi" or str(c["poi_key"]) != key:
			c["state"] = "poi"
			c["poi_key"] = key
			c["poi_type"] = need_type
			c["target_pos"] = sim.item_points[need_type][poi_idx]
			c["run"] = false
			c["stuck_hits"] = 0
			c["poi_done_at"] = 0.0
			NavAgent.reset(p)
		return

	# Nada mais para procurar neste plano: tenta o outro.
	if t >= float(c["plan_switch_cd"]):
		var other := "B" if plan == "A" else "A"
		var other_type: String = "crowbar" if other == "B" else "key"
		var any_poi := false
		for i in sim.item_points[other_type].size():
			if not c["visited"].has("%s:%d" % [other_type, i]):
				any_poi = true
				break
		if any_poi or (ally != null and sim.find_inv(ally, other_type) >= 0):
			c["plan"] = other
			c["plan_switch_cd"] = t + 6.0
			c["state"] = "idle"
			c["think_timer"] = 0.0
		else:
			# Ambos os planos esgotados: espera perto de uma zona (algum time pode abrir).
			if c["state"] != "wait" or not str(c["zone_id"]).begins_with("fallback"):
				var fz := "A" if int(c["fallback_toggle"]) % 2 == 0 else "B"
				c["fallback_toggle"] = int(c["fallback_toggle"]) + 1
				var fzc: Vector3 = sim.zone_center(fz)
				c["state"] = "wait"
				c["zone_id"] = "fallback:" + fz
				c["target_pos"] = _wait_point(fzc, 6.0, Vector3.ZERO, false)
				c["run"] = false
				c["wait_until"] = t + 12.0
				NavAgent.reset(p)
			elif t > float(c["wait_until"]):
				c["plan_switch_cd"] = t
				c["think_timer"] = 0.0

func _choose_plan(p: Dictionary, c: Dictionary, initial: bool) -> void:
	var team: int = int(p["team"])
	var ally = _teammate(p)
	var my_key: bool = sim.find_inv(p, "key") >= 0
	var my_crow: bool = sim.find_inv(p, "crowbar") >= 0
	var ally_key: bool = ally != null and sim.find_inv(ally, "key") >= 0
	var ally_crow: bool = ally != null and sim.find_inv(ally, "crowbar") >= 0
	if my_key and not my_crow:
		c["plan"] = "A"
	elif my_crow and not my_key:
		c["plan"] = "B"
	elif ally_key and not ally_crow:
		c["plan"] = "B"
	elif ally_crow and not ally_key:
		c["plan"] = "A"
	elif my_key:
		c["plan"] = "A"
	elif my_crow:
		c["plan"] = "B"
	elif ally != null and ally["is_bot"] and ctl.has(int(ally["id"])) and str(ctl[int(ally["id"])]["plan"]) != "":
		# Bots do mesmo time escolhem planos diferentes quando possível.
		c["plan"] = "B" if str(ctl[int(ally["id"])]["plan"]) == "A" else "A"
	else:
		c["plan"] = "A" if sim.rng.randi() % 2 == 0 else "B"
	c["plan_switch_cd"] = sim.time + 6.0

func _teammate(p: Dictionary) -> Variant:
	for q in sim.players:
		if q["id"] != p["id"] and q["team"] == p["team"]:
			return q
	return null

func _item_by_id(item_id: String) -> Variant:
	for it in sim.items:
		if it["id"] == item_id:
			return it
	return null

func _nearest_known_item_of_type(p: Dictionary, c: Dictionary, type: String) -> String:
	var best := ""
	var best_d := INF
	for id in c["known_items"].keys():
		var it = _item_by_id(id)
		if it == null or not it["available"] or it["type"] != type:
			continue
		var d := Geom.dxz(p["pos"], it["pos"])
		if d < best_d:
			best_d = d
			best = id
	return best

func _yield_to_human(p: Dictionary, ally, it: Variant) -> bool:
	if ally == null or it == null or ally["is_bot"] or ally["mode"] != "free":
		return false
	var d_human := Geom.dxz(ally["pos"], it["pos"])
	var d_me := Geom.dxz(p["pos"], it["pos"])
	return d_human + 1.5 < d_me and d_human < 14.0

func _next_poi_index(p: Dictionary, c: Dictionary, type: String, ally) -> int:
	var pts: Array = sim.item_points[type]
	var order: Array = []
	for i in pts.size():
		if not c["visited"].has("%s:%d" % [type, i]):
			order.append(i)
	order.sort_custom(func(a, b): return Geom.dxz(p["pos"], pts[a]) < Geom.dxz(p["pos"], pts[b]))
	for i in order:
		var pos: Vector3 = pts[i]
		# Deixa para o jogador humano o ponto em que ele já está mais perto.
		if ally != null and not ally["is_bot"] and ally["mode"] == "free":
			if Geom.dxz(ally["pos"], pos) + 2.0 < Geom.dxz(p["pos"], pos) and Geom.dxz(ally["pos"], pos) < 10.0:
				continue
		return i
	return -1

# ---------------------------------------------------------------------------
# Evasão
# ---------------------------------------------------------------------------

func _begin_evade(p: Dictionary, c: Dictionary, guard_pos: Vector3, gdist: float, guard_age: float, guard_visual: bool) -> void:
	var t: float = sim.time
	var pid: int = int(p["id"])

	# 1) Golpe com pé de cabra se o vigia está colado.
	if gdist < 2.1 and sim.find_inv(p, "crowbar") >= 0 and t >= float(c["use_cd"]):
		sim.cmd_select(pid, sim.find_inv(p, "crowbar"))
		sim.set_look(pid, Geom.yaw_from_dir(guard_pos - p["pos"]))
		sim.cmd_use(pid, 0.0)
		c["use_cd"] = t + 1.0

	# 2) Garrafa no vigia (pode atordoar) quando está a até ~8 m.
	if gdist >= 2.5 and gdist < 8.5 and sim.find_inv(p, "bottle") >= 0 and t >= float(c["throw_cd"]) and guard_age < 0.8:
		var d: Vector3 = guard_pos - p["pos"]
		sim.set_look(pid, Geom.yaw_from_dir(d))
		sim.cmd_select(pid, sim.find_inv(p, "bottle"))
		var pitch: float = -0.25 if gdist < 7.0 else -0.05
		sim.cmd_use(pid, pitch)
		c["throw_cd"] = t + 3.5
		c["state"] = "idle"
		c["think_timer"] = 0.0
		return

	# 3) Esconderijo próximo, se o vigia não está vendo.
	if t >= float(c["hide_cd"]) and not (guard_visual and _guard_has_los_to(p, guard_pos)):
		var hid := _pick_hideout(p, guard_pos)
		if hid != "":
			c["state"] = "hide"
			c["hideout_id"] = hid
			c["run"] = true
			NavAgent.reset(p)
			return

	# 4) Correr para o ponto mais seguro.
	var dest := _pick_evade_point(p, guard_pos)
	c["state"] = "evade"
	c["target_pos"] = dest
	c["run"] = true
	c["evade_until"] = t + CFG.BOT_EVADE_TIME
	NavAgent.reset(p)

func _pick_hideout(p: Dictionary, guard_pos: Vector3) -> String:
	var best := ""
	var best_d: float = CFG.BOT_USE_HIDEOUT_DIST
	for h in sim.hideouts:
		if sim._hideout_occupant(h["id"]) != -1:
			continue
		var hp := Vector3(h["x"], 0.0, h["z"])
		var d := Geom.dxz(p["pos"], hp)
		if d > best_d:
			continue
		if Geom.dxz(hp, guard_pos) < 5.0:
			continue
		best_d = d
		best = h["id"]
	return best

func _pick_evade_point(p: Dictionary, guard_pos: Vector3) -> Vector3:
	var best: Vector3 = p["pos"]
	var best_score := -INF
	for id in sim.waypoints.keys():
		var wp: Vector3 = sim.waypoints[id]
		var gd := Geom.dxz(wp, guard_pos)
		var bd := Geom.dxz(wp, p["pos"])
		if bd > 26.0:
			continue
		var score := gd - 0.35 * bd
		if score > best_score:
			best_score = score
			best = wp
	return best

func _wait_point(center: Vector3, desired: float, guard_pos: Vector3, use_guard: bool) -> Vector3:
	var best: Vector3 = center
	var best_score := -INF
	for id in sim.waypoints.keys():
		var wp: Vector3 = sim.waypoints[id]
		var d := Geom.dxz(wp, center)
		if d < 3.5 or d > desired + 8.0:
			continue
		var score := -absf(d - desired)
		if use_guard:
			var gd := Geom.dxz(wp, guard_pos)
			if gd < 9.0:
				continue
			score += minf(gd, 22.0) * 0.05
		if score > best_score:
			best_score = score
			best = wp
	return best

func _door_approach(door_id: String) -> Vector3:
	if door_id == "portao_principal":
		return sim.waypoints["ext_a"]
	return sim.waypoints["p_esc"]

# ---------------------------------------------------------------------------
# Execução (movimento e interações)
# ---------------------------------------------------------------------------

func _act(p: Dictionary, c: Dictionary, dt: float) -> void:
	var t: float = sim.time
	var pid: int = int(p["id"])
	var state: String = c["state"]
	sim.set_input(pid, Vector2.ZERO, false, false, state == "rescue")

	match state:
		"idle":
			return
		"zone":
			var arrived_z: bool = NavAgent.move_to(sim, p, "player", c["target_pos"], CFG.BOT_RUN_SPEED, dt, 0.4)
			if arrived_z:
				_check_stuck(p, c, dt, false)
			return
		"item":
			var it = _item_by_id(c["item_id"])
			if it == null or not it["available"]:
				c["state"] = "idle"
				c["think_timer"] = 0.0
				c["known_items"].erase(c["item_id"])
				return
			var arrived_i: bool = NavAgent.move_to(sim, p, "player", c["target_pos"], CFG.BOT_SPEED, dt, 1.25)
			if arrived_i or Geom.dxz(p["pos"], c["target_pos"]) < 1.55:
				# Confere se o item é o mais próximo antes de interagir.
				sim.cmd_interact(pid)
				if not it["available"]:
					c["known_items"].erase(c["item_id"])
					c["state"] = "idle"
					c["think_timer"] = 0.6
				elif p["inv"].size() >= CFG.INVENTORY_SIZE:
					c["state"] = "idle"
					c["think_timer"] = 0.0
			_check_stuck(p, c, dt, true)
			return
		"poi":
			var arrived_p: bool = NavAgent.move_to(sim, p, "player", c["target_pos"], CFG.BOT_SPEED, dt, 0.55)
			if arrived_p or Geom.dxz(p["pos"], c["target_pos"]) < 0.8:
				if float(c["poi_done_at"]) <= 0.0:
					c["poi_done_at"] = t + CFG.BOT_POI_SEARCH_TIME
					NavAgent.reset(p)
				if t >= float(c["poi_done_at"]):
					# Não encontrou o item aqui: marca como visitado.
					c["poi_done_at"] = 0.0
					c["visited"][c["poi_key"]] = true
					c["state"] = "idle"
					c["think_timer"] = 0.0
					c["stuck_hits"] = 0
				else:
					# Procura visualmente ao redor antes de seguir.
					sim.set_look(pid, float(p["yaw"]) + 0.07)
					return
			_check_stuck(p, c, dt, true)
			return
		"door":
			var arrived_d: bool = NavAgent.move_to(sim, p, "player", c["target_pos"], CFG.BOT_SPEED, dt, 0.4)
			if arrived_d or Geom.dxz(p["pos"], c["target_pos"]) < 1.0:
				var need: String = "key" if str(c["door_id"]) == "portao_principal" else "crowbar"
				var did: String = c["door_id"]
				if sim.door_is_open(did):
					c["state"] = "idle"
					c["think_timer"] = 0.0
					return
				var idx: int = sim.find_inv(p, need)
				if idx < 0:
					c["state"] = "idle"
					c["think_timer"] = 0.0
					return
				sim.cmd_select(pid, idx)
				var box := _door_box(sim.door_by_id[did])
				if Geom.dist_to_box_xz(p["pos"], box) <= (2.8 if need == "key" else 2.6):
					sim.cmd_use(pid, 0.0)
				if sim.door_is_open(did):
					c["state"] = "idle"
					c["think_timer"] = 0.0
			_check_stuck(p, c, dt, true)
			return
		"rescue":
			var ally = sim.player_by_id(int(c["rescue_target"]))
			if ally.is_empty() or ally["mode"] != "detained":
				c["state"] = "idle"
				c["think_timer"] = 0.0
				return
			var arrived_r: bool = NavAgent.move_to(sim, p, "player", c["target_pos"], CFG.BOT_RUN_SPEED, dt, 1.5)
			if arrived_r:
				# Fica parado segurando E (o sim processa o resgate).
				return
			return
		"evade":
			var arrived_e: bool = NavAgent.move_to(sim, p, "player", c["target_pos"], CFG.BOT_RUN_SPEED, dt, 0.7)
			if arrived_e:
				c["state"] = "idle"
				c["think_timer"] = 0.0
			_check_stuck(p, c, dt, true)
			return
		"hide":
			var h = sim.hideout_by_id.get(c["hideout_id"])
			if h == null:
				c["state"] = "idle"
				c["hideout_id"] = ""
				c["think_timer"] = 0.0
				return
			var hp := Vector3(h["x"], 0.0, h["z"])
			var arrived_h: bool = NavAgent.move_to(sim, p, "player", hp, CFG.BOT_RUN_SPEED, dt, 1.85)
			if arrived_h or Geom.dxz(p["pos"], hp) < 2.4:
				sim.cmd_interact(pid)
				if p["hidden"] >= 0:
					c["state"] = "hidden"
					c["hide_until"] = t + 3.0 + float(sim.rng.randi() % 3)
					c["hide_cd"] = t + 8.0
				else:
					# Não conseguiu entrar: desiste e foge.
					c["state"] = "idle"
					c["hideout_id"] = ""
					c["hide_cd"] = t + 2.0
					c["think_timer"] = 0.0
			_check_stuck(p, c, dt, true)
			return
		"hidden":
			if p["hidden"] < 0:
				c["state"] = "idle"
				c["think_timer"] = 0.0
				return
			var gi: Array = _guard_info(p, c)
			var ged := 999.0
			if gi[0]:
				ged = Geom.dxz(p["pos"], gi[1])
			var quiet: bool = (t - float(c["guard_seen_time"]) > 4.0) and (t - float(c["guard_heard_time"]) > 4.5)
			if p["hidden"] >= 0 and t >= float(c["hide_until"]) and quiet and ged > 12.0:
				sim.cmd_interact(pid)
				c["state"] = "idle"
				c["think_timer"] = 0.0
			return
		"lure":
			var arrived_l: bool = NavAgent.move_to(sim, p, "player", c["target_pos"], CFG.BOT_RUN_SPEED, dt, 0.8)
			if arrived_l or Geom.dxz(p["pos"], c["target_pos"]) < 1.2:
				var det: Vector3 = sim.detain_pos
				var away: Vector3 = p["pos"] - det
				away.y = 0.0
				if away.length() < 0.5:
					away = Vector3(0.0, 0.0, 1.0)
				var idx: int = sim.find_inv(p, "bottle")
				if idx >= 0 and t >= float(c["throw_cd"]):
					sim.set_look(pid, Geom.yaw_from_dir(away))
					sim.cmd_select(pid, idx)
					sim.cmd_use(pid, -0.05)
					c["throw_cd"] = t + 7.0
				c["lure_done"] = true
				c["state"] = "wait"
				c["zone_id"] = "rescue_wait"
				c["wait_until"] = t + 2.5
				NavAgent.reset(p)
			_check_stuck(p, c, dt, true)
			return
		"wait":
			var gi2: Array = _guard_info(p, c)
			if gi2[0]:
				sim.set_look(pid, Geom.yaw_from_dir(gi2[1] - p["pos"]))
			if str(c["zone_id"]) == "rescue_wait" and t > float(c["wait_until"]):
				c["lure_done"] = false
				c["think_timer"] = 0.0
			elif str(c["zone_id"]).begins_with("escape:") and t > float(c["wait_until"]):
				c["think_timer"] = 0.0
			elif str(c["zone_id"]).begins_with("fallback") and t > float(c["wait_until"]):
				c["think_timer"] = 0.0
			return

func _check_stuck(p: Dictionary, c: Dictionary, dt: float, moving: bool) -> void:
	if not moving:
		return
	var d: float = Geom.dxz(p["pos"], c["last_pos"])
	if d < 0.06:
		c["stuck_timer"] = float(c["stuck_timer"]) + dt
		if float(c["stuck_timer"]) > 1.3:
			c["stuck_timer"] = 0.0
			c["stuck_hits"] = int(c["stuck_hits"]) + 1
			c["last_pos"] = p["pos"]
			NavAgent.reset(p)
			if int(c["stuck_hits"]) >= 2:
				c["stuck_hits"] = 0
				if c["state"] == "poi":
					c["visited"][c["poi_key"]] = true
				c["state"] = "idle"
				c["think_timer"] = 0.0
	else:
		c["stuck_timer"] = 0.0
		c["last_pos"] = p["pos"]
		if c["state"] != "poi":
			c["stuck_hits"] = 0

## Caixa 2D de uma porta (para medir distância até o portão).
func _door_box(door: Dictionary) -> Dictionary:
	var x: float = door["x"]
	var z: float = door["z"]
	var w: float = door["w"]
	if door["axis"] == "x":
		return {"x0": x - w * 0.5, "x1": x + w * 0.5, "z0": z - 0.2, "z1": z + 0.2}
	return {"x0": x - 0.2, "x1": x + 0.2, "z0": z - w * 0.5, "z1": z + w * 0.5}
