extends RefCounted
## Sessão "Treino": partida offline com o MapDef/MatchSim reais, sem bots e com
## o vigia passivo. Conduz o jogador por 5 objetivos (4 obrigatórios + dicas
## opcionais): ir ao marcador, pegar a chave, reivindicar o Portão Principal,
## segurar a extração e, por fim, praticar as dicas opcionais no bairro.
## Expõe a mesma interface da OfflineSession para o GameView.

const CFG = preload("res://scripts/autoload/game_config.gd")
const Geom = preload("res://scripts/core/geom.gd")
const OfflineSession = preload("res://scripts/net/offline_session.gd")

const TOTAL_STEPS := 5
const MOVE_MARKER := Vector3(-29.0, 0.0, 0.6)
const KEY_POS := Vector3(-26.3, 0.0, 1.2)
const BOTTLE_POS := Vector3(-24.6, 0.0, -2.2)
const ROUTE_DOOR := "portao_principal"
const ROUTE_MARKER := Vector3(-30.4, 0.0, 0.0)

var off = null
var sim = null
var local_pid := 0
var local_name := "Você"
var paused := false
var seed_value := 0
var step := 0 # objetivo atual (0..4)
var recap_pending := false

func _init(seed_v: int, player_name: String) -> void:
	local_name = player_name
	seed_value = seed_v
	_start()

func _start() -> void:
	off = OfflineSession.new(seed_value, local_name, {"solo": true, "guard_off": true})
	sim = off.sim
	step = 0
	recap_pending = false
	_setup_items()
	_sync()

func _setup_items() -> void:
	if sim == null:
		return
	# Só os itens do treino: a chave perto do início e uma garrafa para as dicas finais.
	sim.items.clear()
	sim.items.append({"id": "tut_key", "type": "key", "pos": KEY_POS, "available": true})
	sim.items.append({"id": "tut_bottle", "type": "bottle", "pos": BOTTLE_POS, "available": true})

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
			if Geom.dxz2(pos.x, pos.z, MOVE_MARKER.x, MOVE_MARKER.z) <= 1.15:
				step = 1
		1:
			if (p["inv"] as Array).has("key"):
				step = 2
		2:
			if sim.route_claim_pid(ROUTE_DOOR) == local_pid:
				step = 3
		3:
			if p["mode"] == "escaped" or sim.finished:
				step = 4
				recap_pending = true

func objective_info() -> Dictionary:
	var title := ""
	var body := ""
	match step:
		0:
			title = "Vá até o marcador"
			body = "Use W, A, S, D e o mouse. Siga o marcador no chão."
		1:
			title = "Pegue a chave"
			body = "Aproxime-se da chave e pressione E para pegar."
		2:
			title = "Reivindique o Portão Principal"
			body = "Selecione a chave com 1 (ou 2/3) e clique no portão para reivindicar a rota."
		3:
			title = "Segure a extração"
			body = "Fique na área marcada até o anel completar (4 s)."
		_:
			title = "Dicas opcionais"
			body = "C agachar · E esconder · clique com a garrafa para arremessar e atrair o vigia."
	return {"step": mini(step + 1, TOTAL_STEPS), "total": TOTAL_STEPS, "title": title, "body": body}

func marker_info() -> Dictionary:
	if sim == null:
		return {"valid": false, "pos": Vector3.ZERO, "radius": 0.0}
	match step:
		0:
			return {"valid": true, "pos": MOVE_MARKER, "radius": 1.0}
		1:
			for it in sim.items:
				if it["type"] == "key" and bool(it["available"]):
					return {"valid": true, "pos": it["pos"], "radius": 0.9}
			return {"valid": false, "pos": Vector3.ZERO, "radius": 0.0}
		2, 3:
			return {"valid": true, "pos": ROUTE_MARKER, "radius": 1.7}
	return {"valid": false, "pos": Vector3.ZERO, "radius": 0.0}

func recap() -> Array:
	return [
		"Ferramenta → rota sua: o portão reivindicado abre por 25 s.",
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
	step = 4
	return true
