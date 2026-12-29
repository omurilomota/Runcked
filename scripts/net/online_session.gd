extends RefCounted
## Sessão online: conecta ao servidor dedicado via WebSocket (nó /root/Net),
## envia intenções, recebe snapshots e faz predição local do próprio jogador
## + interpolação dos demais personagens.

const CFG = preload("res://scripts/autoload/game_config.gd")
const Geom = preload("res://scripts/core/geom.gd")
const MatchSim = preload("res://scripts/core/match_sim.gd")
const NetClientScript = preload("res://scripts/net/net_client.gd")

signal server_message(text: String)

var net: Node = null
var tree: SceneTree = null
var status := "connecting" # connecting, playing, error, disconnected
var error_text := ""
var local_pid := -1
var local_name := ""
var seed_value := 0

var last_snap: Dictionary = {}
var prev_snap: Dictionary = {}
var last_recv := 0.0
var prev_recv := 0.0
var pending_events: Array = []
var predicted_pos := Vector3.ZERO
var predicted_y := 0.0
var predicted_vy := 0.0
var predicted_grounded := true
var predicted_valid := false
var jump_down := false
var last_input: Dictionary = {"move": Vector2.ZERO, "run": false, "crouch": false, "interact": false, "jump": false, "yaw": 0.0}
var send_accum := 0.0
var shadow = null
var lobby_info: Dictionary = {}
var host_pid := -1

func _init(tree_ref: SceneTree, url: String, password: String, player_name: String) -> void:
	tree = tree_ref
	local_name = player_name.strip_edges()
	if local_name == "":
		local_name = "Fugitivo"
	# Simulação "sombra" usada apenas para prever colisão localmente.
	shadow = MatchSim.new()
	shadow.setup(1, ["", "", "", ""], [])
	net = NetClientScript.new()
	net.name = "Net"
	tree.root.add_child(net)
	net.auth_ok.connect(_on_auth_ok)
	net.auth_fail.connect(_on_auth_fail)
	net.snapshot_received.connect(_on_snapshot)
	net.lobby_received.connect(_on_lobby)
	net.connection_lost.connect(_on_lost)
	net.server_message.connect(_on_server_message)
	if not net.connect_to(url, password, local_name):
		status = "error"
		error_text = "Endereço inválido. Use algo como wss://seu-dominio.com ou localhost:9000."

func is_online() -> bool:
	return true

func is_connected_ok() -> bool:
	return status == "playing"

func status_text() -> String:
	if is_host():
		return "ONLINE · SALA PRIVADA · HOST"
	return "ONLINE · SALA PRIVADA"

# ---------------------------------------------------------------------------
# Callbacks do NetClient
# ---------------------------------------------------------------------------

func _on_auth_ok(pid: int, seed_val: int) -> void:
	local_pid = pid
	seed_value = seed_val
	predicted_valid = false
	predicted_y = 0.0
	predicted_vy = 0.0
	predicted_grounded = true
	jump_down = false
	status = "playing"

func _on_auth_fail(reason: String) -> void:
	if status == "playing":
		return
	status = "error"
	error_text = reason

func _on_lost(reason: String) -> void:
	status = "disconnected"
	error_text = reason

func _on_lobby(info: Dictionary) -> void:
	lobby_info = info
	host_pid = int(info.get("host_pid", -1))

func _on_server_message(text: String) -> void:
	server_message.emit(text)

func _on_snapshot(snap: Dictionary) -> void:
	if status != "playing":
		return
	prev_snap = last_snap
	prev_recv = last_recv
	last_snap = snap
	last_recv = Time.get_ticks_msec() / 1000.0
	for e in snap.get("events", []):
		pending_events.append(e)
	_sync_shadow(snap)
	# Reconciliação do jogador local com a posição autoritativa do servidor.
	for p in snap.get("players", []):
		if int(p["id"]) != local_pid:
			continue
		var sp := Vector3(float(p["x"]), 0.0, float(p["z"]))
		var sy := float(p.get("y", 0.0))
		var svy := float(p.get("vy", 0.0))
		var sair := bool(p.get("air", false))
		if not predicted_valid or p["mode"] != "free" or bool(p["hid"]) or bool(p["stun"]):
			predicted_pos = sp
			predicted_y = sy
			predicted_vy = svy
			predicted_grounded = not sair
			predicted_valid = true
		else:
			var diff := Geom.dxz(predicted_pos, sp)
			if diff > 1.6:
				predicted_pos = sp
			else:
				predicted_pos = predicted_pos.lerp(sp, 0.12)
			if (predicted_grounded and sair and predicted_vy <= 0.0) or absf(predicted_y - sy) > 0.6:
				predicted_y = sy
				predicted_vy = svy
				predicted_grounded = not sair
		break

func _sync_shadow(snap: Dictionary) -> void:
	var by_id: Dictionary = {}
	for d in snap.get("doors", []):
		by_id[d["id"]] = d
	for d in shadow.doors:
		if by_id.has(d["id"]):
			var sd: Dictionary = by_id[d["id"]]
			var sd_claim := int(sd.get("claim", -1))
			if d["open"] != bool(sd["open"]) or d["locked"] != bool(sd["locked"]) or int(d.get("claim_pid", -1)) != sd_claim:
				d["open"] = bool(sd["open"])
				d["locked"] = bool(sd["locked"])
				d["claim_pid"] = sd_claim
				var gl := float(sd.get("gate_left", 0.0))
				d["gate_until"] = shadow.time + gl if gl > 0.0 else 0.0
				d["gate_cd_until"] = shadow.time + float(sd.get("gate_cd", 0.0))
	shadow._rebuild_blocking()

func _get_player(snap: Dictionary, pid: int) -> Dictionary:
	for p in snap.get("players", []):
		if int(p["id"]) == pid:
			return p
	return {}

# ---------------------------------------------------------------------------
# Entrada / predição
# ---------------------------------------------------------------------------

func send_input(inp: Dictionary, dt: float) -> void:
	last_input = inp
	_predict(dt, inp)
	send_accum += dt
	if send_accum >= 0.05:
		send_accum = 0.0
		if net != null and status == "playing":
			net.send_input(inp.get("move", Vector2.ZERO), bool(inp.get("run", false)), bool(inp.get("crouch", false)), bool(inp.get("interact", false)), float(inp.get("yaw", 0.0)), bool(inp.get("jump", false)))

func _predict(dt: float, inp: Dictionary) -> void:
	var jump_in: bool = bool(inp.get("jump", false))
	var jump_pressed: bool = jump_in and not jump_down
	jump_down = jump_in
	if local_pid < 0 or last_snap.is_empty() or not predicted_valid:
		return
	var me: Dictionary = _get_player(last_snap, local_pid)
	if me.is_empty() or me["mode"] != "free" or bool(me["hid"]) or bool(me["stun"]):
		return
	var crouch: bool = bool(inp.get("crouch", false))
	if jump_pressed and predicted_grounded and not crouch:
		predicted_vy = CFG.JUMP_SPEED
		predicted_grounded = false
	if not predicted_grounded:
		predicted_vy -= CFG.JUMP_GRAVITY * dt
		predicted_y += predicted_vy * dt
		if predicted_y <= CFG.JUMP_GROUND_Y:
			predicted_y = CFG.JUMP_GROUND_Y
			predicted_vy = 0.0
			predicted_grounded = true
	var move: Vector2 = inp.get("move", Vector2.ZERO)
	if move.length() > 1.0:
		move = move.normalized()
	if move.length() <= 0.01:
		return
	var run: bool = bool(inp.get("run", false)) and not crouch and float(me.get("stam", 0.0)) > CFG.STAMINA_RUN_MIN
	var speed: float = CFG.CROUCH_SPEED if crouch else (CFG.RUN_SPEED if run else CFG.WALK_SPEED)
	if bool(me.get("slow", false)):
		speed *= CFG.DETAIN_SLOW_FACTOR
	var yaw: float = float(inp.get("yaw", 0.0))
	var fwd := Geom.dir_from_yaw(yaw)
	var right := Vector3(cos(yaw), 0.0, -sin(yaw))
	var dir: Vector3 = right * move.x + fwd * move.y
	if dir.length() > 1.0:
		dir = dir.normalized()
	predicted_pos = shadow.move_pos(predicted_pos, dir * speed * dt, CFG.PLAYER_RADIUS, local_pid)

func action(type: String, arg = null) -> void:
	if net == null or status != "playing":
		return
	match type:
		"interact":
			net.send_action("interact")
		"use":
			var pitch := 0.0
			if arg is Dictionary:
				pitch = float(arg.get("pitch", 0.0))
			net.send_action("use", pitch)
		"select":
			net.send_action("select", int(arg))
		"cycle":
			net.send_action("cycle")
		"drop":
			net.send_action("drop")

func poll(_dt: float) -> void:
	pass

func is_host() -> bool:
	return local_pid >= 0 and host_pid == local_pid

func can_restart() -> bool:
	return true

func request_start() -> void:
	if net != null:
		net.request_start()

func set_paused(_p: bool) -> void:
	pass

func restart(_new_seed: int) -> void:
	pass

func close() -> void:
	if net != null:
		net.shutdown()
		net.queue_free()
		net = null

# ---------------------------------------------------------------------------
# Snapshot interpolado para renderização
# ---------------------------------------------------------------------------

func snapshot() -> Dictionary:
	if last_snap.is_empty():
		return {}
	var out: Dictionary = last_snap.duplicate(true)
	out["events"] = pending_events.duplicate()
	pending_events.clear()
	if not prev_snap.is_empty():
		var interval := maxf(0.02, last_recv - prev_recv)
		var now := Time.get_ticks_msec() / 1000.0
		var alpha := clampf((now - last_recv) / interval, 0.0, 1.0)
		for p in out.get("players", []):
			var pp: Dictionary = _get_player(prev_snap, int(p["id"]))
			if pp.is_empty():
				continue
			if p["mode"] == "free" and pp["mode"] == "free" and bool(p["hid"]) == bool(pp["hid"]):
				p["x"] = lerpf(float(pp["x"]), float(p["x"]), alpha)
				p["z"] = lerpf(float(pp["z"]), float(p["z"]), alpha)
				p["yaw"] = lerp_angle(float(pp["yaw"]), float(p["yaw"]), alpha)
				p["y"] = lerpf(float(pp.get("y", 0.0)), float(p.get("y", 0.0)), alpha)
		if out.has("guard") and prev_snap.has("guard"):
			var g: Dictionary = out["guard"]
			var pg: Dictionary = prev_snap["guard"]
			g["x"] = lerpf(float(pg["x"]), float(g["x"]), alpha)
			g["z"] = lerpf(float(pg["z"]), float(g["z"]), alpha)
			g["yaw"] = lerp_angle(float(pg["yaw"]), float(g["yaw"]), alpha)
		var cb: Array = out.get("bottles", [])
		var pb: Array = prev_snap.get("bottles", [])
		if cb.size() == pb.size():
			for i in cb.size():
				cb[i]["x"] = lerpf(float(pb[i]["x"]), float(cb[i]["x"]), alpha)
				cb[i]["y"] = lerpf(float(pb[i]["y"]), float(cb[i]["y"]), alpha)
				cb[i]["z"] = lerpf(float(pb[i]["z"]), float(cb[i]["z"]), alpha)
	# Jogador local: mostra a posição prevista localmente.
	if local_pid >= 0:
		for p in out.get("players", []):
			if int(p["id"]) == local_pid:
				if p["mode"] == "free" and not bool(p["hid"]) and not bool(p["stun"]) and predicted_valid:
					p["x"] = predicted_pos.x
					p["z"] = predicted_pos.z
					p["y"] = predicted_y
					p["vy"] = predicted_vy
					p["air"] = not predicted_grounded
				else:
					predicted_pos = Vector3(float(p["x"]), 0.0, float(p["z"]))
					predicted_y = float(p.get("y", 0.0))
					predicted_vy = float(p.get("vy", 0.0))
					predicted_grounded = not bool(p.get("air", false))
					predicted_valid = true
				p["yaw"] = float(last_input.get("yaw", 0.0))
				break
	return out
