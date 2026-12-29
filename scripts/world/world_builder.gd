extends RefCounted
## Constrói o cenário visual a partir dos dados do MapDef.
## Toda a colisão é lógica (na simulação); aqui só existem nós visuais.
## Ambiente 3.0 ("Perímetro Noturno"): fachadas detalhadas via FacadeKit,
## props de rua via PropsKit, texturas PBR CC0 (ambientCG) e lotes MultiMesh
## para manter os draw calls baixos no renderizador Compatibility (web).

const MapDef = preload("res://scripts/core/map_def.gd")
const Batch = preload("res://scripts/world/world_batch.gd")
const FacadeKit = preload("res://scripts/world/facade_kit.gd")
const PropsKit = preload("res://scripts/world/props_kit.gd")

const SHADER_FLOOR := "res://scripts/world/shaders/interior_floor.gdshader"
const SHADER_WOOD := "res://scripts/world/shaders/wood.gdshader"
const SHADER_CONE := "res://scripts/world/shaders/light_cone.gdshader"
const SHADER_POOL := "res://scripts/world/shaders/ground_pool.gdshader"
const SHADER_SKY := "res://scripts/world/shaders/sky_night.gdshader"
const FONT_BOLD_PATH := "res://assets/fonts/ChakraPetch-Bold.ttf"
const TEX_DIR := "res://assets/textures/"

const COL_FLOOR := Color(0.085, 0.09, 0.105)
const COL_HIDEOUT := Color(0.58, 0.47, 0.20)
const COL_DOOR_NORMAL := Color(0.36, 0.54, 0.76)
const COL_DOOR_CROWBAR := Color(0.92, 0.50, 0.15)
const COL_DOOR_KEY := Color(0.88, 0.24, 0.27)
const COL_DOOR_CUTTER := Color(0.06, 0.62, 0.64)
const COL_LOCK := Color(0.95, 0.82, 0.30)
const COL_ZONE_OPEN := Color(0.25, 0.90, 0.50)
const COL_ZONE_CLOSED := Color(0.55, 0.22, 0.22)
const COL_DETAIN := Color(0.95, 0.80, 0.30)
const COL_LAMP_COOL := Color(0.56, 0.78, 1.0)
const COL_LAMP_WARM := Color(1.0, 0.66, 0.34)

const DOOR_LIGHT_IDS := ["oficina_frente", "residencia_frente", "mercado_frente", "garagem_frente"]

static var _sign_font: Font = null
static var _sign_font_checked := false
static var _tex_cache: Dictionary = {}

# ---------------------------------------------------------------------------
# Helpers básicos
# ---------------------------------------------------------------------------

static func _mat(color: Color, emission: float = 0.0, rough: float = 0.9, metallic: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metallic
	if emission > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = emission
	return m

static func _glow_mat(albedo: Color, emit: Color, energy: float, rough: float = 0.4, metallic: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = albedo
	m.roughness = rough
	m.metallic = metallic
	m.emission_enabled = true
	m.emission = emit
	m.emission_energy_multiplier = energy
	return m

static func _shader_mat(path: String, params: Dictionary = {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(path)
	for k in params:
		m.set_shader_parameter(k, params[k])
	return m

static func _tex(cat: String, kind: String) -> Texture2D:
	var key := cat + ":" + kind
	if _tex_cache.has(key):
		return _tex_cache[key]
	var path := TEX_DIR + cat + "/" + cat + "_" + kind + ".jpg"
	var t: Texture2D = null
	if ResourceLoader.exists(path):
		t = load(path)
	_tex_cache[key] = t
	return t

static func _pbr(cat: String, tint: Color, uv_scale: float, normal_scale: float = 1.0, rough: float = 1.0, metallic: float = 0.0, emit: Color = Color(0, 0, 0), emit_energy: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	var col_tex := _tex(cat, "color")
	if col_tex != null:
		m.albedo_texture = col_tex
	var nrm := _tex(cat, "normal")
	if nrm != null:
		m.normal_enabled = true
		m.normal_texture = nrm
		m.normal_scale = normal_scale
	var rgh := _tex(cat, "roughness")
	if rgh != null:
		m.roughness_texture = rgh
	m.roughness = rough
	m.metallic = metallic
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3(uv_scale, uv_scale, uv_scale)
	m.uv1_triplanar_sharpness = 6.0
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if emit_energy > 0.0:
		m.emission_enabled = true
		m.emission = emit
		m.emission_energy_multiplier = emit_energy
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

static func _add_rot_box(parent: Node3D, center: Vector3, size: Vector3, rot: Vector3, mat: Material, node_name: String = "") -> MeshInstance3D:
	var mi := _add_box(parent, center, size, mat, node_name)
	mi.rotation = rot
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

static func _count_nodes(node: Node) -> int:
	var n := 1
	for c in node.get_children():
		n += _count_nodes(c)
	return n

# ---------------------------------------------------------------------------
# Ambiente e luz
# ---------------------------------------------------------------------------

static func _build_environment(root: Node3D) -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ShaderMaterial.new()
	sky_mat.shader = load(SHADER_SKY)
	sky_mat.set_shader_parameter("zenith", Color(0.010, 0.022, 0.075))
	sky_mat.set_shader_parameter("horizon", Color(0.20, 0.14, 0.30))
	sky_mat.set_shader_parameter("city_glow", Color(0.46, 0.24, 0.28))
	sky_mat.set_shader_parameter("ground", Color(0.012, 0.014, 0.028))
	sky_mat.set_shader_parameter("star_density", 0.62)
	sky_mat.set_shader_parameter("star_brightness", 1.15)
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_color = Color(0.30, 0.37, 0.62)
	env.ambient_light_energy = 1.05
	env.ambient_light_sky_contribution = 0.72
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.05
	env.tonemap_white = 1.4
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_strength = 0.9
	env.glow_bloom = 0.08
	env.glow_hdr_threshold = 1.0
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	env.fog_enabled = true
	env.fog_light_color = Color(0.11, 0.14, 0.27)
	env.fog_light_energy = 0.9
	env.fog_density = 0.0075
	env.fog_sky_affect = 0.4
	env.fog_aerial_perspective = 0.25
	env.adjustment_enabled = true
	env.adjustment_brightness = 1.0
	env.adjustment_contrast = 1.08
	env.adjustment_saturation = 1.08
	var we := WorldEnvironment.new()
	we.name = "Environment"
	we.environment = env
	root.add_child(we)

	var moon := DirectionalLight3D.new()
	moon.name = "MoonLight"
	moon.rotation_degrees = Vector3(-52.0, -38.0, 0.0)
	moon.light_color = Color(0.62, 0.74, 1.0)
	moon.light_energy = 1.05
	moon.shadow_enabled = true
	moon.directional_shadow_max_distance = 80.0
	moon.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	moon.directional_shadow_blend_splits = true
	root.add_child(moon)

# ---------------------------------------------------------------------------
# Materiais (PBR com texturas CC0 + materiais planos/emissivos)
# ---------------------------------------------------------------------------

static func _build_materials() -> Dictionary:
	var mats := {}

	# --- Piso, paredes e grandes superfícies ---
	mats["ground"] = _pbr("asphalt", Color(0.46, 0.50, 0.66), 0.17, 1.2, 0.92)
	mats["asphalt_lane"] = _pbr("asphalt", Color(0.50, 0.54, 0.70), 0.17, 1.2, 0.84)
	mats["asphalt_plain"] = _pbr("asphalt", Color(0.48, 0.52, 0.68), 0.17, 1.2, 0.9)
	mats["dirt"] = _pbr("ground", Color(0.55, 0.50, 0.50), 0.22, 1.2, 0.95)
	mats["wall"] = _pbr("brick", Color(0.66, 0.62, 0.78), 0.52, 1.0, 0.95)
	mats["building"] = _pbr("concrete", Color(0.40, 0.45, 0.60), 0.28, 1.0, 0.95)
	mats["booth"] = _pbr("corrugated", Color(0.50, 0.56, 0.72), 0.45, 1.0, 0.78, 0.3)
	mats["hideout"] = _pbr("metal", Color(1.0, 0.68, 0.24), 1.1, 0.8, 0.72, 0.3, Color(0.9, 0.52, 0.12), 0.45)
	mats["hideout_stripe"] = _glow_mat(Color(1.0, 0.86, 0.38), Color(1.0, 0.72, 0.22), 1.25, 0.4)
	mats["hideout_frame"] = _glow_mat(Color(1.0, 0.72, 0.28), Color(1.0, 0.6, 0.16), 0.85, 0.4)
	mats["lock"] = _glow_mat(COL_LOCK, COL_LOCK, 0.9, 0.35)

	# --- Concreto / alvenaria de detalhe ---
	mats["concrete_trim"] = _pbr("concrete", Color(0.78, 0.80, 0.90), 0.5, 1.0, 0.95)
	mats["concrete_dark"] = _pbr("concrete", Color(0.34, 0.37, 0.48), 0.5, 1.0, 0.95)
	mats["sidewalk"] = _pbr("concrete", Color(0.56, 0.58, 0.68), 0.42, 0.9, 0.95)
	mats["curb"] = _pbr("concrete", Color(0.70, 0.72, 0.82), 0.55, 0.9, 0.9)
	mats["curb_dark"] = _mat(Color(0.10, 0.115, 0.16), 0.0, 0.9)
	mats["rubble"] = _pbr("concrete", Color(0.42, 0.44, 0.52), 0.8, 1.0, 0.95)

	# --- Madeira ---
	mats["crate_wood"] = _pbr("wood", Color(0.95, 0.82, 0.68), 0.65, 1.0, 0.85)
	mats["crate_trim"] = _pbr("wood", Color(0.34, 0.27, 0.20), 0.7, 1.0, 0.9)
	mats["wood_pallet"] = _pbr("wood", Color(0.78, 0.68, 0.58), 0.7, 1.0, 0.9)
	mats["wood_trim"] = _pbr("wood", Color(0.45, 0.36, 0.28), 0.7, 1.0, 0.9)
	mats["pole_wood"] = _pbr("wood", Color(0.42, 0.36, 0.33), 0.5, 1.0, 0.9)
	mats["board"] = _mat(Color(0.03, 0.055, 0.05), 0.0, 0.8)

	# --- Metais / chapa ---
	mats["corrugated"] = _pbr("corrugated", Color(0.46, 0.52, 0.68), 0.42, 1.1, 0.68, 0.3)
	mats["corrugated_rust"] = _pbr("corrugated", Color(0.80, 0.50, 0.38), 0.42, 1.1, 0.85, 0.15)
	mats["shutter"] = _pbr("corrugated", Color(0.40, 0.45, 0.58), 0.85, 1.0, 0.62, 0.35)
	mats["metal_dark"] = _pbr("metal", Color(0.24, 0.28, 0.38), 0.7, 0.9, 0.62, 0.6)
	mats["metal_pole"] = _pbr("metal", Color(0.16, 0.20, 0.28), 0.8, 0.9, 0.55, 0.65)
	mats["metal_ring"] = _mat(Color(0.09, 0.105, 0.13), 0.0, 0.45, 0.6)
	mats["barrel_blue"] = _pbr("metal", Color(0.22, 0.42, 0.62), 0.9, 0.8, 0.6, 0.35)
	mats["barrel_rust"] = _pbr("metal", Color(0.62, 0.30, 0.18), 0.9, 0.9, 0.8, 0.25)
	mats["tank"] = _mat(Color(0.16, 0.24, 0.32), 0.0, 0.55, 0.4)
	mats["dumpster"] = _pbr("metal", Color(0.18, 0.48, 0.36), 0.6, 0.8, 0.7, 0.35)
	mats["dumpster_dark"] = _pbr("metal", Color(0.10, 0.22, 0.19), 0.6, 0.8, 0.7, 0.35)
	mats["rust"] = _pbr("metal", Color(0.62, 0.34, 0.20), 0.9, 1.0, 0.85, 0.15)
	mats["rust_dark"] = _pbr("metal", Color(0.40, 0.22, 0.14), 0.9, 1.0, 0.9, 0.1)
	mats["ac_unit"] = _mat(Color(0.55, 0.58, 0.64), 0.0, 0.6, 0.25)
	mats["ac_vent"] = _mat(Color(0.05, 0.06, 0.08), 0.0, 0.6, 0.3)
	mats["insulator"] = _mat(Color(0.42, 0.55, 0.66), 0.0, 0.25, 0.05)
	mats["fence_mesh"] = _mat(Color(0.22, 0.26, 0.32), 0.0, 0.55, 0.55)
	mats["cable"] = _mat(Color(0.012, 0.014, 0.02), 0.0, 0.9)
	mats["rubber"] = _mat(Color(0.028, 0.03, 0.038), 0.0, 0.95)
	mats["wheel_hub"] = _mat(Color(0.32, 0.34, 0.38), 0.0, 0.45, 0.7)

	# --- Carro abandonado ---
	mats["car_body"] = _pbr("metal", Color(0.42, 0.52, 0.72), 0.6, 0.8, 0.52, 0.55)
	mats["car_trim"] = _mat(Color(0.04, 0.05, 0.065), 0.0, 0.5, 0.5)
	mats["car_glass"] = _mat(Color(0.02, 0.035, 0.07), 0.0, 0.08, 0.5)
	mats["car_light"] = _glow_mat(Color(0.85, 0.78, 0.55), Color(1.0, 0.82, 0.5), 0.35, 0.3)
	mats["car_light_dead"] = _mat(Color(0.06, 0.065, 0.075), 0.0, 0.25, 0.2)
	mats["car_tail"] = _glow_mat(Color(0.6, 0.1, 0.1), Color(0.9, 0.15, 0.12), 0.25, 0.35)

	# --- Janelas e esquadrias ---
	mats["glass_lit"] = _glow_mat(Color(0.95, 0.74, 0.42), Color(1.0, 0.62, 0.28), 1.5, 0.25)
	mats["glass_dim"] = _glow_mat(Color(0.45, 0.34, 0.22), Color(0.9, 0.55, 0.25), 0.45, 0.3)
	mats["glass_dark"] = _glow_mat(Color(0.025, 0.04, 0.08), Color(0.05, 0.09, 0.18), 0.12, 0.08, 0.5)
	mats["frame"] = _mat(Color(0.075, 0.09, 0.125), 0.0, 0.55, 0.35)
	mats["frame_dark"] = _mat(Color(0.02, 0.024, 0.035), 0.0, 0.8)

	# --- Luzes e detalhes emissivos ---
	mats["lamp_lens"] = _glow_mat(Color(0.8, 0.9, 1.0), Color(0.7, 0.86, 1.0), 3.2, 0.3)
	mats["fixture_warm"] = _glow_mat(Color(1.0, 0.82, 0.55), Color(1.0, 0.66, 0.3), 2.6, 0.4)
	mats["fixture_amber"] = _glow_mat(Color(1.0, 0.72, 0.25), Color(1.0, 0.6, 0.15), 2.8, 0.4)
	mats["hazard_stripe"] = _glow_mat(Color(0.95, 0.70, 0.18), Color(1.0, 0.62, 0.14), 0.45, 0.6)
	mats["price_tag"] = _glow_mat(Color(0.95, 0.72, 0.25), Color(1.0, 0.62, 0.18), 0.35, 0.6)
	mats["chalk"] = _glow_mat(Color(0.82, 0.82, 0.76), Color(0.8, 0.82, 0.78), 0.15, 0.8)
	mats["cone_orange"] = _glow_mat(Color(0.95, 0.42, 0.10), Color(1.0, 0.4, 0.08), 0.25, 0.6)
	mats["cone_band"] = _glow_mat(Color(0.9, 0.9, 0.86), Color(0.9, 0.9, 0.85), 0.4, 0.4)
	mats["cone_base"] = _mat(Color(0.03, 0.03, 0.035), 0.0, 0.9)
	mats["hydrant"] = _glow_mat(Color(0.80, 0.16, 0.10), Color(0.9, 0.2, 0.1), 0.12, 0.55, 0.2)
	mats["hydrant_cap"] = _mat(Color(0.92, 0.72, 0.25), 0.0, 0.45, 0.5)
	mats["road_white"] = _glow_mat(Color(0.78, 0.79, 0.78), Color(0.8, 0.82, 0.86), 0.08, 0.72)
	mats["road_yellow"] = _glow_mat(Color(0.88, 0.66, 0.22), Color(0.95, 0.7, 0.2), 0.1, 0.7)
	mats["manhole"] = _mat(Color(0.07, 0.075, 0.09), 0.0, 0.55, 0.6)
	mats["manhole_ring"] = _mat(Color(0.12, 0.13, 0.15), 0.0, 0.5, 0.6)
	mats["grate"] = _mat(Color(0.03, 0.035, 0.045), 0.0, 0.7, 0.4)
	mats["grate_bar"] = _mat(Color(0.10, 0.11, 0.13), 0.0, 0.5, 0.6)

	# --- Toldos, cartazes, plantas e lixo ---
	mats["awning_orange"] = _glow_mat(Color(0.85, 0.40, 0.11), Color(1.0, 0.45, 0.1), 0.08, 0.8)
	mats["awning_cream"] = _mat(Color(0.78, 0.72, 0.60), 0.0, 0.85)
	mats["poster_a"] = _glow_mat(Color(0.88, 0.52, 0.16), Color(0.95, 0.55, 0.16), 0.2, 0.8)
	mats["poster_b"] = _glow_mat(Color(0.10, 0.55, 0.58), Color(0.1, 0.55, 0.6), 0.18, 0.8)
	mats["poster_c"] = _glow_mat(Color(0.72, 0.20, 0.22), Color(0.8, 0.2, 0.22), 0.18, 0.8)
	mats["poster_d"] = _glow_mat(Color(0.72, 0.70, 0.62), Color(0.72, 0.72, 0.66), 0.1, 0.85)
	mats["poster_ink"] = _mat(Color(0.04, 0.05, 0.07), 0.0, 0.85)
	mats["plant"] = _mat(Color(0.08, 0.20, 0.10), 0.0, 0.9)
	mats["plant_light"] = _mat(Color(0.16, 0.30, 0.13), 0.0, 0.85)
	mats["plant_pot"] = _mat(Color(0.32, 0.18, 0.12), 0.0, 0.85)
	mats["trash"] = _mat(Color(0.03, 0.035, 0.045), 0.0, 0.3)
	mats["cardboard"] = _mat(Color(0.36, 0.27, 0.16), 0.0, 0.9)

	# --- Manchas e poças (transparentes) ---
	var stain := StandardMaterial3D.new()
	stain.albedo_color = Color(0.015, 0.02, 0.035, 0.38)
	stain.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	stain.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	stain.cull_mode = BaseMaterial3D.CULL_DISABLED
	mats["stain"] = stain
	var puddle := StandardMaterial3D.new()
	puddle.albedo_color = Color(0.04, 0.07, 0.12, 0.62)
	puddle.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	puddle.roughness = 0.05
	puddle.metallic = 0.85
	puddle.cull_mode = BaseMaterial3D.CULL_DISABLED
	mats["puddle"] = puddle

	# --- Placas e portas ---
	mats["sign"] = _mat(Color(0.04, 0.055, 0.08), 0.0, 0.45, 0.4)
	mats["door_trim_normal"] = _glow_mat(Color(0.45, 0.68, 0.95), Color(0.25, 0.5, 0.9), 0.9, 0.4)
	mats["door_trim_crowbar"] = _glow_mat(Color(1.0, 0.58, 0.18), Color(1.0, 0.45, 0.1), 1.1, 0.4)
	mats["door_trim_key"] = _glow_mat(Color(0.95, 0.3, 0.34), Color(0.95, 0.18, 0.22), 1.1, 0.4)
	mats["door_trim_cutter"] = _glow_mat(Color(1.0, 0.76, 0.22), Color(1.0, 0.62, 0.15), 1.3, 0.4)

	# --- Cones de luz e poças de luz (shaders baratos) ---
	mats["cone_cool"] = _shader_mat(SHADER_CONE, {"tint": COL_LAMP_COOL, "strength": 0.34, "cone_h": 5.2})
	mats["cone_warm"] = _shader_mat(SHADER_CONE, {"tint": COL_LAMP_WARM, "strength": 0.28, "cone_h": 5.2})
	mats["pool_cool"] = _shader_mat(SHADER_POOL, {"tint": COL_LAMP_COOL, "strength": 0.5})
	mats["pool_warm"] = _shader_mat(SHADER_POOL, {"tint": COL_LAMP_WARM, "strength": 0.5})
	return mats

static func _build_door_mats() -> Dictionary:
	var glow := 0.26
	return {
		"normal": _shader_mat(SHADER_WOOD, {"paint_color": Color(0.34, 0.56, 0.84), "wear": 0.45, "plank_width": 0.26, "emission_boost": glow}),
		"crowbar": _shader_mat(SHADER_WOOD, {"paint_color": Color(0.95, 0.50, 0.13), "wear": 0.45, "plank_width": 0.26, "emission_boost": glow + 0.04}),
		"key": _shader_mat(SHADER_WOOD, {"paint_color": Color(0.90, 0.22, 0.26), "wear": 0.4, "plank_width": 0.26, "emission_boost": glow + 0.06}),
		"cutter": _shader_mat(SHADER_WOOD, {"paint_color": Color(0.06, 0.62, 0.64), "wear": 0.42, "plank_width": 0.26, "emission_boost": glow + 0.04}),
	}

# ---------------------------------------------------------------------------
# Portas, esconderijos, extração e decoração
# ---------------------------------------------------------------------------

static func _add_warm_light(root: Node3D, pos: Vector3, energy: float = 2.0, rng: float = 6.5) -> void:
	var l := OmniLight3D.new()
	l.name = "WarmLight"
	l.position = pos
	l.light_color = COL_LAMP_WARM
	l.light_energy = energy
	l.omni_range = rng
	l.omni_attenuation = 1.35
	l.light_specular = 0.3
	l.shadow_enabled = false
	root.add_child(l)

static func _add_sign(root: Node3D, key: String, text: String, pos: Vector3, yaw_deg: float, width: float, accent: Color, mats: Dictionary) -> void:
	var holder := Node3D.new()
	holder.name = "Sign_" + key
	holder.position = pos
	holder.rotation_degrees.y = yaw_deg
	root.add_child(holder)
	_add_box(holder, Vector3.ZERO, Vector3(width, 0.56, 0.09), mats["sign"])
	_add_box(holder, Vector3(0.0, -0.245, 0.012), Vector3(width, 0.055, 0.10), _mat(accent, 1.1, 0.4))
	_add_box(holder, Vector3(0.0, 0.255, 0.012), Vector3(width, 0.035, 0.10), _mat(accent, 0.6, 0.4))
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
	l.modulate = Color(0.97, 0.98, 1.0)
	l.outline_size = 8
	l.outline_modulate = Color(0.02, 0.02, 0.03, 0.9)
	l.position = Vector3(0.0, 0.02, 0.06)
	l.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	l.shaded = false
	l.double_sided = false
	l.no_depth_test = false
	holder.add_child(l)

static func _build_signs(root: Node3D, mats: Dictionary) -> void:
	_add_sign(root, "oficina", "OFICINA", Vector3(-21.2, 3.42, -4.84), 0.0, 2.2, Color(0.95, 0.52, 0.18), mats)
	_add_sign(root, "residencia", "RESIDÊNCIA", Vector3(-0.2, 3.42, -4.84), 0.0, 2.8, Color(0.32, 0.62, 0.9), mats)
	_add_sign(root, "mercado", "MERCADO", Vector3(-23.2, 3.42, 4.84), 180.0, 2.4, Color(0.25, 0.85, 0.5), mats)
	_add_sign(root, "garagem", "GARAGEM", Vector3(0.8, 3.42, 4.84), 180.0, 2.4, Color(0.95, 0.72, 0.25), mats)
	_add_sign(root, "patio", "PÁTIO", Vector3(18.5, 3.42, -4.84), 0.0, 1.8, Color(0.25, 0.85, 0.5), mats)
	_add_sign(root, "saida_a", "SAÍDA A", Vector3(-31.76, 3.42, 0.0), 90.0, 2.4, Color(1.0, 0.82, 0.3), mats)
	_add_sign(root, "saida_b", "SAÍDA B", Vector3(23.0, 3.42, -27.86), 0.0, 2.4, Color(1.0, 0.82, 0.3), mats)

# ---------------------------------------------------------------------------
# Construção principal
# ---------------------------------------------------------------------------

static func build(map: Dictionary) -> Dictionary:
	var t0 := Time.get_ticks_msec()
	var root := Node3D.new()
	root.name = "World"

	_build_environment(root)
	var mats := _build_materials()
	var batch := Batch.new(mats)

	var cone_mesh := CylinderMesh.new()
	cone_mesh.top_radius = 0.16
	cone_mesh.bottom_radius = 1.75
	cone_mesh.height = 5.2
	cone_mesh.radial_segments = 18
	cone_mesh.rings = 1
	cone_mesh.cap_top = false
	cone_mesh.cap_bottom = false
	batch.register_mesh("cone", cone_mesh)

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
		_add_label(root, str(a["name"]).to_upper(), Vector3((x0 + x1) * 0.5, 3.55, (z0 + z1) * 0.5), 40, 0.014, Color(0.85, 0.88, 0.94, 0.44))

	# ---------------- Paredes, blocos e esconderijos ----------------
	var hideout_nodes: Dictionary = {}
	for b in map["boxes"]:
		var kind: String = b["kind"]
		var cx: float = (float(b["x0"]) + float(b["x1"])) * 0.5
		var cz: float = (float(b["z0"]) + float(b["z1"])) * 0.5
		var sx: float = float(b["x1"]) - float(b["x0"])
		var sz: float = float(b["z1"]) - float(b["z0"])
		var h: float = b["h"]
		var y0: float = b.get("y0", 0.0)
		var mat: Material = mats["wall"]
		match kind:
			"building":
				mat = mats["building"]
			"booth":
				mat = mats["booth"]
			"hideout":
				var node := _add_box(root, Vector3(cx, y0 + h * 0.5, cz), Vector3(sx, h, sz), mats["hideout"])
				batch.add_box("hideout_stripe", Vector3(cx, y0 + h + 0.03, cz), Vector3(sx * 0.8, 0.06, sz * 0.8))
				batch.add_box("hideout_frame", Vector3(cx, y0 + 0.07, cz), Vector3(sx + 0.02, 0.1, sz + 0.02))
				for ex in [-1.0, 1.0]:
					for ez in [-1.0, 1.0]:
						batch.add_box("hideout_frame", Vector3(cx + ex * (sx * 0.5 - 0.035), y0 + h * 0.5, cz + ez * (sz * 0.5 - 0.035)), Vector3(0.075, h + 0.015, 0.075))
				hideout_nodes[b["id"]] = node
				continue
		_add_box(root, Vector3(cx, y0 + h * 0.5, cz), Vector3(sx, h, sz), mat)
		# Fecha a fresta visual de 0,4 m entre o bloco C e o muro da frente do pátio.
		if kind == "wall" and absf(float(b["x0"]) - 12.0) < 0.01 and absf(float(b["z0"]) + 5.4) < 0.01:
			_add_box(root, Vector3(11.8, h * 0.5, -5.2), Vector3(0.44, h, 0.44), mats["wall"])

	# ---------------- Fachadas detalhadas + guarita ----------------
	FacadeKit.build_all(batch)
	for b in map["boxes"]:
		if b["kind"] == "booth":
			FacadeKit.build_booth(batch, float(b["x0"]), float(b["x1"]), float(b["z0"]), float(b["z1"]), float(b.get("y0", 0.0)), float(b["h"]))

	# ---------------- Portas ----------------
	var door_mats := _build_door_mats()
	var lock_mat: Material = mats["lock"]
	var door_nodes: Dictionary = {}
	for d in map["doors"]:
		var w: float = d["w"]
		var h: float = d["h"]
		var dtype: String = str(d["type"])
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
		var mat: Material = door_mats.get(dtype, door_mats["normal"])
		var leaf := _add_box(hinge, Vector3(w * 0.5, h * 0.5, 0.0), Vector3(w - 0.06, h - 0.04, 0.12), mat, "Leaf")
		# Faixa luminosa do tipo de porta no topo da folha (acompanha a abertura).
		var trim_mat: Material = mats.get("door_trim_" + dtype, mats["door_trim_normal"])
		_add_box(leaf, Vector3(0.0, (h - 0.04) * 0.5 - 0.15, 0.064), Vector3(w - 0.28, 0.075, 0.02), trim_mat, "TypeStrip")
		if dtype == "cutter":
			# Chevron âmbar: assinatura visual do tipo "cutter" (teal + âmbar).
			_add_rot_box(leaf, Vector3(-w * 0.16, 0.05, 0.066), Vector3(w * 0.3, 0.06, 0.02), Vector3(0.0, 0.0, 0.62), trim_mat)
			_add_rot_box(leaf, Vector3(w * 0.16, 0.05, 0.066), Vector3(w * 0.3, 0.06, 0.02), Vector3(0.0, 0.0, -0.62), trim_mat)
		var lock := _add_box(leaf, Vector3(w * 0.5 - 0.28, 0.0, 0.09), Vector3(0.16, 0.2, 0.06), lock_mat, "Lock")
		if w >= 2.8:
			# Portões: maçaneta/alça dupla mais robusta.
			_add_box(leaf, Vector3(-w * 0.5 + 0.34, -0.1, 0.09), Vector3(0.14, 0.44, 0.07), mats["metal_dark"])
		door_nodes[d["id"]] = {"root": droot, "hinge": hinge, "leaf": leaf, "lock": lock, "open": 0.0, "type": dtype}
		FacadeKit.dress_door(batch, d)
		# Luz quente real apenas nas portas de fachada (mantém o total de luzes baixo).
		if DOOR_LIGHT_IDS.has(str(d["id"])) and d["axis"] == "x":
			var out_sign := 1.0 if float(d["z"]) < 0.0 else -1.0
			var lx: float = float(d["x"])
			var lz: float = float(d["z"]) + out_sign * 0.5
			_add_warm_light(root, Vector3(lx, 2.65, lz), 2.0, 6.5)
			batch.add_plane("pool_warm", Vector3(lx, 0.048, float(d["z"]) + out_sign * 1.5), Vector2(4.8, 3.8))

	# Luz quente da guarita.
	_add_warm_light(root, Vector3(-4.2, 4.45, 2.7), 2.2, 7.0)
	batch.add_plane("pool_warm", Vector3(-4.2, 0.048, 2.2), Vector2(5.0, 4.0))
	# Luz quente sob o toldo do mercado.
	_add_warm_light(root, Vector3(-17.4, 2.55, 4.25), 1.6, 6.0)
	batch.add_plane("pool_warm", Vector3(-17.4, 0.048, 3.9), Vector2(4.8, 3.2))

	# ---------------- Zonas de extração e posto ----------------
	var zone_nodes: Dictionary = {}
	for z in map["extraction"]:
		var cx2: float = (float(z["x0"]) + float(z["x1"])) * 0.5
		var cz2: float = (float(z["z0"]) + float(z["z1"])) * 0.5
		var sx2: float = float(z["x1"]) - float(z["x0"])
		var sz2: float = float(z["z1"]) - float(z["z0"])
		var zmat := _mat(COL_ZONE_CLOSED, 0.35, 0.5)
		_add_box(root, Vector3(cx2, 0.05, cz2), Vector3(sx2, 0.06, sz2), zmat)
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				_add_box(root, Vector3(cx2 + sx * (sx2 * 0.5 - 0.09), 0.083, cz2 + sz * (sz2 * 0.5 - 0.09)), Vector3(0.18, 0.02, 0.18), zmat)
		var lbl := _add_label(root, "SAÍDA " + str(z["id"]), Vector3(cx2, 2.25, cz2), 44, 0.012, Color(1.0, 0.85, 0.5, 0.75))
		zone_nodes[z["id"]] = {"mat": zmat, "label": lbl, "door": z["door"]}

	var det: Vector3 = map["detain"]
	var det_mat := _mat(COL_DETAIN, 0.3, 0.6)
	_add_box(root, Vector3(det.x, 0.04, det.z), Vector3(1.2, 0.05, 1.2), det_mat)
	_add_label(root, "POSTO DO VIGIA", Vector3(det.x, 2.35, det.z), 36, 0.010, Color(1.0, 0.85, 0.45, 0.7))

	# ---------------- Decoração (placas + props de rua) ----------------
	_build_signs(root, mats)
	PropsKit.build(root, batch)

	# ---------------- Commit dos lotes MultiMesh ----------------
	batch.commit(root, "DetailBatches")

	return {
		"root": root,
		"door_nodes": door_nodes,
		"hideout_nodes": hideout_nodes,
		"zone_nodes": zone_nodes,
		"door_mats": door_mats,
		"stats": {
			"nodes": _count_nodes(root),
			"batches": batch.batch_count(),
			"instances": batch.instance_count(),
			"build_ms": Time.get_ticks_msec() - t0,
		},
	}
