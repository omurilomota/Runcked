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
const SHADER_ROUTE_DOOR := "res://scripts/world/shaders/route_door.gdshader"
const SHADER_CONE := "res://scripts/world/shaders/light_cone.gdshader"
const SHADER_POOL := "res://scripts/world/shaders/ground_pool.gdshader"
const SHADER_SKY := "res://scripts/world/shaders/sky_night.gdshader"
const FONT_BOLD_PATH := "res://assets/fonts/ChakraPetch-Bold.ttf"
const TEX_DIR := "res://assets/textures/"

const COL_FLOOR := Color(0.085, 0.09, 0.095)
const COL_HIDEOUT := Color(0.58, 0.47, 0.22)
const COL_DOOR_NORMAL := Color(0.42, 0.50, 0.58)
const COL_DOOR_CROWBAR := Color(0.68, 0.44, 0.20)
const COL_DOOR_KEY := Color(0.62, 0.30, 0.30)
const COL_DOOR_CUTTER := Color(0.30, 0.52, 0.55)
const COL_LOCK := Color(0.84, 0.70, 0.34)
const COL_ZONE_OPEN := Color(0.30, 0.74, 0.48)
const COL_ZONE_CLOSED := Color(0.50, 0.24, 0.24)
const COL_DETAIN := Color(0.82, 0.68, 0.34)
const COL_LAMP_SODIUM := Color(1.0, 0.76, 0.48)
const COL_LAMP_PALE := Color(1.0, 0.90, 0.76)

const DOOR_LIGHT_IDS := ["oficina_frente", "residencia_frente", "mercado_frente", "garagem_frente"]
const SIGN_ACCENT := Color(0.86, 0.62, 0.30)

# Portas de rota: 0 = portão de chapa rebitada (A/B), 1 = cerca de tela (C),
# 2 = tampa de bueiro em ferro fundido (D).
const ROUTE_GATE_KINDS := {"portao_principal": 0, "portao_servico": 0, "cerca_patio": 1, "bueiro_viela": 2}
const ROUTE_GATE_PAINT := {
	"portao_principal": COL_DOOR_KEY,
	"portao_servico": COL_DOOR_CROWBAR,
	"cerca_patio": COL_DOOR_CUTTER,
	"bueiro_viela": Color(0.44, 0.38, 0.30),
}

# Materiais planos (sem textura) compartilham dois materiais base e recebem a
# cor por instância via MultiMesh (vertex color) — menos lotes, mesmos tons.
const FLAT_TINTS := {
	"frame_dark": Color(0.028, 0.03, 0.035),
	"cable": Color(0.015, 0.016, 0.018),
	"ac_vent": Color(0.05, 0.055, 0.06),
	"poster_ink": Color(0.04, 0.045, 0.05),
	"cardboard": Color(0.36, 0.28, 0.18),
	"board": Color(0.03, 0.05, 0.045),
	"plant": Color(0.10, 0.18, 0.10),
	"plant_pot": Color(0.32, 0.20, 0.14),
	"trash": Color(0.03, 0.032, 0.036),
	"fence_mesh": Color(0.24, 0.25, 0.27),
	"curb_dark": Color(0.10, 0.10, 0.105),
	"rubber": Color(0.028, 0.03, 0.032),
	"frame": Color(0.085, 0.09, 0.10),
	"metal_ring": Color(0.09, 0.095, 0.105),
	"wheel_hub": Color(0.32, 0.33, 0.35),
	"hydrant_cap": Color(0.80, 0.66, 0.32),
	"ac_unit": Color(0.55, 0.56, 0.58),
	"car_trim": Color(0.04, 0.045, 0.05),
	"cone_base": Color(0.03, 0.03, 0.033),
	"manhole": Color(0.07, 0.072, 0.08),
	"grate": Color(0.03, 0.032, 0.038),
	# Famílias PBR (textura triplanar compartilhada + tonalidade por instância).
	"concrete_trim": Color(0.74, 0.74, 0.74),
	"concrete_dark": Color(0.38, 0.39, 0.41),
	"sidewalk": Color(0.58, 0.58, 0.58),
	"rubble": Color(0.44, 0.44, 0.44),
	"metal_dark": Color(0.26, 0.27, 0.30),
	"barrel_blue": Color(0.24, 0.36, 0.48),
	"barrel_rust": Color(0.58, 0.34, 0.22),
	"dumpster": Color(0.20, 0.34, 0.29),
	"rust": Color(0.58, 0.36, 0.24),
	"car_body": Color(0.22, 0.235, 0.26),
	"crate_wood": Color(0.95, 0.82, 0.68),
	"crate_trim": Color(0.34, 0.27, 0.20),
	"corrugated": Color(0.50, 0.52, 0.55),
	"corrugated_rust": Color(0.72, 0.50, 0.40),
	"shutter": Color(0.42, 0.44, 0.47),
	"asphalt_plain": Color(0.54, 0.54, 0.55),
	"asphalt_lane": Color(0.56, 0.56, 0.57),
}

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

static func _tint_mat(rough: float, metallic: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = rough
	m.metallic = metallic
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

## PBR barato para o renderizador Compatibility: só o albedo é amostrado em
## triplanar (3 taps); rugosidade e metalicidade são escalares.
static func _pbr_tint(cat: String, uv_scale: float, rough: float = 0.9, metallic: float = 0.0) -> StandardMaterial3D:
	var m := _pbr(cat, Color.WHITE, uv_scale, 1.0, rough, metallic)
	m.vertex_color_use_as_albedo = true
	return m

static func _pbr(cat: String, tint: Color, uv_scale: float, _normal_scale: float = 1.0, rough: float = 1.0, metallic: float = 0.0, emit: Color = Color(0, 0, 0), emit_energy: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	var col_tex := _tex(cat, "color")
	if col_tex != null:
		m.albedo_texture = col_tex
	m.roughness = rough
	m.metallic = metallic
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3(uv_scale, uv_scale, uv_scale)
	m.uv1_triplanar_sharpness = 6.0
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if emit_energy > 0.0:
		m.emission_enabled = true
		m.emission = emit
		m.emission_energy_multiplier = emit_energy
	return m

static func _add_box(parent: Node3D, center: Vector3, size: Vector3, mat: Material, node_name: String = "", cast_shadow: bool = false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = center
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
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

static func _add_label(parent: Node3D, text: String, pos: Vector3, size: int = 48, pixel: float = 0.011, color: Color = Color(0.84, 0.86, 0.9, 0.6)) -> Label3D:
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
	l.visibility_range_end = 26.0
	l.visibility_range_end_margin = 3.0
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
	sky_mat.set_shader_parameter("zenith", Color(0.012, 0.020, 0.032))
	sky_mat.set_shader_parameter("horizon", Color(0.075, 0.090, 0.108))
	sky_mat.set_shader_parameter("city_glow", Color(0.15, 0.12, 0.09))
	sky_mat.set_shader_parameter("ground", Color(0.012, 0.014, 0.018))
	sky_mat.set_shader_parameter("star_density", 0.45)
	sky_mat.set_shader_parameter("star_brightness", 0.75)
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_color = Color(0.30, 0.35, 0.42)
	env.ambient_light_energy = 0.78
	env.ambient_light_sky_contribution = 0.5
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.12
	env.tonemap_white = 1.4
	env.glow_enabled = true
	env.glow_intensity = 0.18
	env.glow_strength = 0.8
	env.glow_bloom = 0.02
	env.glow_hdr_threshold = 1.15
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	env.fog_enabled = true
	env.fog_light_color = Color(0.09, 0.11, 0.14)
	env.fog_light_energy = 0.72
	env.fog_density = 0.008
	env.fog_sky_affect = 0.4
	env.fog_aerial_perspective = 0.25
	env.adjustment_enabled = true
	env.adjustment_brightness = 1.0
	env.adjustment_contrast = 1.04
	env.adjustment_saturation = 0.95
	var we := WorldEnvironment.new()
	we.name = "Environment"
	we.environment = env
	root.add_child(we)

	# Atlas de sombra menor: a lua cobre só a área jogável (~42 m).
	RenderingServer.directional_shadow_atlas_set_size(2048, true)
	var moon := DirectionalLight3D.new()
	moon.name = "MoonLight"
	moon.rotation_degrees = Vector3(-52.0, -38.0, 0.0)
	moon.light_color = Color(0.5, 0.6, 0.75)
	moon.light_energy = 0.34
	moon.shadow_enabled = true
	moon.directional_shadow_max_distance = 42.0
	moon.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	root.add_child(moon)

# ---------------------------------------------------------------------------
# Materiais (PBR com texturas CC0 + materiais planos/emissivos)
# ---------------------------------------------------------------------------

static func _build_materials() -> Dictionary:
	var mats := {}
	var flat_matte := _tint_mat(0.9)
	var flat_satin := _tint_mat(0.55, 0.45)
	var conc_tex := _pbr_tint("concrete", 0.65, 0.94)
	var wood_tex := _pbr_tint("wood", 0.65, 0.88)
	var sheet_tex := _pbr_tint("corrugated", 0.5, 0.72, 0.25)
	var metal_tex := _pbr_tint("metal", 0.75, 0.64, 0.5)
	var asphalt_tex := _pbr_tint("asphalt", 0.17, 0.9)

	# --- Piso, paredes e grandes superfícies (tons naturais, sem tinta azul) ---
	mats["ground"] = _pbr("asphalt", Color(0.52, 0.52, 0.53), 0.17, 1.2, 0.92)
	mats["asphalt_lane"] = asphalt_tex
	mats["asphalt_plain"] = asphalt_tex
	mats["dirt"] = _pbr("ground", Color(0.55, 0.51, 0.47), 0.22, 1.2, 0.95)
	mats["wall"] = _pbr("brick", Color(0.62, 0.57, 0.53), 1.05, 1.0, 0.95)
	mats["building"] = _pbr("concrete", Color(0.46, 0.46, 0.47), 0.42, 1.0, 0.95)
	mats["booth"] = _pbr("corrugated", Color(0.54, 0.55, 0.57), 0.45, 1.0, 0.78, 0.3)
	mats["hideout"] = _pbr("metal", Color(0.80, 0.66, 0.36), 1.1, 0.8, 0.72, 0.3, Color(0.9, 0.62, 0.24), 0.05)
	mats["hideout_stripe"] = _glow_mat(Color(0.86, 0.70, 0.36), Color(0.9, 0.68, 0.28), 0.4, 0.4)
	mats["hideout_frame"] = mats["hideout_stripe"]
	mats["lock"] = _glow_mat(COL_LOCK, COL_LOCK, 0.3, 0.35)

	# --- Concreto / alvenaria de detalhe ---
	mats["concrete_trim"] = conc_tex
	mats["concrete_dark"] = conc_tex
	mats["sidewalk"] = conc_tex
	mats["curb"] = conc_tex
	mats["curb_dark"] = flat_matte
	mats["rubble"] = conc_tex

	# --- Madeira ---
	mats["crate_wood"] = wood_tex
	mats["crate_trim"] = wood_tex
	mats["wood_pallet"] = wood_tex
	mats["wood_trim"] = wood_tex
	mats["pole_wood"] = wood_tex
	mats["board"] = flat_matte

	# --- Metais / chapa ---
	mats["corrugated"] = sheet_tex
	mats["corrugated_rust"] = sheet_tex
	mats["shutter"] = sheet_tex
	mats["metal_dark"] = metal_tex
	mats["metal_pole"] = metal_tex
	mats["metal_ring"] = flat_satin
	mats["barrel_blue"] = metal_tex
	mats["barrel_rust"] = metal_tex
	mats["tank"] = metal_tex
	mats["dumpster"] = metal_tex
	mats["dumpster_dark"] = metal_tex
	mats["rust"] = metal_tex
	mats["rust_dark"] = metal_tex
	mats["ac_unit"] = flat_satin
	mats["insulator"] = mats["ac_unit"]
	mats["fence_mesh"] = flat_matte
	mats["rubber"] = flat_matte
	mats["wheel_hub"] = flat_satin

	# --- Carro abandonado ---
	mats["car_body"] = metal_tex
	mats["car_trim"] = flat_satin
	mats["car_glass"] = mats["car_trim"]
	mats["car_light"] = _glow_mat(Color(0.85, 0.80, 0.65), Color(1.0, 0.84, 0.6), 0.12, 0.3)
	mats["car_light_dead"] = mats["car_trim"]
	mats["car_tail"] = _glow_mat(Color(0.45, 0.12, 0.12), Color(0.8, 0.16, 0.14), 0.07, 0.35)

	# --- Janelas e esquadrias ---
	mats["glass_lit"] = _glow_mat(Color(0.90, 0.78, 0.58), Color(1.0, 0.78, 0.48), 0.7, 0.25)
	mats["glass_dim"] = _glow_mat(Color(0.36, 0.32, 0.26), Color(0.9, 0.66, 0.42), 0.2, 0.3)
	mats["glass_dark"] = _glow_mat(Color(0.03, 0.035, 0.045), Color(0.06, 0.07, 0.09), 0.05, 0.08, 0.5)
	mats["frame"] = flat_satin
	mats["frame_dark"] = flat_matte
	mats["ac_vent"] = flat_matte
	mats["cable"] = flat_matte

	# --- Luzes e detalhes emissivos (contidos, sem estourar o glow) ---
	mats["lamp_lens"] = _glow_mat(Color(1.0, 0.80, 0.52), Color(1.0, 0.72, 0.42), 1.5, 0.3)
	mats["fixture_warm"] = _glow_mat(Color(1.0, 0.88, 0.70), Color(1.0, 0.86, 0.68), 1.3, 0.4)
	mats["fixture_amber"] = _glow_mat(Color(1.0, 0.80, 0.50), Color(1.0, 0.74, 0.45), 1.3, 0.4)
	mats["hazard_stripe"] = _glow_mat(Color(0.80, 0.66, 0.34), Color(0.95, 0.70, 0.32), 0.15, 0.6)
	mats["price_tag"] = _glow_mat(Color(0.82, 0.68, 0.38), Color(0.95, 0.72, 0.34), 0.12, 0.6)
	mats["chalk"] = _glow_mat(Color(0.80, 0.80, 0.75), Color(0.8, 0.82, 0.78), 0.04, 0.8)
	mats["cone_orange"] = _glow_mat(Color(0.72, 0.40, 0.20), Color(0.95, 0.46, 0.16), 0.05, 0.6)
	mats["cone_band"] = _glow_mat(Color(0.78, 0.78, 0.74), Color(0.85, 0.85, 0.82), 0.05, 0.4)
	mats["cone_base"] = flat_matte
	mats["hydrant"] = _glow_mat(Color(0.58, 0.20, 0.16), Color(0.8, 0.24, 0.16), 0.03, 0.55, 0.2)
	mats["hydrant_cap"] = flat_satin
	mats["road_white"] = _glow_mat(Color(0.72, 0.72, 0.70), Color(0.78, 0.78, 0.76), 0.03, 0.72)
	mats["road_yellow"] = _glow_mat(Color(0.78, 0.62, 0.28), Color(0.85, 0.64, 0.28), 0.04, 0.7)
	mats["manhole"] = flat_satin
	mats["manhole_ring"] = mats["manhole"]
	mats["grate"] = flat_satin
	mats["grate_bar"] = mats["grate"]

	# --- Toldos, cartazes, plantas e lixo ---
	mats["awning_orange"] = _mat(Color(0.56, 0.36, 0.20), 0.0, 0.8)
	mats["awning_cream"] = _mat(Color(0.70, 0.66, 0.58), 0.0, 0.85)
	mats["poster_a"] = _glow_mat(Color(0.62, 0.46, 0.26), Color(0.7, 0.5, 0.28), 0.04, 0.8)
	mats["poster_b"] = _glow_mat(Color(0.26, 0.46, 0.48), Color(0.3, 0.5, 0.52), 0.04, 0.8)
	mats["poster_c"] = _glow_mat(Color(0.56, 0.28, 0.28), Color(0.62, 0.3, 0.3), 0.04, 0.8)
	mats["poster_d"] = _glow_mat(Color(0.62, 0.60, 0.52), Color(0.66, 0.64, 0.56), 0.04, 0.85)
	mats["poster_ink"] = flat_matte
	mats["plant"] = flat_matte
	mats["plant_light"] = mats["plant"]
	mats["plant_pot"] = flat_matte
	mats["trash"] = flat_matte
	mats["cardboard"] = flat_matte

	# --- Manchas e poças (transparentes) ---
	var stain := StandardMaterial3D.new()
	stain.albedo_color = Color(0.015, 0.018, 0.025, 0.38)
	stain.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	stain.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	stain.cull_mode = BaseMaterial3D.CULL_DISABLED
	mats["stain"] = stain
	var puddle := StandardMaterial3D.new()
	puddle.albedo_color = Color(0.05, 0.065, 0.09, 0.62)
	puddle.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	puddle.roughness = 0.05
	puddle.metallic = 0.85
	puddle.cull_mode = BaseMaterial3D.CULL_DISABLED
	mats["puddle"] = puddle

	# --- Placas e portas ---
	mats["sign"] = _mat(Color(0.045, 0.05, 0.06), 0.0, 0.45, 0.4)
	mats["sign_accent"] = _mat(SIGN_ACCENT, 0.25, 0.4)
	mats["door_trim_normal"] = _glow_mat(Color(0.50, 0.58, 0.66), Color(0.36, 0.44, 0.52), 0.35, 0.4)
	mats["door_trim_crowbar"] = _glow_mat(Color(0.74, 0.50, 0.26), Color(0.68, 0.44, 0.20), 0.35, 0.4)
	mats["door_trim_key"] = _glow_mat(Color(0.68, 0.36, 0.36), Color(0.62, 0.30, 0.30), 0.35, 0.4)
	mats["door_trim_cutter"] = _glow_mat(Color(0.38, 0.58, 0.60), Color(0.30, 0.52, 0.55), 0.35, 0.4)

	# --- Cones de luz e poças de luz (shaders baratos) ---
	mats["cone_cool"] = _shader_mat(SHADER_CONE, {"tint": COL_LAMP_SODIUM, "strength": 0.2, "cone_h": 5.2})
	mats["cone_warm"] = _shader_mat(SHADER_CONE, {"tint": COL_LAMP_PALE, "strength": 0.16, "cone_h": 5.2})
	mats["pool_cool"] = _shader_mat(SHADER_POOL, {"tint": COL_LAMP_SODIUM, "strength": 0.34})
	mats["pool_warm"] = _shader_mat(SHADER_POOL, {"tint": COL_LAMP_PALE, "strength": 0.28})
	return mats

static func _interior_floor_mat(area_id: String, x0: float, x1: float, z0: float, z1: float) -> ShaderMaterial:
	var cfg := {
		"oficina": [Color(0.27, 0.265, 0.25), 1.35, 0.78],
		"residencia": [Color(0.27, 0.255, 0.235), 1.05, 0.6],
		"mercado": [Color(0.24, 0.25, 0.235), 1.2, 0.68],
		"garagem": [Color(0.235, 0.24, 0.255), 1.45, 0.88],
	}
	var c: Array = cfg.get(area_id, cfg["oficina"])
	return _shader_mat(SHADER_FLOOR, {
		"base_color": c[0],
		"slab_size": float(c[1]),
		"wear": float(c[2]),
		"rect_center": Vector2((x0 + x1) * 0.5, (z0 + z1) * 0.5),
		"rect_half": Vector2((x1 - x0) * 0.5, (z1 - z0) * 0.5),
	})

static func _route_gate_mat(did: String, w: float, h: float) -> ShaderMaterial:
	var kind: int = int(ROUTE_GATE_KINDS.get(did, 0))
	return _shader_mat(SHADER_ROUTE_DOOR, {
		"paint_color": ROUTE_GATE_PAINT.get(did, COL_DOOR_NORMAL),
		"kind": kind,
		"door_size": Vector2(w - 0.06, h - 0.04),
		"wear": 0.62,
		"emission_boost": 0.32 if kind == 2 else 0.14,
	})

static func _build_door_mats() -> Dictionary:
	var glow := 0.06
	return {
		"normal": _shader_mat(SHADER_WOOD, {"paint_color": COL_DOOR_NORMAL, "wear": 0.45, "plank_width": 0.26, "emission_boost": glow}),
		"crowbar": _shader_mat(SHADER_WOOD, {"paint_color": COL_DOOR_CROWBAR, "wear": 0.45, "plank_width": 0.26, "emission_boost": glow + 0.01}),
		"key": _shader_mat(SHADER_WOOD, {"paint_color": COL_DOOR_KEY, "wear": 0.4, "plank_width": 0.26, "emission_boost": glow + 0.02}),
		"cutter": _shader_mat(SHADER_WOOD, {"paint_color": COL_DOOR_CUTTER, "wear": 0.42, "plank_width": 0.26, "emission_boost": glow + 0.01}),
	}

# ---------------------------------------------------------------------------
# Portas, esconderijos, extração e decoração
# ---------------------------------------------------------------------------

static func _add_sign(root: Node3D, batch: Batch, key: String, text: String, pos: Vector3, yaw_deg: float, width: float, mats: Dictionary) -> void:
	var holder := Node3D.new()
	holder.name = "Sign_" + key
	holder.position = pos
	holder.rotation_degrees.y = yaw_deg
	root.add_child(holder)
	var fr := Transform3D(Basis(Vector3.UP, deg_to_rad(yaw_deg)), pos)
	batch.add_box("sign", Vector3.ZERO, Vector3(width, 0.56, 0.09), 0.0, fr)
	batch.add_box("sign_accent", Vector3(0.0, -0.255, 0.012), Vector3(width, 0.028, 0.10), 0.0, fr)
	for sx in [-0.36, 0.36]:
		batch.add_box("sign", Vector3(width * sx, 0.34, -0.035), Vector3(0.07, 0.14, 0.07), 0.0, fr)
	var l := Label3D.new()
	l.name = "Text"
	l.text = text
	l.font_size = 64
	l.pixel_size = 0.0052
	var f := _get_sign_font()
	if f != null:
		l.font = f
	l.modulate = Color(0.95, 0.95, 0.94)
	l.outline_size = 8
	l.outline_modulate = Color(0.02, 0.02, 0.03, 0.9)
	l.position = Vector3(0.0, 0.02, 0.06)
	l.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	l.shaded = false
	l.double_sided = false
	l.no_depth_test = false
	l.visibility_range_end = 30.0
	l.visibility_range_end_margin = 3.0
	holder.add_child(l)

static func _build_signs(root: Node3D, mats: Dictionary, batch: Batch) -> void:
	_add_sign(root, batch, "oficina", "OFICINA", Vector3(-21.2, 3.42, -4.84), 0.0, 2.2, mats)
	_add_sign(root, batch, "residencia", "RESIDÊNCIA", Vector3(-0.2, 3.42, -4.84), 0.0, 2.8, mats)
	_add_sign(root, batch, "mercado", "MERCADO", Vector3(-23.2, 3.42, 4.84), 180.0, 2.4, mats)
	_add_sign(root, batch, "garagem", "GARAGEM", Vector3(0.8, 3.42, 4.84), 180.0, 2.4, mats)
	_add_sign(root, batch, "patio", "PÁTIO", Vector3(18.5, 3.42, -4.84), 0.0, 1.8, mats)
	_add_sign(root, batch, "saida_a", "SAÍDA A", Vector3(-31.76, 3.42, 0.0), 90.0, 2.4, mats)
	_add_sign(root, batch, "saida_b", "SAÍDA B", Vector3(23.0, 3.42, -27.86), 0.0, 2.4, mats)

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
	for k in FLAT_TINTS:
		batch.set_tint(k, FLAT_TINTS[k])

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
	for a in map["areas"]:
		var x0: float = a["x0"]
		var x1: float = a["x1"]
		var z0: float = a["z0"]
		var z1: float = a["z1"]
		var area_id: String = str(a["id"])
		var area_center := Vector3((x0 + x1) * 0.5, 0.012, (z0 + z1) * 0.5)
		var area_size := Vector3(x1 - x0, 0.03, z1 - z0)
		match area_id:
			"oficina", "residencia", "mercado", "garagem":
				var fmat := _interior_floor_mat(area_id, x0, x1, z0, z1)
				_add_box(root, area_center, area_size, fmat)
			"rua":
				batch.add_box("asphalt_lane", area_center, area_size)
			"patio":
				batch.add_box("dirt", area_center, area_size)
			_:
				batch.add_box("asphalt_plain", area_center, area_size)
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
		if kind == "hideout":
			var node := Node3D.new()
			node.name = "Hideout_" + str(b["id"])
			node.position = Vector3(cx, y0 + h * 0.5, cz)
			root.add_child(node)
			batch.add_box_mass("hideout", Vector3(cx, y0 + h * 0.5, cz), Vector3(sx, h, sz))
			batch.add_box("hideout_stripe", Vector3(cx, y0 + h + 0.03, cz), Vector3(sx * 0.8, 0.06, sz * 0.8))
			batch.add_box("hideout_frame", Vector3(cx, y0 + 0.07, cz), Vector3(sx + 0.02, 0.1, sz + 0.02))
			for ex in [-1.0, 1.0]:
				for ez in [-1.0, 1.0]:
					batch.add_box("hideout_frame", Vector3(cx + ex * (sx * 0.5 - 0.035), y0 + h * 0.5, cz + ez * (sz * 0.5 - 0.035)), Vector3(0.075, h + 0.015, 0.075))
			hideout_nodes[b["id"]] = node
			continue
		# Paredes e blocos entram em lotes de massa (um draw call por material) e
		# são os únicos elementos do cenário que ainda projetam sombra.
		var mass_key := "wall"
		if kind == "building":
			mass_key = "building"
		elif kind == "booth":
			mass_key = "booth"
		batch.add_box_mass(mass_key, Vector3(cx, y0 + h * 0.5, cz), Vector3(sx, h, sz))
		# Fecha a fresta visual de 0,4 m entre o bloco C e o muro da frente do pátio.
		if kind == "wall" and absf(float(b["x0"]) - 12.0) < 0.01 and absf(float(b["z0"]) + 5.4) < 0.01:
			batch.add_box_mass("wall", Vector3(11.8, h * 0.5, -5.2), Vector3(0.44, h, 0.44))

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
		var did := str(d["id"])
		var is_route_gate := ROUTE_GATE_KINDS.has(did)
		var mat: Material = door_mats.get(dtype, door_mats["normal"])
		if is_route_gate:
			mat = _route_gate_mat(did, w, h)
		var leaf := _add_box(hinge, Vector3(w * 0.5, h * 0.5, 0.0), Vector3(w - 0.06, h - 0.04, 0.12), mat, "Leaf")
		if is_route_gate:
			# Faixa refletiva fina no topo da folha (acompanha a abertura).
			var trim_mat: Material = mats.get("door_trim_" + dtype, mats["door_trim_normal"])
			_add_box(leaf, Vector3(0.0, (h - 0.04) * 0.5 - 0.15, 0.064), Vector3(w - 0.28, 0.06, 0.02), trim_mat, "TypeStrip")
		elif dtype == "cutter":
			_add_rot_box(leaf, Vector3(-w * 0.16, 0.05, 0.066), Vector3(w * 0.3, 0.06, 0.02), Vector3(0.0, 0.0, 0.62), mats["door_trim_cutter"])
			_add_rot_box(leaf, Vector3(w * 0.16, 0.05, 0.066), Vector3(w * 0.3, 0.06, 0.02), Vector3(0.0, 0.0, -0.62), mats["door_trim_cutter"])
		var lock := _add_box(leaf, Vector3(w * 0.5 - 0.28, 0.0, 0.09), Vector3(0.16, 0.2, 0.06), lock_mat, "Lock")
		door_nodes[d["id"]] = {"root": droot, "hinge": hinge, "leaf": leaf, "lock": lock, "open": 0.0, "type": dtype}
		FacadeKit.dress_door(batch, d)
		# Portas de fachada: poça de luz aditiva + luminária emissiva (sem OmniLight).
		if DOOR_LIGHT_IDS.has(str(d["id"])) and d["axis"] == "x":
			var out_sign := 1.0 if float(d["z"]) < 0.0 else -1.0
			batch.add_plane("pool_warm", Vector3(float(d["x"]), 0.048, float(d["z"]) + out_sign * 1.5), Vector2(4.4, 3.4))

	# Guarita e toldo do mercado: poças de luz aditivas + luminárias emissivas
	# (sem OmniLight extra — o total de luzes fica em 6 postes de sódio).
	batch.add_plane("pool_warm", Vector3(-4.2, 0.048, 2.2), Vector2(4.6, 3.6))
	batch.add_plane("pool_warm", Vector3(-17.4, 0.048, 3.9), Vector2(4.4, 3.0))

	# ---------------- Zonas de extração e posto ----------------
	var zone_nodes: Dictionary = {}
	for z in map["extraction"]:
		var cx2: float = (float(z["x0"]) + float(z["x1"])) * 0.5
		var cz2: float = (float(z["z0"]) + float(z["z1"])) * 0.5
		var sx2: float = float(z["x1"]) - float(z["x0"])
		var sz2: float = float(z["z1"]) - float(z["z0"])
		var zmat := _mat(COL_ZONE_CLOSED, 0.22, 0.5)
		var zxf: Array = [Transform3D(Basis.from_scale(Vector3(sx2, 0.06, sz2)), Vector3(cx2, 0.05, cz2))]
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				zxf.append(Transform3D(Basis.from_scale(Vector3(0.18, 0.02, 0.18)), Vector3(cx2 + sx * (sx2 * 0.5 - 0.09), 0.083, cz2 + sz * (sz2 * 0.5 - 0.09))))
		batch.make_multimesh(root, "Zone_" + str(z["id"]), Batch.MESH_BOX, zmat, zxf)
		var lbl := _add_label(root, "SAÍDA " + str(z["id"]), Vector3(cx2, 2.25, cz2), 44, 0.012, Color(0.95, 0.88, 0.74, 0.72))
		zone_nodes[z["id"]] = {"mat": zmat, "label": lbl, "door": z["door"]}

	var det: Vector3 = map["detain"]
	var det_mat := _mat(COL_DETAIN, 0.18, 0.6)
	_add_box(root, Vector3(det.x, 0.04, det.z), Vector3(1.2, 0.05, 1.2), det_mat)
	_add_label(root, "POSTO DO VIGIA", Vector3(det.x, 2.35, det.z), 36, 0.010, Color(0.95, 0.88, 0.72, 0.68))

	# ---------------- Decoração (placas + props de rua) ----------------
	_build_signs(root, mats, batch)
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
