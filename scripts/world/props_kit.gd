extends RefCounted
## Camada de props de rua do "Bairro Abandonado": postes de luz com cone e
## luz real, postes de energia + fiação, carro abandonado, bancos, hidrante,
## lixeiras, paletes, entulho, poças, calçadas, guias, faixas e placas de rua.
## Tudo é embelezamento visual (sem colisão), agrupado em lotes MultiMesh.

const Batch = preload("res://scripts/world/world_batch.gd")

const LAMP_COOL := Color(0.56, 0.78, 1.0)
const LAMP_WARM := Color(1.0, 0.68, 0.34)

static func _h01(seed_v: int) -> float:
	var x := (seed_v * 374761393 + 668265263) & 0x7FFFFFFF
	x = ((x ^ (x >> 13)) * 1274126177) & 0x7FFFFFFF
	x = x ^ (x >> 16)
	return float(x & 0xFFFFFF) / 16777215.0

static func _fr(pos: Vector3, yaw_deg: float = 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, deg_to_rad(yaw_deg)), pos)

static func _box(b: Batch, fr: Transform3D, mat: String, cx: float, cy: float, cz: float, sx: float, sy: float, sz: float) -> void:
	b.add_box(mat, Vector3(cx, cy, cz), Vector3(sx, sy, sz), 0.0, fr)

static func _rot_box(b: Batch, fr: Transform3D, mat: String, cx: float, cy: float, cz: float, sx: float, sy: float, sz: float, euler: Vector3) -> void:
	b.add_box_rot(mat, Vector3(cx, cy, cz), Vector3(sx, sy, sz), euler, fr)

# ---------------------------------------------------------------------------
# Entrada principal
# ---------------------------------------------------------------------------

static func build(root: Node3D, b: Batch) -> void:
	_sidewalks(b)
	_road_markings(b)
	_puddles(b)
	_debris(b)
	_lamps(root, b)
	_power_grid(b)
	_patio_cables(b)
	_car(b, -14.4, -3.05, 3.0)
	_car_wreck(b, 30.75, -21.8, 92.0)
	_benches(b)
	_hydrants(b)
	_dumpsters(b)
	_pallets(b)
	_fences(b)
	_old_props(b)

# ---------------------------------------------------------------------------
# Calçadas, guias e faixas
# ---------------------------------------------------------------------------

static func _sidewalks(b: Batch) -> void:
	var length := 64.2
	for side in [-1.0, 1.0]:
		var zc: float = side * 4.66
		b.add_box("sidewalk", Vector3(0.0, 0.045, zc), Vector3(length, 0.09, 0.68))
		b.add_box("curb", Vector3(0.0, 0.07, side * 4.29), Vector3(length, 0.14, 0.12))
		b.add_box("curb_dark", Vector3(0.0, 0.093, side * 4.42), Vector3(length, 0.012, 0.05))
		# Juntas de dilatação da calçada.
		var x := -30.5
		while x < 31.0:
			b.add_box("curb_dark", Vector3(x, 0.092, zc), Vector3(0.035, 0.012, 0.66))
			x += 3.3
		# Bocas de lobo junto à guia.
		for gx in [-28.6, -12.4, 2.6, 11.6, 26.8]:
			b.add_box("grate", Vector3(gx, 0.032, side * 4.14), Vector3(0.64, 0.02, 0.24))
			b.add_box("grate_bar", Vector3(gx, 0.044, side * 4.14), Vector3(0.56, 0.012, 0.045))
	# Calçada curta na viela sul (encostada na parede do mercado/garagem).
	b.add_box("sidewalk", Vector3(-10.0, 0.045, 20.72), Vector3(43.0, 0.09, 0.56))
	b.add_box("curb", Vector3(-10.0, 0.07, 21.03), Vector3(43.0, 0.14, 0.1))

static func _road_markings(b: Batch) -> void:
	var y := 0.034
	# Faixa central amarela, interrompida na faixa de pedestres.
	for i in 15:
		var x := -30.6 + 4.4 * float(i)
		if absf(x - 18.5) < 2.6:
			continue
		b.add_box("road_yellow", Vector3(x, y, 0.0), Vector3(2.1, 0.012, 0.16))
	# Faixas laterais brancas, gastas.
	for side in [-1.0, 1.0]:
		for i in 17:
			var x2 := -29.2 + 3.6 * float(i)
			if absf(x2 - 18.5) < 2.6:
				continue
			b.add_box("road_white", Vector3(x2, y, side * 3.62), Vector3(1.7, 0.012, 0.1))
	# Faixa de pedestres em frente ao Pátio (zebra).
	for i in 9:
		var z := -3.52 + 0.88 * float(i)
		b.add_box("road_white", Vector3(18.5, y + 0.002, z), Vector3(2.8, 0.014, 0.44))
	# Linhas de retenção.
	b.add_box("road_white", Vector3(21.2, y, -1.85), Vector3(0.34, 0.014, 3.25))
	b.add_box("road_white", Vector3(15.8, y, 1.85), Vector3(0.34, 0.014, 3.25))
	# Tampa de bueiro.
	for m in [Vector3(-7.0, 0.036, 2.05), Vector3(9.6, 0.036, -2.1), Vector3(25.0, 0.036, 1.1)]:
		b.add_cyl("manhole", m, 0.44, 0.018)
		b.add_cyl("manhole_ring", m + Vector3(0.0, 0.008, 0.0), 0.36, 0.02)
	# Setas de mão de direção.
	for ax in [-20.5, -3.8, 8.4, 23.8]:
		for side in [-1.0, 1.0]:
			var az: float = side * 1.85
			var dirn: float = 1.0 if side < 0.0 else -1.0
			b.add_box("road_white", Vector3(ax, y, az), Vector3(1.5, 0.012, 0.14))
			b.add_box_rot("road_white", Vector3(ax + 0.72 * dirn, y, az + 0.16 * side), Vector3(0.55, 0.012, 0.12), Vector3(0.0, 0.75 * dirn, 0.0))
			b.add_box_rot("road_white", Vector3(ax + 0.72 * dirn, y, az - 0.16 * side), Vector3(0.55, 0.012, 0.12), Vector3(0.0, -0.75 * dirn, 0.0))

static func _puddles(b: Batch) -> void:
	var puddles := [
		[-13.2, 0.04, 2.35, 2.6, 1.35, 0.25], [4.6, 0.04, -2.05, 2.2, 1.1, -0.35],
		[25.4, 0.04, 2.5, 2.0, 1.0, 0.5], [-27.6, 0.04, -1.9, 1.9, 1.0, 0.1],
		[6.2, 0.04, 14.2, 1.9, 1.5, 0.4], [22.6, 0.04, -15.2, 2.4, 1.7, -0.2],
		[-19.5, 0.04, 22.2, 1.7, 0.85, 0.15], [9.8, 0.04, -12.5, 1.5, 1.9, 0.3],
	]
	for p in puddles:
		b.add_plane("puddle", Vector3(p[0], p[1], p[2]), Vector2(p[3], p[4]), float(p[5]))

# ---------------------------------------------------------------------------
# Postes de luz (luz real fria + cone + poça de luz no chão)
# ---------------------------------------------------------------------------

static func _lamp_post(root: Node3D, b: Batch, base: Vector3, head_offset: Vector3) -> void:
	var fr := _fr(base)
	var hx := head_offset.x
	var hz := head_offset.z
	var along_z := absf(hz) >= absf(hx)
	# Base e poste em dois diâmetros.
	b.add_cyl("metal_dark", Vector3(0.0, 0.04, 0.0), 0.24, 0.08, 0.0, fr)
	b.add_cyl("metal_dark", Vector3(0.0, 0.34, 0.0), 0.17, 0.62, 0.0, fr)
	b.add_cyl("metal_pole", Vector3(0.0, 2.55, 0.0), 0.085, 4.0, 0.0, fr)
	b.add_cyl("metal_pole", Vector3(0.0, 5.15, 0.0), 0.06, 1.25, 0.0, fr)
	b.add_cyl("metal_dark", Vector3(0.0, 4.55, 0.0), 0.105, 0.1, 0.0, fr)
	# Braço curvo em três trechos.
	var p0 := Vector3(0.0, 5.65, 0.0)
	var p1 := Vector3(hx * 0.42, 5.92, hz * 0.42)
	var p2 := Vector3(hx * 0.86, 5.86, hz * 0.86)
	var p3 := Vector3(hx, 5.7, hz)
	b.add_cyl_between("metal_pole", p0, p1, 0.05, fr)
	b.add_cyl_between("metal_pole", p1, p2, 0.045, fr)
	b.add_cyl_between("metal_pole", p2, p3, 0.045, fr)
	# Cabeça da luminária + lente emissiva.
	if along_z:
		_box(b, fr, "metal_dark", hx, 5.7, hz, 0.34, 0.14, 0.64)
		_box(b, fr, "lamp_lens", hx, 5.62, hz, 0.25, 0.045, 0.5)
		_box(b, fr, "metal_dark", hx, 5.78, hz, 0.22, 0.05, 0.42)
	else:
		_box(b, fr, "metal_dark", hx, 5.7, hz, 0.64, 0.14, 0.34)
		_box(b, fr, "lamp_lens", hx, 5.62, hz, 0.5, 0.045, 0.25)
		_box(b, fr, "metal_dark", hx, 5.78, hz, 0.42, 0.05, 0.22)
	# Cone de luz falso + poça de luz no chão.
	b.add_mesh_xf("cone", "cone_cool", Transform3D(Basis.IDENTITY, Vector3(hx, 2.95, hz)), fr)
	b.add_plane("pool_cool", Vector3(hx, 0.046, hz), Vector2(9.5, 9.5), 0.0, fr)
	# Luz real (sem sombra): barata para web.
	var light := OmniLight3D.new()
	light.name = "LampLight"
	light.position = base + Vector3(hx, 5.3, hz)
	light.light_color = LAMP_COOL
	light.light_energy = 3.6
	light.omni_range = 14.0
	light.omni_attenuation = 1.3
	light.light_specular = 0.4
	light.shadow_enabled = false
	root.add_child(light)

static func _lamps(root: Node3D, b: Batch) -> void:
	# Postes em vãos livres das fachadas (bocas de beco e trechos sem toldo).
	_lamp_post(root, b, Vector3(-11.35, 0.0, 4.55), Vector3(0.0, 0.0, -1.15))
	_lamp_post(root, b, Vector3(-12.5, 0.0, -4.55), Vector3(0.0, 0.0, 1.15))
	_lamp_post(root, b, Vector3(2.6, 0.0, 4.55), Vector3(0.0, 0.0, -1.15))
	_lamp_post(root, b, Vector3(14.5, 0.0, -4.55), Vector3(0.0, 0.0, 1.15))
	_lamp_post(root, b, Vector3(26.0, 0.0, 4.55), Vector3(0.0, 0.0, -1.15))
	_lamp_post(root, b, Vector3(30.6, 0.0, -16.5), Vector3(-1.25, 0.0, 0.0))

# ---------------------------------------------------------------------------
# Rede de energia: postes, cruzetas, transformador e fios
# ---------------------------------------------------------------------------

static func _power_pole(b: Batch, x: float, z: float, height: float, has_transformer: bool, wires_to: Array) -> void:
	var fr := _fr(Vector3(x, 0.0, z))
	b.add_cyl("pole_wood", Vector3(0.0, height * 0.5, 0.0), 0.135, height, 0.0, fr)
	b.add_cyl("metal_dark", Vector3(0.0, 0.35, 0.0), 0.17, 0.7, 0.0, fr)
	# Cruzeta perpendicular à rua (ao longo de Z).
	var arm_y := height - 0.35
	_box(b, fr, "pole_wood", 0.0, arm_y, 0.0, 0.12, 0.13, 1.9)
	_box(b, fr, "metal_dark", 0.02, arm_y + 0.02, 0.62, 0.03, 0.42, 0.045)
	_box(b, fr, "metal_dark", 0.02, arm_y + 0.02, -0.62, 0.03, 0.42, 0.045)
	for iz in [-0.8, 0.0, 0.8]:
		b.add_cyl("insulator", Vector3(0.0, arm_y + 0.13, iz), 0.05, 0.14, 0.0, fr)
	if has_transformer:
		b.add_cyl("metal_dark", Vector3(0.0, height - 1.25, -0.3), 0.27, 0.72, 0.0, fr)
		b.add_cyl("metal_dark", Vector3(0.0, height - 0.86, -0.3), 0.31, 0.07, 0.0, fr)
		for fi in 4:
			_box(b, fr, "metal_dark", -0.28, height - 1.25, -0.3, 0.04, 0.5, 0.1 + 0.06 * float(fi))
		_box(b, fr, "hazard_stripe", 0.0, height - 1.62, -0.3, 0.28, 0.18, 0.36)
	# Fios até os postes seguintes.
	for w in wires_to:
		var target := Vector3(float(w[0]), float(w[1]), float(w[2]))
		for iz in [-0.8, 0.0, 0.8]:
			var a := Vector3(x, arm_y + 0.2, z + iz)
			var c := Vector3(target.x, target.y, target.z + iz)
			b.add_wire("cable", a, c, 0.55, 0.017, 6)
	# Ramal de serviço até a fachada do mesmo lado da rua.
	if has_transformer:
		var wall_z := 5.05 * signf(z)
		b.add_wire("cable", Vector3(x, arm_y - 0.1, z), Vector3(x - 1.8, 3.95, wall_z), 0.25, 0.015, 5)
		b.add_wire("cable", Vector3(x, arm_y - 0.25, z), Vector3(x - 2.6, 3.75, wall_z), 0.32, 0.015, 5)

static func _power_grid(b: Batch) -> void:
	# Postes do lado sul, posicionados nas bocas dos becos e diante do bloco leste.
	_power_pole(b, -9.6, 4.55, 6.7, true, [[9.8, 6.35, 4.55]])
	_power_pole(b, 9.8, 4.55, 6.7, false, [[18.8, 6.35, 4.55]])
	_power_pole(b, 18.8, 4.55, 6.7, true, [[29.8, 6.35, 4.55]])
	_power_pole(b, 29.8, 4.55, 6.7, false, [])
	# Postes do lado norte, mais baixos, cruzando a rua com a fiação.
	_power_pole(b, -15.6, -4.55, 6.1, false, [[-9.6, 6.35, 4.55], [9.8, 6.35, 4.55]])
	_power_pole(b, 9.8, -4.55, 6.1, false, [[-9.6, 6.35, 4.55], [18.8, 6.35, 4.55]])

static func _patio_cables(b: Batch) -> void:
	b.add_wire("cable", Vector3(11.72, 4.35, -7.8), Vector3(32.0, 3.95, -12.5), 0.75, 0.019, 7)
	b.add_wire("cable", Vector3(11.72, 4.35, -19.6), Vector3(32.0, 3.95, -16.8), 0.65, 0.019, 7)
	b.add_wire("cable", Vector3(11.72, 4.6, -13.4), Vector3(11.72, 4.6, -21.2), 0.4, 0.016, 5)
	b.add_wire("cable", Vector3(-20.0, 4.1, 20.42), Vector3(-20.0, 4.1, 24.0), 0.32, 0.016, 4)
	b.add_wire("cable", Vector3(-3.5, 4.0, 20.42), Vector3(-3.5, 4.0, 24.0), 0.28, 0.016, 4)
	b.add_wire("cable", Vector3(-11.62, 4.2, -24.2), Vector3(-7.4, 4.2, -24.2), 0.4, 0.016, 4)

# ---------------------------------------------------------------------------
# Carros abandonados
# ---------------------------------------------------------------------------

static func _wheel(b: Batch, fr: Transform3D, wx: float, wz: float) -> void:
	var rot := Basis(Vector3.RIGHT, PI * 0.5)
	b.add_mesh_xf("torus", "rubber", Transform3D(rot * Basis.from_scale(Vector3(0.67, 0.67, 0.67)), Vector3(wx, 0.34, wz)), fr)
	b.add_mesh_xf("cyl", "wheel_hub", Transform3D(rot * Basis.from_scale(Vector3(0.2, 0.09, 0.2)), Vector3(wx, 0.34, wz + signf(wz) * 0.03)), fr)

static func _car(b: Batch, x: float, z: float, yaw_deg: float) -> void:
	var fr := _fr(Vector3(x, 0.03, z), yaw_deg)
	# Rodas.
	for wx in [-1.28, 1.3]:
		for wz in [-0.86, 0.86]:
			_wheel(b, fr, wx, wz)
	# Assoalho, carroceria e capôs.
	_box(b, fr, "car_trim", 0.0, 0.58, 0.0, 3.95, 0.36, 1.58)
	_box(b, fr, "car_body", 0.0, 0.88, 0.0, 4.12, 0.42, 1.78)
	_rot_box(b, fr, "car_body", 1.44, 1.08, 0.0, 1.22, 0.11, 1.68, Vector3(0.0, 0.0, -0.085))
	_rot_box(b, fr, "car_body", -1.62, 1.1, 0.0, 0.95, 0.11, 1.68, Vector3(0.0, 0.0, 0.06))
	# Cabine: teto, colunas, vidros escuros.
	_box(b, fr, "car_body", -0.18, 1.52, 0.0, 1.8, 0.08, 1.44)
	for sx in [0.74, -1.06]:
		for sz in [-0.7, 0.7]:
			var tilt: float = -0.44 if sx > 0.0 else 0.44
			_rot_box(b, fr, "car_trim", sx, 1.3, sz, 0.075, 0.64, 0.075, Vector3(0.0, 0.0, tilt))
	for sz in [-0.72, 0.72]:
		_box(b, fr, "car_trim", -0.18, 1.3, sz, 0.09, 0.6, 0.075)
		_box(b, fr, "car_glass", -0.16, 1.31, sz + signf(sz) * 0.008, 1.42, 0.4, 0.03)
	_rot_box(b, fr, "car_glass", 0.84, 1.3, 0.0, 0.035, 0.62, 1.3, Vector3(0.0, 0.0, -0.44))
	_rot_box(b, fr, "car_glass", -1.2, 1.31, 0.0, 0.035, 0.58, 1.3, Vector3(0.0, 0.0, 0.44))
	# Para-choques, grade e faróis.
	_box(b, fr, "car_trim", 2.1, 0.68, 0.0, 0.17, 0.17, 1.82)
	_box(b, fr, "car_trim", -2.1, 0.68, 0.0, 0.17, 0.17, 1.82)
	_box(b, fr, "car_trim", 2.07, 0.88, 0.0, 0.05, 0.2, 0.86)
	_box(b, fr, "car_light", 2.06, 0.94, 0.62, 0.05, 0.13, 0.3)
	_box(b, fr, "car_light_dead", 2.06, 0.94, -0.62, 0.05, 0.13, 0.3)
	_box(b, fr, "car_tail", -2.06, 0.95, 0.62, 0.05, 0.11, 0.32)
	_box(b, fr, "car_tail", -2.06, 0.95, -0.62, 0.05, 0.11, 0.32)
	# Retrovisores e maçanetas.
	for sz in [-0.95, 0.95]:
		_box(b, fr, "car_trim", 0.72, 1.18, sz, 0.16, 0.09, 0.12)
	# Sujeira/ferrugem nas laterais.
	for sz in [-0.9, 0.9]:
		_box(b, fr, "rust", -0.4, 0.62, sz, 1.2, 0.22, 0.03)
		_box(b, fr, "rust", 1.25, 0.66, sz, 0.7, 0.16, 0.03)

static func _car_wreck(b: Batch, x: float, z: float, yaw_deg: float) -> void:
	# Carcaça sem rodas no pátio: silhueta baixa e reconhecível.
	var fr := _fr(Vector3(x, 0.03, z), yaw_deg)
	_box(b, fr, "rust", 0.0, 0.46, 0.0, 3.8, 0.34, 1.62)
	_box(b, fr, "rust_dark", 0.0, 0.76, 0.0, 4.0, 0.3, 1.72)
	_rot_box(b, fr, "rust", 1.4, 0.96, 0.0, 1.15, 0.1, 1.6, Vector3(0.0, 0.0, -0.16))
	_box(b, fr, "rust_dark", -0.4, 1.28, 0.0, 1.1, 0.08, 1.38)
	for sz in [-0.7, 0.7]:
		_box(b, fr, "car_trim", 0.2, 1.05, sz, 0.08, 0.5, 0.08)
		_box(b, fr, "car_trim", -1.0, 1.05, sz, 0.08, 0.5, 0.08)
		_box(b, fr, "car_glass", -0.4, 1.06, sz, 1.15, 0.34, 0.025)
	_box(b, fr, "car_trim", 1.95, 0.6, 0.0, 0.14, 0.15, 1.8)
	_box(b, fr, "car_trim", -1.95, 0.6, 0.0, 0.14, 0.15, 1.8)
	# Rodas soltas próximas da carcaça.
	b.add_mesh_xf("torus", "rubber", Transform3D(Basis(Vector3(1, 0, 0.4).normalized(), 0.6) * Basis.from_scale(Vector3(0.66, 0.66, 0.66)), Vector3(2.25, 0.13, 1.05)), fr)

# ---------------------------------------------------------------------------
# Mobiliário urbano
# ---------------------------------------------------------------------------

static func _bench(b: Batch, x: float, z: float, yaw_deg: float, y: float = 0.09) -> void:
	var fr := _fr(Vector3(x, y, z), yaw_deg)
	var length := 1.7
	for i in 3:
		_box(b, fr, "wood_pallet", 0.0, 0.46, 0.02 + 0.16 * float(i), length, 0.045, 0.13)
		_rot_box(b, fr, "wood_pallet", 0.0, 0.66 + 0.17 * float(i), -0.2 - 0.035 * float(i), length, 0.12, 0.04, Vector3(-0.16, 0.0, 0.0))
	for sx in [-0.62, 0.62]:
		_box(b, fr, "metal_dark", sx, 0.23, 0.06, 0.06, 0.46, 0.46)
		_box(b, fr, "metal_dark", sx, 0.4, -0.12, 0.06, 0.8, 0.06)
		_box(b, fr, "metal_dark", sx, 0.62, 0.24, 0.06, 0.06, 0.38)

static func _hydrant(b: Batch, x: float, z: float, y: float = 0.09) -> void:
	var fr := _fr(Vector3(x, y, z))
	b.add_cyl("hydrant", Vector3(0.0, 0.04, 0.0), 0.17, 0.08, 0.0, fr)
	b.add_cyl("hydrant", Vector3(0.0, 0.36, 0.0), 0.12, 0.56, 0.0, fr)
	b.add_sphere("hydrant", Vector3(0.0, 0.66, 0.0), Vector3(0.27, 0.22, 0.27), fr)
	b.add_cyl("hydrant_cap", Vector3(0.0, 0.76, 0.0), 0.055, 0.09, 0.0, fr)
	b.add_cyl_between("hydrant_cap", Vector3(-0.22, 0.46, 0.0), Vector3(0.22, 0.46, 0.0), 0.055, fr, true)
	b.add_cyl_between("hydrant_cap", Vector3(0.0, 0.46, -0.02), Vector3(0.0, 0.46, 0.22), 0.055, fr, true)

static func _dumpster(b: Batch, x: float, z: float, yaw_deg: float) -> void:
	var fr := _fr(Vector3(x, 0.03, z), yaw_deg)
	_box(b, fr, "dumpster", 0.0, 0.82, 0.0, 2.2, 1.0, 1.15)
	_box(b, fr, "dumpster_dark", 0.0, 0.28, 0.0, 2.0, 0.24, 1.0)
	_rot_box(b, fr, "dumpster_dark", 0.0, 1.42, 0.29, 2.24, 0.07, 0.6, Vector3(0.16, 0.0, 0.0))
	_rot_box(b, fr, "dumpster_dark", 0.0, 1.42, -0.29, 2.24, 0.07, 0.6, Vector3(-0.16, 0.0, 0.0))
	_box(b, fr, "metal_dark", 0.0, 1.36, 0.0, 2.1, 0.07, 0.07)
	for sx in [-0.82, 0.82]:
		_box(b, fr, "dumpster_dark", sx, 0.92, 0.64, 0.13, 0.5, 0.1)
		_box(b, fr, "hazard_stripe", sx, 0.56, 0.6, 0.4, 0.1, 0.03)
	for sx in [-0.85, 0.85]:
		for sz in [-0.42, 0.42]:
			b.add_mesh_xf("torus", "rubber", Transform3D(Basis(Vector3.RIGHT, PI * 0.5) * Basis.from_scale(Vector3(0.26, 0.26, 0.26)), Vector3(sx, 0.13, sz)), fr)

static func _pallet(b: Batch, fr: Transform3D, ox: float, oy: float, oz: float, yaw: float) -> void:
	var pfr := fr * Transform3D(Basis(Vector3.UP, yaw), Vector3(ox, oy, oz))
	for i in 5:
		_box(b, pfr, "wood_pallet", 0.0, 0.115, -0.42 + 0.21 * float(i), 1.2, 0.035, 0.14)
	for sx in [-0.52, 0.0, 0.52]:
		_box(b, pfr, "wood_trim", sx, 0.055, 0.0, 0.1, 0.09, 0.92)

static func _pallets(b: Batch) -> void:
	var f1 := _fr(Vector3(-29.2, 0.09, -4.55), 4.0)
	_pallet(b, f1, 0.0, 0.0, 0.0, 0.0)
	_pallet(b, f1, 0.04, 0.15, 0.02, 0.12)
	_pallet(b, f1, -0.03, 0.30, -0.02, -0.08)
	# Palete inclinado apoiado na parede do mercado.
	var f2 := Transform3D(Basis(Vector3.UP, deg_to_rad(180.0)) * Basis(Vector3.RIGHT, deg_to_rad(-72.0)), Vector3(-13.4, 0.1, 4.42))
	_pallet(b, f2, 0.0, 0.0, 0.0, 0.0)
	# Pilha no pátio.
	var f3 := _fr(Vector3(15.4, 0.03, -16.2), 28.0)
	_pallet(b, f3, 0.0, 0.0, 0.0, 0.0)
	_pallet(b, f3, 0.02, 0.15, 0.03, -0.1)
	_pallet(b, f3, 0.0, 0.30, -0.02, 0.15)
	_pallet(b, f3, 0.0, 0.45, 0.0, 0.4)

static func _fence_run(b: Batch, x0: float, z0: float, x1: float, z1: float, height: float, y: float = 0.03) -> void:
	var d := Vector3(x1 - x0, 0.0, z1 - z0)
	var length := d.length()
	if length < 0.4:
		return
	var yaw := atan2(-d.z, d.x)
	var fr := Transform3D(Basis(Vector3.UP, yaw), Vector3(x0, y, z0))
	var posts := int(length / 1.4) + 1
	for i in posts + 1:
		var u := clampf(float(i) * 1.4, 0.0, length)
		b.add_cyl_between("metal_dark", fr * Vector3(u, 0.0, 0.0), fr * Vector3(u, height + 0.08, 0.0), 0.045, Transform3D.IDENTITY, true)
	for hh in [0.22, height * 0.55, height]:
		b.add_cyl_between("metal_dark", fr * Vector3(0.0, hh, 0.0), fr * Vector3(length, hh, 0.0), 0.028, Transform3D.IDENTITY, true)
	var u2 := 0.12
	while u2 < length - 0.05:
		b.add_box("fence_mesh", Vector3(u2, height * 0.5 + 0.02, 0.0), Vector3(0.024, height - 0.12, 0.024), 0.0, fr)
		u2 += 0.17
	b.add_cyl_between("cable", fr * Vector3(0.0, height + 0.14, 0.03), fr * Vector3(length, height + 0.14, 0.03), 0.011, Transform3D.IDENTITY, true)

static func _fences(b: Batch) -> void:
	_fence_run(b, 12.35, -5.78, 15.85, -5.78, 1.85, 0.03)
	_fence_run(b, 21.2, -5.78, 25.6, -5.78, 1.85, 0.03)
	_fence_run(b, 12.42, -12.4, 12.42, -16.0, 1.85, 0.03)

static func _cones(b: Batch, x: float, z: float, yaw_deg: float = 0.0) -> void:
	var fr := _fr(Vector3(x, 0.03, z), yaw_deg)
	_box(b, fr, "cone_base", 0.0, 0.025, 0.0, 0.38, 0.05, 0.38)
	b.add_cyl("cone_orange", Vector3(0.0, 0.2, 0.0), 0.145, 0.32, 0.0, fr)
	b.add_cyl("cone_band", Vector3(0.0, 0.39, 0.0), 0.112, 0.1, 0.0, fr)
	b.add_cyl("cone_orange", Vector3(0.0, 0.52, 0.0), 0.085, 0.2, 0.0, fr)

# ---------------------------------------------------------------------------
# Props herdados do graybox (caixas, barris, sacos de lixo) + novos
# ---------------------------------------------------------------------------

static func _crate(b: Batch, pos: Vector3, size: float, yaw_deg: float) -> void:
	var fr := _fr(pos, yaw_deg)
	_box(b, fr, "crate_wood", 0.0, size * 0.5, 0.0, size, size, size)
	for sx in [-0.42, 0.42]:
		_box(b, fr, "crate_trim", size * sx, size * 0.5, 0.0, size * 0.1, size + 0.02, size + 0.025)
	for sz in [-0.42, 0.42]:
		_box(b, fr, "crate_trim", 0.0, size * 0.5, size * sz, size + 0.025, size * 0.1, size * 0.08)
	_box(b, fr, "crate_trim", 0.0, size * 0.5, size * 0.5 + 0.005, size * 0.86, size * 0.09, size * 0.06)
	_box(b, fr, "crate_trim", 0.0, size * 0.5, -size * 0.5 - 0.005, size * 0.86, size * 0.09, size * 0.06)

static func _barrel(b: Batch, pos: Vector3, yaw_deg: float, rust: bool) -> void:
	var fr := _fr(pos, yaw_deg)
	var body := "barrel_rust" if rust else "barrel_blue"
	b.add_cyl(body, Vector3(0.0, 0.46, 0.0), 0.32, 0.92, 0.0, fr)
	b.add_cyl("metal_ring", Vector3(0.0, 0.25, 0.0), 0.345, 0.055, 0.0, fr)
	b.add_cyl("metal_ring", Vector3(0.0, 0.67, 0.0), 0.345, 0.055, 0.0, fr)
	b.add_cyl("metal_ring", Vector3(0.0, 0.93, 0.0), 0.29, 0.02, 0.0, fr)
	b.add_cyl("metal_ring", Vector3(0.0, 0.945, 0.07), 0.05, 0.025, 0.0, fr)

static func _trash_cluster(b: Batch, pos: Vector3, yaw_deg: float) -> void:
	var fr := _fr(pos, yaw_deg)
	var offsets := [Vector3(0.0, 0.29, 0.0), Vector3(0.4, 0.24, 0.15), Vector3(-0.28, 0.22, 0.28), Vector3(0.12, 0.18, -0.34)]
	var sizes := [Vector3(0.8, 0.64, 0.74), Vector3(0.64, 0.52, 0.6), Vector3(0.54, 0.44, 0.52), Vector3(0.48, 0.4, 0.46)]
	for i in offsets.size():
		b.add_sphere("trash", offsets[i], sizes[i], fr)
	b.add_cyl("trash", Vector3(0.0, 0.63, 0.0), 0.055, 0.12, 0.0, fr)
	b.add_cyl("trash", Vector3(0.4, 0.51, 0.15), 0.05, 0.1, 0.0, fr)

static func _old_props(b: Batch) -> void:
	var crates := [
		[-27.6, 4.15, 0.72, 12.0], [14.6, 4.15, 0.7, -8.0], [-10.7, -22.8, 0.66, 20.0],
		[13.1, -27.0, 0.68, -14.0], [29.4, -26.6, 0.72, 7.0], [-30.7, 12.4, 0.62, 18.0],
		[-6.55, 18.2, 0.7, 5.0], [6.45, 18.8, 0.66, -10.0], [-26.8, -20.6, 0.72, 9.0],
		[7.15, -21.6, 0.66, -6.0],
	]
	for c in crates:
		_crate(b, Vector3(c[0], 0.0, c[1]), c[2], c[3])
	_crate(b, Vector3(29.45, 0.7, -26.55), 0.52, 32.0)
	# Caixas extras junto às fachadas (fora dos corredores).
	_crate(b, Vector3(-25.3, 0.09, -4.55), 0.62, 8.0)
	_crate(b, Vector3(11.05, 0.09, 4.55), 0.58, -14.0)

	var barrels := [
		[-16.5, 4.2, 10.0, 0], [22.8, 4.25, 140.0, 1], [-11.55, 6.6, 30.0, 0],
		[8.55, 6.5, 75.0, 1], [30.8, -14.6, 20.0, 0], [-31.1, 19.0, 55.0, 1],
		[-11.05, -9.6, 15.0, 0], [-26.9, 23.0, 40.0, 1],
	]
	for bb in barrels:
		_barrel(b, Vector3(bb[0], 0.0, bb[1]), bb[2], int(bb[3]) == 1)
	# Barris novos em cantos das vielas.
	_barrel(b, Vector3(28.6, 0.03, -6.4), 25.0, false)
	_barrel(b, Vector3(13.0, 0.03, -19.3), 60.0, true)
	_barrel(b, Vector3(-9.2, 0.0, 21.6), 10.0, false)

	var trash := [
		[-11.4, 4.2, 15.0], [7.6, -4.2, 70.0], [-27.6, -4.25, 130.0], [31.2, -6.3, 40.0],
		[10.7, 21.3, 95.0], [-30.8, 6.6, 20.0], [17.8, -6.0, 170.0],
	]
	for t in trash:
		_trash_cluster(b, Vector3(t[0], 0.0, t[1]), t[2])
	_trash_cluster(b, Vector3(23.4, 0.03, -7.2), 30.0)
	_trash_cluster(b, Vector3(-29.2, 0.03, 21.2), 65.0)

static func _benches(b: Batch) -> void:
	_bench(b, -10.4, 20.78, 0.0)
	_bench(b, 3.0, 4.64, 180.0)
	_bench(b, 12.32, -8.2, 90.0, 0.03)
	_bench(b, 26.2, 4.64, 180.0)

static func _hydrants(b: Batch) -> void:
	_hydrant(b, 16.4, 4.56)
	_hydrant(b, -8.9, -4.56)

static func _dumpsters(b: Batch) -> void:
	_dumpster(b, 25.7, -6.85, 0.0)
	_dumpster(b, 13.5, -21.0, 90.0)
	_dumpster(b, -2.4, 21.35, 0.0)
	_dumpster(b, -11.2, -21.4, 90.0)

static func _debris(b: Batch) -> void:
	# Entulho e papelão espalhados de forma determinística junto às guias.
	for i in 34:
		var r1 := _h01(i * 17 + 3)
		var r2 := _h01(i * 29 + 7)
		var r3 := _h01(i * 43 + 11)
		var side: float = -1.0 if (i % 2 == 0) else 1.0
		var x := -31.0 + 62.0 * r1
		var z := side * (3.9 + 0.85 * r2)
		if absf(x - 18.5) < 2.0:
			continue
		if i % 5 == 0:
			b.add_box_rot("cardboard", Vector3(x, 0.05, z), Vector3(0.42 + 0.2 * r3, 0.012, 0.3 + 0.12 * r3), Vector3(0.0, r3 * 3.0, 0.06 if r2 > 0.5 else -0.05))
		else:
			var s := 0.1 + 0.16 * r3
			b.add_box_rot("rubble", Vector3(x, 0.04 + s * 0.35, z), Vector3(s * 1.3, s * 0.7, s), Vector3(r3 * 0.6, r3 * 4.0, r2 * 0.5))
	# Entulho no pátio e viela.
	for i in 18:
		var r := _h01(i * 53 + 5)
		var r2 := _h01(i * 61 + 9)
		var px := 13.0 + 18.0 * r
		var pz := -25.5 + 18.0 * r2
		var s2 := 0.1 + 0.2 * _h01(i * 71 + 1)
		b.add_box_rot("rubble", Vector3(px, 0.03 + s2 * 0.35, pz), Vector3(s2 * 1.3, s2 * 0.7, s2), Vector3(r * 0.5, r2 * 4.0, r * 0.4))
	for c in [Vector3(17.2, 0.03, 4.0), Vector3(16.7, 0.03, -4.05), Vector3(20.3, 0.03, -4.1)]:
		_cones(b, c.x, c.z, 0.0)
