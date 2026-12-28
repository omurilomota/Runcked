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
var player_rigs: Array = [] # por jogador: pivôs (rig/body/head/arms/legs)
var player_anims: Array = [] # por jogador: estado das animações procedurais
var guard_node: Node3D
var guard_light: SpotLight3D
var guard_lamp_light: OmniLight3D
var guard_base_mat: StandardMaterial3D
var guard_stun_mat: StandardMaterial3D
var guard_rig: Dictionary = {}
var guard_body_meshes: Array = []
var guard_anim: Dictionary = {}
var item_nodes: Dictionary = {}
var item_mats: Dictionary = {}
var bottle_nodes: Array = []

# Viewmodel em primeira pessoa
var viewmodel: Node3D
var vm_parts: Dictionary = {}
var vm_item_key := ""
var vm_action := ""
var vm_t := 0.0
var vm_swap := 0.0
var _vm_last_start := -10.0

# Câmera (head-bob, FOV, dip, shake)
var _cam_last_pos := Vector3.ZERO
var _cam_last_valid := false
var _cam_speed := 0.0
var _cam_bob_phase := 0.0
var _cam_bob_amp := 0.0
var _cam_fov := 76.0
var _local_was_air := false
var _local_was_stun := false
var _land_dip := 0.0
var _shake_t := 0.0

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
	_build_viewmodel()

# --- Helpers de construção de primitivas ---

func _mat(color: Color, roughness: float = 0.6, emission: Color = Color(0, 0, 0), emission_energy: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	if emission_energy > 0.0:
		m.emission_enabled = true
		m.emission = emission
		m.emission_energy_multiplier = emission_energy
	return m

func _mi(mesh: PrimitiveMesh, mat: Material, pos: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	return mi

func _box(size: Vector3, mat: Material, pos: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = size
	return _mi(b, mat, pos)

func _sphere(radius: float, mat: Material, pos: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var s := SphereMesh.new()
	s.radius = radius
	s.height = radius * 2.0
	s.radial_segments = 12
	s.rings = 6
	return _mi(s, mat, pos)

func _cyl(top_r: float, bottom_r: float, height: float, mat: Material, pos: Vector3 = Vector3.ZERO, segs: int = 12) -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.top_radius = top_r
	c.bottom_radius = bottom_r
	c.height = height
	c.radial_segments = segs
	return _mi(c, mat, pos)

func _label3d(text: String, font_size: int, pixel_size: float, color: Color) -> Label3D:
	var lbl := Label3D.new()
	lbl.text = text
	lbl.font_size = font_size
	lbl.pixel_size = pixel_size
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.outline_size = 10
	lbl.outline_modulate = Color(0.0, 0.0, 0.0, 0.85)
	lbl.modulate = color
	return lbl

func _build_viewmodel() -> void:
	viewmodel = Node3D.new()
	viewmodel.name = "Viewmodel"
	viewmodel.visible = false
	camera.add_child(viewmodel)
	var sway := Node3D.new()
	sway.name = "Sway"
	sway.scale = Vector3(0.74, 0.74, 0.74)
	sway.position = Vector3(0.0, -0.05, -0.06)
	viewmodel.add_child(sway)
	var sleeve_mat := _mat(CFG.PLAYER_COLORS[0], 0.7)
	var skin_mat := _mat(Color(0.86, 0.68, 0.54), 0.75)
	var dark_mat := _mat(Color(0.10, 0.11, 0.14), 0.6)

	var arms: Array = []
	for sx in [-1.0, 1.0]:
		var ap := Node3D.new()
		ap.position = Vector3(0.30 * sx, -0.36, -0.18)
		ap.rotation = Vector3(0.55, 0.32 * sx, 0.16 * sx)
		ap.add_child(_box(Vector3(0.066, 0.066, 0.36), sleeve_mat, Vector3(0.0, 0.0, -0.19)))
		ap.add_child(_sphere(0.052, skin_mat, Vector3(0.0, 0.0, -0.40)))
		sway.add_child(ap)
		arms.append(ap)

	var item_pivot := Node3D.new()
	item_pivot.name = "Item"
	item_pivot.position = Vector3(0.27, -0.25, -0.52)
	item_pivot.rotation = Vector3(0.05, -0.22, 0.18)
	sway.add_child(item_pivot)

	var items := {}
	var crow := Node3D.new()
	crow.name = "CrowbarVM"
	crow.add_child(_box(Vector3(0.045, 0.045, 0.62), item_mats["crowbar"], Vector3(0.0, 0.0, -0.20)))
	crow.add_child(_box(Vector3(0.045, 0.13, 0.055), item_mats["crowbar"], Vector3(0.0, -0.05, -0.52)))
	crow.add_child(_box(Vector3(0.045, 0.045, 0.14), item_mats["crowbar"], Vector3(0.0, -0.105, -0.58)))
	# Apontada na diagonal (para cima e para a esquerda) para aparecer no viewmodel.
	crow.rotation = Vector3(0.38, 0.55, 0.12)
	items["crowbar"] = crow
	var bottle := Node3D.new()
	bottle.name = "BottleVM"
	bottle.add_child(_cyl(0.035, 0.055, 0.27, item_mats["bottle"], Vector3.ZERO, 10))
	bottle.add_child(_cyl(0.018, 0.024, 0.10, item_mats["bottle"], Vector3(0.0, 0.18, 0.0), 8))
	bottle.rotation = Vector3(0.25, 0.0, 0.0)
	items["bottle"] = bottle
	var key := Node3D.new()
	key.name = "KeyVM"
	key.add_child(_box(Vector3(0.17, 0.03, 0.055), item_mats["key"], Vector3.ZERO))
	key.add_child(_box(Vector3(0.042, 0.03, 0.11), item_mats["key"], Vector3(0.065, 0.0, 0.06)))
	key.add_child(_box(Vector3(0.085, 0.03, 0.085), item_mats["key"], Vector3(-0.10, 0.0, 0.0)))
	key.rotation = Vector3(0.15, 0.35, -0.45)
	key.position = Vector3(-0.02, 0.03, -0.04)
	items["key"] = key
	for k in items.keys():
		var inode: Node3D = items[k]
		inode.visible = false
		item_pivot.add_child(inode)

	vm_parts = {
		"sway": sway,
		"arm_l": arms[0], "arm_r": arms[1],
		"arm_l_pos": arms[0].position, "arm_r_pos": arms[1].position,
		"arm_l_rot": arms[0].rotation, "arm_r_rot": arms[1].rotation,
		"item_pivot": item_pivot,
		"item_pos": item_pivot.position, "item_rot": item_pivot.rotation,
		"items": items,
		"sleeve_mat": sleeve_mat,
	}

## Cria um personagem estilizado de primitivas: cabeça com olhos, tronco,
## braços e pernas articulados em pivôs (para animação procedural).
func _build_player_character(idx: int) -> Dictionary:
	var base: Color = CFG.PLAYER_COLORS[idx % CFG.PLAYER_COLORS.size()]
	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = base
	body_mat.roughness = 0.55
	var skin_mat := _mat(base.lightened(0.45), 0.7)
	var dark_mat := _mat(Color(0.09, 0.10, 0.14), 0.6)
	var eye_mat := _mat(Color(0.97, 0.97, 1.0), 0.3, Color(0.75, 0.82, 1.0), 0.35)

	var rig := Node3D.new()
	rig.name = "Rig"

	var legs: Array = []
	for sx in [-1.0, 1.0]:
		var lp := Node3D.new()
		lp.position = Vector3(0.115 * sx, 0.86, 0.0)
		lp.add_child(_box(Vector3(0.15, 0.78, 0.17), body_mat, Vector3(0.0, -0.39, 0.0)))
		lp.add_child(_box(Vector3(0.17, 0.10, 0.28), dark_mat, Vector3(0.0, -0.80, -0.05)))
		rig.add_child(lp)
		legs.append(lp)

	var body := Node3D.new()
	body.name = "Body"
	body.position = Vector3(0.0, 0.88, 0.0)
	rig.add_child(body)
	var torso := _box(Vector3(0.44, 0.62, 0.27), body_mat, Vector3(0.0, 0.31, 0.0))
	body.add_child(torso)
	body.add_child(_box(Vector3(0.46, 0.07, 0.29), dark_mat, Vector3(0.0, 0.05, 0.0)))

	var head := Node3D.new()
	head.name = "Head"
	head.position = Vector3(0.0, 0.64, 0.0)
	body.add_child(head)
	head.add_child(_sphere(0.18, skin_mat, Vector3(0.0, 0.11, 0.0)))
	# Olhos (brancos + pupilas escuras) virados para -Z (frente do personagem).
	for sx in [-1.0, 1.0]:
		head.add_child(_sphere(0.045, eye_mat, Vector3(0.072 * sx, 0.14, -0.155)))
		head.add_child(_sphere(0.024, dark_mat, Vector3(0.072 * sx, 0.14, -0.192)))

	var arms: Array = []
	for sx in [-1.0, 1.0]:
		var ap := Node3D.new()
		ap.position = Vector3(0.30 * sx, 0.53, 0.0)
		ap.add_child(_box(Vector3(0.115, 0.36, 0.125), body_mat, Vector3(0.0, -0.18, 0.0)))
		ap.add_child(_sphere(0.07, skin_mat, Vector3(0.0, -0.40, 0.0)))
		body.add_child(ap)
		arms.append(ap)

	return {
		"rig": rig, "body": body, "torso": torso, "head": head,
		"arm_l": arms[0], "arm_r": arms[1], "leg_l": legs[0], "leg_r": legs[1],
		"mat": body_mat,
	}

## Vigia com silhueta distinta: casaco longo, chapéu de aba, lanterna e olhos brilhantes.
func _build_guard_character() -> void:
	guard_node = Node3D.new()
	guard_node.name = "Guard"
	guard_base_mat = StandardMaterial3D.new()
	guard_base_mat.albedo_color = Color(0.13, 0.15, 0.22)
	guard_base_mat.roughness = 0.5
	guard_stun_mat = StandardMaterial3D.new()
	guard_stun_mat.albedo_color = Color(0.42, 0.62, 0.98)
	guard_stun_mat.emission_enabled = true
	guard_stun_mat.emission = Color(0.3, 0.5, 0.9)
	guard_stun_mat.emission_energy_multiplier = 0.6
	guard_body_meshes.clear()
	var dark_mat := _mat(Color(0.055, 0.06, 0.085), 0.55)
	var coat_mat := _mat(Color(0.10, 0.11, 0.17), 0.55)
	var skin_mat := _mat(Color(0.60, 0.56, 0.54), 0.7)
	var eye_mat := _mat(Color(1.0, 0.93, 0.6), 0.3, Color(1.0, 0.82, 0.32), 2.4)
	var lamp_mat := _mat(Color(1.0, 0.78, 0.36), 0.35, Color(1.0, 0.68, 0.22), 2.4)
	guard_anim = {
		"yaw": 0.0, "phase": 0.0, "speed": 0.0, "last_x": 0.0, "last_z": 0.0, "last_valid": false,
		"stun_w": 0.0, "indicator": "", "pop": 0.0,
	}

	var rig := Node3D.new()
	rig.name = "Rig"
	guard_node.add_child(rig)

	var legs: Array = []
	for sx in [-1.0, 1.0]:
		var lp := Node3D.new()
		lp.position = Vector3(0.15 * sx, 0.45, 0.0)
		var leg_mi := _box(Vector3(0.16, 0.45, 0.19), guard_base_mat, Vector3(0.0, -0.22, 0.0))
		lp.add_child(leg_mi)
		lp.add_child(_box(Vector3(0.18, 0.11, 0.30), dark_mat, Vector3(0.0, -0.405, -0.055)))
		rig.add_child(lp)
		legs.append(lp)
		guard_body_meshes.append(leg_mi)

	var body := Node3D.new()
	body.name = "Body"
	body.position = Vector3(0.0, 0.95, 0.0)
	rig.add_child(body)
	var coat := _cyl(0.29, 0.47, 1.04, coat_mat, Vector3.ZERO)
	body.add_child(coat)
	guard_body_meshes.append(coat)
	var shoulders := _box(Vector3(0.72, 0.20, 0.36), guard_base_mat, Vector3(0.0, 0.53, 0.0))
	body.add_child(shoulders)
	guard_body_meshes.append(shoulders)

	var head := Node3D.new()
	head.name = "Head"
	head.position = Vector3(0.0, 0.63, 0.0)
	body.add_child(head)
	head.add_child(_sphere(0.18, skin_mat, Vector3(0.0, 0.12, 0.0)))
	# Chapéu de aba larga
	head.add_child(_cyl(0.39, 0.39, 0.035, dark_mat, Vector3(0.0, 0.29, 0.0), 16))
	head.add_child(_cyl(0.20, 0.24, 0.20, dark_mat, Vector3(0.0, 0.40, 0.0), 14))
	# Olhos brilhantes
	for sx in [-1.0, 1.0]:
		head.add_child(_sphere(0.045, eye_mat, Vector3(0.072 * sx, 0.14, -0.155)))

	var arms: Array = []
	for sx in [-1.0, 1.0]:
		var ap := Node3D.new()
		ap.position = Vector3(0.40 * sx, 0.48, 0.0)
		var arm_mi := _box(Vector3(0.13, 0.44, 0.14), guard_base_mat, Vector3(0.0, -0.22, 0.0))
		ap.add_child(arm_mi)
		ap.add_child(_sphere(0.075, skin_mat, Vector3(0.0, -0.47, 0.0)))
		body.add_child(ap)
		arms.append(ap)
		guard_body_meshes.append(arm_mi)

	var gl := _label3d("VIGIA", 40, 0.008, Color(1.0, 0.38, 0.32))
	gl.position = Vector3(0.0, 2.42, 0.0)
	guard_node.add_child(gl)

	var indicator := _label3d("?", 96, 0.009, Color(1.0, 0.86, 0.35))
	indicator.name = "GuardIndicator"
	indicator.position = Vector3(0.0, 2.86, 0.0)
	indicator.outline_size = 16
	guard_node.add_child(indicator)

	# Lanterna/farol segurada à frente
	var lantern := Node3D.new()
	lantern.name = "Lantern"
	lantern.position = Vector3(0.46, 1.02, -0.36)
	lantern.add_child(_box(Vector3(0.15, 0.04, 0.15), dark_mat, Vector3(0.0, 0.11, 0.0)))
	lantern.add_child(_box(Vector3(0.13, 0.03, 0.13), dark_mat, Vector3(0.0, -0.11, 0.0)))
	lantern.add_child(_box(Vector3(0.11, 0.16, 0.11), lamp_mat, Vector3.ZERO))
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			lantern.add_child(_box(Vector3(0.022, 0.22, 0.022), dark_mat, Vector3(0.066 * sx, 0.0, 0.066 * sz)))
	guard_node.add_child(lantern)
	guard_lamp_light = OmniLight3D.new()
	guard_lamp_light.name = "LanternLight"
	guard_lamp_light.light_color = Color(1.0, 0.78, 0.45)
	guard_lamp_light.light_energy = 1.0
	guard_lamp_light.omni_range = 5.0
	guard_lamp_light.shadow_enabled = false
	lantern.add_child(guard_lamp_light)

	guard_light = SpotLight3D.new()
	guard_light.position = Vector3(0.0, 1.55, -0.45)
	guard_light.light_color = Color(0.82, 0.9, 1.0)
	guard_light.light_energy = 2.6
	guard_light.spot_range = 15.0
	guard_light.spot_angle = 30.0
	guard_light.spot_angle_attenuation = 0.8
	guard_light.shadow_enabled = false
	guard_node.add_child(guard_light)

	guard_rig = {
		"rig": rig, "body": body, "head": head, "coat": coat,
		"arm_l": arms[0], "arm_r": arms[1], "leg_l": legs[0], "leg_r": legs[1],
		"lantern": lantern, "indicator": indicator, "label": gl,
	}

func _build_actors() -> void:
	var root: Node3D = world["root"]
	player_nodes.clear()
	player_labels.clear()
	player_mats.clear()
	player_rigs.clear()
	player_anims.clear()
	for i in CFG.PLAYER_COUNT:
		var node := Node3D.new()
		node.name = "Player_%d" % i
		node.visible = false
		var figure := _build_player_character(i)
		node.add_child(figure["rig"])
		var lbl := _label3d("", 40, 0.008, CFG.PLAYER_COLORS[i % CFG.PLAYER_COLORS.size()])
		lbl.position = Vector3(0.0, 2.15, 0.0)
		lbl.outline_size = 8
		node.add_child(lbl)
		root.add_child(node)
		player_nodes.append(node)
		player_labels.append(lbl)
		player_mats.append(figure["mat"])
		player_rigs.append(figure)
		player_anims.append({
			"yaw": 0.0, "phase": 0.0, "speed": 0.0, "last_x": 0.0, "last_z": 0.0, "last_valid": false,
			"air": false, "air_w": 0.0, "crouch_w": 0.0, "stun_w": 0.0, "detain_w": 0.0, "land": 0.0,
		})

	_build_guard_character()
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
	return {"move": Vector2.ZERO, "run": false, "crouch": false, "interact": false, "jump": false, "yaw": yaw}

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
	var jump := active and Input.is_physical_key_pressed(KEY_SPACE)
	return {"move": dir, "run": run, "crouch": crouch, "interact": interact, "jump": jump, "yaw": yaw}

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
	if type == "use":
		_trigger_viewmodel_use()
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
	_cam_last_valid = false
	_cam_speed = 0.0
	_cam_bob_amp = 0.0
	_cam_fov = 76.0
	_local_was_air = false
	_local_was_stun = false
	_land_dip = 0.0
	_shake_t = 0.0
	vm_action = ""
	vm_item_key = ""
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
				if int(e.get("by", -1)) == local_pid and vm_item_key == "key":
					_vm_play("door")
			"door_force":
				sfx.play_at("door_force", Vector3(float(e["pos"][0]), 0.0, float(e["pos"][1])), 0.0)
				if int(e.get("by", -1)) == local_pid:
					_vm_play("swing")
			"alarm":
				sfx.play_at("alarm", Vector3(float(e["pos"][0]), 0.0, float(e["pos"][1])), 4.0)
				hud.show_alert("ALARME! O Portão Principal foi destrancado.", Ui.COL_DANGER, 3.5)
				hud.flash(Color(1.0, 0.5, 0.2), 0.22)
				if int(e.get("by", -1)) == local_pid:
					_vm_play("door")
			"bottle_break":
				sfx.play_at("bottle_break", Vector3(float(e["pos"][0]), 0.0, float(e["pos"][1])), 0.0)
			"throw":
				if int(e.get("pid", -1)) == local_pid:
					sfx.play_ui("throw_fly", -8.0)
					_vm_play("throw")
			"land":
				if int(e.get("pid", -1)) == local_pid:
					_land_dip = maxf(_land_dip, clampf(absf(float(e.get("vy", 0.0))) / CFG.JUMP_SPEED, 0.35, 1.0))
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
					_shake_t = maxf(_shake_t, 0.5)
			"auto_released":
				hud.add_toast("%s foi libertado automaticamente." % _player_name(int(e["pid"])), Ui.COL_ACCENT)
			"stun_player":
				sfx.play_at("stun", sim_pos_or_zero(e, "pos"), -2.0)
				if int(e["pid"]) == local_pid:
					hud.flash(Color(1.0, 0.9, 0.4), 0.3)
					sfx.play_ui("stun", -2.0)
					_shake_t = maxf(_shake_t, 0.4)
			"escaped":
				var nm2 := _player_name(int(e["pid"]))
				var col := Ui.COL_OK if int(e["pid"]) == local_pid else Ui.COL_ACCENT
				hud.show_alert("%s escapou e venceu!" % nm2, col, 2.6)
				sfx.play_at("escape", sim_pos_or_zero(e, "pos"), 0.0)
			"toast":
				if int(e.get("pid", -1)) == local_pid:
					hud.add_toast(str(e.get("text", "")))
			"swing":
				if int(e.get("pid", -1)) == local_pid:
					_vm_play("swing")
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
	var dt := maxf(delta, 0.0001)
	for i in snap.get("players", []).size():
		var ps: Dictionary = snap["players"][i]
		var node: Node3D = player_nodes[i]
		var fig: Dictionary = player_rigs[i]
		var a: Dictionary = player_anims[i]
		var is_local := int(ps["id"]) == local_pid
		var visible_now: bool = (ps["mode"] == "free" or ps["mode"] == "detained") and not bool(ps["hid"]) and not is_local
		node.visible = visible_now
		var air := bool(ps.get("air", false))
		if not visible_now:
			a["last_valid"] = false
			a["air"] = air
			continue
		var px := float(ps["x"])
		var pz := float(ps["z"])
		var py := float(ps.get("y", 0.0))
		var target_yaw := float(ps["yaw"])
		var moved := 0.0
		if bool(a["last_valid"]):
			moved = Vector2(px - float(a["last_x"]), pz - float(a["last_z"])).length()
		if bool(a["last_valid"]) and moved <= 2.0:
			a["speed"] = lerpf(float(a["speed"]), clampf(moved / dt, 0.0, 9.0), minf(1.0, delta * 10.0))
		else:
			a["speed"] = 0.0
			if not bool(a["last_valid"]) or moved > 2.0:
				a["yaw"] = target_yaw
		a["last_x"] = px
		a["last_z"] = pz
		a["last_valid"] = true
		if bool(a["air"]) and not air:
			a["land"] = 1.0
		a["air"] = air
		a["land"] = maxf(0.0, float(a["land"]) - delta * 5.0)
		var dyaw := wrapf(target_yaw - float(a["yaw"]), -PI, PI)
		a["yaw"] = wrapf(float(a["yaw"]) + dyaw * minf(1.0, delta * 12.0), -PI, PI)
		var is_crouching: bool = bool(ps["crouch"]) and ps["mode"] == "free" and not air
		a["crouch_w"] = lerpf(float(a["crouch_w"]), 1.0 if is_crouching else 0.0, minf(1.0, delta * 10.0))
		a["air_w"] = lerpf(float(a["air_w"]), 1.0 if air else 0.0, minf(1.0, delta * 11.0))
		a["stun_w"] = lerpf(float(a["stun_w"]), 1.0 if bool(ps["stun"]) else 0.0, minf(1.0, delta * 9.0))
		a["detain_w"] = lerpf(float(a["detain_w"]), 1.0 if ps["mode"] == "detained" else 0.0, minf(1.0, delta * 9.0))
		node.position = Vector3(px, py, pz)
		node.rotation.y = float(a["yaw"])
		var mat: StandardMaterial3D = player_mats[i]
		var base: Color = CFG.PLAYER_COLORS[int(ps["id"]) % CFG.PLAYER_COLORS.size()]
		if bool(ps["stun"]):
			mat.albedo_color = Color(0.72, 0.72, 0.78)
		elif bool(ps["slow"]):
			mat.albedo_color = base.darkened(0.35)
		else:
			mat.albedo_color = base
		_animate_player(fig, a, delta, t, i)
		var lbl: Label3D = player_labels[i]
		if ps["mode"] == "detained":
			lbl.text = "%s · DETIDO" % str(ps["name"])
			lbl.modulate = Color(1.0, 0.55, 0.3)
		else:
			lbl.text = str(ps["name"])
			lbl.modulate = base
	# Vigia
	var g: Dictionary = snap.get("guard", {})
	if not g.is_empty() and not guard_rig.is_empty():
		_update_guard_visual(g, delta, t)

## Animação procedural dos fugitivos: idle (respiração), andar/correr, agachar,
## pulo (pernas dobradas), pouso (squash), atordoado (oscila) e detido (cabisbaixo).
func _animate_player(rig: Dictionary, a: Dictionary, delta: float, t: float, idx: int) -> void:
	var speed := float(a["speed"])
	var moving := clampf(speed / 1.0, 0.0, 1.0)
	var run_f := clampf((speed - 3.9) / 1.4, 0.0, 1.0)
	var airw := float(a["air_w"])
	var crouch := float(a["crouch_w"])
	var stun := float(a["stun_w"])
	var det := float(a["detain_w"])
	var land := float(a["land"])
	if speed > 0.25 and airw < 0.5:
		a["phase"] = float(a["phase"]) + delta * (5.0 + speed * 1.75)
	var phase := float(a["phase"])
	var idle := (1.0 - moving) * (1.0 - airw) * (1.0 - det)
	var breath := sin(t * 2.0 + idx * 1.7)

	# Pernas
	var amp := lerpf(0.42, 0.78, run_f) * moving * (1.0 - crouch * 0.4) * (1.0 - det)
	var leg_l_x := sin(phase) * amp
	var leg_r_x := -sin(phase) * amp
	var leg_sy := 1.0 - 0.42 * crouch
	leg_l_x = lerpf(leg_l_x, 0.62, airw)
	leg_r_x = lerpf(leg_r_x, 0.28, airw)
	leg_sy = lerpf(leg_sy, 0.78, airw)
	leg_sy = lerpf(leg_sy, 0.94, det)
	leg_l_x *= (1.0 - det)
	leg_r_x *= (1.0 - det)
	var leg_l: Node3D = rig["leg_l"]
	var leg_r: Node3D = rig["leg_r"]
	leg_l.rotation.x = leg_l_x
	leg_r.rotation.x = leg_r_x
	leg_l.scale.y = leg_sy
	leg_r.scale.y = leg_sy

	# Tronco
	var body: Node3D = rig["body"]
	body.rotation.x = -0.38 * crouch - 0.14 * run_f * moving - 0.34 * det - 0.05 * airw + 0.015 * breath * idle
	body.rotation.y = sin(phase) * 0.09 * moving * (1.0 - det)
	var torso: MeshInstance3D = rig["torso"]
	torso.scale = Vector3(1.0 + 0.010 * breath * idle, 1.0 + 0.028 * breath * idle, 1.0)

	# Cabeça
	var head: Node3D = rig["head"]
	head.rotation.x = 0.16 * crouch - 0.52 * det - 0.08 * airw + 0.03 * sin(t * 1.3 + idx * 2.0) * idle
	head.rotation.y = sin(t * 0.7 + idx * 2.1) * 0.22 * idle - sin(phase) * 0.05 * moving
	head.rotation.z = 0.25 * stun * sin(t * 9.0 + idx * 1.4)

	# Braços
	var arm_amp := lerpf(0.38, 0.72, run_f) * moving * (1.0 - det)
	var al := -sin(phase) * arm_amp + 0.05 * sin(t * 1.8 + idx) * idle
	var ar := sin(phase) * arm_amp + 0.05 * sin(t * 1.8 + idx + 1.0) * idle
	al += 0.35 * crouch
	ar += 0.35 * crouch
	al = lerpf(al, -0.55, airw)
	ar = lerpf(ar, -0.55, airw)
	al = lerpf(al, 0.22 + 0.10 * sin(t * 7.0 + idx), stun)
	ar = lerpf(ar, 0.22 + 0.10 * sin(t * 7.0 + idx + 1.0), stun)
	var arm_out := 0.07 + 0.14 * crouch + 0.48 * airw + 0.06 * det
	var arm_l: Node3D = rig["arm_l"]
	var arm_r: Node3D = rig["arm_r"]
	arm_l.rotation = Vector3(al, 0.0, -arm_out)
	arm_r.rotation = Vector3(ar, 0.0, arm_out)

	# Raiz: respiração/balanço, agachar, pouso (squash) e oscilação do atordoado
	var rig_node: Node3D = rig["rig"]
	var bob := absf(sin(phase)) * (0.03 + 0.03 * run_f) * moving * (1.0 - airw)
	rig_node.position.y = bob - 0.35 * crouch - 0.10 * det - 0.05 * land
	rig_node.scale = Vector3(1.0 + 0.10 * land, 1.0 - 0.17 * land, 1.0 + 0.10 * land)
	rig_node.rotation.x = 0.07 * stun * sin(t * 6.7 + idx * 0.8)
	rig_node.rotation.z = 0.16 * stun * sin(t * 8.5 + idx * 1.3)

func _update_guard_visual(g: Dictionary, delta: float, t: float) -> void:
	var gx := float(g["x"])
	var gz := float(g["z"])
	var a: Dictionary = guard_anim
	var moved := Vector2(gx - float(a["last_x"]), gz - float(a["last_z"])).length()
	if bool(a["last_valid"]) and moved <= 3.0:
		a["speed"] = lerpf(float(a["speed"]), clampf(moved / maxf(delta, 0.0001), 0.0, 7.0), minf(1.0, delta * 10.0))
	else:
		a["speed"] = 0.0
		a["yaw"] = float(g["yaw"])
	a["last_x"] = gx
	a["last_z"] = gz
	a["last_valid"] = true
	var dyaw := wrapf(float(g["yaw"]) - float(a["yaw"]), -PI, PI)
	a["yaw"] = wrapf(float(a["yaw"]) + dyaw * minf(1.0, delta * 11.0), -PI, PI)
	guard_node.position = Vector3(gx, 0.0, gz)
	guard_node.rotation.y = float(a["yaw"])
	var gstun := bool(g["stun"])
	a["stun_w"] = lerpf(float(a["stun_w"]), 1.0 if gstun else 0.0, minf(1.0, delta * 9.0))
	var stun := float(a["stun_w"])
	guard_light.visible = not gstun
	guard_lamp_light.light_energy = (0.9 + 0.12 * sin(t * 6.5)) * (0.25 if gstun else 1.0)
	guard_light.light_energy = 2.2 if bool(g["imm"]) else 2.6
	var gmat: Material = guard_stun_mat if gstun else guard_base_mat
	for m in guard_body_meshes:
		(m as MeshInstance3D).material_override = gmat

	# Indicador de estado acima da cabeça: ? (patrulha/investigação) e ! (perseguição)
	var gstate := str(g["state"])
	var ind := "!" if (gstate == "chase" or gstate == "capture") else "?"
	if ind != str(a["indicator"]):
		a["indicator"] = ind
		a["pop"] = 1.0
	a["pop"] = maxf(0.0, float(a["pop"]) - delta * 4.0)
	var pop := float(a["pop"])
	var indicator: Label3D = guard_rig["indicator"]
	indicator.text = ind
	indicator.modulate = Color(1.0, 0.30, 0.24) if ind == "!" else Color(1.0, 0.86, 0.35)
	indicator.position = Vector3(0.0, 2.86 + 0.07 * sin(t * 4.0) + 0.14 * pop, 0.0)
	indicator.scale = Vector3.ONE * (1.0 + 0.5 * pop)

	# Ciclo de caminhada do vigia
	var speed := float(a["speed"])
	var moving := clampf(speed / 0.7, 0.0, 1.0) * (1.0 - stun * 0.7)
	if speed > 0.15:
		a["phase"] = float(a["phase"]) + delta * (4.2 + speed * 1.9)
	var phase := float(a["phase"])
	var amp := 0.42 * moving
	var leg_l: Node3D = guard_rig["leg_l"]
	var leg_r: Node3D = guard_rig["leg_r"]
	leg_l.rotation.x = sin(phase) * amp
	leg_r.rotation.x = -sin(phase) * amp
	var body: Node3D = guard_rig["body"]
	body.rotation.x = -0.07 * moving + 0.22 * stun
	body.rotation.z = sin(phase) * 0.04 * moving + 0.05 * stun * sin(t * 8.0)
	var head: Node3D = guard_rig["head"]
	head.rotation.y = sin(t * 0.85) * 0.32 * (1.0 - moving * 0.75)
	head.rotation.x = 0.35 * stun
	var arm_l: Node3D = guard_rig["arm_l"]
	var arm_r: Node3D = guard_rig["arm_r"]
	arm_l.rotation = Vector3(-sin(phase) * 0.45 * moving + 0.08 * sin(t * 1.5) + 0.35 * stun, 0.0, -0.09 - 0.25 * stun)
	arm_r.rotation = Vector3(0.95 + sin(phase) * 0.06 * moving - 0.25 * stun, 0.0, 0.12 + 0.2 * stun)
	var lantern: Node3D = guard_rig["lantern"]
	lantern.rotation = Vector3(0.10 + sin(phase) * 0.16 * moving + 0.1 * stun, 0.0, sin(t * 2.0) * 0.05)
	var rig_node: Node3D = guard_rig["rig"]
	rig_node.position.y = absf(sin(phase)) * 0.032 * moving - 0.05 * stun
	rig_node.rotation.z = 0.10 * stun * sin(t * 7.0)
	var coat: MeshInstance3D = guard_rig["coat"]
	coat.scale = Vector3(1.0 + 0.03 * sin(phase * 2.0) * moving, 1.0, 1.0 + 0.03 * cos(phase * 2.0) * moving)

# ---------------------------------------------------------------------------
# Viewmodel em primeira pessoa
# ---------------------------------------------------------------------------

func _vm_len(action: String) -> float:
	match action:
		"swing": return 0.5
		"throw": return 0.45
		"door": return 0.6
	return 0.4

func _vm_play(action: String) -> void:
	if viewmodel == null:
		return
	if _time - _vm_last_start < 0.12:
		return
	_vm_last_start = _time
	vm_action = action
	vm_t = 0.0

## Reação imediata ao input local de uso, escolhendo a animação pelo item selecionado.
func _trigger_viewmodel_use() -> void:
	var me := _local_player()
	if me.is_empty():
		return
	var inv: Array = me.get("inv", [])
	if inv.is_empty():
		return
	var item := str(inv[clampi(int(me.get("sel", 0)), 0, inv.size() - 1)])
	match item:
		"crowbar": _vm_play("swing")
		"bottle": _vm_play("throw")
		"key": _vm_play("door")

func _update_viewmodel(delta: float, me: Dictionary) -> void:
	if viewmodel == null:
		return
	if me.is_empty() or me["mode"] != "free" or bool(me["hid"]):
		viewmodel.visible = false
		return
	viewmodel.visible = true
	vm_parts["sleeve_mat"].albedo_color = CFG.PLAYER_COLORS[local_pid % CFG.PLAYER_COLORS.size()]
	# Item selecionado vem do snapshot (inventário + seleção do jogador local).
	var inv: Array = me.get("inv", [])
	var want := ""
	if not inv.is_empty():
		want = str(inv[clampi(int(me.get("sel", 0)), 0, inv.size() - 1)])
	var items: Dictionary = vm_parts["items"]
	var keep_throwing: bool = vm_action == "throw" and vm_t < 0.28 and vm_item_key == "bottle"
	if want != vm_item_key and not keep_throwing:
		vm_item_key = want
		vm_swap = 1.0
	if not keep_throwing:
		for k in items.keys():
			(items[k] as Node3D).visible = (k == vm_item_key)
	vm_swap = maxf(0.0, vm_swap - delta * 5.0)
	if vm_action != "":
		vm_t += delta
		if vm_t >= _vm_len(vm_action):
			vm_action = ""
			vm_t = 0.0

	# Balanço base (andar/correr) + respiração + queda/aterrissagem
	var bob_amp := _cam_bob_amp
	var run_f := clampf((_cam_speed - 3.9) / 1.3, 0.0, 1.0)
	var airw := 1.0 if bool(me.get("air", false)) else 0.0
	var sway: Node3D = vm_parts["sway"]
	var bob_x := cos(_cam_bob_phase) * 0.020 * bob_amp * (1.0 + 0.6 * run_f)
	var bob_y := absf(sin(_cam_bob_phase)) * 0.018 * bob_amp * (1.0 + 0.7 * run_f)
	bob_y += sin(_time * 1.9) * 0.005
	sway.position = Vector3(bob_x, bob_y + 0.05 * airw - 0.12 * vm_swap, 0.0)
	sway.rotation = Vector3(0.0, 0.0, bob_x * 0.9)

	var arm_l: Node3D = vm_parts["arm_l"]
	var arm_r: Node3D = vm_parts["arm_r"]
	var ip: Node3D = vm_parts["item_pivot"]
	arm_l.position = vm_parts["arm_l_pos"]
	arm_r.position = vm_parts["arm_r_pos"]
	arm_l.rotation = vm_parts["arm_l_rot"]
	arm_r.rotation = vm_parts["arm_r_rot"]
	var ppos: Vector3 = vm_parts["item_pos"]
	var prot: Vector3 = vm_parts["item_rot"]
	var arm_off := 0.0
	var arm_push := 0.0
	if vm_action == "swing":
		var p := clampf(vm_t / _vm_len("swing"), 0.0, 1.0)
		var w := 0.0
		if p < 0.28:
			w = smoothstep(0.0, 1.0, p / 0.28)
		elif p < 0.48:
			w = lerpf(1.0, -1.0, (p - 0.28) / 0.20)
		else:
			w = lerpf(-1.0, 0.0, (p - 0.48) / 0.52)
		prot.z += w * 1.15
		prot.x += w * 0.55
		prot.y += w * 0.35
		ppos.z -= maxf(0.0, -w) * 0.22
		ppos.y += maxf(0.0, w) * 0.05
		arm_off = w * 0.35
		arm_push = maxf(0.0, -w) * 0.12
	elif vm_action == "throw":
		var k := smoothstep(0.0, 0.55, clampf(vm_t / _vm_len("throw"), 0.0, 1.0))
		ppos.y += k * 0.24
		ppos.z -= k * 0.55
		prot.x -= k * 0.75
		arm_off = k * 0.85
		arm_push = k * 0.10
	elif vm_action == "door":
		var p := clampf(vm_t / _vm_len("door"), 0.0, 1.0)
		var k := sin(p * PI)
		prot.z += sin(p * PI * 2.0) * (1.0 - p * 0.4) * 0.85
		prot.x += k * 0.22
		ppos.z -= k * 0.12
		ppos.x -= k * 0.05
		arm_off = k * 0.25
	ip.position = ppos
	ip.rotation = prot
	arm_r.rotation.x -= arm_off + arm_push * 0.4
	arm_l.rotation.x -= arm_off * 0.45 + arm_push * 0.3

func _update_camera(delta: float) -> void:
	var me := _local_player()
	if me.is_empty():
		if viewmodel != null:
			viewmodel.visible = false
		return
	if me["mode"] == "escaped":
		if viewmodel != null:
			viewmodel.visible = false
		var target_pos := Vector3(0.0, 38.0, 34.0)
		if camera.global_position.distance_to(target_pos) > 0.5:
			camera.global_position = camera.global_position.lerp(target_pos, minf(1.0, delta * 2.2))
			camera.look_at(Vector3(0.0, 0.0, -3.0), Vector3.UP)
		return
	var hidden: bool = bool(me["hid"])
	var detained: bool = me["mode"] == "detained"
	var crouch: bool = bool(me["crouch"]) and me["mode"] == "free" and not hidden
	var air: bool = bool(me.get("air", false)) and not hidden
	var py: float = float(me.get("y", 0.0)) if not hidden else 0.0
	var pos_x := float(me["x"])
	var pos_z := float(me["z"])

	# Velocidade horizontal real do jogador local (bob, FOV e viewmodel)
	var h_speed := 0.0
	if _cam_last_valid:
		var moved := Vector2(pos_x - _cam_last_pos.x, pos_z - _cam_last_pos.z).length()
		h_speed = moved / maxf(delta, 0.0001)
		if moved > 2.0:
			h_speed = 0.0
	_cam_last_pos = Vector3(pos_x, 0.0, pos_z)
	_cam_last_valid = true
	_cam_speed = lerpf(_cam_speed, minf(h_speed, 9.0), minf(1.0, delta * 10.0))

	# Head-bob suave ao andar/correr
	var can_bob: bool = me["mode"] == "free" and not hidden and not air
	var bob_target := 1.0 if can_bob and _cam_speed > 0.4 else 0.0
	_cam_bob_amp = lerpf(_cam_bob_amp, bob_target, minf(1.0, delta * 9.0))
	var run_f := clampf((_cam_speed - 3.9) / 1.3, 0.0, 1.0)
	if _cam_bob_amp > 0.01:
		_cam_bob_phase += delta * (6.0 + _cam_speed * 1.6)
	var bob_y := sin(_cam_bob_phase * 2.0) * (0.022 + 0.018 * run_f) * _cam_bob_amp
	var bob_x := cos(_cam_bob_phase) * (0.012 + 0.010 * run_f) * _cam_bob_amp
	var roll := cos(_cam_bob_phase) * 0.006 * _cam_bob_amp

	# FOV aumenta correndo (lerp 76 -> 82)
	var fov_target := 82.0 if (can_bob and bool(me.get("run", false)) and _cam_speed > 1.0) else 76.0
	_cam_fov = lerpf(_cam_fov, fov_target, minf(1.0, delta * 6.0))
	camera.fov = _cam_fov

	# Dip ao aterrissar
	if _local_was_air and not air:
		_land_dip = maxf(_land_dip, clampf(absf(float(me.get("vy", 0.0))) / CFG.JUMP_SPEED, 0.35, 1.0))
	_local_was_air = air
	_land_dip = maxf(0.0, _land_dip - delta * 3.8)
	var dip := sin(clampf(_land_dip, 0.0, 1.0) * PI * 0.5) * 0.17 * _land_dip

	# Shake curto em atordoamento/captura
	var stun_now := bool(me.get("stun", false))
	if stun_now and not _local_was_stun:
		_shake_t = maxf(_shake_t, 0.4)
	_local_was_stun = stun_now
	_shake_t = maxf(0.0, _shake_t - delta)
	var shake_k := clampf(_shake_t / 0.4, 0.0, 1.0)
	var shake_x := sin(_time * 68.0) * 0.035 * shake_k
	var shake_y := cos(_time * 53.0) * 0.030 * shake_k
	var shake_r := sin(_time * 47.0) * 0.025 * shake_k
	if stun_now and not hidden:
		shake_x += sin(_time * 9.0) * 0.012
		shake_r += sin(_time * 7.0) * 0.012

	var eye: float = CFG.CROUCH_EYE_HEIGHT if crouch else CFG.EYE_HEIGHT
	if detained:
		eye = CFG.CROUCH_EYE_HEIGHT + 0.15
	var ppos := Vector3(pos_x, 0.0, pos_z)
	if hidden and _last_free_valid:
		ppos = _last_free_pos
	camera.global_position = Vector3(ppos.x + bob_x + shake_x, eye + py + bob_y - dip + shake_y, ppos.z)
	camera.rotation = Vector3(pitch + sin(_time * 61.0) * 0.012 * shake_k, yaw, roll + shake_r)
	_update_viewmodel(delta, me)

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
		info["status"] = "DETIDO! Libertação automática em %ds" % left
		info["prompt"] = "Aguarde a libertação (você perde os itens e fica lento)"
		return info
	if hidden:
		info["status"] = "ESCONDIDO"
	var prompt := _compute_prompt(me)
	info["prompt"] = prompt
	if bool(me.get("stun", false)):
		info["status"] = "ATORDADO"
	elif bool(me.get("slow", false)):
		info["status"] = "CANSAÇO — movimentação reduzida"
	if float(me.get("esc", 0.0)) > 0.0:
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
	var winner := int(snap.get("winner", -1))
	var title := "TEMPO ESGOTADO"
	var color: Color = Ui.COL_ACCENT
	var sub := "Ninguém conseguiu escapar — o vigia venceu."
	if winner >= 0:
		var wn := _player_name(winner)
		if winner == local_pid:
			title = "VOCÊ VENCEU!"
			color = Ui.COL_OK
			sub = "Você escapou primeiro!"
		else:
			title = "DERROTA"
			color = Ui.COL_DANGER
			sub = "%s escapou primeiro." % wn
	var can_restart := true
	var menu_text := "Menu principal"
	if is_online:
		can_restart = session.is_host()
		menu_text = "Sair da sala"
		if not can_restart:
			sub += "
Aguardando o anfitrião iniciar outra partida (ou saia para o menu)."
	hud.show_result({
		"title": title, "color": color, "subtitle": sub,
		"score": "Modo: cada um por si",
		"can_restart": can_restart, "menu_text": menu_text,
	})
	if winner == local_pid:
		sfx.play_ui("win", -4.0)
	elif winner == -1:
		sfx.play_ui("pickup", -4.0)
	else:
		sfx.play_ui("lose", -4.0)
