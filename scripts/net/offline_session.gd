extends RefCounted
## Sessão offline: roda a MatchSim (autoritativa localmente) com 1 humano e 3 bots.
## Não depende de servidor nem de rede.

const MatchSim = preload("res://scripts/core/match_sim.gd")

var sim = null
var local_pid := 0
var local_name := "Você"
var paused := false
var seed_value := 0

func _init(seed_v: int, player_name: String) -> void:
	local_name = player_name
	seed_value = seed_v
	_start()

func _start() -> void:
	sim = MatchSim.new()
	sim.setup(seed_value, [local_name, "Bot 1", "Bot 2", "Bot 3"], [local_pid])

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
