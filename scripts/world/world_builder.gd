extends RefCounted
## Constrói o cenário graybox a partir dos dados do MapDef.
## Toda a colisão é lógica (na simulação); aqui só existem nós visuais.

const MapDef = preload("res://scripts/core/map_def.gd")

const COL_FLOOR := Color(0.085, 0.09, 0.105)
const COL_WALL := Color(0.40, 0.42, 0.47)
const COL_BUILDING := Color(0.22, 0.24, 0.29)
const COL_BOOTH := Color(0.46, 0.40, 0.31)
const COL_HIDEOUT := Color(0.58, 0.47, 0.20)
const COL_DOOR_NORMAL := Color(0.38, 0.52, 0.66)
const COL_DOOR_CROWBAR := Color(0.85, 0.48, 0.17)
const COL_DOOR_KEY := Color(0.80, 0.25, 0.28)
const COL_LOCK := Color(0.95, 0.82, 0.30)
const COL_ZONE_OPEN := Color(0.25, 0.90, 0.50)
const COL_ZONE_CLOSED := Color(0.55, 0.22, 0.22)
const COL_DETAIN := Color(0.95, 0.80, 0.30)

static func _mat(color: Color, emission: float = 0.0, rough: float = 0.9) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = 0.0
	if emission > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = emission
	return m

static func _add_box(parent: Node3D, center: Vector3, size: Vector3, mat: Material, node_name: String = "") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = center
	if node_name != "":
		mi.name = node_name
	parent.add_child(mi)
	return mi

static func _add_label(parent: Node3D, text: String, pos: Vector3, size: int = 48, pixel: float = 0.011, color: Color = Color(0.88, 0.9, 0.95, 0.62)) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.pixel_size = pixel
	l.modulate = color
	l.outline_size = 10
	l.outline_modulate = Color(0.02, 0.02, 0.03, 0.85)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = false
	l.position = pos
	l.shaded = true
	l.double_sided = true
	parent.add_child(l)
	return l

static func build(map: Dictionary) -> Dictionary:
	var root := Node3D.new()
	root.name = "World"

	# ---------------- Ambiente e luz ----------------
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.035, 0.055, 0.13)
	sky_mat.sky_horizon_color = Color(0.32, 0.27, 0.30)
	sky_mat.ground_bottom_color = Color(0.03, 0.03, 0.04)
	sky_mat.ground_horizon_color = Color(0.26, 0.22, 0.24)
	sky_mat.sky_energy_multiplier = 0.75
	sky_mat.sun_angle_max = 8.0
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 1.0
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.fog_enabled = true
	env.fog_light_color = Color(0.15, 0.16, 0.23)
	env.fog_density = 0.0055
	env.fog_sky_affect = 0.35
	var we := WorldEnvironment.new()
	we.name = "Environment"
	we.environment = env
	root.add_child(we)

	var moon := DirectionalLight3D.new()
	moon.name = "MoonLight"
	moon.rotation_degrees = Vector3(-54.0, -34.0, 0.0)
	moon.light_color = Color(0.70, 0.79, 1.0)
	moon.light_energy = 0.95
	moon.shadow_enabled = true
	moon.directional_shadow_max_distance = 75.0
	moon.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	root.add_child(moon)

	# ---------------- Chão e áreas ----------------
	var mat_floor := _mat(COL_FLOOR, 0.0, 1.0)
	_add_box(root, Vector3(0.0, -0.25, 0.0), Vector3(68.0, 0.5, 60.0), mat_floor, "Ground")
	for a in map["areas"]:
		var x0: float = a["x0"]
		var x1: float = a["x1"]
		var z0: float = a["z0"]
		var z1: float = a["z1"]
		var mat_area := _mat(a["color"], 0.0, 0.95)
		_add_box(root, Vector3((x0 + x1) * 0.5, 0.012, (z0 + z1) * 0.5), Vector3(x1 - x0, 0.03, z1 - z0), mat_area)
		_add_label(root, str(a["name"]).to_upper(), Vector3((x0 + x1) * 0.5, 3.4, (z0 + z1) * 0.5), 40, 0.014, Color(0.85, 0.88, 0.94, 0.50))

	# ---------------- Paredes, blocos e esconderijos ----------------
	var mat_wall := _mat(COL_WALL, 0.0, 0.95)
	var mat_building := _mat(COL_BUILDING, 0.0, 1.0)
	var mat_booth := _mat(COL_BOOTH, 0.0, 0.8)
	var mat_hideout := _mat(COL_HIDEOUT, 0.15, 0.7)
	var hideout_nodes: Dictionary = {}
	for b in map["boxes"]:
		var kind: String = b["kind"]
		var cx: float = (float(b["x0"]) + float(b["x1"])) * 0.5
		var cz: float = (float(b["z0"]) + float(b["z1"])) * 0.5
		var sx: float = float(b["x1"]) - float(b["x0"])
		var sz: float = float(b["z1"]) - float(b["z0"])
		var h: float = b["h"]
		var y0: float = b.get("y0", 0.0)
		var mat: Material = mat_wall
		match kind:
			"building":
				mat = mat_building
			"booth":
				mat = mat_booth
			"hideout":
				mat = mat_hideout
				var node := _add_box(root, Vector3(cx, y0 + h * 0.5, cz), Vector3(sx, h, sz), mat)
				# Faixa no topo para destacar o esconderijo.
				_add_box(node, Vector3(0.0, h * 0.5 + 0.03, 0.0), Vector3(sx * 0.8, 0.06, sz * 0.8), _mat(Color(1.0, 0.85, 0.35), 0.6, 0.5))
				hideout_nodes[b["id"]] = node
				continue
			_:
				mat = mat_wall
		_add_box(root, Vector3(cx, y0 + h * 0.5, cz), Vector3(sx, h, sz), mat)

	# ---------------- Portas ----------------
	var door_mats := {
		"normal": _mat(COL_DOOR_NORMAL, 0.0, 0.7),
		"crowbar": _mat(COL_DOOR_CROWBAR, 0.0, 0.7),
		"key": _mat(COL_DOOR_KEY, 0.0, 0.7),
	}
	var lock_mat := _mat(COL_LOCK, 0.6, 0.4)
	var door_nodes: Dictionary = {}
	for d in map["doors"]:
		var w: float = d["w"]
		var h: float = d["h"]
		var droot := Node3D.new()
		droot.name = "Door_" + str(d["id"])
		droot.position = Vector3(d["x"], 0.0, d["z"])
		if d["axis"] == "z":
			droot.rotation.y = PI * 0.5
		root.add_child(droot)
		var hinge := Node3D.new()
		hinge.name = "Hinge"
		hinge.position = Vector3(-w * 0.5, 0.0, 0.0)
		droot.add_child(hinge)
		var mat: Material = door_mats.get(d["type"], door_mats["normal"])
		var leaf := _add_box(hinge, Vector3(w * 0.5, h * 0.5, 0.0), Vector3(w - 0.06, h - 0.04, 0.12), mat, "Leaf")
		var lock := _add_box(leaf, Vector3(w * 0.5 - 0.28, 0.0, 0.09), Vector3(0.16, 0.2, 0.06), lock_mat, "Lock")
		door_nodes[d["id"]] = {"root": droot, "hinge": hinge, "leaf": leaf, "lock": lock, "open": 0.0, "type": d["type"]}

	# ---------------- Zonas de extração e posto ----------------
	var zone_nodes: Dictionary = {}
	for z in map["extraction"]:
		var cx2: float = (float(z["x0"]) + float(z["x1"])) * 0.5
		var cz2: float = (float(z["z0"]) + float(z["z1"])) * 0.5
		var sx2: float = float(z["x1"]) - float(z["x0"])
		var sz2: float = float(z["z1"]) - float(z["z0"])
		var zmat := _mat(COL_ZONE_CLOSED, 0.35, 0.5)
		_add_box(root, Vector3(cx2, 0.05, cz2), Vector3(sx2, 0.06, sz2), zmat)
		var lbl := _add_label(root, "SAÍDA " + str(z["id"]), Vector3(cx2, 2.2, cz2), 44, 0.012, Color(1.0, 0.85, 0.5, 0.75))
		zone_nodes[z["id"]] = {"mat": zmat, "label": lbl, "door": z["door"]}

	var det: Vector3 = map["detain"]
	var det_mat := _mat(COL_DETAIN, 0.3, 0.6)
	_add_box(root, Vector3(det.x, 0.04, det.z), Vector3(1.2, 0.05, 1.2), det_mat)
	_add_label(root, "POSTO DO VIGIA", Vector3(det.x, 2.3, det.z), 36, 0.010, Color(1.0, 0.85, 0.45, 0.7))

	return {
		"root": root,
		"door_nodes": door_nodes,
		"hideout_nodes": hideout_nodes,
		"zone_nodes": zone_nodes,
		"door_mats": door_mats,
	}
