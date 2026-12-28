extends Node3D
## Cena de jogo: constrói o mundo visual a partir do MapDef, cuida da câmera
## em primeira pessoa, do input, dos efeitos/sons e do HUD. Funciona com a
## OfflineSession (simulação local) e com a OnlineSession (servidor dedicado).

signal exit_to_menu

const CFG = preload("res://scripts/autoload/game_config.gd")
const MapDef = preload("res://scripts/core/map_def.gd")
const Geom = preload("res://scripts/core/geom.gd")
const WorldBuilder = preload("res://scripts/world/world_builder.gd")
const SfxPlayer = preload("res://scripts/world/sfx_player.gd")
const GameHud = preload("res://scripts/ui/hud.gd")
const Ui = preload("res://scripts/ui/ui_theme.gd")

var session = null
var is_online := false
var local_name := "Você"
var local_pid := 0

var map_data: Dictionary
var door_defs: Dictionary = {}
var hideout_defs: Dictionary = {}
var world: Dictionary
var sfx
var hud
var camera: Camera3D

var state := "playing" # playing, paused, finished, error
var snap: Dictionary = {}
var yaw := 0.0
var pitch := 0.0
var connect_ready := false
var _had_capture := false
var _error_shown := false
var _time := 0.0
var _sim_accum := 0.0
var _last_free_pos := Vector3.ZERO
var _last_free_valid := false
var _enter_cooldown := 0.0
var _lobby_shown := false
var _lobby_sig := ""

# Nós visuais
var player_nodes: Array = []
var player_labels: Array = []
var player_mats: Array = []
var guard_node: Node3D
var guard_light: SpotLight3D
var guard_base_mat: StandardMaterial3D
var guard_stun_mat: StandardMaterial3D
var item_nodes: Dictionary = {}
var item_mats: Dictionary = {}
var bottle_nodes: Array = []

func _ready() -> void:
	map_data = MapDef.build()
	for d in map_data["doors"]:
		door_defs[d["id"]] = d
	for h in map_data["hideouts"]:
		hideout_defs[h["id"]] = h
	world = WorldBuilder.build(map_data)
	add_child(world["root"])
	_build_actors()
	_build_camera()
	sfx = SfxPlayer.new()
	sfx.name = "Sfx"
	add_child(sfx)
	hud = GameHud.new()
	hud.name = "HUD"
	add_child(hud)
	hud.resume_requested.connect(_on_resume)
	hud.exit_requested.connect(_on_exit)
	hud.restart_requested.connect(_on_restart)
	hud.start_requested.connect(_on_lobby_start)

	if session == null:
		return
	if is_online:
		hud.show_connection("Conectando ao servidor...")
		hud.hide_result()
		if session.has_signal("server_message"):
			session.server_message.connect(_on_server_message)
	else:
		connect_ready = true
		local_pid = int(session.local_pid)
		var sp: Dictionary = session.sim.players[local_pid]
		yaw = float(sp["yaw"])
		_last_free_pos = sp["pos"]
		_last_free_valid = true
		snap = session.snapshot()
		_capture_mouse(true)

# ---------------------------------------------------------------------------
# Construção visual
# ---------------------------------------------------------------------------

func _build_camera() -> void:
	camera = Camera3D.new()
	camera.name = "Camera"
	camera.fov = 76.0
	camera.near = 0.05
	camera.far = 150.0
	camera.current = true
	add_child(camera)

func _build_actors() -> void:
	var root: Node3D = world["root"]
	for i in CFG.PLAYER_COUNT:
		var node := Node3D.new()
		node.name = "Player_%d" % i
		node.visible = false
		var mat := StandardMaterial3D.new()
		mat.albedo_color = CFG.TEAM_COLORS[0 if i < 2 else 1]
		mat.roughness = 0.55
		var mi := MeshInstance3D.new()
		var caps := CapsuleMesh.new()
		caps.radius = 0.34
		caps.height = 1.72
		mi.mesh = caps
		mi.material_override = mat
		mi.position.y = 0.86
		node.add_child(mi)
		var nose := MeshInstance3D.new()
		var nb := BoxMesh.new()
		nb.size = Vector3(0.16, 0.12, 0.24)
		nose.mesh = nb
		nose.material_override = mat
		nose.position = Vector3(0.0, 1.42, -0.38)
		node.add_child(nose)
		var lbl := Label3D.new()
		lbl.text = ""
		lbl.font_size = 40
		lbl.pixel_size = 0.008
		lbl.position = Vector3(0.0, 2.15, 0.0)
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.outline_size = 8
		lbl.outline_modulate = Color(0.0, 0.0, 0.0, 0.85)
		lbl.modulate = CFG.TEAM_COLORS[0 if i < 2 else 1]
		lbl.no_depth_test = false
		node.add_child(lbl)
		root.add_child(node)
		player_nodes.append(node)
		player_labels.append(lbl)
		player_mats.append(mat)

	# Vigia
	guard_node = Node3D.new()
	guard_node.name = "Guard"
	guard_base_mat = StandardMaterial3D.new()
	guard_base_mat.albedo_color = Color(0.10, 0.10, 0.14)
	guard_base_mat.roughness = 0.45
	guard_stun_mat = StandardMaterial3D.new()
	guard_stun_mat.albedo_color = Color(0.42, 0.62, 0.98)
	guard_stun_mat.emission_enabled = true
	guard_stun_mat.emission = Color(0.3, 0.5, 0.9)
	guard_stun_mat.emission_energy_multiplier = 0.6
	var gmi := MeshInstance3D.new()
	var gcaps := CapsuleMesh.new()
	gcaps.radius = 0.46
	gcaps.height = 2.1
	gmi.mesh = gcaps
	gmi.material_override = guard_base_mat
	gmi.position.y = 1.05
	guard_node.add_child(gmi)
	var hat := MeshInstance3D.new()
	var hb := BoxMesh.new()
	hb.size = Vector3(0.72, 0.09, 0.72)
	hat.mesh = hb
	hat.material_override = guard_base_mat
	hat.position.y = 2.12
	guard_node.add_child(hat)
	var gl := Label3D.new()
	gl.text = "VIGIA"
	gl.font_size = 44
	gl.pixel_size = 0.009
	gl.position = Vector3(0.0, 2.6, 0.0)
	gl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	gl.outline_size = 8
	gl.outline_modulate = Color(0.0, 0.0, 0.0, 0.85)
	gl.modulate = Color(1.0, 0.38, 0.32)
	guard_node.add_child(gl)
	guard_light = SpotLight3D.new()
	guard_light.position = Vector3(0.0, 1.55, -0.45)
	guard_light.light_color = Color(0.82, 0.9, 1.0)
	guard_light.light_energy = 2.6
	guard_light.spot_range = 15.0
	guard_light.spot_angle = 30.0
	guard_light.spot_angle_attenuation = 0.8
	guard_light.shadow_enabled = false
	guard_node.add_child(guard_light)
	root.add_child(guard_node)

	# Materiais de itens
	var m_crow := StandardMaterial3D.new()
	m_crow.albedo_color = Color(0.95, 0.35, 0.28)
	m_crow.emission_enabled = true
	m_crow.emission = Color(0.9, 0.3, 0.2)
	m_crow.emission_energy_multiplier = 0.9
	var m_bot := StandardMaterial3D.new()
	m_bot.albedo_color = Color(0.35, 0.9, 0.5)
	m_bot.emission_enabled = true
	m_bot.emission = Color(0.25, 0.8, 0.4)
	m_bot.emission_energy_multiplier = 0.7
	var m_key := StandardMaterial3D.new()
	m_key.albedo_color = Color(1.0, 0.82, 0.28)
	m_key.emission_enabled = true
	m_key.emission = Color(1.0, 0.75, 0.2)
	m_key.emission_energy_multiplier = 1.0
	item_mats = {"crowbar": m_crow, "bottle": m_bot, "key": m_key}

	# Pool de garrafas em voo
	for i in 8:
		var b := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.05
		cm.bottom_radius = 0.09
		cm.height = 0.36
		cm.radial_segments = 8
		b.mesh = cm
		b.material_override = m_bot
		b.visible = false
		root.add_child(b)
		bottle_nodes.append(b)

func _make_item_node(type: String) -> Node3D:
	var node := Node3D.new()
	var mat: Material = item_mats.get(type, item_mats["bottle"])
	if type == "crowbar":
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.7, 0.07, 0.12)
		mi.mesh = bm
		mi.material_override = mat
		mi.rotation.z = 0.25
		node.add_child(mi)
		var hook := MeshInstance3D.new()
		var hb := BoxMesh.new()
		hb.size = Vector3(0.08, 0.07, 0.28)
		hook.mesh = hb
		hook.material_override = mat
		hook.position = Vector3(0.33, 0.09, 0.0)
		hook.rotation.z = 0.25
		node.add_child(hook)
	elif type == "key":
		var mi2 := MeshInstance3D.new()
		var bm2 := BoxMesh.new()
		bm2.size = Vector3(0.26, 0.06, 0.1)
		mi2.mesh = bm2
		mi2.material_override = mat
		node.add_child(mi2)
		var tooth := MeshInstance3D.new()
		var tb := BoxMesh.new()
		tb.size = Vector3(0.06, 0.06, 0.2)
		tooth.mesh = tb
		tooth.material_override = mat
		tooth.position = Vector3(0.11, 0.0, 0.1)
		node.add_child(tooth)
		var ring := MeshInstance3D.new()
		var rb := BoxMesh.new()
		rb.size = Vector3(0.12, 0.06, 0.12)
		ring.mesh = rb
		ring.material_override = mat
		ring.position = Vector3(-0.13, 0.0, 0.0)
		node.add_child(ring)
	else:
		var mi3 := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.05
		cm.bottom_radius = 0.09
		cm.height = 0.36
		cm.radial_segments = 8
		mi3.mesh = cm
		mi3.material_override = mat
		node.add_child(mi3)
	return node

# ---------------------------------------------------------------------------
# Loop
# ---------------------------------------------------------------------------

func _process(delta: float) -> void:
	_time += delta
	if session == null:
		return
	if is_online:
		_process_online(delta)
	else:
		_process_offline(delta)
	# Menu de pausa automático quando o navegador solta o mouse (Esc).
	if state == "playing" and connect_ready and _had_capture and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and not _is_spectator() and _enter_cooldown <= 0.0:
		_open_pause()
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_had_capture = true
	_enter_cooldown = maxf(0.0, _enter_cooldown - delta)

func _process_offline(delta: float) -> void:
	if state == "error":
		return
	var inp := _read_input()
	if state == "playing":
		_sim_accum += minf(delta, 0.1)
		var step_dt := 1.0 / 60.0
		var iter := 0
		while _sim_accum >= step_dt and iter < 4:
			session.step_offline(step_dt, inp)
			_sim_accum -= step_dt
			iter += 1
		if _sim_accum > step_dt:
			_sim_accum = 0.0
	else:
		_sim_accum = 0.0
	snap = session.snapshot()
	if snap.is_empty():
		return
	_after_snapshot(delta)

func _process_online(delta: float) -> void:
	session.poll(delta)
	if session.status == "error" or session.status == "disconnected":
		if not _error_shown:
			_error_shown = true
			state = "error"
			_lobby_shown = false
			hud.hide_lobby()
			_release_mouse()
			hud.show_connection(str(session.error_text) + "\n\nVocê pode tentar novamente pela tela \"Jogar com amigos\".", "Voltar ao menu")
		return
	if session.status == "connecting":
		if not connect_ready:
			hud.show_connection("Conectando ao servidor...\nAguarde enquanto a sala é autenticada.")
		return
	if session.status == "playing":
		if session.last_snap.is_empty():
			if session.lobby_info.is_empty():
				if not connect_ready:
					hud.show_connection("Entrando na sala...\nAguardando informações do anfitrião.")
				return
			_show_lobby()
			return
		if _lobby_shown:
			_lobby_shown = false
			hud.hide_lobby()
		if not connect_ready:
			connect_ready = true
			local_pid = int(session.local_pid)
			hud.hide_connection()
			_enter_cooldown = 0.4
			_capture_mouse(true)
		if state == "playing":
			var inp := _read_input()
			session.send_input(inp, delta)
		elif state == "finished":
			# O servidor pode ter iniciado uma nova partida (o host pediu).
			session.send_input(_idle_input(), delta)
		snap = session.snapshot()
		if snap.is_empty():
			return
		_after_snapshot(delta)

func _show_lobby() -> void:
	var info: Dictionary = session.lobby_info
	var is_host: bool = session.is_host()
	var sig := "%s|%s|%s" % [str(info), str(is_host), str(session.local_pid)]
	if _lobby_shown and sig == _lobby_sig:
		return
	_lobby_shown = true
	_lobby_sig = sig
	connect_ready = false
	_release_mouse()
	hud.hide_connection()
	hud.show_lobby(info, is_host, int(session.local_pid))

func _on_lobby_start() -> void:
	if session == null or not is_online:
		return
	session.request_start()

func _on_server_message(text: String) -> void:
	if hud != null:
		hud.add_toast(text, Ui.COL_ACCENT)

func _idle_input() -> Dictionary:
	return {"move": Vector2.ZERO, "run": false, "crouch": false, "interact": false, "yaw": yaw}

func _read_input() -> Dictionary:
	var dir := Vector2.ZERO
	var active := state == "playing" and connect_ready
	if active:
		if Input.is_physical_key_pressed(KEY_W):
			dir.y += 1.0
		if Input.is_physical_key_pressed(KEY_S):
			dir.y -= 1.0
		if Input.is_physical_key_pressed(KEY_D):
			dir.x += 1.0
		if Input.is_physical_key_pressed(KEY_A):
			dir.x -= 1.0
	var run := active and Input.is_physical_key_pressed(KEY_SHIFT)
	var crouch := active and Input.is_physical_key_pressed(KEY_C)
	var interact := active and Input.is_physical_key_pressed(KEY_E)
	return {"move": dir, "run": run, "crouch": crouch, "interact": interact, "yaw": yaw}

func _after_snapshot(delta: float) -> void:
	var me := _local_player()
	if me.is_empty():
		return
	if state == "finished" and not bool(snap.get("finished", false)):
		# Nova partida iniciada pelo servidor.
		state = "playing"
		hud.hide_result()
		_enter_cooldown = 0.4
		_capture_mouse(true)
	if me["mode"] == "free" and not bool(me["hid"]):
		_last_free_pos = Vector3(float(me["x"]), 0.0, float(me["z"]))
		_last_free_valid = true
	_process_events(snap.get("events", []))
	_update_visuals(delta)
	_update_camera(delta)
	hud.update_view(_hud_info(me))
	if bool(snap.get("finished", false)) and state != "finished":
		_show_result()

# ---------------------------------------------------------------------------
# Input
# ---------------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if state == "error":
		return
	if event is InputEventMouseMotion:
		if state == "playing" and connect_ready and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not _is_spectator():
			var sens: float = Settings.mouse_sensitivity
			yaw = wrapf(yaw - event.relative.x * sens, -PI, PI)
			pitch = clampf(pitch - event.relative.y * sens, -1.25, 1.25)
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_ESCAPE:
			if state == "playing":
				_open_pause()
			elif state == "paused":
				_on_resume()
			get_viewport().set_input_as_handled()
			return
		if state != "playing" or not connect_ready:
			return
		match event.physical_keycode:
			KEY_E:
				_do_action("interact")
			KEY_Q:
				_do_action("cycle")
			KEY_1:
				_do_action("select", 0)
			KEY_2:
				_do_action("select", 1)
			KEY_3:
				_do_action("select", 2)
			KEY_G:
				_do_action("drop")
		return
	if event is InputEventMouseButton and event.pressed:
		if state == "playing" and connect_ready:
			if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and not _is_spectator():
				# No navegador, um clique na tela recaptura o mouse.
				_capture_mouse(true)
				get_viewport().set_input_as_handled()
				return
			if event.button_index == MOUSE_BUTTON_LEFT:
				_do_action("use", {"pitch": pitch})
			elif event.button_index == MOUSE_BUTTON_WHEEL_UP or event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				_do_action("cycle")

func _do_action(type: String, arg = null) -> void:
	if session == null:
		return
	if state != "playing" or not connect_ready:
		return
	session.action(type, arg)

func _open_pause() -> void:
	if state != "playing" or not connect_ready:
		return
	state = "paused"
	_release_mouse()
	session.set_paused(true)
	hud.show_pause(true, is_online)
	hud.update_view(_hud_info(_local_player()))

func _on_resume() -> void:
	if state != "paused":
		return
	state = "playing"
	hud.show_pause(false, is_online)
	session.set_paused(false)
	_enter_cooldown = 0.35
	_capture_mouse(true)

func _on_exit() -> void:
	if session != null:
		if is_online:
			session.close()
		else:
			session.set_paused(true)
	_release_mouse()
	exit_to_menu.emit()

func _on_restart() -> void:
	if is_online:
		session.request_start()
		hud.show_result({"title": "Aguardando...", "color": Ui.COL_ACCENT, "subtitle": "Pedido de nova partida enviado ao servidor.", "score": "", "can_restart": false, "menu_text": "Menu principal"})
		return
	# Offline
	state = "playing"
	hud.hide_result()
	_session_restart()
	snap = {}
	_sim_accum = 0.0
	_last_free_valid = false
	_enter_cooldown = 0.4
	var sp: Dictionary = session.sim.players[local_pid]
	yaw = float(sp["yaw"])
	pitch = 0.0
	_sim_accum = 0.0
	_capture_mouse(true)

func _session_restart() -> void:
	var new_seed := (int(Time.get_ticks_usec()) % 1000000) + 1
	session.restart(new_seed)

func _capture_mouse(on: bool) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if on:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	else:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _release_mouse() -> void:
	_had_capture = false
	_capture_mouse(false)

# ---------------------------------------------------------------------------
# Eventos e sons
# ---------------------------------------------------------------------------

func _player_by_pid(pid: int) -> Dictionary:
	for p in snap.get("players", []):
		if int(p["id"]) == pid:
			return p
	return {}

func _player_name(pid: int) -> String:
	var p := _player_by_pid(pid)
	if p.is_empty():
		return "Jogador"
	return str(p["name"])

func _process_events(events: Array) -> void:
	for e in events:
		var t: String = str(e.get("type", ""))
		match t:
			"noise":
				var kind: String = str(e.get("kind", ""))
				var pos := Vector3(float(e["pos"][0]), 0.0, float(e["pos"][1]))
				var src = e.get("source", -1)
				if kind == "step":
					if int(src) == local_pid:
						sfx.play_ui("step", -15.0, 1.0 + 0.1 * sin(_time * 9.0))
					else:
						sfx.play_at("step", pos, -11.0, 1.0)
				elif kind == "guard_step":
					sfx.play_at("step", pos, -1.0, 0.72)
				elif kind == "swing":
					sfx.play_at("throw_fly", pos, -4.0, 1.2)
			"door":
				sfx.play_at("door", Vector3(float(e["pos"][0]), 0.0, float(e["pos"][1])), -3.0)
			"door_force":
				sfx.play_at("door_force", Vector3(float(e["pos"][0]), 0.0, float(e["pos"][1])), 0.0)
			"alarm":
				sfx.play_at("alarm", Vector3(float(e["pos"][0]), 0.0, float(e["pos"][1])), 4.0)
				hud.show_alert("ALARME! O Portão Principal foi destrancado.", Ui.COL_DANGER, 3.5)
				hud.flash(Color(1.0, 0.5, 0.2), 0.22)
			"bottle_break":
				sfx.play_at("bottle_break", Vector3(float(e["pos"][0]), 0.0, float(e["pos"][1])), 0.0)
			"throw":
				if int(e.get("pid", -1)) == local_pid:
					sfx.play_ui("throw_fly", -8.0)
			"pickup":
				if int(e.get("pid", -1)) == local_pid:
					sfx.play_ui("pickup", -5.0)
			"drop":
				if int(e.get("pid", -1)) == local_pid:
					sfx.play_ui("door", -12.0, 1.4)
			"stun_guard":
				sfx.play_at("hit", Vector3(float(e["pos"][0]), 0.0, float(e["pos"][1])), 0.0)
				hud.add_toast("O vigia foi atordoado!", Ui.COL_OK)
			"captured":
				var nm := _player_name(int(e["pid"]))
				hud.show_alert("%s foi capturado pelo vigia!" % nm, Ui.COL_DANGER, 3.0)
				sfx.play_at("capture", Vector3(float(e["pos"][0]), 0.0, float(e["pos"][1])), 0.0)
				if int(e["pid"]) == local_pid:
					hud.flash(Color(0.95, 0.2, 0.2), 0.4)
			"rescued":
				hud.add_toast("%s foi resgatado!" % _player_name(int(e["pid"])), Ui.COL_OK)
				sfx.play_at("pickup", Vector3(sim_pos_or_zero(e, "pos")), -4.0)
				if int(e["pid"]) == local_pid:
					sfx.play_ui("pickup", -3.0)
			"auto_released":
				hud.add_toast("%s foi libertado automaticamente." % _player_name(int(e["pid"])), Ui.COL_ACCENT)
			"stun_player":
				sfx.play_at("stun", sim_pos_or_zero(e, "pos"), -2.0)
				if int(e["pid"]) == local_pid:
					hud.flash(Color(1.0, 0.9, 0.4), 0.3)
					sfx.play_ui("stun", -2.0)
			"escaped":
				var nm2 := _player_name(int(e["pid"]))
				var my_team := int(_local_player().get("team", -1))
				var col := Ui.COL_OK if int(e.get("team", -1)) == my_team else Ui.COL_ACCENT
				hud.show_alert("%s escapou!" % nm2, col, 2.6)
				sfx.play_at("escape", sim_pos_or_zero(e, "pos"), 0.0)
			"toast":
				if int(e.get("pid", -1)) == local_pid:
					hud.add_toast(str(e.get("text", "")))
			"swing":
				pass
			"match_end":
				pass

func sim_pos_or_zero(e: Dictionary, key: String) -> Vector3:
	if e.has(key) and e[key] is Array and e[key].size() >= 2:
		return Vector3(float(e[key][0]), 0.0, float(e[key][1]))
	return Vector3.ZERO

# ---------------------------------------------------------------------------
# Visual
# ---------------------------------------------------------------------------

func _update_visuals(delta: float) -> void:
	var t := _time
	# Portas
	for d in snap.get("doors", []):
		var dn = world["door_nodes"].get(d["id"])
		if dn == null:
			continue
		var target := 1.0 if bool(d["open"]) else 0.0
		dn["open"] = move_toward(float(dn["open"]), target, delta * 4.5)
		var e := ease(clampf(float(dn["open"]), 0.0, 1.0), 0.55)
		dn["hinge"].rotation.y = -PI * 0.5 * 0.94 * e
		dn["lock"].visible = bool(d["locked"])
	# Zonas de extração
	for zid in ["A", "B"]:
		var zn = world["zone_nodes"].get(zid)
		if zn == null:
			continue
		var open := false
		for d in snap.get("doors", []):
			if d["id"] == zn["door"]:
				open = bool(d["open"])
				break
		var m: StandardMaterial3D = zn["mat"]
		var col := Color(0.22, 0.9, 0.5) if open else Color(0.5, 0.2, 0.2)
		m.albedo_color = col
		m.emission = col
		m.emission_energy_multiplier = (0.75 + 0.3 * sin(t * 4.0)) if open else 0.22
		var lbl: Label3D = zn["label"]
		lbl.modulate = Color(0.6, 1.0, 0.75, 0.9) if open else Color(1.0, 0.6, 0.55, 0.6)
	# Itens no chão
	var seen := {}
	for it in snap.get("items", []):
		var iid: String = str(it["id"])
		seen[iid] = true
		var node = item_nodes.get(iid)
		if node == null:
			node = _make_item_node(str(it["type"]))
			world["root"].add_child(node)
			item_nodes[iid] = node
		node.position = Vector3(float(it["x"]), 0.55 + 0.07 * sin(t * 2.3 + float(it["x"]) * 0.7), float(it["z"]))
		node.rotation.y = t * 1.4
	for iid in item_nodes.keys():
		if not seen.has(iid):
			item_nodes[iid].queue_free()
			item_nodes.erase(iid)
	# Garrafas em voo
	var bs: Array = snap.get("bottles", [])
	for i in bottle_nodes.size():
		if i < bs.size():
			bottle_nodes[i].visible = true
			bottle_nodes[i].position = Vector3(float(bs[i]["x"]), float(bs[i]["y"]), float(bs[i]["z"]))
			bottle_nodes[i].rotation.x = t * 9.0
		else:
			bottle_nodes[i].visible = false
	# Jogadores
	for i in snap.get("players", []).size():
		var ps: Dictionary = snap["players"][i]
		var node: Node3D = player_nodes[i]
		var is_local := int(ps["id"]) == local_pid
		var visible_now: bool = (ps["mode"] == "free" or ps["mode"] == "detained") and not bool(ps["hid"]) and not is_local
		node.visible = visible_now
		if not visible_now:
			continue
		node.position = Vector3(float(ps["x"]), 0.0, float(ps["z"]))
		node.rotation.y = float(ps["yaw"])
		var sc := 0.7 if (bool(ps["crouch"]) and ps["mode"] == "free") else 1.0
		node.scale.y = lerpf(node.scale.y, sc, minf(1.0, delta * 10.0))
		var mat: StandardMaterial3D = player_mats[i]
		var base: Color = CFG.TEAM_COLORS[int(ps["team"])]
		if bool(ps["stun"]):
			mat.albedo_color = Color(0.72, 0.72, 0.78)
		elif bool(ps["slow"]):
			mat.albedo_color = base.darkened(0.35)
		else:
			mat.albedo_color = base
		var lbl: Label3D = player_labels[i]
		if ps["mode"] == "detained":
			lbl.text = "%s · DETIDO" % str(ps["name"])
			lbl.modulate = Color(1.0, 0.55, 0.3)
		else:
			lbl.text = str(ps["name"])
			lbl.modulate = base
	# Vigia
	var g: Dictionary = snap.get("guard", {})
	if not g.is_empty():
		guard_node.position = Vector3(float(g["x"]), 0.0, float(g["z"]))
		guard_node.rotation.y = float(g["yaw"])
		var gstun: bool = bool(g["stun"])
		guard_light.visible = not gstun
		var gmat: Material = guard_stun_mat if gstun else guard_base_mat
		for c in guard_node.get_children():
			if c is MeshInstance3D:
				c.material_override = gmat
		guard_light.light_energy = 2.2 if bool(g["imm"]) else 2.6

func _update_camera(delta: float) -> void:
	var me := _local_player()
	if me.is_empty():
		return
	if me["mode"] == "escaped":
		var target_pos := Vector3(0.0, 38.0, 34.0)
		if camera.global_position.distance_to(target_pos) > 0.5:
			camera.global_position = camera.global_position.lerp(target_pos, minf(1.0, delta * 2.2))
			camera.look_at(Vector3(0.0, 0.0, -3.0), Vector3.UP)
		return
	var hidden: bool = bool(me["hid"])
	var crouch: bool = bool(me["crouch"]) and me["mode"] == "free" and not hidden
	var eye: float = CFG.CROUCH_EYE_HEIGHT if crouch else CFG.EYE_HEIGHT
	var ppos := Vector3(float(me["x"]), 0.0, float(me["z"]))
	if hidden and _last_free_valid:
		ppos = _last_free_pos
	var bob := 0.0
	if not hidden and me["mode"] == "free" and (bool(me["run"]) or (Vector2(float(me["x"]), float(me["z"])) - Vector2(_last_free_pos.x, _last_free_pos.z)).length() > 0.01):
		bob = sin(_time * 11.0) * (0.035 if bool(me["run"]) else 0.02)
	camera.global_position = Vector3(ppos.x, eye + bob, ppos.z)
	camera.rotation = Vector3(pitch, yaw, 0.0)

# ---------------------------------------------------------------------------
# HUD
# ---------------------------------------------------------------------------

func _local_player() -> Dictionary:
	if snap.is_empty() or local_pid < 0:
		return {}
	return _player_by_pid(local_pid)

func _is_spectator() -> bool:
	var me := _local_player()
	return not me.is_empty() and me["mode"] == "escaped"

func _door_snapshot(door_id: String) -> Dictionary:
	for d in snap.get("doors", []):
		if d["id"] == door_id:
			return d
	return {}

func _hud_info(me: Dictionary) -> Dictionary:
	var info := {
		"snap": snap,
		"pid": local_pid,
		"online": is_online,
		"net_label": session.status_text() if session != null else "OFFLINE",
		"prompt": "",
		"status": "",
		"progress": -1.0,
		"progress_text": "",
		"hidden": false,
		"spectator": false,
		"paused": state == "paused" or state == "finished",
	}
	if me.is_empty():
		return info
	var mode: String = str(me["mode"])
	var hidden: bool = bool(me["hid"])
	info["hidden"] = hidden
	info["spectator"] = mode == "escaped"
	if state != "playing":
		return info
	if mode == "escaped":
		info["status"] = "VOCÊ ESCAPOU — assistindo à partida"
		return info
	if mode == "detained":
		var left := int(ceil(float(me.get("det", 0.0))))
		info["status"] = "DETIDO! Libertação automática em %ds · seu parceiro pode resgatar (segure E perto de você)" % left
		info["prompt"] = "Aguarde o resgate ou a libertação (perde itens e fica lento)"
		return info
	if hidden:
		info["status"] = "ESCONDIDO"
	var prompt := _compute_prompt(me)
	info["prompt"] = prompt
	if bool(me.get("stun", false)):
		info["status"] = "ATORDADO"
	elif bool(me.get("slow", false)):
		info["status"] = "CANSAÇO — movimentação reduzida"
	var rt := int(me.get("rt", -1))
	if rt >= 0 and float(me.get("rp", 0.0)) > 0.0:
		var prog := clampf(float(me["rp"]) / CFG.RESCUE_TIME, 0.0, 1.0)
		info["progress"] = prog
		info["progress_text"] = "Resgatando %s... %d%%" % [_player_name(rt), int(prog * 100.0)]
	elif float(me.get("esc", 0.0)) > 0.0:
		var prog2 := clampf(float(me["esc"]) / CFG.EXTRACT_TIME, 0.0, 1.0)
		info["progress"] = prog2
		info["progress_text"] = "Extraindo... %d%%" % int(prog2 * 100.0)
	return info

func _compute_prompt(me: Dictionary) -> String:
	if me["mode"] != "free" or bool(me["stun"]):
		return ""
	if bool(me["hid"]):
		return "E  Sair do esconderijo"
	var pos := Vector3(float(me["x"]), 0.0, float(me["z"]))
	# Aliado detido (segurar E)
	for p in snap.get("players", []):
		if int(p["id"]) == local_pid or int(p["team"]) != int(me["team"]) or p["mode"] != "detained":
			continue
		var da := Geom.dxz2(pos.x, pos.z, float(p["x"]), float(p["z"]))
		if da <= CFG.RESCUE_RANGE + 0.8:
			return "Segure E  Resgatar %s" % str(p["name"])
	# Zona de extração
	for z in map_data["extraction"]:
		if pos.x >= float(z["x0"]) and pos.x <= float(z["x1"]) and pos.z >= float(z["z0"]) and pos.z <= float(z["z1"]):
			var st := _door_snapshot(str(z["door"]))
			if st.is_empty() or not bool(st["open"]):
				return "ROTA FECHADA — destranque o portão com o item certo"
	# Item mais próximo
	var best_item = null
	var best_d := 1.9
	for it in snap.get("items", []):
		var di := Geom.dxz2(pos.x, pos.z, float(it["x"]), float(it["z"]))
		if di <= best_d:
			best_d = di
			best_item = it
	if best_item != null:
		return "E  Pegar %s" % str(CFG.ITEM_NAMES.get(best_item["type"], best_item["type"]))
	# Porta mais próxima
	var best_door := ""
	var best_dd := 2.1
	for did in door_defs.keys():
		var dd: Dictionary = door_defs[did]
		var box := MapDef.door_box(dd)
		var dist := Geom.dist_to_box_xz(pos, box)
		if dist <= best_dd:
			best_dd = dist
			best_door = did
	if best_door != "":
		var def: Dictionary = door_defs[best_door]
		var st2 := _door_snapshot(best_door)
		if bool(st2.get("locked", false)):
			if def["type"] == "crowbar":
				return "TRANCADA — selecione o Pé de Cabra e clique"
			if def["type"] == "key":
				return "TRANCADA — selecione a Chave do Portão e clique"
		return ("E  Fechar %s" if bool(st2.get("open", false)) else "E  Abrir %s") % str(def["name"])
	# Esconderijo mais próximo
	var best_h := ""
	var best_dh := 1.8
	for hid in hideout_defs.keys():
		var hd: Dictionary = hideout_defs[hid]
		var s := float(hd["size"]) * 0.5
		var cx := clampf(pos.x, float(hd["x"]) - s, float(hd["x"]) + s)
		var cz := clampf(pos.z, float(hd["z"]) - s, float(hd["z"]) + s)
		var dh := Geom.dxz2(pos.x, pos.z, cx, cz)
		if dh <= best_dh:
			best_dh = dh
			best_h = hid
	if best_h != "":
		return "E  Esconder  (%s)" % str(hideout_defs[best_h]["name"])
	return ""

# ---------------------------------------------------------------------------
# Resultado
# ---------------------------------------------------------------------------

func _show_result() -> void:
	state = "finished"
	_release_mouse()
	session.set_paused(true)
	var me := _local_player()
	var my_team := int(me.get("team", 0))
	var winner := int(snap.get("winner", -1))
	var title := "EMPATE"
	var color: Color = Ui.COL_ACCENT
	if winner == my_team:
		title = "VITÓRIA!"
		color = Ui.COL_OK
	elif winner >= 0:
		title = "DERROTA"
		color = Ui.COL_DANGER
	var a := 0
	var b := 0
	for p in snap.get("players", []):
		if p["mode"] == "escaped":
			if int(p["team"]) == 0:
				a += 1
			else:
				b += 1
	var reason := str(snap.get("reason", "time"))
	var reason_txt := "Extração concluída" if reason == "extraction" else "Tempo esgotado"
	var sub := ""
	if winner == -1:
		sub = "Empate — ninguém conseguiu vantagem.\n%s · Time A %d x %d Time B" % [reason_txt, a, b]
	else:
		sub = "%s venceu por %s.\nTime A %d x %d Time B" % [CFG.TEAM_NAMES[winner], ("extração" if reason == "extraction" else "tempo esgotado"), a, b]
	var can_restart := true
	var menu_text := "Menu principal"
	if is_online:
		can_restart = session.is_host()
		menu_text = "Sair da sala"
		if not can_restart:
			sub += "\nAguardando o anfitrião iniciar outra partida (ou saia para o menu)."
	hud.show_result({
		"title": title, "color": color, "subtitle": sub,
		"score": "Sua equipe: %s" % CFG.TEAM_NAMES[my_team],
		"can_restart": can_restart, "menu_text": menu_text,
	})
	if winner == my_team:
		sfx.play_ui("win", -4.0)
	elif winner == -1:
		sfx.play_ui("pickup", -4.0)
	else:
		sfx.play_ui("lose", -4.0)
