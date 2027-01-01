extends "res://scripts/world/escola_builder.gd"
## Construtor da cena do "Mercado Municipal" (v0.8.0), reaproveitando a
## maquinaria de materiais, lotes e portas do EscolaBuilder. O mercado tem
## 52 x 34 m: ala norte (câmara fria, açougue, estoque, doca de carga),
## corredor central, salão de vendas com gôndolas, banheiros, vestiário,
## escritório do vigia, adega, copa e estacionamento ao sul.

const MapMercado = preload("res://scripts/core/maps/map_mercado.gd")

const MKT_MAP_ID := "mercado"
const MKT_SCENE_PATH := "res://scenes/mercado.tscn"
const MKT_CEIL := 3.4
const MKT_DOOR_H := 2.2
const MKT_GATE_H := 2.8
const MKT_INNER_T := 0.2
const MKT_OUTER_T := 0.3

const ROUTE_LOOK := {
	"portao_doca": {"kind": 1, "paint": Color(0.24, 0.32, 0.38)},
	"portao_funcionarios": {"kind": 0, "paint": Color(0.30, 0.36, 0.34)},
	"saida_camara": {"kind": 3, "paint": Color(0.32, 0.40, 0.46)},
	"portao_estacionamento": {"kind": 3, "paint": Color(0.46, 0.32, 0.22)},
}

static func build_scene() -> Node3D:
	var b = new()
	return b._build_mercado()


func _build_mercado() -> Node3D:
	_root = Node3D.new()
	_root.name = "Mercado"
	_root.set_meta("map_id", MKT_MAP_ID)
	_init_meshes()
	_init_materials()
	_init_mercado_materials()
	_build_environment()
	_build_mercado_architecture()
	_build_mercado_doors()
	_build_salao()
	_build_camara()
	_build_acougue()
	_build_estoque()
	_build_doca()
	_build_corredor()
	_build_banheiros()
	_build_vestiario()
	_build_escritorio()
	_build_adega()
	_build_copa()
	_build_estacionamento()
	_build_mercado_signs()
	_build_mercado_lights()
	_commit()
	return _root


func _init_mercado_materials() -> void:
	# Paredes do mercado: azulejo claro com rodapé escuro (paleta sóbria).
	_mats["wall"] = _wall_mat(
		Color(0.66, 0.63, 0.56), Color(0.34, 0.32, 0.28), Color(0.17, 0.16, 0.14),
		Color(0.09, 0.09, 0.09), 1.15, 0.52)
	_mats["wall_camara"] = _wall_mat(
		Color(0.68, 0.75, 0.78), Color(0.40, 0.52, 0.58), Color(0.22, 0.29, 0.33),
		Color(0.09, 0.10, 0.11), 1.05, 0.55)
	_mats["wall_acougue"] = _wall_mat(
		Color(0.72, 0.72, 0.69), Color(0.50, 0.52, 0.52), Color(0.24, 0.26, 0.26),
		Color(0.09, 0.09, 0.09), 1.30, 0.55)
	_mats["wall_doca"] = _wall_mat(
		Color(0.56, 0.56, 0.54), Color(0.37, 0.37, 0.35), Color(0.20, 0.20, 0.19),
		Color(0.08, 0.08, 0.08), 1.25, 0.62)
	_mats["wall_estac"] = _wall_mat(
		Color(0.48, 0.49, 0.48), Color(0.30, 0.31, 0.31), Color(0.16, 0.17, 0.17),
		Color(0.07, 0.07, 0.07), 1.40, 0.66)

	_mats["floor_salao"] = _floor_mat(Color(0.36, 0.35, 0.32), Color(0.44, 0.42, 0.37), 0.9, 1.0, 0.50, 0.48, 0.12, 0.46, -16.0, 8.0, -5.0, 11.0)
	_mats["floor_camara"] = _floor_mat(Color(0.29, 0.34, 0.37), Color(0.36, 0.42, 0.45), 0.7, 0.0, 0.45, 0.50, 0.10, 0.56, -26.0, -16.0, -17.0, -9.0)
	_mats["floor_acougue"] = _floor_mat(Color(0.33, 0.34, 0.35), Color(0.40, 0.41, 0.42), 0.45, 1.0, 0.55, 0.50, 0.08, 0.55, -16.0, -4.0, -17.0, -9.0)
	_mats["floor_estoque"] = _floor_mat(Color(0.31, 0.30, 0.27), Color(0.37, 0.36, 0.32), 1.6, 0.0, 0.30, 0.58, 0.24, 0.36, -4.0, 8.0, -17.0, -9.0)
	_mats["floor_doca"] = _floor_mat(Color(0.30, 0.31, 0.32), Color(0.35, 0.36, 0.36), 2.2, 0.0, 0.28, 0.62, 0.22, 0.38, 8.0, 26.0, -17.0, -9.0)
	_mats["floor_corredor"] = _floor_mat(Color(0.29, 0.32, 0.31), Color(0.46, 0.46, 0.41), 0.45, 1.0, 0.55, 0.46, 0.08, 0.44, -26.0, 26.0, -9.0, -5.0)
	_mats["floor_banheiro"] = _floor_mat(Color(0.33, 0.37, 0.39), Color(0.41, 0.45, 0.47), 0.40, 1.0, 0.60, 0.46, 0.06, 0.52, -26.0, -16.0, -5.0, 1.0)
	_mats["floor_vestiario"] = _floor_mat(Color(0.32, 0.34, 0.33), Color(0.39, 0.41, 0.39), 0.60, 0.0, 0.45, 0.50, 0.12, 0.42, -26.0, -16.0, 1.0, 11.0)
	_mats["floor_escritorio"] = _floor_mat(Color(0.37, 0.36, 0.32), Color(0.52, 0.50, 0.43), 0.45, 1.0, 0.55, 0.36, 0.08, 0.44, 8.0, 18.0, -5.0, 3.0)
	_mats["floor_adega"] = _floor_mat(Color(0.33, 0.32, 0.30), Color(0.40, 0.39, 0.35), 1.1, 0.0, 0.40, 0.52, 0.16, 0.40, 8.0, 18.0, 3.0, 11.0)
	_mats["floor_copa"] = _floor_mat(Color(0.36, 0.35, 0.32), Color(0.44, 0.42, 0.37), 0.40, 1.0, 0.55, 0.42, 0.08, 0.44, 18.0, 26.0, -5.0, 11.0)
	_mats["floor_estacionamento"] = _floor_mat(Color(0.26, 0.27, 0.27), Color(0.31, 0.32, 0.31), 3.0, 0.0, 0.18, 0.66, 0.26, 0.34, -26.0, 26.0, 11.0, 17.0)


# ---------------------------------------------------------------------------
# Arquitetura
# ---------------------------------------------------------------------------

func _build_mercado_architecture() -> void:
	# ---------------- Pisos por cômodo ----------------
	_zone = "camara"
	_box("floor_camara", Vector3(-21.0, -0.04, -13.0), Vector3(10.0, 0.08, 8.0))
	_vwall_x(-17.0, -26.15, -16.0, [], 0.0, MKT_CEIL, MKT_GATE_H, "wall_camara", MKT_OUTER_T)
	_vwall_z(-26.0, -17.15, -9.0, [[-14.3, -11.7]], 0.0, MKT_CEIL, MKT_GATE_H, "wall_camara", MKT_OUTER_T)

	_zone = "acougue"
	_box("floor_acougue", Vector3(-10.0, -0.04, -13.0), Vector3(12.0, 0.08, 8.0))
	_vwall_x(-17.0, -16.0, -4.0, [], 0.0, MKT_CEIL, MKT_GATE_H, "wall_acougue", MKT_OUTER_T)
	_vwall_z(-16.0, -17.0, -9.0, [], 0.0, MKT_CEIL, MKT_DOOR_H, "wall_acougue", MKT_INNER_T)

	_zone = "estoque"
	_box("floor_estoque", Vector3(2.0, -0.04, -13.0), Vector3(12.0, 0.08, 8.0))
	_vwall_x(-17.0, -4.0, 8.0, [], 0.0, MKT_CEIL, MKT_GATE_H, "wall", MKT_OUTER_T)
	_vwall_z(-4.0, -17.0, -9.0, [], 0.0, MKT_CEIL, MKT_DOOR_H, "wall", MKT_INNER_T)

	_zone = "doca"
	_box("floor_doca", Vector3(17.0, -0.04, -13.0), Vector3(18.0, 0.08, 8.0))
	_vwall_x(-17.0, 8.0, 26.15, [], 0.0, MKT_CEIL, MKT_GATE_H, "wall_doca", MKT_OUTER_T)
	_vwall_z(26.0, -17.15, -9.0, [[-14.4, -11.6]], 0.0, MKT_CEIL, MKT_GATE_H, "wall_doca", MKT_OUTER_T)
	_vwall_z(8.0, -17.0, -9.0, [], 0.0, MKT_CEIL, MKT_DOOR_H, "wall_doca", MKT_INNER_T)

	# Ala norte | corredor central (portas da câmara, açougue, estoque e doca).
	_zone = "corredor"
	_box("floor_corredor", Vector3(0.0, -0.04, -7.0), Vector3(52.0, 0.08, 4.0))
	_vwall_x(-9.0, -26.0, -16.0, [[-21.7, -20.3]], 0.0, MKT_CEIL, MKT_DOOR_H, "wall", MKT_INNER_T)
	_vwall_x(-9.0, -16.0, -4.0, [[-10.8, -9.2]], 0.0, MKT_CEIL, MKT_DOOR_H, "wall", MKT_INNER_T)
	_vwall_x(-9.0, -4.0, 8.0, [[1.3, 2.7]], 0.0, MKT_CEIL, MKT_DOOR_H, "wall", MKT_INNER_T)
	_vwall_x(-9.0, 8.0, 26.0, [[15.8, 18.2]], 0.0, MKT_CEIL, MKT_DOOR_H, "wall_doca", MKT_INNER_T)
	# Corredor | ala sul (arco do salão, banheiros, escritório e copa).
	_vwall_x(-5.0, -26.0, 26.0, [[-24.05, -22.95], [-19.05, -17.95], [-6.0, -2.0, 2.6], [12.4, 13.6], [21.4, 22.6]], 0.0, MKT_CEIL, MKT_DOOR_H, "wall", MKT_INNER_T)
	_vwall_z(-26.0, -9.0, 11.0, [], 0.0, MKT_CEIL, MKT_DOOR_H, "wall", MKT_OUTER_T)
	_vwall_z(26.0, -5.0, 11.0, [], 0.0, MKT_CEIL, MKT_DOOR_H, "wall_doca", MKT_OUTER_T)

	_zone = "banheiro_m"
	_box("floor_banheiro", Vector3(-23.5, -0.04, -2.0), Vector3(5.0, 0.08, 6.0))
	_ceil(-26.0, -21.0, -5.0, 1.0, MKT_CEIL)

	_zone = "banheiro_f"
	_box("floor_banheiro", Vector3(-18.5, -0.04, -2.0), Vector3(5.0, 0.08, 6.0))
	_ceil(-21.0, -16.0, -5.0, 1.0, MKT_CEIL)
	_vwall_z(-21.0, -5.0, 1.0, [], 0.0, MKT_CEIL, MKT_DOOR_H, "wall", MKT_INNER_T)
	_vwall_x(1.0, -26.0, -16.0, [], 0.0, MKT_CEIL, MKT_DOOR_H, "wall", MKT_INNER_T)

	_zone = "vestiario"
	_box("floor_vestiario", Vector3(-21.0, -0.04, 6.0), Vector3(10.0, 0.08, 10.0))
	_ceil(-26.0, -16.0, 1.0, 11.0, MKT_CEIL)
	_vwall_z(-16.0, -5.0, 11.0, [[5.35, 6.65]], 0.0, MKT_CEIL, MKT_DOOR_H, "wall", MKT_INNER_T)

	_zone = "salao"
	_box("floor_salao", Vector3(-4.0, -0.04, 3.0), Vector3(24.0, 0.08, 16.0))
	_ceil(-16.0, 8.0, -5.0, 11.0, MKT_CEIL)

	_zone = "escritorio"
	_box("floor_escritorio", Vector3(13.0, -0.04, -1.0), Vector3(10.0, 0.08, 8.0))
	_ceil(8.0, 18.0, -5.0, 3.0, MKT_CEIL)
	_vwall_z(8.0, -5.0, 3.0, [[-1.65, -0.35]], 0.0, MKT_CEIL, MKT_DOOR_H, "wall", MKT_INNER_T)
	_vwall_x(3.0, 8.0, 18.0, [], 0.0, MKT_CEIL, MKT_DOOR_H, "wall", MKT_INNER_T)

	_zone = "adega"
	_box("floor_adega", Vector3(13.0, -0.04, 7.0), Vector3(10.0, 0.08, 8.0))
	_ceil(8.0, 18.0, 3.0, 11.0, MKT_CEIL)
	_vwall_z(8.0, 3.0, 11.0, [[6.35, 7.65]], 0.0, MKT_CEIL, MKT_DOOR_H, "wall", MKT_INNER_T)

	_zone = "copa"
	_box("floor_copa", Vector3(22.0, -0.04, 3.0), Vector3(8.0, 0.08, 16.0))
	_ceil(18.0, 26.0, -5.0, 11.0, MKT_CEIL)
	_vwall_z(18.0, -5.0, 11.0, [], 0.0, MKT_CEIL, MKT_DOOR_H, "wall", MKT_INNER_T)

	_zone = "estacionamento"
	_box("floor_estacionamento", Vector3(0.0, -0.04, 14.0), Vector3(52.0, 0.08, 6.0))
	_ceil(-26.0, 26.0, 11.0, 17.0, MKT_CEIL)
	_vwall_x(11.0, -26.0, 26.0, [[-21.7, -20.3], [-7.0, -5.0], [12.3, 13.7], [21.4, 22.6]], 0.0, MKT_CEIL, MKT_DOOR_H, "wall_estac", MKT_INNER_T)
	_vwall_x(17.0, -26.15, 26.15, [[-13.4, -10.6]], 0.0, MKT_CEIL, MKT_GATE_H, "wall_estac", MKT_OUTER_T)
	_vwall_z(-26.0, 11.0, 17.15, [], 0.0, MKT_CEIL, MKT_DOOR_H, "wall_estac", MKT_OUTER_T)
	_vwall_z(26.0, 11.0, 17.15, [], 0.0, MKT_CEIL, MKT_DOOR_H, "wall_estac", MKT_OUTER_T)

	# ---------------- Forro e grade de perfis ----------------
	_zone = "forro"
	_ceil(-26.0, 26.0, -17.0, 17.0, MKT_CEIL, 0.12, "ceiling")
	# Perfis do forro no corredor e no salão (a cada 1,2 m).
	var x := -26.0 + 1.2
	while x < 26.0:
		_tbox(Color(0.38, 0.39, 0.39), Vector3(x, MKT_CEIL - 0.015, -7.0), Vector3(0.035, 0.03, 4.0), 0.0, "flat")
		_tbox(Color(0.38, 0.39, 0.39), Vector3(x, MKT_CEIL - 0.015, 3.0), Vector3(0.035, 0.03, 16.0), 0.0, "flat")
		x += 1.2
	var z := -5.0 + 1.2
	while z < 11.0:
		_tbox(Color(0.38, 0.39, 0.39), Vector3(-4.0, MKT_CEIL - 0.015, z), Vector3(24.0, 0.03, 0.035), 0.0, "flat")
		z += 1.2
	# Luminárias do corredor e do salão.
	_zone = "luzes"
	var fx := -22.0
	while fx <= 22.0:
		_fixture(fx, -7.0, true, MKT_CEIL - 0.06)
		fx += 5.5
	for fz in [-3.2, 1.0, 5.2]:
		for gx in [-12.5, -6.5, -0.5, 5.5]:
			_fixture(gx, fz, true, MKT_CEIL - 0.06)
	_fixture(13.0, -1.0, true, MKT_CEIL - 0.06)
	_fixture(13.0, 7.0, true, MKT_CEIL - 0.06)
	_fixture(22.0, 0.0, false, MKT_CEIL - 0.06)
	_fixture(22.0, 7.0, false, MKT_CEIL - 0.06)
	_fixture(-21.0, -13.0, true, MKT_CEIL - 0.06)
	_fixture(-10.0, -13.0, true, MKT_CEIL - 0.06)
	_fixture(2.0, -13.0, true, MKT_CEIL - 0.06)
	_fixture(12.5, -13.0, true, MKT_CEIL - 0.06)
	_fixture(20.5, -13.0, true, MKT_CEIL - 0.06)
	_fixture(-23.5, -2.0, false, MKT_CEIL - 0.06)
	_fixture(-18.5, -2.0, false, MKT_CEIL - 0.06)
	_fixture(-21.0, 6.0, true, MKT_CEIL - 0.06)
	_fixture(-12.0, 14.0, true, MKT_CEIL - 0.06)
	_fixture(0.0, 14.0, true, MKT_CEIL - 0.06)
	_fixture(12.0, 14.0, true, MKT_CEIL - 0.06)


# ---------------------------------------------------------------------------
# Portas dinâmicas (contrato de game_view)
# ---------------------------------------------------------------------------

func _route_door_mat_mkt(d: Dictionary) -> ShaderMaterial:
	var did := str(d["id"])
	var look: Dictionary = ROUTE_LOOK.get(did, {"kind": 0, "paint": Color(0.35, 0.38, 0.42)})
	var m := ShaderMaterial.new()
	m.shader = SHADER_ROUTE_DOOR
	m.set_shader_parameter("paint_color", look["paint"])
	m.set_shader_parameter("door_size", Vector2(float(d["w"]) - 0.06, float(d["h"]) - 0.04))
	m.set_shader_parameter("kind", int(look["kind"]))
	m.set_shader_parameter("wear", 0.55)
	m.set_shader_parameter("emission_boost", 0.12)
	return m


func _build_mercado_doors() -> void:
	_zone = "portas"
	var doors_node := Node3D.new()
	doors_node.name = "Doors"
	_root.add_child(doors_node)
	var map_data: Dictionary = MapMercado.build()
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
			leaf.material_override = _route_door_mat_mkt(d)
			var look: Dictionary = ROUTE_LOOK.get(did, {})
			if int(look.get("kind", 0)) != 2:
				var strip := MeshInstance3D.new()
				strip.name = "TypeStrip"
				var sm := BoxMesh.new()
				sm.size = Vector3(w - 0.34, 0.065, thick + 0.02)
				strip.mesh = sm
				strip.material_override = _mats["stripe"]
				strip.position = Vector3(0.0, (h - 0.04) * 0.5 - 0.2, 0.0)
				strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				leaf.add_child(strip)
			_build_mercado_route_frame(d)
		else:
			leaf.material_override = _mats["door_leaf"]
			_build_door_trim(d, leaf, w, h, thick)
			_build_interior_frame(d)
		_door_nodes[did] = {"root": droot, "hinge": hinge, "leaf": leaf, "lock": lock, "open": 0.0, "type": dtype}


func _build_mercado_route_frame(d: Dictionary) -> void:
	var prev := _zone
	_zone = "portas"
	var x: float = d["x"]
	var z: float = d["z"]
	var w: float = d["w"]
	var h: float = d["h"]
	var col := Color(0.16, 0.19, 0.22)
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
# Helpers de mobiliário do mercado
# ---------------------------------------------------------------------------

## Gôndola central do salão: 0,8 m de fundo, prateleiras até 1,5 m e mercadorias.
func _gondola(x: float, z0: float, z1: float, goods: Array) -> void:
	var zc := (z0 + z1) * 0.5
	var length := z1 - z0
	var frame := Color(0.38, 0.40, 0.42)
	var shelf := Color(0.52, 0.50, 0.46)
	_tbox(frame.darkened(0.18), Vector3(x, 0.14, zc), Vector3(0.78, 0.28, length))
	_tbox(frame, Vector3(x, 0.82, zc), Vector3(0.10, 1.36, length))
	for i in 4:
		var zz := z0 + 0.06 + (length - 0.12) * float(i) / 3.0
		_tbox(frame, Vector3(x, 0.82, zz), Vector3(0.8, 1.36, 0.07))
	for sy in [0.35, 0.75, 1.15]:
		for sx in [-1.0, 1.0]:
			_tbox(shelf, Vector3(x + sx * 0.22, sy, zc), Vector3(0.34, 0.035, length - 0.06))
	_tbox(shelf, Vector3(x, 1.5, zc), Vector3(0.84, 0.05, length))
	# Mercadorias (caixas e pacotes) nas três prateleiras úteis.
	var shelves := [0.35, 0.75, 1.15]
	var n := int((length - 0.4) / 0.46)
	for i in n:
		var gz := z0 + 0.32 + i * 0.46
		for sx in [-1.0, 1.0]:
			if (i * 2 + (0 if sx < 0.0 else 1)) % 5 == 0:
				continue
			var si := (i + (0 if sx < 0.0 else 1)) % 3
			var gc: Color = goods[(i * 3 + si) % goods.size()]
			var gh := 0.19 + 0.07 * float((i * 5 + si) % 3)
			var gw := 0.30 + 0.06 * float((i * 7) % 2)
			_tbox(gc, Vector3(x + sx * 0.22, float(shelves[si]) + 0.02 + gh * 0.5, gz), Vector3(0.26, gh, gw))


## Prateleira de parede: costas, laterais, prateleiras e tampo na altura h.
func _wall_shelf(center: Vector3, yaw: float, w: float, d: float, h: float, board_ys: Array, col: Color) -> void:
	var fr := Transform3D(Basis(Vector3.UP, yaw), center)
	_tint_local(fr, col.darkened(0.24), Vector3(0, h * 0.5, -d * 0.5 + 0.025), Vector3(w, h, 0.05), "flat")
	for sx in [-1.0, 1.0]:
		_tint_local(fr, col, Vector3(sx * (w * 0.5 - 0.025), h * 0.5, 0), Vector3(0.05, h, d), "flat")
	for by in board_ys:
		_tint_local(fr, col.lightened(0.10), Vector3(0, float(by), 0), Vector3(w - 0.06, 0.035, d - 0.02), "flat")
	_tint_local(fr, col.lightened(0.12), Vector3(0, h, 0), Vector3(w, 0.045, d), "flat")


## Caixote de madeira fechado (tampa no topo em y = size.y).
func _crate(center: Vector3, size: Vector3, yaw: float = 0.0) -> void:
	var fr := Transform3D(Basis(Vector3.UP, yaw), center)
	var wood := Color(0.42, 0.35, 0.25)
	var wood_d := Color(0.29, 0.24, 0.17)
	_tint_local(fr, wood, Vector3(0, size.y * 0.5, 0), Vector3(size.x, size.y, size.z), "flat")
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_tint_local(fr, wood_d, Vector3(sx * (size.x * 0.5 - 0.03), size.y * 0.5, sz * (size.z * 0.5 - 0.03)), Vector3(0.07, size.y + 0.02, 0.07), "satin")
	for sy in [size.y * 0.28, size.y * 0.74]:
		_tint_local(fr, wood_d, Vector3(0, sy, size.z * 0.5 + 0.004), Vector3(size.x, 0.06, 0.02), "satin")
		_tint_local(fr, wood_d, Vector3(0, sy, -size.z * 0.5 - 0.004), Vector3(size.x, 0.06, 0.02), "satin")


## Balcão: tampo na altura top_y e corpo até o chão.
func _counter(center: Vector3, w: float, d: float, top_y: float, yaw: float, col: Color, top_col: Color) -> void:
	var fr := Transform3D(Basis(Vector3.UP, yaw), center)
	_tint_local(fr, col, Vector3(0, (top_y - 0.05) * 0.5, 0), Vector3(w - 0.06, top_y - 0.05, d - 0.06), "flat")
	_tint_local(fr, top_col, Vector3(0, top_y - 0.025, 0), Vector3(w, 0.05, d), "flat")


## Esconderijo visual: armário de aço com porta entreaberta (caixa 1,1 x 1,1).
func _locker_hideout(center: Vector3, yaw: float, col: Color = Color(0.30, 0.38, 0.44)) -> void:
	var fr := Transform3D(Basis(Vector3.UP, yaw), center)
	_tint_local(fr, Color(0.16, 0.20, 0.24), Vector3(0, 0.95, -0.05), Vector3(1.1, 1.9, 0.9), "satin")
	_tint_local(fr, col.darkened(0.2), Vector3(0, 1.92, 0.02), Vector3(1.14, 0.05, 0.98), "satin")
	# porta entreaberta
	_tint_local(fr, col, Vector3(-0.48, 0.95, 0.42), Vector3(0.06, 1.82, 0.62), "satin", Vector3(0.0, -0.55, 0.0))
	_tint_local(fr, col.darkened(0.08), Vector3(0.5, 0.95, 0.42), Vector3(0.05, 1.82, 0.62), "satin")
	_tint_local(fr, col.darkened(0.10), Vector3(0.0, 1.86, 0.42), Vector3(1.06, 0.06, 0.62), "satin")
	_tint_local(fr, Color(0.04, 0.05, 0.06), Vector3(0.0, 0.95, 0.41), Vector3(0.94, 1.78, 0.02), "flat")
	for vy in [0.42, 1.5]:
		_tint_local(fr, col.darkened(0.06), Vector3(0.0, vy, 0.425), Vector3(0.7, 0.05, 0.02), "satin")


## Esconderijo visual: prateleira vazia com vão (caixa 1,1 x 1,1).
func _shelf_hideout(center: Vector3, yaw: float, col: Color = Color(0.36, 0.34, 0.30)) -> void:
	var fr := Transform3D(Basis(Vector3.UP, yaw), center)
	_tint_local(fr, col.darkened(0.2), Vector3(0, 0.95, -0.5), Vector3(1.1, 1.9, 0.08), "flat")
	for sx in [-1.0, 1.0]:
		_tint_local(fr, col, Vector3(sx * 0.5, 0.95, 0), Vector3(0.08, 1.9, 1.0), "flat")
	_tint_local(fr, col, Vector3(0, 1.86, 0), Vector3(1.1, 0.08, 1.0), "flat")
	for sy in [0.36, 0.92, 1.46]:
		_tint_local(fr, col.lightened(0.1), Vector3(0, sy, 0), Vector3(1.0, 0.04, 0.96), "flat")
	_tint_local(fr, Color(0.05, 0.05, 0.055), Vector3(0, 0.06, 0), Vector3(0.98, 0.02, 0.96), "flat")


## Esconderijo visual: balcão oco para se agachar atrás (caixa 1,1 x 1,1).
func _counter_hideout(center: Vector3, yaw: float, col: Color = Color(0.44, 0.42, 0.38)) -> void:
	var fr := Transform3D(Basis(Vector3.UP, yaw), center)
	_tint_local(fr, col, Vector3(0, 1.62, 0), Vector3(1.1, 0.07, 1.0), "flat")
	for sx in [-1.0, 1.0]:
		_tint_local(fr, col.darkened(0.12), Vector3(sx * 0.48, 0.82, 0), Vector3(0.1, 1.62, 1.0), "flat")
	_tint_local(fr, col.darkened(0.25), Vector3(0, 0.82, -0.46), Vector3(1.1, 1.6, 0.08), "flat")
	_tint_local(fr, Color(0.05, 0.05, 0.055), Vector3(0, 0.05, 0.02), Vector3(0.88, 0.02, 0.86), "flat")


## Esconderijo visual: gôndola virada de lado (caixa 1,1 x 1,1).
func _gondola_hideout(center: Vector3, yaw: float, col: Color = Color(0.36, 0.38, 0.40)) -> void:
	var fr := Transform3D(Basis(Vector3.UP, yaw), center)
	_tint_local(fr, col.darkened(0.2), Vector3(0, 0.55, 0), Vector3(1.1, 0.9, 1.0), "flat")
	_tint_local(fr, col, Vector3(0, 1.06, 0), Vector3(1.2, 0.08, 1.05), "flat", Vector3(0.0, 0.0, 0.12))
	for sy in [0.35, 0.72]:
		_tint_local(fr, col.lightened(0.12), Vector3(0.02, sy, 0.49), Vector3(0.94, 0.04, 0.03), "flat")
	_tint_local(fr, Color(0.30, 0.26, 0.22), Vector3(-0.3, 0.3, 0.5), Vector3(0.3, 0.26, 0.16), "flat")
	_tint_local(fr, Color(0.34, 0.40, 0.32), Vector3(0.22, 0.28, 0.5), Vector3(0.28, 0.22, 0.14), "flat")


# ---------------------------------------------------------------------------
# Cômodos
# ---------------------------------------------------------------------------

func _build_salao() -> void:
	_zone = "salao"
	var goods_a := [Color(0.52, 0.30, 0.24), Color(0.46, 0.40, 0.28), Color(0.34, 0.42, 0.30), Color(0.50, 0.44, 0.30), Color(0.42, 0.34, 0.38)]
	var goods_b := [Color(0.32, 0.40, 0.46), Color(0.50, 0.46, 0.36), Color(0.46, 0.34, 0.28), Color(0.36, 0.44, 0.34), Color(0.52, 0.42, 0.30)]
	# Quatro gôndolas (corredores de 4,2 m entre elas).
	_gondola(-11.0, 0.5, 7.5, goods_a)
	_gondola(-6.0, 0.5, 7.5, goods_b)
	_gondola(-1.0, 0.5, 7.5, goods_a)
	_gondola(4.0, 0.5, 7.5, goods_b)
	# Hortifrúti: bancadas de madeira com caixas de frutas encostadas na parede oeste.
	for tz in [1.0, 3.5]:
		_counter(Vector3(-14.0, 0.0, tz), 1.3, 0.8, 0.85, 0.0, Color(0.40, 0.34, 0.25), Color(0.50, 0.44, 0.32))
		for k in 3:
			var fcol: Color = [Color(0.52, 0.36, 0.20), Color(0.44, 0.46, 0.26), Color(0.50, 0.28, 0.24)][k]
			_tbox(fcol, Vector3(-14.0, 0.85 + 0.07, tz - 0.24 + k * 0.24), Vector3(0.32, 0.14, 0.2))
	# Caixa do caixa (dois balcões) perto do arco de entrada.
	for cx in [1.0, 3.0]:
		_counter(Vector3(cx, 0.0, -3.0), 1.3, 0.75, 0.95, 0.0, Color(0.36, 0.38, 0.40), Color(0.48, 0.48, 0.46))
		_tbox(Color(0.16, 0.17, 0.19), Vector3(cx, 1.02, -3.0), Vector3(0.34, 0.1, 0.3))
		_tbox(Color(0.10, 0.12, 0.14), Vector3(cx, 1.14, -3.08), Vector3(0.3, 0.24, 0.05), 0.0, "satin")
		_tbox(Color(0.30, 0.46, 0.40), Vector3(cx, 1.14, -3.05), Vector3(0.24, 0.18, 0.02))
	# Placa do corredor de gôndolas e carrinhos.
	_wall_sign("SALÃO DE VENDAS", Vector3(-4.0, 2.72, -4.88), 0.0, 2.1, Color(0.86, 0.84, 0.78), 42, 0.0034)
	# Carrinho de compras abandonado (visual).
	_tbox(Color(0.36, 0.38, 0.40), Vector3(-10.0, 0.62, -2.6), Vector3(0.52, 0.05, 0.86), 0.3, "satin")
	for sx in [-0.2, 0.2]:
		for sz in [-0.34, 0.34]:
			_tbox(Color(0.30, 0.32, 0.34), Vector3(-10.0 + sx, 0.42, -2.6 + sz), Vector3(0.03, 0.5, 0.03), 0.3, "satin")
	_tbox(Color(0.36, 0.38, 0.40), Vector3(-10.0, 0.86, -3.02), Vector3(0.5, 0.42, 0.04), 0.3, "satin")
	# Esconderijo: gôndola virada de lado.
	_gondola_hideout(Vector3(-12.0, 0.0, 9.9), 0.25)
	# Faixas de piso (corredor principal do salão).
	for lx in [-8.5, -3.5, 1.5]:
		_tbox(Color(0.52, 0.48, 0.34), Vector3(lx, 0.006, 4.0), Vector3(0.06, 0.012, 12.0), 0.0, "flat")
	# Freezers encostados na parede leste do salão (visual).
	_tbox(Color(0.42, 0.44, 0.46), Vector3(7.4, 0.45, -3.4), Vector3(0.9, 0.9, 1.6), 0.0, "satin")
	_tbox(Color(0.62, 0.68, 0.70), Vector3(7.4, 0.93, -3.4), Vector3(0.8, 0.05, 1.5), 0.0, "satin")


func _build_camara() -> void:
	_zone = "camara"
	# Prateleiras metálicas (tampo em y=1,2 m).
	_wall_shelf(Vector3(-21.0, 0.0, -16.6), 0.0, 2.0, 0.55, 1.2, [0.3, 0.6, 0.9], Color(0.38, 0.42, 0.44))
	_wall_shelf(Vector3(-25.55, 0.0, -10.0), PI * 0.5, 1.6, 0.55, 1.2, [0.3, 0.6, 0.9], Color(0.38, 0.42, 0.44))
	# Caixote (tampo em y=0,8 m).
	_crate(Vector3(-23.0, 0.0, -15.0), Vector3(0.95, 0.8, 0.95), 0.1)
	_crate(Vector3(-23.1, 0.8, -15.0), Vector3(0.7, 0.5, 0.7), 0.35)
	# Ganchos de carne pendurados e placa de temperatura.
	for hz in [-11.0, -12.4, -14.6]:
		_tint_local(Transform3D(Basis.IDENTITY, Vector3(-19.4, 0.0, hz)), Color(0.40, 0.42, 0.44), Vector3(0, 2.5, 0), Vector3(0.03, 0.4, 0.03), "satin")
		_tint_local(Transform3D(Basis.IDENTITY, Vector3(-19.4, 0.0, hz)), Color(0.46, 0.30, 0.28), Vector3(0, 2.05, 0), Vector3(0.22, 0.5, 0.3), "flat")
	_wall_sign("CÂMARA FRIA  -18°C", Vector3(-16.12, 2.46, -13.0), -90.0, 1.4, Color(0.80, 0.90, 0.94), 38, 0.0034)
	# Esconderijo: prateleira da câmara.
	_shelf_hideout(Vector3(-17.2, 0.0, -15.8), 0.0, Color(0.40, 0.45, 0.48))
	# Placa de rota C (saída da câmara) na parede oeste.
	_wall_sign("SAÍDA", Vector3(-25.82, 2.42, -15.0), 90.0, 0.82, Color(0.94, 0.98, 0.94), 40, 0.0040, Color(0.07, 0.09, 0.10), "emit_green")


func _build_acougue() -> void:
	_zone = "acougue"
	# Balcão de carnes contra a parede norte (tampo em y=0,95 m).
	_counter(Vector3(-9.0, 0.0, -16.15), 4.0, 0.7, 0.95, 0.0, Color(0.42, 0.44, 0.46), Color(0.56, 0.58, 0.58))
	for i in 8:
		var bx := -10.7 + i * 0.5
		if i % 3 == 2:
			continue
		_tbox(Color(0.52, 0.26, 0.24), Vector3(bx, 0.99, -16.2), Vector3(0.34, 0.08, 0.44))
		_tbox(Color(0.66, 0.56, 0.48), Vector3(bx, 0.99, -16.2), Vector3(0.24, 0.09, 0.3))
	# Vitrine de vidro sobre o balcão.
	_tbox(Color(0.10, 0.14, 0.18), Vector3(-9.0, 1.36, -16.5), Vector3(3.9, 0.05, 0.04), 0.0, "satin")
	for gx in [-10.9, -7.1]:
		_tbox(Color(0.30, 0.32, 0.34), Vector3(gx, 1.34, -16.2), Vector3(0.05, 0.76, 0.05), 0.0, "satin")
	# Mesa de corte (tampo em y=0,85 m) com tábua e facas.
	_counter(Vector3(-7.5, 0.0, -11.5), 1.8, 0.9, 0.85, 0.0, Color(0.40, 0.42, 0.44), Color(0.56, 0.58, 0.58))
	_tbox(Color(0.46, 0.36, 0.26), Vector3(-7.5, 0.87, -11.5), Vector3(0.5, 0.04, 0.36))
	_tbox(Color(0.70, 0.72, 0.74), Vector3(-7.2, 0.90, -11.4), Vector3(0.24, 0.02, 0.05), 0.3, "satin")
	# Serra de fita e ganchos de carne pendurados.
	_tbox(Color(0.34, 0.36, 0.38), Vector3(-13.6, 1.3, -16.2), Vector3(0.7, 1.6, 0.5), 0.0, "satin")
	_tbox(Color(0.26, 0.28, 0.30), Vector3(-13.6, 2.15, -16.2), Vector3(0.86, 0.14, 0.6), 0.0, "satin")
	for hx in [-15.0, -13.0, -11.4]:
		_tbox(Color(0.40, 0.42, 0.44), Vector3(hx, 2.46, -16.55), Vector3(0.03, 0.42, 0.03), 0.0, "satin")
		_tbox(Color(0.50, 0.30, 0.28), Vector3(hx, 2.06, -16.55), Vector3(0.24, 0.48, 0.3))
	_wall_sign("AÇOUGUE", Vector3(-10.0, 2.74, -8.88), 180.0, 1.5, Color(0.86, 0.84, 0.78), 42, 0.0034)
	# Esconderijo: armário do açougue.
	_locker_hideout(Vector3(-15.2, 0.0, -16.0), 0.0, Color(0.42, 0.36, 0.34))


func _build_estoque() -> void:
	_zone = "estoque"
	# Prateleiras altas e caixotes.
	_wall_shelf(Vector3(7.45, 0.0, -13.5), PI * 0.5, 1.9, 0.55, 1.2, [0.3, 0.6, 0.9], Color(0.40, 0.38, 0.34))
	for sy in [0.05, 0.33, 0.63, 0.93]:
		for k in 3:
			if (k + int(sy * 10.0)) % 3 == 0:
				continue
			_tbox(Color(0.46, 0.40, 0.30), Vector3(7.42, sy + 0.16, -14.1 + k * 0.6), Vector3(0.3, 0.26, 0.42))
	_crate(Vector3(4.5, 0.0, -15.5), Vector3(0.95, 0.75, 0.95), -0.2)
	_crate(Vector3(4.5, 0.75, -15.5), Vector3(0.62, 0.5, 0.62), 0.3)
	_crate(Vector3(-0.5, 0.0, -11.5), Vector3(0.95, 0.75, 0.95), 0.15)
	_crate(Vector3(-2.8, 0.0, -16.2), Vector3(0.9, 1.1, 0.8), 0.0)
	_crate(Vector3(0.6, 0.0, -16.3), Vector3(0.9, 0.9, 0.8), -0.1)
	_crate(Vector3(0.6, 0.9, -16.3), Vector3(0.7, 0.6, 0.6), 0.4)
	# Paletes no chão.
	for px in [2.0, 3.2]:
		_tbox(Color(0.42, 0.36, 0.27), Vector3(px, 0.07, -14.2), Vector3(1.0, 0.14, 1.1), 0.1)
	_wall_sign("ESTOQUE", Vector3(2.0, 2.74, -8.88), 180.0, 1.4, Color(0.86, 0.84, 0.78), 42, 0.0034)
	# Esconderijo: caixote do estoque.
	_crate_hideout(Vector3(-1.8, 0.0, -15.6))


func _build_doca() -> void:
	_zone = "doca"
	# Faixas de segurança pintadas no piso da doca.
	for i in 5:
		var lx := 10.0 + i * 3.4
		_tbox(Color(0.62, 0.52, 0.20), Vector3(lx, 0.006, -11.2), Vector3(2.2, 0.012, 0.12), 0.0, "flat")
	_tbox(Color(0.62, 0.52, 0.20), Vector3(16.0, 0.006, -15.6), Vector3(12.0, 0.012, 0.12), 0.0, "flat")
	# Caixotes (tampo em y=0,8 m) e pilha de caixas.
	_crate(Vector3(13.0, 0.0, -15.5), Vector3(1.0, 0.8, 1.0), 0.1)
	_crate(Vector3(14.4, 0.0, -15.9), Vector3(0.8, 0.6, 0.8), -0.2)
	_crate(Vector3(20.0, 0.0, -11.5), Vector3(1.0, 0.8, 1.0), -0.15)
	_crate(Vector3(21.3, 0.0, -11.6), Vector3(0.85, 0.7, 0.85), 0.25)
	_crate(Vector3(20.0, 0.8, -11.5), Vector3(0.7, 0.55, 0.7), 0.5)
	# Palete com carga (longe da âncora de chão).
	_tbox(Color(0.42, 0.36, 0.27), Vector3(22.0, 0.07, -14.2), Vector3(1.2, 0.14, 1.2), 0.2)
	_crate(Vector3(22.0, 0.14, -14.2), Vector3(1.0, 0.7, 1.0), 0.4)
	# Correia transportadora desativada e balança de plataforma.
	_tbox(Color(0.28, 0.30, 0.32), Vector3(16.0, 0.4, -16.2), Vector3(4.6, 0.5, 0.9), 0.0, "satin")
	_tbox(Color(0.18, 0.19, 0.20), Vector3(16.0, 0.67, -16.2), Vector3(4.6, 0.06, 0.78), 0.0, "flat")
	_tbox(Color(0.36, 0.38, 0.40), Vector3(22.4, 0.08, -11.0), Vector3(1.3, 0.16, 1.2), 0.0, "satin")
	_wall_sign("DOCA DE CARGA", Vector3(17.0, 2.74, -8.88), 180.0, 2.0, Color(0.86, 0.84, 0.78), 42, 0.0034)
	_wall_sign("SAÍDA A", Vector3(25.82, 2.42, -15.4), -90.0, 0.82, Color(0.94, 0.98, 0.94), 40, 0.0040, Color(0.07, 0.09, 0.10), "emit_green")
	# Esconderijo: caixote da doca.
	_crate_hideout(Vector3(10.5, 0.0, -15.6))


func _build_corredor() -> void:
	_zone = "corredor"
	# Quadro de energia (breaker) na parede norte do corredor, em x=5,0.
	_tbox(Color(0.34, 0.36, 0.38), Vector3(5.0, 1.55, -8.82), Vector3(0.78, 0.95, 0.14), 0.0, "satin")
	_tbox(Color(0.44, 0.46, 0.48), Vector3(5.0, 1.55, -8.74), Vector3(0.68, 0.84, 0.04), 0.0, "satin")
	_box("emit_amber", Vector3(5.0, 1.88, -8.70), Vector3(0.12, 0.06, 0.03))
	for i in 3:
		_tbox(Color(0.14, 0.15, 0.16), Vector3(4.82 + i * 0.18, 1.3, -8.70), Vector3(0.1, 0.2, 0.03), 0.0, "satin")
	_wall_sign("QUADRO DE ENERGIA", Vector3(5.0, 2.3, -8.88), 0.0, 1.5, Color(0.92, 0.78, 0.34), 36, 0.0032)
	# Placas de ambiente ao longo do corredor.
	_wall_sign("CÂMARA FRIA", Vector3(-21.0, 2.5, -8.88), 0.0, 1.4, Color(0.84, 0.86, 0.84), 38, 0.0032)
	_wall_sign("AÇOUGUE", Vector3(-10.0, 2.5, -8.88), 0.0, 1.2, Color(0.84, 0.86, 0.84), 38, 0.0032)
	_wall_sign("ESTOQUE", Vector3(2.0, 2.5, -8.88), 0.0, 1.2, Color(0.84, 0.86, 0.84), 38, 0.0032)
	_wall_sign("DOCA", Vector3(17.0, 2.5, -8.88), 0.0, 1.0, Color(0.84, 0.86, 0.84), 38, 0.0032)
	_wall_sign("SAÍDA B", Vector3(25.82, 2.42, -9.3), -90.0, 0.82, Color(0.94, 0.98, 0.94), 40, 0.0040, Color(0.07, 0.09, 0.10), "emit_green")
	# Extintores, relógio e quadro de avisos.
	_extinguisher(Vector3(-16.4, 1.05, -8.82), 0.0)
	_extinguisher(Vector3(8.4, 1.05, -8.82), 0.0)
	_clock(Vector3(-4.0, 2.75, -8.88), 0.0)
	_notice_board(Vector3(11.5, 1.6, -8.87), 0.0, 1.4, 0.9)
	# Bancos de espera e carrinhos encostados no corredor.
	for bx in [-14.0, 8.0]:
		_tint_local(Transform3D(Basis.IDENTITY, Vector3(bx, 0.0, -5.55)), Color(0.34, 0.36, 0.38), Vector3(0, 0.44, 0), Vector3(2.0, 0.05, 0.4), "flat")
		for sx in [-0.8, 0.8]:
			_tint_local(Transform3D(Basis.IDENTITY, Vector3(bx + sx, 0.0, -5.55)), Color(0.22, 0.24, 0.26), Vector3(0, 0.22, 0), Vector3(0.05, 0.44, 0.36), "satin")


func _build_banheiros() -> void:
	_zone = "banheiro_m"
	# Bancada da pia contra a parede oeste (tampo em y=0,9 m).
	_counter(Vector3(-25.4, 0.0, -2.0), 0.6, 1.8, 0.9, 0.0, Color(0.36, 0.40, 0.42), Color(0.62, 0.66, 0.68))
	for pz in [-2.6, -1.4]:
		_tint_local(Transform3D(Basis.IDENTITY, Vector3(-25.4, 0.0, pz)), Color(0.80, 0.82, 0.82), Vector3(0, 0.92, 0), Vector3(0.4, 0.06, 0.5), "satin")
		_tint_local(Transform3D(Basis.IDENTITY, Vector3(-25.62, 0.0, pz)), Color(0.72, 0.74, 0.74), Vector3(0, 1.06, 0), Vector3(0.06, 0.18, 0.04), "satin")
	for cz in [-4.2, 0.0]:
		_tint_local(Transform3D(Basis.IDENTITY, Vector3(-22.9, 0.0, cz)), Color(0.30, 0.33, 0.35), Vector3(0, 0.9, 0), Vector3(0.08, 1.8, 1.2), "satin")
	_tint_local(Transform3D(Basis.IDENTITY, Vector3(-22.9, 0.0, -4.6)), Color(0.28, 0.31, 0.33), Vector3(0, 1.1, 0), Vector3(0.06, 2.2, 0.9), "satin")
	_wall_shelf(Vector3(-22.0, 0.0, 0.62), 0.0, 1.0, 0.5, 1.2, [0.4, 0.8], Color(0.36, 0.40, 0.42))
	_wall_sign("BANHEIRO M", Vector3(-23.5, 2.5, -4.88), 0.0, 1.2, Color(0.84, 0.86, 0.84), 36, 0.0032)

	_zone = "banheiro_f"
	_counter(Vector3(-16.6, 0.0, -2.0), 0.6, 1.8, 0.9, 0.0, Color(0.38, 0.38, 0.42), Color(0.64, 0.64, 0.68))
	for pz in [-2.6, -1.4]:
		_tint_local(Transform3D(Basis.IDENTITY, Vector3(-16.6, 0.0, pz)), Color(0.80, 0.82, 0.82), Vector3(0, 0.92, 0), Vector3(0.4, 0.06, 0.5), "satin")
		_tint_local(Transform3D(Basis.IDENTITY, Vector3(-16.38, 0.0, pz)), Color(0.72, 0.74, 0.74), Vector3(0, 1.06, 0), Vector3(0.06, 0.18, 0.04), "satin")
	for cz in [-4.2, 0.0]:
		_tint_local(Transform3D(Basis.IDENTITY, Vector3(-19.1, 0.0, cz)), Color(0.32, 0.32, 0.36), Vector3(0, 0.9, 0), Vector3(0.08, 1.8, 1.2), "satin")
	_wall_shelf(Vector3(-20.2, 0.0, 0.62), 0.0, 1.0, 0.5, 1.2, [0.4, 0.8], Color(0.38, 0.38, 0.42))
	_wall_sign("BANHEIRO F", Vector3(-18.5, 2.5, -4.88), 0.0, 1.2, Color(0.84, 0.86, 0.84), 36, 0.0032)


func _build_vestiario() -> void:
	_zone = "vestiario"
	# Banco comprido (assento em y=0,45 m) encostado na parede sul.
	_tbox(Color(0.46, 0.42, 0.34), Vector3(-21.0, 0.425, 10.45), Vector3(2.2, 0.05, 0.36))
	for bx in [-21.9, -20.1]:
		_tbox(Color(0.24, 0.26, 0.28), Vector3(bx, 0.21, 10.45), Vector3(0.06, 0.42, 0.3), 0.0, "satin")
	# Armários (visual) e banco central, prateleiras.
	_locker_bank(Vector3(-23.0, 0.0, 10.35), PI)
	_locker_bank(Vector3(-18.6, 0.0, 10.35), PI)
	_wall_shelf(Vector3(-25.55, 0.0, 6.0), PI * 0.5, 1.4, 0.55, 1.2, [0.35, 0.7, 0.95], Color(0.40, 0.42, 0.40))
	_wall_shelf(Vector3(-16.75, 0.0, 2.0), PI * 0.5, 1.2, 0.6, 1.2, [0.35, 0.7, 0.95], Color(0.40, 0.42, 0.40))
	_tbox(Color(0.46, 0.42, 0.34), Vector3(-21.0, 0.425, 5.6), Vector3(2.4, 0.05, 0.4))
	for bx in [-22.0, -20.0]:
		_tbox(Color(0.24, 0.26, 0.28), Vector3(bx, 0.21, 5.6), Vector3(0.06, 0.42, 0.34), 0.0, "satin")
	# Esconderijo: armário do vestiário.
	_locker_hideout(Vector3(-24.5, 0.0, 2.6), 0.0, Color(0.30, 0.38, 0.44))
	_wall_sign("VESTIÁRIO", Vector3(-16.12, 2.5, 8.6), -90.0, 1.3, Color(0.84, 0.86, 0.84), 38, 0.0032)


func _build_escritorio() -> void:
	_zone = "escritorio"
	# Mesa do vigia (tampo em y=0,78 m) com monitor, rádio e cadeira.
	_counter(Vector3(12.5, 0.0, 1.0), 1.6, 0.7, 0.78, 0.0, Color(0.34, 0.32, 0.28), Color(0.44, 0.40, 0.32))
	_tbox(Color(0.14, 0.15, 0.17), Vector3(12.7, 0.95, 1.05), Vector3(0.04, 0.24, 0.04), 0.0, "satin")
	_tbox(Color(0.12, 0.14, 0.16), Vector3(12.7, 1.1, 1.05), Vector3(0.52, 0.32, 0.04), 0.0, "satin")
	_box("emit", Vector3(12.7, 1.1, 1.03), Vector3(0.44, 0.24, 0.012))
	_tbox(Color(0.18, 0.20, 0.22), Vector3(12.05, 0.84, 1.0), Vector3(0.22, 0.1, 0.14), 0.0, "satin")
	_office_chair(Transform3D(Basis(Vector3.UP, PI), Vector3(12.5, 0.0, 1.75)))
	# Arquivador (tampo em y=1,2 m) e prateleira (tampo em y=1,2 m).
	_counter(Vector3(17.55, 0.0, -2.0), 0.62, 1.2, 1.2, 0.0, Color(0.32, 0.33, 0.35), Color(0.44, 0.45, 0.47))
	_wall_shelf(Vector3(9.0, 0.0, -4.32), 0.0, 1.2, 0.65, 1.2, [0.35, 0.7, 0.95], Color(0.38, 0.36, 0.32))
	for by in [0.4, 0.75, 1.0]:
		_tbox(Color(0.46, 0.34, 0.26), Vector3(8.9, by + 0.12, -4.32), Vector3(0.5, 0.22, 0.4))
	_notice_board(Vector3(13.2, 1.75, -4.87), 0.0, 1.5, 0.95)
	_clock(Vector3(15.4, 2.6, -4.88), 0.0)
	# Armário do vigia (cabinet): armário de aço entreaberto com placa.
	_locker_bank(Vector3(15.0, 0.0, -4.55), 0.0)
	_tbox(Color(0.44, 0.46, 0.48), Vector3(15.0, 0.98, -4.3), Vector3(1.02, 1.74, 0.06), 0.0, "satin")
	_tbox(Color(0.12, 0.14, 0.16), Vector3(15.0, 1.1, -4.26), Vector3(0.5, 0.42, 0.03), 0.0, "flat")
	_wall_sign("ARMÁRIO DO VIGIA", Vector3(15.0, 2.34, -4.88), 0.0, 1.5, Color(0.92, 0.80, 0.42), 36, 0.0032)
	_wall_sign("ESCRITÓRIO", Vector3(13.0, 2.74, -4.88), 0.0, 1.4, Color(0.86, 0.84, 0.78), 40, 0.0034)
	# Esconderijo: armário do escritório.
	_locker_hideout(Vector3(16.5, 0.0, 1.8), 0.0, Color(0.34, 0.36, 0.40))


func _build_adega() -> void:
	_zone = "adega"
	# Engradados de bebida (tampo em y=0,8 m) e prateleira.
	_crate(Vector3(11.0, 0.0, 9.8), Vector3(1.0, 0.8, 0.85), 0.05)
	for i in 5:
		_tint_local(Transform3D(Basis.IDENTITY, Vector3(11.0, 0.8, 9.8)), Color(0.20, 0.32, 0.24), Vector3(-0.36 + i * 0.18, 0.12, 0.0), Vector3(0.12, 0.24, 0.12), "satin")
	_crate(Vector3(15.0, 0.0, 7.0), Vector3(0.9, 0.8, 0.9), -0.1)
	_crate(Vector3(15.0, 0.8, 7.0), Vector3(0.66, 0.5, 0.66), 0.3)
	_wall_shelf(Vector3(10.0, 0.0, 5.0), 0.0, 1.5, 0.55, 1.2, [0.35, 0.7, 0.95], Color(0.36, 0.34, 0.30))
	for sy in [0.4, 0.75, 1.0]:
		for k in 4:
			_tint_local(Transform3D(Basis.IDENTITY, Vector3(10.0, 0.0, 5.0)), Color(0.24, 0.34, 0.26), Vector3(-0.5 + k * 0.32, sy + 0.13, 0.0), Vector3(0.14, 0.28, 0.14), "satin")
	_wall_sign("ADEGA", Vector3(13.0, 2.6, 10.88), 180.0, 1.2, Color(0.86, 0.84, 0.78), 40, 0.0034)
	# Esconderijo: prateleira da adega.
	_shelf_hideout(Vector3(16.5, 0.0, 9.5), 0.0, Color(0.38, 0.34, 0.28))


func _build_copa() -> void:
	_zone = "copa"
	# Bancada da copa contra a parede leste (tampo em y=0,9 m) com pia.
	_counter(Vector3(24.55, 0.0, 1.0), 0.55, 1.9, 0.9, 0.0, Color(0.36, 0.38, 0.40), Color(0.62, 0.64, 0.66))
	_tint_local(Transform3D(Basis.IDENTITY, Vector3(24.55, 0.0, 1.2)), Color(0.74, 0.76, 0.76), Vector3(0, 0.92, 0), Vector3(0.38, 0.06, 0.55), "satin")
	_tint_local(Transform3D(Basis.IDENTITY, Vector3(24.78, 0.0, 1.2)), Color(0.70, 0.72, 0.72), Vector3(0, 1.08, 0), Vector3(0.06, 0.2, 0.04), "satin")
	# Mesa da copa (tampo em y=0,78 m) com cadeiras e prateleira.
	_counter(Vector3(21.0, 0.0, 4.0), 1.3, 0.85, 0.78, 0.0, Color(0.34, 0.32, 0.28), Color(0.46, 0.42, 0.34))
	for cx in [20.4, 21.6]:
		_office_chair(Transform3D(Basis(Vector3.UP, PI), Vector3(cx, 0.0, 4.65)))
		_office_chair(Transform3D(Basis(Vector3.UP, 0.0), Vector3(cx, 0.0, 3.35)))
	_wall_shelf(Vector3(19.0, 0.0, 8.0), 0.0, 1.3, 0.55, 1.2, [0.35, 0.7, 0.95], Color(0.38, 0.36, 0.32))
	_tbox(Color(0.44, 0.46, 0.48), Vector3(22.4, 0.55, -3.6), Vector3(1.6, 1.1, 0.7), 0.0, "satin")
	_tbox(Color(0.26, 0.28, 0.30), Vector3(22.4, 1.12, -3.6), Vector3(1.4, 0.05, 0.5), 0.0, "flat")
	_wall_sign("COPA", Vector3(22.0, 2.5, -4.88), 0.0, 1.1, Color(0.84, 0.86, 0.84), 38, 0.0032)
	# Esconderijo: balcão da copa.
	_counter_hideout(Vector3(24.5, 0.0, 8.6), PI * 0.5, Color(0.42, 0.40, 0.36))


func _build_estacionamento() -> void:
	_zone = "estacionamento"
	# Faixas de vaga pintadas no piso (paralelas a z).
	for i in 11:
		var lx := -24.0 + i * 4.4
		_tbox(Color(0.58, 0.58, 0.54), Vector3(lx, 0.006, 15.0), Vector3(0.1, 0.012, 3.4), 0.0, "flat")
	_tbox(Color(0.58, 0.58, 0.54), Vector3(0.0, 0.006, 13.3), Vector3(48.0, 0.012, 0.1), 0.0, "flat")
	# Dois carros estacionados (visual, sem colisão) e um carrinho de carga.
	_car(Vector3(-17.5, 0.0, 14.9), PI)
	_car(Vector3(13.0, 0.0, 14.9), PI)
	_tbox(Color(0.34, 0.36, 0.38), Vector3(5.0, 0.5, 14.6), Vector3(0.9, 0.08, 1.5), 0.3, "satin")
	for sx in [-0.3, 0.3]:
		for sz in [-0.55, 0.55]:
			_tbox(Color(0.24, 0.26, 0.28), Vector3(5.0 + sx, 0.26, 14.6 + sz), Vector3(0.05, 0.5, 0.05), 0.3, "satin")
	# Caixotes (tampo em y=0,8 m).
	_crate(Vector3(-22.0, 0.0, 16.0), Vector3(0.95, 0.8, 0.95), 0.1)
	_crate(Vector3(8.0, 0.0, 16.0), Vector3(0.95, 0.8, 0.95), -0.15)
	_crate(Vector3(18.0, 0.0, 16.0), Vector3(0.95, 0.8, 0.95), 0.2)
	_crate(Vector3(8.95, 0.0, 16.1), Vector3(0.7, 0.55, 0.7), 0.4)
	# Esconderijo: caixote do estacionamento.
	_crate_hideout(Vector3(-1.0, 0.0, 14.6))
	# Colunas estruturais do estacionamento.
	for px in [-8.0, 8.0]:
		_tbox(Color(0.42, 0.43, 0.43), Vector3(px, 1.7, 16.7), Vector3(0.5, 3.4, 0.5), 0.0, "satin")
	_wall_sign("SAÍDA D", Vector3(-15.0, 2.42, 16.82), 180.0, 0.82, Color(0.94, 0.98, 0.94), 40, 0.0040, Color(0.07, 0.09, 0.10), "emit_green")


func _car(center: Vector3, yaw: float) -> void:
	var fr := Transform3D(Basis(Vector3.UP, yaw), center)
	var body := Color(0.30, 0.34, 0.38)
	_tint_local(fr, body, Vector3(0, 0.62, 0), Vector3(1.86, 0.62, 4.1), "satin")
	_tint_local(fr, body.darkened(0.12), Vector3(0, 1.04, 0.15), Vector3(1.7, 0.5, 2.1), "satin")
	_tint_local(fr, Color(0.08, 0.10, 0.14), Vector3(0, 1.06, 0.15), Vector3(1.74, 0.36, 1.9), "flat")
	for sx in [-0.86, 0.86]:
		for sz in [-1.3, 1.3]:
			_push("cyl_lo", "flat", fr * Transform3D(Basis.from_euler(Vector3(0, 0, PI * 0.5)) * Basis.from_scale(Vector3(0.33, 0.22, 0.33)), Vector3(sx, 0.33, sz)), Color(0.08, 0.08, 0.09))
	_tint_local(fr, Color(0.62, 0.64, 0.66), Vector3(0, 0.64, -2.06), Vector3(1.7, 0.14, 0.08), "satin")
	_tint_local(fr, Color(0.50, 0.16, 0.14), Vector3(0, 0.68, 2.05), Vector3(0.34, 0.12, 0.06), "flat")


# ---------------------------------------------------------------------------
# Placas externas e luzes
# ---------------------------------------------------------------------------

func _build_mercado_signs() -> void:
	_zone = "placas"
	_wall_sign("MERCADO MUNICIPAL", Vector3(-4.0, 2.86, -4.9), 0.0, 3.0, Color(0.92, 0.86, 0.70), 46, 0.0038)


func _build_mercado_lights() -> void:
	var holder := Node3D.new()
	holder.name = "Lights"
	_root.add_child(holder)
	var cool := Color(0.86, 0.92, 1.0)
	var warm := Color(1.0, 0.86, 0.66)
	# Corredor central
	var cx := -22.0
	var ci := 1
	while cx <= 22.0:
		_omni(holder, "Luz_Corredor_%d" % ci, Vector3(cx, 3.05, -7.0), cool, 1.1, 8.5)
		cx += 5.5
		ci += 1
	# Salão de vendas (luz mais quente sobre as gôndolas)
	for lz in [-3.0, 1.2, 5.2, 9.2]:
		for lx in [-12.0, -4.0, 4.0]:
			_omni(holder, "Luz_Salao_%d_%d" % [int(lz), int(lx)], Vector3(lx, 3.05, lz), warm, 1.15, 10.0)
	# Ala norte
	_omni(holder, "Luz_Camara", Vector3(-21.0, 3.05, -13.0), Color(0.78, 0.90, 0.98), 1.3, 10.0)
	_omni(holder, "Luz_Camara_2", Vector3(-23.0, 3.05, -10.0), Color(0.78, 0.90, 0.98), 1.0, 8.0)
	_omni(holder, "Luz_Acougue_1", Vector3(-12.0, 3.05, -13.0), cool, 1.2, 9.5)
	_omni(holder, "Luz_Acougue_2", Vector3(-7.0, 3.05, -13.0), cool, 1.1, 9.0)
	_omni(holder, "Luz_Estoque", Vector3(2.0, 3.05, -13.0), cool, 1.15, 10.0)
	_omni(holder, "Luz_Doca_1", Vector3(12.5, 3.05, -13.0), cool, 1.25, 10.5)
	_omni(holder, "Luz_Doca_2", Vector3(21.0, 3.05, -13.0), cool, 1.25, 10.5)
	# Ala sul
	_omni(holder, "Luz_BanheiroM", Vector3(-23.5, 3.05, -2.0), cool, 0.95, 7.0)
	_omni(holder, "Luz_BanheiroF", Vector3(-18.5, 3.05, -2.0), cool, 0.95, 7.0)
	_omni(holder, "Luz_Vestiario_1", Vector3(-21.0, 3.05, 3.5), cool, 1.05, 8.5)
	_omni(holder, "Luz_Vestiario_2", Vector3(-21.0, 3.05, 8.5), cool, 1.05, 8.5)
	_omni(holder, "Luz_Escritorio_1", Vector3(12.0, 3.05, -1.5), warm, 1.2, 9.0)
	_omni(holder, "Luz_Escritorio_2", Vector3(16.0, 3.05, 0.5), warm, 1.0, 8.0)
	_omni(holder, "Luz_Adega", Vector3(13.0, 3.05, 7.0), cool, 1.1, 9.5)
	_omni(holder, "Luz_Copa_1", Vector3(22.0, 3.05, -1.0), warm, 1.1, 8.5)
	_omni(holder, "Luz_Copa_2", Vector3(22.0, 3.05, 7.0), warm, 1.1, 8.5)
	# Estacionamento
	for ex in [-21.0, -13.0, -5.0, 3.0, 11.0, 19.0]:
		_omni(holder, "Luz_Estac_%d" % int(ex + 30.0), Vector3(ex, 3.05, 14.0), Color(0.72, 0.80, 0.92), 0.95, 10.0)
	# Luzes fracas de emergência nas quatro saídas.
	_omni(holder, "Emergencia_A", Vector3(24.9, 2.55, -13.0), Color(0.45, 0.92, 0.62), 0.42, 4.2)
	_omni(holder, "Emergencia_B", Vector3(24.9, 2.55, -7.0), Color(0.45, 0.92, 0.62), 0.42, 4.2)
	_omni(holder, "Emergencia_C", Vector3(-24.9, 2.55, -13.0), Color(0.45, 0.92, 0.62), 0.38, 4.0)
	_omni(holder, "Emergencia_D", Vector3(-12.0, 2.55, 16.0), Color(1.0, 0.42, 0.32), 0.34, 4.0)
