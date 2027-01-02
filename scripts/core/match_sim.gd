extends RefCounted
## Simulação autoritativa da partida de FUGA.
## Contém o estado verdadeiro e as regras. É usada igualmente no modo offline
## (no cliente) e no servidor dedicado. A IA do vigia e dos bots também roda
## aqui dentro, de modo que o cliente nunca decide o resultado das ações.

const CFG = preload("res://scripts/autoload/game_config.gd")
const MapRegistry = preload("res://scripts/core/map_registry.gd")
const MapDef = preload("res://scripts/core/map_def.gd")
const Geom = preload("res://scripts/core/geom.gd")
const NavGraph = preload("res://scripts/core/nav_graph.gd")
const NavAgent = preload("res://scripts/core/nav_agent.gd")
const GuardAI = preload("res://scripts/ai/guard_ai.gd")
const BotAI = preload("res://scripts/ai/bot_ai.gd")

const MAP_LIMIT_X := 32.0
const MAP_LIMIT_Z := 28.0

## Alcance de pegar item: perto vale sempre; mais longe só mirando nele.
const PICK_NEAR := 1.9
const PICK_FAR := 3.0
const PICK_CONE_DOT := 0.86
const PICK_AIM_BONUS := 1.4

# --- Estado da partida ---
var map_id := MapRegistry.DEFAULT_MAP
var map: Dictionary = {}
var static_boxes: Array = []
var boxes_by_kind: Dictionary = {}
var doors: Array = []
var door_by_id: Dictionary = {}
var hideouts: Array = []
var hideout_by_id: Dictionary = {}
var extraction: Array = []
var route_door_to_zone: Dictionary = {} # door id -> rota ("A".."D")
var waypoints: Dictionary = {}
var nav
var nav_blocked: Dictionary = {}
var blocking: Array = []
var blocking_by_pid: Dictionary = {} # pid (-1 = vigia/padrão) -> caixas sólidas para ele
var patrol_routes: Array = []
var item_anchors: Dictionary = {} # type -> [{pos, room}]
var item_points: Dictionary = {} # type -> [Vector3] (derivado das âncoras; usado pela IA)
var item_spawn: Dictionary = {} # type -> posição escolhida nesta partida
var spawns: Dictionary = {}
var detain_pos: Vector3 = Vector3.ZERO

# --- v0.7.0: quadro de energia (blecaute) e armário do vigia ---
var blackout_until := 0.0
# v0.9.0: cerca elétrica (portas "energy"), cão de guarda e galinhas.
var energy_doors: Array = []
var dog_active := false
var dog_pos := Vector3(INF, 0.0, INF)
var dog_radius := 0.0
var dog_cd := 0.0
var chickens: Array = []
var chicken_cd := 0.0
var breaker_pos: Vector3 = Vector3(-2.0, 0.0, 4.0)
var breaker_name := "Quadro de Energia"
var breaker_approach: Vector3 = Vector3.ZERO
var cabinet_pos: Vector3 = Vector3.ZERO
var cabinet_slots := 6
var cabinet: Array = [] # [{"slot": int, "type": String}]
var cabinet_approach: Vector3 = Vector3.ZERO

var rng := RandomNumberGenerator.new()
var seed_used := 0

var players: Array = []
var guard: Dictionary = {}
var items: Array = []
var bottles: Array = []
var noise_next_seq := 0
var noises: Array = []
var guard_noise_seq := 0
var bot_noise_seq := 0
var events: Array = []
var drop_seq := 0

var time := 0.0
var match_total := CFG.MATCH_TIME
var time_left := CFG.MATCH_TIME
var finished := false
var winner := -1
var finish_reason := ""
var tick_count := 0

var guard_ai
var bot_ai

# ---------------------------------------------------------------------------
# Inicialização
# ---------------------------------------------------------------------------

func setup(seed_value: int, names: Array = [], human_pids: Array = [0], p_map_id: String = "", match_time: float = 0.0) -> void:
	seed_used = seed_value
	match_total = match_time if match_time > 0.0 else CFG.MATCH_TIME
	rng = RandomNumberGenerator.new()
	rng.seed = seed_value
	map_id = MapRegistry.resolve_id(p_map_id)
	map = MapRegistry.get_map(map_id)
	static_boxes = map["boxes"]
	boxes_by_kind.clear()
	for b in static_boxes:
		var kind: String = b["kind"]
		if not boxes_by_kind.has(kind):
			boxes_by_kind[kind] = []
		boxes_by_kind[kind].append(b)

	doors.clear()
	door_by_id.clear()
	for d in map["doors"]:
		var dd: Dictionary = d.duplicate()
		dd["open"] = false
		dd["locked"] = dd["type"] != "normal"
		dd["claim_pid"] = -1
		dd["gate_until"] = 0.0
		dd["gate_cd_until"] = 0.0
		doors.append(dd)
		door_by_id[dd["id"]] = dd

	hideouts = map["hideouts"].duplicate(true)
	hideout_by_id.clear()
	for h in hideouts:
		hideout_by_id[h["id"]] = h

	extraction = map["extraction"].duplicate(true)
	route_door_to_zone.clear()
	for z in extraction:
		route_door_to_zone[str(z["door"])] = str(z["id"])
	waypoints = map["waypoints"]
	patrol_routes = map["patrol_routes"]
	item_anchors = map.get("item_anchors", {})
	item_points.clear()
	for type in item_anchors.keys():
		var pts: Array = []
		for a in item_anchors[type]:
			pts.append(a["pos"])
		item_points[type] = pts
	spawns = map["spawns"]
	detain_pos = map["detain"]

	nav = NavGraph.new()
	nav.setup(waypoints, map["edges"])

	# Quadro de energia e armário: dados do mapa, com padrões para mapas sem as chaves.
	var brk: Dictionary = map.get("breaker", {})
	breaker_pos = Vector3(float(brk.get("x", -2.0)), 0.0, float(brk.get("z", 4.0)))
	breaker_name = str(brk.get("name", "Quadro de Energia"))
	breaker_approach = _approach_for(breaker_pos, str(brk.get("waypoint", "")))
	var cab: Dictionary = map.get("cabinet", {})
	cabinet_pos = Vector3(float(cab.get("x", detain_pos.x - 1.2)), 0.0, float(cab.get("z", detain_pos.z)))
	cabinet_slots = maxi(1, int(cab.get("slots", 6)))
	cabinet_approach = _approach_for(cabinet_pos, str(cab.get("waypoint", "")))

	# v0.9.0: portas de cerca elétrica, cão de guarda e galinhas (opcionais no mapa).
	energy_doors.clear()
	for d in doors:
		if str(d.get("type", "")) == "energy":
			d["locked"] = false
			d["open"] = false
			energy_doors.append(d)
	dog_active = false
	dog_pos = Vector3(INF, 0.0, INF)
	dog_radius = CFG.DOG_SENSE_RADIUS
	dog_cd = 0.0
	var dg = map.get("dog", null)
	if dg is Dictionary and dg.has("x") and dg.has("z"):
		dog_active = true
		dog_pos = Vector3(float(dg["x"]), 0.0, float(dg["z"]))
		dog_radius = float(dg.get("radius", CFG.DOG_SENSE_RADIUS))
	chickens.clear()
	for ck in map.get("chickens", []):
		var cx := 0.0
		var cz := 0.0
		if ck is Vector3:
			cx = ck.x
			cz = ck.z
		elif ck is Dictionary:
			cx = float(ck.get("x", 0.0))
			cz = float(ck.get("z", 0.0))
		else:
			continue
		chickens.append(Vector3(cx, 0.0, cz))
	chicken_cd = 0.0

	# Itens: quantidades fixas por tipo, âncoras sorteadas sem repetição entre os pontos.
	items.clear()
	item_spawn.clear()
	var counts: Dictionary = map.get("item_counts", {"key": 2, "crowbar": 2, "cutter": 2, "bottle": 6})
	for type in CFG.ITEM_TYPES:
		if not item_anchors.has(type):
			continue
		var anchors: Array = (item_anchors[type] as Array).duplicate()
		for i in range(anchors.size() - 1, 0, -1):
			var j := rng.randi() % (i + 1)
			var tmp = anchors[i]
			anchors[i] = anchors[j]
			anchors[j] = tmp
		var n: int = min(int(counts.get(type, 0)), anchors.size())
		for i in n:
			items.append({"id": "%s_%d" % [type, i], "type": type, "pos": anchors[i]["pos"], "available": true})
		if n > 0:
			item_spawn[type] = anchors[0]["pos"]

	# Jogadores
	players.clear()
	for i in CFG.PLAYER_COUNT:
		var nm: String = names[i] if i < names.size() and str(names[i]) != "" else ("Bot %d" % (i + 1))
		var p := _make_player(i, nm)
		p["is_bot"] = not human_pids.has(i)
		var solo_spawns: Array = spawns["solo"]
		p["pos"] = solo_spawns[i % solo_spawns.size()]
		p["yaw"] = -PI * 0.5 if p["pos"].x < 0.0 else PI * 0.5
		players.append(p)

	# Vigia
	guard = {
		"state": "patrol", "pos": spawns["guard"], "yaw": float(map["guard_start_yaw"]),
		"radius": CFG.GUARD_RADIUS, "turn_speed": 6.0,
		"stun_until": 0.0, "immune_until": 0.0, "stun_prev": false,
		"target_pid": -1, "last_seen_pos": Vector3.ZERO, "last_seen_time": -100.0,
		"investigate_pos": Vector3.ZERO, "investigate_kind": "", "investigate_region": "",
		"state_timer": 0.0, "patrol_idx": 0, "route_idx": 0, "pause_timer": 0.0, "scan_dir": 1.0,
		"suspect_hideout": "", "suspect_until": 0.0,
		"decoy_counts": {}, "decoy_ignore": {},
		"search_center": Vector3.ZERO, "search_until": 0.0, "search_next": 0.0, "search_visited": [], "search_target": null,
		"alert_until": 0.0,
		"moving": false, "step_timer": 0.0,
		"nav_key": "", "nav_path": [], "nav_prev": "", "nav_goal_key": "", "nav_goal_pos": Vector3.ZERO,
	}

	bottles.clear()
	noises.clear()
	noise_next_seq = 0
	guard_noise_seq = -1
	bot_noise_seq = -1
	events.clear()
	blackout_until = 0.0
	cabinet.clear()
	time = 0.0
	time_left = match_total
	finished = false
	winner = -1
	finish_reason = ""
	tick_count = 0
	drop_seq = 0

	_rebuild_blocked()
	_rebuild_blocking()

	guard_ai = GuardAI.new()
	guard_ai.init(self)
	bot_ai = BotAI.new()
	bot_ai.init(self)

func _make_player(id: int, nm: String) -> Dictionary:
	return {
		"id": id, "name": nm, "is_bot": false, "connected": true,
		"pos": Vector3.ZERO, "yaw": 0.0, "radius": CFG.PLAYER_RADIUS, "turn_speed": 10.0,
		"mode": "free", "hidden": -1, "hideout_id": "", "hide_return": Vector3.ZERO,
		"inv": [], "sel": 0,
		"stamina": 1.0, "stun_until": 0.0, "immune_until": 0.0, "slow_until": 0.0,
		"detained_until": 0.0, "escape_progress": 0.0,
		"in_move": Vector2.ZERO, "in_run": false, "in_crouch": false, "in_interact": false, "in_jump": false,
		"jump_req": false,
		"y": 0.0, "vy": 0.0, "grounded": true,
		"crouch": false, "run": false, "moving": false, "step_timer": 0.0,
		"attack_cd": 0.0, "escaped_at": -1.0,
		"chan": 0.0, "chan_door": "", "chan_verb": "", "chan_total": 0.0, "chan_pulse": 0.0, "chan_bell": 0.0,
		"sab": 0.0, "sab_door": "",
		"brk": 0.0, "cab": 0.0,
		"nav_key": "", "nav_path": [], "nav_prev": "", "nav_goal_key": "", "nav_goal_pos": Vector3.ZERO,
	}

## Ponto de aproximação (waypoint) para uma âncora do mapa.
func _approach_for(pos: Vector3, waypoint_id: String) -> Vector3:
	if waypoint_id != "" and waypoints.has(waypoint_id):
		return waypoints[waypoint_id]
	if nav != null and not waypoints.is_empty():
		var wid: String = nav.nearest_visible_id(pos, static_boxes, Geom)
		if wid != "" and waypoints.has(wid):
			return waypoints[wid]
	return pos

func is_blackout() -> bool:
	return time < blackout_until

func blackout_left() -> float:
	return maxf(0.0, blackout_until - time)

## Transforma um slot humano em bot (usado em desconexões no servidor).
func convert_to_bot(pid: int) -> void:
	if pid < 0 or pid >= players.size():
		return
	var p: Dictionary = players[pid]
	if p["is_bot"]:
		return
	p["is_bot"] = true
	p["connected"] = false
	if not p["name"].ends_with("(bot)"):
		p["name"] = p["name"] + " (bot)"
	p["in_move"] = Vector2.ZERO
	p["in_run"] = false
	p["in_crouch"] = false
	p["in_interact"] = false
	p["in_jump"] = false
	p["jump_req"] = false
	_ground_player(p)
	if bot_ai != null:
		bot_ai.forget(pid)

# ---------------------------------------------------------------------------
# Consultas de estado
# ---------------------------------------------------------------------------

func _rebuild_blocked() -> void:
	nav_blocked = {}
	for d in doors:
		if d["locked"] and not d["open"]:
			nav_blocked[d["id"]] = true
		elif str(d.get("type", "")) == "energy" and not d["open"]:
			nav_blocked[d["id"]] = true

func blocked_doors() -> Dictionary:
	return nav_blocked

func _blocking_for(pid: int) -> Array:
	var out: Array = static_boxes.duplicate()
	for d in doors:
		if not d["open"]:
			out.append(MapDef.door_box(d))
		elif _is_route_door(d["id"]) and int(d.get("claim_pid", -1)) >= 0 and int(d["claim_pid"]) != pid:
			# Rota reivindicada e aberta: sólida para todos, exceto para o dono da rota.
			out.append(MapDef.door_box(d))
	return out

func _rebuild_blocking() -> void:
	blocking = static_boxes.duplicate()
	for d in doors:
		if not d["open"]:
			blocking.append(MapDef.door_box(d))
	blocking_by_pid.clear()
	for p in players:
		blocking_by_pid[int(p["id"])] = _blocking_for(int(p["id"]))
	blocking_by_pid[-1] = _blocking_for(-1)

func has_los(a: Vector3, b: Vector3) -> bool:
	return Geom.los_clear(a, b, blocking)

func door_is_open(door_id: String) -> bool:
	return door_by_id.has(door_id) and door_by_id[door_id]["open"]

func _is_route_door(door_id: String) -> bool:
	return route_door_to_zone.has(door_id)

## Quem reivindicou a rota (pid) ou -1 se ainda está livre.
func route_claim_pid(door_id: String) -> int:
	if door_by_id.has(door_id):
		return int(door_by_id[door_id].get("claim_pid", -1))
	return -1

## A porta está aberta e pode ser atravessada por pid?
## Rotas reivindicadas e abertas só valem para o dono; portas normais continuam públicas.
func door_is_open_for(pid: int, door_id: String) -> bool:
	if not door_by_id.has(door_id):
		return false
	var d: Dictionary = door_by_id[door_id]
	if not d["open"]:
		return false
	var cp := int(d.get("claim_pid", -1))
	if cp >= 0 and cp != pid:
		return false
	return true

func route_door_id(route_id: String) -> String:
	for z in extraction:
		if z["id"] == route_id:
			return str(z["door"])
	return ""

func route_tool(route_id: String) -> String:
	var did := route_door_id(route_id)
	if door_by_id.has(did):
		return str(door_by_id[did]["type"])
	return ""

func route_claimed_by(route_id: String) -> int:
	return route_claim_pid(route_door_id(route_id))

func count_escaped() -> int:
	var n := 0
	for p in players:
		if p["mode"] == "escaped":
			n += 1
	return n

func escaped_pid() -> int:
	for p in players:
		if p["mode"] == "escaped":
			return int(p["id"])
	return -1

func count_bottles(inv: Array) -> int:
	var n := 0
	for t in inv:
		if t == "bottle":
			n += 1
	return n

func find_inv(p: Dictionary, type: String) -> int:
	return p["inv"].find(type)

func get_player(pid: int) -> Dictionary:
	return players[pid]

func player_by_id(pid: int) -> Dictionary:
	if pid < 0 or pid >= players.size():
		return {}
	return players[pid]

func route_open_for(team_route: String) -> bool:
	return door_is_open(route_door_id(team_route))

func extraction_zone(zone_id: String) -> Dictionary:
	for z in extraction:
		if z["id"] == zone_id:
			return z
	return {}

## Retorna o id da zona de extração aberta (e acessível a pid) mais próxima de pos, ou "".
func nearest_open_zone(pos: Vector3, pid: int = -1) -> String:
	var best := ""
	var best_d := INF
	for z in extraction:
		if not door_is_open_for(pid, z["door"]):
			continue
		var cx: float = (float(z["x0"]) + float(z["x1"])) * 0.5
		var cz: float = (float(z["z0"]) + float(z["z1"])) * 0.5
		var d := Geom.dxz2(pos.x, pos.z, cx, cz)
		if d < best_d:
			best_d = d
			best = z["id"]
	return best

func zone_center(zone_id: String) -> Vector3:
	for z in extraction:
		if z["id"] == zone_id:
			return Vector3((float(z["x0"]) + float(z["x1"])) * 0.5, 0.0, (float(z["z0"]) + float(z["z1"])) * 0.5)
	return Vector3.ZERO

func in_zone(pos: Vector3, z: Dictionary) -> bool:
	return pos.x >= float(z["x0"]) and pos.x <= float(z["x1"]) and pos.z >= float(z["z0"]) and pos.z <= float(z["z1"])

# ---------------------------------------------------------------------------
# Entradas / comandos
# ---------------------------------------------------------------------------

func set_input(pid: int, move: Vector2, run: bool, crouch: bool, interact_held: bool, jump: bool = false) -> void:
	if pid < 0 or pid >= players.size():
		return
	var p: Dictionary = players[pid]
	if p["mode"] != "free":
		p["in_move"] = Vector2.ZERO
		p["in_interact"] = false
		p["in_jump"] = false
		p["jump_req"] = false
		return
	var m := Vector2(clampf(move.x, -1.0, 1.0), clampf(move.y, -1.0, 1.0))
	if m.length() > 1.0:
		m = m.normalized()
	p["in_move"] = m
	p["in_run"] = run
	p["in_crouch"] = crouch
	p["in_interact"] = interact_held
	# Pulo por borda de subida (segurar a tecla não mantém o jogador pulando).
	if jump and not bool(p["in_jump"]):
		p["jump_req"] = true
	p["in_jump"] = jump

func set_look(pid: int, yaw: float) -> void:
	if pid < 0 or pid >= players.size():
		return
	players[pid]["yaw"] = Geom.wrap_angle(yaw)

func cmd_interact(pid: int) -> void:
	if pid < 0 or pid >= players.size() or finished:
		return
	var p: Dictionary = players[pid]
	if p["mode"] != "free" or time < float(p["stun_until"]):
		return
	if p["hidden"] >= 0:
		_leave_hideout(p)
		return
	var it: Variant = _nearest_item(p["pos"], p["yaw"])
	if it != null:
		_pickup(p, it)
		return
	var d: Variant = _nearest_door(p["pos"], 2.1)
	if d != null:
		_toggle_door(p, d)
		return
	var h: Variant = _nearest_hideout(p["pos"], 1.8)
	if h != null:
		_enter_hideout(p, h)
		return

func cmd_use(pid: int, pitch: float = 0.0) -> void:
	if pid < 0 or pid >= players.size() or finished:
		return
	var p: Dictionary = players[pid]
	if p["mode"] != "free" or time < float(p["stun_until"]) or p["hidden"] >= 0:
		return
	if p["inv"].is_empty() or float(p["attack_cd"]) > 0.0:
		return
	var item: String = p["inv"][clampi(int(p["sel"]), 0, p["inv"].size() - 1)]
	match item:
		"crowbar":
			# Rotas de fuga só abrem segurando E (canal). O golpe continua para portas emperradas.
			var d: Variant = _nearest_locked_door(p["pos"], 2.6, "crowbar", false)
			if d != null:
				_force_door(p, d)
			else:
				_swing_crowbar(p)
		"cutter":
			if _nearest_locked_door(p["pos"], 2.6, "cutter", true) != null:
				_toast(pid, "Segure E perto da cerca para cortá-la.")
			else:
				_toast(pid, "Use o Alicate de Corte na Cerca do Pátio (segure E perto dela).")
		"key":
			if _nearest_locked_door(p["pos"], 2.8, "key", true) != null:
				_toast(pid, "Segure E perto do portão para destrancá-lo.")
			else:
				_toast(pid, "Use a chave no Portão Principal (segure E perto dele).")
		"card":
			if _nearest_locked_door(p["pos"], 2.8, "card", true) != null:
				_toast(pid, "Segure E na leitora para passar o cartão.")
			else:
				_toast(pid, "Use o Cartão de Acesso na porta com leitora (segure E perto dela).")
		"shovel":
			if _nearest_locked_door(p["pos"], 2.6, "shovel", true) != null:
				_toast(pid, "Segure E perto da vala para cavar.")
			else:
				_toast(pid, "Use a Pá na saída de terra (segure E perto dela).")
		"bottle":
			_throw_bottle(p, pitch)

func cmd_select(pid: int, idx: int) -> void:
	if pid < 0 or pid >= players.size():
		return
	var p: Dictionary = players[pid]
	if p["inv"].is_empty():
		p["sel"] = 0
		return
	p["sel"] = clampi(idx, 0, p["inv"].size() - 1)

func cmd_cycle(pid: int) -> void:
	if pid < 0 or pid >= players.size():
		return
	var p: Dictionary = players[pid]
	if p["inv"].is_empty():
		p["sel"] = 0
		return
	p["sel"] = (int(p["sel"]) + 1) % p["inv"].size()

func cmd_drop(pid: int) -> void:
	if pid < 0 or pid >= players.size() or finished:
		return
	var p: Dictionary = players[pid]
	if p["mode"] != "free" or p["inv"].is_empty():
		return
	var idx := clampi(int(p["sel"]), 0, p["inv"].size() - 1)
	var item: String = p["inv"][idx]
	p["inv"].remove_at(idx)
	p["sel"] = clampi(idx, 0, max(0, p["inv"].size() - 1))
	var fwd := Geom.dir_from_yaw(p["yaw"])
	var pos := move_pos(p["pos"], fwd * 0.9, 0.35, int(p["id"]))
	_spawn_ground_item(item, pos)
	events.append({"type": "drop", "pid": pid, "item": item})

# ---------------------------------------------------------------------------
# Ações internas
# ---------------------------------------------------------------------------

func _toast(pid: int, text: String) -> void:
	events.append({"type": "toast", "pid": pid, "text": text})

func _spawn_ground_item(type: String, pos: Vector3) -> Dictionary:
	drop_seq += 1
	var it := {"id": "drop_%d" % drop_seq, "type": type, "pos": Vector3(pos.x, 0.0, pos.z), "available": true}
	items.append(it)
	return it

## Pontuação de um item como candidato a pegar a partir de pos/yaw.
## Devolve INF quando fora de alcance (longe demais ou fora do cone de mira).
static func item_pick_score(pos: Vector3, yaw: float, ix: float, iz: float) -> float:
	var d := Geom.dxz2(pos.x, pos.z, ix, iz)
	if d > PICK_FAR:
		return INF
	if d <= PICK_NEAR:
		return d
	var fwd := Geom.dir_from_yaw(yaw)
	var dx := ix - pos.x
	var dz := iz - pos.z
	var l := sqrt(dx * dx + dz * dz)
	if l <= 0.001 or (fwd.x * dx + fwd.z * dz) / l < PICK_CONE_DOT:
		return INF
	return d - PICK_AIM_BONUS

func _nearest_item(pos: Vector3, yaw: float) -> Variant:
	var best = null
	var best_s := INF
	for it in items:
		if not it["available"]:
			continue
		var ip: Vector3 = it["pos"]
		var s := item_pick_score(pos, yaw, ip.x, ip.z)
		if s < best_s:
			best_s = s
			best = it
	return best

func _pickup(p: Dictionary, it: Dictionary) -> void:
	var inv: Array = p["inv"]
	if it["type"] == "bottle" and count_bottles(inv) >= CFG.MAX_BOTTLES:
		_toast(int(p["id"]), "Você já carrega o máximo de garrafas (%d)." % CFG.MAX_BOTTLES)
		return
	if inv.size() >= CFG.INVENTORY_SIZE:
		_toast(int(p["id"]), "Inventário cheio. Descarte um item com G.")
		return
	it["available"] = false
	inv.append(it["type"])
	p["sel"] = inv.size() - 1
	events.append({"type": "pickup", "pid": p["id"], "item": it["type"], "item_id": it["id"]})
	_toast(int(p["id"]), "Pegou: %s" % CFG.ITEM_NAMES.get(it["type"], it["type"]))

func _nearest_door(pos: Vector3, max_dist: float) -> Variant:
	var best = null
	var best_d := max_dist
	for d in doors:
		var box := MapDef.door_box(d)
		var dist := Geom.dist_to_box_xz(pos, box)
		if dist <= best_d:
			best_d = dist
			best = d
	return best

func _nearest_locked_door(pos: Vector3, max_dist: float, type: String, route_only: bool = true) -> Variant:
	var best = null
	var best_d := max_dist
	for d in doors:
		if not d["locked"] or d["type"] != type:
			continue
		if _is_route_door(d["id"]) != route_only:
			continue
		if int(d.get("claim_pid", -1)) >= 0:
			# Rota já reivindicada: só o dono reabre, com E e sem item.
			continue
		var box := MapDef.door_box(d)
		var dist := Geom.dist_to_box_xz(pos, box)
		if dist <= best_d:
			best_d = dist
			best = d
	return best

func _nearest_hideout(pos: Vector3, max_dist: float) -> Variant:
	var best = null
	var best_d := max_dist
	for h in hideouts:
		if _hideout_occupant(h["id"]) != -1:
			continue
		var s: float = h["size"] * 0.5
		var cx := clampf(pos.x, float(h["x"]) - s, float(h["x"]) + s)
		var cz := clampf(pos.z, float(h["z"]) - s, float(h["z"]) + s)
		var dist := Geom.dxz2(pos.x, pos.z, cx, cz)
		if dist <= best_d:
			best_d = dist
			best = h
	return best

func _hideout_occupant(hideout_id: String) -> int:
	for p in players:
		if p["hidden"] >= 0 and p["hideout_id"] == hideout_id:
			return int(p["id"])
	return -1

func _toggle_door(p: Dictionary, d: Dictionary) -> void:
	var pid: int = int(p["id"])
	if _is_route_door(d["id"]) and int(d.get("claim_pid", -1)) >= 0:
		var cp: int = int(d["claim_pid"])
		if cp != pid:
			_toast(pid, "REIVINDICADO POR %s" % str(players[cp]["name"]))
			return
		if d["open"]:
			return
		_reopen_route(p, d)
		return
	if d["type"] == "energy":
		if time < float(p.get("energy_toast_at", -1.0)) + 2.0:
			return
		p["energy_toast_at"] = time
		_toast(pid, "Cerca elétrica energizada. Desligue o quadro de energia para atravessar.")
		return
	if d["locked"]:
		if d["type"] == "crowbar":
			_toast(pid, "Trancada. Selecione o Pé de Cabra e segure E para arrombar.")
		elif d["type"] == "key":
			_toast(pid, "Trancada. Selecione a Chave do Portão e segure E para destrancar.")
		elif d["type"] == "cutter":
			_toast(pid, "Trancada. Selecione o Alicate de Corte e segure E para cortar a cerca.")
		elif d["type"] == "card":
			_toast(pid, "Trancada. Selecione o Cartão de Acesso e segure E na leitora.")
		elif d["type"] == "shovel":
			_toast(pid, "Enterrada. Selecione a Pá e segure E para cavar.")
		return
	d["open"] = not d["open"]
	_rebuild_blocking()
	var pos := Vector3(d["x"], 0.0, d["z"])
	emit_noise(pos, CFG.NOISE_DOOR_OPEN if d["open"] else CFG.NOISE_DOOR_CLOSE, "door", pid)
	events.append({"type": "door", "door": d["id"], "open": d["open"], "pos": [pos.x, pos.z], "by": pid})

## Usado pela navegação (vigia/bots) para abrir portas normais que estejam no caminho.
func force_open_door(door_id: String, source) -> void:
	if not door_by_id.has(door_id):
		return
	var d: Dictionary = door_by_id[door_id]
	if d["open"] or d["locked"]:
		return
	d["open"] = true
	_rebuild_blocking()
	var pos := Vector3(d["x"], 0.0, d["z"])
	emit_noise(pos, CFG.NOISE_DOOR_OPEN * 0.6, "door", source)
	events.append({"type": "door", "door": d["id"], "open": true, "pos": [pos.x, pos.z], "by": source})

## Portas internas emperradas (pé de cabra): continuam públicas, sem consumo nem alarme.
func _force_door(p: Dictionary, d: Dictionary) -> void:
	d["locked"] = false
	d["open"] = true
	_rebuild_blocked()
	_rebuild_blocking()
	var pos := Vector3(d["x"], 0.0, d["z"])
	emit_noise(pos, CFG.NOISE_DOOR_FORCE, "force", int(p["id"]))
	events.append({"type": "door_force", "door": d["id"], "pos": [pos.x, pos.z], "by": p["id"]})
	_toast(int(p["id"]), "Arrombou: %s (barulho alto!)" % d["name"])

func _use_tool_on_door(p: Dictionary, d: Dictionary) -> void:
	if _is_route_door(d["id"]):
		_claim_route(p, d)
	else:
		_force_door(p, d)

func _unlock_with_key(p: Dictionary, d: Dictionary) -> void:
	_use_tool_on_door(p, d)

# ---------------------------------------------------------------------------
# Canal de ferramenta (segurar E) e sabotagem entre fugitivos
# ---------------------------------------------------------------------------

func _tool_hold_time(tool: String) -> float:
	match tool:
		"key": return CFG.TOOL_HOLD_KEY
		"cutter": return CFG.TOOL_HOLD_CUTTER
		"crowbar": return CFG.TOOL_HOLD_CROWBAR
		"card": return CFG.TOOL_HOLD_CARD
		"shovel": return CFG.TOOL_HOLD_SHOVEL
	return 0.0

func _tool_verb(tool: String) -> String:
	match tool:
		"key": return "DESTRAVANDO"
		"cutter": return "CORTANDO"
		"crowbar": return "ARROMBANDO"
		"card": return "PASSANDO"
		"shovel": return "CAVANDO"
	return ""

func _selected_item(p: Dictionary) -> String:
	if p["inv"].is_empty():
		return ""
	return str(p["inv"][clampi(int(p["sel"]), 0, p["inv"].size() - 1)])

func _clear_channel(p: Dictionary) -> void:
	p["chan"] = 0.0
	p["chan_door"] = ""
	p["chan_verb"] = ""
	p["chan_total"] = 0.0
	p["chan_pulse"] = 0.0
	p["chan_bell"] = 0.0

func _clear_sabotage(p: Dictionary) -> void:
	p["sab"] = 0.0
	p["sab_door"] = ""

func _channel_valid(p: Dictionary, d: Dictionary, tool: String) -> bool:
	if not _is_route_door(d["id"]) or not d["locked"] or str(d["type"]) != tool:
		return false
	if int(d.get("claim_pid", -1)) >= 0:
		return false
	return Geom.dist_to_box_xz(p["pos"], MapDef.door_box(d)) <= CFG.CHANNEL_RANGE

func _channel_door_for(p: Dictionary) -> Variant:
	var tool: String = _selected_item(p)
	if tool == "" or _tool_hold_time(tool) <= 0.0:
		return null
	var cur_id := str(p["chan_door"])
	if cur_id != "" and door_by_id.has(cur_id):
		var cur: Dictionary = door_by_id[cur_id]
		if _channel_valid(p, cur, tool):
			return cur
	var best = null
	var best_d := CFG.CHANNEL_RANGE
	for d in doors:
		if not _channel_valid(p, d, tool):
			continue
		var dist := Geom.dist_to_box_xz(p["pos"], MapDef.door_box(d))
		if dist <= best_d:
			best_d = dist
			best = d
	return best

func _sabotage_valid(p: Dictionary, d: Dictionary) -> bool:
	if not _is_route_door(d["id"]) or not d["open"]:
		return false
	var cp: int = int(d.get("claim_pid", -1))
	if cp < 0 or cp == int(p["id"]):
		return false
	return Geom.dist_to_box_xz(p["pos"], MapDef.door_box(d)) <= CFG.SABOTAGE_RANGE

func _sabotage_door_for(p: Dictionary) -> Variant:
	var cur_id := str(p["sab_door"])
	if cur_id != "" and door_by_id.has(cur_id):
		var cur: Dictionary = door_by_id[cur_id]
		if _sabotage_valid(p, cur):
			return cur
	var best = null
	var best_d := CFG.SABOTAGE_RANGE
	for d in doors:
		if not _sabotage_valid(p, d):
			continue
		var dist := Geom.dist_to_box_xz(p["pos"], MapDef.door_box(d))
		if dist <= best_d:
			best_d = dist
			best = d
	return best

func _update_channels(dt: float) -> void:
	for p in players:
		if p["mode"] != "free" or p["hidden"] >= 0 or time < float(p["stun_until"]):
			_clear_channel(p)
			_clear_sabotage(p)
			continue
		if not bool(p["in_interact"]) or (p["in_move"] as Vector2).length() > 0.01:
			_clear_channel(p)
			_clear_sabotage(p)
			continue
		# --- Canal para destrancar uma rota livre com a ferramenta ---
		var door: Variant = _channel_door_for(p)
		if door != null:
			var did: String = str(door["id"])
			if str(p["chan_door"]) != did:
				_clear_channel(p)
			_clear_sabotage(p)
			var tool: String = str(door["type"])
			var hold: float = _tool_hold_time(tool)
			p["chan_door"] = did
			p["chan_total"] = hold
			p["chan_verb"] = _tool_verb(tool)
			p["stamina"] = maxf(0.0, float(p["stamina"]) - CFG.CHANNEL_STAMINA_DRAIN * dt)
			p["chan_pulse"] = float(p["chan_pulse"]) + dt
			p["chan_bell"] = float(p["chan_bell"]) + dt
			if is_blackout():
				# Sem energia a trava cede, mas a ferramenta faz barulho que o vigia ouve.
				p["chan"] = minf(1.0, float(p["chan"]) + dt / hold)
				if float(p["chan_pulse"]) >= CFG.CHANNEL_NOISE_INTERVAL:
					p["chan_pulse"] = float(p["chan_pulse"]) - CFG.CHANNEL_NOISE_INTERVAL
					emit_noise(p["pos"], CFG.CHANNEL_NOISE_RADIUS, "tool_work", int(p["id"]))
				if float(p["chan_bell"]) >= CFG.CHANNEL_ALARM_INTERVAL:
					p["chan_bell"] = float(p["chan_bell"]) - CFG.CHANNEL_ALARM_INTERVAL
					emit_noise(Vector3(door["x"], 0.0, door["z"]), CFG.NOISE_ALARM, "alarm", int(p["id"]))
				if float(p["chan"]) >= 1.0:
					_claim_route(p, door)
					_clear_channel(p)
			else:
				# Com energia ligada a trava resiste: o canal não progride e pulsa alarme.
				p["chan"] = 0.0
				if float(p["chan_bell"]) >= CFG.CHANNEL_ALARM_INTERVAL:
					p["chan_bell"] = float(p["chan_bell"]) - CFG.CHANNEL_ALARM_INTERVAL
					emit_noise(Vector3(door["x"], 0.0, door["z"]), CFG.NOISE_ALARM, "alarm", int(p["id"]))
			continue
		_clear_channel(p)
		# --- Sabotagem de rota rival aberta ---
		var sdoor: Variant = _sabotage_door_for(p)
		if sdoor != null:
			var sid: String = str(sdoor["id"])
			if str(p["sab_door"]) != sid:
				_clear_sabotage(p)
			p["sab_door"] = sid
			p["sab"] = minf(1.0, float(p["sab"]) + dt / CFG.SABOTAGE_TIME)
			if float(p["sab"]) >= 1.0:
				_complete_sabotage(p, sdoor)
				_clear_sabotage(p)
			continue
		_clear_sabotage(p)

## Interações de segurar E que não são portas: quadro de energia e armário do vigia.
func _update_special_holds(dt: float) -> void:
	for p in players:
		var pid: int = int(p["id"])
		if p["mode"] != "free" or p["hidden"] >= 0 or time < float(p["stun_until"]):
			p["brk"] = 0.0
			p["cab"] = 0.0
			continue
		if not bool(p["in_interact"]) or (p["in_move"] as Vector2).length() > 0.01:
			p["brk"] = 0.0
			p["cab"] = 0.0
			continue
		# --- Quadro de energia: com a luz ligada, segurar E desliga por BLACKOUT_TIME ---
		if not is_blackout() and Geom.dxz(p["pos"], breaker_pos) <= CFG.BREAKER_RANGE:
			p["cab"] = 0.0
			p["brk"] = minf(1.0, float(p["brk"]) + dt / CFG.BREAKER_HOLD_TIME)
			if float(p["brk"]) >= 1.0:
				p["brk"] = 0.0
				_trigger_blackout(pid)
			continue
		p["brk"] = 0.0
		# --- Armário do vigia: retira o item do último slot ocupado ---
		if cabinet.is_empty() or p["inv"].size() >= CFG.INVENTORY_SIZE or Geom.dxz(p["pos"], cabinet_pos) > CFG.CABINET_RANGE:
			p["cab"] = 0.0
			continue
		p["cab"] = minf(1.0, float(p["cab"]) + dt / CFG.CABINET_HOLD_TIME)
		if float(p["cab"]) >= 1.0:
			p["cab"] = 0.0
			_take_from_cabinet(p)

func _trigger_blackout(pid: int) -> void:
	blackout_until = time + CFG.BLACKOUT_TIME
	emit_noise(breaker_pos, CFG.BREAKER_NOISE_RADIUS, "breaker", pid)
	events.append({"type": "blackout", "by": pid})
	_toast(pid, "Energia desligada! Luz e alarmes fora do ar por %ds." % int(CFG.BLACKOUT_TIME))

func _cabinet_free_slot() -> int:
	for s in cabinet_slots:
		var used := false
		for c in cabinet:
			if int(c["slot"]) == s:
				used = true
				break
		if not used:
			return s
	return -1

## Itens confiscados na captura vão para o armário (primeiro slot livre); se cheio, caem no chão.
func _confiscate_to_cabinet(p: Dictionary) -> void:
	var inv: Array = p["inv"]
	if inv.is_empty():
		return
	var stored: Array = []
	var n := inv.size()
	for i in n:
		var slot: int = _cabinet_free_slot()
		if slot >= 0:
			cabinet.append({"slot": slot, "type": inv[i]})
			stored.append(inv[i])
		else:
			var ang := TAU * float(i) / float(max(1, n))
			var pos := move_pos(cabinet_pos, Vector3(cos(ang), 0.0, sin(ang)) * 0.9, 0.3)
			_spawn_ground_item(inv[i], pos)
	inv.clear()
	p["sel"] = 0
	if not stored.is_empty():
		events.append({"type": "cabinet_store", "items": stored, "by": "guard"})

func _take_from_cabinet(p: Dictionary) -> void:
	if cabinet.is_empty():
		return
	var best_i := 0
	for i in cabinet.size():
		if int(cabinet[i]["slot"]) > int(cabinet[best_i]["slot"]):
			best_i = i
	var item: Dictionary = cabinet[best_i]
	var type: String = str(item["type"])
	if type == "bottle" and count_bottles(p["inv"]) >= CFG.MAX_BOTTLES:
		return
	cabinet.remove_at(best_i)
	p["inv"].append(type)
	p["sel"] = p["inv"].size() - 1
	events.append({"type": "cabinet_take", "item": type, "item_type": type, "pid": int(p["id"]), "slot": int(item["slot"])})
	_toast(int(p["id"]), "Recuperou do armário: %s" % CFG.ITEM_NAMES.get(type, type))

func cabinet_snapshot() -> Array:
	var out: Array = []
	for c in cabinet:
		out.append({"slot": int(c["slot"]), "type": str(c["type"])})
	out.sort_custom(func(a, b): return int(a["slot"]) < int(b["slot"]))
	return out

func _complete_sabotage(p: Dictionary, d: Dictionary) -> void:
	var pid: int = int(p["id"])
	var owner_pid: int = int(d.get("claim_pid", -1))
	if owner_pid < 0 or owner_pid == pid:
		return
	d["open"] = false
	d["locked"] = true
	d["gate_cd_until"] = time + CFG.GATE_REOPEN_CD
	_rebuild_blocked()
	_rebuild_blocking()
	var pos := Vector3(d["x"], 0.0, d["z"])
	emit_noise(pos, CFG.NOISE_ALARM, "alarm", pid)
	events.append({"type": "sabotage", "door": d["id"], "name": d["name"], "by": pid, "victim": owner_pid, "pos": [pos.x, pos.z]})
	_toast(owner_pid, "%s fechou seu portão!" % p["name"])
	_toast(pid, "Você fechou o portão de %s!" % players[owner_pid]["name"])

## Abre uma rota de fuga pela primeira vez: consome a ferramenta, reivindica a rota
## para o jogador e abre a janela de extração (o barulho acontece durante o canal).
func _claim_route(p: Dictionary, d: Dictionary) -> void:
	if int(d.get("claim_pid", -1)) >= 0:
		return
	var pid: int = int(p["id"])
	var tool: String = str(d["type"])
	var idx := find_inv(p, tool)
	if idx >= 0:
		p["inv"].remove_at(idx)
		p["sel"] = clampi(int(p["sel"]), 0, max(0, p["inv"].size() - 1))
	d["locked"] = false
	d["open"] = true
	d["claim_pid"] = pid
	d["gate_until"] = time + CFG.GATE_WINDOW
	d["gate_cd_until"] = 0.0
	_rebuild_blocked()
	_rebuild_blocking()
	_toast(pid, "Você reivindicou %s! Extraia em até %ds." % [d["name"], int(CFG.GATE_WINDOW)])

## O dono reabre a própria rota (sem item) respeitando o cooldown de GATE_REOPEN_CD.
func _reopen_route(p: Dictionary, d: Dictionary) -> void:
	var pid: int = int(p["id"])
	if time < float(d.get("gate_cd_until", 0.0)):
		_toast(pid, "%s reabre em %ds." % [d["name"], int(ceil(float(d["gate_cd_until"]) - time))])
		return
	d["locked"] = false
	d["open"] = true
	d["gate_until"] = time + CFG.GATE_WINDOW
	d["gate_cd_until"] = 0.0
	_rebuild_blocked()
	_rebuild_blocking()
	_emit_route_alarm(p, d)
	_toast(pid, "Você reabriu %s! Extraia em até %ds." % [d["name"], int(CFG.GATE_WINDOW)])

func _emit_route_alarm(p: Dictionary, d: Dictionary) -> void:
	var pid: int = int(p["id"])
	var pos := Vector3(d["x"], 0.0, d["z"])
	emit_noise(pos, CFG.NOISE_ALARM, "alarm", pid)
	events.append({"type": "alarm", "door": d["id"], "name": d["name"], "pos": [pos.x, pos.z], "by": pid})

## Fecha a janela das rotas cujo tempo acabou. A reivindicação permanece com o dono.
func _update_route_gates() -> void:
	var changed := false
	for d in doors:
		if not _is_route_door(d["id"]):
			continue
		if int(d.get("claim_pid", -1)) < 0:
			continue
		if d["open"] and time >= float(d["gate_until"]):
			d["open"] = false
			d["locked"] = true
			d["gate_cd_until"] = time + CFG.GATE_REOPEN_CD
			changed = true
			events.append({"type": "gate_close", "door": d["id"], "name": d["name"], "pos": [d["x"], d["z"]], "pid": int(d["claim_pid"])})
			_toast(int(d["claim_pid"]), "%s fechou. Reabra com E em %ds." % [d["name"], int(CFG.GATE_REOPEN_CD)])
	if changed:
		_rebuild_blocked()
		_rebuild_blocking()

func _swing_crowbar(p: Dictionary) -> void:
	var pid: int = p["id"]
	p["attack_cd"] = 0.7
	emit_noise(p["pos"], CFG.NOISE_SWING, "swing", pid)
	events.append({"type": "swing", "pid": pid})
	var fwd := Geom.dir_from_yaw(p["yaw"])
	var half_arc := deg_to_rad(CFG.CROWBAR_ARC_DEG) * 0.5
	# Vigia
	var gdir := Vector3(guard["pos"].x - p["pos"].x, 0.0, guard["pos"].z - p["pos"].z)
	var gdist := gdir.length()
	if gdist <= CFG.CROWBAR_RANGE + 0.5:
		var ang := 0.0
		if gdist > 0.001:
			ang = absf(fwd.angle_to(gdir / gdist))
		if ang <= half_arc and time >= float(guard["immune_until"]):
			stun_guard(CFG.STUN_TIME_CROWBAR_GUARD, pid)
	# Outros jogadores
	for q in players:
		if q["id"] == pid or q["mode"] != "free" or q["hidden"] >= 0:
			continue
		var qdir := Vector3(q["pos"].x - p["pos"].x, 0.0, q["pos"].z - p["pos"].z)
		var qdist := qdir.length()
		if qdist > CFG.CROWBAR_RANGE + 0.35:
			continue
		var qang := 0.0
		if qdist > 0.001:
			qang = absf(fwd.angle_to(qdir / qdist))
		if qang <= half_arc and time >= float(q["immune_until"]):
			_stun_player(q, CFG.STUN_TIME_CROWBAR_PLAYER, pid)

func stun_guard(duration: float, by) -> void:
	if time < float(guard["immune_until"]):
		return
	guard["stun_until"] = time + duration
	guard["immune_until"] = time + CFG.STUN_IMMUNITY_GUARD
	guard["target_pid"] = -1
	events.append({"type": "stun_guard", "by": by, "pos": [guard["pos"].x, guard["pos"].z]})
	if by is int and by >= 0 and by < players.size():
		_toast(int(by), "Você atordoou o vigia!")

func _stun_player(q: Dictionary, duration: float, by: int) -> void:
	if time < float(q["immune_until"]):
		return
	q["stun_until"] = time + duration
	q["immune_until"] = time + CFG.STUN_IMMUNITY_PLAYER
	events.append({"type": "stun_player", "pid": q["id"], "by": by})
	if by >= 0 and by < players.size():
		_toast(by, "Você atordoou %s!" % q["name"])
	_toast(int(q["id"]), "Você foi atordoado por %s!" % (players[by]["name"] if by >= 0 and by < players.size() else "alguém"))

func _throw_bottle(p: Dictionary, pitch: float) -> void:
	var inv: Array = p["inv"]
	var idx := find_inv(p, "bottle")
	if idx < 0:
		return
	inv.remove_at(idx)
	p["sel"] = clampi(int(p["sel"]), 0, max(0, inv.size() - 1))
	var pt := clampf(pitch, -0.7, 0.7)
	var eye_h: float = CFG.CROUCH_EYE_HEIGHT if p["crouch"] else CFG.EYE_HEIGHT
	var dir := Vector3(-sin(p["yaw"]) * cos(pt), sin(pt), -cos(p["yaw"]) * cos(pt))
	var horiz := Vector3(dir.x, 0.0, dir.z)
	if horiz.length() > 0.001:
		horiz = horiz.normalized()
	var start: Vector3 = p["pos"] + Vector3(0.0, eye_h, 0.0) + horiz * 0.45
	var vel: Vector3 = dir * CFG.BOTTLE_THROW_SPEED + Vector3(0.0, CFG.BOTTLE_UP_SPEED, 0.0)
	bottles.append({"owner": int(p["id"]), "pos": start, "vel": vel, "timer": CFG.BOTTLE_MAX_TIME})
	events.append({"type": "throw", "pid": p["id"], "pos": [start.x, start.z]})

func _enter_hideout(p: Dictionary, h: Dictionary) -> void:
	# O vigia viu o jogador entrar? Então ele desconfia do esconderijo.
	if guard_ai != null and guard_ai.guard_would_see(self, p["pos"], p["crouch"]):
		guard["suspect_hideout"] = h["id"]
		guard["suspect_until"] = time + 10.0
	_ground_player(p)
	p["jump_req"] = false
	p["hidden"] = 1
	p["hideout_id"] = h["id"]
	p["hide_return"] = p["pos"]
	p["pos"] = Vector3(h["x"], 0.0, h["z"])
	NavAgent.reset(p)
	events.append({"type": "hide", "pid": p["id"], "hideout": h["id"]})
	_toast(int(p["id"]), "Você se escondeu (%s). Pressione E para sair." % h["name"])

func _leave_hideout(p: Dictionary) -> void:
	var back: Vector3 = p["hide_return"]
	p["hidden"] = -1
	p["hideout_id"] = ""
	p["pos"] = move_pos(back, Vector3.ZERO, p["radius"], int(p["id"]))
	NavAgent.reset(p)
	events.append({"type": "unhide", "pid": p["id"]})

func capture_player(pid: int) -> void:
	var p: Dictionary = players[pid]
	if p["mode"] != "free" or p["hidden"] >= 0:
		return
	p["mode"] = "detained"
	p["detained_until"] = time + CFG.DETAIN_TIME
	p["hidden"] = -1
	p["hideout_id"] = ""
	p["stun_until"] = 0.0
	p["escape_progress"] = 0.0
	p["in_move"] = Vector2.ZERO
	p["in_interact"] = false
	p["in_jump"] = false
	p["jump_req"] = false
	_clear_channel(p)
	_clear_sabotage(p)
	_ground_player(p)
	p["pos"] = move_pos(detain_pos, Vector3.ZERO, p["radius"], pid)
	NavAgent.reset(p)
	var lost_claims := false
	for d in doors:
		if not _is_route_door(d["id"]) or int(d.get("claim_pid", -1)) != pid:
			continue
		d["claim_pid"] = -1
		d["open"] = false
		d["locked"] = true
		d["gate_cd_until"] = 0.0
		d["gate_until"] = 0.0
		lost_claims = true
		events.append({"type": "claim_lost", "pid": pid, "door": d["id"], "name": d["name"]})
	if lost_claims:
		_rebuild_blocked()
		_rebuild_blocking()
	_confiscate_to_cabinet(p)
	guard["target_pid"] = -1
	guard["state"] = "capture"
	guard["state_timer"] = 0.0
	guard["suspect_hideout"] = ""
	NavAgent.reset(guard)
	emit_noise(detain_pos, CFG.NOISE_CAPTURE, "capture", "guard")
	events.append({"type": "captured", "pid": pid, "by": "guard", "pos": [detain_pos.x, detain_pos.z]})
	for q in players:
		_toast(int(q["id"]), "%s foi capturado pelo vigia!" % p["name"])

func _drop_all_items(p: Dictionary, at: Vector3) -> void:
	var inv: Array = p["inv"]
	var n := inv.size()
	for i in n:
		var ang := TAU * float(i) / float(max(1, n))
		var off := Vector3(cos(ang), 0.0, sin(ang)) * 0.9
		var pos := move_pos(at, off, 0.3)
		_spawn_ground_item(inv[i], pos)
	inv.clear()
	p["sel"] = 0

func _release_player(p: Dictionary) -> void:
	p["mode"] = "free"
	p["detained_until"] = 0.0
	_ground_player(p)
	p["jump_req"] = false
	NavAgent.reset(p)
	p["pos"] = move_pos(_release_point(), Vector3.ZERO, p["radius"], int(p["id"]))
	_drop_all_items(p, p["pos"])
	p["slow_until"] = time + CFG.DETAIN_SLOW_TIME
	events.append({"type": "auto_released", "pid": p["id"]})
	_toast(int(p["id"]), "Libertação automática: você perdeu os itens e está lento por %ds." % int(CFG.DETAIN_SLOW_TIME))

## Ponto seguro para soltar o detido: o waypoint mais longe do vigia,
## preferindo os que estão fora da linha de visão dele.
func _release_point() -> Vector3:
	var best: Vector3 = detain_pos + Vector3(0.0, 0.0, -6.0)
	var best_score := -INF
	var geye := Vector3(guard["pos"].x, CFG.GUARD_EYE_HEIGHT, guard["pos"].z)
	for wid in waypoints.keys():
		var wp: Vector3 = waypoints[wid]
		var d: float = Geom.dxz(wp, guard["pos"])
		var hidden: bool = not Geom.los_clear(geye, Vector3(wp.x, 1.1, wp.z), blocking_by_pid.get(-1, blocking))
		var score: float = d + (8.0 if hidden else 0.0)
		if score > best_score:
			best_score = score
			best = wp
	return best

# ---------------------------------------------------------------------------
# Ruído
# ---------------------------------------------------------------------------

func emit_noise(pos: Vector3, radius: float, kind: String, source) -> void:
	noises.append({"pos": Vector3(pos.x, 0.0, pos.z), "radius": radius, "kind": kind, "source": source, "seq": noise_next_seq})
	noise_next_seq += 1
	events.append({"type": "noise", "pos": [pos.x, pos.z], "radius": radius, "kind": kind, "source": source})

## Ruídos ainda não processados pelo vigia.
func take_guard_noises() -> Array:
	var out: Array = []
	for n in noises:
		if int(n["seq"]) > guard_noise_seq:
			out.append(n)
	if not noises.is_empty():
		guard_noise_seq = maxi(guard_noise_seq, int(noises[noises.size() - 1]["seq"]))
	return out

## Ruídos ainda não processados pelos bots (chamado uma vez por tick).
func take_bot_noises() -> Array:
	var out: Array = []
	for n in noises:
		if int(n["seq"]) > bot_noise_seq:
			out.append(n)
	if not noises.is_empty():
		bot_noise_seq = maxi(bot_noise_seq, int(noises[noises.size() - 1]["seq"]))
	return out

# ---------------------------------------------------------------------------
# Movimento
# ---------------------------------------------------------------------------

## Move um círculo e resolve colisões. pid < 0 usa a colisão do vigia/global;
## rotas reivindicadas e abertas são sólidas para todos, exceto para o dono (pid).
func move_pos(pos: Vector3, delta: Vector3, radius: float, pid: int = -1) -> Vector3:
	var p: Vector3 = pos + delta
	p.y = 0.0
	var boxes: Array = blocking_by_pid.get(pid, blocking)
	p = Geom.resolve_circle(p, radius, boxes)
	p.x = clampf(p.x, -MAP_LIMIT_X, MAP_LIMIT_X)
	p.z = clampf(p.z, -MAP_LIMIT_Z, MAP_LIMIT_Z)
	return p

func _move_human(p: Dictionary, dt: float) -> void:
	var move: Vector2 = p["in_move"]
	var want_run: bool = p["in_run"] and not p["in_crouch"] and move.length() > 0.1
	var can_run: bool = float(p["stamina"]) > 0.0 or bool(p["run"] and float(p["stamina"]) > 0.0)
	p["run"] = want_run and float(p["stamina"]) > CFG.STAMINA_RUN_MIN
	p["crouch"] = bool(p["in_crouch"])
	if move.length() <= 0.01:
		p["run"] = false
		p["moving"] = false
		# Parado segurando E (canal/sabotagem) não regenera; o canal drena 0,18/s.
		if not bool(p["in_interact"]):
			p["stamina"] = minf(1.0, float(p["stamina"]) + CFG.STAMINA_REGEN * dt)
		return
	var speed: float = CFG.CROUCH_SPEED if p["crouch"] else (CFG.RUN_SPEED if p["run"] else CFG.WALK_SPEED)
	if time < float(p["slow_until"]):
		speed *= CFG.DETAIN_SLOW_FACTOR
	var yaw: float = p["yaw"]
	var fwd := Geom.dir_from_yaw(yaw)
	var right := Vector3(cos(yaw), 0.0, -sin(yaw))
	var dir: Vector3 = right * move.x + fwd * move.y
	if dir.length() > 1.0:
		dir = dir.normalized()
	var before: Vector3 = p["pos"]
	p["pos"] = move_pos(p["pos"], dir * speed * dt, p["radius"], int(p["id"]))
	p["moving"] = true
	if p["run"]:
		p["stamina"] = maxf(0.0, float(p["stamina"]) - CFG.STAMINA_DRAIN * dt)
	else:
		p["stamina"] = minf(1.0, float(p["stamina"]) + CFG.STAMINA_REGEN * dt)
	if can_run and Geom.dxz(before, p["pos"]) <= 0.0001:
		p["moving"] = false

func _ground_player(p: Dictionary) -> void:
	p["y"] = CFG.JUMP_GROUND_Y
	p["vy"] = 0.0
	p["grounded"] = true

## Integra o pulo (altura visual). A colisão horizontal continua acontecendo no
## plano XZ; aqui só cuidamos de y/vy, custo de fôlego e ruído de aterrissagem.
func _step_jump(p: Dictionary, dt: float, allow_jump: bool) -> void:
	if allow_jump and bool(p["jump_req"]) and bool(p["grounded"]) and not bool(p["crouch"]):
		p["vy"] = CFG.JUMP_SPEED
		p["grounded"] = false
		p["stamina"] = maxf(0.0, float(p["stamina"]) - CFG.JUMP_STAMINA_COST)
		events.append({"type": "jump", "pid": p["id"], "pos": [p["pos"].x, p["pos"].z]})
	p["jump_req"] = false
	if bool(p["grounded"]):
		p["y"] = CFG.JUMP_GROUND_Y
		p["vy"] = 0.0
		return
	var vy: float = float(p["vy"]) - CFG.JUMP_GRAVITY * dt
	var ny: float = float(p["y"]) + vy * dt
	if ny <= CFG.JUMP_GROUND_Y:
		p["y"] = CFG.JUMP_GROUND_Y
		p["vy"] = 0.0
		p["grounded"] = true
		p["step_timer"] = maxf(float(p["step_timer"]), 0.2)
		emit_noise(p["pos"], CFG.NOISE_LANDING, "land", int(p["id"]))
		events.append({"type": "land", "pid": p["id"], "pos": [p["pos"].x, p["pos"].z], "vy": vy})
	else:
		p["y"] = ny
		p["vy"] = vy

func _update_steps(p: Dictionary, dt: float) -> void:
	if p["mode"] != "free" or p["hidden"] >= 0 or not p["moving"] or not bool(p["grounded"]):
		p["step_timer"] = maxf(0.0, float(p["step_timer"]) - dt)
		return
	p["step_timer"] = float(p["step_timer"]) - dt
	if float(p["step_timer"]) > 0.0:
		return
	if p["crouch"]:
		emit_noise(p["pos"], CFG.NOISE_STEP_CROUCH, "step", int(p["id"]))
		p["step_timer"] = CFG.STEP_INTERVAL_CROUCH
	elif p["run"]:
		emit_noise(p["pos"], CFG.NOISE_STEP_RUN, "step", int(p["id"]))
		p["step_timer"] = CFG.STEP_INTERVAL_RUN
	else:
		emit_noise(p["pos"], CFG.NOISE_STEP_WALK, "step", int(p["id"]))
		p["step_timer"] = CFG.STEP_INTERVAL_WALK

# ---------------------------------------------------------------------------
# Projéteis
# ---------------------------------------------------------------------------

func _step_bottles(dt: float) -> void:
	for i in range(bottles.size() - 1, -1, -1):
		var b: Dictionary = bottles[i]
		b["timer"] = float(b["timer"]) - dt
		var prev: Vector3 = b["pos"]
		var vel: Vector3 = b["vel"]
		vel.y -= CFG.BOTTLE_GRAVITY * dt
		var nxt: Vector3 = prev + vel * dt
		b["vel"] = vel
		var hit := false
		var hit_target := ""
		var hit_pid := -1
		if nxt.y <= 0.08 or float(b["timer"]) <= 0.0:
			hit = true
		if not hit:
			for box in blocking:
				if Geom.segment_hits_box(prev, nxt, box):
					hit = true
					break
		if not hit:
			if absf(nxt.x) > MAP_LIMIT_X + 0.4 or absf(nxt.z) > MAP_LIMIT_Z + 0.4:
				hit = true
		# Personagens
		if not hit:
			for q in players:
				if q["mode"] != "free" or q["hidden"] >= 0:
					continue
				var d := Geom.dist_point_segment_xz(q["pos"].x, q["pos"].z, prev.x, prev.z, nxt.x, nxt.z)
				if d < 0.7 and nxt.y > 0.1 and nxt.y < 1.95:
					if int(q["id"]) != int(b["owner"]) or float(b["timer"]) < CFG.BOTTLE_MAX_TIME - 0.25:
						hit = true
						hit_target = "player"
						hit_pid = int(q["id"])
						break
		if not hit:
			var gd := Geom.dist_point_segment_xz(guard["pos"].x, guard["pos"].z, prev.x, prev.z, nxt.x, nxt.z)
			if gd < 0.85 and nxt.y > 0.4 and nxt.y < 2.3:
				hit = true
				hit_target = "guard"
		if hit:
			var impact := Vector3(nxt.x, 0.0, nxt.z)
			emit_noise(impact, CFG.NOISE_BOTTLE_BREAK, "bottle", int(b["owner"]))
			events.append({"type": "bottle_break", "pos": [impact.x, impact.z], "by": b["owner"]})
			if hit_target == "guard":
				stun_guard(CFG.STUN_TIME_BOTTLE_GUARD, int(b["owner"]))
			elif hit_target == "player":
				_stun_player(players[hit_pid], CFG.STUN_TIME_BOTTLE_PLAYER, int(b["owner"]))
			bottles.remove_at(i)
		else:
			b["pos"] = nxt

# ---------------------------------------------------------------------------
# Extração
# ---------------------------------------------------------------------------

func _step_extraction(dt: float) -> void:
	for p in players:
		if p["mode"] != "free" or p["hidden"] >= 0 or time < float(p["stun_until"]):
			p["escape_progress"] = 0.0
			continue
		var in_open_zone := false
		for z in extraction:
			if in_zone(p["pos"], z) and door_is_open_for(int(p["id"]), z["door"]):
				in_open_zone = true
				break
		if in_open_zone:
			p["escape_progress"] = float(p["escape_progress"]) + dt
			if float(p["escape_progress"]) >= CFG.EXTRACT_TIME:
				p["mode"] = "escaped"
				p["escape_progress"] = CFG.EXTRACT_TIME
				p["escaped_at"] = time
				p["in_move"] = Vector2.ZERO
				p["in_run"] = false
				p["in_crouch"] = false
				p["in_interact"] = false
				p["in_jump"] = false
				p["jump_req"] = false
				_clear_channel(p)
				_clear_sabotage(p)
				_ground_player(p)
				p["crouch"] = false
				p["run"] = false
				NavAgent.reset(p)
				emit_noise(p["pos"], 6.0, "escape", int(p["id"]))
				var order: int = count_escaped()
				p["escape_order"] = order
				events.append({"type": "escaped", "pid": p["id"], "order": order})
				if count_escaped() >= players.size():
					_finish(int(p["id"]), "all_escaped")
					return
		else:
			p["escape_progress"] = 0.0

## Cerca elétrica: as portas "energy" só abrem durante o blecaute.
func _update_energy_doors() -> void:
	if energy_doors.is_empty():
		return
	var want_open: bool = is_blackout()
	var changed := false
	for d in energy_doors:
		if bool(d["open"]) != want_open:
			d["open"] = want_open
			changed = true
			events.append({"type": "energy", "door": d["id"], "open": want_open, "pos": [d["x"], d["z"]]})
			emit_noise(Vector3(float(d["x"]), 0.0, float(d["z"])), 6.0, "energy", "map")
	if changed:
		_rebuild_blocked()
		_rebuild_blocking()

## Cão de guarda (late e alerta o vigia) e galinhas (assustam e fazem ruído).
func _update_animals(dt: float) -> void:
	if dog_cd > 0.0:
		dog_cd = maxf(0.0, dog_cd - dt)
	if chicken_cd > 0.0:
		chicken_cd = maxf(0.0, chicken_cd - dt)
	if not dog_active and chickens.is_empty():
		return
	for p in players:
		if p["mode"] != "free" or p["hidden"] >= 0:
			continue
		var pos: Vector3 = p["pos"]
		if dog_active and dog_cd <= 0.0:
			var dd: float = Geom.dxz2(pos.x, pos.z, dog_pos.x, dog_pos.z)
			if dd <= dog_radius and bool(p.get("moving", false)) and (bool(p["run"]) or not bool(p["crouch"])):
				dog_cd = CFG.DOG_BARK_COOLDOWN
				emit_noise(dog_pos, CFG.NOISE_DOG_BARK, "dog", int(p["id"]))
				events.append({"type": "dog_bark", "pos": [dog_pos.x, dog_pos.z], "pid": int(p["id"])})
				_toast(int(p["id"]), "O cão latiu! O vigia vem ver.")
				continue
		if not chickens.is_empty() and chicken_cd <= 0.0 and bool(p.get("moving", false)):
			for cpos in chickens:
				var cd: float = Geom.dxz2(pos.x, pos.z, cpos.x, cpos.z)
				if cd <= CFG.CHICKEN_RADIUS:
					chicken_cd = CFG.CHICKEN_COOLDOWN
					emit_noise(cpos, CFG.NOISE_CHICKEN, "chicken", int(p["id"]))
					events.append({"type": "chicken", "pos": [cpos.x, cpos.z], "pid": int(p["id"])})
					break

func _finish_by_time() -> void:
	_finish(-1, "time")

func _finish(w: int, reason: String) -> void:
	if finished:
		return
	finished = true
	winner = w
	finish_reason = reason
	events.append({"type": "match_end", "winner": w, "reason": reason})

# ---------------------------------------------------------------------------
# Loop principal
# ---------------------------------------------------------------------------

func step(dt: float) -> void:
	if finished:
		return
	dt = clampf(dt, 0.0, 0.05)
	if dt <= 0.0:
		return
	tick_count += 1
	time += dt
	time_left = maxf(0.0, time_left - dt)
	if blackout_until > 0.0 and time >= blackout_until:
		blackout_until = 0.0
		events.append({"type": "blackout_end"})
	_update_route_gates()
	_update_energy_doors()

	# 1) Timers, libertação automática e movimento dos humanos
	for p in players:
		p["moving"] = false
		p["attack_cd"] = maxf(0.0, float(p["attack_cd"]) - dt)
		if p["mode"] == "detained":
			p["run"] = false
			p["crouch"] = false
			if time >= float(p["detained_until"]):
				_release_player(p)
			continue
		if p["mode"] != "free" or p["hidden"] >= 0 or p["is_bot"]:
			continue
		if time < float(p["stun_until"]):
			p["run"] = false
			_step_jump(p, dt, false)
			continue
		_move_human(p, dt)
		_step_jump(p, dt, true)

	# 2) Garrafas em voo
	_step_bottles(dt)

	# 3) Vigia (IA)
	guard_ai.step(self, dt)

	# 4) Bots fugitivos (IA)
	bot_ai.step(self, dt)

	# 4.5) Canal de ferramenta/sabotagem (segurar E)
	_update_special_holds(dt)
	_update_channels(dt)

	# 4.6) Cão de guarda e galinhas (v0.9.0)
	_update_animals(dt)

	# 5) Passos (ruído) dos jogadores e do vigia
	for p in players:
		_update_steps(p, dt)
	_update_guard_steps(dt)

	# 6) Resgate e extração
	_step_extraction(dt)

	# 7) Fim por tempo
	if not finished and time_left <= 0.0:
		_finish_by_time()

	# 8) Poda de ruídos já processados por todos
	while not noises.is_empty() and int(noises[0]["seq"]) <= mini(guard_noise_seq, bot_noise_seq):
		noises.pop_front()

func _update_guard_steps(dt: float) -> void:
	if not guard["moving"]:
		guard["step_timer"] = maxf(0.0, float(guard["step_timer"]) - dt)
		return
	guard["step_timer"] = float(guard["step_timer"]) - dt
	if float(guard["step_timer"]) <= 0.0:
		emit_noise(guard["pos"], CFG.NOISE_STEP_GUARD, "guard_step", "guard")
		guard["step_timer"] = 0.55

# ---------------------------------------------------------------------------
# Snapshot para o cliente
# ---------------------------------------------------------------------------

func build_snapshot() -> Dictionary:
	var ps: Array = []
	for p in players:
		ps.append({
			"id": p["id"], "name": p["name"], "bot": p["is_bot"], "conn": p["connected"],
			"x": p["pos"].x, "z": p["pos"].z, "yaw": p["yaw"], "mode": p["mode"], "hid": p["hidden"] >= 0,
			"inv": p["inv"].duplicate(), "sel": p["sel"], "stam": p["stamina"],
			"stun": time < float(p["stun_until"]), "slow": time < float(p["slow_until"]),
			"det": maxf(0.0, float(p["detained_until"]) - time), "esc": p["escape_progress"],
			"crouch": p["crouch"], "run": p["run"],
			"y": p["y"], "vy": p["vy"], "air": not bool(p["grounded"]),
			"chan": float(p["chan"]), "chan_door": p["chan_door"], "chan_verb": p["chan_verb"], "chan_total": float(p["chan_total"]),
			"sab": float(p["sab"]), "sab_door": p["sab_door"],
			"brk": float(p["brk"]), "cab": float(p["cab"]),
		})
	var ds: Array = []
	for d in doors:
		var claimed := int(d.get("claim_pid", -1))
		var gate_left := 0.0
		if d["open"] and claimed >= 0:
			gate_left = maxf(0.0, float(d.get("gate_until", 0.0)) - time)
		var gate_cd := maxf(0.0, float(d.get("gate_cd_until", 0.0)) - time) if claimed >= 0 else 0.0
		ds.append({
			"id": d["id"], "open": d["open"], "locked": d["locked"],
			"claim": claimed, "gate_left": gate_left, "gate_max": CFG.GATE_WINDOW, "gate_cd": gate_cd,
		})
	var its: Array = []
	for it in items:
		if it["available"]:
			its.append({"id": it["id"], "type": it["type"], "x": it["pos"].x, "y": float(it["pos"].y), "z": it["pos"].z})
	var bs: Array = []
	for b in bottles:
		bs.append({"x": b["pos"].x, "y": b["pos"].y, "z": b["pos"].z})
	var snap := {
		"t": time, "left": time_left, "match_total": match_total, "finished": finished, "winner": winner, "reason": finish_reason,
		"players": ps, "doors": ds, "items": its, "bottles": bs,
		"blackout_left": blackout_left(), "cabinet": cabinet_snapshot(),
		"guard": {
			"x": guard["pos"].x, "z": guard["pos"].z, "yaw": guard["yaw"], "state": guard["state"],
			"stun": time < float(guard["stun_until"]), "imm": time < float(guard["immune_until"]),
			"alert": time < float(guard.get("alert_until", 0.0)),
			"alert_left": maxf(0.0, float(guard.get("alert_until", 0.0)) - time),
		},
		"events": events.duplicate(),
	}
	events.clear()
	return snap
