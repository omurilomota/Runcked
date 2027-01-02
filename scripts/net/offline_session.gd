extends RefCounted
## Sessão offline: roda a MatchSim (autoritativa localmente) com 1 humano e 3 bots.
## Não depende de servidor nem de rede.
## 3º argumento opcional: map_id (String, vazio/desconhecido = mapa padrão) OU um
## dicionário de opções: {"solo": true} remove os bots; {"guard_off": true} deixa
## o vigia parado; {"match_time": <segundos>} define a duração da partida
## (ausente ou <= 0 usa CFG.MATCH_TIME); "map_id": "bairro" escolhe o mapa. Um
## dicionário sem "map_id" mantém o Bairro (compatibilidade com o Treino, que usa
## coordenadas do bairro).

const MatchSim = preload("res://scripts/core/match_sim.gd")
const MapRegistry = preload("res://scripts/core/map_registry.gd")

class _PassiveGuard:
	func guard_would_see(_sim, _pos: Vector3, _crouch: bool) -> bool:
		return false
	func step(_sim, _dt: float) -> void:
		pass

class _IdleBots:
	func step(_sim, _dt: float) -> void:
		pass
	func forget(_pid: int) -> void:
		pass

var sim = null
var local_pid := 0
var local_name := "Você"
var paused := false
var seed_value := 0
var options: Dictionary = {}
var map_id := MapRegistry.DEFAULT_MAP

func _init(seed_v: int, player_name: String, map_or_opts = "", extra_opts = null) -> void:
	local_name = player_name
	seed_value = seed_v
	var mid := ""
	if typeof(map_or_opts) == TYPE_DICTIONARY:
		options = (map_or_opts as Dictionary).duplicate()
		mid = str(options.get("map_id", "bairro"))
	else:
		mid = str(map_or_opts) if map_or_opts != null else ""
		options = (extra_opts as Dictionary).duplicate() if typeof(extra_opts) == TYPE_DICTIONARY else {}
	map_id = MapRegistry.resolve_id(mid)
	_start()

func _start() -> void:
	sim = MatchSim.new()
	sim.setup(seed_value, [local_name, "Bot 1", "Bot 2", "Bot 3"], [local_pid], map_id, float(options.get("match_time", 0.0)))
	if bool(options.get("solo", false)):
		if sim.players.size() > 1:
			sim.players.resize(1)
		sim.bot_ai = _IdleBots.new()
		sim._rebuild_blocking()
	if bool(options.get("guard_off", false)):
		sim.guard_ai = _PassiveGuard.new()

func is_online() -> bool:
	return false

func is_connected_ok() -> bool:
	return true

func status_text() -> String:
	return "OFFLINE · BOTS"

func step_offline(dt: float, inp: Dictionary) -> void:
	if paused or sim == null:
		return
	sim.set_input(local_pid, inp.get("move", Vector2.ZERO), bool(inp.get("run", false)), bool(inp.get("crouch", false)), bool(inp.get("interact", false)), bool(inp.get("jump", false)))
	sim.set_look(local_pid, float(inp.get("yaw", 0.0)))
	sim.step(dt)

func poll(_dt: float) -> void:
	pass

func send_input(_inp: Dictionary, _dt: float) -> void:
	pass

func action(type: String, arg = null) -> void:
	if paused or sim == null:
		return
	match type:
		"interact":
			sim.cmd_interact(local_pid)
		"use":
			var pitch := 0.0
			if arg is Dictionary:
				pitch = float(arg.get("pitch", 0.0))
			sim.cmd_use(local_pid, pitch)
		"select":
			sim.cmd_select(local_pid, int(arg))
		"cycle":
			sim.cmd_cycle(local_pid)
		"drop":
			sim.cmd_drop(local_pid)

func snapshot() -> Dictionary:
	if sim == null:
		return {}
	return sim.build_snapshot()

func set_paused(p: bool) -> void:
	paused = p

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
	sim = null
