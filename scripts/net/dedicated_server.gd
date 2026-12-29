extends Node
## Servidor dedicado (WebSocket + MatchSim autoritativa).
## Vive em /root/Net no processo servidor. Não usa renderização nem GPU.

const CFG = preload("res://scripts/autoload/game_config.gd")
const MapRegistry = preload("res://scripts/core/map_registry.gd")
const MatchSim = preload("res://scripts/core/match_sim.gd")

var sim = null
var peer: WebSocketMultiplayerPeer = null
var port := CFG.NET_DEFAULT_PORT
var bind_addr := "*"
var password_hash := ""
var map_id := MapRegistry.DEFAULT_MAP
var autostart := false
var autostart_delay := 8.0
var started := false
var phase := "lobby" # lobby, playing, ended

var slots: Array = []
var peer_to_pid: Dictionary = {}
var auth_attempts: Dictionary = {}
var pending_since: Dictionary = {}
var host_peer := 0
var seed_used := 0
var tick_accum := 0.0
var snap_accum := 0.0
var elapsed := 0.0
var finished_at := -1.0
var first_human_at := -1.0
var action_window := 0.0
var action_count := 0

func configure(cfg: Dictionary) -> void:
	port = int(cfg.get("port", CFG.NET_DEFAULT_PORT))
	bind_addr = str(cfg.get("bind", "*"))
	password_hash = str(cfg.get("password_hash", ""))
	autostart = bool(cfg.get("autostart", false))
	autostart_delay = float(cfg.get("autostart_delay", 8.0))
	var mid := str(cfg.get("map", ""))
	if mid == "":
		mid = _map_from_args()
	map_id = MapRegistry.resolve_id(mid)
	slots.clear()
	for i in CFG.PLAYER_COUNT:
		slots.append({"peer": 0, "name": ""})

## Lê --map=<id> (ou --map <id>) dos argumentos de linha de comando.
func _map_from_args() -> String:
	var args := OS.get_cmdline_user_args()
	for i in args.size():
		var a := str(args[i])
		if a.begins_with("--map="):
			return a.substr(6)
		if a == "--map" and i + 1 < args.size():
			return str(args[i + 1])
	return ""

func _ready() -> void:
	_start()

func _start() -> void:
	peer = WebSocketMultiplayerPeer.new()
	var err := peer.create_server(port, bind_addr)
	if err != OK:
		printerr("[FUGA] ERRO: não foi possível abrir a porta %d (código %d)." % [port, err])
		get_tree().quit(1)
		return
	multiplayer.multiplayer_peer = peer
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	started = true
	print("[FUGA] Servidor dedicado no ar. WebSocket em %s:%d | senha: %s | limite: %d jogadores" % [
		bind_addr, port, "definida" if password_hash != "" else "NENHUMA", CFG.NET_MAX_PLAYERS])
	if password_hash == "":
		print("[FUGA] AVISO: nenhuma senha configurada. Defina FUGA_PASSWORD ou FUGA_PASSWORD_FILE.")
	if autostart:
		print("[FUGA] Autostart ativo (delay %.0fs)." % autostart_delay)

func _process(delta: float) -> void:
	if not started:
		return
	elapsed += delta
	# Timeout para conexões que não autenticam.
	for id in pending_since.keys():
		if elapsed - float(pending_since[id]) > CFG.NET_AUTH_TIMEOUT:
			pending_since.erase(id)
			_drop_peer(id)

	if phase == "playing" and sim != null:
		var dt := 1.0 / CFG.NET_TICK_RATE
		tick_accum += minf(delta, 0.1)
		var iter := 0
		while tick_accum >= dt and iter < 5 and phase == "playing":
			sim.step(dt)
			tick_accum -= dt
			iter += 1
			if sim.finished:
				break
		snap_accum += delta
		if snap_accum >= 1.0 / CFG.NET_SNAPSHOT_RATE:
			snap_accum = 0.0
			_send_snapshot()
		if sim.finished:
			phase = "ended"
			finished_at = elapsed
			_send_snapshot()
			print("[FUGA] Partida terminada: vencedor=%d motivo=%s tempo=%.1fs escapados=%d" % [
				sim.winner, sim.finish_reason, sim.time, sim.count_escaped()])
		return

	if phase == "lobby" and autostart:
		var has_humans := not peer_to_pid.is_empty()
		if not has_humans and elapsed >= 5.0:
			_start_match()
		elif has_humans and first_human_at >= 0.0 and elapsed - first_human_at >= autostart_delay:
			_start_match()

func _send_snapshot() -> void:
	if sim == null:
		return
	var snap: Dictionary = sim.build_snapshot()
	for id in peer_to_pid.keys():
		rpc_id(id, "c_snapshot", snap)

func _lobby_info() -> Dictionary:
	var host_pid := -1
	var s: Array = []
	for i in slots.size():
		if int(slots[i]["peer"]) != 0 and int(slots[i]["peer"]) == host_peer:
			host_pid = i
		s.append({"name": slots[i]["name"], "human": int(slots[i]["peer"]) != 0})
	return {"phase": phase, "host_pid": host_pid, "slots": s, "max": CFG.NET_MAX_PLAYERS}

func _broadcast_lobby() -> void:
	var info := _lobby_info()
	for id in peer_to_pid.keys():
		rpc_id(id, "c_lobby", info)

func _on_peer_connected(id: int) -> void:
	pending_since[id] = elapsed
	auth_attempts[id] = 0
	print("[FUGA] Conexão recebida: peer %d" % id)

func _on_peer_disconnected(id: int) -> void:
	pending_since.erase(id)
	auth_attempts.erase(id)
	if not peer_to_pid.has(id):
		return
	var pid: int = int(peer_to_pid[id])
	var nm: String = str(slots[pid]["name"])
	peer_to_pid.erase(id)
	slots[pid]["peer"] = 0
	slots[pid]["name"] = ""
	if phase == "playing" and sim != null and not sim.finished:
		sim.convert_to_bot(pid)
		print("[FUGA] '%s' desconectou durante a partida; slot %d passou a ser bot." % [nm, pid])
	else:
		print("[FUGA] '%s' saiu (slot %d)." % [nm, pid])
		if pid >= 0 and sim != null and phase == "ended":
			pass
	if host_peer == id:
		host_peer = 0
		for i in slots.size():
			if int(slots[i]["peer"]) != 0:
				host_peer = int(slots[i]["peer"])
				break
		if host_peer != 0:
			print("[FUGA] Novo anfitrião: peer %d" % host_peer)
	_broadcast_lobby()

func _sanitize_name(raw) -> String:
	var s := str(raw)
	var out := ""
	var n: int = min(s.length(), 32)
	for i in n:
		var c := s.unicode_at(i)
		if c >= 32 and c != 127:
			out += s[i]
	out = out.strip_edges()
	if out.length() > 16:
		out = out.substr(0, 16)
	if out == "":
		out = "Fugitivo"
	return out

func _reject(id: int, reason: String) -> void:
	pending_since.erase(id)
	rpc_id(id, "c_auth_fail", reason)
	print("[FUGA] Conexão rejeitada (peer %d): %s" % [id, reason])
	get_tree().create_timer(0.35).timeout.connect(_drop_peer.bind(id))

func _drop_peer(id: int) -> void:
	if peer != null:
		peer.disconnect_peer(id, true)

func _start_match() -> void:
	seed_used = randi() % 2147483647
	var names: Array = []
	var humans: Array = []
	for i in slots.size():
		if int(slots[i]["peer"]) != 0:
			names.append(str(slots[i]["name"]))
			humans.append(i)
		else:
			names.append("Bot %d" % (i + 1))
	sim = MatchSim.new()
	sim.setup(seed_used, names, humans, map_id)
	phase = "playing"
	tick_accum = 0.0
	snap_accum = 0.0
	finished_at = -1.0
	action_window = elapsed
	action_count = 0
	_send_snapshot()
	print("[FUGA] Partida iniciada: seed=%d mapa=%s humanos=%s" % [seed_used, map_id, str(humans)])

# ---------------------------------------------------------------------------
# RPCs recebidos dos clientes
# ---------------------------------------------------------------------------

@rpc("any_peer", "call_remote", "reliable")
func s_auth(pw_hash, player_name) -> void:
	var id: int = multiplayer.get_remote_sender_id()
	if not started or not pending_since.has(id) or peer_to_pid.has(id):
		return
	auth_attempts[id] = int(auth_attempts.get(id, 0)) + 1
	if int(auth_attempts[id]) > CFG.NET_MAX_AUTH_ATTEMPTS:
		_reject(id, "Muitas tentativas. Tente novamente mais tarde.")
		return
	if phase == "playing":
		_reject(id, "Partida em andamento. Aguarde a próxima.")
		return
	if typeof(pw_hash) != TYPE_STRING or str(pw_hash) != password_hash:
		_reject(id, "Senha incorreta.")
		return
	var pid := -1
	for i in slots.size():
		if int(slots[i]["peer"]) == 0:
			pid = i
			break
	if pid == -1:
		_reject(id, "Sala cheia (%d jogadores)." % CFG.NET_MAX_PLAYERS)
		return
	var nm := _sanitize_name(player_name)
	slots[pid]["peer"] = id
	slots[pid]["name"] = nm
	peer_to_pid[id] = pid
	pending_since.erase(id)
	auth_attempts.erase(id)
	if host_peer == 0:
		host_peer = id
	if first_human_at < 0.0:
		first_human_at = elapsed
	rpc_id(id, "c_auth_ok", pid, seed_used)
	_broadcast_lobby()
	print("[FUGA] '%s' entrou no slot %d (peer %d)." % [nm, pid, id])

@rpc("any_peer", "call_remote", "reliable")
func s_start_match() -> void:
	var id: int = multiplayer.get_remote_sender_id()
	if not peer_to_pid.has(id):
		return
	if id != host_peer:
		rpc_id(id, "c_msg", "Apenas o anfitrião pode iniciar a partida.")
		return
	if phase == "lobby" or phase == "ended":
		_start_match()

@rpc("any_peer", "call_remote", "reliable")
func s_input(move, run, crouch, interact, yaw, jump = false) -> void:
	var id: int = multiplayer.get_remote_sender_id()
	if sim == null or sim.finished or not peer_to_pid.has(id):
		return
	if typeof(move) != TYPE_VECTOR2:
		return
	if typeof(run) != TYPE_BOOL or typeof(crouch) != TYPE_BOOL or typeof(interact) != TYPE_BOOL:
		return
	if typeof(yaw) != TYPE_FLOAT and typeof(yaw) != TYPE_INT:
		return
	var mv: Vector2 = move
	if is_nan(mv.x) or is_nan(mv.y) or absf(mv.x) > 1.5 or absf(mv.y) > 1.5:
		return
	var y: float = float(yaw)
	if is_nan(y) or is_inf(y):
		return
	var jmp: bool = bool(jump) if typeof(jump) == TYPE_BOOL else false
	var pid: int = int(peer_to_pid[id])
	sim.set_input(pid, mv, run, crouch, interact, jmp)
	sim.set_look(pid, y)

@rpc("any_peer", "call_remote", "reliable")
func s_action(type, a1, a2) -> void:
	var id: int = multiplayer.get_remote_sender_id()
	if sim == null or sim.finished or not peer_to_pid.has(id):
		return
	if typeof(type) != TYPE_STRING:
		return
	if elapsed - action_window >= 1.0:
		action_window = elapsed
		action_count = 0
	action_count += 1
	if action_count > 40:
		return
	var pid: int = int(peer_to_pid[id])
	match str(type):
		"interact":
			sim.cmd_interact(pid)
		"use":
			var pitch := 0.0
			if typeof(a1) == TYPE_FLOAT or typeof(a1) == TYPE_INT:
				pitch = float(a1)
			sim.cmd_use(pid, pitch)
		"select":
			if typeof(a1) == TYPE_INT or typeof(a1) == TYPE_FLOAT:
				sim.cmd_select(pid, int(a1))
		"cycle":
			sim.cmd_cycle(pid)
		"drop":
			sim.cmd_drop(pid)

# ---------------------------------------------------------------------------
# Stubs dos RPCs servidor -> cliente (o servidor é quem chama)
# ---------------------------------------------------------------------------

@rpc("authority", "call_remote", "reliable")
func c_auth_ok(_pid: int, _seed_value: int) -> void:
	pass

@rpc("authority", "call_remote", "reliable")
func c_auth_fail(_reason: String) -> void:
	pass

@rpc("authority", "call_remote", "reliable")
func c_snapshot(_snap: Dictionary) -> void:
	pass

@rpc("authority", "call_remote", "reliable")
func c_lobby(_info: Dictionary) -> void:
	pass

@rpc("authority", "call_remote", "reliable")
func c_msg(_text: String) -> void:
	pass
