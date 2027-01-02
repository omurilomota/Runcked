extends "res://scripts/world/escola_builder.gd"
## Construtor da cena "Fazenda Santa Helena" (v0.9.0), reaproveitando a maquinaria
## de materiais, lotes e portas do EscolaBuilder. A fazenda tem 52 x 32 m: o pátio
## central liga o celeiro, o galinheiro (com as galinhas), o curral (com a cerca
## elétrica), a horta, a casa (sala, quarto, cozinha), o silo, o pasto e a estufa.

const MapFazenda = preload("res://scripts/core/maps/map_fazenda.gd")

const FAZ_MAP_ID := "fazenda"
const FAZ_SCENE_PATH := "res://scenes/fazenda.tscn"
const FAZ_CEIL := 3.2
const FAZ_DOOR_H := 2.2
const FAZ_GATE_H := 2.8
const FAZ_INNER_T := 0.2
const FAZ_OUTER_T := 0.3

const ROUTE_LOOK := {
	"saida_vala": {"kind": 0, "paint": Color(0.42, 0.34, 0.24)},
	"cerca_eletrica": {"kind": 0, "paint": Color(0.56, 0.56, 0.28)},
	"porteira": {"kind": 1, "paint": Color(0.46, 0.38, 0.26)},
	"tela_estufa": {"kind": 2, "paint": Color(0.42, 0.52, 0.42)},
}

static func build_scene() -> Node3D:
	var b = new()
	return b._build_fazenda()


func _build_fazenda() -> Node3D:
	_root = Node3D.new()
	_root.name = "Fazenda"
	_root.set_meta("map_id", FAZ_MAP_ID)
	_init_meshes()
	_init_materials()
	_init_fazenda_materials()
	_build_environment()
	_build_fazenda_architecture()
	_build_fazenda_doors()
	_build_celeiro()
	_build_galinheiro()
	_build_curral()
	_build_horta()
	_build_patio_faz()
	_build_sala()
	_build_quarto()
	_build_cozinha()
	_build_silo()
	_build_pasto()
	_build_estufa()
	_build_fazenda_signs()
	_build_fazenda_lights()
	_commit()
	return _root


func _init_fazenda_materials() -> void:
	_mats["wall"] = _wall_mat(
		Color(0.62, 0.58, 0.50), Color(0.36, 0.33, 0.28), Color(0.16, 0.15, 0.13),
		Color(0.08, 0.08, 0.07), 1.18, 0.58)
	_mats["wall_madeira"] = _wall_mat(
		Color(0.46, 0.36, 0.26), Color(0.30, 0.23, 0.16), Color(0.13, 0.10, 0.07),
		Color(0.06, 0.05, 0.04), 1.05, 0.66)
	_mats["wall_casa"] = _wall_mat(
		Color(0.64, 0.62, 0.56), Color(0.40, 0.38, 0.34), Color(0.17, 0.16, 0.14),
		Color(0.08, 0.08, 0.07), 1.05, 0.52)
	_mats["wall_estufa"] = _wall_mat(
		Color(0.56, 0.62, 0.56), Color(0.32, 0.38, 0.34), Color(0.15, 0.17, 0.16),
		Color(0.07, 0.08, 0.08), 1.30, 0.50)

	_mats["floor_celeiro"] = _floor_mat(Color(0.30, 0.26, 0.21), Color(0.34, 0.30, 0.24), 1.6, 0.0, 0.30, 0.62, 0.18, 0.34, -26.0, -10.0, -16.0, 0.0)
	_mats["floor_galinheiro"] = _floor_mat(Color(0.28, 0.25, 0.20), Color(0.32, 0.29, 0.23), 1.2, 0.0, 0.36, 0.62, 0.20, 0.32, -26.0, -18.0, 0.0, 8.0)
	_mats["floor_curral"] = _floor_mat(Color(0.26, 0.24, 0.20), Color(0.30, 0.27, 0.22), 1.0, 0.0, 0.40, 0.66, 0.24, 0.30, -18.0, -10.0, 0.0, 8.0)
	_mats["floor_horta"] = _floor_mat(Color(0.22, 0.25, 0.19), Color(0.26, 0.29, 0.22), 0.9, 0.0, 0.42, 0.62, 0.22, 0.30, -26.0, -10.0, 8.0, 16.0)
	_mats["floor_patio"] = _floor_mat(Color(0.32, 0.30, 0.26), Color(0.36, 0.34, 0.29), 2.4, 0.0, 0.32, 0.58, 0.18, 0.36, -10.0, 10.0, -16.0, 16.0)
	_mats["floor_casa"] = _floor_mat(Color(0.34, 0.30, 0.25), Color(0.38, 0.34, 0.28), 1.1, 0.0, 0.34, 0.52, 0.12, 0.40, 10.0, 26.0, -16.0, -2.0)
	_mats["floor_silo"] = _floor_mat(Color(0.30, 0.28, 0.23), Color(0.34, 0.31, 0.26), 1.8, 0.0, 0.30, 0.60, 0.18, 0.34, 10.0, 18.0, -2.0, 8.0)
	_mats["floor_pasto"] = _floor_mat(Color(0.22, 0.26, 0.20), Color(0.26, 0.30, 0.23), 1.4, 0.0, 0.40, 0.62, 0.22, 0.30, 18.0, 26.0, -2.0, 8.0)
	_mats["floor_estufa"] = _floor_mat(Color(0.24, 0.28, 0.24), Color(0.28, 0.32, 0.27), 0.7, 1.0, 0.44, 0.56, 0.16, 0.36, 10.0, 26.0, 8.0, 16.0)


# ---------------------------------------------------------------------------
# Arquitetura
# ---------------------------------------------------------------------------

func _build_fazenda_architecture() -> void:
	# ---------------- Pisos e forros ----------------
	_zone = "celeiro"
	_box("floor_celeiro", Vector3(-18.0, -0.04, -8.0), Vector3(16.0, 0.08, 16.0))
	_zone = "galinheiro"
	_box("floor_galinheiro", Vector3(-22.0, -0.04, 4.0), Vector3(8.0, 0.08, 8.0))
	_zone = "curral"
	_box("floor_curral", Vector3(-14.0, -0.04, 4.0), Vector3(8.0, 0.08, 8.0))
	_zone = "horta"
	_box("floor_horta", Vector3(-18.0, -0.04, 12.0), Vector3(16.0, 0.08, 8.0))
	_zone = "patio"
	_box("floor_patio", Vector3(0.0, -0.04, 0.0), Vector3(20.0, 0.08, 32.0))
	_zone = "sala"
	_box("floor_casa", Vector3(14.0, -0.04, -12.0), Vector3(8.0, 0.08, 8.0))
	_zone = "quarto"
	_box("floor_casa", Vector3(22.0, -0.04, -12.0), Vector3(8.0, 0.08, 8.0))
	_zone = "cozinha"
	_box("floor_casa", Vector3(18.0, -0.04, -5.0), Vector3(16.0, 0.08, 6.0))
	_zone = "silo"
	_box("floor_silo", Vector3(14.0, -0.04, 3.0), Vector3(8.0, 0.08, 10.0))
	_zone = "pasto"
	_box("floor_pasto", Vector3(22.0, -0.04, 3.0), Vector3(8.0, 0.08, 10.0))
	_zone = "estufa"
	_box("floor_estufa", Vector3(18.0, -0.04, 12.0), Vector3(16.0, 0.08, 8.0))

	_zone = "forro"
	_ceil(-26.0, 26.0, -16.0, 16.0, FAZ_CEIL, 0.12, "ceiling")

	# Paredes externas (0,3 m)
	_zone = "paredes"
	_vwall_x(-16.0, -26.15, 26.15, [], 0.0, FAZ_CEIL, FAZ_GATE_H, "wall", FAZ_OUTER_T)
	_vwall_x(16.0, -26.15, 26.15, [[-19.3, -16.7], [-1.6, 1.6], [16.7, 19.3]], 0.0, FAZ_CEIL, FAZ_GATE_H, "wall", FAZ_OUTER_T)
	_vwall_z(-26.0, -16.15, 16.15, [], 0.0, FAZ_CEIL, FAZ_GATE_H, "wall", FAZ_OUTER_T)
	_vwall_z(26.0, -16.15, 16.15, [], 0.0, FAZ_CEIL, FAZ_GATE_H, "wall", FAZ_OUTER_T)

	# Paredes internas (0,2 m)
	_vwall_z(-10.0, -16.0, 16.0, [[-10.9, -9.1], [2.8, 5.2], [11.2, 12.8]], 0.0, FAZ_CEIL, FAZ_DOOR_H, "wall_madeira", FAZ_INNER_T)
	_vwall_x(0.0, -26.0, -10.0, [[-14.7, -13.3]], 0.0, FAZ_CEIL, FAZ_DOOR_H, "wall_madeira", FAZ_INNER_T)
	_vwall_z(-18.0, 0.0, 8.0, [[3.35, 4.65]], 0.0, FAZ_CEIL, FAZ_DOOR_H, "wall_madeira", FAZ_INNER_T)
	_vwall_x(8.0, -26.0, -10.0, [[-14.7, -13.3]], 0.0, FAZ_CEIL, FAZ_DOOR_H, "wall_madeira", FAZ_INNER_T)
	_vwall_z(10.0, -16.0, 16.0, [[-12.8, -11.2], [2.3, 3.7], [11.3, 12.7]], 0.0, FAZ_CEIL, FAZ_DOOR_H, "wall_casa", FAZ_INNER_T)
	_vwall_z(18.0, -16.0, -8.0, [[-12.65, -11.35]], 0.0, FAZ_CEIL, FAZ_DOOR_H, "wall_casa", FAZ_INNER_T)
	_vwall_x(-8.0, 10.0, 26.0, [[13.35, 14.65], [21.35, 22.65]], 0.0, FAZ_CEIL, FAZ_DOOR_H, "wall_casa", FAZ_INNER_T)
	_vwall_x(-2.0, 10.0, 26.0, [[12.35, 13.65], [21.2, 22.8]], 0.0, FAZ_CEIL, FAZ_DOOR_H, "wall_casa", FAZ_INNER_T)
	_vwall_z(18.0, -2.0, 8.0, [[2.35, 3.65]], 0.0, FAZ_CEIL, FAZ_DOOR_H, "wall", FAZ_INNER_T)
	_vwall_x(8.0, 10.0, 26.0, [[12.35, 13.65], [21.3, 22.7]], 0.0, FAZ_CEIL, FAZ_DOOR_H, "wall_estufa", FAZ_INNER_T)

	# ---------------- Vigas e perfis ----------------
	_zone = "forro"
	for vz in [-12.0, -8.0, -4.0, 0.0, 4.0, 8.0, 12.0]:
		_tbox(Color(0.30, 0.24, 0.17), Vector3(-18.0, FAZ_CEIL - 0.12, vz), Vector3(16.0, 0.16, 0.16), 0.0, "satin")
	var pz := -15.0
	while pz < 16.0:
		_tbox(Color(0.34, 0.30, 0.24), Vector3(0.0, FAZ_CEIL - 0.015, pz), Vector3(20.0, 0.03, 0.035), 0.0, "flat")
		pz += 1.6

	_zone = "luzes"
	for lz in [-13.0, -8.0, -3.0]:
		_fixture(-14.0, lz, true, FAZ_CEIL - 0.06)
	for lz in [-12.0, -2.0, 8.0, 13.0]:
		_fixture(0.0, lz, false, FAZ_CEIL - 0.06)
	for lz in [-11.0, -4.0]:
		for lx in [14.0, 22.0]:
			_fixture(lx, lz, true, FAZ_CEIL - 0.06)
	_fixture(-22.0, 4.0, true, FAZ_CEIL - 0.06)
	_fixture(-14.0, 4.0, true, FAZ_CEIL - 0.06)
	for lx in [-22.0, -14.0]:
		_fixture(lx, 12.0, true, FAZ_CEIL - 0.06)
	for lz in [1.0, 6.0]:
		_fixture(14.0, lz, true, FAZ_CEIL - 0.06)
		_fixture(22.0, lz, true, FAZ_CEIL - 0.06)
	for lx in [12.0, 18.0, 24.0]:
		_fixture(lx, 12.0, true, FAZ_CEIL - 0.06)


# ---------------------------------------------------------------------------
# Portas dinâmicas
# ---------------------------------------------------------------------------

func _route_door_mat_faz(d: Dictionary) -> ShaderMaterial:
	var did := str(d["id"])
	var look: Dictionary = ROUTE_LOOK.get(did, {"kind": 0, "paint": Color(0.35, 0.38, 0.42)})
	var m := ShaderMaterial.new()
	m.shader = SHADER_ROUTE_DOOR
	m.set_shader_parameter("paint_color", look["paint"])
	m.set_shader_parameter("door_size", Vector2(float(d["w"]) - 0.06, float(d["h"]) - 0.04))
	m.set_shader_parameter("kind", int(look["kind"]))
	m.set_shader_parameter("wear", 0.66)
	m.set_shader_parameter("emission_boost", 0.12)
	return m


func _build_fazenda_doors() -> void:
	_zone = "portas"
	var doors_node := Node3D.new()
	doors_node.name = "Doors"
	_root.add_child(doors_node)
	var map_data: Dictionary = MapFazenda.build()
	for d in map_data["doors"]:
		var did := str(d["id"])
		var w: float = d["w"]
		var h: float = d["h"]
		var dtype := str(d["type"])
		var is_route := ROUTE_LOOK.has(did)
		var droot := Node3D.new()
		droot.name = "Door_" + did
		droot.position = Vector3(d["x"], 0.0, d["z"])
		if d["axis"] == "z":
			droot.rotation.y = PI * 0.5
		droot.set_meta("type", dtype)
		droot.set_meta("axis", d["axis"])
		droot.set_meta("w", w)
		droot.set_meta("h", h)
		doors_node.add_child(droot)

		var hinge := Node3D.new()
		hinge.name = "Hinge"
		hinge.position = Vector3(-w * 0.5, 0.0, 0.0)
		droot.add_child(hinge)

		var leaf := MeshInstance3D.new()
		leaf.name = "Leaf"
		var lmesh := BoxMesh.new()
		var thick := 0.09 if is_route else 0.07
		lmesh.size = Vector3(w - 0.06, h - 0.04, thick)
		leaf.mesh = lmesh
		leaf.position = Vector3(w * 0.5, h * 0.5, 0.0)
		leaf.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		hinge.add_child(leaf)

		var lock := MeshInstance3D.new()
		lock.name = "Lock"
		var lock_mesh := BoxMesh.new()
		lock_mesh.size = Vector3(0.14, 0.18, thick + 0.03)
		lock.mesh = lock_mesh
		lock.material_override = _mats["lock"]
		lock.position = Vector3((w - 0.06) * 0.5 - 0.2, 0.08, 0.0)
		lock.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		leaf.add_child(lock)

		if is_route:
			leaf.material_override = _route_door_mat_faz(d)
			if int(ROUTE_LOOK.get(did, {}).get("kind", 0)) != 2:
				var strip := MeshInstance3D.new()
				strip.name = "TypeStrip"
				var sm := BoxMesh.new()
				sm.size = Vector3(w - 0.34, 0.065, thick + 0.02)
				strip.mesh = sm
				strip.material_override = _mats["stripe"]
				strip.position = Vector3(0.0, (h - 0.04) * 0.5 - 0.2, 0.0)
				strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				leaf.add_child(strip)
			_build_fazenda_route_frame(d)
		else:
			leaf.material_override = _mats["door_leaf"]
			_build_door_trim(d, leaf, w, h, thick)
			_build_interior_frame(d)
		_door_nodes[did] = {"root": droot, "hinge": hinge, "leaf": leaf, "lock": lock, "open": 0.0, "type": dtype}


func _build_fazenda_route_frame(d: Dictionary) -> void:
	var prev := _zone
	_zone = "portas"
	var x: float = d["x"]
	var z: float = d["z"]
	var w: float = d["w"]
	var h: float = d["h"]
	var col := Color(0.22, 0.20, 0.17)
	if str(d["id"]) == "cerca_eletrica":
		# Cerca elétrica: postes, isoladores e fios de aviso.
		for sz in [-1.0, 1.0]:
			_tbox(Color(0.30, 0.26, 0.20), Vector3(x, 1.25, z + sz * (w * 0.5 + 0.08)), Vector3(0.16, 2.5, 0.16), 0.0, "satin")
			for wy in [0.45, 1.05, 1.65, 2.2]:
				_tbox(Color(0.72, 0.64, 0.26), Vector3(x, wy, z + sz * (w * 0.5 + 0.08)), Vector3(0.2, 0.09, 0.2), 0.0, "satin")
		for wy in [0.45, 1.05, 1.65, 2.2]:
			_tbox(Color(0.36, 0.36, 0.32), Vector3(x, wy, z), Vector3(0.03, 0.02, w - 0.2), 0.0, "satin")
		_tbox(Color(0.82, 0.72, 0.24), Vector3(x + 0.16, 1.42, z), Vector3(0.04, 0.34, 0.62), 0.0, "satin")
		_zone = prev
		return
	if d["axis"] == "x":
		_tbox(col, Vector3(x - w * 0.5 - 0.06, (h + 0.05) * 0.5, z), Vector3(0.12, h + 0.1, 0.36), 0.0, "satin")
		_tbox(col, Vector3(x + w * 0.5 + 0.06, (h + 0.05) * 0.5, z), Vector3(0.12, h + 0.1, 0.36), 0.0, "satin")
		_tbox(col, Vector3(x, h + 0.06, z), Vector3(w + 0.24, 0.12, 0.36), 0.0, "satin")
		_tbox(Color(0.16, 0.15, 0.13), Vector3(x, 0.025, z), Vector3(w, 0.05, 0.14), 0.0, "satin")
	else:
		_tbox(col, Vector3(x, (h + 0.05) * 0.5, z - w * 0.5 - 0.06), Vector3(0.36, h + 0.1, 0.12), 0.0, "satin")
		_tbox(col, Vector3(x, (h + 0.05) * 0.5, z + w * 0.5 + 0.06), Vector3(0.36, h + 0.1, 0.12), 0.0, "satin")
		_tbox(col, Vector3(x, h + 0.06, z), Vector3(0.36, 0.12, w + 0.24), 0.0, "satin")
		_tbox(Color(0.16, 0.15, 0.13), Vector3(x, 0.025, z), Vector3(0.14, 0.05, w), 0.0, "satin")
	if str(d["id"]) == "saida_vala":
		# Vala: monte de terra e tábua solta junto ao vão.
		_tbox(Color(0.24, 0.19, 0.14), Vector3(x - w * 0.5 - 0.5, 0.16, z + 0.3), Vector3(0.9, 0.32, 0.8), 0.2, "flat")
		_tbox(Color(0.24, 0.19, 0.14), Vector3(x + w * 0.5 + 0.5, 0.14, z - 0.2), Vector3(0.8, 0.28, 0.7), -0.3, "flat")
		_tbox(Color(0.38, 0.30, 0.22), Vector3(x + 0.4, 0.5, z + 0.15), Vector3(1.4, 0.06, 0.26), 0.35, "flat")
	_zone = prev


# ---------------------------------------------------------------------------
# Helpers de mobiliário da fazenda
# ---------------------------------------------------------------------------

func _counter(center: Vector3, w: float, d: float, top_y: float, yaw: float, col: Color, top_col: Color) -> void:
	var fr := Transform3D(Basis(Vector3.UP, yaw), center)
	_tint_local(fr, col, Vector3(0, (top_y - 0.05) * 0.5, 0), Vector3(w - 0.06, top_y - 0.05, d - 0.06), "flat")
	_tint_local(fr, top_col, Vector3(0, top_y - 0.025, 0), Vector3(w, 0.05, d), "flat")


func _wall_shelf(center: Vector3, yaw: float, w: float, d: float, h: float, board_ys: Array, col: Color) -> void:
	var fr := Transform3D(Basis(Vector3.UP, yaw), center)
	_tint_local(fr, col.darkened(0.24), Vector3(0, h * 0.5, -d * 0.5 + 0.025), Vector3(w, h, 0.05), "flat")
	for sx in [-1.0, 1.0]:
		_tint_local(fr, col, Vector3(sx * (w * 0.5 - 0.025), h * 0.5, 0), Vector3(0.05, h, d), "flat")
	for by in board_ys:
		_tint_local(fr, col.lightened(0.10), Vector3(0, float(by), 0), Vector3(w - 0.06, 0.035, d - 0.02), "flat")
	_tint_local(fr, col.lightened(0.12), Vector3(0, h, 0), Vector3(w, 0.045, d), "flat")


func _crate(center: Vector3, size: Vector3, yaw: float = 0.0) -> void:
	var fr := Transform3D(Basis(Vector3.UP, yaw), center)
	var wood := Color(0.40, 0.34, 0.25)
	var wood_d := Color(0.27, 0.23, 0.17)
	_tint_local(fr, wood, Vector3(0, size.y * 0.5, 0), Vector3(size.x, size.y, size.z), "flat")
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_tint_local(fr, wood_d, Vector3(sx * (size.x * 0.5 - 0.03), size.y * 0.5, sz * (size.z * 0.5 - 0.03)), Vector3(0.07, size.y + 0.02, 0.07), "satin")
	for sy in [size.y * 0.28, size.y * 0.74]:
		_tint_local(fr, wood_d, Vector3(0, sy, size.z * 0.5 + 0.004), Vector3(size.x, 0.06, 0.02), "satin")
		_tint_local(fr, wood_d, Vector3(0, sy, -size.z * 0.5 - 0.004), Vector3(size.x, 0.06, 0.02), "satin")


## Fardo de feno (esconderijo visual, caixa 1,1 x 1,1 m).
func _hay_bale(center: Vector3, yaw: float) -> void:
	var fr := Transform3D(Basis(Vector3.UP, yaw), center)
	var hay := Color(0.56, 0.48, 0.26)
	_tint_local(fr, hay, Vector3(0, 0.55, 0), Vector3(1.1, 1.1, 1.0), "flat")
	_tint_local(fr, hay.lightened(0.08), Vector3(0, 1.12, 0), Vector3(1.16, 0.06, 1.06), "flat")
	for sy in [0.4, 0.86]:
		_tint_local(fr, Color(0.30, 0.26, 0.18), Vector3(0, sy, 0.51), Vector3(1.14, 0.05, 0.02), "satin")
		_tint_local(fr, Color(0.30, 0.26, 0.18), Vector3(0, sy, -0.51), Vector3(1.14, 0.05, 0.02), "satin")
	_tint_local(fr, Color(0.16, 0.13, 0.09), Vector3(0, 0.58, 0.46), Vector3(1.0, 0.9, 0.16), "flat")


## Esconderijo visual: caixote aberto com tampa entreaberta (1,1 x 1,1 m).
func _crate_hideout(center: Vector3, yaw: float = 0.0) -> void:
	var fr := Transform3D(Basis(Vector3.UP, yaw), center)
	var wood := Color(0.36, 0.30, 0.22)
	_tint_local(fr, wood.darkened(0.3), Vector3(0, 0.45, 0), Vector3(1.1, 0.9, 1.05), "flat")
	_tint_local(fr, wood, Vector3(0, 0.06, 0), Vector3(1.1, 0.12, 1.05), "satin")
	_tint_local(fr, wood, Vector3(-0.52, 0.95, 0), Vector3(0.05, 0.9, 1.0), "satin", Vector3(0.0, 0.0, -0.35))
	_tint_local(fr, wood.lightened(0.1), Vector3(0.1, 1.42, -0.35), Vector3(1.0, 0.05, 0.7), "satin", Vector3(0.5, 0.0, 0.0))
	_tint_local(fr, Color(0.07, 0.06, 0.05), Vector3(0, 0.12, 0), Vector3(0.9, 0.04, 0.86), "flat")


func _locker_hideout(center: Vector3, yaw: float, col: Color = Color(0.30, 0.38, 0.44)) -> void:
	var fr := Transform3D(Basis(Vector3.UP, yaw), center)
	_tint_local(fr, Color(0.16, 0.20, 0.24), Vector3(0, 0.95, -0.05), Vector3(1.1, 1.9, 0.9), "satin")
	_tint_local(fr, col.darkened(0.2), Vector3(0, 1.92, 0.02), Vector3(1.14, 0.05, 0.98), "satin")
	_tint_local(fr, col, Vector3(-0.48, 0.95, 0.42), Vector3(0.06, 1.82, 0.62), "satin", Vector3(0.0, -0.55, 0.0))
	_tint_local(fr, col.darkened(0.08), Vector3(0.5, 0.95, 0.42), Vector3(0.05, 1.82, 0.62), "satin")
	_tint_local(fr, col.darkened(0.10), Vector3(0.0, 1.86, 0.42), Vector3(1.06, 0.06, 0.62), "satin")
	_tint_local(fr, Color(0.04, 0.05, 0.06), Vector3(0.0, 0.95, 0.41), Vector3(0.94, 1.78, 0.02), "flat")
	for vy in [0.42, 1.5]:
		_tint_local(fr, col.darkened(0.06), Vector3(0.0, vy, 0.425), Vector3(0.7, 0.05, 0.02), "satin")


## Poleiro/ninho do galinheiro (tampo em y=0,8 / 0,6 m).
func _coop_roost(center: Vector3, yaw: float) -> void:
	var fr := Transform3D(Basis(Vector3.UP, yaw), center)
	_tint_local(fr, Color(0.34, 0.28, 0.20), Vector3(0, 0.78, 0), Vector3(1.5, 0.05, 0.3), "flat")
	for sx in [-0.6, 0.6]:
		_tint_local(fr, Color(0.28, 0.23, 0.16), Vector3(sx, 0.39, 0), Vector3(0.08, 0.78, 0.26), "satin")
	for sx in [-0.4, 0.0, 0.4]:
		_tint_local(fr, Color(0.40, 0.34, 0.24), Vector3(sx, 0.6, 0.32), Vector3(0.16, 0.06, 0.5), "satin", Vector3(0.4, 0.0, 0.0))


func _nest(center: Vector3, yaw: float) -> void:
	var fr := Transform3D(Basis(Vector3.UP, yaw), center)
	_tint_local(fr, Color(0.46, 0.38, 0.24), Vector3(0, 0.3, 0), Vector3(0.7, 0.6, 0.5), "flat")
	_tint_local(fr, Color(0.58, 0.50, 0.32), Vector3(0, 0.6, 0), Vector3(0.64, 0.06, 0.44), "flat")


func _trough(center: Vector3, yaw: float, w: float = 1.2, top_y: float = 0.6) -> void:
	var fr := Transform3D(Basis(Vector3.UP, yaw), center)
	_tint_local(fr, Color(0.34, 0.30, 0.24), Vector3(0, top_y * 0.5, 0), Vector3(w, top_y, 0.5), "flat")
	_tint_local(fr, Color(0.22, 0.20, 0.16), Vector3(0, top_y - 0.04, 0), Vector3(w - 0.12, 0.08, 0.38), "flat")


func _water_tank(center: Vector3, radius: float = 0.8, h: float = 0.9) -> void:
	_push("cyl_hi", "satin", Transform3D(Basis.IDENTITY, center + Vector3(0, h * 0.5, 0)), Color(0.36, 0.38, 0.40))
	_push("cyl_lo", "flat", Transform3D(Basis.IDENTITY, center + Vector3(0, h + 0.02, 0)), Color(0.54, 0.60, 0.64))
	_tbox(Color(0.28, 0.30, 0.32), center + Vector3(0, 0.05, 0), Vector3(radius * 1.5, 0.1, radius * 1.5), 0.0, "satin")


func _fence_run_x(z: float, x0: float, x1: float, h: float = 1.5) -> void:
	var fx := x0
	while fx <= x1 + 0.01:
		_tbox(Color(0.30, 0.25, 0.18), Vector3(fx, h * 0.5, z), Vector3(0.1, h, 0.1), 0.0, "satin")
		fx += 1.0
	for wy in [0.45, 0.85, 1.25]:
		_tbox(Color(0.34, 0.28, 0.20), Vector3((x0 + x1) * 0.5, wy, z), Vector3(x1 - x0, 0.07, 0.05), 0.0, "flat")


func _fence_run_z(x: float, z0: float, z1: float, h: float = 1.5) -> void:
	var fz := z0
	while fz <= z1 + 0.01:
		_tbox(Color(0.30, 0.25, 0.18), Vector3(x, h * 0.5, fz), Vector3(0.1, h, 0.1), 0.0, "satin")
		fz += 1.0
	for wy in [0.45, 0.85, 1.25]:
		_tbox(Color(0.34, 0.28, 0.20), Vector3(x, wy, (z0 + z1) * 0.5), Vector3(0.05, 0.07, z1 - z0), 0.0, "flat")


## Galinha (visual decorativo): corpo, cabeça e crista.
func _chicken(center: Vector3, yaw: float) -> void:
	var fr := Transform3D(Basis(Vector3.UP, yaw), center)
	_tint_local(fr, Color(0.82, 0.78, 0.68), Vector3(0, 0.24, 0), Vector3(0.32, 0.26, 0.22), "flat")
	_tint_local(fr, Color(0.86, 0.82, 0.72), Vector3(0, 0.42, 0.1), Vector3(0.14, 0.16, 0.14), "flat")
	_tint_local(fr, Color(0.74, 0.22, 0.18), Vector3(0, 0.5, 0.1), Vector3(0.05, 0.07, 0.12), "flat")
	_tint_local(fr, Color(0.78, 0.56, 0.20), Vector3(0, 0.41, 0.2), Vector3(0.04, 0.05, 0.08), "flat")
	_tint_local(fr, Color(0.74, 0.70, 0.60), Vector3(0, 0.32, -0.14), Vector3(0.1, 0.16, 0.08), "flat", Vector3(-0.5, 0.0, 0.0))
	for sx in [-0.07, 0.07]:
		_tbox(Color(0.72, 0.54, 0.18), center + Vector3(sx, 0.06, 0), Vector3(0.03, 0.12, 0.03), 0.0, "satin")


## Cão de guarda (visual): casinha, corrente e cão junto ao pátio.
func _dog_post(center: Vector3) -> void:
	var fr := Transform3D(Basis.IDENTITY, center)
	_tbox(Color(0.30, 0.26, 0.20), center + Vector3(0, 0.9, 0), Vector3(0.1, 1.8, 0.1), 0.0, "satin")
	_tbox(Color(0.34, 0.30, 0.24), center + Vector3(1.2, 0.55, 0), Vector3(1.0, 1.1, 1.2), 0.0, "flat")
	_tbox(Color(0.24, 0.20, 0.16), center + Vector3(1.2, 0.48, 0.62), Vector3(0.56, 0.7, 0.06), 0.0, "flat")
	_tbox(Color(0.44, 0.26, 0.20), center + Vector3(1.2, 1.16, 0), Vector3(1.16, 0.12, 1.36), 0.0, "satin")
	_tint_local(Transform3D(Basis.IDENTITY, center + Vector3(0.55, 0.34, 0.35)), Color(0.34, 0.26, 0.20), Vector3(0, 0.24, 0), Vector3(0.56, 0.3, 0.26), "flat")
	_tint_local(Transform3D(Basis.IDENTITY, center + Vector3(0.86, 0.46, 0.35)), Color(0.38, 0.30, 0.22), Vector3(0, 0.46, 0.14), Vector3(0.24, 0.22, 0.24), "flat")
	_tint_local(Transform3D(Basis.IDENTITY, center + Vector3(0.62, 0.12, 0.28)), Color(0.30, 0.24, 0.18), Vector3(0.14, 0.12, 0.08), Vector3(0.1, 0.24, 0.1), "satin")
	_tint_local(Transform3D(Basis.IDENTITY, center + Vector3(0.62, 0.12, 0.44)), Color(0.30, 0.24, 0.18), Vector3(-0.14, 0.12, 0.06), Vector3(0.1, 0.24, 0.1), "satin")
	_tbox(Color(0.60, 0.52, 0.36), center + Vector3(0.98, 0.04, -0.2), Vector3(0.4, 0.08, 0.4), 0.0, "satin")


# ---------------------------------------------------------------------------
# Cômodos
# ---------------------------------------------------------------------------

func _build_celeiro() -> void:
	_zone = "celeiro"
	# Bancada do celeiro (y=0,9 m), prateleiras (y=1,2 m), tambor (y=0,85 m) e saco (y=0,6 m).
	_counter(Vector3(-16.0, 0.0, -6.0), 2.4, 0.8, 0.9, 0.0, Color(0.34, 0.28, 0.20), Color(0.46, 0.38, 0.26))
	for bx in [-16.7, -16.0, -15.3]:
		_tbox(Color(0.30, 0.26, 0.20), Vector3(bx, 1.06, -6.2), Vector3(0.5, 0.26, 0.34), 0.0, "satin")
	_wall_shelf(Vector3(-25.5, 0.0, -2.0), PI * 0.5, 2.0, 0.55, 1.2, [0.4, 0.8, 1.02], Color(0.36, 0.30, 0.22))
	_wall_shelf(Vector3(-10.85, 0.0, -13.0), -PI * 0.5, 2.0, 0.55, 1.2, [0.4, 0.8, 1.02], Color(0.36, 0.30, 0.22))
	_tbox(Color(0.42, 0.40, 0.34), Vector3(-12.5, 0.42, -3.0), Vector3(0.62, 0.84, 0.62), 0.0, "satin")
	_tbox(Color(0.34, 0.32, 0.28), Vector3(-12.5, 0.87, -3.0), Vector3(0.66, 0.05, 0.66), 0.0, "satin")
	_tbox(Color(0.48, 0.42, 0.32), Vector3(-13.5, 0.3, -13.5), Vector3(0.7, 0.6, 0.5), 0.0, "flat")
	_tbox(Color(0.26, 0.30, 0.24), Vector3(-22.0, 0.35, -8.5), Vector3(1.1, 0.7, 0.9), 0.12, "flat")
	# Feno empilhado, arcos e balões no fundo do celeiro.
	for hx in [-20.0, -18.6, -19.3]:
		_tbox(Color(0.52, 0.44, 0.24), Vector3(hx, 0.9, -15.2), Vector3(1.3, 0.9, 1.0), 0.05, "flat")
	_tbox(Color(0.52, 0.44, 0.24), Vector3(-19.3, 1.7, -15.2), Vector3(1.2, 0.7, 0.9), -0.08, "flat")
	_wall_sign("CELEIRO", Vector3(-18.0, 2.6, -15.88), 180.0, 1.6, Color(0.90, 0.86, 0.74), 42, 0.0036)
	_wall_sign("CELEIRO", Vector3(-10.12, 2.5, -10.0), 90.0, 1.2, Color(0.84, 0.86, 0.84), 36, 0.0032)
	_hay_bale(Vector3(-24.0, 0.0, -13.0), 0.0)
	_hay_bale(Vector3(-16.0, 0.0, -14.0), PI * 0.5)
	_hay_bale(Vector3(-24.5, 0.0, -5.0), 0.0)


func _build_galinheiro() -> void:
	_zone = "galinheiro"
	_coop_roost(Vector3(-24.5, 0.0, 2.0), 0.0)
	_nest(Vector3(-19.0, 0.0, 6.6), 0.0)
	_trough(Vector3(-21.5, 0.0, 1.0), 0.0, 0.9, 0.5)
	_tbox(Color(0.28, 0.22, 0.16), Vector3(-25.4, 1.4, 6.0), Vector3(0.6, 1.2, 1.2), 0.0, "satin")
	_fence_run_x(7.4, -25.6, -18.4)
	_wall_sign("GALINHEIRO", Vector3(-18.12, 2.4, 4.0), 90.0, 1.4, Color(0.92, 0.88, 0.74), 38, 0.0034)
	_chicken(Vector3(-22.0, 0.0, 2.0), 0.4)
	_chicken(Vector3(-21.0, 0.0, 5.5), -0.8)
	_chicken(Vector3(-23.5, 0.0, 4.0), 1.6)
	_crate_hideout(Vector3(-24.5, 0.0, 6.5), 0.1)


func _build_curral() -> void:
	_zone = "curral"
	# Cercas de madeira, cochos e caixa (ancoras em y=0,6 e 0,8 m).
	_fence_run_z(-17.4, 0.6, 7.4)
	_fence_run_x(0.6, -17.0, -10.6)
	_trough(Vector3(-16.0, 0.0, 2.0), 0.0, 1.4, 0.6)
	_trough(Vector3(-12.0, 0.0, 6.6), 0.0, 1.2, 0.6)
	_crate(Vector3(-11.0, 0.0, 1.4), Vector3(0.95, 0.8, 0.95), 0.1)
	_water_tank(Vector3(-15.0, 0.0, 5.4), 0.7, 0.8)
	# Aviso da cerca elétrica junto ao vão.
	_wall_sign("CERCA ELÉTRICA  ·  QUADRO DE ENERGIA", Vector3(-10.14, 2.2, 2.1), 90.0, 1.5, Color(0.92, 0.80, 0.30), 34, 0.0030, Color(0.08, 0.08, 0.06), "emit_amber")
	_wall_sign("CURRAL", Vector3(-14.0, 2.4, 0.12), 0.0, 1.2, Color(0.88, 0.86, 0.76), 38, 0.0034)
	_crate_hideout(Vector3(-17.0, 0.0, 6.0), 0.0)


func _build_horta() -> void:
	_zone = "horta"
	# Canteiros, bancada (y=0,9 m), caixote (y=0,6 m), carrinho (y=0,7 m).
	for cxx in [-23.0, -20.0, -17.0, -14.0, -11.5]:
		_tbox(Color(0.28, 0.22, 0.15), Vector3(cxx, 0.16, 12.6), Vector3(2.2, 0.32, 1.6), 0.0, "flat")
		_tbox(Color(0.20, 0.24, 0.16), Vector3(cxx, 0.36, 12.6), Vector3(2.0, 0.1, 1.4), 0.0, "flat")
	_counter(Vector3(-24.4, 0.0, 9.0), 1.8, 0.7, 0.9, 0.0, Color(0.34, 0.30, 0.22), Color(0.46, 0.40, 0.28))
	_crate(Vector3(-13.0, 0.0, 10.0), Vector3(0.95, 0.6, 0.95), 0.15)
	_tbox(Color(0.34, 0.36, 0.36), Vector3(-11.0, 0.35, 14.6), Vector3(0.8, 0.1, 1.1), 0.0, "satin")
	_tbox(Color(0.36, 0.38, 0.38), Vector3(-11.0, 0.66, 14.6), Vector3(0.76, 0.06, 1.02), 0.0, "satin")
	for sz in [-0.4, 0.4]:
		_push("cyl_lo", "flat", Transform3D(Basis.from_euler(Vector3(0, 0, PI * 0.5)) * Basis.from_scale(Vector3(0.16, 0.06, 0.16)), Vector3(-11.0, 0.16, 14.6 + sz)), Color(0.07, 0.07, 0.08))
	_wall_sign("HORTA", Vector3(-18.0, 2.6, 15.88), 180.0, 1.2, Color(0.86, 0.90, 0.80), 42, 0.0036)
	_wall_sign("SAÍDA A", Vector3(-18.0, 2.42, 15.82), 180.0, 0.82, Color(0.94, 0.98, 0.94), 40, 0.0040, Color(0.07, 0.09, 0.10), "emit_green")
	_crate_hideout(Vector3(-24.5, 0.0, 13.5), 0.0)


func _build_patio_faz() -> void:
	_zone = "patio"
	_wall_sign("PÁTIO", Vector3(0.0, 2.7, -15.88), 180.0, 1.2, Color(0.88, 0.86, 0.78), 42, 0.0036)
	_wall_sign("SAÍDA C", Vector3(0.0, 2.42, 15.82), 180.0, 0.82, Color(0.94, 0.98, 0.94), 40, 0.0040, Color(0.07, 0.09, 0.10), "emit_green")
	_wall_sign("PORTEIRA", Vector3(0.0, 2.9, 15.84), 180.0, 1.4, Color(0.90, 0.86, 0.74), 38, 0.0034)
	_wall_sign("CELEIRO", Vector3(-10.12, 2.5, -10.0), 90.0, 1.2, Color(0.84, 0.86, 0.84), 36, 0.0032)
	_wall_sign("HORTA", Vector3(-10.12, 2.5, 12.0), 90.0, 0.9, Color(0.84, 0.86, 0.84), 36, 0.0032)
	_wall_sign("CASA", Vector3(10.12, 2.5, -12.0), -90.0, 1.0, Color(0.84, 0.86, 0.84), 36, 0.0032)
	_wall_sign("SILO", Vector3(10.12, 2.5, 3.0), -90.0, 0.9, Color(0.84, 0.86, 0.84), 36, 0.0032)
	_wall_sign("ESTUFA", Vector3(10.12, 2.5, 12.0), -90.0, 1.0, Color(0.84, 0.86, 0.84), 36, 0.0032)
	_clock(Vector3(0.0, 2.95, 7.0), 0.0)
	# Mobiliário do pátio: mesa (y=0,78), banco (y=0,45), caixote (y=0,6),
	# carroça (y=0,75), poço (y=1,0), barril (y=0,9) e bancada (y=0,9).
	_counter(Vector3(4.0, 0.0, -9.0), 1.6, 0.8, 0.78, 0.0, Color(0.36, 0.32, 0.24), Color(0.48, 0.42, 0.30))
	_tbox(Color(0.42, 0.36, 0.26), Vector3(-2.0, 0.42, -10.0), Vector3(0.5, 0.06, 1.6), 0.0, "flat")
	for sz in [-0.6, 0.6]:
		_tbox(Color(0.30, 0.26, 0.20), Vector3(-2.0, 0.21, -10.0 + sz), Vector3(0.42, 0.42, 0.08), 0.0, "satin")
	_crate(Vector3(8.6, 0.0, 6.0), Vector3(0.95, 0.6, 0.95), 0.2)
	# Carroça (tampo em y=0,75 m).
	var cart := Transform3D(Basis(Vector3.UP, 0.35), Vector3(-4.0, 0.0, 10.5))
	_tint_local(cart, Color(0.40, 0.34, 0.24), Vector3(0, 0.72, 0), Vector3(1.5, 0.08, 0.9), "flat")
	_tint_local(cart, Color(0.30, 0.25, 0.18), Vector3(0, 0.5, 0), Vector3(1.4, 0.2, 0.8), "satin")
	for sx in [-0.5, 0.5]:
		_push("cyl_lo", "flat", cart * Transform3D(Basis.from_euler(Vector3(0, 0, PI * 0.5)) * Basis.from_scale(Vector3(0.3, 0.09, 0.3)), Vector3(sx, 0.3, 0)), Color(0.09, 0.08, 0.07))
	_tint_local(cart, Color(0.34, 0.28, 0.20), Vector3(0.95, 0.6, 0), Vector3(0.5, 0.06, 0.5), "satin")
	# Poço (tampa em y=1,0 m).
	_push("cyl_hi", "satin", Transform3D(Basis.IDENTITY, Vector3(3.0, 0.5, 5.5)), Color(0.42, 0.42, 0.40))
	_push("cyl_lo", "flat", Transform3D(Basis.IDENTITY, Vector3(3.0, 1.02, 5.5)), Color(0.52, 0.56, 0.58))
	_tbox(Color(0.32, 0.26, 0.18), Vector3(3.0, 1.3, 5.5), Vector3(0.08, 1.2, 0.08), 0.0, "satin")
	_tbox(Color(0.32, 0.26, 0.18), Vector3(3.0, 2.0, 5.5), Vector3(1.0, 0.08, 0.08), 0.0, "satin")
	_tbox(Color(0.44, 0.38, 0.28), Vector3(7.0, 0.45, -3.0), Vector3(0.6, 0.9, 0.6), 0.0, "satin")
	_wall_shelf(Vector3(-9.45, 0.0, -13.0), 90.0, 2.0, 0.55, 0.9, [], Color(0.36, 0.30, 0.22))
	# Cão de guarda e casinha.
	_dog_post(Vector3(-3.0, 0.0, -2.0))


func _build_sala() -> void:
	_zone = "sala"
	# Mesa (y=0,78 m), sofá (y=0,45 m), poltrona (y=0,45 m) e armário do vigia.
	_counter(Vector3(13.0, 0.0, -10.0), 1.6, 0.8, 0.78, 0.0, Color(0.36, 0.30, 0.22), Color(0.48, 0.42, 0.30))
	_office_chair(Transform3D(Basis(Vector3.UP, 0.0), Vector3(13.0, 0.0, -10.9)))
	_office_chair(Transform3D(Basis(Vector3.UP, PI), Vector3(13.0, 0.0, -9.1)))
	var so := Transform3D(Basis(Vector3.UP, 0.0), Vector3(13.0, 0.0, -15.2))
	_tint_local(so, Color(0.32, 0.34, 0.30), Vector3(0, 0.24, 0), Vector3(1.9, 0.42, 0.8), "flat")
	_tint_local(so, Color(0.36, 0.38, 0.34), Vector3(0, 0.48, -0.34), Vector3(1.9, 0.5, 0.12), "satin")
	for sx in [-0.8, 0.8]:
		_tint_local(so, Color(0.36, 0.38, 0.34), Vector3(sx, 0.6, 0.1), Vector3(0.16, 0.36, 0.7), "satin")
	var po := Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(15.5, 0.0, -13.0))
	_tint_local(po, Color(0.36, 0.30, 0.26), Vector3(0, 0.3, 0), Vector3(0.8, 0.42, 0.8), "flat")
	_tint_local(po, Color(0.40, 0.34, 0.28), Vector3(0, 0.46, -0.34), Vector3(0.8, 0.5, 0.12), "satin")
	# Quadro de energia na parede da sala (z=-8, x=14).
	_tbox(Color(0.34, 0.36, 0.38), Vector3(14.0, 1.55, -8.18), Vector3(0.78, 0.95, 0.14), 0.0, "satin")
	_tbox(Color(0.44, 0.46, 0.48), Vector3(14.0, 1.55, -8.26), Vector3(0.68, 0.84, 0.04), 0.0, "satin")
	_box("emit_amber", Vector3(14.0, 1.88, -8.30), Vector3(0.12, 0.06, 0.03))
	for bi in 3:
		_tbox(Color(0.14, 0.15, 0.16), Vector3(13.82 + bi * 0.18, 1.3, -8.30), Vector3(0.1, 0.2, 0.03), 0.0, "satin")
	_wall_sign("QUADRO DE ENERGIA", Vector3(14.0, 2.3, -8.28), 0.0, 1.5, Color(0.92, 0.78, 0.34), 36, 0.0032)
	_wall_sign("SALA", Vector3(14.0, 2.62, -8.12), 0.0, 0.9, Color(0.84, 0.86, 0.84), 36, 0.0032)
	_wall_sign("SALA", Vector3(10.12, 2.5, -14.0), -90.0, 0.9, Color(0.84, 0.86, 0.84), 36, 0.0032)
	_locker_hideout(Vector3(16.5, 0.0, -14.5), 0.0, Color(0.34, 0.30, 0.24))
	_locker_bank(Vector3(17.2, 0.0, -10.0), PI * 0.5)
	_tbox(Color(0.44, 0.46, 0.48), Vector3(16.95, 0.98, -10.0), Vector3(0.06, 1.74, 1.02), 0.0, "satin")
	_wall_sign("ARMÁRIO DO VIGIA", Vector3(17.2, 2.3, -8.12), 0.0, 1.5, Color(0.92, 0.80, 0.42), 36, 0.0032)


func _build_quarto() -> void:
	_zone = "quarto"
	# Cômoda (y=0,85 m), mesinha (y=0,6 m), cama e armário.
	_counter(Vector3(24.3, 0.0, -10.5), 1.8, 0.7, 0.85, 0.0, Color(0.34, 0.28, 0.22), Color(0.46, 0.38, 0.28))
	for dx in [-0.5, 0.5]:
		_tbox(Color(0.30, 0.24, 0.18), Vector3(24.3 + dx, 0.5, -10.15), Vector3(0.44, 0.36, 0.04), 0.0, "satin")
	_counter(Vector3(19.4, 0.0, -15.2), 0.8, 0.5, 0.6, 0.0, Color(0.34, 0.30, 0.24), Color(0.46, 0.40, 0.30))
	_tbox(Color(0.40, 0.34, 0.26), Vector3(20.5, 0.3, -12.6), Vector3(1.6, 0.5, 2.0), 0.0, "flat")
	_tbox(Color(0.64, 0.62, 0.58), Vector3(20.5, 0.64, -12.6), Vector3(1.56, 0.14, 1.96), 0.0, "flat")
	_tbox(Color(0.72, 0.70, 0.66), Vector3(20.5, 0.74, -13.4), Vector3(0.9, 0.12, 0.4), 0.0, "flat")
	_wall_sign("QUARTO", Vector3(22.0, 2.5, -8.12), 0.0, 1.0, Color(0.84, 0.86, 0.84), 36, 0.0032)
	_locker_hideout(Vector3(24.5, 0.0, -14.5), 0.0, Color(0.34, 0.30, 0.26))


func _build_cozinha() -> void:
	_zone = "cozinha"
	# Fogão (y=0,9 m), mesa (y=0,78 m), pia (y=0,9 m) e prateleira (y=1,2 m).
	_counter(Vector3(24.6, 0.0, -4.6), 0.8, 1.8, 0.9, 0.0, Color(0.36, 0.36, 0.34), Color(0.50, 0.50, 0.48))
	for gz in [-5.0, -4.2]:
		_tbox(Color(0.16, 0.16, 0.16), Vector3(24.6, 0.94, gz), Vector3(0.5, 0.06, 0.5), 0.0, "satin")
	_counter(Vector3(18.0, 0.0, -5.6), 1.8, 0.9, 0.78, 0.0, Color(0.36, 0.32, 0.24), Color(0.48, 0.42, 0.30))
	_office_chair(Transform3D(Basis(Vector3.UP, 0.0), Vector3(17.4, 0.0, -4.7)))
	_office_chair(Transform3D(Basis(Vector3.UP, PI), Vector3(18.6, 0.0, -6.5)))
	_counter(Vector3(10.9, 0.0, -6.6), 0.7, 1.6, 0.9, 0.0, Color(0.34, 0.36, 0.34), Color(0.56, 0.60, 0.58))
	_tint_local(Transform3D(Basis.IDENTITY, Vector3(10.9, 0.0, -6.6)), Color(0.78, 0.80, 0.80), Vector3(0, 0.92, 0), Vector3(0.46, 0.06, 1.0), "satin")
	_wall_shelf(Vector3(14.0, 0.0, -2.9), 180.0, 1.8, 0.5, 1.2, [0.4, 0.8, 1.02], Color(0.36, 0.32, 0.24))
	_wall_sign("COZINHA", Vector3(14.0, 2.5, -8.12), 0.0, 1.0, Color(0.84, 0.86, 0.84), 36, 0.0032)


func _build_silo() -> void:
	_zone = "silo"
	# Sacos (y=0,75 m), prateleira (y=1,2 m), moegas e silo de verdade.
	for sx in [10.6, 11.4, 12.2]:
		_tbox(Color(0.46, 0.42, 0.32), Vector3(sx, 0.36, 6.6), Vector3(0.6, 0.72, 0.86), 0.08, "flat")
	_tbox(Color(0.46, 0.42, 0.32), Vector3(11.4, 0.9, 6.6), Vector3(0.6, 0.36, 0.8), -0.06, "flat")
	_wall_shelf(Vector3(17.4, 0.0, 0.9), 0.0, 1.6, 0.55, 1.2, [0.4, 0.8, 1.02], Color(0.36, 0.32, 0.24))
	# Tubos e moega do silo (visual).
	_push("cyl_hi", "satin", Transform3D(Basis.IDENTITY, Vector3(15.5, 1.6, -1.2)), Color(0.42, 0.44, 0.44))
	_push("cyl_hi", "satin", Transform3D(Basis.IDENTITY, Vector3(16.4, 1.6, -1.2)), Color(0.42, 0.44, 0.44))
	_tbox(Color(0.34, 0.36, 0.36), Vector3(14.0, 0.3, -1.2), Vector3(0.9, 0.6, 0.9), 0.0, "flat")
	_wall_sign("SILO", Vector3(14.0, 2.5, -2.12), 0.0, 1.0, Color(0.84, 0.86, 0.84), 36, 0.0032)
	_wall_sign("SILO", Vector3(10.12, 2.5, 3.0), -90.0, 0.9, Color(0.84, 0.86, 0.84), 36, 0.0032)
	_locker_hideout(Vector3(16.5, 0.0, 6.0), PI, Color(0.36, 0.32, 0.24))


func _build_pasto() -> void:
	_zone = "pasto"
	# Cocho (y=0,6 m), fardo (y=0,8 m), cerca e bebedouro.
	_trough(Vector3(25.2, 0.0, 3.0), 0.0, 1.4, 0.6)
	_tbox(Color(0.50, 0.42, 0.24), Vector3(19.0, 0.4, 6.8), Vector3(1.0, 0.8, 0.8), 0.1, "flat")
	_fence_run_z(18.6, -1.6, 7.4)
	_fence_run_x(7.4, 19.0, 25.6)
	_water_tank(Vector3(20.0, 0.0, 2.0), 0.75, 0.7)
	_wall_sign("PASTO", Vector3(22.0, 2.5, -2.12), 0.0, 1.0, Color(0.84, 0.86, 0.84), 36, 0.0032)
	_wall_sign("PASTO", Vector3(18.12, 2.5, 3.0), 90.0, 1.0, Color(0.84, 0.86, 0.84), 36, 0.0032)


func _build_estufa() -> void:
	_zone = "estufa"
	# Bancada (y=0,9 m), mesa (y=0,84 m), prateleira (y=1,2 m), canteiro (y=0,6 m).
	_counter(Vector3(12.0, 0.0, 15.0), 2.2, 0.7, 0.9, 0.0, Color(0.32, 0.36, 0.32), Color(0.46, 0.50, 0.46))
	for bx in [11.4, 12.0, 12.6]:
		_tbox(Color(0.32, 0.24, 0.18), Vector3(bx, 1.02, 15.0), Vector3(0.4, 0.22, 0.4), 0.0, "flat")
	_counter(Vector3(24.6, 0.0, 10.0), 1.6, 0.8, 0.84, 0.0, Color(0.32, 0.36, 0.32), Color(0.46, 0.50, 0.46))
	_wall_shelf(Vector3(22.0, 0.0, 15.4), 180.0, 1.8, 0.55, 1.2, [0.4, 0.8, 1.02], Color(0.34, 0.38, 0.34))
	_tbox(Color(0.28, 0.24, 0.18), Vector3(15.0, 0.3, 10.0), Vector3(2.2, 0.6, 1.0), 0.0, "flat")
	_tbox(Color(0.22, 0.28, 0.18), Vector3(15.0, 0.58, 10.0), Vector3(2.0, 0.1, 0.8), 0.0, "flat")
	for px in [11.0, 15.0, 19.0, 23.0]:
		_tbox(Color(0.40, 0.44, 0.42), Vector3(px, 1.6, 8.3), Vector3(0.08, 3.2, 0.08), 0.0, "satin")
	_tbox(Color(0.36, 0.42, 0.40), Vector3(17.0, 2.7, 8.3), Vector3(13.0, 0.08, 0.08), 0.0, "satin")
	_wall_sign("ESTUFA", Vector3(18.0, 2.6, 15.88), 180.0, 1.2, Color(0.84, 0.92, 0.82), 42, 0.0036)
	_wall_sign("SAÍDA D", Vector3(18.0, 2.42, 15.82), 180.0, 0.82, Color(0.94, 0.98, 0.94), 40, 0.0040, Color(0.07, 0.09, 0.10), "emit_green")
	_crate_hideout(Vector3(24.0, 0.0, 13.0), 0.0)


func _build_fazenda_signs() -> void:
	_zone = "placas"
	_wall_sign("FAZENDA SANTA HELENA", Vector3(0.0, 2.9, -15.88), 180.0, 3.4, Color(0.92, 0.88, 0.74), 44, 0.0038)


func _build_fazenda_lights() -> void:
	var holder := Node3D.new()
	holder.name = "Lights"
	_root.add_child(holder)
	var warm := Color(1.0, 0.86, 0.62)
	var cool := Color(0.78, 0.88, 1.0)
	var green := Color(0.72, 0.90, 0.74)
	for lz in [-13.0, -8.0, -3.0]:
		_omni(holder, "Luz_Celeiro_%d" % int(lz + 20.0), Vector3(-14.0, 2.95, lz), warm, 1.05, 10.0)
	for lz in [-12.0, -2.0, 8.0, 13.0]:
		_omni(holder, "Luz_Patio_%d" % int(lz + 20.0), Vector3(0.0, 2.95, lz), cool, 1.15, 12.0)
	for lz in [-11.0, -4.0]:
		for lx in [14.0, 22.0]:
			_omni(holder, "Luz_Casa_%d_%d" % [int(lx), int(lz + 20.0)], Vector3(lx, 2.95, lz), warm, 1.0, 8.0)
	_omni(holder, "Luz_Galinheiro", Vector3(-22.0, 2.95, 4.0), green, 0.85, 8.0)
	_omni(holder, "Luz_Curral", Vector3(-14.0, 2.95, 4.0), Color(0.80, 0.86, 0.74), 0.85, 8.0)
	for lx in [-22.0, -14.0]:
		_omni(holder, "Luz_Horta_%d" % int(lx + 30.0), Vector3(lx, 2.95, 12.0), green, 0.85, 8.5)
	for lz in [1.0, 6.0]:
		_omni(holder, "Luz_Silo_%d" % int(lz + 10.0), Vector3(14.0, 2.95, lz), warm, 0.95, 8.0)
		_omni(holder, "Luz_Pasto_%d" % int(lz + 10.0), Vector3(22.0, 2.95, lz), green, 0.80, 8.5)
	for lx in [12.0, 18.0, 24.0]:
		_omni(holder, "Luz_Estufa_%d" % int(lx), Vector3(lx, 2.95, 12.0), Color(0.78, 0.96, 0.80), 0.95, 8.5)
	_omni(holder, "Emergencia_A", Vector3(-18.0, 2.5, 15.2), Color(0.45, 0.92, 0.62), 0.42, 4.2)
	_omni(holder, "Emergencia_B", Vector3(-9.0, 2.5, 4.0), Color(0.92, 0.74, 0.30), 0.42, 4.2)
	_omni(holder, "Emergencia_C", Vector3(0.0, 2.5, 15.2), Color(0.45, 0.92, 0.62), 0.42, 4.2)
	_omni(holder, "Emergencia_D", Vector3(18.0, 2.5, 15.2), Color(0.45, 0.92, 0.62), 0.40, 4.0)
