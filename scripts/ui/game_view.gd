extends Node3D
## Cena de jogo: constrói o mundo visual a partir do MapDef, cuida da câmera
## em primeira pessoa, do input, dos efeitos/sons e do HUD. Funciona com a
## OfflineSession (simulação local) e com a OnlineSession (servidor dedicado).

signal exit_to_menu

const CFG = preload("res://scripts/autoload/game_config.gd")
const MapDef = preload("res://scripts/core/map_def.gd")
const Geom = preload("res://scripts/core/geom.gd")
const WorldBuilder = preload("res://scripts/world/world_builder.gd")
const EscolaBuilder = preload("res://scripts/world/escola_builder.gd")
const MercadoBuilder = preload("res://scripts/world/mercado_builder.gd")
const EstacaoBuilder = preload("res://scripts/world/estacao_builder.gd")
const HospitalBuilder = preload("res://scripts/world/hospital_builder.gd")
const FazendaBuilder = preload("res://scripts/world/fazenda_builder.gd")
## Mapas com cena pré-montada (bake): id -> cena + construtor (portas dinâmicas).
const SCENE_MAPS := {
	"escola": {"scene": "res://scenes/escola.tscn", "builder": EscolaBuilder, "label_y": 2.98},
	"mercado": {"scene": "res://scenes/mercado.tscn", "builder": MercadoBuilder, "label_y": 3.18},
	"estacao": {"scene": "res://scenes/estacao.tscn", "builder": EstacaoBuilder, "label_y": 3.38},
	"hospital": {"scene": "res://scenes/hospital.tscn", "builder": HospitalBuilder, "label_y": 3.08},
	"fazenda": {"scene": "res://scenes/fazenda.tscn", "builder": FazendaBuilder, "label_y": 2.98},
}
const SfxPlayer = preload("res://scripts/world/sfx_player.gd")
const GameHud = preload("res://scripts/ui/hud.gd")
const Ui = preload("res://scripts/ui/ui_theme.gd")
const CharacterRig = preload("res://scripts/world/character_rig.gd")
const ViewmodelScript = preload("res://scripts/firstperson/viewmodel.gd")
const MatchSim = preload("res://scripts/core/match_sim.gd")

const ROUTE_BASE_COLORS := {
	"portao_principal": Color(0.88, 0.24, 0.27),
	"portao_servico": Color(0.92, 0.50, 0.15),
	"cerca_patio": Color(0.90, 0.34, 0.14),
	"bueiro_viela": Color(0.66, 0.44, 0.22),
	# Rotas da escola (paleta sóbria: verde-ferro, azul-aço, cinza-aço, vermelho-tijolo).
	"portao_portaria": Color(0.30, 0.50, 0.40),
	"portao_quadra": Color(0.44, 0.56, 0.70),
	"janela_refeitorio": Color(0.60, 0.64, 0.68),
	"saida_incendio": Color(0.72, 0.34, 0.28),
	# Rotas do mercado (v0.8.0).
	"portao_doca": Color(0.36, 0.48, 0.56),
	"portao_funcionarios": Color(0.44, 0.52, 0.44),
	"saida_camara": Color(0.56, 0.68, 0.74),
	"portao_estacionamento": Color(0.68, 0.46, 0.30),
	# Rotas da estação (v0.8.0).
	"portao_plataforma": Color(0.44, 0.56, 0.68),
	"cancelas": Color(0.70, 0.50, 0.32),
	"cerca_cargas": Color(0.46, 0.54, 0.44),
	"boca_tunel": Color(0.36, 0.38, 0.42),
	# Rotas do hospital (v0.9.0).
	"porta_recepcao": Color(0.52, 0.66, 0.72),
	"portao_ambulancia": Color(0.46, 0.56, 0.50),
	"janela_farmacia": Color(0.62, 0.68, 0.66),
	"porta_expurgo": Color(0.66, 0.44, 0.34),
	# Rotas da fazenda (v0.9.0).
	"saida_vala": Color(0.56, 0.42, 0.26),
	"cerca_eletrica": Color(0.78, 0.72, 0.30),
	"porteira": Color(0.50, 0.42, 0.28),
	"tela_estufa": Color(0.44, 0.58, 0.44),
}
const ITEM_STYLE := {
	"key": {"color": Color(1.0, 0.78, 0.25), "scale": 1.5},
	"crowbar": {"color": Color(1.0, 0.42, 0.16), "scale": 1.25},
	"cutter": {"color": Color(1.0, 0.30, 0.08), "scale": 1.3},
	"bottle": {"color": Color(0.35, 0.9, 0.5), "scale": 1.15},
	"card": {"color": Color(0.50, 0.82, 1.0), "scale": 1.35},
	"shovel": {"color": Color(0.86, 0.66, 0.36), "scale": 1.0},
}
## Altura de repouso (m) e orientação fixa de cada item apoiado na superfície
## (o snapshot já traz o y da superfície; o item nunca flutua).
const ITEM_REST := {
	"key": {"y": 0.03, "rot": Vector3(0.0, 0.35, 0.0)},
	"crowbar": {"y": 0.06, "rot": Vector3(0.0, 0.55, 0.0)},
	"cutter": {"y": 0.05, "rot": Vector3(0.0, -0.35, 0.0)},
	"bottle": {"y": 0.18, "rot": Vector3(0.0, 0.0, 0.0)},
	"card": {"y": 0.02, "rot": Vector3(0.0, 0.5, 0.0)},
	"shovel": {"y": 0.06, "rot": Vector3(0.0, 0.9, 0.0)},
}
## Contrato v0.7: tempo segurando E por ferramenta e sabotagem de rota.
## O GameConfig (sim) tem prioridade; estes valores são o piso local da UI.
const TOOL_HOLD := {"key": 4.5, "cutter": 6.0, "crowbar": 7.0, "card": 2.5, "shovel": 5.5}
const TOOL_VERB := {"key": "destrancar", "cutter": "cortar", "crowbar": "arrombar", "card": "passar o cartão", "shovel": "cavar"}
const SABOTAGE_SECS := 1.2
## Quadro de energia (blecaute) e armário do vigia.
const BREAKER_HOLD := 3.5
const BREAKER_RANGE := 2.2
const CABINET_RANGE := 2.0
## Fallbacks quando o mapa/snapshot ainda não expõem a posição (escola, v0.6).
const BREAKER_FALLBACK := Vector3(1.0, 0.0, 4.2)
const CABINET_FALLBACK := Vector3(2.8, 0.0, 8.6)

var session = null
var is_online := false
var local_name := "Você"
var local_pid := 0

var map_data: Dictionary
var door_defs: Dictionary = {}
var hideout_defs: Dictionary = {}
var _route_door_mats: Dictionary = {}
var _route_labels: Dictionary = {}
var _route_letters: Dictionary = {}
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
# Treino guiado (sessão TutorialSession)
var tutorial := false
var _tut_marker: Node3D = null
# Ordem de saída (1 = primeiro) e visual do blecaute
var _escape_order: Array = []
var _blackout_k := 0.0
var _blackout_lights: Array = []
var _blackout_env: Environment = null
var _blackout_ambient0 := 1.0
var _breaker_node: Node3D = null
# Recompensa de moedas: paga uma única vez por partida (zera no restart).
var _coins_awarded := false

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
var guard_rig = null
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
	var mid := ""
	if session != null and session.get("map_id") != null:
		mid = str(session.get("map_id"))
	map_data = MapDef.build(mid)
	for d in map_data["doors"]:
		door_defs[d["id"]] = d
	for h in map_data["hideouts"]:
		hideout_defs[h["id"]] = h
	world = _build_world(map_data)
	add_child(world["root"])
	_setup_blackout()
	_setup_route_visuals()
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
	var prof: Variant = _profile()
	if prof != null and prof.has_method("equipped_color") and hud.has_method("set_local_color"):
		hud.set_local_color(prof.equipped_color())

	if session == null:
		return
	tutorial = session.has_method("is_tutorial") and bool(session.is_tutorial())
	if tutorial:
		hud.set_tutorial_mode(true)
		_build_tutorial_marker()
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

func _map_id() -> String:
	return str(map_data.get("id", "bairro"))

## Autoload Profile (moedas/mochilas). Pode faltar em cenas de teste isoladas.
func _profile() -> Variant:
	return get_node_or_null("/root/Profile")

## Mapa "escola": instancia a cena pré-montada (scenes/escola.tscn) e cria só
## os elementos dinâmicos (zonas de extração, marcadores). O bairro continua
## sendo construído pelo WorldBuilder a partir dos dados.
func _build_world(md: Dictionary) -> Dictionary:
	var info: Dictionary = SCENE_MAPS.get(_map_id(), {})
	if not info.is_empty() and ResourceLoader.exists(str(info["scene"])):
		return _build_scene_world(md, info)
	return WorldBuilder.build(md)

func _build_scene_world(md: Dictionary, info: Dictionary) -> Dictionary:
	var t0 := Time.get_ticks_msec()
	var packed: PackedScene = load(str(info["scene"]))
	var root: Node3D = packed.instantiate()
	root.name = "World"
	var door_nodes: Dictionary = info["builder"].collect_door_nodes(root)
	var zone_nodes: Dictionary = {}
	for z in md.get("extraction", []):
		zone_nodes[str(z["id"])] = _make_zone_visual(root, z)
	var hideout_nodes: Dictionary = {}
	for h in md.get("hideouts", []):
		var hnode := Node3D.new()
		hnode.name = "Hideout_" + str(h["id"])
		hnode.position = Vector3(float(h["x"]), 0.95, float(h["z"]))
		root.add_child(hnode)
		hideout_nodes[h["id"]] = hnode
	return {
		"root": root,
		"door_nodes": door_nodes,
		"zone_nodes": zone_nodes,
		"hideout_nodes": hideout_nodes,
		"door_mats": {},
		"stats": {"build_ms": Time.get_ticks_msec() - t0},
	}

func _make_zone_visual(root: Node3D, z: Dictionary) -> Dictionary:
	var cx := (float(z["x0"]) + float(z["x1"])) * 0.5
	var cz := (float(z["z0"]) + float(z["z1"])) * 0.5
	var sx := float(z["x1"]) - float(z["x0"])
	var sz := float(z["z1"]) - float(z["z0"])
	var zmat := _mat(Color(0.50, 0.24, 0.24), 0.5, Color(0.50, 0.24, 0.24), 0.22)
	var holder := Node3D.new()
	holder.name = "Zone_" + str(z["id"])
	root.add_child(holder)
	var slab := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(sx, 0.05, sz)
	slab.mesh = bm
	slab.material_override = zmat
	slab.position = Vector3(cx, 0.035, cz)
	slab.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(slab)
	var lbl := _label3d("SAÍDA " + str(z["id"]), 30, 0.00135, Color(0.95, 0.88, 0.74, 0.72))
	lbl.position = Vector3(cx, 2.25, cz)
	root.add_child(lbl)
	return {"mat": zmat, "label": lbl, "door": z["door"]}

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
	# Tamanho constante na tela: rótulos não ficam gigantes ao chegar perto.
	lbl.fixed_size = true
	return lbl

func _build_viewmodel() -> void:
	viewmodel = ViewmodelScript.new()
	viewmodel.name = "Viewmodel"
	if camera != null:
		viewmodel.setup(camera, local_pid)

func _setup_route_visuals() -> void:
	var route_ids: Array = []
	for z in map_data["extraction"]:
		var zdoor := str(z["door"])
		_route_letters[zdoor] = str(z["id"])
		if not route_ids.has(zdoor):
			route_ids.append(zdoor)
	for did in route_ids:
		var dn = world["door_nodes"].get(did)
		if dn != null:
			var leaf: MeshInstance3D = dn["leaf"]
			if leaf != null and leaf.material_override != null:
				var dm = leaf.material_override.duplicate()
				leaf.material_override = dm
				_route_door_mats[did] = dm
		if not door_defs.has(did):
			continue
		var def: Dictionary = door_defs[did]
		var lbl := _label3d("", 30, 0.00125, Color(1.0, 0.85, 0.5, 0.9))
		lbl.position = _route_label_pos(def)
		world["root"].add_child(lbl)
		_route_labels[did] = lbl

func _route_label_pos(def: Dictionary) -> Vector3:
	var x := float(def["x"])
	var z := float(def["z"])
	var dinfo: Dictionary = SCENE_MAPS.get(_map_id(), {})
	if not dinfo.is_empty():
		# Nos mapas internos o teto é baixo: o rótulo fica acima do vão
		# (à frente do lintel) para não tapar a visão de quem está no portão.
		var inward := Vector3.ZERO
		if str(def.get("axis", "x")) == "x":
			inward = Vector3(0.0, 0.0, -1.0 if z > 0.0 else 1.0)
		else:
			inward = Vector3(-1.0 if x > 0.0 else 1.0, 0.0, 0.0)
		return Vector3(x, float(dinfo.get("label_y", 2.98)), z) + inward * 0.4
	return Vector3(x, 3.6, z)

func _build_actors() -> void:
	var root: Node3D = world["root"]
	player_nodes.clear()
	player_labels.clear()
	player_mats.clear()
	player_rigs.clear()
	player_anims.clear()
	for i in CFG.PLAYER_COUNT:
		var rig: Node3D = CharacterRig.new()
		rig.name = "Player_%d" % i
		root.add_child(rig)
		rig.setup("fugitive", CFG.PLAYER_COLORS[i % CFG.PLAYER_COLORS.size()])
		rig.visible = false
		player_nodes.append(rig)
		player_rigs.append(rig)
		player_anims.append({
			"yaw": 0.0, "speed": 0.0, "last_x": 0.0, "last_z": 0.0, "last_valid": false,
			"air": false, "label": "",
		})

	guard_node = CharacterRig.new()
	guard_node.name = "Guard"
	root.add_child(guard_node)
	guard_node.setup("guard", Color(0.16, 0.18, 0.26))
	guard_node.set_label("VIGIA", Color(1.0, 0.38, 0.32))
	guard_light = SpotLight3D.new()
	guard_light.position = Vector3(0.0, 1.55, -0.45)
	guard_light.light_color = Color(0.82, 0.9, 1.0)
	guard_light.light_energy = 2.6
	guard_light.spot_range = 15.0
	guard_light.spot_angle = 30.0
	guard_light.spot_angle_attenuation = 0.8
	guard_light.shadow_enabled = false
	guard_node.add_child(guard_light)
	guard_rig = guard_node
	guard_anim = {"yaw": 0.0, "speed": 0.0, "last_x": 0.0, "last_z": 0.0, "last_valid": false, "indicator": ""}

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
	var m_cut := StandardMaterial3D.new()
	m_cut.albedo_color = Color(1.0, 0.42, 0.16)
	m_cut.emission_enabled = true
	m_cut.emission = Color(1.0, 0.30, 0.08)
	m_cut.emission_energy_multiplier = 1.0
	var m_cut_edge := StandardMaterial3D.new()
	m_cut_edge.albedo_color = Color(0.82, 0.88, 0.96)
	m_cut_edge.emission_enabled = true
	m_cut_edge.emission = Color(0.6, 0.72, 0.9)
	m_cut_edge.emission_energy_multiplier = 0.55
	var m_card := StandardMaterial3D.new()
	m_card.albedo_color = Color(0.55, 0.84, 1.0)
	m_card.emission_enabled = true
	m_card.emission = Color(0.35, 0.7, 0.95)
	m_card.emission_energy_multiplier = 0.8
	var m_card_stripe := StandardMaterial3D.new()
	m_card_stripe.albedo_color = Color(0.08, 0.10, 0.14)
	m_card_stripe.emission_enabled = true
	m_card_stripe.emission = Color(0.3, 0.42, 0.5)
	m_card_stripe.emission_energy_multiplier = 0.25
	var m_shovel := StandardMaterial3D.new()
	m_shovel.albedo_color = Color(0.86, 0.64, 0.34)
	m_shovel.emission_enabled = true
	m_shovel.emission = Color(0.8, 0.55, 0.25)
	m_shovel.emission_energy_multiplier = 0.75
	var m_shovel_blade := StandardMaterial3D.new()
	m_shovel_blade.albedo_color = Color(0.78, 0.82, 0.88)
	m_shovel_blade.emission_enabled = true
	m_shovel_blade.emission = Color(0.55, 0.62, 0.72)
	m_shovel_blade.emission_energy_multiplier = 0.55
	item_mats = {
		"crowbar": m_crow, "bottle": m_bot, "key": m_key, "cutter": m_cut, "cutter_edge": m_cut_edge,
		"card": m_card, "card_stripe": m_card_stripe, "shovel": m_shovel, "shovel_blade": m_shovel_blade,
	}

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
	node.set_meta("type", type)
	var st: Dictionary = ITEM_STYLE.get(type, ITEM_STYLE["bottle"])
	var col: Color = st["color"]
	var mat: Material = item_mats.get(type, item_mats["bottle"])
	var body := Node3D.new()
	body.name = "Body"
	body.scale = Vector3.ONE * float(st["scale"])
	node.add_child(body)
	if type == "crowbar":
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.7, 0.07, 0.12)
		mi.mesh = bm
		mi.material_override = mat
		mi.rotation.z = 0.25
		body.add_child(mi)
		var hook := MeshInstance3D.new()
		var hb := BoxMesh.new()
		hb.size = Vector3(0.08, 0.07, 0.28)
		hook.mesh = hb
		hook.material_override = mat
		hook.position = Vector3(0.33, 0.09, 0.0)
		hook.rotation.z = 0.25
		body.add_child(hook)
	elif type == "cutter":
		var body_mi := MeshInstance3D.new()
		var bb := BoxMesh.new()
		bb.size = Vector3(0.42, 0.06, 0.09)
		body_mi.mesh = bb
		body_mi.material_override = mat
		body_mi.rotation.z = 0.55
		body.add_child(body_mi)
		var edge_mat: Material = item_mats.get("cutter_edge", mat)
		for side in [-1.0, 1.0]:
			var jaw := MeshInstance3D.new()
			var jb := BoxMesh.new()
			jb.size = Vector3(0.24, 0.055, 0.11)
			jaw.mesh = jb
			jaw.material_override = edge_mat
			jaw.position = Vector3(0.17, 0.12 * side, 0.0)
			jaw.rotation.z = 0.55 + 0.55 * side
			body.add_child(jaw)
	elif type == "card":
		var cmi := MeshInstance3D.new()
		var cbm := BoxMesh.new()
		cbm.size = Vector3(0.34, 0.022, 0.22)
		cmi.mesh = cbm
		cmi.material_override = mat
		body.add_child(cmi)
		var stripe := MeshInstance3D.new()
		var sbm := BoxMesh.new()
		sbm.size = Vector3(0.34, 0.024, 0.055)
		stripe.mesh = sbm
		stripe.material_override = item_mats.get("card_stripe", mat)
		stripe.position = Vector3(0.0, 0.002, -0.085)
		body.add_child(stripe)
	elif type == "shovel":
		var hmi := MeshInstance3D.new()
		var hbm := BoxMesh.new()
		hbm.size = Vector3(0.062, 0.062, 0.9)
		hmi.mesh = hbm
		hmi.material_override = mat
		body.add_child(hmi)
		var blade := MeshInstance3D.new()
		var bbm := BoxMesh.new()
		bbm.size = Vector3(0.27, 0.032, 0.34)
		blade.mesh = bbm
		blade.material_override = item_mats.get("shovel_blade", mat)
		blade.position = Vector3(0.0, -0.008, 0.55)
		body.add_child(blade)
	elif type == "key":
		var mi2 := MeshInstance3D.new()
		var bm2 := BoxMesh.new()
		bm2.size = Vector3(0.26, 0.06, 0.1)
		mi2.mesh = bm2
		mi2.material_override = mat
		body.add_child(mi2)
		var tooth := MeshInstance3D.new()
		var tb := BoxMesh.new()
		tb.size = Vector3(0.06, 0.06, 0.2)
		tooth.mesh = tb
		tooth.material_override = mat
		tooth.position = Vector3(0.11, 0.0, 0.1)
		body.add_child(tooth)
		var ring := MeshInstance3D.new()
		var rb := BoxMesh.new()
		rb.size = Vector3(0.12, 0.06, 0.12)
		ring.mesh = rb
		ring.material_override = mat
		ring.position = Vector3(-0.13, 0.0, 0.0)
		body.add_child(ring)
	else:
		var mi3 := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.05
		cm.bottom_radius = 0.09
		cm.height = 0.36
		cm.radial_segments = 8
		mi3.mesh = cm
		mi3.material_override = mat
		body.add_child(mi3)
	# Etiqueta discreta com o nome: só aparece perto ou mirando o item.
	var tag := Label3D.new()
	tag.name = "Tag"
	tag.text = str(CFG.ITEM_NAMES.get(type, type)).to_upper()
	tag.font = Ui.D.font_bold()
	tag.font_size = 30
	tag.pixel_size = 0.00125
	tag.fixed_size = true
	tag.outline_size = 10
	tag.outline_modulate = Color(0.02, 0.03, 0.05, 0.95)
	tag.modulate = col.lightened(0.22)
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.position = Vector3(0.0, 0.62, 0.0)
	tag.visible = false
	node.add_child(tag)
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
		_escape_order.clear()
		_coins_awarded = false
		hud.hide_result()
		_enter_cooldown = 0.4
		_capture_mouse(true)
	if me["mode"] == "free" and not bool(me["hid"]):
		_last_free_pos = Vector3(float(me["x"]), 0.0, float(me["z"]))
		_last_free_valid = true
	_process_events(snap.get("events", []))
	_update_visuals(delta)
	_update_camera(delta)
	var info := _hud_info(me)
	hud.update_view(info)
	if tutorial:
		_update_tutorial_ui()
	else:
		_maybe_show_tip(me, str(info.get("prompt", "")))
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
	if hud != null:
		hud.dismiss_hints()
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
	_coins_awarded = false
	if tutorial:
		if session.continue_after_finish():
			state = "playing"
			_escape_order.clear()
			session.set_paused(false)
			hud.hide_result()
			_enter_cooldown = 0.4
			_last_free_valid = false
			_cam_last_valid = false
			_sim_accum = 0.0
			_capture_mouse(true)
		return
	if is_online:
		session.request_start()
		hud.show_result({"title": "Aguardando...", "color": Ui.COL_ACCENT, "subtitle": "Pedido de nova partida enviado ao servidor.", "score": "", "can_restart": false, "menu_text": "Menu principal"})
		return
	# Offline
	state = "playing"
	_escape_order.clear()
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

## Nome vindo de um evento: pid numérico ou texto já pronto.
func _event_player_name(v: Variant) -> String:
	if v is int or v is float:
		return _player_name(int(v))
	var txt := str(v).strip_edges()
	return txt if txt != "" else "Jogador"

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
				if int(e.get("by", -1)) == local_pid and _selected_item() == "key":
					_vm_play("door")
			"door_force":
				sfx.play_at("door_force", Vector3(float(e["pos"][0]), 0.0, float(e["pos"][1])), 0.0)
				if int(e.get("by", -1)) == local_pid:
					_vm_play("swing")
			"alarm":
				var alarm_pos := sim_pos_or_zero(e, "pos")
				var alarm_route: String = str(e.get("name", "a rota"))
				var alarm_by: int = int(e.get("by", -1))
				sfx.play_at("alarm", alarm_pos, 4.0)
				hud.show_gate_alarm(alarm_route, _player_name(alarm_by), alarm_by)
				hud.flash(Color(1.0, 0.5, 0.2), 0.22)
				if alarm_by == local_pid:
					_vm_play("door")
				_try_tip("alarm")
			"gate_close":
				if int(e.get("pid", -1)) == local_pid:
					hud.add_toast("A janela de %s fechou — reabra com E." % str(e.get("name", "rota")), Ui.COL_ACCENT)
			"sabotage":
				var sab_pos := sim_pos_or_zero(e, "pos")
				var sab_by := int(e.get("by", -1))
				var sab_victim := int(e.get("victim", -1))
				sfx.play_at("alarm", sab_pos, 4.0)
				hud.add_toast("%s fechou o portão de %s" % [_event_player_name(e.get("by", -1)), _event_player_name(e.get("victim", -1))], Ui.COL_ACCENT)
				if sab_victim == local_pid:
					hud.flash(Color(1.0, 0.5, 0.2), 0.24)
					hud.clear_channel_feedback()
				if sab_by == local_pid:
					_vm_play("door")
			"claim_lost":
				if int(e.get("pid", -1)) == local_pid:
					hud.add_toast("Você foi preso — sua rota foi liberada", Ui.COL_DANGER)
					hud.clear_channel_feedback()
			"bottle_break":
				var break_pos := Vector3(float(e["pos"][0]), 0.0, float(e["pos"][1]))
				if sfx.has_method("play_bottle_break"):
					sfx.play_bottle_break(break_pos)
				else:
					sfx.play_at("bottle_break", break_pos, 6.0)
				var bp := _local_player()
				if not bp.is_empty() and Geom.dxz2(float(bp["x"]), float(bp["z"]), break_pos.x, break_pos.z) <= 14.0:
					sfx.play_2d("bottle_break", -5.0)
			"throw":
				if int(e.get("pid", -1)) == local_pid:
					sfx.play_ui("throw_fly", -8.0)
					_vm_play("throw")
			"jump":
				if int(e.get("pid", -1)) == local_pid:
					sfx.play_ui("jump", -9.0)
				else:
					sfx.play_at("jump", sim_pos_or_zero(e, "pos"), -10.0)
			"land":
				var land_pos := sim_pos_or_zero(e, "pos")
				if int(e.get("pid", -1)) == local_pid:
					_land_dip = maxf(_land_dip, clampf(absf(float(e.get("vy", 0.0))) / CFG.JUMP_SPEED, 0.35, 1.0))
					sfx.play_ui("land", -6.0)
				else:
					sfx.play_at("land", land_pos, -7.0)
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
				hud.add_toast("%s foi capturado pelo vigia" % nm, Ui.COL_DANGER)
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
				var esc_pid := int(e.get("pid", -1))
				var esc_nm := _player_name(esc_pid) if esc_pid >= 0 else _event_player_name(e.get("name", ""))
				var esc_ord := int(e.get("order", 0))
				if esc_ord <= 0:
					esc_ord = _escape_order.size() + 1
				if esc_pid >= 0 and not _escape_order.has(esc_pid):
					_escape_order.append(esc_pid)
				if esc_pid == local_pid:
					hud.add_toast("Você escapou (%dº de %d) — assistindo à partida" % [esc_ord, _fugitive_count()], Ui.COL_OK)
				else:
					hud.add_toast("%s escapou (%dº)" % [esc_nm, esc_ord], Ui.COL_OK)
				sfx.play_at("escape", sim_pos_or_zero(e, "pos"), 0.0)
			"dog_bark":
				sfx.play_at("alert", sim_pos_or_zero(e, "pos"), 2.0)
				hud.add_toast("O cão de guarda latiu!", Ui.COL_ACCENT)
			"chicken":
				sfx.play_at("step", sim_pos_or_zero(e, "pos"), -4.0, 1.6)
			"energy":
				var en_pos := sim_pos_or_zero(e, "pos")
				if bool(e.get("open", false)):
					sfx.play_at("door_lock", en_pos, -3.0)
					hud.add_toast("Cerca elétrica desligada — a passagem abriu", Ui.COL_OK)
				else:
					sfx.play_at("door_lock", en_pos, -3.0)
					hud.add_toast("A cerca elétrica religou", Ui.COL_ACCENT)
			"blackout":
				hud.add_toast("Luzes apagadas — o canal roda em silêncio", Ui.COL_TEXT)
			"blackout_end":
				hud.add_toast("A energia voltou — luzes acesas", Ui.COL_ACCENT)
			"cabinet_store":
				var st_by := int(e.get("by", -1))
				if st_by == local_pid:
					hud.add_toast("O vigia confiscou seus itens — estão no armário dele", Ui.COL_DANGER)
			"cabinet_take":
				var tk_by := int(e.get("by", -1))
				if tk_by == local_pid:
					var tk_type := str(e.get("type", ""))
					hud.add_toast("Você pegou %s do armário do vigia" % str(CFG.ITEM_NAMES.get(tk_type, tk_type)), Ui.COL_OK)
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
# Blecaute: luzes internas caindo com o quadro desligado (barato e reversível)
# ---------------------------------------------------------------------------

func _setup_blackout() -> void:
	_blackout_lights.clear()
	_blackout_env = null
	var root = world.get("root", null)
	if root == null:
		return
	var stack: Array = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is OmniLight3D:
			_blackout_lights.append({"node": n, "energy": (n as OmniLight3D).light_energy})
		elif n is WorldEnvironment and _blackout_env == null:
			var we := n as WorldEnvironment
			if we.environment != null:
				_blackout_env = we.environment
				_blackout_ambient0 = _blackout_env.ambient_light_energy
		for c in n.get_children():
			stack.append(c)

func _find_scene_breaker(root) -> Node3D:
	if root == null:
		return null
	var stack: Array = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is Node3D:
			var nm := str(n.name).to_lower()
			if nm.contains("breaker") or nm.contains("quadro") or nm.contains("disjuntor"):
				return n as Node3D
		for c in n.get_children():
			stack.append(c)
	return null

func _ensure_breaker_visual() -> void:
	if _breaker_node != null or not _has_blackout():
		return
	var root: Node = world.get("root", null)
	if root == null:
		return
	var found := _find_scene_breaker(root)
	if found != null:
		_breaker_node = found
		return
	var bp := _breaker_pos()
	if bp.x >= INF:
		return
	var node := Node3D.new()
	node.name = "Breaker"
	node.position = bp
	node.add_child(_box(Vector3(0.5, 0.62, 0.14), _mat(Color(0.24, 0.26, 0.29), 0.55), Vector3(0.0, 1.25, 0.0)))
	node.add_child(_box(Vector3(0.32, 0.4, 0.04), _mat(Color(0.36, 0.38, 0.42), 0.45), Vector3(0.0, 1.25, 0.08)))
	var lever := _box(Vector3(0.08, 0.18, 0.06), _mat(Color(0.85, 0.32, 0.2), 0.4, Color(0.85, 0.3, 0.2), 0.6), Vector3(0.0, 1.25, 0.11))
	lever.name = "Lever"
	node.add_child(lever)
	var lbl := _label3d("QUADRO DE ENERGIA", 26, 0.00125, Color(0.95, 0.8, 0.5, 0.85))
	lbl.position = Vector3(0.0, 1.72, 0.0)
	node.add_child(lbl)
	root.add_child(node)
	_breaker_node = node

func _update_blackout(delta: float) -> void:
	_ensure_breaker_visual()
	var target := 1.0 if _blackout_on() else 0.0
	if _blackout_k != target:
		_blackout_k = move_toward(_blackout_k, target, delta * 3.0)
		for l in _blackout_lights:
			var node: OmniLight3D = l["node"]
			if is_instance_valid(node):
				var emg := str(node.name).begins_with("Emergencia")
				node.light_energy = float(l["energy"]) * lerpf(1.0, 0.55 if emg else 0.10, _blackout_k)
		if _blackout_env != null:
			_blackout_env.ambient_light_energy = _blackout_ambient0 * lerpf(1.0, 0.5, _blackout_k)
	if _breaker_node != null:
		var lever := _breaker_node.get_node_or_null("Lever")
		if lever != null:
			var a := -0.7 if _blackout_k > 0.5 else 0.0
			lever.rotation.z = lerpf(lever.rotation.z, a, minf(1.0, delta * 8.0))

# ---------------------------------------------------------------------------
# Visual
# ---------------------------------------------------------------------------

func _update_visuals(delta: float) -> void:
	var t := _time
	# Portas (rotas reivindicadas pintam a folha com a cor de quem reivindicou)
	for d in snap.get("doors", []):
		var did := str(d["id"])
		var dn = world["door_nodes"].get(did)
		if dn == null:
			continue
		var target := 1.0 if bool(d["open"]) else 0.0
		dn["open"] = move_toward(float(dn["open"]), target, delta * 4.5)
		var e := ease(clampf(float(dn["open"]), 0.0, 1.0), 0.55)
		dn["hinge"].rotation.y = -PI * 0.5 * 0.94 * e
		dn["lock"].visible = bool(d["locked"])
		if _route_door_mats.has(did):
			var claim := int(d.get("claim", -1))
			var col: Color = ROUTE_BASE_COLORS.get(did, Color(0.5, 0.4, 0.3))
			if claim >= 0:
				col = CFG.PLAYER_COLORS[claim % CFG.PLAYER_COLORS.size()]
				if claim != local_pid:
					col = col.darkened(0.12)
			elif bool(d["open"]):
				col = Color(0.3, 0.9, 0.55)
			var rmat = _route_door_mats[did]
			if rmat is ShaderMaterial:
				rmat.set_shader_parameter("paint_color", col)
	# Rótulos flutuantes das rotas
	for did in _route_labels.keys():
		var sd := _door_snapshot(str(did))
		if sd.is_empty():
			continue
		var rlbl: Label3D = _route_labels[did]
		var letter := str(_route_letters.get(did, "?"))
		var rclaim := int(sd.get("claim", -1))
		var rtext := "%s · LIVRE" % letter
		var rcol := Color(0.55, 0.95, 0.7, 0.9)
		if rclaim >= 0:
			rcol = CFG.PLAYER_COLORS[rclaim % CFG.PLAYER_COLORS.size()]
			if rclaim == local_pid:
				if bool(sd["open"]):
					rtext = "%s · SUA · %ds" % [letter, int(ceil(float(sd.get("gate_left", 0.0))))]
				else:
					rtext = "%s · SUA · REABRIR" % letter
			else:
				rtext = "%s · %s" % [letter, _player_name(rclaim)]
		rlbl.text = rtext
		rlbl.modulate = rcol
	# Zonas de extração (4 rotas)
	for z in map_data["extraction"]:
		var zn = world["zone_nodes"].get(str(z["id"]))
		if zn == null:
			continue
		var zst := _door_snapshot(str(z["door"]))
		var open := bool(zst.get("open", false))
		var zclaim := int(zst.get("claim", -1))
		var zcol := Color(0.5, 0.2, 0.2)
		if zclaim == local_pid:
			zcol = CFG.PLAYER_COLORS[local_pid % CFG.PLAYER_COLORS.size()]
		elif zclaim >= 0:
			zcol = CFG.PLAYER_COLORS[zclaim % CFG.PLAYER_COLORS.size()].darkened(0.32)
		elif open:
			zcol = Color(0.22, 0.9, 0.5)
		var m: StandardMaterial3D = zn["mat"]
		m.albedo_color = zcol
		m.emission = zcol
		m.emission_energy_multiplier = (0.75 + 0.3 * sin(t * 4.0)) if open else 0.22
		var lbl: Label3D = zn["label"]
		lbl.modulate = Color(zcol.r, zcol.g, zcol.b, 0.95) if open else Color(1.0, 0.6, 0.55, 0.55)
	# Itens apoiados na superfície (y do snapshot + altura de repouso): sem
	# balanço, sem anel no chão. A etiqueta aparece só perto ou mirando.
	var it_lp := _local_player()
	var it_cand := ""
	if not it_lp.is_empty() and it_lp["mode"] == "free" and not bool(it_lp["hid"]) and not bool(it_lp["stun"]):
		var it_pick := _pick_item(it_lp)
		if not it_pick.is_empty():
			it_cand = str(it_pick["id"])
	var it_pos := Vector3(float(it_lp.get("x", 0.0)), 0.0, float(it_lp.get("z", 0.0)))
	var it_labels: bool = it_lp.is_empty() or not bool(it_lp.get("hid", false))
	var seen := {}
	for it in snap.get("items", []):
		var iid: String = str(it["id"])
		seen[iid] = true
		var it_type := str(it.get("type", "bottle"))
		var node = item_nodes.get(iid)
		if node == null:
			node = _make_item_node(it_type)
			world["root"].add_child(node)
			item_nodes[iid] = node
		elif str(node.get_meta("type", "")) != it_type:
			world["root"].remove_child(node)
			node.queue_free()
			node = _make_item_node(it_type)
			world["root"].add_child(node)
			item_nodes[iid] = node
		var ix := float(it["x"])
		var iz := float(it["z"])
		var iy := float(it.get("y", 0.0))
		var rest: Dictionary = ITEM_REST.get(it_type, ITEM_REST["bottle"])
		var active := iid == it_cand
		var dl := Geom.dxz2(it_pos.x, it_pos.z, ix, iz) if not it_lp.is_empty() else 99.0
		node.position = Vector3(ix, iy + float(rest["y"]), iz)
		node.rotation = rest["rot"]
		_style_item_node(node, active, dl, it_labels)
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
		var rig: Node3D = player_rigs[i]
		var a: Dictionary = player_anims[i]
		var is_local := int(ps["id"]) == local_pid
		var visible_now: bool = (ps["mode"] == "free" or ps["mode"] == "detained") and not bool(ps["hid"]) and not is_local
		rig.visible = visible_now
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
		a["air"] = air
		var dyaw := wrapf(target_yaw - float(a["yaw"]), -PI, PI)
		a["yaw"] = wrapf(float(a["yaw"]) + dyaw * minf(1.0, delta * 12.0), -PI, PI)
		rig.position = Vector3(px, py, pz)
		rig.rotation.y = float(a["yaw"])
		rig.set_state({
			"speed": float(a["speed"]),
			"run": bool(ps.get("run", false)) or float(a["speed"]) > 3.9,
			"crouch": bool(ps["crouch"]) and ps["mode"] == "free" and not air,
			"air": air,
			"vy": float(ps.get("vy", 0.0)),
			"stunned": bool(ps["stun"]),
			"detained": ps["mode"] == "detained",
			"hidden": bool(ps["hid"]),
		})
		rig.update(delta)
		var base: Color = CFG.PLAYER_COLORS[int(ps["id"]) % CFG.PLAYER_COLORS.size()]
		var label_text := "%s · DETIDO" % str(ps["name"]) if ps["mode"] == "detained" else str(ps["name"])
		if label_text != str(a["label"]):
			a["label"] = label_text
			rig.set_label(label_text, Color(1.0, 0.55, 0.3) if ps["mode"] == "detained" else base)
	# Vigia
	var g: Dictionary = snap.get("guard", {})
	if not g.is_empty() and guard_rig != null:
		_update_guard_visual(g, delta, t)
		# Áudio reativo: tensão + batimento pela proximidade do vigia.
		var lp := _local_player()
		if sfx != null:
			if lp.is_empty() or lp["mode"] == "escaped":
				sfx.set_guard_proximity(-1.0, false)
				sfx.set_tension(false)
			else:
				var gst := str(g.get("state", ""))
				var chasing := gst == "chase" or gst == "capture"
				var gd := Geom.dxz(Vector3(float(lp["x"]), 0.0, float(lp["z"])), Vector3(float(g["x"]), 0.0, float(g["z"])))
				sfx.set_guard_proximity(gd, chasing)
				var hidden_near := bool(lp.get("hid", false)) and gd <= 5.0
				sfx.set_tension(chasing or gst == "investigate" or gst == "search" or hidden_near)
	_update_blackout(delta)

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
	if guard_light != null:
		guard_light.visible = not gstun
		guard_light.light_energy = 2.2 if bool(g["imm"]) else 2.6
	var gstate := str(g["state"])
	var ind := "!" if (gstate == "chase" or gstate == "capture") else "?"
	if ind != str(a["indicator"]):
		a["indicator"] = ind
		guard_rig.set_indicator(ind, Color(1.0, 0.30, 0.24) if ind == "!" else Color(1.0, 0.86, 0.35))
		if ind == "!" and sfx != null:
			sfx.play_ui("alert", -4.0)
	guard_rig.set_state({
		"speed": float(a["speed"]),
		"run": gstate == "chase",
		"stunned": gstun,
		"guard_state": gstate,
	})
	guard_rig.update(delta)

# ---------------------------------------------------------------------------
# Viewmodel em primeira pessoa
# ---------------------------------------------------------------------------

func _vm_play(action: String) -> void:
	if viewmodel != null:
		viewmodel.play(action)

func _selected_item() -> String:
	var me := _local_player()
	if me.is_empty():
		return ""
	var inv: Array = me.get("inv", [])
	if inv.is_empty():
		return ""
	return str(inv[clampi(int(me.get("sel", 0)), 0, inv.size() - 1)])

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
		"cutter": _vm_play("swing")
		"shovel": _vm_play("swing")
		"bottle": _vm_play("throw")
		"key": _vm_play("door")
		"card": _vm_play("door")

var _vm_pid := -1

func _update_viewmodel(delta: float, me: Dictionary) -> void:
	if viewmodel == null:
		return
	if _vm_pid != local_pid:
		_vm_pid = local_pid
		viewmodel.setup(camera, local_pid)
	var vis: bool = not me.is_empty() and me["mode"] == "free" and not bool(me["hid"])
	var item := ""
	if vis:
		var inv: Array = me.get("inv", [])
		if not inv.is_empty():
			item = str(inv[clampi(int(me.get("sel", 0)), 0, inv.size() - 1)])
	viewmodel.set_state({
		"visible": vis,
		"item": item,
		"crouch": bool(me.get("crouch", false)),
		"speed": _cam_speed,
		"air": bool(me.get("air", false)),
	})
	viewmodel.update(delta)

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

	# FOV aumenta correndo (76 -> 82); dentro do esconderijo fecha um pouco (68).
	var fov_target := 82.0 if (can_bob and bool(me.get("run", false)) and _cam_speed > 1.0) else 76.0
	if hidden:
		fov_target = 68.0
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
	# Escondido: o sim já colocou o jogador no centro do esconderijo; a câmera fica
	# ali, à altura dos olhos, e o mouse gira a cabeça para olhar a sala.
	var ppos := Vector3(pos_x, 0.0, pos_z)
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

## Rota cujo portão/zona está ao alcance agora (para o painel de rotas abrir o detalhe).
func _route_focus_door(me: Dictionary) -> String:
	if me.is_empty() or str(me.get("mode", "free")) != "free":
		return ""
	var pos := Vector3(float(me["x"]), 0.0, float(me["z"]))
	for z in map_data["extraction"]:
		var did := str(z["door"])
		if door_defs.has(did):
			var box := MapDef.door_box(door_defs[did])
			if Geom.dist_to_box_xz(pos, box) <= 3.2:
				return did
		if pos.x >= float(z["x0"]) - 0.6 and pos.x <= float(z["x1"]) + 0.6 and pos.z >= float(z["z0"]) - 0.6 and pos.z <= float(z["z1"]) + 0.6:
			return did
	return ""

# ---------------------------------------------------------------------------
# Troféu/treino e dicas de primeira vez
# ---------------------------------------------------------------------------

func _build_tutorial_marker() -> void:
	_tut_marker = Node3D.new()
	_tut_marker.name = "TutorialMarker"
	world["root"].add_child(_tut_marker)
	var base: Color = Ui.COL_ACCENT
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.93
	tm.outer_radius = 1.0
	tm.rings = 40
	tm.ring_segments = 6
	ring.mesh = tm
	var rm := StandardMaterial3D.new()
	rm.albedo_color = Color(base.r, base.g, base.b, 0.85)
	rm.emission_enabled = true
	rm.emission = base
	rm.emission_energy_multiplier = 0.9
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring.material_override = rm
	ring.position.y = 0.06
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_tut_marker.add_child(ring)
	var beam := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.05
	cyl.bottom_radius = 0.6
	cyl.height = 4.6
	cyl.radial_segments = 16
	cyl.cap_top = false
	cyl.cap_bottom = false
	beam.mesh = cyl
	var bm := StandardMaterial3D.new()
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	bm.cull_mode = BaseMaterial3D.CULL_DISABLED
	bm.albedo_color = Color(base.r, base.g, base.b, 0.13)
	beam.material_override = bm
	beam.position.y = 2.3
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_tut_marker.add_child(beam)
	_tut_marker.visible = false

func _update_tutorial_ui() -> void:
	var obj: Dictionary = session.objective_info()
	hud.set_objective(int(obj["step"]), int(obj["total"]), str(obj["title"]), str(obj["body"]), true)
	if _tut_marker != null:
		var mk: Dictionary = session.marker_info()
		var on := bool(mk.get("valid", false))
		if _tut_marker.visible != on:
			_tut_marker.visible = on
		if on:
			var mp: Vector3 = mk["pos"]
			_tut_marker.position = Vector3(mp.x, 0.0, mp.z)
			_tut_marker.rotation.y = _time * 0.7

func _try_tip(id: String) -> void:
	if tutorial or hud == null or hud.tip_busy():
		return
	var text := str(Settings.TIP_TEXTS.get(id, ""))
	if text == "":
		return
	if Settings.claim_tip(id):
		hud.show_tip(id, text)

## Dicas contextuais de primeira vez (cada uma aparece só uma vez, uma por vez).
func _maybe_show_tip(me: Dictionary, prompt: String) -> void:
	if tutorial or hud == null or hud.tip_busy() or me.is_empty():
		return
	if prompt.begins_with("E  Pegar"):
		_try_tip("item")
		return
	if prompt.begins_with("TRANCADA"):
		_try_tip("locked")
		return
	if prompt.begins_with("E  Esconder"):
		_try_tip("hideout")
		return
	var inv: Array = me.get("inv", [])
	if not inv.is_empty():
		var sel := clampi(int(me.get("sel", 0)), 0, inv.size() - 1)
		if str(inv[sel]) == "bottle":
			_try_tip("bottle")
			return
	if float(me.get("stam", 1.0)) < 0.25:
		_try_tip("stamina")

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
		"objective": "",
	}
	if me.is_empty():
		return info
	var mode: String = str(me["mode"])
	var hidden: bool = bool(me["hid"])
	info["hidden"] = hidden
	info["spectator"] = mode == "escaped"
	var route_rows: Array = []
	for z in map_data["extraction"]:
		var rd := str(z["door"])
		var rst := _door_snapshot(rd)
		var rdef: Dictionary = door_defs.get(rd, {})
		route_rows.append({
			"id": str(z["id"]), "name": str(z["name"]), "door": rd, "tool": str(rdef.get("type", "")),
			"open": bool(rst.get("open", false)), "locked": bool(rst.get("locked", true)),
			"claim": int(rst.get("claim", -1)), "gate_left": float(rst.get("gate_left", 0.0)),
			"gate_max": float(rst.get("gate_max", CFG.GATE_WINDOW)), "gate_cd": float(rst.get("gate_cd", 0.0)),
		})
	info["routes"] = route_rows
	if state == "playing" and mode != "escaped" and mode != "detained" and not hidden:
		info["objective"] = _objective_text(me, route_rows)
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
	info["route_focus"] = _route_focus_door(me)
	if bool(me.get("stun", false)):
		info["status"] = "ATORDADO"
	elif bool(me.get("slow", false)):
		info["status"] = "CANSAÇO — movimentação reduzida"
	if float(me.get("esc", 0.0)) > 0.0:
		var prog2 := clampf(float(me["esc"]) / CFG.EXTRACT_TIME, 0.0, 1.0)
		info["progress"] = prog2
		info["progress_text"] = "Extraindo... %d%%" % int(prog2 * 100.0)
	return info

## Objetivo atual do jogador para o HUD: pegar ferramenta, ir até a rota da
## ferramenta carregada e SEGURAR E, ou extrair quando já tem rota reivindicada.
func _objective_text(me: Dictionary, route_rows: Array) -> String:
	if bool(me.get("hid", false)):
		return ""
	var inv: Array = me.get("inv", [])
	if inv.is_empty():
		return "Pegue uma ferramenta"
	for row in route_rows:
		if int(row.get("claim", -1)) == local_pid:
			if bool(row.get("open", false)):
				return "Extraia (%ds)" % int(ceil(float(row.get("gate_left", 0.0))))
			return "Volte ao seu portão e SEGURE E"
	var want := _selected_tool(me)
	var px := float(me.get("x", 0.0))
	var pz := float(me.get("z", 0.0))
	var best_name := ""
	var best_d := INF
	for z in map_data["extraction"]:
		var did := str(z["door"])
		var st := _door_snapshot(did)
		var cl := int(st.get("claim", -1))
		if cl >= 0 and cl != local_pid:
			continue
		if want != "" and str(door_defs.get(did, {}).get("type", "")) != want:
			continue
		var cx := (float(z["x0"]) + float(z["x1"])) * 0.5
		var cz := (float(z["z0"]) + float(z["z1"])) * 0.5
		var d := Geom.dxz2(px, pz, cx, cz)
		if d < best_d:
			best_d = d
			best_name = str(z["name"])
	if best_name == "":
		var z0: Dictionary = map_data["extraction"][0]
		best_name = str(z0["name"])
	return "Vá até %s e SEGURE E" % best_name

## Ferramenta de rota selecionada agora ("" se a seleção não é chave/alicete/pé de cabra).
func _selected_tool(me: Dictionary) -> String:
	var inv: Array = me.get("inv", [])
	if inv.is_empty():
		return ""
	var item := str(inv[clampi(int(me.get("sel", 0)), 0, inv.size() - 1)])
	return item if TOOL_HOLD.has(item) else ""

func _compute_prompt(me: Dictionary) -> String:
	if me["mode"] != "free" or bool(me["stun"]):
		return ""
	if bool(me["hid"]):
		return "E  Sair do esconderijo"
	var pos := Vector3(float(me["x"]), 0.0, float(me["z"]))
	# Zona de extração: perto do portão o prompt do portão decide (segurar E).
	for z in map_data["extraction"]:
		if pos.x >= float(z["x0"]) and pos.x <= float(z["x1"]) and pos.z >= float(z["z0"]) and pos.z <= float(z["z1"]):
			var zdid := str(z["door"])
			var st := _door_snapshot(zdid)
			if st.is_empty():
				continue
			var zclaim := int(st.get("claim", -1))
			var zopen := bool(st.get("open", false))
			var near_door := false
			if door_defs.has(zdid):
				near_door = Geom.dist_to_box_xz(pos, MapDef.door_box(door_defs[zdid])) <= 2.4
			if zclaim < 0:
				if near_door:
					break
				return "ROTA FECHADA — selecione a ferramenta [1/2/3] e SEGURE E no portão"
			if zclaim >= 0 and zclaim != local_pid:
				if zopen and near_door:
					break
				return "REIVINDICADO POR %s" % _player_name(zclaim)
			break
	# Item mais próximo (ou o que está mirando, até 3 m)
	var best_item := _pick_item(me)
	if not best_item.is_empty():
		return "E  Pegar %s" % str(CFG.ITEM_NAMES.get(best_item["type"], best_item["type"]))
	# Quadro de energia (disjuntor) no corredor.
	if _has_blackout():
		var bpos := _breaker_pos()
		if bpos.x < INF and Geom.dxz2(pos.x, pos.z, bpos.x, bpos.z) <= BREAKER_RANGE:
			if _blackout_on():
				return "LUZES FORA — a energia volta em %ds" % int(ceil(_blackout_left()))
			return "E  SEGURE — desligar o quadro (%s)" % _secs_text(_breaker_hold_secs())
	# Armário do vigia: recupera itens confiscados.
	if _has_cabinet() and not _cabinet_items().is_empty():
		var cpos := _cabinet_pos()
		if cpos.x < INF and Geom.dxz2(pos.x, pos.z, cpos.x, cpos.z) <= CABINET_RANGE:
			return "E  SEGURE — pegar item do armário"
	# Porta mais próxima: 2,4 m para sabotar rota aberta de outro; 2,1 m no resto.
	var best_door := ""
	var best_dd := 99.0
	for did in door_defs.keys():
		var dd: Dictionary = door_defs[did]
		var box := MapDef.door_box(dd)
		var dist := Geom.dist_to_box_xz(pos, box)
		var limit := 2.4 if _is_rival_open_route(str(did)) else 2.1
		if dist <= limit and dist < best_dd:
			best_dd = dist
			best_door = did
	if best_door != "":
		return _door_prompt(best_door)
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

## Rota aberta reivindicada por outro jogador (alvo de sabotagem segurando E).
func _is_rival_open_route(door_id: String) -> bool:
	var st := _door_snapshot(door_id)
	var claim := int(st.get("claim", -1))
	return bool(st.get("open", false)) and claim >= 0 and claim != local_pid

func _secs_text(secs: float) -> String:
	return ("%.1f s" % secs).replace(".", ",")

## Duração do canal por ferramenta: usa o GameConfig quando ele já traz o
## contrato novo (v0.7) e cai nas constantes locais quando ainda está no antigo.
func _hold_secs_for(tool: String) -> float:
	var local := float(TOOL_HOLD.get(tool, 4.5))
	var cfg_v := 0.0
	match tool:
		"key": cfg_v = float(CFG.TOOL_HOLD_KEY)
		"cutter": cfg_v = float(CFG.TOOL_HOLD_CUTTER)
		"crowbar": cfg_v = float(CFG.TOOL_HOLD_CROWBAR)
		"card": cfg_v = float(CFG.TOOL_HOLD_CARD)
		"shovel": cfg_v = float(CFG.TOOL_HOLD_SHOVEL)
	return maxf(local, cfg_v) if cfg_v > 0.0 else local

func _hold_secs(tool: String) -> String:
	return _secs_text(_hold_secs_for(tool))

func _blackout_left() -> float:
	return maxf(0.0, float(snap.get("blackout_left", 0.0)))

func _blackout_on() -> bool:
	return _blackout_left() > 0.0

## O blecaute/quadro só existe quando o sim expõe o recurso (blackout_left no
## snapshot ou o quadro nos dados do mapa); sem ele a UI mantém o fluxo antigo.
func _has_blackout() -> bool:
	return snap.has("blackout_left") or map_data.has("breaker") or snap.has("breaker")

func _as_vec3(v) -> Vector3:
	if v is Vector3:
		return v
	if v is Array:
		if v.size() >= 3:
			return Vector3(float(v[0]), float(v[1]), float(v[2]))
		if v.size() >= 2:
			return Vector3(float(v[0]), 0.0, float(v[1]))
	return Vector3.ZERO

func _pos_from_src(src) -> Variant:
	if src is Vector3:
		return src
	if src is Dictionary:
		if src.has("pos"):
			return _as_vec3(src["pos"])
		if src.has("x") or src.has("z"):
			return Vector3(float(src.get("x", 0.0)), 0.0, float(src.get("z", 0.0)))
	if src is Array and src.size() >= 2:
		return _as_vec3(src)
	return null

## Posição do quadro de energia (disjuntor): mapa/snapshot; fallback da escola.
func _breaker_pos() -> Vector3:
	if not _has_blackout():
		return Vector3(INF, 0.0, INF)
	var p = _pos_from_src(snap.get("breaker", map_data.get("breaker", null)))
	if p != null:
		return p
	if _breaker_node != null and is_instance_valid(_breaker_node) and _breaker_node.is_inside_tree():
		var gp := _breaker_node.global_position
		return Vector3(gp.x, 0.0, gp.z)
	if _map_id() == EscolaBuilder.MAP_ID:
		return BREAKER_FALLBACK
	return Vector3(INF, 0.0, INF)

func _has_cabinet() -> bool:
	return snap.has("cabinet") or map_data.has("cabinet")

func _cabinet_items() -> Array:
	var arr = snap.get("cabinet", [])
	return arr if arr is Array else []

## Posição do armário do vigia: mapa/snapshot; fallback da escola.
func _cabinet_pos() -> Vector3:
	var src = map_data.get("cabinet", null)
	if src == null:
		src = snap.get("cabinet_pos", null)
	if src == null:
		var c = snap.get("cabinet", null)
		if c is Dictionary or c is Vector3:
			src = c
	var p = _pos_from_src(src)
	if p != null:
		return p
	if _map_id() == EscolaBuilder.MAP_ID:
		return CABINET_FALLBACK
	return Vector3(INF, 0.0, INF)

func _fugitive_count() -> int:
	return maxi(CFG.PLAYER_COUNT, snap.get("players", []).size())

func _breaker_hold_secs() -> float:
	return BREAKER_HOLD

func _pick_item(me: Dictionary) -> Dictionary:
	var pos := Vector3(float(me["x"]), 0.0, float(me["z"]))
	var me_yaw := float(me.get("yaw", 0.0))
	var best: Dictionary = {}
	var best_s := INF
	for it in snap.get("items", []):
		var sc := MatchSim.item_pick_score(pos, me_yaw, float(it["x"]), float(it["z"]))
		if sc < best_s:
			best_s = sc
			best = it
	return best

func _style_item_node(node: Node3D, active: bool, dist: float, labels_on: bool = true) -> void:
	var tag := node.get_node_or_null("Tag") as Label3D
	if tag != null:
		tag.visible = labels_on and (active or dist < 4.6)

func _door_prompt(door_id: String) -> String:
	var def: Dictionary = door_defs[door_id]
	var st := _door_snapshot(door_id)
	var claim := int(st.get("claim", -1))
	var open_now := bool(st.get("open", false))
	var tool := str(def.get("type", ""))
	if claim >= 0:
		if claim != local_pid:
			if open_now:
				return "E  SEGURE — puxar o alarme (%s)" % _secs_text(SABOTAGE_SECS)
			return "REIVINDICADO POR %s" % _player_name(claim)
		if open_now:
			return "ROTA SUA — extraia agora (%ds)" % int(ceil(float(st.get("gate_left", 0.0))))
		var cd := float(st.get("gate_cd", 0.0))
		if cd > 0.0:
			return "ROTA SUA — reabre em %ds" % int(ceil(cd))
		if _has_blackout() and not _blackout_on():
			return "SEM ENERGIA — desligue o quadro"
		return "E  SEGURE — reabrir %s (%s)" % [str(def["name"]), _hold_secs(tool)]
	if bool(st.get("locked", false)):
		if _selected_tool(_local_player()) == tool:
			if _has_blackout() and not _blackout_on():
				return "SEM ENERGIA — desligue o quadro"
			return "E  SEGURE — %s %s (%s)" % [str(TOOL_VERB.get(tool, "abrir")), str(def["name"]), _hold_secs(tool)]
		if tool == "crowbar":
			return "TRANCADA — selecione o Pé de Cabra [1/2/3] e SEGURE E"
		if tool == "key":
			return "TRANCADA — selecione a Chave do Portão [1/2/3] e SEGURE E"
		if tool == "cutter":
			return "TRANCADA — selecione o Alicate de Corte [1/2/3] e SEGURE E"
	return ("E  Fechar %s" if open_now else "E  Abrir %s") % str(def["name"])

# ---------------------------------------------------------------------------
# Resultado
# ---------------------------------------------------------------------------

func _show_result() -> void:
	state = "finished"
	_release_mouse()
	session.set_paused(true)
	if tutorial:
		Settings.mark_tutorial_done()
		hud.show_result({
			"title": "TREINO CONCLUÍDO",
			"color": Ui.COL_ACCENT,
			"subtitle": "Você pegou a chave, reivindicou a rota e extraiu. Agora é só repetir na partida de verdade.",
			"score": "Modo: treino guiado",
			"can_restart": true,
			"restart_text": "Continuar no bairro",
			"menu_text": "Menu principal",
			"recap": session.recap(),
		})
		if sfx != null:
			sfx.play_ui("win", -4.0)
		return
	var winner := int(snap.get("winner", -1))
	var reason := str(snap.get("reason", ""))
	var total := _fugitive_count()
	var me := _local_player()
	var i_escaped := (not me.is_empty() and str(me.get("mode", "")) == "escaped") or _escape_order.has(local_pid)
	var my_order := _escape_order.find(local_pid) + 1
	var title := "FIM DE PARTIDA"
	var color: Color = Ui.COL_ACCENT
	var sub := ""
	if i_escaped:
		title = "VOCÊ ESCAPOU!"
		color = Ui.COL_OK
		sub = "Você escapou — %dº de %d" % [maxi(my_order, 1), total]
		if reason == "time":
			sub += "\nO tempo acabou para quem ficou."
	elif reason == "all_escaped":
		title = "FIM DE PARTIDA"
		color = Ui.COL_ACCENT
		sub = "Os outros fugitivos escaparam antes de você."
		if winner >= 0 and winner != local_pid:
			var wn_ord := _escape_order.find(winner) + 1
			sub = "%s escapou (%dº) — você ficou na escola." % [_player_name(winner), maxi(wn_ord, 1)]
	elif reason == "extraction" and winner >= 0 and winner != local_pid:
		title = "FIM DE PARTIDA"
		color = Ui.COL_ACCENT
		sub = "%s escapou (1º) — a partida terminou." % _player_name(winner)
	else:
		title = "O TEMPO ACABOU"
		color = Ui.COL_ACCENT
		sub = "O tempo acabou e você não escapou."
		var esc_n := 0
		for p in snap.get("players", []):
			if str(p.get("mode", "")) == "escaped":
				esc_n += 1
		if esc_n > 0:
			sub = "O tempo acabou — %d de %d fugitivos escaparam." % [esc_n, total]
	var can_restart := true
	var menu_text := "Menu principal"
	if is_online:
		can_restart = session.is_host()
		menu_text = "Sair da sala"
		if not can_restart:
			sub += "
Aguardando o anfitrião iniciar outra partida (ou saia para o menu)."
	var result_data := {
		"title": title, "color": color, "subtitle": sub,
		"score": "Modo: cada um por si · %d fugitivos" % total,
		"can_restart": can_restart, "menu_text": menu_text,
	}
	if not _coins_awarded:
		_coins_awarded = true
		var reward := 20 if i_escaped else 4
		var prof: Variant = _profile()
		if prof != null and prof.has_method("add_coins"):
			prof.add_coins(reward)
			result_data["coins"] = reward
	hud.show_result(result_data)
	if i_escaped:
		sfx.play_ui("win", -4.0)
	else:
		sfx.play_ui("lose", -4.0)
