extends RefCounted
## Constrói o cenário visual a partir dos dados do MapDef.
## Toda a colisão é lógica (na simulação); aqui só existem nós visuais.
## Os materiais usam shaders procedurais (sem assets externos) e o cenário é
## decorado com postes de luz, placas, caixas, barris e sacos de lixo.

const MapDef = preload("res://scripts/core/map_def.gd")

const SHADER_ASPHALT := "res://scripts/world/shaders/asphalt.gdshader"
const SHADER_BRICK := "res://scripts/world/shaders/brick.gdshader"
const SHADER_CONCRETE := "res://scripts/world/shaders/concrete.gdshader"
const SHADER_WOOD := "res://scripts/world/shaders/wood.gdshader"
const SHADER_METAL := "res://scripts/world/shaders/metal.gdshader"
const SHADER_DIRT := "res://scripts/world/shaders/dirt.gdshader"
const SHADER_FLOOR := "res://scripts/world/shaders/interior_floor.gdshader"
const FONT_BOLD_PATH := "res://assets/fonts/ChakraPetch-Bold.ttf"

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

static var _sign_font: Font = null
static var _sign_font_checked := false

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

static func _shader_mat(path: String, params: Dictionary = {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(path)
	for k in params:
		m.set_shader_parameter(k, params[k])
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

static func _add_cylinder(parent: Node3D, center: Vector3, radius: float, height: float, mat: Material, rot: Vector3 = Vector3.ZERO, node_name: String = "") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 12
	mesh.rings = 2
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = center
	mi.rotation = rot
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

static func _get_sign_font() -> Font:
	if not _sign_font_checked:
		_sign_font_checked = true
		if ResourceLoader.exists(FONT_BOLD_PATH):
			var f = load(FONT_BOLD_PATH)
			if f is Font:
				_sign_font = f
	return _sign_font

# ---------------------------------------------------------------------------
# Ambiente e luz
# ---------------------------------------------------------------------------

static func _build_environment(root: Node3D) -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.018, 0.032, 0.10)
	sky_mat.sky_horizon_color = Color(0.33, 0.20, 0.34)
	sky_mat.ground_bottom_color = Color(0.025, 0.025, 0.04)
	sky_mat.ground_horizon_color = Color(0.22, 0.15, 0.23)
	sky_mat.sky_energy_multiplier = 1.0
	sky_mat.sky_curve = 0.12
	sky_mat.ground_curve = 0.07
	sky_mat.sun_angle_max = 10.0
	sky_mat.sun_curve = 0.08
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_color = Color(0.34, 0.40, 0.62)
	env.ambient_light_energy = 1.15
	env.ambient_light_sky_contribution = 0.72
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.fog_enabled = true
	env.fog_light_color = Color(0.15, 0.17, 0.29)
	env.fog_density = 0.0065
	env.fog_sky_affect = 0.35
	var we := WorldEnvironment.new()
	we.name = "Environment"
	we.environment = env
	root.add_child(we)

	var moon := DirectionalLight3D.new()
	moon.name = "MoonLight"
	moon.rotation_degrees = Vector3(-52.0, -38.0, 0.0)
	moon.light_color = Color(0.68, 0.78, 1.0)
	moon.light_energy = 1.15
	moon.shadow_enabled = true
	moon.directional_shadow_max_distance = 80.0
	moon.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	moon.directional_shadow_blend_splits = true
	root.add_child(moon)

# ---------------------------------------------------------------------------
# Materiais
# ---------------------------------------------------------------------------

static func _build_materials() -> Dictionary:
	var mats := {}
	mats["ground"] = _shader_mat(SHADER_ASPHALT, {
		"base_color": Color(0.10, 0.105, 0.13), "lane_strength": 0.0, "wetness": 0.45,
	})
	mats["asphalt_lane"] = _shader_mat(SHADER_ASPHALT, {
		"base_color": Color(0.125, 0.13, 0.16), "lane_strength": 0.9, "wetness": 0.5,
	})
	mats["asphalt_plain"] = _shader_mat(SHADER_ASPHALT, {
		"base_color": Color(0.13, 0.135, 0.165), "lane_strength": 0.0, "wetness": 0.35,
	})
	mats["dirt"] = _shader_mat(SHADER_DIRT, {
		"base_color": Color(0.28, 0.255, 0.19), "moss_amount": 0.45,
	})
	mats["wall"] = _shader_mat(SHADER_BRICK, {
		"brick_color": Color(0.37, 0.315, 0.32), "mortar_color": Color(0.10, 0.10, 0.125),
		"brick_size": Vector2(0.62, 0.21), "wear": 0.55,
	})
	mats["building"] = _shader_mat(SHADER_CONCRETE, {
		"base_color": Color(0.215, 0.235, 0.29), "panel_size": Vector2(2.6, 2.5),
	})
	mats["booth"] = _shader_mat(SHADER_METAL, {
		"base_color": Color(0.32, 0.40, 0.49), "rib_density": 26.0, "rib_depth": 0.42, "rust": 0.3,
	})
	mats["hideout"] = _shader_mat(SHADER_METAL, {
		"base_color": Color(0.74, 0.55, 0.16), "rib_density": 22.0, "rib_depth": 0.28,
		"rust": 0.18, "brightness": 1.05, "emission_boost": 0.35,
	})
	mats["hideout_stripe"] = _mat(Color(1.0, 0.85, 0.35), 1.1, 0.45)
	mats["lock"] = _mat(COL_LOCK, 0.9, 0.35)
	mats["crate"] = _shader_mat(SHADER_WOOD, {
		"paint_color": Color(0.40, 0.28, 0.16), "wood_color": Color(0.25, 0.17, 0.10),
		"plank_width": 0.19, "plank_gap": 0.075, "grain_scale": 3.2, "wear": 0.85,
	})
	mats["crate_dark"] = _shader_mat(SHADER_WOOD, {
		"paint_color": Color(0.20, 0.14, 0.09), "wood_color": Color(0.14, 0.10, 0.07),
		"plank_width": 0.4, "plank_gap": 0.02, "grain_scale": 3.2, "wear": 0.5,
	})
	mats["barrel_blue"] = _shader_mat(SHADER_METAL, {
		"base_color": Color(0.14, 0.28, 0.40), "rib_density": 9.0, "rib_depth": 0.0,
		"rust": 0.5, "brightness": 1.05,
	})
	mats["barrel_rust"] = _shader_mat(SHADER_METAL, {
		"base_color": Color(0.46, 0.20, 0.11), "rib_density": 9.0, "rib_depth": 0.0,
		"rust": 0.65, "brightness": 1.0,
	})
	mats["metal_ring"] = _shader_mat(SHADER_METAL, {
		"base_color": Color(0.10, 0.115, 0.14), "rib_density": 4.0, "rib_depth": 0.0,
		"rust": 0.5, "brightness": 1.0,
	})
	mats["metal_pole"] = _shader_mat(SHADER_METAL, {
		"base_color": Color(0.09, 0.105, 0.13), "rib_density": 4.0, "rib_depth": 0.0,
		"rust": 0.25, "brightness": 1.0,
	})
	mats["lamp_head"] = _mat(Color(1.0, 0.80, 0.48), 2.8, 0.4)
	mats["trash"] = _mat(Color(0.03, 0.033, 0.042), 0.0, 0.28)
	mats["sign"] = _shader_mat(SHADER_METAL, {
		"base_color": Color(0.07, 0.085, 0.11), "rib_density": 8.0, "rib_depth": 0.15, "rust": 0.12,
	})
	return mats

# ---------------------------------------------------------------------------
# Decoração (tudo visual, sem colisão)
# ---------------------------------------------------------------------------

static func _add_lamp_post(root: Node3D, base: Vector3, head_offset: Vector3, mats: Dictionary) -> OmniLight3D:
	var post := Node3D.new()
	post.name = "LampPost"
	post.position = base
	root.add_child(post)

	_add_cylinder(post, Vector3(0.0, 2.2, 0.0), 0.07, 4.4, mats["metal_pole"])
	_add_cylinder(post, Vector3(0.0, 0.22, 0.0), 0.16, 0.44, mats["metal_pole"])

	var along_x := absf(head_offset.x) > absf(head_offset.z)
	if along_x:
		_add_box(post, Vector3(head_offset.x * 0.5, 4.34, 0.0), Vector3(absf(head_offset.x) + 0.12, 0.07, 0.07), mats["metal_pole"])
		_add_box(post, Vector3(head_offset.x, 4.3, 0.0), Vector3(0.46, 0.12, 0.26), mats["lamp_head"])
	else:
		_add_box(post, Vector3(0.0, 4.34, head_offset.z * 0.5), Vector3(0.07, 0.07, absf(head_offset.z) + 0.12), mats["metal_pole"])
		_add_box(post, Vector3(0.0, 4.3, head_offset.z), Vector3(0.26, 0.12, 0.46), mats["lamp_head"])

	var light := OmniLight3D.new()
	light.name = "LampLight"
	light.position = Vector3(head_offset.x, 4.0, head_offset.z)
	light.light_color = Color(1.0, 0.74, 0.42)
	light.light_energy = 3.2
	light.omni_range = 12.5
	light.omni_attenuation = 1.25
	light.light_specular = 0.35
	light.shadow_enabled = false
	post.add_child(light)
	return light

static func _add_crate(root: Node3D, pos: Vector3, size: float, yaw_deg: float, mats: Dictionary) -> void:
	var holder := Node3D.new()
	holder.name = "Crate"
	holder.position = pos
	holder.rotation_degrees.y = yaw_deg
	root.add_child(holder)
	_add_box(holder, Vector3(0.0, size * 0.5, 0.0), Vector3(size, size, size), mats["crate"])
	# Cintas escuras nas laterais.
	for sx in [-0.32, 0.32]:
		_add_box(holder, Vector3(size * sx, size * 0.5, 0.0), Vector3(size * 0.11, size + 0.02, size + 0.025), mats["crate_dark"])

static func _add_barrel(root: Node3D, pos: Vector3, yaw_deg: float, body_mat: Material, mats: Dictionary) -> void:
	var holder := Node3D.new()
	holder.name = "Barrel"
	holder.position = pos
	holder.rotation_degrees.y = yaw_deg
	root.add_child(holder)
	var r := 0.32
	var h := 0.92
	_add_cylinder(holder, Vector3(0.0, h * 0.5, 0.0), r, h, body_mat)
	_add_cylinder(holder, Vector3(0.0, h * 0.27, 0.0), r + 0.022, 0.055, mats["metal_ring"])
	_add_cylinder(holder, Vector3(0.0, h * 0.73, 0.0), r + 0.022, 0.055, mats["metal_ring"])
	_add_cylinder(holder, Vector3(0.0, h + 0.005, 0.0), r * 0.88, 0.02, mats["metal_ring"])

static func _add_trash_bags(root: Node3D, pos: Vector3, yaw_deg: float, mats: Dictionary) -> void:
	var holder := Node3D.new()
	holder.name = "TrashBags"
	holder.position = pos
	holder.rotation_degrees.y = yaw_deg
	root.add_child(holder)
	var offsets := [Vector3(0.0, 0.27, 0.0), Vector3(0.38, 0.22, 0.14), Vector3(-0.26, 0.20, 0.26)]
	var scales := [1.0, 0.82, 0.68]
	for i in offsets.size():
		var mesh := SphereMesh.new()
		mesh.radius = 0.36
		mesh.height = 0.62
		mesh.radial_segments = 12
		mesh.rings = 6
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = mats["trash"]
		mi.position = offsets[i]
		mi.scale = Vector3(scales[i], scales[i] * 0.95, scales[i] * 0.9)
		mi.rotation.y = float(i) * 1.31
		holder.add_child(mi)
	# Nó do saco maior.
	_add_cylinder(holder, Vector3(0.0, 0.58, 0.0), 0.06, 0.12, mats["trash"])

static func _add_sign(root: Node3D, key: String, text: String, pos: Vector3, yaw_deg: float, width: float, accent: Color, mats: Dictionary) -> void:
	var holder := Node3D.new()
	holder.name = "Sign_" + key
	holder.position = pos
	holder.rotation_degrees.y = yaw_deg
	root.add_child(holder)
	_add_box(holder, Vector3.ZERO, Vector3(width, 0.56, 0.09), mats["sign"])
	_add_box(holder, Vector3(0.0, -0.245, 0.012), Vector3(width, 0.055, 0.10), _mat(accent, 0.9, 0.4))
	for sx in [-0.36, 0.36]:
		_add_box(holder, Vector3(width * sx, 0.34, -0.035), Vector3(0.07, 0.14, 0.07), mats["sign"])
	var l := Label3D.new()
	l.name = "Text"
	l.text = text
	l.font_size = 64
	l.pixel_size = 0.0052
	var f := _get_sign_font()
	if f != null:
		l.font = f
	l.modulate = Color(0.95, 0.96, 1.0)
	l.outline_size = 8
	l.outline_modulate = Color(0.02, 0.02, 0.03, 0.9)
	l.position = Vector3(0.0, 0.02, 0.06)
	l.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	l.shaded = false
	l.double_sided = false
	l.no_depth_test = false
	holder.add_child(l)

static func _build_decor(root: Node3D, mats: Dictionary) -> void:
	# ---------------- Postes de luz (6 OmniLights, sem sombra) ----------------
	_add_lamp_post(root, Vector3(-26.0, 0.0, 4.55), Vector3(0.0, 0.0, -1.15), mats)
	_add_lamp_post(root, Vector3(-12.5, 0.0, -4.55), Vector3(0.0, 0.0, 1.15), mats)
	_add_lamp_post(root, Vector3(4.0, 0.0, 4.55), Vector3(0.0, 0.0, -1.15), mats)
	_add_lamp_post(root, Vector3(14.5, 0.0, -4.55), Vector3(0.0, 0.0, 1.15), mats)
	_add_lamp_post(root, Vector3(26.0, 0.0, 4.55), Vector3(0.0, 0.0, -1.15), mats)
	_add_lamp_post(root, Vector3(30.6, 0.0, -16.5), Vector3(-1.25, 0.0, 0.0), mats)

	# ---------------- Placas com nomes das áreas ----------------
	_add_sign(root, "oficina", "OFICINA", Vector3(-21.2, 3.35, -4.93), 0.0, 2.2, Color(0.95, 0.52, 0.18), mats)
	_add_sign(root, "residencia", "RESIDÊNCIA", Vector3(-0.2, 3.35, -4.93), 0.0, 2.8, Color(0.32, 0.62, 0.9), mats)
	_add_sign(root, "mercado", "MERCADO", Vector3(-23.2, 3.35, 4.93), 180.0, 2.4, Color(0.25, 0.85, 0.5), mats)
	_add_sign(root, "garagem", "GARAGEM", Vector3(0.8, 3.35, 4.93), 180.0, 2.4, Color(0.95, 0.72, 0.25), mats)
	_add_sign(root, "patio", "PÁTIO", Vector3(18.5, 3.35, -4.93), 0.0, 1.8, Color(0.25, 0.85, 0.5), mats)
	_add_sign(root, "saida_a", "SAÍDA A", Vector3(-31.78, 3.35, 0.0), 90.0, 2.4, Color(1.0, 0.82, 0.3), mats)
	_add_sign(root, "saida_b", "SAÍDA B", Vector3(23.0, 3.35, -27.92), 0.0, 2.4, Color(1.0, 0.82, 0.3), mats)

	# ---------------- Caixas ----------------
	var crates := [
		[-27.6, 4.15, 0.72, 12.0], [14.6, 4.15, 0.7, -8.0], [-10.7, -22.8, 0.66, 20.0],
		[13.1, -27.0, 0.68, -14.0], [29.4, -26.6, 0.72, 7.0], [-30.7, 12.4, 0.62, 18.0],
		[-6.55, 18.2, 0.7, 5.0], [6.45, 18.8, 0.66, -10.0], [-26.8, -20.6, 0.72, 9.0],
		[7.15, -21.6, 0.66, -6.0],
	]
	for c in crates:
		_add_crate(root, Vector3(c[0], 0.0, c[1]), c[2], c[3], mats)
	# Caixa empilhada em cima de outra no pátio.
	_add_crate(root, Vector3(29.45, 0.7, -26.55), 0.52, 32.0, mats)

	# ---------------- Barris ----------------
	var barrels := [
		[-16.5, 4.2, 10.0, 0], [22.8, 4.25, 140.0, 1], [-11.55, 6.6, 30.0, 0],
		[8.55, 6.5, 75.0, 1], [30.8, -14.6, 20.0, 0], [-31.1, 19.0, 55.0, 1],
		[-11.05, -9.6, 15.0, 0], [-26.9, 23.0, 40.0, 1],
	]
	for b in barrels:
		var body: Material = mats["barrel_rust"] if int(b[3]) == 1 else mats["barrel_blue"]
		_add_barrel(root, Vector3(b[0], 0.0, b[1]), b[2], body, mats)

	# ---------------- Sacos de lixo ----------------
	var trash := [
		[-11.4, 4.2, 15.0], [7.6, -4.2, 70.0], [-27.6, -4.25, 130.0], [31.2, -6.3, 40.0],
		[10.7, 21.3, 95.0], [-30.8, 6.6, 20.0], [17.8, -6.0, 170.0],
	]
	for t in trash:
		_add_trash_bags(root, Vector3(t[0], 0.0, t[1]), t[2], mats)

# ---------------------------------------------------------------------------
# Construção principal
# ---------------------------------------------------------------------------

static func build(map: Dictionary) -> Dictionary:
	var root := Node3D.new()
	root.name = "World"

	_build_environment(root)
	var mats := _build_materials()

	# ---------------- Chão e áreas ----------------
	_add_box(root, Vector3(0.0, -0.25, 0.0), Vector3(68.0, 0.5, 60.0), mats["ground"], "Ground")
	var interior_mats := {
		"oficina": _shader_mat(SHADER_FLOOR, {"base_color": Color(0.30, 0.285, 0.255), "tile_size": Vector2(1.55, 1.55), "wear": 0.75}),
		"residencia": _shader_mat(SHADER_FLOOR, {"base_color": Color(0.31, 0.285, 0.255), "tile_size": Vector2(1.0, 1.0), "wear": 0.6}),
		"mercado": _shader_mat(SHADER_FLOOR, {"base_color": Color(0.27, 0.29, 0.26), "tile_size": Vector2(0.95, 0.95), "wear": 0.65}),
		"garagem": _shader_mat(SHADER_FLOOR, {"base_color": Color(0.265, 0.275, 0.30), "tile_size": Vector2(1.35, 1.35), "wear": 0.85}),
	}
	for a in map["areas"]:
		var x0: float = a["x0"]
		var x1: float = a["x1"]
		var z0: float = a["z0"]
		var z1: float = a["z1"]
		var area_id: String = str(a["id"])
		var mat_area: Material
		match area_id:
			"rua":
				mat_area = mats["asphalt_lane"]
			"patio":
				mat_area = mats["dirt"]
			"oficina", "residencia", "mercado", "garagem":
				mat_area = interior_mats[area_id]
			_:
				mat_area = mats["asphalt_plain"]
		_add_box(root, Vector3((x0 + x1) * 0.5, 0.012, (z0 + z1) * 0.5), Vector3(x1 - x0, 0.03, z1 - z0), mat_area)
		_add_label(root, str(a["name"]).to_upper(), Vector3((x0 + x1) * 0.5, 3.4, (z0 + z1) * 0.5), 40, 0.014, Color(0.85, 0.88, 0.94, 0.50))

	# ---------------- Paredes, blocos e esconderijos ----------------
	var mat_wall: Material = mats["wall"]
	var mat_building: Material = mats["building"]
	var mat_booth: Material = mats["booth"]
	var mat_hideout: Material = mats["hideout"]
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
				_add_box(node, Vector3(0.0, h * 0.5 + 0.03, 0.0), Vector3(sx * 0.8, 0.06, sz * 0.8), mats["hideout_stripe"])
				hideout_nodes[b["id"]] = node
				continue
			_:
				mat = mat_wall
		_add_box(root, Vector3(cx, y0 + h * 0.5, cz), Vector3(sx, h, sz), mat)

	# ---------------- Portas ----------------
	var door_mats := {
		"normal": _shader_mat(SHADER_WOOD, {"paint_color": Color(0.36, 0.54, 0.76), "wear": 0.5, "plank_width": 0.26}),
		"crowbar": _shader_mat(SHADER_WOOD, {"paint_color": Color(0.92, 0.50, 0.15), "wear": 0.5, "plank_width": 0.26}),
		"key": _shader_mat(SHADER_WOOD, {"paint_color": Color(0.88, 0.24, 0.27), "wear": 0.45, "plank_width": 0.26}),
	}
	var lock_mat: Material = mats["lock"]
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

	_build_decor(root, mats)

	return {
		"root": root,
		"door_nodes": door_nodes,
		"hideout_nodes": hideout_nodes,
		"zone_nodes": zone_nodes,
		"door_mats": door_mats,
	}
