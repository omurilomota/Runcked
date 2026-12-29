extends Node3D
## Braço e mão procedurais do viewmodel em primeira pessoa.
## Espaço local: pulso na origem, dedos apontam para -Z, dorso para +Y.
## Luva tática de couro escuro + punho de jaqueta em tecido grafite; a pose é
## controlada por set_pose(curl, thumb_curl, spread) todo frame, permitindo
## misturas suaves entre segurar, relaxar e abrir a mão.

const VM = preload("res://scripts/firstperson/vm_mesh.gd")

# Dedos do lado do polegar para o lado oposto. "x" é multiplicado pelo lado da mão.
const FINGERS := [
	{"x": 0.0238, "len": 0.056, "rad": 0.0084, "curl": 0.94, "fan": 0.06},
	{"x": 0.0080, "len": 0.064, "rad": 0.0088, "curl": 1.00, "fan": 0.015},
	{"x": -0.0082, "len": 0.059, "rad": 0.0083, "curl": 1.04, "fan": -0.025},
	{"x": -0.0228, "len": 0.047, "rad": 0.0073, "curl": 1.10, "fan": -0.06},
]

const GLOVE := Color("#252A31")
const GLOVE_PAD := Color("#343B44")
const GLOVE_DARK := Color("#171B20")
const JACKET_FABRIC := Color("#1E242A")

var is_left := false
var _sx := -1.0

var _fingers: Array = []
var _thumb_a: Node3D
var _thumb_b: Node3D

var _mat_sleeve: StandardMaterial3D
var _mat_cuff: StandardMaterial3D
var _mat_cuff_hi: StandardMaterial3D
var _mat_accent: StandardMaterial3D
var _mat_seam: StandardMaterial3D
var _mat_glove: StandardMaterial3D
var _mat_glove_soft: StandardMaterial3D
var _mat_glove_pad: StandardMaterial3D
var _mat_palm: StandardMaterial3D

func build(p_is_left: bool, base_color: Color) -> void:
	is_left = p_is_left
	_sx = 1.0 if is_left else -1.0
	_build_materials(base_color)
	_build_arm()
	_build_palm()
	_build_fingers()
	_build_thumb()
	set_pose(0.28, 0.24)

func _build_materials(base: Color) -> void:
	# A cor do jogador entra só como faixa dessaturada no punho da jaqueta.
	var accent := base.darkened(0.42).lerp(JACKET_FABRIC, 0.46)
	_mat_sleeve = VM.rim(VM.mat(JACKET_FABRIC, 0.86), 0.36, 0.30)
	_mat_cuff = VM.rim(VM.mat(JACKET_FABRIC.darkened(0.24), 0.92), 0.40, 0.30)
	_mat_cuff_hi = VM.rim(VM.mat(JACKET_FABRIC.lightened(0.07), 0.88), 0.40, 0.30)
	_mat_accent = VM.rim(VM.mat(accent, 0.80), 0.38, 0.30)
	_mat_seam = VM.rim(VM.mat(GLOVE_DARK, 0.90), 0.38, 0.30)
	_mat_glove = VM.rim(VM.mat(GLOVE, 0.72), 0.36, 0.42)
	_mat_glove_soft = VM.rim(VM.mat(GLOVE.darkened(0.10), 0.78), 0.32, 0.38)
	_mat_glove_pad = VM.rim(VM.mat(GLOVE_PAD, 0.52), 0.36, 0.42)
	_mat_palm = VM.rim(VM.mat(GLOVE_DARK, 0.84), 0.28, 0.36)

func _build_arm() -> void:
	var arm := Node3D.new()
	arm.name = "Arm"
	add_child(arm)

	# Punho da luva cobrindo o pulso.
	var gauntlet := VM.cylinder(0.040, 0.037, 0.075, _mat_glove, Vector3(0, 0, 0.020), 20)
	gauntlet.rotation_degrees.x = 90.0
	arm.add_child(gauntlet)

	var wrist := VM.sphere(0.031, _mat_glove_soft, Vector3(0, -0.001, 0.004), 18, 10)
	wrist.scale = Vector3(1.02, 0.88, 1.18)
	arm.add_child(wrist)

	# Manga da jaqueta: tecido grafite escuro, mais larga que o punho.
	var sleeve := VM.cylinder(0.066, 0.052, 0.40, _mat_sleeve, Vector3(0, 0, 0.30), 20)
	sleeve.rotation_degrees.x = 90.0
	arm.add_child(sleeve)

	# Punho canelado + nervuras do moletom.
	var cuff := VM.cylinder(0.050, 0.046, 0.07, _mat_cuff, Vector3(0, 0, 0.100), 20)
	cuff.rotation_degrees.x = 90.0
	arm.add_child(cuff)
	for i in 3:
		var rib := VM.torus(0.0475, 0.0515, _mat_cuff_hi, Vector3(0, 0, 0.078 + i * 0.016), 20, 6)
		rib.rotation_degrees.x = 90.0
		arm.add_child(rib)

	# Faixa fina na cor do jogador, dessaturada.
	var stripe := VM.torus(0.047, 0.0508, _mat_accent, Vector3(0, 0, 0.136), 20, 6)
	stripe.rotation_degrees.x = 90.0
	arm.add_child(stripe)

	# Dobras de tecido no antebraço para quebrar a silhueta de tubo.
	var seam := VM.torus(0.052, 0.058, _mat_cuff, Vector3(0, 0, 0.19), 20, 6)
	seam.rotation_degrees.x = 90.0
	arm.add_child(seam)
	var fold := VM.torus(0.057, 0.062, _mat_cuff, Vector3(0, 0, 0.30), 20, 6)
	fold.rotation_degrees.x = 90.0
	arm.add_child(fold)

func _build_palm() -> void:
	var hand := Node3D.new()
	hand.name = "Hand"
	add_child(hand)

	# Palma mais estreita e achatada.
	var palm := VM.capsule(0.0175, 0.094, _mat_glove, Vector3(0, -0.002, -0.044), 16)
	palm.rotation_degrees.x = 90.0
	palm.scale = Vector3(1.85, 1.0, 1.0)
	hand.add_child(palm)

	var back := VM.sphere(0.024, _mat_glove, Vector3(0, 0.006, -0.050), 18, 9)
	back.scale = Vector3(1.45, 0.62, 1.55)
	hand.add_child(back)

	# Protetor de nós dos dedos (couro encerado mais liso, leve brilho).
	var pad := VM.capsule(0.0088, 0.058, _mat_glove_pad, Vector3(0, 0.0165, -0.076), 14)
	pad.rotation_degrees.z = 90.0
	hand.add_child(pad)

	var thenar := VM.sphere(0.021, _mat_glove_soft, Vector3(_sx * 0.021, -0.008, -0.028), 16, 8)
	thenar.scale = Vector3(0.85, 0.80, 1.45)
	hand.add_child(thenar)

	var hypo := VM.sphere(0.018, _mat_palm, Vector3(-_sx * 0.021, -0.006, -0.036), 16, 8)
	hypo.scale = Vector3(0.85, 0.80, 1.5)
	hand.add_child(hypo)

	# Costura central do dorso da luva.
	var seam := VM.box(Vector3(0.0035, 0.003, 0.046), _mat_seam, Vector3(0, 0.0208, -0.044))
	hand.add_child(seam)

	for f in FINGERS:
		var knuckle := VM.sphere(0.0102, _mat_glove_pad, Vector3(_sx * float(f["x"]), 0.007, -0.082), 14, 7)
		knuckle.scale = Vector3(0.95, 0.80, 1.05)
		hand.add_child(knuckle)

func _add_segment(parent: Node3D, length: float, radius: float, material: Material) -> void:
	var cap := VM.capsule(radius, length + radius * 1.25, material, Vector3(0, 0, -length * 0.5), 14, 6)
	cap.rotation_degrees.x = 90.0
	parent.add_child(cap)

func _add_tip_pad(parent: Node3D, length: float, radius: float) -> void:
	var pad := VM.sphere(radius * 0.92, _mat_glove_pad, Vector3(0, -radius * 0.22, -length * 0.78), 14, 7)
	pad.scale = Vector3(0.98, 0.84, 1.0)
	parent.add_child(pad)

func _build_fingers() -> void:
	for i in FINGERS.size():
		var f: Dictionary = FINGERS[i]
		var root := Node3D.new()
		root.name = "Finger%d" % i
		root.position = Vector3(_sx * float(f["x"]), 0.0, -0.083)
		root.rotation.y = -_sx * float(f["fan"])
		add_child(root)

		var r: float = float(f["rad"])
		var l: float = float(f["len"])
		var l1 := l * 0.46
		var l2 := l * 0.31
		var l3 := l * 0.23

		var mcp := Node3D.new()
		root.add_child(mcp)
		_add_segment(mcp, l1, r, _mat_glove)

		var pip := Node3D.new()
		pip.position = Vector3(0, 0, -l1)
		mcp.add_child(pip)
		_add_segment(pip, l2, r * 0.94, _mat_glove_soft)

		var dip := Node3D.new()
		dip.position = Vector3(0, 0, -l2)
		pip.add_child(dip)
		_add_segment(dip, l3, r * 0.86, _mat_glove_soft)
		_add_tip_pad(dip, l3, r * 0.86)

		_fingers.append({"root": root, "mcp": mcp, "pip": pip, "dip": dip, "curl": float(f["curl"]), "fan": float(f["fan"])})

func _build_thumb() -> void:
	_thumb_a = Node3D.new()
	_thumb_a.name = "Thumb"
	_thumb_a.position = Vector3(_sx * 0.025, -0.010, -0.020)
	add_child(_thumb_a)
	_add_segment(_thumb_a, 0.027, 0.0092, _mat_glove)

	_thumb_b = Node3D.new()
	_thumb_b.position = Vector3(0, 0, -0.027)
	_thumb_a.add_child(_thumb_b)
	_add_segment(_thumb_b, 0.023, 0.0086, _mat_glove_soft)
	_add_tip_pad(_thumb_b, 0.023, 0.0086)

## curl: 0 = relaxado/aberto, 1 = punho fechado; thumb_curl idem para o polegar;
## spread abre os dedos lateralmente (0 = juntos, 1 = abertos).
func set_pose(curl: float, thumb_curl: float = -1.0, spread: float = 0.0) -> void:
	var c := clampf(curl, 0.0, 1.12)
	var tc := c if thumb_curl < 0.0 else clampf(thumb_curl, 0.0, 1.12)
	for f in _fingers:
		var root: Node3D = f["root"]
		root.rotation.y = -_sx * float(f["fan"]) * (1.0 + 1.6 * spread)
		var k: float = float(f["curl"]) * c
		# Cada dedo fecha um pouco diferente para não parecer mecânico.
		var mcp: Node3D = f["mcp"]
		var pip: Node3D = f["pip"]
		var dip: Node3D = f["dip"]
		mcp.rotation.x = -lerpf(0.13, 1.12, k)
		pip.rotation.x = -lerpf(0.22, 1.46, k)
		dip.rotation.x = -lerpf(0.12, 0.78, k)

	_thumb_a.rotation = Vector3(
		0.10 - 0.42 * tc,
		-_sx * lerpf(0.66, 0.32, tc),
		_sx * lerpf(0.14, 0.50, tc)
	)
	_thumb_b.rotation = Vector3(
		-lerpf(0.12, 0.66, tc),
		-_sx * lerpf(0.05, 0.22, tc),
		0.0
	)
