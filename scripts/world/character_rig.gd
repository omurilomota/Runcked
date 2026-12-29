extends Node3D
## CharacterRig — personagens 2.0 do FUGA, direção de arte "Perímetro Noturno".
##
## Contrato (consumido pelo game_view):
##   setup(kind, color)          kind "fugitive" | "guard"; cria o rig em primitivas
##   set_label(text, color)      nome flutuante acima da cabeça
##   set_indicator(text, color)  "?" / "!" acima do nome (vigia)
##   set_state(state)            speed, run, crouch, air, vy, stunned, detained, guard_state, hidden
##   update(delta)               animação procedural (idle, andar, correr, agachar, pulo, pouso,
##                               atordoado, detido, vigia)
##
## O nó raiz é do game_view: aqui nunca mexemos em position/rotation.y do root
## (yaw e posição no mundo). Todo o movimento interno vive em "Rig".

const Design = preload("res://scripts/ui/design.gd")

# --- Proporções do esqueleto (metros) ---
const HIP_Y := 0.74
const HIP_X := 0.135
const BODY_Y := 0.70
const THIGH_LEN := 0.38
const SHIN_LEN := 0.30
const ANKLE_H := 0.06
const SHOULDER_Y := 0.52
const ELBOW_Y := -0.24
const HAND_Y := -0.27
const NECK_Y := 0.65

const SKIN := Color(0.52, 0.40, 0.32)
const HAIR := Color(0.085, 0.075, 0.085)
const DARK := Color(0.075, 0.09, 0.11)
const JACKET := Color("#242B33")
const JACKET_PANEL := Color("#2F3740")
const PANTS := Color("#1A1F26")
const BOOT := Color("#111418")
const PACK := Color("#1B2027")
const GUARD_COAT := Color("#1B2636")
const GUARD_TRIM := Color("#101825")
const GUARD_PANEL := Color("#2A3A50")
const GUARD_VEST := Color("#2B394B")
const GUARD_HAT := Color("#0E1622")
const GUARD_SKIN := Color(0.50, 0.45, 0.41)
const GUARD_BROW := Color(0.44, 0.46, 0.50)
const STUN_TINT := Color(0.62, 0.74, 1.0)
const STUN_GLOW := Color(0.35, 0.55, 1.0)

var _kind := ""
var _built := false
var _seed := 0.0
var _t := 0.0
var _phase := 0.0
var _blink_t := 1.6
var _blink_n := 0
var _blink := 0.0
var _land := 0.0
var _was_air := false

# Pesos suavizados de postura (ease-out ~120–200 ms)
var _w_move := 0.0
var _w_run := 0.0
var _w_crouch := 0.0
var _w_air := 0.0
var _w_stun := 0.0
var _w_detain := 0.0
var _w_alert := 0.0
var _w_search := 0.0

var _state := {
	"speed": 0.0, "run": false, "crouch": false, "air": false, "vy": 0.0,
	"stunned": false, "detained": false, "guard_state": "patrol", "hidden": false,
}

# Nós do esqueleto
var _rig: Node3D
var _base_scale := Vector3.ONE
var _body: Node3D
var _head: Node3D
var _leg_l: Node3D
var _leg_r: Node3D
var _knee_l: Node3D
var _knee_r: Node3D
var _foot_l: Node3D
var _foot_r: Node3D
var _arm_l: Node3D
var _arm_r: Node3D
var _elbow_l: Node3D
var _elbow_r: Node3D
var _eye_l: Node3D
var _eye_r: Node3D
var _brow_l: MeshInstance3D
var _brow_r: MeshInstance3D
var _mouth: MeshInstance3D
var _brow_rest_y := 0.214
var _stars: Node3D
var _coat: MeshInstance3D
var _lantern_pivot: Node3D
var _lamp_light: OmniLight3D
var _pupil_nodes: Array = []
var _glint_nodes: Array = []

# Materiais
var _base_mat: StandardMaterial3D
var _trim_mat: StandardMaterial3D
var _light_mat: StandardMaterial3D
var _dark_mat: StandardMaterial3D
var _skin_mat: StandardMaterial3D
var _hair_mat: StandardMaterial3D
var _eye_mat: StandardMaterial3D
var _pupil_mat: StandardMaterial3D
var _glint_mat: StandardMaterial3D
var _accent_mat: StandardMaterial3D
var _bag_mat: StandardMaterial3D
var _lamp_mat: StandardMaterial3D
var _hat_mat: StandardMaterial3D
var _tinted: Array = [] # [StandardMaterial3D, Color] para o flash de atordoamento

# Labels
var _label: Label3D
var _indicator: Label3D
var _label_text := ""
var _label_color := Color.WHITE
var _ind_text := ""
var _ind_color := Color.WHITE
var _ind_pop := 0.0
var _ind_base_y := 2.66
var _label_base_y := 2.14
const INDICATOR_FONT_SIZE := 96
const INDICATOR_PIXEL_SIZE := 0.009
const LABEL_FONT_SIZE := 40
const LABEL_PIXEL_SIZE := 0.008

# ---------------------------------------------------------------------------
# API pública
# ---------------------------------------------------------------------------

func setup(kind_name: String, color: Color) -> void:
	_kind = "guard" if kind_name == "guard" else "fugitive"
	_seed = fposmod(float(get_instance_id() % 997) * 0.137, 1.0)
	_reset_motion()
	_clear()
	_build_materials(color)
	_build_skeleton()
	if _kind == "guard":
		_build_guard()
	else:
		_build_fugitive()
	_build_overlays()
	_built = true
	_apply_label()
	_apply_indicator()
	update(0.0)

func set_label(name_text: String, label_color: Color) -> void:
	_label_text = name_text
	_label_color = label_color
	_apply_label()

func set_indicator(text: String, color: Color) -> void:
	if text != _ind_text:
		_ind_text = text
		_ind_pop = 1.0
	_ind_color = color
	_apply_indicator()

func set_state(state: Dictionary) -> void:
	for k in state.keys():
		_state[k] = state[k]

func update(delta: float) -> void:
	if not _built:
		return
	delta = clampf(delta, 0.0, 0.1)
	_t += delta

	var speed := clampf(float(_state.get("speed", 0.0)), 0.0, 12.0)
	var grounded := not bool(_state.get("air", false))
	var staggered := bool(_state.get("stunned", false))
	var detained := bool(_state.get("detained", false))
	var gstate := str(_state.get("guard_state", "patrol"))
	var chasing := _kind == "guard" and (gstate == "chase" or gstate == "capture")
	var searching := _kind == "guard" and (gstate == "investigate" or gstate == "search")
	var running := bool(_state.get("run", false)) or chasing or speed > 4.2

	_w_move = _ease(_w_move, clampf(speed / 0.9, 0.0, 1.0), delta, 14.0)
	_w_run = _ease(_w_run, 1.0 if running else 0.0, delta, 7.0)
	_w_crouch = _ease(_w_crouch, 1.0 if (bool(_state.get("crouch", false)) and grounded) else 0.0, delta, 12.0)
	_w_air = _ease(_w_air, 0.0 if grounded else 1.0, delta, 11.0)
	_w_stun = _ease(_w_stun, 1.0 if staggered else 0.0, delta, 10.0)
	_w_detain = _ease(_w_detain, 1.0 if detained else 0.0, delta, 9.0)
	_w_alert = _ease(_w_alert, 1.0 if chasing else 0.0, delta, 5.5)
	_w_search = _ease(_w_search, 1.0 if searching else 0.0, delta, 6.0)

	if _was_air and grounded and _w_air > 0.15:
		_land = 1.0
	_was_air = not grounded
	_land = maxf(0.0, _land - delta * 4.5)

	var moving := _w_move * (1.0 - _w_air)
	if speed > 0.12 and grounded:
		_phase += delta * (5.2 + speed * 1.9)

	_pose_body(delta, speed, moving)
	_pose_legs()
	_pose_arms(moving)
	_pose_face(delta)
	_pose_overlays(delta)

# ---------------------------------------------------------------------------
# Construção: esqueleto, materiais e peças
# ---------------------------------------------------------------------------

func _reset_motion() -> void:
	_t = 0.0
	_phase = 0.0
	_land = 0.0
	_was_air = false
	_blink = 0.0
	_blink_t = 1.6
	_w_move = 0.0
	_w_run = 0.0
	_w_crouch = 0.0
	_w_air = 0.0
	_w_stun = 0.0
	_w_detain = 0.0
	_w_alert = 0.0
	_w_search = 0.0

func _clear() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_label = null
	_indicator = null
	_rig = null
	_body = null
	_head = null
	_coat = null
	_lantern_pivot = null
	_lamp_light = null
	_stars = null
	_brow_l = null
	_brow_r = null
	_mouth = null
	_brow_rest_y = 0.214
	_pupil_nodes.clear()
	_glint_nodes.clear()
	_tinted.clear()
	_ind_pop = 0.0

func _pivot(node_name: String, parent: Node, pos: Vector3) -> Node3D:
	var p := Node3D.new()
	p.name = node_name
	p.position = pos
	parent.add_child(p)
	return p

func _mi(mesh: Mesh, mat: Material, pos: Vector3 = Vector3.ZERO, rot: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = mat
	m.position = pos
	m.rotation = rot
	m.scale = scl
	return m

func _sphere(r: float, mat: Material, pos: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE, segs: int = 20, rings: int = 10, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = segs
	s.rings = rings
	return _mi(s, mat, pos, rot, scl)

func _capsule(r: float, h: float, mat: Material, pos: Vector3 = Vector3.ZERO, rot: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE, segs: int = 16, rings: int = 5) -> MeshInstance3D:
	var c := CapsuleMesh.new()
	c.radius = r
	c.height = h
	c.radial_segments = segs
	c.rings = rings
	return _mi(c, mat, pos, rot, scl)

func _cyl(top_r: float, bottom_r: float, h: float, mat: Material, pos: Vector3 = Vector3.ZERO, rot: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE, segs: int = 20) -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.top_radius = top_r
	c.bottom_radius = bottom_r
	c.height = h
	c.radial_segments = segs
	c.rings = 1
	return _mi(c, mat, pos, rot, scl)

func _torus(inner: float, outer: float, mat: Material, pos: Vector3 = Vector3.ZERO, rot: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE, rings: int = 22, ring_segs: int = 8) -> MeshInstance3D:
	var t := TorusMesh.new()
	t.inner_radius = inner
	t.outer_radius = outer
	t.rings = rings
	t.ring_segments = ring_segs
	return _mi(t, mat, pos, rot, scl)

func _box(size: Vector3, mat: Material, pos: Vector3 = Vector3.ZERO, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = size
	return _mi(b, mat, pos, rot)

func _mat(albedo: Color, roughness: float = 0.62, rim: float = 0.5, emission: Color = Color(0, 0, 0), energy: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = albedo
	m.roughness = roughness
	m.metallic = 0.0
	if rim > 0.0:
		m.rim_enabled = true
		m.rim = rim
		m.rim_tint = 0.55
	if energy > 0.0:
		m.emission_enabled = true
		m.emission = emission
		m.emission_energy_multiplier = energy
	return m

func _build_materials(color: Color) -> void:
	_pupil_mat = _mat(Design.INK_DEEP, 0.5, 0.0)
	if _kind == "guard":
		_base_mat = _mat(GUARD_COAT, 0.66, 0.70)
		_trim_mat = _mat(GUARD_TRIM, 0.70, 0.62)
		_light_mat = _mat(GUARD_PANEL, 0.62, 0.62)
		_dark_mat = _mat(Color("#0B1019"), 0.66, 0.64)
		_skin_mat = _mat(GUARD_SKIN, 0.74, 0.4)
		_hair_mat = _mat(GUARD_BROW, 0.68, 0.5)
		_eye_mat = _mat(Design.AMBER_GLOW, 0.3, 0.0, Design.AMBER, 1.6)
		_accent_mat = _mat(Design.AMBER.darkened(0.28), 0.46, 0.2, Design.AMBER, 0.20)
		_bag_mat = _mat(GUARD_VEST, 0.72, 0.62)
		_lamp_mat = _mat(Design.AMBER_GLOW, 0.3, 0.0, Design.AMBER, 2.2)
		_hat_mat = _mat(GUARD_HAT, 0.62, 0.78)
		_glint_mat = _mat(Color.WHITE, 0.3, 0.0)
		_tinted = [[_base_mat, GUARD_COAT], [_trim_mat, GUARD_TRIM], [_bag_mat, GUARD_VEST]]
	else:
		var accent := color.darkened(0.46).lerp(JACKET, 0.42)
		_base_mat = _mat(JACKET, 0.68, 0.58)
		_trim_mat = _mat(PANTS, 0.72, 0.62)
		_light_mat = _mat(JACKET_PANEL, 0.64, 0.56)
		_dark_mat = _mat(BOOT, 0.66, 0.62)
		_skin_mat = _mat(SKIN, 0.74, 0.38)
		_hair_mat = _mat(HAIR, 0.68, 0.55)
		_eye_mat = _mat(Color(0.09, 0.10, 0.11), 0.5, 0.0)
		_glint_mat = _mat(Color(0.72, 0.76, 0.80), 0.4, 0.0)
		_accent_mat = _mat(accent, 0.72, 0.44)
		_bag_mat = _mat(PACK, 0.74, 0.62)
		_lamp_mat = _mat(Design.AMBER_GLOW, 0.3, 0.0, Design.AMBER, 2.2)
		_hat_mat = _mat(Color("#1C2229"), 0.74, 0.56)
		_tinted = [[_base_mat, JACKET], [_trim_mat, PANTS], [_accent_mat, accent]]

func _build_skeleton() -> void:
	_rig = Node3D.new()
	_rig.name = "Rig"
	_base_scale = Vector3.ONE * (1.06 if _kind == "guard" else 1.0)
	_rig.scale = _base_scale
	add_child(_rig)

	_leg_l = _pivot("LegL", _rig, Vector3(-HIP_X, HIP_Y, 0.0))
	_knee_l = _pivot("KneeL", _leg_l, Vector3(0.0, -THIGH_LEN, 0.0))
	_foot_l = _pivot("FootL", _knee_l, Vector3(0.0, -SHIN_LEN, 0.0))
	_leg_r = _pivot("LegR", _rig, Vector3(HIP_X, HIP_Y, 0.0))
	_knee_r = _pivot("KneeR", _leg_r, Vector3(0.0, -THIGH_LEN, 0.0))
	_foot_r = _pivot("FootR", _knee_r, Vector3(0.0, -SHIN_LEN, 0.0))

	_body = _pivot("Body", _rig, Vector3(0.0, BODY_Y, 0.0))
	var arm_x := 0.332 if _kind == "guard" else 0.266
	_arm_l = _pivot("ArmL", _body, Vector3(-arm_x, SHOULDER_Y, 0.0))
	_elbow_l = _pivot("ElbowL", _arm_l, Vector3(0.0, ELBOW_Y, 0.0))
	_arm_r = _pivot("ArmR", _body, Vector3(arm_x, SHOULDER_Y, 0.0))
	_elbow_r = _pivot("ElbowR", _arm_r, Vector3(0.0, ELBOW_Y, 0.0))
	_head = _pivot("Head", _body, Vector3(0.0, NECK_Y, 0.0))

func _build_eye(eye: Node3D, guard_eye: bool) -> void:
	if guard_eye:
		var sclera := _sphere(0.021, _eye_mat, Vector3.ZERO, Vector3(1.05, 0.74, 0.5), 16, 8)
		sclera.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		eye.add_child(sclera)
		var pupil := _sphere(0.0095, _pupil_mat, Vector3(0.0, 0.0, -0.011), Vector3(1.0, 1.15, 0.5), 12, 6)
		pupil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		eye.add_child(pupil)
		_pupil_nodes.append(pupil)
		_glint_nodes.append(null)
	else:
		# Olhos escuros e discretos sob a aba, sem esclera branca de desenho.
		var slit := _sphere(0.018, _eye_mat, Vector3.ZERO, Vector3(1.35, 0.58, 0.55), 14, 7)
		slit.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		eye.add_child(slit)
		var pupil := _sphere(0.009, _pupil_mat, Vector3(0.0, -0.001, -0.007), Vector3(1.1, 1.15, 0.5), 12, 6)
		pupil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		eye.add_child(pupil)
		_pupil_nodes.append(pupil)
		_glint_nodes.append(null)

func _build_stars(parent: Node, y: float) -> void:
	_stars = _pivot("Stars", parent, Vector3(0.0, y, 0.0))
	for i in 3:
		var ang := TAU * float(i) / 3.0
		var holder := _pivot("Star%d" % i, _stars, Vector3(cos(ang) * 0.19, 0.0, sin(ang) * 0.19))
		holder.add_child(_capsule(0.021, 0.125, _accent_mat, Vector3.ZERO, Vector3(0.0, 0.0, PI * 0.5), Vector3.ONE, 8, 3))
		holder.add_child(_capsule(0.021, 0.125, _accent_mat, Vector3.ZERO, Vector3(PI * 0.5, 0.0, 0.0), Vector3.ONE, 8, 3))
	_stars.visible = false

func _build_fugitive() -> void:
	for side in [-1.0, 1.0]:
		var leg: Node3D = _leg_l if side < 0.0 else _leg_r
		var knee: Node3D = _knee_l if side < 0.0 else _knee_r
		var foot: Node3D = _foot_l if side < 0.0 else _foot_r
		# Calça escura com joelho marcado e bota de cano curto.
		leg.add_child(_capsule(0.088, 0.42, _trim_mat, Vector3(0.0, -0.17, 0.0), Vector3.ZERO, Vector3(1.0, 1.0, 0.94), 18, 6))
		knee.add_child(_sphere(0.082, _trim_mat, Vector3(0.0, 0.008, -0.010), Vector3(0.98, 0.86, 1.0), 16, 8))
		knee.add_child(_capsule(0.076, 0.36, _trim_mat, Vector3(0.0, -0.13, 0.0), Vector3.ZERO, Vector3(1.0, 1.0, 0.95), 18, 6))
		knee.add_child(_cyl(0.078, 0.086, 0.13, _dark_mat, Vector3(0.0, -0.240, 0.0), Vector3.ZERO, Vector3(1.0, 1.0, 1.02), 16))
		foot.add_child(_cyl(0.084, 0.090, 0.062, _dark_mat, Vector3(0.0, 0.028, 0.0), Vector3.ZERO, Vector3.ONE, 16))
		foot.add_child(_capsule(0.068, 0.275, _dark_mat, Vector3(0.0, 0.012, -0.060), Vector3(PI * 0.5, 0.0, 0.0), Vector3(0.96, 1.0, 0.86), 18, 6))
		foot.add_child(_sphere(0.064, _light_mat, Vector3(0.0, 0.012, -0.158), Vector3(1.0, 0.80, 0.72), 16, 8))
		foot.add_child(_box(Vector3(0.165, 0.022, 0.295), _dark_mat, Vector3(0.0, -0.052, -0.058)))

	# Tronco afilado de jaqueta + ombros e barra.
	_body.add_child(_capsule(0.200, 0.64, _base_mat, Vector3(0.0, 0.29, 0.0), Vector3.ZERO, Vector3(1.06, 1.0, 0.78), 24, 9))
	_body.add_child(_capsule(0.096, 0.54, _base_mat, Vector3(0.0, 0.500, 0.0), Vector3(0.0, 0.0, PI * 0.5), Vector3(1.0, 1.0, 1.42), 20, 7))
	_body.add_child(_cyl(0.196, 0.176, 0.115, _base_mat, Vector3(0.0, 0.062, 0.0), Vector3.ZERO, Vector3(1.05, 1.0, 0.80), 22))
	# Faixa de zíper e bolso em acento dessaturado.
	_body.add_child(_box(Vector3(0.020, 0.235, 0.012), _accent_mat, Vector3(0.0, 0.305, -0.158)))
	_body.add_child(_box(Vector3(0.135, 0.050, 0.014), _light_mat, Vector3(0.0, 0.140, -0.146)))
	# Capuz caído + gola alta.
	_body.add_child(_sphere(0.150, _light_mat, Vector3(0.0, 0.600, 0.105), Vector3(1.14, 0.74, 0.92), 22, 10))
	_body.add_child(_torus(0.088, 0.196, _base_mat, Vector3(0.0, 0.622, 0.005), Vector3(0.10, 0.0, 0.0), Vector3(1.05, 0.95, 1.0), 24, 9))
	_body.add_child(_torus(0.078, 0.166, _accent_mat, Vector3(0.0, 0.644, 0.0), Vector3(0.10, 0.0, 0.0), Vector3(1.06, 0.58, 1.0), 24, 8))
	# Cinto discreto.
	_body.add_child(_torus(0.166, 0.193, _dark_mat, Vector3(0.0, 0.108, 0.0), Vector3.ZERO, Vector3(1.0, 1.0, 0.80), 22, 7))
	# Mochila pequena nas costas com faixa na cor do jogador e alças.
	_body.add_child(_sphere(0.162, _bag_mat, Vector3(0.0, 0.365, 0.185), Vector3(0.86, 1.08, 0.52), 22, 11))
	_body.add_child(_box(Vector3(0.165, 0.026, 0.030), _accent_mat, Vector3(0.0, 0.452, 0.262)))
	_body.add_child(_box(Vector3(0.085, 0.095, 0.022), _dark_mat, Vector3(0.0, 0.250, 0.264)))
	for sx in [-1.0, 1.0]:
		var strap := _capsule(0.016, 0.34, _dark_mat, Vector3(0.112 * sx, 0.455, -0.150), Vector3(0.14, 0.0, 0.0), Vector3(1.0, 1.0, 0.5), 12, 5)
		strap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_body.add_child(strap)

	# Braços com cotovelo, punho e luva escura.
	for side in [-1.0, 1.0]:
		var arm: Node3D = _arm_l if side < 0.0 else _arm_r
		var elbow: Node3D = _elbow_l if side < 0.0 else _elbow_r
		arm.add_child(_sphere(0.086, _base_mat, Vector3.ZERO, Vector3(1.0, 0.92, 0.98), 20, 9))
		arm.add_child(_capsule(0.064, 0.28, _base_mat, Vector3(0.0, -0.115, 0.0), Vector3.ZERO, Vector3.ONE, 18, 6))
		elbow.add_child(_sphere(0.060, _base_mat, Vector3.ZERO, Vector3.ONE, 18, 9))
		elbow.add_child(_capsule(0.056, 0.24, _base_mat, Vector3(0.0, -0.10, 0.0), Vector3.ZERO, Vector3.ONE, 18, 6))
		elbow.add_child(_cyl(0.058, 0.054, 0.050, _light_mat, Vector3(0.0, -0.196, 0.0), Vector3.ZERO, Vector3.ONE, 18))
		elbow.add_child(_sphere(0.050, _dark_mat, Vector3(0.0, HAND_Y + 0.012, -0.004), Vector3(0.92, 1.14, 0.96), 18, 9))

	# Pescoço e cabeça em proporção humana.
	_head.add_child(_cyl(0.050, 0.058, 0.13, _skin_mat, Vector3(0.0, 0.020, 0.0), Vector3.ZERO, Vector3.ONE, 16))
	_head.add_child(_sphere(0.155, _skin_mat, Vector3(0.0, 0.178, 0.0), Vector3(0.88, 1.07, 0.95), 24, 12))
	for sx in [-1.0, 1.0]:
		_head.add_child(_sphere(0.030, _skin_mat, Vector3(0.133 * sx, 0.172, 0.012), Vector3(0.50, 1.0, 0.82), 12, 6))
	# Capuz fechado por cima da cabeça: só o rosto aparece na abertura.
	_head.add_child(_sphere(0.188, _light_mat, Vector3(0.0, 0.212, 0.038), Vector3(0.94, 0.90, 0.92), 24, 12))
	_head.add_child(_sphere(0.150, _base_mat, Vector3(0.0, 0.230, 0.085), Vector3(0.98, 0.96, 0.90), 22, 11))
	# Debrum do capuz em volta do rosto, com a cor do jogador dessaturada.
	var rim := _torus(0.102, 0.136, _accent_mat, Vector3(0.0, 0.186, -0.080), Vector3(PI * 0.5 + 0.14, 0.0, 0.0), Vector3(0.86, 1.04, 0.90), 26, 9)
	rim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_head.add_child(rim)
	# Abertura frontal do capuz: um pouco mais escura para dar profundidade ao rosto.
	_head.add_child(_sphere(0.142, _base_mat, Vector3(0.0, 0.186, 0.020), Vector3(0.92, 0.98, 0.72), 22, 10))
	# Pala curta do capuz: sombra sobre os olhos.
	var brim := _capsule(0.022, 0.190, _light_mat, Vector3(0.0, 0.262, -0.122), Vector3(PI * 0.5 + 0.22, 0.0, 0.0), Vector3(1.0, 1.0, 0.26), 16, 6)
	brim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_head.add_child(brim)

	_eye_l = _pivot("EyeL", _head, Vector3(-0.052, 0.182, -0.140))
	_eye_r = _pivot("EyeR", _head, Vector3(0.052, 0.182, -0.140))
	_build_eye(_eye_l, false)
	_build_eye(_eye_r, false)

	_brow_rest_y = 0.212
	_brow_l = _capsule(0.011, 0.060, _hair_mat, Vector3(-0.052, _brow_rest_y, -0.142), Vector3(0.0, 0.34, PI * 0.5), Vector3.ONE, 12, 5)
	_brow_r = _capsule(0.011, 0.060, _hair_mat, Vector3(0.052, _brow_rest_y, -0.142), Vector3(0.0, -0.34, PI * 0.5), Vector3.ONE, 12, 5)
	_brow_l.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_brow_r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_head.add_child(_brow_l)
	_head.add_child(_brow_r)

	_mouth = _sphere(0.020, _pupil_mat, Vector3(0.0, 0.102, -0.140), Vector3(1.5, 0.34, 0.35), 14, 6)
	_mouth.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_head.add_child(_mouth)

	_build_stars(_body, 1.22)

func _build_guard() -> void:
	for side in [-1.0, 1.0]:
		var leg: Node3D = _leg_l if side < 0.0 else _leg_r
		var knee: Node3D = _knee_l if side < 0.0 else _knee_r
		var foot: Node3D = _foot_l if side < 0.0 else _foot_r
		leg.add_child(_capsule(0.084, 0.42, _trim_mat, Vector3(0.0, -0.17, 0.0), Vector3.ZERO, Vector3(1.0, 1.0, 0.94), 18, 6))
		knee.add_child(_capsule(0.076, 0.36, _trim_mat, Vector3(0.0, -0.13, 0.0), Vector3.ZERO, Vector3(1.0, 1.0, 0.95), 18, 6))
		knee.add_child(_cyl(0.082, 0.090, 0.16, _dark_mat, Vector3(0.0, -0.235, 0.0), Vector3.ZERO, Vector3(1.0, 1.0, 1.02), 16))
		foot.add_child(_cyl(0.088, 0.094, 0.062, _dark_mat, Vector3(0.0, 0.028, 0.0), Vector3.ZERO, Vector3.ONE, 16))
		foot.add_child(_capsule(0.070, 0.285, _dark_mat, Vector3(0.0, 0.012, -0.062), Vector3(PI * 0.5, 0.0, 0.0), Vector3(0.96, 1.0, 0.86), 18, 6))
		foot.add_child(_box(Vector3(0.170, 0.022, 0.300), _dark_mat, Vector3(0.0, -0.052, -0.060)))

	# Casaco de uniforme com barra cônica + tronco + ombros.
	_coat = _cyl(0.214, 0.286, 0.44, _base_mat, Vector3(0.0, 0.030, 0.0), Vector3.ZERO, Vector3(1.0, 1.0, 0.82), 26)
	_body.add_child(_coat)
	_body.add_child(_capsule(0.198, 0.62, _base_mat, Vector3(0.0, 0.315, 0.0), Vector3.ZERO, Vector3(1.10, 1.0, 0.80), 24, 9))
	_body.add_child(_capsule(0.098, 0.58, _base_mat, Vector3(0.0, 0.508, 0.0), Vector3(0.0, 0.0, PI * 0.5), Vector3(1.0, 1.0, 1.42), 20, 7))
	# Colete tático escuro com duas faixas refletivas discretas.
	_body.add_child(_capsule(0.196, 0.40, _bag_mat, Vector3(0.0, 0.365, 0.0), Vector3.ZERO, Vector3(1.10, 1.0, 0.83), 22, 8))
	for vy in [0.292, 0.430]:
		_body.add_child(_cyl(0.204, 0.204, 0.026, _light_mat, Vector3(0.0, vy, 0.0), Vector3.ZERO, Vector3(1.11, 1.0, 0.82), 24))
	# Gola alta e dragonas.
	_body.add_child(_torus(0.092, 0.205, _light_mat, Vector3(0.0, 0.632, 0.006), Vector3(0.08, 0.0, 0.0), Vector3(1.04, 0.95, 0.95), 24, 9))
	for sx in [-1.0, 1.0]:
		var ep := _sphere(0.036, _accent_mat, Vector3(0.300 * sx, 0.590, 0.0), Vector3(1.1, 0.40, 0.85), 14, 7)
		ep.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_body.add_child(ep)
	# Botões e cinto.
	for by in [0.52, 0.44, 0.36]:
		var btn := _sphere(0.017, _accent_mat, Vector3(0.0, by, -0.170), Vector3(1.0, 1.0, 0.5), 12, 6)
		btn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_body.add_child(btn)
	_body.add_child(_torus(0.166, 0.194, _dark_mat, Vector3(0.0, 0.120, 0.0), Vector3.ZERO, Vector3(1.0, 1.0, 0.80), 22, 7))
	_body.add_child(_box(Vector3(0.070, 0.050, 0.035), _accent_mat, Vector3(0.0, 0.120, -0.158)))

	# Braços com mangas de casaco e luvas escuras.
	for side in [-1.0, 1.0]:
		var arm: Node3D = _arm_l if side < 0.0 else _arm_r
		var elbow: Node3D = _elbow_l if side < 0.0 else _elbow_r
		arm.add_child(_sphere(0.098, _base_mat, Vector3.ZERO, Vector3(1.0, 0.92, 0.98), 20, 9))
		arm.add_child(_capsule(0.072, 0.30, _base_mat, Vector3(0.0, -0.115, 0.0), Vector3.ZERO, Vector3.ONE, 18, 6))
		elbow.add_child(_sphere(0.066, _base_mat, Vector3.ZERO, Vector3.ONE, 18, 9))
		elbow.add_child(_capsule(0.062, 0.26, _base_mat, Vector3(0.0, -0.105, 0.0), Vector3.ZERO, Vector3.ONE, 18, 6))
		elbow.add_child(_cyl(0.064, 0.060, 0.052, _light_mat, Vector3(0.0, -0.200, 0.0), Vector3.ZERO, Vector3.ONE, 18))
		elbow.add_child(_sphere(0.056, _dark_mat, Vector3(0.0, HAND_Y + 0.012, -0.004), Vector3(0.94, 1.12, 0.96), 18, 9))

	# Cabeça de vigia: rosto sisudo, nariz, bigode grisalho, olhos âmbar pequenos.
	_head.add_child(_cyl(0.054, 0.062, 0.13, _skin_mat, Vector3(0.0, 0.020, 0.0), Vector3.ZERO, Vector3.ONE, 16))
	_head.add_child(_sphere(0.158, _skin_mat, Vector3(0.0, 0.180, 0.0), Vector3(0.90, 1.08, 0.96), 24, 12))
	for sx in [-1.0, 1.0]:
		_head.add_child(_sphere(0.032, _skin_mat, Vector3(0.138 * sx, 0.175, 0.012), Vector3(0.50, 1.0, 0.82), 12, 6))
	_head.add_child(_sphere(0.034, _skin_mat, Vector3(0.0, 0.160, -0.140), Vector3(0.80, 1.0, 0.95), 14, 7))
	for sx in [-1.0, 1.0]:
		var mo := _capsule(0.014, 0.070, _hair_mat, Vector3(0.035 * sx, 0.112, -0.138), Vector3(0.0, 0.26 * sx, 0.22 * sx), Vector3.ONE, 12, 5)
		mo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_head.add_child(mo)

	_eye_l = _pivot("EyeL", _head, Vector3(-0.054, 0.186, -0.142))
	_eye_r = _pivot("EyeR", _head, Vector3(0.054, 0.186, -0.142))
	_build_eye(_eye_l, true)
	_build_eye(_eye_r, true)

	_brow_rest_y = 0.216
	_brow_l = _capsule(0.014, 0.072, _hair_mat, Vector3(-0.054, _brow_rest_y, -0.144), Vector3(0.0, 0.34, PI * 0.5 - 0.26), Vector3.ONE, 12, 5)
	_brow_r = _capsule(0.014, 0.072, _hair_mat, Vector3(0.054, _brow_rest_y, -0.144), Vector3(0.0, -0.34, PI * 0.5 + 0.26), Vector3.ONE, 12, 5)
	_brow_l.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_brow_r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_head.add_child(_brow_l)
	_head.add_child(_brow_r)

	# Quepe: copa, faixa e pala.
	_head.add_child(_cyl(0.122, 0.130, 0.072, _hat_mat, Vector3(0.0, 0.294, 0.004), Vector3.ZERO, Vector3(0.94, 1.0, 0.98), 24))
	_head.add_child(_cyl(0.164, 0.128, 0.074, _hat_mat, Vector3(0.0, 0.352, 0.004), Vector3.ZERO, Vector3(0.94, 1.0, 0.98), 24))
	_head.add_child(_cyl(0.128, 0.134, 0.026, _light_mat, Vector3(0.0, 0.279, 0.004), Vector3.ZERO, Vector3(0.94, 1.0, 0.98), 24))
	var visor := _capsule(0.030, 0.200, _hat_mat, Vector3(0.0, 0.266, -0.132), Vector3(PI * 0.5 + 0.16, 0.0, 0.0), Vector3(1.0, 1.0, 0.30), 16, 6)
	_head.add_child(visor)
	var badge := _sphere(0.020, _accent_mat, Vector3(0.0, 0.322, -0.128), Vector3(1.0, 1.0, 0.45), 12, 6)
	badge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_head.add_child(badge)

	# Lanterna tática na mão direita: aponta para frente quando o braço levanta.
	_lantern_pivot = _pivot("LanternPivot", _elbow_r, Vector3(0.0, HAND_Y, 0.0))
	_lantern_pivot.scale = Vector3.ONE * 1.12
	_lantern_pivot.add_child(_cyl(0.020, 0.018, 0.10, _dark_mat, Vector3(0.0, -0.030, 0.0), Vector3.ZERO, Vector3.ONE, 16))
	_lantern_pivot.add_child(_torus(0.018, 0.024, _accent_mat, Vector3(0.0, 0.020, 0.0), Vector3.ZERO, Vector3.ONE, 16, 6))
	_lantern_pivot.add_child(_cyl(0.023, 0.020, 0.032, _dark_mat, Vector3(0.0, -0.088, 0.0), Vector3.ZERO, Vector3.ONE, 16))
	_lantern_pivot.add_child(_cyl(0.036, 0.023, 0.052, _dark_mat, Vector3(0.0, -0.126, 0.0), Vector3.ZERO, Vector3.ONE, 18))
	_lantern_pivot.add_child(_torus(0.028, 0.038, _light_mat, Vector3(0.0, -0.150, 0.0), Vector3.ZERO, Vector3.ONE, 18, 6))
	_lantern_pivot.add_child(_cyl(0.029, 0.029, 0.008, _lamp_mat, Vector3(0.0, -0.152, 0.0), Vector3.ZERO, Vector3.ONE, 16))
	_lamp_light = OmniLight3D.new()
	_lamp_light.name = "LanternLight"
	_lamp_light.light_color = Color(1.0, 0.80, 0.48)
	_lamp_light.light_energy = 1.15
	_lamp_light.omni_range = 5.5
	_lamp_light.omni_attenuation = 1.5
	_lamp_light.shadow_enabled = false
	_lamp_light.position = Vector3(0.0, -0.165, 0.0)
	_lantern_pivot.add_child(_lamp_light)

	_build_stars(_body, 1.50)

func _build_overlays() -> void:
	if _kind == "guard":
		_label_base_y = 2.60
		_ind_base_y = 3.14
	else:
		_label_base_y = 2.14
		_ind_base_y = 2.66
	var font := Design.font_bold()

	_label = Label3D.new()
	_label.name = "Label"
	if font != null:
		_label.font = font
	_label.font_size = LABEL_FONT_SIZE
	_label.pixel_size = LABEL_PIXEL_SIZE
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.outline_size = 10
	_label.outline_modulate = Color(0.0, 0.0, 0.0, 0.85)
	_label.position = Vector3(0.0, _label_base_y, 0.0)
	add_child(_label)

	_indicator = Label3D.new()
	_indicator.name = "Indicator"
	if font != null:
		_indicator.font = font
	_indicator.font_size = INDICATOR_FONT_SIZE
	_indicator.pixel_size = INDICATOR_PIXEL_SIZE
	_indicator.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_indicator.outline_size = 16
	_indicator.outline_modulate = Color(0.0, 0.0, 0.0, 0.85)
	_indicator.position = Vector3(0.0, _ind_base_y, 0.0)
	add_child(_indicator)

func _apply_label() -> void:
	if _label == null:
		return
	_label.text = _label_text
	_label.modulate = _label_color
	_label.visible = not _label_text.is_empty() and not bool(_state.get("hidden", false))

func _apply_indicator() -> void:
	if _indicator == null:
		return
	_indicator.text = _ind_text
	_indicator.modulate = _ind_color
	_indicator.visible = not _ind_text.is_empty()

# ---------------------------------------------------------------------------
# Animação procedural
# ---------------------------------------------------------------------------

func _ease(cur: float, target: float, delta: float, rate: float) -> float:
	return lerpf(cur, target, 1.0 - exp(-rate * delta))

func _pose_body(_delta: float, _speed: float, moving: float) -> void:
	var run_f := _w_run
	var crouch := _w_crouch * (1.0 - _w_detain) * (1.0 - 0.5 * _w_stun)
	var det := _w_detain
	var stun := _w_stun
	var alert := _w_alert
	var air_w := _w_air
	var idle := clampf(1.0 - _w_move, 0.0, 1.0) * (1.0 - air_w) * (1.0 - det) * (1.0 - stun)
	var breath := sin(_t * 2.1 + _seed * 6.0)

	# Tronco: respiração, inclinação para frente ao correr/agachar, caimento quando detido
	var lean := -0.30 * crouch - 0.14 * run_f * moving - 0.34 * det - 0.02 * air_w - 0.26 * alert
	lean += 0.018 * breath * idle + 0.06 * stun * sin(_t * 6.7 + _seed * 2.0)
	_body.rotation.x = lean
	_body.rotation.y = sin(_phase) * 0.09 * moving * (1.0 - det) * (1.0 - stun)
	_body.rotation.z = sin(_phase) * 0.03 * moving + 0.07 * stun * sin(_t * 5.3 + _seed)

	# Cabeça: olha em volta parado, compensa a inclinação do tronco
	var head_x := 0.22 * crouch + 0.12 * run_f * moving + 0.10 * air_w - 0.46 * det
	head_x += -0.02 * breath + 0.24 * stun * sin(_t * 7.1 + _seed * 1.7)
	_head.rotation.x = head_x
	_head.rotation.z = 0.22 * stun * sin(_t * 8.9 + _seed * 1.3)
	if _kind == "guard":
		var scan_amp := 0.34 + 0.26 * _w_search
		var scan_rate := 0.85 + 0.55 * _w_search
		_head.rotation.y = sin(_t * scan_rate + _seed * 2.0) * scan_amp * (1.0 - moving * 0.65) * (1.0 - alert) * (1.0 - stun)
		if _w_search > 0.01:
			_head.rotation.x += -0.10 * _w_search - 0.05 * sin(_t * 1.7 + _seed) * _w_search
	else:
		_head.rotation.y = sin(_t * 0.62 + _seed * 2.3) * 0.26 * idle - sin(_phase) * 0.05 * moving
		_head.rotation.y += 0.20 * _w_alert * sin(_t * 3.1)

	# Escala do root interno: squash no pouso
	var squash := _land * (1.0 - air_w)
	_rig.scale = _base_scale * Vector3(1.0 + 0.07 * squash, 1.0 - 0.12 * squash, 1.0 + 0.07 * squash)
	_rig.rotation.x = 0.06 * stun * sin(_t * 6.7 + _seed * 0.8) + 0.03 * stun * sin(_t * 3.1)
	_rig.rotation.z = 0.15 * stun * sin(_t * 8.3 + _seed * 1.3)
	_rig.rotation.y = 0.05 * stun * sin(_t * 5.1 + _seed)

func _pose_legs() -> void:
	var run_f := _w_run
	var crouch := _w_crouch * (1.0 - _w_detain) * (1.0 - 0.5 * _w_stun)
	var det := _w_detain
	var stun := _w_stun
	var air_w := _w_air
	var moving := _w_move * (1.0 - air_w)

	var amp := lerpf(0.44, 0.84, run_f) * moving * (1.0 - det * 0.9) * (1.0 - 0.42 * crouch) * (1.0 - 0.75 * stun)
	var th_l := sin(_phase) * amp
	var th_r := -sin(_phase) * amp
	var knife := lerpf(0.55, 1.15, run_f) * moving * (1.0 - det) * (1.0 - 0.4 * crouch) * (1.0 - 0.7 * stun)
	var kn_l := -(0.10 + knife * (0.30 * (0.5 - 0.5 * sin(_phase)) + 0.70 * maxf(0.0, cos(_phase))))
	var kn_r := -(0.10 + knife * (0.30 * (0.5 + 0.5 * sin(_phase)) + 0.70 * maxf(0.0, -cos(_phase))))

	# Agachamento: coxa à frente e joelho dobrado mantendo a planta do pé no chão
	th_l += 1.16 * crouch
	th_r += 1.16 * crouch
	kn_l -= 1.80 * crouch
	kn_r -= 1.80 * crouch

	# Joelhos amortecem no pouso e ficam levemente dobrados quando detido/atordoado
	var soft := 0.52 * _land * (1.0 - air_w) + 0.30 * det + 0.25 * stun
	th_l += soft * 0.55
	th_r += soft * 0.55
	kn_l -= soft * 1.1
	kn_r -= soft * 1.1

	# Pulo: pernas encolhem (mais ao subir; estendem um pouco na queda)
	var vy := float(_state.get("vy", 0.0))
	var tuck := clampf(0.62 + vy * 0.085, 0.30, 1.0)
	if air_w > 0.0:
		th_l = lerpf(th_l, 0.78 * tuck + 0.10, air_w)
		kn_l = lerpf(kn_l, -1.35 * tuck, air_w)
		th_r = lerpf(th_r, 0.36 * tuck + 0.05, air_w)
		kn_r = lerpf(kn_r, -0.85 * tuck, air_w)

	# Pseudo-IK: o quadril acompanha a perna de apoio para o pé mais baixo tocar o chão
	var reach_l := THIGH_LEN * cos(th_l) + SHIN_LEN * cos(th_l + kn_l) + ANKLE_H
	var reach_r := THIGH_LEN * cos(th_r) + SHIN_LEN * cos(th_r + kn_r) + ANKLE_H
	var hip_y := clampf(maxf(reach_l, reach_r), 0.30, HIP_Y + 0.02)
	_leg_l.position.y = hip_y
	_leg_r.position.y = hip_y
	_body.position.y = BODY_Y + (hip_y - HIP_Y)

	_leg_l.rotation.x = th_l
	_leg_r.rotation.x = th_r
	_leg_l.rotation.z = -0.05 * crouch - 0.12 * stun - 0.03 * det
	_leg_r.rotation.z = 0.05 * crouch + 0.12 * stun + 0.03 * det
	_knee_l.rotation.x = kn_l
	_knee_r.rotation.x = kn_r
	var flatten := lerpf(0.82, 0.35, air_w)
	_foot_l.rotation.x = -(th_l + kn_l) * flatten + 0.10 * maxf(0.0, -sin(_phase)) * amp
	_foot_r.rotation.x = -(th_r + kn_r) * flatten + 0.10 * maxf(0.0, sin(_phase)) * amp

func _pose_arms(moving: float) -> void:
	var run_f := _w_run
	var crouch := _w_crouch * (1.0 - _w_detain) * (1.0 - 0.5 * _w_stun)
	var det := _w_detain
	var stun := _w_stun
	var air_w := _w_air
	var alert := _w_alert
	var idle := clampf(1.0 - _w_move, 0.0, 1.0) * (1.0 - air_w) * (1.0 - det) * (1.0 - stun)
	var breath := sin(_t * 2.1 + _seed * 6.0)

	var arm_amp := lerpf(0.48, 0.95, run_f) * moving * (1.0 - det) * (1.0 - 0.35 * crouch) * (1.0 - 0.7 * stun)
	var al_x := -sin(_phase) * arm_amp + 0.05 * sin(_t * 1.7 + _seed * 3.0) * idle
	var ar_x := sin(_phase) * arm_amp + 0.05 * sin(_t * 1.7 + _seed * 3.0 + 1.1) * idle
	var bend := lerpf(0.30, 1.15, run_f) * moving
	var el_l := 0.30 + bend * (0.72 + 0.28 * maxf(0.0, -sin(_phase))) + 0.05 * breath * idle
	var el_r := 0.30 + bend * (0.72 + 0.28 * maxf(0.0, sin(_phase))) + 0.05 * breath * idle
	var out_l := 0.13 + 0.06 * run_f + 0.12 * crouch
	var out_r := out_l

	# Pulo: braços à frente/abertos para equilíbrio
	al_x = lerpf(al_x, 0.55, air_w)
	ar_x = lerpf(ar_x, 0.55, air_w)
	el_l = lerpf(el_l, 0.75, air_w)
	el_r = lerpf(el_r, 0.75, air_w)
	out_l = lerpf(out_l, 0.52, air_w)
	out_r = lerpf(out_r, 0.52, air_w)

	# Agachamento: braços à frente, cotovelos dobrados
	al_x += 0.32 * crouch
	ar_x += 0.32 * crouch
	el_l += 0.62 * crouch
	el_r += 0.62 * crouch
	out_l += 0.10 * crouch
	out_r += 0.10 * crouch

	# Vigia: mão direita segura a lanterna à frente; esquerda balança
	if _kind == "guard":
		var gx := 0.80 + 0.05 * sin(_phase) * moving
		var ge := 0.62 - 0.05 * sin(_phase) * moving
		var go := 0.16
		gx = lerpf(gx, 1.02, _w_search)
		ge = lerpf(ge, 0.82, _w_search)
		go = lerpf(go, 0.22, _w_search)
		gx = lerpf(gx, 1.12 + 0.08 * sin(_phase) * moving, alert)
		ge = lerpf(ge, 0.55, alert)
		go = lerpf(go, 0.14, alert)
		ar_x = gx
		el_r = ge
		out_r = go
		al_x *= 0.85

	# Atordoado: braços abertos oscilando
	var wob := sin(_t * 7.5 + _seed * 2.0)
	al_x = lerpf(al_x, 0.30 + 0.12 * wob, stun)
	ar_x = lerpf(ar_x, 0.30 - 0.12 * wob, stun)
	el_l = lerpf(el_l, 0.45, stun)
	el_r = lerpf(el_r, 0.45, stun)
	out_l = lerpf(out_l, 0.62 + 0.08 * wob, stun)
	out_r = lerpf(out_r, 0.62 - 0.08 * wob, stun)

	# Detido: mãos juntas à frente (algemadas)
	al_x = lerpf(al_x, 0.42, det)
	ar_x = lerpf(ar_x, 0.42, det)
	el_l = lerpf(el_l, 0.95, det)
	el_r = lerpf(el_r, 0.95, det)
	out_l = lerpf(out_l, -0.24, det)
	out_r = lerpf(out_r, -0.24, det)

	_arm_l.rotation = Vector3(al_x, 0.0, -out_l)
	_arm_r.rotation = Vector3(ar_x, 0.0, out_r)
	_elbow_l.rotation.x = el_l
	_elbow_r.rotation.x = el_r

	if _lantern_pivot != null:
		var swing := sin(_phase) * 0.06 * moving + 0.025 * sin(_t * 1.8 + _seed)
		_lantern_pivot.rotation.x = 0.10 + swing
		_lantern_pivot.rotation.z = 0.03 * sin(_t * 2.2 + _seed)

func _pose_face(_delta: float) -> void:
	var stun := _w_stun
	var det := _w_detain
	var alert := _w_alert
	var air_w := _w_air
	var wide := clampf(maxf(stun, maxf(alert, 0.55 * air_w)), 0.0, 1.0)

	var base_open := 0.88 if _kind == "guard" else 1.0
	var eye_open := base_open * (1.0 + 0.34 * wide) * (1.0 - 0.46 * det)
	_blink_t -= _delta
	if _blink_t <= 0.0:
		_blink_t = 2.4 + fposmod(_seed * 3.1 + float(_blink_n) * 0.77, 1.9)
		_blink_n += 1
		_blink = 1.0
	_blink = maxf(0.0, _blink - _delta * 8.5)
	if wide < 0.4 and det < 0.5:
		eye_open *= 1.0 - 0.86 * _blink

	var pupil_s := (1.0 + 0.10 * alert) * (1.0 - 0.38 * stun) * (1.0 - 0.15 * det)
	for i in 2:
		var eye: Node3D = _eye_l if i == 0 else _eye_r
		eye.scale = Vector3(1.0 + 0.12 * wide, eye_open, 1.0)
		var pupil: MeshInstance3D = _pupil_nodes[i]
		pupil.position.x = 0.011 * stun * sin(_t * 10.5 + float(i) * 2.1)
		pupil.scale = Vector3(pupil_s, 1.12 * pupil_s, 0.5)
		var glint: MeshInstance3D = _glint_nodes[i]
		if glint != null:
			glint.scale = Vector3.ONE * (1.0 + 0.15 * wide) * (1.0 - 0.6 * stun)

	if _kind == "guard":
		_eye_mat.emission_energy_multiplier = 1.9 + 1.1 * alert + 0.5 * stun - 0.7 * det
		_eye_mat.albedo_color = Design.AMBER_GLOW.lerp(Color(0.85, 0.92, 1.0), stun * 0.6)
	else:
		_eye_mat.emission_energy_multiplier = 0.35 + 0.25 * wide

	if _brow_l != null and _brow_r != null:
		var rest_y := _brow_rest_y
		var raise_y := 0.03 * maxf(stun, alert) + 0.012 * det if _kind != "guard" else 0.02 * stun + 0.014 * alert
		if _kind == "guard":
			var angry := (0.26 + 0.18 * alert) * (1.0 - 0.55 * stun) * (1.0 - 0.6 * det)
			_brow_l.rotation.z = PI * 0.5 - angry
			_brow_r.rotation.z = PI * 0.5 + angry
		else:
			var sad := 0.18 * det + 0.10 * stun
			_brow_l.rotation.z = PI * 0.5 + sad
			_brow_r.rotation.z = PI * 0.5 - sad
		_brow_l.position.y = rest_y + raise_y
		_brow_r.position.y = rest_y + raise_y

	if _mouth != null:
		var open_m := clampf(0.85 * stun + 0.55 * alert + 0.30 * air_w, 0.0, 1.0)
		_mouth.scale = Vector3(1.5 * (1.0 + 0.10 * wide - 0.25 * det), 0.34 + 1.35 * open_m, 0.35)

func _pose_overlays(_delta: float) -> void:
	# Flash azulado + brilho no atordoamento
	for entry in _tinted:
		var m: StandardMaterial3D = entry[0]
		var base: Color = entry[1]
		m.albedo_color = base.lerp(STUN_TINT, _w_stun * 0.85)
		if _w_stun > 0.02:
			m.emission_enabled = true
			m.emission = STUN_GLOW
			m.emission_energy_multiplier = 0.55 * _w_stun
		else:
			m.emission_enabled = false

	# Estrelinhas do atordoamento
	if _stars != null:
		_stars.visible = _w_stun > 0.05
		_stars.scale = Vector3.ONE * clampf(_w_stun * 1.1, 0.0, 1.0)
		_stars.rotation.y = _t * 4.6

	# Casaco: leve onda ao andar/correr
	if _coat != null:
		var moving := _w_move * (1.0 - _w_air)
		var flare := 0.09 * _w_run * moving
		_coat.scale = Vector3(1.0 + 0.035 * sin(_phase * 2.0) * moving + flare, 1.0 - 0.05 * flare, 0.82 * (1.0 + 0.03 * cos(_phase * 2.0) * moving + flare))
		_coat.rotation.x = -0.17 * _w_run * moving

	# Lanterna: luz e vidro apagam com o atordoamento/rendição
	if _lamp_light != null:
		var dim := 1.0 - 0.82 * _w_stun - 0.6 * _w_detain
		_lamp_light.light_energy = (1.15 + 0.07 * sin(_t * 6.5)) * clampf(dim, 0.0, 1.0)
		_mat_energy(_lamp_mat, 2.2 * clampf(dim, 0.0, 1.0))

	# Nome / indicador
	if _label != null:
		_label.visible = not _label_text.is_empty() and not bool(_state.get("hidden", false))
	if _indicator != null:
		_indicator.visible = not _ind_text.is_empty()
		_ind_pop = maxf(0.0, _ind_pop - _delta * 3.2)
		_indicator.position.y = _ind_base_y + 0.06 * sin(_t * 4.0) + 0.18 * _ind_pop
		_indicator.scale = Vector3.ONE * (1.0 + 0.55 * _ind_pop)

func _mat_energy(m: StandardMaterial3D, energy: float) -> void:
	if m.emission_enabled:
		m.emission_energy_multiplier = energy
