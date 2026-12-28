extends SceneTree
## Sonda de cliente para o teste de rede headless (tests/net_autotest.gd).
## Uso: godot --headless --path . --script res://tests/net_probe.gd -- <porta> <senha> <nome> <host|guest> <arquivo_saida>

var _out_path := ""
var _result := {"ok": false, "steps": [], "error": ""}

func _init() -> void:
	call_deferred("_run")

func _write_result() -> void:
	if _out_path == "":
		return
	var f := FileAccess.open(_out_path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(_result))
		f.close()

func _fail(msg: String) -> void:
	_result["error"] = msg
	_write_result()
	quit(1)

func _step(step_name: String) -> void:
	_result["steps"].append(step_name)

func _wait(cond: Callable, timeout: float) -> bool:
	var t := 0.0
	while t < timeout:
		if cond.call():
			return true
		await create_timer(0.05).timeout
		t += 0.05
	return cond.call()

func _human_count(info: Dictionary) -> int:
	var n := 0
	for sl in info.get("slots", []):
		if bool(sl.get("human", false)):
			n += 1
	return n

func _player(snap: Dictionary, pid: int) -> Dictionary:
	for p in snap.get("players", []):
		if int(p["id"]) == pid:
			return p
	return {}

func _slot_is_bot(snap: Dictionary, pid: int) -> bool:
	var p := _player(snap, pid)
	return not p.is_empty() and bool(p.get("bot", false))

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 5:
		_fail("argumentos insuficientes")
		return
	var port := str(args[0])
	var password := str(args[1])
	var pname := str(args[2])
	var role := str(args[3])
	_out_path = str(args[4])
	var OnlineSession = load("res://scripts/net/online_session.gd")
	var s = OnlineSession.new(self, "ws://127.0.0.1:%s" % port, password, pname)
	if not await _wait(func(): return s.is_connected_ok() or s.status == "error" or s.status == "disconnected", 10.0):
		_fail("timeout na autenticação (status=%s)" % s.status)
		return
	if not s.is_connected_ok():
		_fail("autenticação falhou: %s (%s)" % [s.error_text, s.status])
		return
	_step("auth")
	if not await _wait(func(): return not s.lobby_info.is_empty(), 5.0):
		_fail("timeout aguardando lobby")
		return
	_step("lobby")
	_result["is_host"] = s.is_host()
	_result["local_pid"] = s.local_pid
	if role == "host":
		if not s.is_host():
			_fail("host não foi reconhecido como anfitrião")
			return
		if not await _wait(func(): return _human_count(s.lobby_info) >= 2, 8.0):
			_fail("convidado não apareceu no lobby: %s" % str(s.lobby_info))
			return
		_step("lobby_2_humans")
		_result["lobby_full"] = s.lobby_info
		s.request_start()
		if not await _wait(func(): return not s.last_snap.is_empty(), 8.0):
			_fail("partida não iniciou (sem snapshot)")
			return
		_step("match_started")
		var snap: Dictionary = s.last_snap
		var ps: Array = snap.get("players", [])
		_result["players"] = ps.size()
		if ps.size() != 4:
			_fail("esperava 4 jogadores no snapshot, veio %d" % ps.size())
			return
		var me0 := _player(snap, int(s.local_pid))
		if me0.is_empty():
			_fail("jogador local ausente no snapshot")
			return
		var x0 := float(me0["x"])
		var z0 := float(me0["z"])
		var t := 0.0
		while t < 0.8:
			s.send_input({"move": Vector2(0.0, 1.0), "run": false, "crouch": false, "interact": false, "yaw": 0.0}, 0.05)
			await create_timer(0.05).timeout
			t += 0.05
		await create_timer(0.3).timeout
		var me1 := _player(s.last_snap, int(s.local_pid))
		var moved := Vector2(float(me1["x"]) - x0, float(me1["z"]) - z0).length()
		_result["moved"] = moved
		if moved < 0.5:
			_fail("jogador não se moveu no servidor (delta=%.2f)" % moved)
			return
		_step("input_moved")
		# Pulo: envia jump=true pelo RPC e confere y/air no snapshot do servidor.
		for i in 5:
			s.send_input({"move": Vector2.ZERO, "run": false, "crouch": false, "interact": false, "jump": false, "yaw": 0.0}, 0.05)
			await create_timer(0.05).timeout
		var jumped := false
		var jt := 0.0
		while jt < 2.0:
			s.send_input({"move": Vector2.ZERO, "run": false, "crouch": false, "interact": false, "jump": true, "yaw": 0.0}, 0.05)
			await create_timer(0.05).timeout
			jt += 0.05
			var jp := _player(s.last_snap, int(s.local_pid))
			if not jp.is_empty() and (bool(jp.get("air", false)) or float(jp.get("y", 0.0)) > 0.1):
				jumped = true
				_result["jump_height"] = float(jp.get("y", 0.0))
				break
		if not jumped:
			_fail("pulo não chegou ao servidor (y/air ausentes no snapshot)")
			return
		_step("jump")
		if not await _wait(func(): return _slot_is_bot(s.last_snap, 1), 8.0):
			_fail("slot do convidado não virou bot após desconexão")
			return
		_step("disconnect_to_bot")
		_result["ok"] = true
		_write_result()
		s.close()
		await create_timer(0.2).timeout
		quit(0)
	else:
		if s.is_host():
			_fail("convidado não deveria ser anfitrião")
			return
		if not await _wait(func(): return not s.last_snap.is_empty(), 10.0):
			_fail("convidado não recebeu snapshot")
			return
		_step("match_started")
		var host_pid := int(s.lobby_info.get("host_pid", 0))
		var h0 := _player(s.last_snap, host_pid)
		var hx0 := float(h0.get("x", 0.0))
		var hz0 := float(h0.get("z", 0.0))
		var moved := false
		var t2 := 0.0
		while t2 < 4.0:
			var hp := _player(s.last_snap, host_pid)
			if not hp.is_empty():
				var d := Vector2(float(hp["x"]) - hx0, float(hp["z"]) - hz0).length()
				if d > 0.5:
					moved = true
					break
			await create_timer(0.05).timeout
			t2 += 0.05
		if not moved:
			_fail("convidado não viu o host se mover")
			return
		_step("saw_host_move")
		_result["ok"] = true
		_write_result()
		s.close()
		await create_timer(0.2).timeout
		quit(0)
