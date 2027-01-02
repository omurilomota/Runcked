extends RefCounted
## Ferramentas low-poly do viewmodel em primeira pessoa.
## Todas nascem com +Y apontando para a ponta ativa e a origem no ponto de pega.

const VM = preload("res://scripts/firstperson/vm_mesh.gd")
const UI = preload("res://scripts/ui/design.gd")

static func _steel() -> StandardMaterial3D:
	return VM.rim(VM.mat(Color("#39434F"), 0.46, 0.66), 0.28, 0.34)

static func _steel_edge() -> StandardMaterial3D:
	return VM.rim(VM.mat(Color("#7D8EA3"), 0.30, 0.80), 0.30, 0.32)

static func _rubber() -> StandardMaterial3D:
	return VM.rim(VM.mat(Color("#171C23"), 0.94, 0.0), 0.32, 0.3)

static func _tape(accent: Color) -> StandardMaterial3D:
	return VM.rim(VM.mat(accent.darkened(0.18).lerp(Color("#2A323B"), 0.35), 0.86, 0.0), 0.36, 0.3)

static func make_crowbar(accent: Color) -> Node3D:
	var root := Node3D.new()
	root.name = "Crowbar"

	var steel := _steel()
	var edge := _steel_edge()
	var worn := VM.rim(VM.mat(Color("#525F70"), 0.52, 0.72), 0.30, 0.34)
	var rubber := _rubber()
	var tape := _tape(accent)

	# Haste principal em aço, levemente afilada em direção ao gancho.
	var shaft := VM.cylinder(0.0112, 0.0130, 0.52, steel, Vector3(0, 0.045, 0), 12)
	shaft.rotation.y = PI / 12.0
	root.add_child(shaft)

	# Talão: ponta chata (chisel) com fio gasto e luva de reforço.
	var chisel := VM.box(Vector3(0.032, 0.036, 0.0075), edge, Vector3(0.005, -0.244, 0.0))
	chisel.rotation.z = 0.14
	root.add_child(chisel)
	var edge_tip := VM.box(Vector3(0.026, 0.010, 0.0090), worn, Vector3(0.0088, -0.263, 0.0))
	edge_tip.rotation.z = 0.14
	root.add_child(edge_tip)
	var neck := VM.capsule(0.0142, 0.046, steel, Vector3(0.001, -0.214, 0.0), 12)
	neck.rotation.z = 0.14
	root.add_child(neck)
	var ferrule := VM.cylinder(0.0168, 0.0168, 0.022, worn, Vector3(0, -0.190, 0.0), 14)
	root.add_child(ferrule)

	# Empunhadura emborrachada com anéis de agarre e fitas na cor do jogador.
	var wrap := VM.cylinder(0.0158, 0.0158, 0.112, rubber, Vector3(0, 0.0, 0.0), 16)
	root.add_child(wrap)
	for y in [-0.036, 0.0, 0.036]:
		var ridge := VM.torus(0.0144, 0.0178, rubber, Vector3(0, y, 0), 18, 6)
		root.add_child(ridge)
	for y in [-0.056, 0.056]:
		var ring := VM.torus(0.0150, 0.0178, tape, Vector3(0, y, 0), 18, 6)
		root.add_child(ring)

	# Gancho curvo (arco no plano XY) com desgaste no ombro.
	var arc_r := 0.060
	var base_y := 0.300
	var segs := 16
	var prev := Vector3(0, base_y, 0)
	for i in range(1, segs + 1):
		var a := 2.42 * float(i) / float(segs)
		var p := Vector3(arc_r * (1.0 - cos(a)), base_y + arc_r * sin(a), 0.0)
		var rad := lerpf(0.0118, 0.0108, float(i - 1) / float(segs))
		var mat := worn if i <= 2 else steel
		root.add_child(VM.rod(prev, p, rad, mat, 12))
		prev = p
	var joint := VM.sphere(0.0112, steel, prev, 14, 7)
	root.add_child(joint)

	# Garra: duas unhas achatadas abrindo em "V" na ponta do gancho.
	var tangent := Vector3(sin(2.42), cos(2.42), 0.0).normalized()
	var perp := Vector3(-tangent.y, tangent.x, 0.0)
	for side: float in [-1.0, 1.0]:
		var ang: float = 0.18 * side
		var dir: Vector3 = tangent.rotated(Vector3(0, 0, 1), ang)
		var claw := VM.box(Vector3(0.0095, 0.030, 0.0075), steel, prev + dir * 0.015 + perp * 0.0058 * side)
		VM.align_y(claw, dir)
		root.add_child(claw)
		var claw_tip := VM.box(Vector3(0.0075, 0.008, 0.0065), edge, prev + dir * 0.030 + perp * 0.0058 * side)
		VM.align_y(claw_tip, dir)
		root.add_child(claw_tip)
	var notch := VM.sphere(0.0072, worn, prev + tangent * 0.004, 12, 6)
	root.add_child(notch)

	return root

static func make_bottle(accent: Color) -> Node3D:
	var root := Node3D.new()
	root.name = "Bottle"

	var glass := VM.glass(Color("#3F7A5C"), 0.62, Color("#122E20"), 0.16)
	var liquid := VM.glass(UI.AMBER.darkened(0.42), 0.72, Color("#3A220C"), 0.10)
	var paper := VM.rim(VM.mat(Color("#DCCCA8"), 0.88), 0.32, 0.3)
	var ink := VM.mat(Color("#1E2329"), 0.74)
	var danger := VM.mat(UI.DANGER.darkened(0.30), 0.74)
	var amber_ink := VM.mat(UI.AMBER.darkened(0.22), 0.68)
	var cork := VM.rim(VM.mat(Color("#9C7748"), 0.9), 0.32, 0.3)
	var glint := VM.glass(Color("#DCEBFF"), 0.34, Color("#9FC2E8"), 0.22)

	# Corpo, ombro e gargalo.
	root.add_child(VM.cylinder(0.034, 0.037, 0.16, glass, Vector3(0, -0.035, 0), 20))
	root.add_child(VM.cylinder(0.0160, 0.034, 0.048, glass, Vector3(0, 0.069, 0), 20))
	root.add_child(VM.cylinder(0.0140, 0.0160, 0.068, glass, Vector3(0, 0.126, 0), 16))
	var lip := VM.torus(0.0102, 0.0196, glass, Vector3(0, 0.160, 0), 20, 7)
	root.add_child(lip)
	var lip2 := VM.torus(0.0112, 0.0180, glass, Vector3(0, 0.153, 0), 20, 6)
	root.add_child(lip2)

	# Líquido âmbar dentro do corpo.
	root.add_child(VM.cylinder(0.029, 0.032, 0.105, liquid, Vector3(0, -0.060, 0), 18))

	# Rótulo de papel com faixas e "texto" em blocos.
	var label := VM.cylinder(0.0374, 0.0378, 0.080, paper, Vector3(0, -0.032, 0), 22)
	root.add_child(label)
	root.add_child(VM.cylinder(0.0382, 0.0382, 0.012, danger, Vector3(0, 0.005, 0), 22))
	root.add_child(VM.cylinder(0.0382, 0.0382, 0.006, amber_ink, Vector3(0, -0.069, 0), 22))
	for s in [-1.0, 1.0]:
		# Linhas de texto estilizadas dos dois lados do rótulo.
		for row in 3:
			var w := 0.030 - 0.007 * float(row)
			var line := VM.box(Vector3(0.0025, 0.004, w), ink, Vector3(0.0378 * s, -0.050 + float(row) * 0.011, -0.006))
			root.add_child(line)
		# Emblema (losango) sob as linhas.
		var emblem := VM.box(Vector3(0.0028, 0.016, 0.016), ink, Vector3(0.0380 * s, -0.014, 0.0))
		emblem.rotation_degrees.x = 45.0
		root.add_child(emblem)
		var gem := VM.box(Vector3(0.0034, 0.007, 0.007), amber_ink, Vector3(0.0386 * s, -0.014, 0.0))
		gem.rotation_degrees.x = 45.0
		root.add_child(gem)

	# Brilho vertical do vidro (faixa fina translúcida).
	var strip := VM.box(Vector3(0.0045, 0.135, 0.0075), glint, Vector3(0.0315, 0.020, -0.019))
	strip.rotation_degrees.y = -0.54
	strip.rotation_degrees.z = 0.045
	root.add_child(strip)

	# Rolha.
	root.add_child(VM.cylinder(0.0115, 0.0128, 0.026, cork, Vector3(0, 0.170, 0), 14))
	root.add_child(VM.torus(0.0102, 0.0138, cork, Vector3(0, 0.180, 0), 14, 6))

	return root

static func make_cutter(accent: Color) -> Node3D:
	var root := Node3D.new()
	root.name = "Cutter"

	var steel := _steel()
	var edge := _steel_edge()
	var grip := VM.rim(VM.mat(Color("#22272E"), 0.86, 0.0), 0.38, 0.3)
	var grip_dark := VM.rim(VM.mat(Color("#14181D"), 0.92, 0.0), 0.34, 0.3)
	var tape := _tape(accent)
	var bolt := VM.rim(VM.mat(Color("#7A6A4A"), 0.44, 0.8), 0.4, 0.3)

	# Pivô central (parafuso) ligando as duas hastes.
	var pivot := VM.cylinder(0.021, 0.021, 0.026, steel, Vector3(0.0, 0.095, 0.0), 16)
	pivot.rotation.x = PI * 0.5
	root.add_child(pivot)
	root.add_child(VM.sphere(0.0088, bolt, Vector3(0.0, 0.095, 0.015), 14, 7))
	root.add_child(VM.sphere(0.0088, bolt, Vector3(0.0, 0.095, -0.015), 14, 7))

	# Mola entre os cabos.
	var spring := VM.torus(0.014, 0.020, steel, Vector3(0.0, 0.010, 0.0), 16, 6)
	root.add_child(spring)

	# Duas hastes em X: cabos emborrachados para baixo, mandíbulas de aço para cima.
	for side in [-1.0, 1.0]:
		var arm := Node3D.new()
		arm.rotation.z = 0.19 * side
		root.add_child(arm)
		arm.add_child(VM.capsule(0.0160, 0.20, grip, Vector3(0.0, -0.010, 0.0), 14))
		arm.add_child(VM.cylinder(0.0185, 0.0148, 0.052, grip_dark, Vector3(0.0, 0.068, 0.0), 14))
		arm.add_child(VM.torus(0.0158, 0.0188, tape, Vector3(0.0, -0.062, 0.0), 16, 6))
		for gy in [-0.036, -0.012, 0.012]:
			arm.add_child(VM.torus(0.0152, 0.0178, grip_dark, Vector3(0.0, gy, 0.0), 16, 5))
		arm.add_child(VM.box(Vector3(0.0125, 0.095, 0.020), steel, Vector3(0.0, 0.150, 0.0)))
		var jaw := VM.box(Vector3(0.0165, 0.078, 0.028), steel, Vector3(0.004 * side, 0.224, 0.0))
		jaw.rotation.z = -0.16 * side
		arm.add_child(jaw)
		var jaw_edge := VM.box(Vector3(0.0060, 0.074, 0.029), edge, Vector3(0.0105 * side + 0.0028 * side, 0.224, 0.0))
		jaw_edge.rotation.z = -0.16 * side
		arm.add_child(jaw_edge)
		var tip := VM.box(Vector3(0.0115, 0.028, 0.023), edge, Vector3(0.013 * side, 0.262, 0.0))
		tip.rotation.z = -0.16 * side
		arm.add_child(tip)

	return root

static func make_key(accent: Color) -> Node3D:
	var root := Node3D.new()
	root.name = "Key"

	var brass := VM.rim(VM.mat(Color("#A8873F"), 0.34, 0.84), 0.48, 0.34)
	var brass_dark := VM.rim(VM.mat(Color("#6E5626"), 0.48, 0.78), 0.4, 0.3)
	var brass_edge := VM.rim(VM.mat(Color("#CDAE62"), 0.26, 0.88), 0.46, 0.34)
	var tag := VM.rim(VM.mat(accent.darkened(0.18).lerp(Color("#2A323B"), 0.35), 0.82, 0.0), 0.36, 0.3)

	# Lâmina girada em relação à pega para a silhueta aparecer de lado na câmera.
	var body := Node3D.new()
	body.name = "Blade"
	body.rotation.y = 0.65
	root.add_child(body)

	# Argola (bow) antiga no plano XY, com três lóbulos e vazado escuro.
	var bow := VM.torus(0.0160, 0.0365, brass, Vector3(0, 0.052, 0), 22, 9)
	bow.rotation_degrees.x = 90.0
	body.add_child(bow)
	for i in 3:
		var a := PI * 0.5 + float(i) * TAU / 3.0
		var lobe := VM.sphere(0.0080, brass_edge, Vector3(cos(a) * 0.026, 0.052 + sin(a) * 0.026, 0.0), 14, 7)
		body.add_child(lobe)
	var jewel := VM.prism(Vector3(0.016, 0.018, 0.0050), brass_dark, Vector3(0, 0.052, 0.0))
	jewel.rotation_degrees.z = 180.0
	body.add_child(jewel)

	# Colar e haste.
	body.add_child(VM.cylinder(0.0115, 0.0115, 0.010, brass_edge, Vector3(0, 0.0255, 0), 14))
	body.add_child(VM.cylinder(0.0090, 0.0102, 0.010, brass, Vector3(0, 0.016, 0), 14))
	body.add_child(VM.cylinder(0.0056, 0.0070, 0.16, brass, Vector3(0, -0.056, 0), 12))
	# Anéis de reforço na haste.
	body.add_child(VM.torus(0.0062, 0.0086, brass_edge, Vector3(0, -0.036, 0), 14, 6))
	body.add_child(VM.torus(0.0056, 0.0078, brass_dark, Vector3(0, -0.088, 0), 14, 6))

	# Anel na cor do jogador (fita) na haste.
	var ribbon := VM.torus(0.0066, 0.0102, tag, Vector3(0, -0.020, 0), 16, 6)
	body.add_child(ribbon)

	# Palhetão (bit) com dois dentes chanfrados.
	var bit := VM.box(Vector3(0.012, 0.040, 0.0058), brass, Vector3(0.0092, -0.108, 0.0))
	body.add_child(bit)
	body.add_child(VM.box(Vector3(0.024, 0.012, 0.0060), brass_edge, Vector3(0.0225, -0.094, 0.0)))
	body.add_child(VM.box(Vector3(0.018, 0.010, 0.0060), brass_dark, Vector3(0.0195, -0.122, 0.0)))
	var bit_tip := VM.box(Vector3(0.0075, 0.026, 0.0056), brass_edge, Vector3(0.0115, -0.138, 0.0))
	body.add_child(bit_tip)
	body.add_child(VM.sphere(0.0068, brass, Vector3(0, -0.142, 0.0), 14, 7))

	return root

static func make_card(accent: Color) -> Node3D:
	var root := Node3D.new()
	root.name = "Card"

	var plastic := VM.rim(VM.mat(Color("#D6E2EC"), 0.50, 0.06), 0.34, 0.3)
	var dark := VM.rim(VM.mat(Color("#222B36"), 0.68, 0.0), 0.3, 0.28)
	var chip := VM.rim(VM.mat(Color("#C9A44E"), 0.34, 0.80), 0.4, 0.32)
	var tag := VM.rim(VM.mat(accent.darkened(0.18).lerp(Color("#2A323B"), 0.35), 0.82, 0.0), 0.36, 0.3)

	# Cartão em pé (origem na pega) com tarja, chip e faixa na cor do jogador.
	root.add_child(VM.box(Vector3(0.090, 0.056, 0.0030), plastic, Vector3(0, 0.062, 0.0)))
	root.add_child(VM.box(Vector3(0.090, 0.015, 0.0034), dark, Vector3(0, 0.081, 0.0)))
	root.add_child(VM.box(Vector3(0.020, 0.016, 0.0038), chip, Vector3(-0.025, 0.058, 0.0006)))
	root.add_child(VM.box(Vector3(0.040, 0.004, 0.0034), tag, Vector3(0.020, 0.044, 0.0006)))
	# Clipe/porta-cartão seguro pelos dedos.
	root.add_child(VM.cylinder(0.0062, 0.0084, 0.034, dark, Vector3(0, 0.008, 0.0), 12))
	for y in [0.026, -0.002]:
		root.add_child(VM.torus(0.0076, 0.0102, tag, Vector3(0, y, 0.0), 14, 6))

	return root

static func make_shovel(accent: Color) -> Node3D:
	var root := Node3D.new()
	root.name = "Shovel"

	var wood := VM.rim(VM.mat(Color("#7C5E38"), 0.72, 0.0), 0.32, 0.3)
	var wood_dark := VM.rim(VM.mat(Color("#543F26"), 0.78, 0.0), 0.3, 0.28)
	var steel := VM.rim(VM.mat(Color("#6E7B8A"), 0.44, 0.72), 0.32, 0.34)
	var steel_edge := VM.rim(VM.mat(Color("#9AA8B8"), 0.30, 0.82), 0.34, 0.32)
	var tape := VM.rim(VM.mat(accent.darkened(0.18).lerp(Color("#2A323B"), 0.35), 0.86, 0.0), 0.36, 0.3)

	# Cabo de madeira ao longo de +Y com fita na cor do jogador e pegador em D.
	root.add_child(VM.cylinder(0.0124, 0.0146, 0.46, wood, Vector3(0, 0.16, 0.0), 12))
	root.add_child(VM.torus(0.0138, 0.0172, tape, Vector3(0, 0.030, 0.0), 16, 6))
	root.add_child(VM.torus(0.0138, 0.0172, tape, Vector3(0, -0.032, 0.0), 16, 6))
	root.add_child(VM.torus(0.0170, 0.0300, wood_dark, Vector3(0, -0.086, 0.0), 18, 7))
	root.add_child(VM.box(Vector3(0.042, 0.018, 0.016), wood_dark, Vector3(0, -0.086, 0.0)))

	# Virola, ombro e lâmina de aço em ponta.
	root.add_child(VM.cylinder(0.0166, 0.0150, 0.045, steel, Vector3(0, 0.392, 0.0), 12))
	root.add_child(VM.box(Vector3(0.120, 0.070, 0.010), steel, Vector3(0, 0.432, 0.0)))
	var blade := VM.box(Vector3(0.150, 0.200, 0.008), steel, Vector3(0, 0.548, 0.0))
	root.add_child(blade)
	var tip := VM.box(Vector3(0.120, 0.045, 0.010), steel_edge, Vector3(0, 0.662, 0.0))
	root.add_child(tip)
	root.add_child(VM.box(Vector3(0.010, 0.210, 0.010), steel_edge, Vector3(-0.074, 0.545, 0.0)))
	root.add_child(VM.box(Vector3(0.010, 0.210, 0.010), steel_edge, Vector3(0.074, 0.545, 0.0)))

	return root
