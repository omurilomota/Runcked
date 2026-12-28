extends Node3D
## Braço e mão procedurais do viewmodel em primeira pessoa.
## Espaço local: pulso na origem, dedos apontam para -Z, dorso para +Y.
## A pose é controlada por set_pose(curl, thumb_curl, spread) todo frame,
## permitindo misturas suaves entre segurar, relaxar e abrir a mão.

const VM = preload("res://scripts/firstperson/vm_mesh.gd")
const UI = preload("res://scripts/ui/design.gd")

# Dedos do lado do polegar para o lado oposto. "x" é multiplicado pelo lado da mão.
const FINGERS := [
	{"x": 0.0295, "len": 0.072, "rad": 0.0102, "curl": 0.94, "fan": 0.06},
	{"x": 0.0100, "len": 0.081, "rad": 0.0106, "curl": 1.00, "fan": 0.015},
	{"x": -0.0095, "len": 0.075, "rad": 0.0100, "curl": 1.04, "fan": -0.025},
	{"x": -0.0285, "len": 0.060, "rad": 0.0088, "curl": 1.10, "fan": -0.07},
]

const SKIN_COLOR := Color("#B07E5C")
const SKIN_DARK := Color("#956543")
const NAIL_COLOR := Color("#D8AE8B")

var is_left := false
var _sx := -1.0

var _fingers: Array = []
var _thumb_a: Node3D
var _thumb_b: Node3D

var _mat_sleeve: StandardMaterial3D
var _mat_cuff: StandardMaterial3D
var _mat_cuff_hi: StandardMaterial3D
var _mat_seam: StandardMaterial3D
var _mat_skin: StandardMaterial3D
var _mat_skin_dark: StandardMaterial3D
var _mat_nail: StandardMaterial3D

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
	_mat_sleeve = VM.rim(VM.mat(base.darkened(0.26), 0.94, 0.0, base.darkened(0.76), 0.26), 0.55, 0.35)
	_mat_cuff = VM.rim(VM.mat(base.darkened(0.52), 0.96, 0.0, base.darkened(0.85), 0.24), 0.45, 0.3)
	_mat_cuff_hi = VM.rim(VM.mat(base.darkened(0.26), 0.9, 0.0, base.darkened(0.72), 0.24), 0.45, 0.3)
	_mat_seam = VM.rim(VM.mat(base.darkened(0.34), 0.92, 0.0, base.darkened(0.78), 0.26), 0.5, 0.3)
	_mat_skin = VM.rim(VM.mat(SKIN_COLOR, 0.64, 0.0, Color("#3A2315"), 0.20), 0.65, 0.45)
	_mat_skin_dark = VM.rim(VM.mat(SKIN_DARK, 0.7, 0.0, Color("#2C190E"), 0.18), 0.55, 0.4)
	_mat_nail = VM.mat(NAIL_COLOR, 0.34, 0.0, Color("#4A3020"), 0.22)

func _build_arm() -> void:
	var arm := Node3D.new()
	arm.name = "Arm"
	add_child(arm)

	# Antebraço de pele: do pulso até o punho da manga.
	var fore := VM.cylinder(0.045, 0.033, 0.14, _mat_skin, Vector3(0, 0, 0.045), 14)
	fore.rotation_degrees.x = 90.0
	arm.add_child(fore)

	var wrist := VM.sphere(0.033, _mat_skin, Vector3(0, -0.001, 0.004))
	wrist.scale = Vector3(1.04, 0.92, 1.2)
	arm.add_child(wrist)

	# Manga: tecido na cor do jogador, punho dobrado mais escuro e costuras.
	var sleeve := VM.cylinder(0.068, 0.058, 0.34, _mat_sleeve, Vector3(0, 0, 0.32), 16)
	sleeve.rotation_degrees.x = 90.0
	arm.add_child(sleeve)

	var cuff := VM.cylinder(0.057, 0.054, 0.06, _mat_cuff, Vector3(0, 0, 0.118), 16)
	cuff.rotation_degrees.x = 90.0
	arm.add_child(cuff)

	for i in 3:
		var rib := VM.torus(0.054, 0.060, _mat_cuff_hi, Vector3(0, 0, 0.096 + i * 0.021), 16, 5)
		rib.rotation_degrees.x = 90.0
		arm.add_child(rib)

	var seam := VM.torus(0.053, 0.068, _mat_seam, Vector3(0, 0, 0.152), 16, 6)
	seam.rotation_degrees.x = 90.0
	arm.add_child(seam)

	# Vinco de tecido no antebraço para quebrar a silhueta de tubo.
	var fold := VM.torus(0.056, 0.066, _mat_seam, Vector3(0, 0, 0.24), 16, 6)
	fold.rotation_degrees.x = 90.0
	arm.add_child(fold)

func _build_palm() -> void:
	var hand := Node3D.new()
	hand.name = "Hand"
	add_child(hand)

	var palm := VM.capsule(0.021, 0.116, _mat_skin, Vector3(0, -0.003, -0.050))
	palm.rotation_degrees.x = 90.0
	palm.scale = Vector3(1.95, 1.0, 1.0)
	hand.add_child(palm)

	var thenar := VM.sphere(0.024, _mat_skin, Vector3(_sx * 0.026, -0.011, -0.028))
	thenar.scale = Vector3(0.85, 0.82, 1.45)
	hand.add_child(thenar)

	var hypo := VM.sphere(0.020, _mat_skin_dark, Vector3(-_sx * 0.026, -0.008, -0.038))
	hypo.scale = Vector3(0.85, 0.8, 1.6)
	hand.add_child(hypo)

	for f in FINGERS:
		var knuckle := VM.sphere(0.0116, _mat_skin, Vector3(_sx * float(f["x"]), 0.006, -0.096))
		knuckle.scale = Vector3(1.0, 0.82, 1.1)
		hand.add_child(knuckle)

func _add_segment(parent: Node3D, length: float, radius: float, material: Material) -> void:
	var cap := VM.capsule(radius, length + radius * 1.3, material, Vector3(0, 0, -length * 0.5), 10)
	cap.rotation_degrees.x = 90.0
	parent.add_child(cap)

func _add_nail(parent: Node3D, length: float, radius: float) -> void:
	var nail := VM.box(Vector3(radius * 1.25, radius * 0.3, length * 0.62), _mat_nail, Vector3(0, radius * 0.80, -length * 0.52))
	nail.rotation_degrees.x = -6.0
	parent.add_child(nail)

func _build_fingers() -> void:
	for i in FINGERS.size():
		var f: Dictionary = FINGERS[i]
		var root := Node3D.new()
		root.name = "Finger%d" % i
		root.position = Vector3(_sx * float(f["x"]), 0.0, -0.095)
		root.rotation.y = -_sx * float(f["fan"])
		add_child(root)

		var r: float = float(f["rad"])
		var l: float = float(f["len"])
		var l1 := l * 0.46
		var l2 := l * 0.31
		var l3 := l * 0.23

		var mcp := Node3D.new()
		root.add_child(mcp)
		_add_segment(mcp, l1, r, _mat_skin)

		var pip := Node3D.new()
		pip.position = Vector3(0, 0, -l1)
		mcp.add_child(pip)
		_add_segment(pip, l2, r * 0.95, _mat_skin)

		var dip := Node3D.new()
		dip.position = Vector3(0, 0, -l2)
		pip.add_child(dip)
		_add_segment(dip, l3, r * 0.88, _mat_skin)
		_add_nail(dip, l3, r * 0.88)

		_fingers.append({"root": root, "mcp": mcp, "pip": pip, "dip": dip, "curl": float(f["curl"]), "fan": float(f["fan"])})

func _build_thumb() -> void:
	_thumb_a = Node3D.new()
	_thumb_a.name = "Thumb"
	_thumb_a.position = Vector3(_sx * 0.029, -0.013, -0.022)
	add_child(_thumb_a)
	_add_segment(_thumb_a, 0.035, 0.0108, _mat_skin)

	_thumb_b = Node3D.new()
	_thumb_b.position = Vector3(0, 0, -0.035)
	_thumb_a.add_child(_thumb_b)
	_add_segment(_thumb_b, 0.029, 0.0098, _mat_skin)
	_add_nail(_thumb_b, 0.029, 0.0098)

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
