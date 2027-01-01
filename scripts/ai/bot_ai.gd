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
			c["think_timer"] = CFG.BOT_THINK_INTERVAL + sim.rng.randf() * CFG.BOT_THINK_JITTER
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
		"wait_until": 0.0,
		"hesitate_until": 0.0, "hesitate_cd": 0.0,
		"push_zone": "",
		"claimed_route": "", "sab_cd": 0.0, "sab_door": "", "sab_until": 0.0,
		"poi_done_at": 0.0,
		"cab_cd": 0.0, "work_until": 0.0,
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
		elif c["state"] == "evade":
			# Recalcula a rota de fuga a cada decisão enquanto o vigia está colado.
			_begin_evade(p, c, guard_pos, gdist, guard_age, guard_is_visual)
		return
	if c["state"] == "evade" and t < float(c["evade_until"]):
		return
	if c["state"] == "hide" and c["hideout_id"] != "":
		return

	# ---- Vigia chegou durante o canal/armário: cancela e foge ----
	if (c["state"] == "door" or c["state"] == "cabinet") and know_guard and gdist < CFG.BOT_CANCEL_DIST:
		c["state"] = "idle"
		c["think_timer"] = 0.0
		if gdist < CFG.BOT_GUARD_EVADE_DIST:
			_begin_evade(p, c, guard_pos, gdist, guard_age, guard_is_visual)
		return

	# ---- Hesitação ocasional: pausa natural antes de decidir ----
	if c["state"] == "hesitate":
		if t < float(c["hesitate_until"]):
			return
		c["state"] = "idle"
	if know_guard and gdist < CFG.BOT_HESITATE_DIST and t >= float(c["hesitate_cd"]):
		if sim.rng.randf() < CFG.BOT_HESITATE_CHANCE:
			_begin_hesitate(p, c)
			return

	# ---- Reivindicação perdida (captura): reavalia o plano ----
	var claimed_now: String = str(c["claimed_route"])
	if claimed_now != "" and sim.route_claimed_by(claimed_now) != pid:
		c["claimed_route"] = ""
		c["plan"] = ""
		c["plan_switch_cd"] = 0.0
		c["state"] = "idle"
		c["push_zone"] = ""
		c["think_timer"] = 0.0

	# ---- Ocupado sabotando: só sai quando a porta fecha ou o tempo acaba ----
	if c["state"] == "sabotage":
		return

	# ---- Minha rota aberta? Ir para a zona de extração ----
	var open_zone: String = sim.nearest_open_zone(p["pos"], pid)
	# ---- Sabotagem oportunista: rota rival aberta por perto ----
	if open_zone == "" and str(p["chan_door"]) == "" and t >= float(c["sab_cd"]):
		var rival_door: String = _nearby_rival_open_door(p, 6.0)
		if rival_door != "":
			c["sab_cd"] = t + sim.rng.randf_range(5.0, 8.0)
			if sim.rng.randf() < 0.4:
				c["state"] = "sabotage"
				c["sab_door"] = rival_door
				c["sab_until"] = t + 8.0
				c["target_pos"] = _door_approach(rival_door)
				c["run"] = true
				NavAgent.reset(p)
				c["think_timer"] = 0.0
				return
	if open_zone == "":
		c["push_zone"] = ""
	else:
		var zc: Vector3 = sim.zone_center(open_zone)
		var own_route: bool = sim.route_claimed_by(open_zone) == pid
		c["push_zone"] = open_zone
		var zdist_guard := 999.0
		var guard_blocking := false
		if know_guard:
			zdist_guard = Geom.dxz(zc, guard_pos)
			if zdist_guard < 10.0 and guard_age < 1.9:
				guard_blocking = true
		# Sem espera pós-alarme: rota aberta na surdina, corre direto para a zona.
		if guard_blocking and sim.time_left > 20.0:
			if c["state"] != "wait" or str(c["zone_id"]) != "escape:" + open_zone:
				var stage: float = CFG.BOT_STAGE_DIST if own_route else 10.0
				var wp := _wait_point(zc, stage, guard_pos, know_guard)
				c["state"] = "wait"
				c["zone_id"] = "escape:" + open_zone
				c["target_pos"] = wp
				c["run"] = true
				c["wait_until"] = t + 7.0
				NavAgent.reset(p)
			return
		if c["state"] != "zone" or str(c["zone_id"]) != open_zone:
			c["state"] = "zone"
			c["zone_id"] = open_zone
			c["target_pos"] = zc
			c["run"] = true
			NavAgent.reset(p)
		return

	# ---- Rota própria fechada (janela expirou): reabrir com E, sem item ----
	var mine_route: String = _my_route(pid)
	if mine_route != "":
		var mdid: String = sim.route_door_id(mine_route)
		c["plan"] = mine_route
		if c["state"] != "door" or str(c["door_id"]) != mdid:
			c["state"] = "door"
			c["door_id"] = mdid
			c["target_pos"] = _door_approach(mdid)
			c["run"] = true
			NavAgent.reset(p)
		return

	# ---- Plano para abrir uma rota livre (nunca uma rota de outro jogador) ----
	if str(c["plan"]) == "" or sim.route_claimed_by(str(c["plan"])) >= 0:
		var stolen: bool = str(c["plan"]) != "" and sim.route_claimed_by(str(c["plan"])) >= 0
		_choose_plan(p, c, false)
		if stolen and sim.rng.randf() < CFG.BOT_CLAIM_HESITATE_CHANCE:
			_begin_hesitate(p, c)
			return
	var plan: String = str(c["plan"])
	if plan == "":
		# Todas as rotas já têm dono: espera sem tentar usar rota alheia.
		if c["state"] != "wait" or not str(c["zone_id"]).begins_with("fallback"):
			c["state"] = "wait"
			c["zone_id"] = "fallback:none"
			c["target_pos"] = _wait_point(p["pos"], 0.0, guard_pos, know_guard)
			c["run"] = false
			c["wait_until"] = t + 6.0
			NavAgent.reset(p)
		elif t > float(c["wait_until"]):
			c["think_timer"] = 0.0
		return
	var need_type: String = sim.route_tool(plan)
	var door_id: String = sim.route_door_id(plan)
	var i_have: bool = sim.find_inv(p, need_type) >= 0
	if i_have:
		if not sim.is_blackout():
			# Energia ligada: a trava resiste e o alarme toca. Vai ao quadro de energia
			# (se o vigia conhecido não estiver perto) e segura E lá.
			if not (know_guard and gdist < CFG.BOT_SAFE_WORK_DIST):
				if c["state"] != "breaker":
					c["state"] = "breaker"
					c["target_pos"] = sim.breaker_approach
					c["run"] = true
					c["work_until"] = t + 30.0
					NavAgent.reset(p)
				return
			if c["state"] != "wait" or str(c["zone_id"]) != "breaker_safe":
				c["state"] = "wait"
				c["zone_id"] = "breaker_safe"
				c["target_pos"] = _wait_point(p["pos"], 0.0, guard_pos, true)
				c["run"] = false
				c["wait_until"] = t + 3.0
				NavAgent.reset(p)
			return
		# O canal faz alarme: só encosta na rota se o vigia conhecido estiver longe.
		if know_guard and gdist < CFG.BOT_CHANNEL_SAFE_DIST:
			if c["state"] != "wait" or str(c["zone_id"]) != "door_safe":
				c["state"] = "wait"
				c["zone_id"] = "door_safe"
				c["target_pos"] = _wait_point(sim.zone_center(plan), CFG.BOT_STAGE_DIST, guard_pos, true)
				c["run"] = true
				c["wait_until"] = t + 4.0
				NavAgent.reset(p)
			return
		if c["state"] != "door" or str(c["door_id"]) != door_id:
			c["state"] = "door"
			c["door_id"] = door_id
			c["target_pos"] = _door_approach(door_id)
			c["run"] = true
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
	if known_id != "":
		if c["state"] != "item" or str(c["item_id"]) != known_id:
			c["state"] = "item"
			c["item_id"] = known_id
			c["target_pos"] = it2["pos"]
			c["run"] = false
			NavAgent.reset(p)
		return

	# Próximo ponto de surgimento não visitado do tipo necessário.
	var poi_idx: int = _next_poi_index(p, c, need_type)

	# Armário do vigia: recupera a ferramenta confiscada se o vigia está longe.
	# Vai direto se o topo do armário é o item que falta; se os pontos de busca
	# acabaram, aceita qualquer ferramenta do topo para destravar o armário.
	if t >= float(c["cab_cd"]) and not (know_guard and gdist < CFG.BOT_SAFE_WORK_DIST) and p["inv"].size() < CFG.INVENTORY_SIZE:
		if _cabinet_top_for(need_type) or (poi_idx < 0 and _cabinet_top_tool()):
			if c["state"] != "cabinet":
				c["state"] = "cabinet"
				c["target_pos"] = sim.cabinet_approach
				c["run"] = true
				c["work_until"] = t + 25.0
				NavAgent.reset(p)
			return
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

	# Nada mais para procurar neste plano: tenta outra rota livre.
	if t >= float(c["plan_switch_cd"]):
		var prev := plan
		_choose_plan(p, c, false, prev)
		if str(c["plan"]) != "" and str(c["plan"]) != prev:
			c["state"] = "idle"
			c["think_timer"] = 0.0
			NavAgent.reset(p)
		else:
			# Nenhuma outra rota livre para procurar agora: espera e tenta de novo.
			if c["state"] != "wait" or not str(c["zone_id"]).begins_with("fallback"):
				c["state"] = "wait"
				c["zone_id"] = "fallback:plan"
				c["target_pos"] = _wait_point(sim.zone_center(prev), 6.0, guard_pos, know_guard)
				c["run"] = false
				c["wait_until"] = t + 8.0
				NavAgent.reset(p)
			elif t > float(c["wait_until"]):
				c["plan_switch_cd"] = t
				c["think_timer"] = 0.0

## Pausa breve e natural (0.8–2.5 s): o bot para, olha em volta e então decide.
func _begin_hesitate(p: Dictionary, c: Dictionary) -> void:
	var t: float = sim.time
	c["state"] = "hesitate"
	c["hesitate_until"] = t + sim.rng.randf_range(CFG.BOT_HESITATE_MIN, CFG.BOT_HESITATE_MAX)
	c["hesitate_cd"] = t + CFG.BOT_HESITATE_COOLDOWN + sim.rng.randf() * 6.0
	c["target_pos"] = p["pos"]
	c["run"] = false
	NavAgent.reset(p)

## Escolhe uma rota ainda livre. Prioriza rotas cuja ferramenta o bot já carrega,
## depois rotas com pontos de surgimento ainda não visitados.
func _choose_plan(p: Dictionary, c: Dictionary, _initial: bool, exclude: String = "") -> void:
	var candidates: Array = []
	for z in sim.extraction:
		var rid: String = str(z["id"])
		if rid == exclude or sim.route_claimed_by(rid) >= 0:
			continue
		candidates.append(rid)
	if candidates.is_empty():
		c["plan"] = ""
		c["plan_switch_cd"] = sim.time + 3.0
		return
	var with_tool: Array = []
	var with_pois: Array = []
	for rid in candidates:
		var tool: String = sim.route_tool(rid)
		if tool != "" and sim.find_inv(p, tool) >= 0:
			with_tool.append(rid)
		var unvisited := false
		for i in sim.item_points.get(tool, []).size():
			if not c["visited"].has("%s:%d" % [tool, i]):
				unvisited = true
				break
		if unvisited:
			with_pois.append(rid)
	var pool: Array = with_tool if not with_tool.is_empty() else (with_pois if not with_pois.is_empty() else candidates)
	# Divide as rotas entre os bots: evita que dois disputem a mesma ferramenta.
	var reserved: Dictionary = {}
	for opid in ctl.keys():
		if int(opid) == int(p["id"]):
			continue
		var oplan: String = str(ctl[opid].get("plan", ""))
		if oplan != "" and sim.route_claimed_by(oplan) < 0:
			reserved[oplan] = true
	var free_pool: Array = []
	for rid in pool:
		if not reserved.has(rid):
			free_pool.append(rid)
	if not free_pool.is_empty():
		pool = free_pool
	c["plan"] = pool[sim.rng.randi() % pool.size()]
	c["plan_switch_cd"] = sim.time + 6.0

## Tipo do item no último slot ocupado do armário (é o que a retirada entrega).
func _cabinet_top_type() -> String:
	if sim.cabinet.is_empty():
		return ""
	var top_i := 0
	for i in sim.cabinet.size():
		if int(sim.cabinet[i]["slot"]) > int(sim.cabinet[top_i]["slot"]):
			top_i = i
	return str(sim.cabinet[top_i]["type"])

## O armário tem o item necessário no último slot ocupado?
func _cabinet_top_for(type: String) -> bool:
	return _cabinet_top_type() == type

## O armário tem alguma ferramenta de rota no topo (mesmo que não seja a do plano)?
func _cabinet_top_tool() -> bool:
	return ["key", "crowbar", "cutter"].has(_cabinet_top_type())

## Rota já reivindicada por este bot (se houver).
func _my_route(pid: int) -> String:
	for z in sim.extraction:
		var rid: String = str(z["id"])
		if sim.route_claimed_by(rid) == pid:
			return rid
	return ""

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

func _next_poi_index(p: Dictionary, c: Dictionary, type: String) -> int:
	var pts: Array = sim.item_points[type]
	var order: Array = []
	for i in pts.size():
		if not c["visited"].has("%s:%d" % [type, i]):
			order.append(i)
	order.sort_custom(func(a, b): return Geom.dxz(p["pos"], pts[a]) < Geom.dxz(p["pos"], pts[b]))
	for i in order:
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

func _pick_hideout(p: Dictionary, guard_pos: Vector3, max_dist: float = -1.0) -> String:
	var best := ""
	var best_d: float = CFG.BOT_USE_HIDEOUT_DIST if max_dist <= 0.0 else max_dist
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
	var pos: Vector3 = p["pos"]
	var away := Vector3(pos.x - guard_pos.x, 0.0, pos.z - guard_pos.z)
	if away.length() > 0.001:
		away = away.normalized()
	var sid: String = sim.nav.nearest_visible_id(pos, sim.blocking, Geom)
	var blocked: Dictionary = sim.blocked_doors()
	var gdist := Geom.dxz(pos, guard_pos)
	var best: Vector3 = pos
	var best_score := -INF
	for id in sim.waypoints.keys():
		var wp: Vector3 = sim.waypoints[id]
		var gd := Geom.dxz(wp, guard_pos)
		var bd := Geom.dxz(wp, pos)
		if bd > 28.0 or bd < 1.5:
			continue
		var path_len := bd
		var first: Vector3 = wp
		if id != sid:
			# Só corre para onde o caminho existe: rota trancada não dá fuga.
			var path: Array = sim.nav.find_path(sid, id, blocked)
			if path.is_empty():
				continue
			path_len = sim.nav.path_length(path)
			var fi := 1 if (path[0] == sid and path.size() > 1) else 0
			first = sim.waypoints[path[fi]]
		# Não adianta fugir por um caminho que passa colado no vigia.
		if Geom.dxz(first, guard_pos) < minf(5.0, gdist + 1.5):
			continue
		var dirv := Vector3(first.x - pos.x, 0.0, first.z - pos.z)
		var align := away.dot(dirv.normalized()) if dirv.length() > 0.001 else 0.0
		var score := align * 8.0 + minf(gd, 20.0) * 0.45 - 0.08 * path_len
		if align < -0.1:
			score -= 10.0
		# Quebra de linha de visão vale mais que distância: o vigia perde o rastro.
		if not sim.has_los(Vector3(guard_pos.x, CFG.GUARD_EYE_HEIGHT, guard_pos.z), Vector3(wp.x, 1.1, wp.z)):
			score += 6.0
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
		# Prefere pontos sem linha de visão a partir da zona (cobertura).
		if not sim.has_los(Vector3(center.x, 1.1, center.z), Vector3(wp.x, 1.1, wp.z)):
			score += 25.0
		if score > best_score:
			best_score = score
			best = wp
	return best

## Ponto de aproximação de uma porta: o waypoint mais próximo dela (qualquer mapa).
func _door_approach(door_id: String) -> Vector3:
	if not sim.door_by_id.has(door_id):
		if not sim.waypoints.is_empty():
			return sim.waypoints[sim.waypoints.keys()[0]]
		return Vector3.ZERO
	var d: Dictionary = sim.door_by_id[door_id]
	var dpos := Vector3(d["x"], 0.0, d["z"])
	var best := dpos
	var best_dist := INF
	for wid in sim.waypoints.keys():
		var wp: Vector3 = sim.waypoints[wid]
		var dist := Geom.dxz(wp, dpos)
		if dist < best_dist:
			best_dist = dist
			best = wp
	return best

func _route_of_door(door_id: String) -> String:
	for z in sim.extraction:
		if str(z["door"]) == door_id:
			return str(z["id"])
	return ""

## Porta de rota rival aberta mais próxima dentro de radius (ou "").
func _nearby_rival_open_door(p: Dictionary, radius: float) -> String:
	var pid: int = int(p["id"])
	var best := ""
	var best_d := radius
	for d in sim.doors:
		if not sim.route_door_to_zone.has(d["id"]) or not d["open"]:
			continue
		var cp: int = int(d.get("claim_pid", -1))
		if cp < 0 or cp == pid:
			continue
		var dist := Geom.dist_to_box_xz(p["pos"], _door_box(d))
		if dist <= best_d:
			best_d = dist
			best = d["id"]
	return best

## Aproxima o bot do vão de uma porta. Retorna true quando já está a <= 2,4 m.
func _approach_door(p: Dictionary, door_id: String, c: Dictionary, speed: float, dt: float, stop: float = -1.0) -> bool:
	if not sim.door_by_id.has(door_id):
		return false
	if stop <= 0.0:
		stop = CFG.CHANNEL_RANGE - 0.1
	var door: Dictionary = sim.door_by_id[door_id]
	var box := _door_box(door)
	if Geom.dist_to_box_xz(p["pos"], box) <= stop:
		return true
	var target: Vector3 = c["target_pos"]
	if Geom.dxz(p["pos"], target) > 0.5:
		NavAgent.move_to(sim, p, "player", target, speed, dt, 0.4)
	if Geom.dist_to_box_xz(p["pos"], box) <= stop:
		return true
	if Geom.dxz(p["pos"], target) <= 0.8:
		_step_toward(p, Vector3(door["x"], 0.0, door["z"]), speed, dt)
	return Geom.dist_to_box_xz(p["pos"], box) <= stop

func _step_toward(p: Dictionary, target: Vector3, speed: float, dt: float) -> void:
	var dir := Vector3(target.x - p["pos"].x, 0.0, target.z - p["pos"].z)
	if dir.length() < 0.01:
		return
	dir = dir.normalized()
	p["pos"] = sim.move_pos(p["pos"], dir * speed * dt, p["radius"], int(p["id"]))
	p["yaw"] = Geom.yaw_from_dir(dir)
	p["moving"] = true

# ---------------------------------------------------------------------------
# Execução (movimento e interações)
# ---------------------------------------------------------------------------

## Defesa imediata quando o vigia chega perto: pé de cabra (atordoa) ou garrafa.
func _defend_guard(p: Dictionary, c: Dictionary, t: float) -> void:
	var gi: Array = _guard_info(p, c)
	if not bool(gi[0]):
		return
	var gpos: Vector3 = gi[1]
	var gd: float = Geom.dxz(p["pos"], gpos)
	var pid: int = int(p["id"])
	if gd < 2.5 and sim.find_inv(p, "crowbar") >= 0 and t >= float(c["use_cd"]):
		sim.cmd_select(pid, sim.find_inv(p, "crowbar"))
		sim.set_look(pid, Geom.yaw_from_dir(gpos - p["pos"]))
		sim.cmd_use(pid, 0.0)
		c["use_cd"] = t + 1.0
	elif gd >= 2.6 and gd < 8.5 and sim.find_inv(p, "bottle") >= 0 and t >= float(c["throw_cd"]) and float(gi[2]) < 0.8:
		sim.set_look(pid, Geom.yaw_from_dir(gpos - p["pos"]))
		sim.cmd_select(pid, sim.find_inv(p, "bottle"))
		var pitch: float = -0.25 if gd < 7.0 else -0.05
		sim.cmd_use(pid, pitch)
		c["throw_cd"] = t + 3.5

func _act(p: Dictionary, c: Dictionary, dt: float) -> void:
	var t: float = sim.time
	var pid: int = int(p["id"])
	var state: String = c["state"]
	sim.set_input(pid, Vector2.ZERO, false, false, false)
	var gci: Array = _guard_info(p, c)
	p["crouch"] = bool(gci[0]) and Geom.dxz(p["pos"], gci[1]) < CFG.BOT_CROUCH_GUARD_DIST
	if p["hidden"] < 0:
		_defend_guard(p, c, t)

	match state:
		"idle":
			return
		"hesitate":
			# Pausa natural: olha em volta devagar, sem sair do lugar.
			sim.set_look(pid, float(p["yaw"]) + 0.06)
			if t >= float(c["hesitate_until"]):
				c["state"] = "idle"
				c["think_timer"] = 0.0
			return
		"zone":
			p["crouch"] = false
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
					var dwell: float = sim.rng.randf_range(CFG.BOT_POI_PAUSE_MIN, minf(CFG.BOT_POI_PAUSE_MAX, CFG.BOT_POI_SEARCH_TIME))
					c["poi_done_at"] = t + dwell
					NavAgent.reset(p)
				if t >= float(c["poi_done_at"]):
					# Não encontrou o item aqui: marca como visitado.
					c["poi_done_at"] = 0.0
					c["visited"][c["poi_key"]] = true
					c["state"] = "idle"
					c["think_timer"] = 0.0
					c["stuck_hits"] = 0
				else:
					# Procura visualmente ao redor, devagar, antes de seguir.
					sim.set_look(pid, float(p["yaw"]) + 0.05)
					return
			_check_stuck(p, c, dt, true)
			return
		"door":
			var did: String = str(c["door_id"])
			if not sim.door_by_id.has(did):
				c["state"] = "idle"
				c["think_timer"] = 0.0
				return
			var door: Dictionary = sim.door_by_id[did]
			var box := _door_box(door)
			if sim.route_claim_pid(did) != pid and not sim.is_blackout():
				# Energia voltou: a trava resiste. Solta o canal e volta ao plano.
				c["state"] = "idle"
				c["think_timer"] = 0.0
				return
			var arrive_speed: float = CFG.BOT_RUN_SPEED if sim.route_claim_pid(did) == pid else CFG.BOT_SPEED
			if sim.door_is_open_for(pid, did):
				c["claimed_route"] = _route_of_door(did)
				c["state"] = "idle"
				c["think_timer"] = 0.0
				return
			var claimer: int = sim.route_claim_pid(did)
			if claimer == pid:
				# Rota própria fechada: reabre com E (sem consumir item) quando o cooldown passa.
				if Geom.dist_to_box_xz(p["pos"], box) > 1.9:
					_approach_door(p, did, c, arrive_speed, dt, 1.9)
				else:
					var cd_until: float = float(door.get("gate_cd_until", 0.0))
					if sim.time >= cd_until:
						sim.cmd_interact(pid)
					if sim.door_is_open_for(pid, did):
						c["claimed_route"] = _route_of_door(did)
						c["state"] = "idle"
						c["think_timer"] = 0.0
				return
			if claimer >= 0:
				# Outro jogador tomou a rota: replaneja (às vezes hesita antes).
				c["state"] = "idle"
				c["plan"] = ""
				c["think_timer"] = 0.0
				if sim.rng.randf() < CFG.BOT_CLAIM_HESITATE_CHANCE:
					_begin_hesitate(p, c)
				return
			var need: String = str(door["type"])
			var idx: int = sim.find_inv(p, need)
			if idx < 0:
				c["state"] = "idle"
				c["think_timer"] = 0.0
				return
			sim.cmd_select(pid, idx)
			if Geom.dist_to_box_xz(p["pos"], box) > CFG.CHANNEL_RANGE - 0.1:
				_approach_door(p, did, c, arrive_speed, dt)
				_check_stuck(p, c, dt, true)
				return
			# Dentro do alcance: segura E parado até o canal completar.
			sim.set_input(pid, Vector2.ZERO, false, false, true)
			sim.set_look(pid, Geom.yaw_from_dir(Vector3(door["x"] - p["pos"].x, 0.0, door["z"] - p["pos"].z)))
			if sim.route_claimed_by(_route_of_door(did)) == pid or sim.door_is_open_for(pid, did):
				c["claimed_route"] = _route_of_door(did)
				c["state"] = "idle"
				c["think_timer"] = 0.0
			return
		"breaker":
			p["crouch"] = false
			if sim.is_blackout():
				c["state"] = "idle"
				c["think_timer"] = 0.0
				return
			if t >= float(c["work_until"]):
				c["state"] = "idle"
				c["think_timer"] = 0.0
				return
			if Geom.dxz(p["pos"], sim.breaker_pos) > CFG.BREAKER_RANGE - 0.15:
				NavAgent.move_to(sim, p, "player", c["target_pos"], CFG.BOT_RUN_SPEED, dt, 0.5)
				if Geom.dxz(p["pos"], sim.breaker_pos) > CFG.BREAKER_RANGE - 0.15 and Geom.dxz(p["pos"], c["target_pos"]) <= 0.8:
					_step_toward(p, sim.breaker_pos, CFG.BOT_RUN_SPEED, dt)
				_check_stuck(p, c, dt, true)
				return
			# No alcance do quadro: segura E parado até a energia cair.
			sim.set_input(pid, Vector2.ZERO, false, false, true)
			sim.set_look(pid, Geom.yaw_from_dir(sim.breaker_pos - p["pos"]))
			return
		"cabinet":
			p["crouch"] = false
			var need_c: String = sim.route_tool(str(c["plan"]))
			if need_c == "" or sim.find_inv(p, need_c) >= 0:
				c["state"] = "idle"
				c["think_timer"] = 0.0
				return
			if (not _cabinet_top_for(need_c) and not (c["state"] == "cabinet" and _cabinet_top_tool())) or t >= float(c["work_until"]) or p["inv"].size() >= CFG.INVENTORY_SIZE:
				c["cab_cd"] = t + 8.0
				c["state"] = "idle"
				c["think_timer"] = 0.0
				return
			if Geom.dxz(p["pos"], sim.cabinet_pos) > CFG.CABINET_RANGE - 0.15:
				NavAgent.move_to(sim, p, "player", c["target_pos"], CFG.BOT_RUN_SPEED, dt, 0.5)
				if Geom.dxz(p["pos"], sim.cabinet_pos) > CFG.CABINET_RANGE - 0.15 and Geom.dxz(p["pos"], c["target_pos"]) <= 0.8:
					_step_toward(p, sim.cabinet_pos, CFG.BOT_RUN_SPEED, dt)
				_check_stuck(p, c, dt, true)
				return
			sim.set_input(pid, Vector2.ZERO, false, false, true)
			sim.set_look(pid, Geom.yaw_from_dir(sim.cabinet_pos - p["pos"]))
			return
		"sabotage":
			var sid: String = str(c["sab_door"])
			if not sim.door_by_id.has(sid):
				c["sab_door"] = ""
				c["state"] = "idle"
				c["think_timer"] = 0.0
				return
			var sdoor: Dictionary = sim.door_by_id[sid]
			var sclaimer: int = int(sdoor.get("claim_pid", -1))
			if not sdoor["open"] or sclaimer < 0 or sclaimer == pid or t >= float(c["sab_until"]):
				# Portão fechou (ou janela acabou): sai e volta ao plano.
				c["sab_door"] = ""
				c["sab_cd"] = t + sim.rng.randf_range(4.0, 8.0)
				c["state"] = "idle"
				c["think_timer"] = 0.0
				return
			var sbox := _door_box(sdoor)
			if Geom.dist_to_box_xz(p["pos"], sbox) > CFG.SABOTAGE_RANGE - 0.1:
				_approach_door(p, sid, c, CFG.BOT_RUN_SPEED, dt)
				_check_stuck(p, c, dt, true)
				return
			sim.set_input(pid, Vector2.ZERO, false, false, true)
			sim.set_look(pid, Geom.yaw_from_dir(Vector3(sdoor["x"] - p["pos"].x, 0.0, sdoor["z"] - p["pos"].z)))
			return
		"evade":
			var gi_e: Array = _guard_info(p, c)
			var arrived_e: bool = NavAgent.move_to(sim, p, "player", c["target_pos"], CFG.BOT_RUN_SPEED, dt, 0.7)
			if arrived_e:
				# Não para enquanto o vigia estiver por perto: emenda outro ponto de fuga.
				if bool(gi_e[0]):
					var nxt: Vector3 = _pick_evade_point(p, gi_e[1])
					if Geom.dxz(nxt, p["pos"]) > 1.0:
						c["target_pos"] = nxt
						NavAgent.reset(p)
					else:
						c["state"] = "idle"
						c["think_timer"] = 0.0
				else:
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
		"wait":
			# Agachado reduz o alcance de visão do vigia (~45% menor).
			p["crouch"] = true
			var gi2: Array = _guard_info(p, c)
			if gi2[0]:
				sim.set_look(pid, Geom.yaw_from_dir(gi2[1] - p["pos"]))
			# Caminha até o ponto de espera (recuo do alarme ou espera cautelosa).
			var wait_speed: float = CFG.BOT_RUN_SPEED if bool(c["run"]) else CFG.BOT_SPEED
			NavAgent.move_to(sim, p, "player", c["target_pos"], wait_speed, dt, 0.6)
			if str(c["zone_id"]).begins_with("escape:") and t > float(c["wait_until"]):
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
