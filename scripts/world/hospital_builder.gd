extends "res://scripts/world/escola_builder.gd"
## Construtor da cena "Hospital São Camilo" (v0.9.0), reaproveitando a maquinaria
## de materiais, lotes e portas do EscolaBuilder. O hospital tem 50 x 32 m:
## ao norte a enfermaria, a UTI e o centro cirúrgico; o corredor central cruza
## o prédio de leste a oeste; ao sul a recepção, banheiros, farmácia, corredor
## sul, ambulatório, expurgo, vestiário, copa e o estacionamento da ambulância.

const MapHospital = preload("res://scripts/core/maps/map_hospital.gd")

const HOSP_MAP_ID := "hospital"
const HOSP_SCENE_PATH := "res://scenes/hospital.tscn"
const HOSP_CEIL := 3.3
const HOSP_DOOR_H := 2.2
const HOSP_GATE_H := 2.8
const HOSP_INNER_T := 0.2
const HOSP_OUTER_T := 0.3

const ROUTE_LOOK := {
	"porta_recepcao": {"kind": 1, "paint": Color(0.42, 0.52, 0.58)},
	"portao_ambulancia": {"kind": 0, "paint": Color(0.40, 0.46, 0.44)},
	"janela_farmacia": {"kind": 2, "paint": Color(0.52, 0.56, 0.54)},
	"porta_expurgo": {"kind": 3, "paint": Color(0.56, 0.38, 0.30)},
}

static func build_scene() -> Node3D:
	var b = new()
	return b._build_hospital()


func _build_hospital() -> Node3D:
	_root = Node3D.new()
	_root.name = "Hospital"
	_root.set_meta("map_id", HOSP_MAP_ID)
	_init_meshes()
	_init_materials()
	_init_hospital_materials()
	_build_environment()
	_build_hospital_architecture()
	_build_hospital_doors()
	_build_enfermaria()
	_build_uti()
	_build_centro()
	_build_corredor_hosp()
	_build_recepcao()
	_build_banheiros_hosp()
	_build_farmacia()
	_build_corredor_sul_hosp()
	_build_ambulatorio()
	_build_expurgo()
	_build_vestiario_hosp()
	_build_copa_hosp()
	_build_estacionamento_hosp()
	_build_hospital_signs()
	_build_hospital_lights()
	_commit()
	return _root


func _init_hospital_materials() -> void:
	_mats["wall"] = _wall_mat(
		Color(0.62, 0.64, 0.63), Color(0.36, 0.40, 0.40), Color(0.16, 0.19, 0.19),
		Color(0.08, 0.09, 0.09), 1.22, 0.54)
	_mats["wall_sala"] = _wall_mat(
		Color(0.60, 0.62, 0.58), Color(0.38, 0.42, 0.38), Color(0.17, 0.19, 0.17),
		Color(0.08, 0.09, 0.08), 1.15, 0.58)
	_mats["wall_uti"] = _wall_mat(
		Color(0.58, 0.64, 0.66), Color(0.34, 0.40, 0.42), Color(0.15, 0.18, 0.19),
		Color(0.07, 0.08, 0.08), 1.28, 0.52)
	_mats["wall_est"] = _wall_mat(
		Color(0.46, 0.47, 0.46), Color(0.28, 0.29, 0.29), Color(0.14, 0.15, 0.15),
		Color(0.07, 0.07, 0.07), 1.45, 0.72)

	_mats["floor_enf"] = _floor_mat(Color(0.32, 0.34, 0.33), Color(0.36, 0.38, 0.37), 1.2, 0.0, 0.28, 0.56, 0.14, 0.40, -25.0, -9.0, -16.0, -8.0)
	_mats["floor_uti"] = _floor_mat(Color(0.29, 0.33, 0.35), Color(0.33, 0.37, 0.39), 1.0, 0.0, 0.30, 0.54, 0.12, 0.46, -9.0, 5.0, -16.0, -8.0)
	_mats["floor_centro"] = _floor_mat(Color(0.31, 0.35, 0.36), Color(0.35, 0.39, 0.40), 1.0, 0.0, 0.30, 0.50, 0.10, 0.54, 5.0, 25.0, -16.0, -8.0)
	_mats["floor_corr"] = _floor_mat(Color(0.30, 0.32, 0.31), Color(0.45, 0.45, 0.40), 0.7, 1.0, 0.52, 0.46, 0.08, 0.44, -25.0, 25.0, -8.0, -4.0)
	_mats["floor_recep"] = _floor_mat(Color(0.37, 0.35, 0.31), Color(0.49, 0.46, 0.39), 0.9, 1.0, 0.48, 0.44, 0.10, 0.46, -25.0, -9.0, -4.0, 8.0)
	_mats["floor_banh"] = _floor_mat(Color(0.33, 0.38, 0.40), Color(0.42, 0.46, 0.48), 0.5, 1.0, 0.58, 0.46, 0.06, 0.54, -25.0, -17.0, 8.0, 16.0)
	_mats["floor_farm"] = _floor_mat(Color(0.32, 0.35, 0.32), Color(0.38, 0.41, 0.37), 0.8, 1.0, 0.46, 0.48, 0.12, 0.44, -17.0, -9.0, 8.0, 16.0)
	_mats["floor_csul"] = _floor_mat(Color(0.30, 0.32, 0.31), Color(0.44, 0.44, 0.40), 0.7, 1.0, 0.52, 0.46, 0.08, 0.42, -9.0, -5.0, -4.0, 16.0)
	_mats["floor_amb"] = _floor_mat(Color(0.35, 0.34, 0.32), Color(0.44, 0.43, 0.39), 0.9, 1.0, 0.46, 0.48, 0.12, 0.42, -5.0, 7.0, -4.0, 8.0)
	_mats["floor_exp"] = _floor_mat(Color(0.30, 0.32, 0.31), Color(0.36, 0.38, 0.36), 1.2, 0.0, 0.34, 0.56, 0.14, 0.40, -5.0, 7.0, 8.0, 16.0)
	_mats["floor_vest"] = _floor_mat(Color(0.31, 0.33, 0.32), Color(0.37, 0.39, 0.37), 0.8, 1.0, 0.44, 0.50, 0.10, 0.40, 7.0, 16.0, -4.0, 6.0)
	_mats["floor_copa"] = _floor_mat(Color(0.36, 0.34, 0.31), Color(0.46, 0.44, 0.38), 0.6, 1.0, 0.46, 0.46, 0.10, 0.44, 16.0, 25.0, -4.0, 6.0)
	_mats["floor_est"] = _floor_mat(Color(0.26, 0.27, 0.27), Color(0.30, 0.31, 0.31), 2.2, 0.0, 0.20, 0.66, 0.22, 0.32, 7.0, 25.0, 6.0, 16.0)


# ---------------------------------------------------------------------------
# Arquitetura
# ---------------------------------------------------------------------------

func _build_hospital_architecture() -> void:
	# ---------------- Pisos, forros e paredes externas ----------------
	_zone = "enfermaria"
	_box("floor_enf", Vector3(-17.0, -0.04, -12.0), Vector3(16.0, 0.08, 8.0))
	_zone = "uti"
	_box("floor_uti", Vector3(-2.0, -0.04, -12.0), Vector3(14.0, 0.08, 8.0))
	_zone = "centro_cirurgico"
	_box("floor_centro", Vector3(15.0, -0.04, -12.0), Vector3(20.0, 0.08, 8.0))
	_zone = "corredor"
	_box("floor_corr", Vector3(0.0, -0.04, -6.0), Vector3(50.0, 0.08, 4.0))
	_zone = "recepcao"
	_box("floor_recep", Vector3(-17.0, -0.04, 2.0), Vector3(16.0, 0.08, 12.0))
	_zone = "banheiros"
	_box("floor_banh", Vector3(-21.0, -0.04, 12.0), Vector3(8.0, 0.08, 8.0))
	_zone = "farmacia"
	_box("floor_farm", Vector3(-13.0, -0.04, 12.0), Vector3(8.0, 0.08, 8.0))
	_zone = "corredor_sul"
	_box("floor_csul", Vector3(-7.0, -0.04, 6.0), Vector3(4.0, 0.08, 20.0))
	_zone = "ambulatorio"
	_box("floor_amb", Vector3(1.0, -0.04, 2.0), Vector3(12.0, 0.08, 12.0))
	_zone = "expurgo"
	_box("floor_exp", Vector3(1.0, -0.04, 12.0), Vector3(12.0, 0.08, 8.0))
	_zone = "vestiario"
	_box("floor_vest", Vector3(11.5, -0.04, 1.0), Vector3(9.0, 0.08, 10.0))
	_zone = "copa"
	_box("floor_copa", Vector3(20.5, -0.04, 1.0), Vector3(9.0, 0.08, 10.0))
	_zone = "estacionamento"
	_box("floor_est", Vector3(16.0, -0.04, 11.0), Vector3(18.0, 0.08, 10.0))

	_zone = "forro"
	_ceil(-25.0, 25.0, -16.0, 16.0, HOSP_CEIL, 0.12, "ceiling")

	# Paredes externas (0,3 m)
	_zone = "paredes"
	_vwall_x(-16.0, -25.15, 25.15, [], 0.0, HOSP_CEIL, HOSP_GATE_H, "wall", HOSP_OUTER_T)
	_vwall_x(16.0, -25.15, 25.15, [[-14.3, -11.7], [-0.3, 2.3], [14.5, 17.5]], 0.0, HOSP_CEIL, HOSP_GATE_H, "wall", HOSP_OUTER_T)
	_vwall_z(-25.0, -16.15, 16.15, [[0.7, 3.3]], 0.0, HOSP_CEIL, HOSP_GATE_H, "wall", HOSP_OUTER_T)
	_vwall_z(25.0, -16.15, 16.15, [], 0.0, HOSP_CEIL, HOSP_GATE_H, "wall", HOSP_OUTER_T)

	# Paredes internas (0,2 m)
	_vwall_x(-8.0, -25.0, 25.0, [[-17.8, -16.2], [-2.8, -1.2], [9.1, 10.9]], 0.0, HOSP_CEIL, HOSP_DOOR_H, "wall", HOSP_INNER_T)
	_vwall_z(-9.0, -16.0, -8.0, [], 0.0, HOSP_CEIL, HOSP_DOOR_H, "wall", HOSP_INNER_T)
	_vwall_z(5.0, -16.0, -8.0, [], 0.0, HOSP_CEIL, HOSP_DOOR_H, "wall", HOSP_INNER_T)
	_vwall_x(-4.0, -25.0, 25.0, [[-21.1, -18.9], [-9.0, -5.0, 2.7], [0.2, 1.8], [10.85, 12.15], [19.85, 21.15]], 0.0, HOSP_CEIL, HOSP_DOOR_H, "wall", HOSP_INNER_T)
	_vwall_z(-9.0, -4.0, 8.0, [[1.3, 2.7]], 0.0, HOSP_CEIL, HOSP_DOOR_H, "wall", HOSP_INNER_T)
	_vwall_z(-9.0, 8.0, 16.0, [[11.35, 12.65]], 0.0, HOSP_CEIL, HOSP_DOOR_H, "wall", HOSP_INNER_T)
	_vwall_x(8.0, -25.0, -9.0, [[-21.6, -20.4]], 0.0, HOSP_CEIL, HOSP_DOOR_H, "wall", HOSP_INNER_T)
	_vwall_z(-17.0, 8.0, 16.0, [], 0.0, HOSP_CEIL, HOSP_DOOR_H, "wall", HOSP_INNER_T)
	_vwall_z(-5.0, -4.0, 16.0, [[1.3, 2.7], [11.35, 12.65]], 0.0, HOSP_CEIL, HOSP_DOOR_H, "wall", HOSP_INNER_T)
	_vwall_x(8.0, -5.0, 7.0, [], 0.0, HOSP_CEIL, HOSP_DOOR_H, "wall", HOSP_INNER_T)
	_vwall_z(7.0, -4.0, 6.0, [], 0.0, HOSP_CEIL, HOSP_DOOR_H, "wall", HOSP_INNER_T)
	_vwall_z(7.0, 6.0, 16.0, [[10.35, 11.65]], 0.0, HOSP_CEIL, HOSP_DOOR_H, "wall", HOSP_INNER_T)
	_vwall_z(16.0, -4.0, 6.0, [], 0.0, HOSP_CEIL, HOSP_DOOR_H, "wall", HOSP_INNER_T)
	_vwall_x(6.0, 7.0, 16.0, [[10.85, 12.15]], 0.0, HOSP_CEIL, HOSP_DOOR_H, "wall", HOSP_INNER_T)
	_vwall_x(6.0, 16.0, 25.0, [[19.85, 21.15]], 0.0, HOSP_CEIL, HOSP_DOOR_H, "wall", HOSP_INNER_T)

	# ---------------- Forro e perfis ----------------
	_zone = "forro"
	var x := -24.0
	while x < 25.0:
		_tbox(Color(0.38, 0.39, 0.39), Vector3(x, HOSP_CEIL - 0.015, -6.0), Vector3(0.035, 0.03, 4.0), 0.0, "flat")
		x += 1.2
	var z := -15.0
	while z < 8.0:
		_tbox(Color(0.38, 0.39, 0.39), Vector3(-17.0, HOSP_CEIL - 0.015, z), Vector3(16.0, 0.03, 0.035), 0.0, "flat")
		z += 1.2
	z = -15.0
	while z < 8.0:
		_tbox(Color(0.38, 0.39, 0.39), Vector3(15.0, HOSP_CEIL - 0.015, z), Vector3(20.0, 0.03, 0.035), 0.0, "flat")
		z += 1.2
	z = -15.0
	while z < -8.0:
		_tbox(Color(0.38, 0.39, 0.39), Vector3(-2.0, HOSP_CEIL - 0.015, z), Vector3(14.0, 0.03, 0.035), 0.0, "flat")
		z += 1.2

	_zone = "luzes"
	var fx := -22.0
	while fx <= 22.0:
		_fixture(fx, -6.0, true, HOSP_CEIL - 0.06)
		fx += 5.0
	for gz in [-13.0, -10.0]:
		for gx in [-21.0, -13.0, -5.0, 3.0, 11.0, 19.0]:
			_fixture(gx, gz, true, HOSP_CEIL - 0.06)
	for gz in [1.0, 5.0]:
		for gx in [-21.0, -13.0, 3.0, 11.0, 19.0]:
			_fixture(gx, gz, true, HOSP_CEIL - 0.06)
	for gz in [10.0, 13.5]:
		for gx in [-21.0, -13.0, 1.0, 11.0, 19.0]:
			_fixture(gx, gz, true, HOSP_CEIL - 0.06)
	for gx in [-21.0, -13.0]:
		_fixture(gx, 3.5, true, HOSP_CEIL - 0.06)
	_fixture(-7.0, 6.0, false, HOSP_CEIL - 0.06)
	_fixture(-7.0, 12.0, false, HOSP_CEIL - 0.06)


# ---------------------------------------------------------------------------
# Portas dinâmicas
# ---------------------------------------------------------------------------

func _route_door_mat_hosp(d: Dictionary) -> ShaderMaterial:
	var did := str(d["id"])
	var look: Dictionary = ROUTE_LOOK.get(did, {"kind": 0, "paint": Color(0.35, 0.38, 0.42)})
	var m := ShaderMaterial.new()
	m.shader = SHADER_ROUTE_DOOR
	m.set_shader_parameter("paint_color", look["paint"])
	m.set_shader_parameter("door_size", Vector2(float(d["w"]) - 0.06, float(d["h"]) - 0.04))
	m.set_shader_parameter("kind", int(look["kind"]))
	m.set_shader_parameter("wear", 0.56)
	m.set_shader_parameter("emission_boost", 0.12)
	return m


func _build_hospital_doors() -> void:
	_zone = "portas"
	var doors_node := Node3D.new()
	doors_node.name = "Doors"
	_root.add_child(doors_node)
	var map_data: Dictionary = MapHospital.build()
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
			leaf.material_override = _route_door_mat_hosp(d)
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
			_build_hospital_route_frame(d)
		else:
			leaf.material_override = _mats["door_leaf"]
			_build_door_trim(d, leaf, w, h, thick)
			_build_interior_frame(d)
		_door_nodes[did] = {"root": droot, "hinge": hinge, "leaf": leaf, "lock": lock, "open": 0.0, "type": dtype}


func _build_hospital_route_frame(d: Dictionary) -> void:
	var prev := _zone
	_zone = "portas"
	var x: float = d["x"]
	var z: float = d["z"]
	var w: float = d["w"]
	var h: float = d["h"]
	var col := Color(0.16, 0.19, 0.21)
	if d["axis"] == "x":
		_tbox(col, Vector3(x - w * 0.5 - 0.06, (h + 0.05) * 0.5, z), Vector3(0.12, h + 0.1, 0.36), 0.0, "satin")
		_tbox(col, Vector3(x + w * 0.5 + 0.06, (h + 0.05) * 0.5, z), Vector3(0.12, h + 0.1, 0.36), 0.0, "satin")
		_tbox(col, Vector3(x, h + 0.06, z), Vector3(w + 0.24, 0.12, 0.36), 0.0, "satin")
		_tbox(Color(0.15, 0.17, 0.19), Vector3(x, 0.025, z), Vector3(w, 0.05, 0.14), 0.0, "satin")
	else:
		_tbox(col, Vector3(x, (h + 0.05) * 0.5, z - w * 0.5 - 0.06), Vector3(0.36, h + 0.1, 0.12), 0.0, "satin")
		_tbox(col, Vector3(x, (h + 0.05) * 0.5, z + w * 0.5 + 0.06), Vector3(0.36, h + 0.1, 0.12), 0.0, "satin")
		_tbox(col, Vector3(x, h + 0.06, z), Vector3(0.36, 0.12, w + 0.24), 0.0, "satin")
		_tbox(Color(0.15, 0.17, 0.19), Vector3(x, 0.025, z), Vector3(0.14, 0.05, w), 0.0, "satin")
	_zone = prev


# ---------------------------------------------------------------------------
# Helpers de mobiliário do hospital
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


func _waiting_bench(center: Vector3, yaw: float, length: float = 1.8) -> void:
	var fr := Transform3D(Basis(Vector3.UP, yaw), center)
	var seat := Color(0.34, 0.42, 0.46)
	var metal := Color(0.30, 0.32, 0.34)
	_tint_local(fr, seat, Vector3(0, 0.425, 0), Vector3(length, 0.05, 0.45), "flat")
	_tint_local(fr, seat, Vector3(0, 0.74, -0.21), Vector3(length, 0.42, 0.05), "flat")
	for sx in [-1.0, 1.0]:
		_tint_local(fr, metal, Vector3(sx * (length * 0.5 - 0.15), 0.21, 0), Vector3(0.06, 0.42, 0.4), "satin")
		_tint_local(fr, metal, Vector3(sx * (length * 0.5 - 0.15), 0.78, -0.2), Vector3(0.05, 0.62, 0.05), "satin")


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


func _crate_hideout(center: Vector3, yaw: float = 0.0) -> void:
	var fr := Transform3D(Basis(Vector3.UP, yaw), center)
	var wood := Color(0.36, 0.30, 0.22)
	_tint_local(fr, wood.darkened(0.3), Vector3(0, 0.45, 0), Vector3(1.1, 0.9, 1.05), "flat")
	_tint_local(fr, wood, Vector3(0, 0.06, 0), Vector3(1.1, 0.12, 1.05), "satin")
	_tint_local(fr, wood, Vector3(-0.52, 0.95, 0), Vector3(0.05, 0.9, 1.0), "satin", Vector3(0.0, 0.0, -0.35))
	_tint_local(fr, wood.lightened(0.1), Vector3(0.1, 1.42, -0.35), Vector3(1.0, 0.05, 0.7), "satin", Vector3(0.5, 0.0, 0.0))
	_tint_local(fr, Color(0.07, 0.06, 0.05), Vector3(0, 0.12, 0), Vector3(0.9, 0.04, 0.86), "flat")


## Esconderijo visual: maca hospitalar (1,1 x 1,1 m), colchão em y=0,7 m.
func _stretcher_hideout(center: Vector3, yaw: float) -> void:
	var fr := Transform3D(Basis(Vector3.UP, yaw), center)
	var metal := Color(0.46, 0.48, 0.50)
	_tint_local(fr, Color(0.60, 0.62, 0.62), Vector3(0, 0.70, 0), Vector3(1.1, 0.06, 1.0), "flat")
	_tint_local(fr, Color(0.52, 0.60, 0.62), Vector3(0, 0.75, 0), Vector3(1.02, 0.06, 0.94), "flat")
	_tint_local(fr, Color(0.72, 0.74, 0.72), Vector3(0, 0.80, -0.34), Vector3(0.6, 0.08, 0.24), "flat")
	_tint_local(fr, metal, Vector3(0, 0.63, 0), Vector3(1.08, 0.05, 0.98), "satin")
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_tint_local(fr, metal, Vector3(sx * 0.44, 0.34, sz * 0.4), Vector3(0.05, 0.58, 0.05), "satin")
			_push("cyl_lo", "flat", fr * Transform3D(Basis.from_euler(Vector3(0, 0, PI * 0.5)) * Basis.from_scale(Vector3(0.07, 0.04, 0.07)), Vector3(sx * 0.44, 0.07, sz * 0.4)), Color(0.08, 0.08, 0.09))
	_tint_local(fr, metal, Vector3(0.52, 0.95, 0), Vector3(0.04, 0.5, 0.9), "satin")
	_tint_local(fr, metal, Vector3(-0.52, 0.95, 0), Vector3(0.04, 0.5, 0.9), "satin")


## Biombo curto de enfermaria (visual, sem colisão).
func _curtain(center: Vector3, yaw: float, length: float = 2.2) -> void:
	var fr := Transform3D(Basis(Vector3.UP, yaw), center)
	_tint_local(fr, Color(0.58, 0.66, 0.70), Vector3(0, 1.45, 0), Vector3(length, 1.9, 0.03), "flat")
	_tint_local(fr, Color(0.34, 0.36, 0.38), Vector3(0, 2.44, 0), Vector3(length + 0.1, 0.05, 0.05), "satin")


func _instrument_tray(center: Vector3, yaw: float) -> void:
	var fr := Transform3D(Basis(Vector3.UP, yaw), center)
	_tint_local(fr, Color(0.50, 0.52, 0.54), Vector3(0, 0.86, 0), Vector3(0.7, 0.06, 0.42), "satin")
	_tint_local(fr, Color(0.30, 0.32, 0.34), Vector3(0, 0.45, 0), Vector3(0.06, 0.86, 0.06), "satin")
	_tint_local(fr, Color(0.30, 0.32, 0.34), Vector3(0, 0.05, 0), Vector3(0.6, 0.06, 0.06), "satin")


func _monitor_stand(center: Vector3, yaw: float) -> void:
	var fr := Transform3D(Basis(Vector3.UP, yaw), center)
	_tint_local(fr, Color(0.28, 0.30, 0.32), Vector3(0, 0.44, 0), Vector3(0.06, 0.88, 0.06), "satin")
	_tint_local(fr, Color(0.30, 0.32, 0.34), Vector3(0, 0.04, 0), Vector3(0.5, 0.06, 0.5), "satin")
	_tint_local(fr, Color(0.12, 0.14, 0.16), Vector3(0, 1.04, 0), Vector3(0.54, 0.38, 0.08), "satin")
	_box("emit_green", center + Vector3(0.0, 1.05, 0.05), Vector3(0.46, 0.3, 0.02), yaw)


# ---------------------------------------------------------------------------
# Cômodos
# ---------------------------------------------------------------------------

func _build_enfermaria() -> void:
	_zone = "enfermaria"
	# Posto de enfermagem (tampo em y=0,95 m).
	_counter(Vector3(-17.0, 0.0, -11.0), 2.4, 0.8, 0.95, 0.0, Color(0.34, 0.36, 0.36), Color(0.58, 0.62, 0.62))
	_tbox(Color(0.14, 0.16, 0.18), Vector3(-17.0, 1.42, -10.55), Vector3(1.5, 0.8, 0.06), 0.0, "satin")
	_wall_sign("POSTO DE ENFERMAGEM", Vector3(-17.0, 1.62, -10.5), 0.0, 1.5, Color(0.90, 0.90, 0.84), 40, 0.0032, Color(0.08, 0.10, 0.11))
	# Mesinha de cabeceira (tampo em y=0,78 m) e armários de remédios (y=1,2 m).
	_counter(Vector3(-14.5, 0.0, -14.5), 0.9, 0.55, 0.78, 0.0, Color(0.36, 0.34, 0.30), Color(0.52, 0.48, 0.40))
	_wall_shelf(Vector3(-24.55, 0.0, -12.0), PI * 0.5, 1.8, 0.55, 1.2, [0.4, 0.8, 1.02], Color(0.38, 0.42, 0.42))
	_wall_shelf(Vector3(-9.4, 0.0, -12.0), -PI * 0.5, 1.8, 0.55, 1.2, [0.4, 0.8, 1.02], Color(0.38, 0.42, 0.42))
	# Camas e biombos.
	for bx in [-23.0, -18.6, -10.6]:
		_tbox(Color(0.50, 0.52, 0.52), Vector3(bx, 0.55, -11.2), Vector3(1.9, 0.5, 0.9), 0.0, "flat")
		_tbox(Color(0.66, 0.70, 0.70), Vector3(bx, 0.84, -11.2), Vector3(1.84, 0.1, 0.84), 0.0, "flat")
		_tbox(Color(0.72, 0.74, 0.72), Vector3(bx - 0.7, 0.9, -11.2), Vector3(0.36, 0.12, 0.78), 0.0, "flat")
		_tbox(Color(0.42, 0.44, 0.46), Vector3(bx, 0.24, -11.2), Vector3(1.9, 0.06, 0.86), 0.0, "satin")
	_curtain(Vector3(-20.8, 0.0, -11.2), 0.0, 2.3)
	_curtain(Vector3(-16.4, 0.0, -11.2), 0.0, 2.3)
	_wall_sign("ENFERMARIA", Vector3(-17.0, 2.6, -15.88), 180.0, 2.0, Color(0.86, 0.88, 0.86), 42, 0.0036)
	_wall_sign("SAÍDA A", Vector3(-24.82, 2.42, 2.0), -90.0, 0.82, Color(0.94, 0.98, 0.94), 40, 0.0040, Color(0.07, 0.09, 0.10), "emit_green")
	_extinguisher(Vector3(-9.6, 1.05, -8.28), 0.0)
	# Esconderijos: duas macas.
	_stretcher_hideout(Vector3(-21.5, 0.0, -14.0), 0.0)
	_stretcher_hideout(Vector3(-12.5, 0.0, -14.0), 0.0)


func _build_uti() -> void:
	_zone = "uti"
	# Carrinho de monitor (tampo em y=0,9 m), bancada e prateleiras.
	_monitor_stand(Vector3(-5.0, 0.0, -13.0), 0.0)
	_counter(Vector3(3.5, 0.0, -14.5), 1.8, 0.7, 0.95, 0.0, Color(0.32, 0.36, 0.38), Color(0.56, 0.60, 0.62))
	_wall_shelf(Vector3(-8.4, 0.0, -11.0), -PI * 0.5, 2.0, 0.55, 1.2, [0.4, 0.8, 1.02], Color(0.36, 0.42, 0.44))
	_wall_shelf(Vector3(-8.4, 0.0, -14.5), -PI * 0.5, 1.6, 0.55, 1.2, [0.4, 0.8, 1.02], Color(0.36, 0.42, 0.44))
	# Leitos de UTI com monitores.
	for ux in [-6.0, -0.6, -3.2]:
		var uz := -11.6
		_tbox(Color(0.44, 0.46, 0.48), Vector3(ux, 0.52, uz), Vector3(1.8, 0.46, 0.86), 0.0, "flat")
		_tbox(Color(0.62, 0.68, 0.70), Vector3(ux, 0.80, uz), Vector3(1.74, 0.1, 0.8), 0.0, "flat")
		_monitor_stand(Vector3(ux + 1.05, 0.0, uz), 0.0)
	_wall_sign("UTI", Vector3(-2.0, 2.6, -15.88), 180.0, 1.4, Color(0.86, 0.90, 0.90), 42, 0.0036)
	_wall_sign("UTI", Vector3(-2.4, 2.5, -8.12), 0.0, 1.0, Color(0.84, 0.86, 0.84), 36, 0.0032)
	_stretcher_hideout(Vector3(1.5, 0.0, -14.0), 0.0)


func _build_centro() -> void:
	_zone = "centro_cirurgico"
	# Mesa de instrumentos (y=0,9 m), pia de escrubagem, prateleira e mesa de cirurgia.
	_counter(Vector3(12.0, 0.0, -14.0), 1.6, 0.8, 0.9, 0.0, Color(0.32, 0.36, 0.38), Color(0.54, 0.58, 0.60))
	_instrument_tray(Vector3(12.0, 0.0, -13.7), 0.0)
	_counter(Vector3(8.0, 0.0, -10.0), 0.8, 1.6, 0.9, 0.0, Color(0.34, 0.38, 0.40), Color(0.58, 0.62, 0.64))
	for sz in [-10.4, -9.6]:
		_tint_local(Transform3D(Basis.IDENTITY, Vector3(8.0, 0.0, sz)), Color(0.78, 0.80, 0.80), Vector3(0, 0.92, 0), Vector3(0.5, 0.06, 0.6), "satin")
	_wall_shelf(Vector3(16.0, 0.0, -15.45), 180.0, 1.8, 0.55, 1.2, [0.4, 0.8, 1.02], Color(0.36, 0.40, 0.42))
	# Mesa de cirurgia (tampo em y=0,85 m) com foco cirúrgico.
	_tbox(Color(0.40, 0.44, 0.46), Vector3(17.0, 0.42, -11.0), Vector3(1.0, 0.8, 0.5), 0.0, "satin")
	_tbox(Color(0.56, 0.62, 0.64), Vector3(17.0, 0.82, -11.0), Vector3(2.2, 0.08, 0.9), 0.0, "flat")
	_tint_local(Transform3D(Basis.IDENTITY, Vector3(17.0, 0.0, -11.0)), Color(0.14, 0.16, 0.18), Vector3(0, 2.6, 0), Vector3(0.06, 0.7, 0.06), "satin")
	_tint_local(Transform3D(Basis.IDENTITY, Vector3(17.0, 0.0, -11.0)), Color(0.60, 0.64, 0.66), Vector3(0, 2.22, 0), Vector3(0.8, 0.16, 0.8), "satin")
	_box("emit", Vector3(17.0, 2.1, -11.0), Vector3(0.62, 0.04, 0.62))
	# Bandeja do centro (y=0,9 m).
	_counter(Vector3(20.0, 0.0, -14.8), 1.2, 0.6, 0.9, 0.0, Color(0.32, 0.36, 0.38), Color(0.54, 0.58, 0.60))
	_wall_sign("CENTRO CIRÚRGICO", Vector3(15.0, 2.6, -15.88), 180.0, 2.6, Color(0.86, 0.90, 0.90), 42, 0.0036)
	_wall_sign("CENTRO CIRÚRGICO", Vector3(10.0, 2.5, -8.12), 0.0, 1.8, Color(0.84, 0.86, 0.84), 36, 0.0032)
	_locker_hideout(Vector3(23.5, 0.0, -13.0), -PI * 0.5, Color(0.30, 0.38, 0.44))


func _build_corredor_hosp() -> void:
	_zone = "corredor"
	# Quadro de energia na parede norte do corredor (x=-5, z=-8).
	_tbox(Color(0.34, 0.36, 0.38), Vector3(-5.0, 1.55, -7.82), Vector3(0.78, 0.95, 0.14), 0.0, "satin")
	_tbox(Color(0.44, 0.46, 0.48), Vector3(-5.0, 1.55, -7.74), Vector3(0.68, 0.84, 0.04), 0.0, "satin")
	_box("emit_amber", Vector3(-5.0, 1.88, -7.70), Vector3(0.12, 0.06, 0.03))
	for i in 3:
		_tbox(Color(0.14, 0.15, 0.16), Vector3(-5.18 + i * 0.18, 1.3, -7.70), Vector3(0.1, 0.2, 0.03), 0.0, "satin")
	_wall_sign("QUADRO DE ENERGIA", Vector3(-5.0, 2.3, -7.88), 0.0, 1.5, Color(0.92, 0.78, 0.34), 36, 0.0032)
	_wall_sign("ENFERMARIA", Vector3(-17.0, 2.5, -7.88), 0.0, 1.4, Color(0.84, 0.86, 0.84), 36, 0.0032)
	_wall_sign("UTI", Vector3(-2.0, 2.5, -7.88), 0.0, 0.9, Color(0.84, 0.86, 0.84), 36, 0.0032)
	_wall_sign("CENTRO CIRÚRGICO", Vector3(10.0, 2.5, -7.88), 0.0, 1.9, Color(0.84, 0.86, 0.84), 36, 0.0032)
	_wall_sign("RECEPÇÃO", Vector3(-20.0, 2.56, -4.12), 180.0, 1.4, Color(0.84, 0.86, 0.84), 36, 0.0032)
	_wall_sign("CORREDOR SUL", Vector3(-7.0, 2.6, -4.12), 180.0, 1.3, Color(0.84, 0.86, 0.84), 36, 0.0032)
	_wall_sign("AMBULATÓRIO", Vector3(1.0, 2.5, -4.12), 180.0, 1.4, Color(0.84, 0.86, 0.84), 36, 0.0032)
	_wall_sign("VESTIÁRIO", Vector3(11.5, 2.5, -4.12), 180.0, 1.2, Color(0.84, 0.86, 0.84), 34, 0.0032)
	_wall_sign("COPA", Vector3(20.5, 2.5, -4.12), 180.0, 1.0, Color(0.84, 0.86, 0.84), 34, 0.0032)
	_clock(Vector3(-12.0, 2.9, -7.88), 0.0)
	_notice_board(Vector3(14.5, 1.65, -7.87), 0.0, 1.4, 0.9)
	_extinguisher(Vector3(18.0, 1.05, -7.82), 0.0)
	# Carrinho de parada (y=0,9 m), banco (y=0,45 m) e carrinho do corredor (y=0,9 m).
	_counter(Vector3(6.0, 0.0, -7.2), 1.0, 0.5, 0.9, 0.0, Color(0.44, 0.26, 0.22), Color(0.60, 0.30, 0.24))
	_tbox(Color(0.80, 0.82, 0.82), Vector3(6.0, 1.16, -7.2), Vector3(0.34, 0.42, 0.2), 0.0, "flat")
	_waiting_bench(Vector3(18.0, 0.0, -7.1), 0.0, 1.8)
	_counter(Vector3(0.0, 0.0, -7.2), 0.9, 0.5, 0.9, 0.0, Color(0.34, 0.36, 0.36), Color(0.56, 0.60, 0.60))


func _build_recepcao() -> void:
	_zone = "recepcao"
	# Balcão da recepção (tampo em y=0,95 m).
	_counter(Vector3(-14.0, 0.0, 1.0), 3.0, 0.8, 0.95, 0.0, Color(0.34, 0.32, 0.28), Color(0.48, 0.45, 0.38))
	_tbox(Color(0.14, 0.16, 0.18), Vector3(-14.0, 1.55, 1.45), Vector3(2.2, 0.9, 0.06), 0.0, "satin")
	_wall_sign("RECEPÇÃO", Vector3(-14.0, 1.72, 1.48), 0.0, 1.4, Color(0.90, 0.86, 0.72), 44, 0.0034, Color(0.09, 0.11, 0.12))
	# Cadeiras de espera (assento em y=0,45 m) e carrinho de medicação (y=0,8 m).
	_waiting_bench(Vector3(-21.0, 0.0, -1.0), PI * 0.5, 2.0)
	_waiting_bench(Vector3(-21.0, 0.0, 1.5), PI * 0.5, 2.0)
	_counter(Vector3(-11.5, 0.0, 4.5), 0.9, 0.55, 0.8, 0.0, Color(0.36, 0.36, 0.34), Color(0.56, 0.58, 0.58))
	_wall_shelf(Vector3(-24.58, 0.0, 5.0), PI * 0.5, 1.6, 0.55, 1.2, [0.4, 0.8, 1.02], Color(0.38, 0.36, 0.32))
	# Vitrine de acesso na parede oeste, junto à leitora de cartão.
	_tbox(Color(0.20, 0.22, 0.24), Vector3(-24.8, 1.5, 2.0), Vector3(0.1, 0.3, 0.5), 0.0, "satin")
	_box("emit_green", Vector3(-24.74, 1.56, 2.0), Vector3(0.02, 0.1, 0.3))
	_wall_sign("SAÍDA A", Vector3(-24.82, 2.42, 2.0), -90.0, 0.82, Color(0.94, 0.98, 0.94), 40, 0.0040, Color(0.07, 0.09, 0.10), "emit_green")
	_wall_sign("RECEPÇÃO", Vector3(-17.0, 2.7, 7.88), 180.0, 1.6, Color(0.86, 0.86, 0.80), 40, 0.0034)
	_clock(Vector3(-12.0, 2.7, -3.88), 180.0)
	_extinguisher(Vector3(-9.6, 1.05, -3.82), 0.0)
	_locker_hideout(Vector3(-10.0, 0.0, 6.0), PI * 0.5, Color(0.32, 0.36, 0.40))
	# Armário do vigia (cabinet) entreaberto com placa.
	_locker_bank(Vector3(-14.5, 0.0, 6.5), 0.0)
	_tbox(Color(0.44, 0.46, 0.48), Vector3(-14.5, 0.98, 6.25), Vector3(1.02, 1.74, 0.06), 0.0, "satin")
	_tbox(Color(0.12, 0.14, 0.16), Vector3(-14.5, 1.1, 6.21), Vector3(0.5, 0.42, 0.03), 0.0, "flat")
	_wall_sign("ARMÁRIO DO VIGIA", Vector3(-14.5, 2.3, 6.92), 0.0, 1.5, Color(0.92, 0.80, 0.42), 36, 0.0032)


func _build_banheiros_hosp() -> void:
	_zone = "banheiros"
	# Pia (tampo em y=0,9 m) e prateleira (y=1,2 m).
	_counter(Vector3(-24.3, 0.0, 12.0), 0.6, 2.0, 0.9, 0.0, Color(0.34, 0.38, 0.40), Color(0.62, 0.66, 0.68))
	for pz in [11.4, 12.6]:
		_tint_local(Transform3D(Basis.IDENTITY, Vector3(-24.3, 0.0, pz)), Color(0.80, 0.82, 0.82), Vector3(0, 0.92, 0), Vector3(0.4, 0.06, 0.5), "satin")
	_wall_shelf(Vector3(-19.5, 0.0, 15.4), 180.0, 1.6, 0.5, 1.2, [0.4, 0.8, 1.02], Color(0.38, 0.40, 0.40))
	for cz in [10.4, 13.6]:
		_tint_local(Transform3D(Basis.IDENTITY, Vector3(-17.2, 0.0, cz)), Color(0.30, 0.33, 0.35), Vector3(0, 0.9, 0), Vector3(0.1, 1.8, 1.0), "satin")
	_wall_sign("BANHEIROS", Vector3(-20.88, 2.5, 12.0), 90.0, 1.3, Color(0.84, 0.86, 0.84), 36, 0.0032)


func _build_farmacia() -> void:
	_zone = "farmacia"
	# Balcão (y=0,95 m) e prateleiras (y=1,2 m).
	_counter(Vector3(-15.0, 0.0, 12.5), 2.2, 0.8, 0.95, 0.0, Color(0.34, 0.36, 0.34), Color(0.48, 0.52, 0.48))
	_wall_shelf(Vector3(-16.55, 0.0, 14.8), -PI * 0.5, 1.6, 0.55, 1.2, [0.4, 0.8, 1.02], Color(0.38, 0.42, 0.38))
	_wall_shelf(Vector3(-10.0, 0.0, 9.3), 0.0, 1.8, 0.55, 1.2, [0.4, 0.8, 1.02], Color(0.38, 0.42, 0.38))
	for bx in [-15.4, -14.6]:
		_tbox(Color(0.52, 0.58, 0.54), Vector3(bx, 1.08, 12.5), Vector3(0.3, 0.22, 0.3), 0.0, "flat")
	_wall_sign("FARMÁCIA", Vector3(-13.0, 2.6, 15.88), 180.0, 1.6, Color(0.86, 0.92, 0.86), 42, 0.0036)
	_wall_sign("SAÍDA C", Vector3(-13.0, 2.42, 15.82), 180.0, 0.82, Color(0.94, 0.98, 0.94), 40, 0.0040, Color(0.07, 0.09, 0.10), "emit_green")
	_wall_sign("FARMÁCIA", Vector3(-8.88, 2.5, 12.0), 90.0, 1.2, Color(0.84, 0.86, 0.84), 36, 0.0032)


func _build_corredor_sul_hosp() -> void:
	_zone = "corredor_sul"
	_wall_sign("AMBULATÓRIO", Vector3(-4.88, 2.5, 2.0), 90.0, 1.4, Color(0.84, 0.86, 0.84), 36, 0.0032)
	_wall_sign("EXPURGO", Vector3(-4.88, 2.5, 12.0), 90.0, 1.1, Color(0.84, 0.86, 0.84), 36, 0.0032)
	_extinguisher(Vector3(-8.82, 1.05, 8.0), 90.0)
	_tbox(Color(0.36, 0.38, 0.38), Vector3(-5.5, 0.95, 6.0), Vector3(0.55, 0.9, 1.4), 0.0, "flat")


func _build_ambulatorio() -> void:
	_zone = "ambulatorio"
	# Mesa do consultório (y=0,78 m), mesa de exame (y=0,8 m), prateleira (y=1,2 m) e banco (y=0,45 m).
	_counter(Vector3(4.0, 0.0, 0.0), 1.6, 0.8, 0.78, 0.0, Color(0.35, 0.33, 0.29), Color(0.47, 0.44, 0.37))
	_office_chair(Transform3D(Basis(Vector3.UP, 0.0), Vector3(4.0, 0.0, 0.9)))
	_office_chair(Transform3D(Basis(Vector3.UP, PI), Vector3(4.0, 0.0, -0.9)))
	_counter(Vector3(-2.0, 0.0, 5.0), 1.9, 0.85, 0.8, 0.0, Color(0.36, 0.38, 0.38), Color(0.56, 0.60, 0.60))
	_tbox(Color(0.66, 0.70, 0.70), Vector3(-2.0, 0.9, 4.8), Vector3(0.5, 0.12, 0.5), 0.0, "flat")
	_wall_shelf(Vector3(6.35, 0.0, 2.0), -PI * 0.5, 1.6, 0.55, 1.2, [0.4, 0.8, 1.02], Color(0.38, 0.40, 0.38))
	_waiting_bench(Vector3(-3.0, 0.0, -2.0), PI * 0.5, 1.8)
	_wall_sign("AMBULATÓRIO", Vector3(1.0, 2.6, 7.88), 180.0, 1.8, Color(0.86, 0.88, 0.86), 40, 0.0036)
	_wall_sign("AMBULATÓRIO", Vector3(1.0, 2.5, -4.12), 180.0, 1.4, Color(0.84, 0.86, 0.84), 36, 0.0032)
	_locker_hideout(Vector3(5.6, 0.0, 6.0), PI, Color(0.34, 0.38, 0.40))


func _build_expurgo() -> void:
	_zone = "expurgo"
	# Bancada (y=0,9 m), prateleira (y=1,2 m), carrinhos de resíduo e maca.
	_counter(Vector3(0.0, 0.0, 9.4), 2.4, 0.7, 0.9, 0.0, Color(0.30, 0.34, 0.32), Color(0.50, 0.54, 0.50))
	for gx in [-0.7, 0.0, 0.7]:
		_tbox(Color(0.46, 0.36, 0.24), Vector3(gx, 1.02, 9.4), Vector3(0.46, 0.34, 0.46), 0.0, "flat")
	_wall_shelf(Vector3(5.8, 0.0, 15.4), 180.0, 1.8, 0.55, 1.2, [0.4, 0.8, 1.02], Color(0.34, 0.38, 0.34))
	for bx in [-2.6, -0.6]:
		_tbox(Color(0.32, 0.36, 0.34), Vector3(bx, 0.55, 13.6), Vector3(0.9, 1.0, 0.9), 0.0, "flat")
		_tbox(Color(0.42, 0.46, 0.44), Vector3(bx, 1.08, 13.6), Vector3(0.96, 0.06, 0.96), 0.0, "satin")
	_wall_sign("EXPURGO", Vector3(1.0, 2.6, 15.88), 180.0, 1.4, Color(0.88, 0.88, 0.80), 42, 0.0036)
	_wall_sign("SAÍDA D", Vector3(1.0, 2.42, 15.82), 180.0, 0.82, Color(0.94, 0.98, 0.94), 40, 0.0040, Color(0.07, 0.09, 0.10), "emit_green")
	_stretcher_hideout(Vector3(3.5, 0.0, 13.0), 0.0)


func _build_vestiario_hosp() -> void:
	_zone = "vestiario"
	# Banho (y=0,45 m), prateleira (y=1,2 m), banco (y=0,45 m).
	_waiting_bench(Vector3(9.0, 0.0, 4.9), 0.0, 1.8)
	_wall_shelf(Vector3(8.0, 0.0, 0.6), 0.0, 1.8, 0.55, 1.2, [0.4, 0.8, 1.02], Color(0.34, 0.38, 0.36))
	_waiting_bench(Vector3(14.0, 0.0, 0.0), PI * 0.5, 1.8)
	for lx in [8.2, 9.0, 9.8]:
		_tbox(Color(0.26, 0.34, 0.38), Vector3(lx, 1.0, 1.4), Vector3(0.66, 1.8, 0.5), 0.0, "satin")
		_tbox(Color(0.14, 0.16, 0.18), Vector3(lx, 1.05, 1.66), Vector3(0.5, 1.6, 0.03), 0.0, "satin")
	_wall_sign("VESTIÁRIO", Vector3(11.5, 2.6, 5.88), 180.0, 1.4, Color(0.84, 0.86, 0.84), 38, 0.0034)
	_locker_hideout(Vector3(14.5, 0.0, 4.6), PI, Color(0.30, 0.36, 0.40))


func _build_copa_hosp() -> void:
	_zone = "copa"
	# Mesa (y=0,78 m) e bancada (y=0,9 m).
	_counter(Vector3(19.0, 0.0, 2.0), 1.8, 0.9, 0.78, 0.0, Color(0.36, 0.34, 0.30), Color(0.48, 0.45, 0.38))
	_office_chair(Transform3D(Basis(Vector3.UP, 0.0), Vector3(18.4, 0.0, 1.1)))
	_office_chair(Transform3D(Basis(Vector3.UP, PI), Vector3(19.6, 0.0, 2.9)))
	_counter(Vector3(24.2, 0.0, 0.0), 0.7, 2.2, 0.9, 0.0, Color(0.34, 0.36, 0.34), Color(0.56, 0.58, 0.56))
	for gz in [-0.6, 0.6]:
		_tbox(Color(0.20, 0.22, 0.24), Vector3(24.2, 1.02, gz), Vector3(0.44, 0.26, 0.44), 0.0, "satin")
	_wall_sign("COPA", Vector3(20.5, 2.5, 5.88), 180.0, 1.0, Color(0.84, 0.86, 0.84), 36, 0.0032)
	_locker_hideout(Vector3(23.6, 0.0, 4.4), PI, Color(0.32, 0.34, 0.34))


func _build_estacionamento_hosp() -> void:
	_zone = "estacionamento"
	# Caixote (y=0,8 m), maca (y=0,6 m) e prateleira (y=1,2 m).
	_crate(Vector3(21.5, 0.0, 14.6), Vector3(1.1, 0.8, 1.1), 0.12)
	_tbox(Color(0.46, 0.48, 0.50), Vector3(11.0, 0.38, 13.0), Vector3(1.9, 0.1, 0.8), 0.0, "flat")
	_tbox(Color(0.60, 0.64, 0.66), Vector3(11.0, 0.55, 13.0), Vector3(1.86, 0.06, 0.76), 0.0, "flat")
	for sx in [-0.8, 0.8]:
		for sz in [-0.32, 0.32]:
			_tint_local(Transform3D(Basis.IDENTITY, Vector3(11.0, 0.0, 13.0)), Color(0.30, 0.32, 0.34), Vector3(sx, 0.16, sz), Vector3(0.05, 0.32, 0.05), "satin")
	_wall_shelf(Vector3(15.0, 0.0, 15.35), 180.0, 1.8, 0.55, 1.2, [0.4, 0.8, 1.02], Color(0.34, 0.36, 0.36))
	# Ambulância parada (visual) no canto leste do estacionamento.
	var amb := Transform3D(Basis(Vector3.UP, 0.0), Vector3(19.5, 0.0, 11.0))
	_tint_local(amb, Color(0.66, 0.68, 0.68), Vector3(0, 1.0, 0), Vector3(2.0, 1.4, 3.6), "satin")
	_tint_local(amb, Color(0.70, 0.72, 0.72), Vector3(0, 1.85, 0.7), Vector3(1.9, 0.9, 1.8), "satin")
	_tint_local(amb, Color(0.14, 0.16, 0.18), Vector3(0, 1.9, 1.62), Vector3(1.7, 0.6, 0.04), "flat")
	_tint_local(amb, Color(0.62, 0.18, 0.16), Vector3(0, 1.2, -1.83), Vector3(1.9, 0.16, 0.04), "flat")
	_tint_local(amb, Color(0.80, 0.24, 0.20), Vector3(0, 2.36, 0.9), Vector3(1.2, 0.12, 0.4), "satin")
	for sx in [-0.92, 0.92]:
		for sz in [-1.2, 1.2]:
			_push("cyl_lo", "flat", amb * Transform3D(Basis.from_euler(Vector3(0, 0, PI * 0.5)) * Basis.from_scale(Vector3(0.36, 0.13, 0.36)), Vector3(sx, 0.36, sz)), Color(0.07, 0.07, 0.08))
	_wall_sign("ESTACIONAMENTO", Vector3(16.0, 2.6, 6.12), 0.0, 2.0, Color(0.88, 0.90, 0.88), 40, 0.0034)
	_wall_sign("SAÍDA B", Vector3(16.0, 2.42, 15.82), 180.0, 0.82, Color(0.94, 0.98, 0.94), 40, 0.0040, Color(0.07, 0.09, 0.10), "emit_green")
	_crate_hideout(Vector3(23.0, 0.0, 13.5))


func _build_hospital_signs() -> void:
	_zone = "placas"
	_wall_sign("HOSPITAL SÃO CAMILO", Vector3(0.0, 2.95, -15.88), 180.0, 3.4, Color(0.92, 0.90, 0.80), 44, 0.0038)
	_wall_sign("SAÍDA  ·  EMERGÊNCIA", Vector3(0.0, 2.6, -4.12), 180.0, 1.6, Color(0.86, 0.84, 0.78), 36, 0.0032)


# ---------------------------------------------------------------------------
# Luzes
# ---------------------------------------------------------------------------

func _build_hospital_lights() -> void:
	var holder := Node3D.new()
	holder.name = "Lights"
	_root.add_child(holder)
	var cool := Color(0.84, 0.92, 1.0)
	var warm := Color(1.0, 0.88, 0.70)
	var green := Color(0.80, 0.96, 0.88)
	var cx := -22.0
	var ci := 1
	while cx <= 22.0:
		_omni(holder, "Luz_Corredor_%d" % ci, Vector3(cx, 3.1, -6.0), green, 1.0, 8.5)
		cx += 5.0
		ci += 1
	for gz in [-13.0, -10.0]:
		for gx in [-21.0, -13.0, -5.0, 3.0, 11.0, 19.0]:
			_omni(holder, "Luz_AlaN_%d_%d" % [int(gx + 30.0), int(gz + 20.0)], Vector3(gx, 3.1, gz), cool, 1.05, 9.5)
	for gz in [1.0, 5.0]:
		for gx in [-21.0, -13.0, 3.0, 11.0, 19.0]:
			_omni(holder, "Luz_AlaS_%d_%d" % [int(gx + 30.0), int(gz + 10.0)], Vector3(gx, 3.1, gz), warm, 1.05, 9.0)
	for gz in [10.0, 13.5]:
		for gx in [-21.0, -13.0, 1.0, 11.0, 19.0]:
			_omni(holder, "Luz_Sul_%d_%d" % [int(gx + 30.0), int(gz + 20.0)], Vector3(gx, 3.1, gz), warm, 1.0, 8.5)
	# Emergências nas quatro saídas
	_omni(holder, "Emergencia_A", Vector3(-24.2, 2.5, 2.0), Color(0.45, 0.92, 0.62), 0.42, 4.2)
	_omni(holder, "Emergencia_B", Vector3(16.0, 2.5, 15.2), Color(0.45, 0.92, 0.62), 0.42, 4.2)
	_omni(holder, "Emergencia_C", Vector3(-13.0, 2.5, 15.2), Color(0.45, 0.92, 0.62), 0.40, 4.0)
	_omni(holder, "Emergencia_D", Vector3(1.0, 2.5, 15.2), Color(0.45, 0.92, 0.62), 0.40, 4.0)
