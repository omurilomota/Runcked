extends Node
## Nó de rede do cliente. Vive em /root/Net (mesmo caminho do servidor)
## para que os RPCs sejam resolvidos corretamente.

signal auth_ok(pid: int, seed_value: int)
signal auth_fail(reason: String)
signal snapshot_received(snap: Dictionary)
signal lobby_received(info: Dictionary)
signal server_message(text: String)
signal connection_lost(reason: String)

var peer: WebSocketMultiplayerPeer = null
var status := "idle"
var local_pid := -1
var timeout_left := 0.0

var _password_hash := ""
var _player_name := ""
var _connected_signals := false

func _ready() -> void:
	if not _connected_signals:
		multiplayer.connected_to_server.connect(_on_connected)
		multiplayer.connection_failed.connect(_on_connection_failed)
		multiplayer.server_disconnected.connect(_on_server_disconnected)
		_connected_signals = true
	set_process(true)

func connect_to(url: String, password: String, player_name: String) -> bool:
	_close_peer()
	_password_hash = password.sha256_text()
	_player_name = player_name.strip_edges().substr(0, 16)
	if _player_name == "":
		_player_name = "Fugitivo"
	peer = WebSocketMultiplayerPeer.new()
	var err := peer.create_client(url)
	if err != OK:
		status = "error"
		emit_signal("auth_fail", "Endereço inválido ou não foi possível iniciar a conexão.")
		return false
	multiplayer.multiplayer_peer = peer
	status = "connecting"
	timeout_left = 12.0
	return true

func _process(delta: float) -> void:
	if status == "connecting" or status == "authenticating":
		timeout_left -= delta
		if timeout_left <= 0.0:
			var was_auth := status == "authenticating"
			status = "error"
			_close_peer()
			emit_signal("auth_fail", "O servidor não respondeu à autenticação." if was_auth else "Tempo esgotado ao conectar ao servidor.")

func _on_connected() -> void:
	if status != "connecting":
		return
	status = "authenticating"
	timeout_left = 12.0
	rpc_id(1, "s_auth", _password_hash, _player_name)

func _on_connection_failed() -> void:
	if status == "connecting" or status == "authenticating":
		status = "error"
		_close_peer()
		emit_signal("auth_fail", "Não foi possível conectar. Verifique o endereço, a porta e se o servidor está no ar.")

func _on_server_disconnected() -> void:
	if status == "playing":
		status = "disconnected"
		emit_signal("connection_lost", "Conexão perdida com o servidor.")
	elif status == "connecting" or status == "authenticating":
		status = "error"
		_close_peer()
		emit_signal("auth_fail", "O servidor encerrou a conexão.")

func _close_peer() -> void:
	if peer != null:
		peer.close()
		peer = null
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()

func shutdown() -> void:
	_close_peer()
	status = "closed"

# ---------------------------------------------------------------------------
# RPCs recebidos do servidor (somente o servidor pode chamar)
# ---------------------------------------------------------------------------

@rpc("authority", "call_remote", "reliable")
func c_auth_ok(pid: int, seed_value: int) -> void:
	if status != "authenticating" and status != "connecting":
		return
	status = "playing"
	local_pid = pid
	emit_signal("auth_ok", pid, seed_value)

@rpc("authority", "call_remote", "reliable")
func c_auth_fail(reason: String) -> void:
	status = "error"
	emit_signal("auth_fail", reason)
	_close_peer()

@rpc("authority", "call_remote", "reliable")
func c_snapshot(snap: Dictionary) -> void:
	if status == "playing":
		emit_signal("snapshot_received", snap)

@rpc("authority", "call_remote", "reliable")
func c_lobby(info: Dictionary) -> void:
	if status == "playing":
		emit_signal("lobby_received", info)

@rpc("authority", "call_remote", "reliable")
func c_msg(text: String) -> void:
	emit_signal("server_message", text)

# ---------------------------------------------------------------------------
# RPCs enviados ao servidor (stubs locais; execução acontece no servidor)
# ---------------------------------------------------------------------------

@rpc("any_peer", "call_remote", "reliable")
func s_auth(_password_hash: String, _player_name: String) -> void:
	pass

@rpc("any_peer", "call_remote", "reliable")
func s_input(_move: Vector2, _run: bool, _crouch: bool, _interact: bool, _yaw: float, _jump: bool = false) -> void:
	pass

@rpc("any_peer", "call_remote", "reliable")
func s_action(_type: String, _a1, _a2) -> void:
	pass

@rpc("any_peer", "call_remote", "reliable")
func s_start_match() -> void:
	pass

# ---------------------------------------------------------------------------
# API local
# ---------------------------------------------------------------------------

func send_input(move: Vector2, run: bool, crouch: bool, interact: bool, yaw: float, jump: bool = false) -> void:
	if status != "playing" or peer == null:
		return
	rpc_id(1, "s_input", move, run, crouch, interact, yaw, jump)

func send_action(type: String, a1 = null, a2 = null) -> void:
	if status != "playing" or peer == null:
		return
	rpc_id(1, "s_action", type, a1, a2)

func request_start() -> void:
	if status != "playing" or peer == null:
		return
	rpc_id(1, "s_start_match")

func get_id() -> int:
	if peer == null:
		return 0
	if peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED and status == "playing":
		return multiplayer.get_unique_id()
	return 0
