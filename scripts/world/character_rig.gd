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

const SKIN := Color(0.92, 0.74, 0.58)
const HAIR := Color(0.105, 0.085, 0.095)
const DARK := Color(0.075, 0.09, 0.13)
const GUARD_COAT := Color(0.095, 0.135, 0.205)
const GUARD_TRIM := Color(0.055, 0.075, 0.115)
const GUARD_HAT := Color(0.05, 0.066, 0.104)
const GUARD_SKIN := Color(0.66, 0.61, 0.58)
const GUARD_BROW := Color(0.56, 0.58, 0.64)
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
		_base_mat = _mat(GUARD_COAT, 0.64, 0.72)
		_trim_mat = _mat(GUARD_TRIM, 0.68, 0.62)
		_light_mat = _mat(Design.LINE, 0.62, 0.6)
		_dark_mat = _mat(DARK * 0.62, 0.68, 0.65)
		_skin_mat = _mat(GUARD_SKIN, 0.74, 0.4)
		_hair_mat = _mat(GUARD_BROW, 0.68, 0.5)
		_eye_mat = _mat(Design.AMBER_GLOW, 0.3, 0.0, Design.AMBER, 2.1)
		_accent_mat = _mat(Design.AMBER, 0.45, 0.2, Design.AMBER, 0.45)
		_bag_mat = _mat(Design.AMBER_DIM, 0.5, 0.2, Design.AMBER, 0.1)
		_lamp_mat = _mat(Design.AMBER_GLOW, 0.3, 0.0, Design.AMBER, 2.4)
		_hat_mat = _mat(GUARD_HAT, 0.62, 0.8)
		_glint_mat = _mat(Color.WHITE, 0.3, 0.0)
		_tinted = [[_base_mat, GUARD_COAT], [_trim_mat, GUARD_TRIM]]
	else:
		_base_mat = _mat(color, 0.60, 0.56)
		_trim_mat = _mat(color.darkened(0.30), 0.66, 0.56)
		_light_mat = _mat(color.lightened(0.34), 0.58, 0.5)
		_dark_mat = _mat(DARK, 0.7, 0.66)
		_skin_mat = _mat(SKIN, 0.72, 0.38)
		_hair_mat = _mat(HAIR, 0.66, 0.56)
		_eye_mat = _mat(Color(0.94, 0.96, 1.0), 0.35, 0.0, Color(0.78, 0.86, 1.0), 0.35)
		_glint_mat = _mat(Color.WHITE, 0.3, 0.0, Color.WHITE, 1.25)
		_accent_mat = _mat(Design.AMBER, 0.45, 0.2, Design.AMBER, 0.35)
		_bag_mat = _mat(Design.PANEL_HI, 0.72, 0.66)
		_lamp_mat = _mat(Design.AMBER_GLOW, 0.3, 0.0, Design.AMBER, 2.4)
		_hat_mat = _mat(HAIR, 0.66, 0.56)
		_tinted = [[_base_mat, color], [_trim_mat, color.darkened(0.30)]]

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
	var arm_x := 0.365 if _kind == "guard" else 0.315
	_arm_l = _pivot("ArmL", _body, Vector3(-arm_x, SHOULDER_Y, 0.0))
	_elbow_l = _pivot("ElbowL", _arm_l, Vector3(0.0, ELBOW_Y, 0.0))
	_arm_r = _pivot("ArmR", _body, Vector3(arm_x, SHOULDER_Y, 0.0))
	_elbow_r = _pivot("ElbowR", _arm_r, Vector3(0.0, ELBOW_Y, 0.0))
	_head = _pivot("Head", _body, Vector3(0.0, NECK_Y, 0.0))

func _build_eye(eye: Node3D, guard_eye: bool) -> void:
	var sclera_r := 0.052 if guard_eye else 0.064
	var sclera := _sphere(sclera_r, _eye_mat, Vector3.ZERO, Vector3(0.94, 1.14, 0.55), 18, 8)
	sclera.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	eye.add_child(sclera)
	var pupil_r := 0.021 if guard_eye else 0.032
	var pupil := _sphere(pupil_r, _pupil_mat, Vector3(0.0, 0.0, -0.027 if guard_eye else -0.032), Vector3(1.0, 1.12, 0.5), 14, 6)
	pupil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	eye.add_child(pupil)
	_pupil_nodes.append(pupil)
	var glint: MeshInstance3D = null
	if not guard_eye:
		glint = _sphere(0.0115, _glint_mat, Vector3(-0.013, 0.019, -0.049), Vector3.ONE, 10, 5)
		glint.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		eye.add_child(glint)
	_glint_nodes.append(glint)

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
		# Calça, canela e tênis com biqueira clara
		leg.add_child(_capsule(0.105, 0.44, _trim_mat, Vector3(0.0, -0.17, 0.0), Vector3.ZERO, Vector3.ONE, 16, 5))
		knee.add_child(_capsule(0.092, 0.36, _trim_mat, Vector3(0.0, -0.13, 0.0), Vector3.ZERO, Vector3.ONE, 16, 5))
		knee.add_child(_cyl(0.097, 0.10, 0.06, _light_mat, Vector3(0.0, -0.255, 0.0), Vector3.ZERO, Vector3.ONE, 16))
		foot.add_child(_cyl(0.098, 0.104, 0.07, _dark_mat, Vector3(0.0, 0.025, 0.0), Vector3.ZERO, Vector3.ONE, 16))
		foot.add_child(_capsule(0.08, 0.30, _dark_mat, Vector3(0.0, 0.02, -0.06), Vector3(PI * 0.5, 0.0, 0.0), Vector3.ONE, 16, 5))
		foot.add_child(_sphere(0.07, _light_mat, Vector3(0.0, 0.022, -0.176), Vector3(0.98, 0.86, 0.72), 16, 8))

	# Tronco arredondado (moletom) + bolso frontal
	_body.add_child(_capsule(0.24, 0.70, _base_mat, Vector3(0.0, 0.30, 0.0), Vector3.ZERO, Vector3(1.16, 1.0, 0.84), 22, 8))
	_body.add_child(_capsule(0.07, 0.22, _light_mat, Vector3(0.0, 0.238, -0.193), Vector3(0.0, 0.0, PI * 0.5), Vector3(1.0, 1.0, 0.42), 14, 4))
	# Capuz e gola
	_body.add_child(_sphere(0.175, _trim_mat, Vector3(0.0, 0.60, 0.135), Vector3(1.18, 0.74, 0.9), 18, 8))
	_body.add_child(_torus(0.10, 0.245, _trim_mat, Vector3(0.0, 0.635, 0.005), Vector3.ZERO, Vector3(1.10, 0.9, 1.0)))
	# Cinto e fivela
	_body.add_child(_torus(0.18, 0.285, _dark_mat, Vector3(0.0, 0.13, 0.0), Vector3.ZERO, Vector3(1.0, 1.0, 0.76)))
	_body.add_child(_box(Vector3(0.095, 0.065, 0.04), _accent_mat, Vector3(0.0, 0.13, -0.208)))
	# Saco de fuga nas costas + alças
	_body.add_child(_sphere(0.215, _bag_mat, Vector3(0.0, 0.33, 0.225), Vector3(1.0, 1.10, 0.60), 20, 10))
	_body.add_child(_capsule(0.068, 0.36, _dark_mat, Vector3(0.0, 0.545, 0.235), Vector3(0.0, 0.0, PI * 0.5), Vector3.ONE, 14, 5))
	_body.add_child(_box(Vector3(0.15, 0.07, 0.025), _light_mat, Vector3(0.0, 0.30, 0.35)))
	for sx in [-1.0, 1.0]:
		var strap := _capsule(0.021, 0.28, _bag_mat, Vector3(0.14 * sx, 0.475, -0.197), Vector3(0.16, 0.0, 0.0), Vector3.ONE, 10, 4)
		strap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_body.add_child(strap)

	# Braços
	for side in [-1.0, 1.0]:
		var arm: Node3D = _arm_l if side < 0.0 else _arm_r
		var elbow: Node3D = _elbow_l if side < 0.0 else _elbow_r
		arm.add_child(_sphere(0.105, _base_mat, Vector3.ZERO, Vector3(1.0, 0.94, 1.0), 18, 8))
		arm.add_child(_capsule(0.08, 0.30, _base_mat, Vector3(0.0, -0.115, 0.0), Vector3.ZERO, Vector3.ONE, 16, 5))
		elbow.add_child(_capsule(0.07, 0.26, _base_mat, Vector3(0.0, -0.10, 0.0), Vector3.ZERO, Vector3.ONE, 16, 5))
		elbow.add_child(_cyl(0.076, 0.078, 0.055, _trim_mat, Vector3(0.0, -0.195, 0.0), Vector3.ZERO, Vector3.ONE, 14))
		elbow.add_child(_sphere(0.082, _skin_mat, Vector3(0.0, HAND_Y, 0.0), Vector3.ONE, 18, 8))

	# Cabeça grande
	_head.add_child(_cyl(0.085, 0.095, 0.16, _skin_mat, Vector3(0.0, 0.02, 0.0), Vector3.ZERO, Vector3.ONE, 14))
	_head.add_child(_sphere(0.26, _skin_mat, Vector3(0.0, 0.20, 0.0), Vector3(1.0, 0.97, 0.95), 24, 12))
	for sx in [-1.0, 1.0]:
		_head.add_child(_sphere(0.055, _skin_mat, Vector3(0.247 * sx, 0.185, 0.02), Vector3(0.55, 1.0, 0.85), 12, 6))
	# Cabelo: touca + franja
	_head.add_child(_sphere(0.268, _hair_mat, Vector3(0.0, 0.30, 0.034), Vector3(1.0, 0.74, 0.96), 24, 10))
	var fringe := _sphere(0.125, _hair_mat, Vector3(-0.05, 0.372, -0.148), Vector3(1.2, 0.46, 0.7), 16, 8, Vector3(-0.30, 0.0, 0.16))
	fringe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_head.add_child(fringe)

	_eye_l = _pivot("EyeL", _head, Vector3(-0.098, 0.212, -0.212))
	_eye_r = _pivot("EyeR", _head, Vector3(0.098, 0.212, -0.212))
	_build_eye(_eye_l, false)
	_build_eye(_eye_r, false)

	_brow_l = _capsule(0.017, 0.10, _hair_mat, Vector3(-0.098, 0.302, -0.216), Vector3(0.0, 0.32, PI * 0.5), Vector3.ONE, 10, 4)
	_brow_r = _capsule(0.017, 0.10, _hair_mat, Vector3(0.098, 0.302, -0.216), Vector3(0.0, -0.32, PI * 0.5), Vector3.ONE, 10, 4)
	_brow_l.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_brow_r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_head.add_child(_brow_l)
	_head.add_child(_brow_r)

	_mouth = _sphere(0.045, _pupil_mat, Vector3(0.0, 0.105, -0.236), Vector3(1.5, 0.42, 0.35), 14, 6)
	_mouth.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_head.add_child(_mouth)

	_build_stars(_body, 1.22)

func _build_guard() -> void:
	for side in [-1.0, 1.0]:
		var leg: Node3D = _leg_l if side < 0.0 else _leg_r
		var knee: Node3D = _knee_l if side < 0.0 else _knee_r
		var foot: Node3D = _foot_l if side < 0.0 else _foot_r
		leg.add_child(_capsule(0.10, 0.42, _trim_mat, Vector3(0.0, -0.18, 0.0), Vector3.ZERO, Vector3.ONE, 16, 5))
		knee.add_child(_capsule(0.088, 0.36, _trim_mat, Vector3(0.0, -0.13, 0.0), Vector3.ZERO, Vector3.ONE, 16, 5))
		foot.add_child(_cyl(0.098, 0.106, 0.11, _dark_mat, Vector3(0.0, 0.04, 0.0), Vector3.ZERO, Vector3.ONE, 16))
		foot.add_child(_capsule(0.085, 0.32, _dark_mat, Vector3(0.0, 0.025, -0.065), Vector3(PI * 0.5, 0.0, 0.0), Vector3.ONE, 16, 5))

	# Casaco longo (silhueta cônica) + tronco arredondado + ombros largos
	_coat = _cyl(0.265, 0.42, 0.92, _base_mat, Vector3(0.0, 0.085, 0.0), Vector3.ZERO, Vector3(1.0, 1.0, 0.82), 24)
	_body.add_child(_coat)
	_body.add_child(_capsule(0.235, 0.60, _base_mat, Vector3(0.0, 0.38, 0.0), Vector3.ZERO, Vector3(1.12, 1.0, 0.84), 22, 8))
	_body.add_child(_capsule(0.11, 0.62, _base_mat, Vector3(0.0, 0.545, 0.0), Vector3(0.0, 0.0, PI * 0.5), Vector3(1.0, 0.86, 1.0), 18, 6))
	# Lapelas em V
	for sx in [-1.0, 1.0]:
		_body.add_child(_capsule(0.036, 0.28, _light_mat, Vector3(0.078 * sx, 0.41, -0.202), Vector3(0.0, 0.0, 0.32 * sx), Vector3(1.0, 1.0, 0.5), 12, 4))
	# Botões e cinto
	for by in [0.30, 0.225]:
		var bz := -_coat_front(by) - 0.008
		var btn := _sphere(0.03, _accent_mat, Vector3(0.0, by, bz), Vector3(1.0, 1.0, 0.5), 12, 6)
		btn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_body.add_child(btn)
	_body.add_child(_torus(0.25, 0.325, _dark_mat, Vector3(0.0, 0.15, 0.0), Vector3.ZERO, Vector3(1.0, 1.0, 0.82)))
	_body.add_child(_box(Vector3(0.11, 0.075, 0.045), _accent_mat, Vector3(0.0, 0.15, -_coat_front(0.15) - 0.012)))
	# Gola alta
	_body.add_child(_torus(0.115, 0.27, _light_mat, Vector3(0.0, 0.64, 0.012), Vector3(0.08, 0.0, 0.0), Vector3(1.05, 1.0, 0.95)))
	# Dragonas
	for sx in [-1.0, 1.0]:
		var ep := _sphere(0.04, _accent_mat, Vector3(0.33 * sx, 0.615, 0.0), Vector3(1.1, 0.42, 0.85), 12, 6)
		ep.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_body.add_child(ep)

	# Braços com mangas do casaco
	for side in [-1.0, 1.0]:
		var arm: Node3D = _arm_l if side < 0.0 else _arm_r
		var elbow: Node3D = _elbow_l if side < 0.0 else _elbow_r
		arm.add_child(_sphere(0.12, _base_mat, Vector3.ZERO, Vector3(1.0, 0.94, 1.0), 18, 8))
		arm.add_child(_capsule(0.09, 0.32, _base_mat, Vector3(0.0, -0.115, 0.0), Vector3.ZERO, Vector3.ONE, 16, 5))
		elbow.add_child(_capsule(0.078, 0.28, _base_mat, Vector3(0.0, -0.105, 0.0), Vector3.ZERO, Vector3.ONE, 16, 5))
		elbow.add_child(_cyl(0.086, 0.09, 0.06, _light_mat, Vector3(0.0, -0.205, 0.0), Vector3.ZERO, Vector3.ONE, 14))
		elbow.add_child(_sphere(0.088, _skin_mat, Vector3(0.0, HAND_Y, 0.0), Vector3.ONE, 18, 8))

	# Cabeça de vigia: rosto cinza, nariz, bigode grisalho, olhos âmbar
	_head.add_child(_cyl(0.09, 0.10, 0.16, _skin_mat, Vector3(0.0, 0.02, 0.0), Vector3.ZERO, Vector3.ONE, 14))
	_head.add_child(_sphere(0.255, _skin_mat, Vector3(0.0, 0.20, 0.0), Vector3(1.0, 0.98, 0.96), 24, 12))
	for sx in [-1.0, 1.0]:
		_head.add_child(_sphere(0.055, _skin_mat, Vector3(0.243 * sx, 0.18, 0.02), Vector3(0.55, 1.0, 0.85), 12, 6))
	_head.add_child(_sphere(0.048, _skin_mat, Vector3(0.0, 0.168, -0.236), Vector3(0.82, 1.0, 0.95), 14, 7))
	# Bigode
	for sx in [-1.0, 1.0]:
		var mo := _capsule(0.02, 0.095, _hair_mat, Vector3(0.048 * sx, 0.118, -0.232), Vector3(0.0, 0.24 * sx, 0.26 * sx), Vector3.ONE, 10, 4)
		mo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_head.add_child(mo)

	_eye_l = _pivot("EyeL", _head, Vector3(-0.098, 0.212, -0.212))
	_eye_r = _pivot("EyeR", _head, Vector3(0.098, 0.212, -0.212))
	_build_eye(_eye_l, true)
	_build_eye(_eye_r, true)

	_brow_l = _capsule(0.021, 0.125, _hair_mat, Vector3(-0.10, 0.292, -0.214), Vector3(0.0, 0.32, PI * 0.5 - 0.26), Vector3.ONE, 10, 4)
	_brow_r = _capsule(0.021, 0.125, _hair_mat, Vector3(0.10, 0.292, -0.214), Vector3(0.0, -0.32, PI * 0.5 + 0.26), Vector3.ONE, 10, 4)
	_brow_l.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_brow_r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_head.add_child(_brow_l)
	_head.add_child(_brow_r)

	# Chapéu de aba larga com faixa e brasão
	_head.add_child(_cyl(0.44, 0.44, 0.045, _hat_mat, Vector3(0.0, 0.385, 0.0), Vector3.ZERO, Vector3.ONE, 24))
	_head.add_child(_cyl(0.20, 0.265, 0.28, _hat_mat, Vector3(0.0, 0.535, 0.0), Vector3.ZERO, Vector3.ONE, 20))
	_head.add_child(_cyl(0.262, 0.272, 0.062, _accent_mat, Vector3(0.0, 0.432, 0.0), Vector3.ZERO, Vector3.ONE, 20))
	var badge := _sphere(0.034, _accent_mat, Vector3(0.0, 0.522, -0.226), Vector3(1.0, 1.0, 0.45), 12, 6)
	badge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_head.add_child(badge)

	# Lanterna pendurada na mão direita (pivô compensa a rotação do braço)
	_lantern_pivot = _pivot("LanternPivot", _elbow_r, Vector3(0.0, HAND_Y, 0.0))
	_lantern_pivot.scale = Vector3.ONE * 1.12
	_lantern_pivot.add_child(_torus(0.055, 0.088, _dark_mat, Vector3(0.0, -0.045, 0.0), Vector3(PI * 0.5, 0.0, 0.0), Vector3.ONE, 16, 6))
	_lantern_pivot.add_child(_cyl(0.088, 0.072, 0.04, _dark_mat, Vector3(0.0, -0.132, 0.0), Vector3.ZERO, Vector3.ONE, 12))
	_lantern_pivot.add_child(_cyl(0.062, 0.062, 0.16, _lamp_mat, Vector3(0.0, -0.212, 0.0), Vector3.ZERO, Vector3.ONE, 8))
	_lantern_pivot.add_child(_cyl(0.072, 0.088, 0.038, _dark_mat, Vector3(0.0, -0.31, 0.0), Vector3.ZERO, Vector3.ONE, 12))
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_lantern_pivot.add_child(_box(Vector3(0.018, 0.17, 0.018), _dark_mat, Vector3(0.066 * sx, -0.212, 0.066 * sz)))
	_lamp_light = OmniLight3D.new()
	_lamp_light.name = "LanternLight"
	_lamp_light.light_color = Color(1.0, 0.80, 0.48)
	_lamp_light.light_energy = 1.15
	_lamp_light.omni_range = 5.0
	_lamp_light.omni_attenuation = 1.5
	_lamp_light.shadow_enabled = false
	_lamp_light.position = Vector3(0.0, -0.212, 0.0)
	_lantern_pivot.add_child(_lamp_light)

	_build_stars(_body, 1.50)

func _coat_front(y: float) -> float:
	# Raio frontal (em z) do casaco cônico na altura y do corpo.
	var t := clampf((0.085 - y) / 0.46, -1.0, 1.0)
	return (0.265 + (0.42 - 0.265) * t) * 0.82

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
	var el_l := 0.20 + bend * (0.72 + 0.28 * maxf(0.0, -sin(_phase))) + 0.05 * breath * idle
	var el_r := 0.20 + bend * (0.72 + 0.28 * maxf(0.0, sin(_phase))) + 0.05 * breath * idle
	var out_l := 0.10 + 0.06 * run_f + 0.12 * crouch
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
		var swing := sin(_phase) * 0.16 * moving + 0.05 * sin(_t * 1.8 + _seed)
		_lantern_pivot.rotation.x = -(_body.rotation.x + ar_x + el_r) + swing
		_lantern_pivot.rotation.z = -out_r + 0.04 * sin(_t * 2.2 + _seed)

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
		var rest_y := 0.302 if _kind != "guard" else 0.292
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
