extends RefCounted
## Ferramentas low-poly do viewmodel em primeira pessoa.
## Todas nascem com +Y apontando para a ponta ativa e a origem no ponto de pega.

const VM = preload("res://scripts/firstperson/vm_mesh.gd")
const UI = preload("res://scripts/ui/design.gd")

static func make_crowbar(accent: Color) -> Node3D:
	var root := Node3D.new()
	root.name = "Crowbar"

	var steel := VM.rim(VM.mat(Color("#56667D"), 0.34, 0.78, Color("#111A27"), 0.34), 0.55, 0.35)
	var edge := VM.rim(VM.mat(Color("#93A6BC"), 0.26, 0.84, Color("#1E2A3A"), 0.24), 0.5, 0.3)
	var rubber := VM.rim(VM.mat(Color("#141B27"), 0.94, 0.0, Color("#05080D"), 0.25), 0.35, 0.3)
	var tape := VM.rim(VM.mat(accent.darkened(0.1), 0.85, 0.0, accent.darkened(0.5), 0.4), 0.4, 0.3)

	# Haste principal octogonal.
	var shaft := VM.cylinder(0.0125, 0.0138, 0.52, steel, Vector3(0, 0.045, 0), 8)
	shaft.rotation.y = PI / 8.0
	root.add_child(shaft)

	# Talão: ponta chata (chisel) levemente dobrada.
	var chisel := VM.box(Vector3(0.036, 0.042, 0.0095), edge, Vector3(0.004, -0.236, 0.0))
	chisel.rotation.z = 0.14
	root.add_child(chisel)
	var neck := VM.capsule(0.0145, 0.040, steel, Vector3(0.001, -0.214, 0.0), 8)
	neck.rotation.z = 0.14
	root.add_child(neck)

	# Empunhadura emborrachada com fitas na cor do jogador.
	var wrap := VM.cylinder(0.0158, 0.0158, 0.108, rubber, Vector3(0, 0.0, 0), 12)
	root.add_child(wrap)
	for y in [-0.034, 0.0, 0.034]:
		var ridge := VM.torus(0.0148, 0.0176, rubber, Vector3(0, y, 0), 14, 5)
		root.add_child(ridge)
	for y in [-0.054, 0.054]:
		var ring := VM.torus(0.0148, 0.0174, tape, Vector3(0, y, 0), 14, 5)
		root.add_child(ring)

	# Gancho curvo (arco no plano XY).
	var arc_r := 0.060
	var base_y := 0.300
	var segs := 7
	var prev := Vector3(0, base_y, 0)
	for i in range(1, segs + 1):
		var a := 2.42 * float(i) / float(segs)
		var p := Vector3(arc_r * (1.0 - cos(a)), base_y + arc_r * sin(a), 0.0)
		var rad := lerpf(0.0128, 0.0102, float(i - 1) / float(segs))
		root.add_child(VM.rod(prev, p, rad, steel, 10))
		prev = p
	var joint := VM.sphere(0.0115, steel, prev)
	root.add_child(joint)

	# Garra: duas garras achatadas abrindo em "V" na ponta do gancho.
	var tangent := Vector3(sin(2.42), cos(2.42), 0.0).normalized()
	var perp := Vector3(-tangent.y, tangent.x, 0.0)
	for side: float in [-1.0, 1.0]:
		var ang: float = 0.18 * side
		var dir: Vector3 = tangent.rotated(Vector3(0, 0, 1), ang)
		var claw := VM.box(Vector3(0.010, 0.032, 0.008), steel, prev + dir * 0.016 + perp * 0.0058 * side)
		VM.align_y(claw, dir)
		root.add_child(claw)
	var notch := VM.sphere(0.0075, steel, prev + tangent * 0.004)
	root.add_child(notch)

	return root

static func make_bottle(accent: Color) -> Node3D:
	var root := Node3D.new()
	root.name = "Bottle"

	var glass := VM.glass(Color("#4E8F6C"), 0.82, Color("#1D4A34"), 0.80)
	var liquid := VM.glass(UI.AMBER.darkened(0.32), 0.76, Color("#5A3410"), 0.55)
	var paper := VM.rim(VM.mat(Color("#E6D7B4"), 0.86, 0.0, Color("#2A2214"), 0.3), 0.35, 0.3)
	var ink := VM.mat(UI.INK, 0.7, 0.0, Color("#05080D"), 0.3)
	var danger := VM.mat(UI.DANGER.darkened(0.12), 0.7, 0.0, UI.DANGER.darkened(0.6), 0.35)
	var amber_ink := VM.mat(UI.AMBER.darkened(0.05), 0.65, 0.0, UI.AMBER.darkened(0.55), 0.35)
	var cork := VM.rim(VM.mat(Color("#B58C5A"), 0.9, 0.0, Color("#2E2010"), 0.3), 0.35, 0.3)

	# Corpo, ombro e gargalo.
	root.add_child(VM.cylinder(0.035, 0.038, 0.16, glass, Vector3(0, -0.035, 0), 16))
	root.add_child(VM.cylinder(0.0165, 0.035, 0.048, glass, Vector3(0, 0.069, 0), 16))
	root.add_child(VM.cylinder(0.0145, 0.0165, 0.068, glass, Vector3(0, 0.126, 0), 14))
	var lip := VM.torus(0.0105, 0.0200, glass, Vector3(0, 0.160, 0), 16, 6)
	root.add_child(lip)
	var lip2 := VM.torus(0.0115, 0.0185, glass, Vector3(0, 0.153, 0), 16, 5)
	root.add_child(lip2)

	# Líquido âmbar dentro do corpo.
	root.add_child(VM.cylinder(0.030, 0.033, 0.105, liquid, Vector3(0, -0.060, 0), 14))

	# Rótulo de papel com faixas nas cores do perímetro noturno.
	var label := VM.cylinder(0.0382, 0.0386, 0.078, paper, Vector3(0, -0.032, 0), 18)
	root.add_child(label)
	root.add_child(VM.cylinder(0.0388, 0.0388, 0.014, danger, Vector3(0, 0.004, 0), 18))
	root.add_child(VM.cylinder(0.0388, 0.0388, 0.008, amber_ink, Vector3(0, -0.067, 0), 18))

	# Emblema (losango) nas duas faces do rótulo.
	for s in [-1.0, 1.0]:
		var emblem := VM.box(Vector3(0.003, 0.020, 0.020), ink, Vector3(0.0384 * s, -0.032, 0.0))
		emblem.rotation_degrees.x = 45.0
		root.add_child(emblem)
		var gem := VM.box(Vector3(0.004, 0.009, 0.009), amber_ink, Vector3(0.0392 * s, -0.032, 0.0))
		gem.rotation_degrees.x = 45.0
		root.add_child(gem)

	# Rolha.
	root.add_child(VM.cylinder(0.0118, 0.0132, 0.026, cork, Vector3(0, 0.170, 0), 12))
	root.add_child(VM.torus(0.0105, 0.0140, cork, Vector3(0, 0.180, 0), 12, 5))

	return root

static func make_cutter(accent: Color) -> Node3D:
	var root := Node3D.new()
	root.name = "Cutter"

	var steel := VM.rim(VM.mat(Color("#56667D"), 0.34, 0.78, Color("#111A27"), 0.34), 0.55, 0.35)
	var edge := VM.rim(VM.mat(Color("#9FB2C8"), 0.24, 0.86, Color("#1E2A3A"), 0.26), 0.5, 0.3)
	var grip := VM.rim(VM.mat(Color("#D9481A"), 0.82, 0.0, Color("#6A1E05"), 0.45), 0.45, 0.3)
	var grip_dark := VM.rim(VM.mat(Color("#8F2E0D"), 0.9, 0.0, Color("#3A1003"), 0.3), 0.4, 0.3)
	var tape := VM.rim(VM.mat(accent.darkened(0.1), 0.85, 0.0, accent.darkened(0.5), 0.4), 0.4, 0.3)

	# Pivô central (parafuso) ligando as duas hastes.
	var pivot := VM.cylinder(0.022, 0.022, 0.026, steel, Vector3(0.0, 0.095, 0.0), 14)
	pivot.rotation.x = PI * 0.5
	root.add_child(pivot)
	root.add_child(VM.sphere(0.009, edge, Vector3(0.0, 0.095, 0.015)))

	# Duas hastes em X: cabos emborrachados para baixo, mandíbulas para cima.
	for side in [-1.0, 1.0]:
		var arm := Node3D.new()
		arm.rotation.z = 0.20 * side
		root.add_child(arm)
		arm.add_child(VM.capsule(0.0165, 0.20, grip, Vector3(0.0, -0.010, 0.0), 10))
		arm.add_child(VM.cylinder(0.0190, 0.0150, 0.05, grip_dark, Vector3(0.0, 0.068, 0.0), 10))
		arm.add_child(VM.torus(0.0165, 0.0192, tape, Vector3(0.0, -0.058, 0.0), 14, 5))
		arm.add_child(VM.box(Vector3(0.014, 0.10, 0.022), steel, Vector3(0.0, 0.150, 0.0)))
		var jaw := VM.box(Vector3(0.018, 0.078, 0.030), edge, Vector3(0.004 * side, 0.224, 0.0))
		jaw.rotation.z = -0.16 * side
		arm.add_child(jaw)
		var tip := VM.box(Vector3(0.012, 0.030, 0.024), edge, Vector3(0.012 * side, 0.264, 0.0))
		tip.rotation.z = -0.16 * side
		arm.add_child(tip)

	return root

static func make_key(accent: Color) -> Node3D:
	var root := Node3D.new()
	root.name = "Key"

	var brass := VM.rim(VM.mat(UI.AMBER.darkened(0.28), 0.28, 0.86, UI.AMBER.darkened(0.7), 0.42), 0.55, 0.35)
	var brass_dark := VM.rim(VM.mat(UI.AMBER.darkened(0.52), 0.42, 0.8, UI.AMBER.darkened(0.82), 0.32), 0.45, 0.3)
	var tag := VM.rim(VM.mat(accent, 0.7, 0.0, accent.darkened(0.45), 0.42), 0.4, 0.3)

	# Lâmina girada em relação à pega para a silhueta aparecer de lado na câmera.
	var body := Node3D.new()
	body.name = "Blade"
	body.rotation.y = 0.65
	root.add_child(body)

	# Argola (bow) antiga no plano XY, com três lóbulos.
	var bow := VM.torus(0.0165, 0.0370, brass, Vector3(0, 0.052, 0), 18, 8)
	bow.rotation_degrees.x = 90.0
	body.add_child(bow)
	for i in 3:
		var a := PI * 0.5 + float(i) * TAU / 3.0
		var lobe := VM.sphere(0.0082, brass, Vector3(cos(a) * 0.026, 0.052 + sin(a) * 0.026, 0.0))
		body.add_child(lobe)
	var jewel := VM.prism(Vector3(0.016, 0.018, 0.0055), brass_dark, Vector3(0, 0.052, 0.0))
	jewel.rotation_degrees.z = 180.0
	body.add_child(jewel)

	# Colar e haste.
	body.add_child(VM.cylinder(0.0115, 0.0115, 0.011, brass, Vector3(0, 0.024, 0), 12))
	body.add_child(VM.cylinder(0.0088, 0.0100, 0.010, brass_dark, Vector3(0, 0.014, 0), 12))
	body.add_child(VM.cylinder(0.0060, 0.0072, 0.16, brass, Vector3(0, -0.056, 0), 10))

	# Anel na cor do jogador (fita) na haste.
	var ribbon := VM.torus(0.0072, 0.0112, tag, Vector3(0, -0.020, 0), 12, 5)
	body.add_child(ribbon)

	# Palhetão (bit) com dois dentes.
	body.add_child(VM.box(Vector3(0.012, 0.040, 0.0062), brass, Vector3(0.0095, -0.108, 0.0)))
	body.add_child(VM.box(Vector3(0.024, 0.013, 0.0065), brass, Vector3(0.0230, -0.094, 0.0)))
	body.add_child(VM.box(Vector3(0.018, 0.011, 0.0065), brass_dark, Vector3(0.0200, -0.122, 0.0)))
	body.add_child(VM.sphere(0.0072, brass, Vector3(0, -0.142, 0.0)))

	return root
