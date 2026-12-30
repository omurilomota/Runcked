extends RefCounted
## Sessão "Treino": partida offline na Escola Municipal com o MapDef/MatchSim
## reais, sem bots e com o vigia passivo. Conduz o jogador por 5 ou 6 objetivos
## (os obrigatórios + dicas opcionais): ir ao marcador, pegar a chave da
## portaria, (desligar o quadro de energia, quando o sim tem blecaute),
## segurar E no Portão da Portaria até destrancar, segurar a extração e, por
## fim, praticar as dicas opcionais na escola.
## Expõe a mesma interface da OfflineSession para o GameView.

const CFG = preload("res://scripts/autoload/game_config.gd")
const Geom = preload("res://scripts/core/geom.gd")
const OfflineSession = preload("res://scripts/net/offline_session.gd")

## O treino acontece sempre na escola (o jogador pode estar com outro mapa escolhido).
const MAP_ID := "escola"
const TOTAL_STEPS := 5
## Marcador inicial: até 6 m à frente do spawn, na direção da rota.
const MOVE_DIST := 6.0
## Chave da portaria: entre o portão e o spawn, sempre no lado de dentro.
const KEY_DIST := 2.6
## Quadro de energia (disjuntor): fallback da escola quando o mapa não o expõe.
const BREAKER_HOLD := 3.5
const BREAKER_FALLBACK := Vector3(1.0, 0.0, 4.2)

var off = null
var sim = null
var local_pid := 0
var local_name := "Você"
var paused := false
var seed_value := 0
var step := 0 # objetivo atual
var recap_pending := false

# Pontos do treino, derivados dos dados do mapa da escola.
var route_door := ""
var route_name := "Portão da Portaria"
var move_marker := Vector3.ZERO
var key_pos := Vector3.ZERO
var bottle_pos := Vector3.ZERO
var extract_pos := Vector3.ZERO

# Escada de passos: com o quadro de energia (v0.7) são 6 passos; sem ele, 5.
var has_breaker := false
var total_steps := TOTAL_STEPS
var route_step := 2
var extract_step := 3
var recap_step := 4
var breaker_pos := Vector3.ZERO

func _init(seed_v: int, player_name: String) -> void:
	local_name = player_name
	seed_value = seed_v
	_start()

func _start() -> void:
	var opts := {"solo": true, "guard_off": true}
	# OfflineSession.new(seed, nome, map_id, opts); sem o registro de mapas
	# (branch anterior ao mapa novo) o treino cai na assinatura antiga.
	var ctor: Variant = OfflineSession
	if ResourceLoader.exists("res://scripts/core/map_registry.gd"):
		off = ctor.new(seed_value, local_name, MAP_ID, opts)
	else:
		off = ctor.new(seed_value, local_name, opts)
	sim = off.sim
	step = 0
	recap_pending = false
	has_breaker = _sim_has_breaker()
	total_steps = 6 if has_breaker else TOTAL_STEPS
	route_step = 3 if has_breaker else 2
	extract_step = route_step + 1
	recap_step = extract_step + 1
	_place_tutorial()
	_setup_items()
	_sync()

## O sim tem o quadro de energia (v0.7)? Detecta pelo estado que ele expõe.
func _sim_has_breaker() -> bool:
	if sim == null:
		return false
	if sim.get("blackout_left") != null or sim.get("blackout_until") != null:
		return true
	if sim.get("breaker") != null:
		return true
	if sim.map is Dictionary and (sim.map.has("breaker") or sim.map.has("power_panel")):
		return true
	for key in ["blackout_until", "blackout_left"]:
		if sim.has_method("get_" + key):
			return true
	return false

func _breaker_off() -> bool:
	if sim == null:
		return false
	var left = sim.get("blackout_left")
	if left != null:
		return float(left) > 0.0
	var until = sim.get("blackout_until")
	if until != null:
		return float(until) > float(sim.get("time", 0.0))
	return false

func _door_def(door_id: String) -> Dictionary:
	for d in sim.map.get("doors", []):
		if str(d.get("id", "")) == door_id:
			return d
	return {}

## Rota do treino: a primeira saída de chave do mapa (o Portão da Portaria).
func _pick_extraction() -> Dictionary:
	var ex: Array = sim.map.get("extraction", [])
	for z in ex:
		if str(_door_def(str(z.get("door", ""))).get("type", "")) == "key":
			return z
	return ex[0] if not ex.is_empty() else {}

func _place_tutorial() -> void:
	if sim == null or sim.map.is_empty() or sim.players.is_empty():
		return
	var spawn: Vector3 = sim.players[local_pid]["pos"]
	var zone := _pick_extraction()
	route_door = str(zone.get("door", ""))
	route_name = str(zone.get("name", "Portão da Portaria"))
	extract_pos = Vector3(
		(float(zone.get("x0", spawn.x)) + float(zone.get("x1", spawn.x))) * 0.5,
		0.0,
		(float(zone.get("z0", spawn.z)) + float(zone.get("z1", spawn.z))) * 0.5)
	var door := _door_def(route_door)
	var dpos := Vector3(float(door.get("x", extract_pos.x)), 0.0, float(door.get("z", extract_pos.z)))
	var dir := dpos - spawn
	dir.y = 0.0
	var dist := dir.length()
	dir = dir / dist if dist > 0.01 else Vector3(1.0, 0.0, 0.0)
	move_marker = spawn + dir * minf(MOVE_DIST, maxf(2.5, dist * 0.6))
	key_pos = dpos - dir * KEY_DIST
	bottle_pos = key_pos + Vector3(-dir.z, 0.0, dir.x) * 1.6
	breaker_pos = BREAKER_FALLBACK
	var br = null
	if sim.map is Dictionary:
		br = sim.map.get("breaker", sim.map.get("power_panel", null))
	if br == null:
		br = sim.get("breaker")
	breaker_pos = _vec_xz_or(br, breaker_pos)

static func _vec_xz_or(v, fallback: Vector3) -> Vector3:
	if v is Vector3:
		return Vector3(v.x, 0.0, v.z)
	if v is Dictionary:
		if v.has("pos"):
			return _vec_xz_or(v["pos"], fallback)
		if v.has("x") or v.has("z"):
			return Vector3(float(v.get("x", fallback.x)), 0.0, float(v.get("z", fallback.z)))
	if v is Array:
		if v.size() >= 3:
			return Vector3(float(v[0]), 0.0, float(v[2]))
		if v.size() >= 2:
			return Vector3(float(v[0]), 0.0, float(v[1]))
	return fallback

func _setup_items() -> void:
	if sim == null:
		return
	# Só os itens do treino: a chave da portaria perto do portão e uma garrafa
	# para as dicas finais.
	sim.items.clear()
	sim.items.append({"id": "tut_key", "type": "key", "pos": key_pos, "available": true})
	sim.items.append({"id": "tut_bottle", "type": "bottle", "pos": bottle_pos, "available": true})

func is_tutorial() -> bool:
	return true

func is_online() -> bool:
	return false

func is_connected_ok() -> bool:
	return true

func status_text() -> String:
	return "TREINO · OFFLINE"

func step_offline(dt: float, inp: Dictionary) -> void:
	if off == null:
		return
	off.step_offline(dt, inp)
	_sync()

func poll(_dt: float) -> void:
	pass

func send_input(_inp: Dictionary, _dt: float) -> void:
	pass

func action(type: String, arg = null) -> void:
	if off == null:
		return
	off.action(type, arg)
	_sync()

func snapshot() -> Dictionary:
	if off == null:
		return {}
	return off.snapshot()

func set_paused(p: bool) -> void:
	paused = p
	if off != null:
		off.set_paused(p)

func restart(new_seed: int) -> void:
	seed_value = new_seed
	paused = false
	_start()

func can_restart() -> bool:
	return true

func is_host() -> bool:
	return true

func request_start() -> void:
	pass

func close() -> void:
	if off != null:
		off.close()
	off = null
	sim = null

# ---------------------------------------------------------------------------
# Objetivos
# ---------------------------------------------------------------------------

func _sync() -> void:
	if sim == null or sim.players.is_empty():
		return
	var p: Dictionary = sim.players[local_pid]
	var pos: Vector3 = p["pos"]
	match step:
		0:
			if Geom.dxz2(pos.x, pos.z, move_marker.x, move_marker.z) <= 1.15:
				step = 1
		1:
			if (p["inv"] as Array).has("key"):
				step += 1
		_:
			if has_breaker and step == 2:
				if _breaker_off():
					step = route_step
			elif step == route_step:
				if sim.route_claim_pid(route_door) == local_pid:
					step = extract_step
			elif step == extract_step:
				if p["mode"] == "escaped" or sim.finished:
					step = recap_step
					recap_pending = true

func objective_info() -> Dictionary:
	var title := ""
	var body := ""
	if step == 0:
		title = "Vá até o marcador"
		body = "Use W, A, S, D e o mouse. Siga o marcador no chão até a entrada da escola."
	elif step == 1:
		title = "Pegue a chave da portaria"
		body = "Aproxime-se da chave e pressione E para pegar."
	elif has_breaker and step == 2:
		title = "Desligue o quadro de energia"
		body = "O disjuntor fica no corredor. Chegue perto e segure E por 3,5 s: a luz apaga por ~40 s e o canal da rota roda em silêncio."
	elif step == route_step:
		title = "Segure E para destrancar o %s" % route_name
		if has_breaker:
			body = "Selecione a Chave do Portão com 1, fique junto ao portão e segure E até o anel completar (4,5 s). Com a energia ligada a trava resiste."
		else:
			body = "Selecione a Chave do Portão com 1, fique junto ao portão e segure E até o anel completar (1,8 s)."
	elif step == extract_step:
		title = "Segure a extração"
		body = "Fique na área marcada até o anel completar (6 s)."
	else:
		title = "Dicas opcionais"
		body = "C agachar · E esconder · clique com a garrafa para arremessar e atrair o vigia."
	return {"step": mini(step + 1, total_steps), "total": total_steps, "title": title, "body": body}

func marker_info() -> Dictionary:
	if sim == null:
		return {"valid": false, "pos": Vector3.ZERO, "radius": 0.0}
	if step == 0:
		return {"valid": true, "pos": move_marker, "radius": 1.0}
	if step == 1:
		for it in sim.items:
			if it["type"] == "key" and bool(it["available"]):
				return {"valid": true, "pos": it["pos"], "radius": 0.9}
		return {"valid": false, "pos": Vector3.ZERO, "radius": 0.0}
	if has_breaker and step == 2:
		return {"valid": true, "pos": breaker_pos, "radius": 1.4}
	if step == route_step or step == extract_step:
		return {"valid": true, "pos": extract_pos, "radius": 1.7}
	return {"valid": false, "pos": Vector3.ZERO, "radius": 0.0}

func recap() -> Array:
	return [
		"Ferramenta certa + blecaute + segure E na rota: o portão abre por %d s." % int(CFG.GATE_WINDOW),
		"C agachado faz quase nenhum barulho; E em armários e caixotes esconde você.",
		"Garrafa: clique para arremessar e atrair o vigia até o local.",
	]

## Volta a explorar depois do recap: o treino continua sem fim, com as dicas opcionais.
func continue_after_finish() -> bool:
	if sim == null or not recap_pending:
		return false
	recap_pending = false
	var p: Dictionary = sim.players[local_pid]
	p["mode"] = "free"
	p["escape_progress"] = 0.0
	p["escaped_at"] = -1.0
	p["in_move"] = Vector2.ZERO
	p["in_run"] = false
	p["in_crouch"] = false
	sim.finished = false
	sim.winner = -1
	sim.finish_reason = ""
	sim.time_left = 300.0
	step = recap_step
	return true
