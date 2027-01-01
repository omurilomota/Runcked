extends "res://scripts/world/escola_builder.gd"
## Construtor da cena "Estação Linha Morta" (v0.8.0), reaproveitando a maquinaria
## de materiais, lotes e portas do EscolaBuilder. A estação tem 56 x 30 m:
## pátio de cargas e plataforma com trilhos e vagão parado ao norte, corredor
## central, e ao sul o saguão com cancelas, bilheteria, banheiros, sala de
## controle, sala de espera e o túnel.

const MapEstacao = preload("res://scripts/core/maps/map_estacao.gd")

const EST_MAP_ID := "estacao"
const EST_SCENE_PATH := "res://scenes/estacao.tscn"
const EST_CEIL := 3.6
const EST_DOOR_H := 2.2
const EST_GATE_H := 2.8
const EST_INNER_T := 0.2
const EST_OUTER_T := 0.3

const ROUTE_LOOK := {
	"portao_plataforma": {"kind": 1, "paint": Color(0.28, 0.34, 0.40)},
	"cancelas": {"kind": 3, "paint": Color(0.46, 0.32, 0.22)},
	"cerca_cargas": {"kind": 0, "paint": Color(0.30, 0.36, 0.30)},
	"boca_tunel": {"kind": 0, "paint": Color(0.20, 0.22, 0.25)},
}

static func build_scene() -> Node3D:
	var b = new()
	return b._build_estacao()


func _build_estacao() -> Node3D:
	_root = Node3D.new()
	_root.name = "Estacao"
	_root.set_meta("map_id", EST_MAP_ID)
	_init_meshes()
	_init_materials()
	_init_estacao_materials()
	_build_environment()
	_build_estacao_architecture()
	_build_estacao_doors()
	_build_patio_cargas()
	_build_plataforma()
	_build_corredor_est()
	_build_bilheteria()
	_build_banheiros()
	_build_saguao()
	_build_controle()
	_build_espera()
	_build_tunel()
	_build_estacao_signs()
	_build_estacao_lights()
	_commit()
	return _root


func _init_estacao_materials() -> void:
	_mats["wall"] = _wall_mat(
		Color(0.60, 0.57, 0.50), Color(0.32, 0.30, 0.27), Color(0.16, 0.15, 0.14),
		Color(0.08, 0.08, 0.08), 1.25, 0.56)
	_mats["wall_plat"] = _wall_mat(
		Color(0.52, 0.53, 0.52), Color(0.30, 0.32, 0.33), Color(0.16, 0.17, 0.18),
		Color(0.07, 0.07, 0.07), 1.45, 0.62)
	_mats["wall_tunel"] = _wall_mat(
		Color(0.30, 0.31, 0.30), Color(0.20, 0.21, 0.20), Color(0.11, 0.12, 0.11),
		Color(0.05, 0.05, 0.05), 1.60, 0.78)
	_mats["wall_patio"] = _wall_mat(
		Color(0.46, 0.47, 0.46), Color(0.28, 0.29, 0.29), Color(0.14, 0.15, 0.15),
		Color(0.07, 0.07, 0.07), 1.50, 0.68)

	_mats["floor_patio"] = _floor_mat(Color(0.27, 0.28, 0.27), Color(0.31, 0.32, 0.31), 3.0, 0.0, 0.18, 0.68, 0.24, 0.32, -28.0, -8.0, -15.0, -5.0)
	_mats["floor_plataforma"] = _floor_mat(Color(0.31, 0.31, 0.30), Color(0.35, 0.35, 0.33), 2.4, 0.0, 0.22, 0.60, 0.18, 0.38, -8.0, 28.0, -15.0, -5.0)
	_mats["floor_corredor"] = _floor_mat(Color(0.29, 0.31, 0.30), Color(0.44, 0.44, 0.39), 0.5, 1.0, 0.55, 0.46, 0.08, 0.42, -28.0, 28.0, -5.0, -1.0)
	_mats["floor_bilheteria"] = _floor_mat(Color(0.36, 0.34, 0.29), Color(0.48, 0.45, 0.37), 0.5, 1.0, 0.50, 0.42, 0.10, 0.42, -28.0, -20.0, -1.0, 7.0)
	_mats["floor_banheiros"] = _floor_mat(Color(0.33, 0.37, 0.39), Color(0.41, 0.45, 0.47), 0.40, 1.0, 0.60, 0.46, 0.06, 0.52, -28.0, -20.0, 7.0, 15.0)
	_mats["floor_saguao"] = _floor_mat(Color(0.35, 0.34, 0.31), Color(0.45, 0.43, 0.38), 0.8, 1.0, 0.50, 0.46, 0.12, 0.46, -20.0, 8.0, -1.0, 15.0)
	_mats["floor_controle"] = _floor_mat(Color(0.30, 0.33, 0.34), Color(0.37, 0.40, 0.41), 0.45, 1.0, 0.55, 0.44, 0.08, 0.48, 8.0, 16.0, -1.0, 7.0)
	_mats["floor_espera"] = _floor_mat(Color(0.36, 0.34, 0.31), Color(0.46, 0.43, 0.37), 0.5, 1.0, 0.52, 0.44, 0.10, 0.44, 8.0, 16.0, 7.0, 15.0)
	_mats["floor_tunel"] = _floor_mat(Color(0.17, 0.18, 0.18), Color(0.21, 0.22, 0.22), 1.8, 0.0, 0.20, 0.75, 0.28, 0.28, 16.0, 28.0, -1.0, 15.0)


# ---------------------------------------------------------------------------
# Arquitetura
# ---------------------------------------------------------------------------

func _build_estacao_architecture() -> void:
	# ---------------- Pisos ----------------
	_zone = "patio_cargas"
	_box("floor_patio", Vector3(-18.0, -0.04, -10.0), Vector3(20.0, 0.08, 10.0))
	_vwall_x(-15.0, -28.15, -8.0, [[-19.5, -16.5]], 0.0, EST_CEIL, EST_GATE_H, "wall_patio", EST_OUTER_T)
	_vwall_z(-28.0, -15.15, -5.0, [], 0.0, EST_CEIL, EST_GATE_H, "wall_patio", EST_OUTER_T)

	_zone = "plataforma"
	_box("floor_plataforma", Vector3(10.0, -0.04, -10.0), Vector3(36.0, 0.08, 10.0))
	_vwall_x(-15.0, -8.0, 28.15, [], 0.0, EST_CEIL, EST_GATE_H, "wall_plat", EST_OUTER_T)
	_vwall_z(28.0, -15.15, -5.0, [[-11.5, -8.5]], 0.0, EST_CEIL, EST_GATE_H, "wall_plat", EST_OUTER_T)
	_vwall_z(-8.0, -15.0, -5.0, [[-12.0, -8.0, 2.7]], 0.0, EST_CEIL, EST_DOOR_H, "wall_plat", EST_INNER_T)

	_zone = "corredor"
	_box("floor_corredor", Vector3(0.0, -0.04, -3.0), Vector3(56.0, 0.08, 4.0))
	_vwall_x(-5.0, -28.0, 28.0, [[-22.8, -21.2], [0.8, 3.2], [19.3, 20.7]], 0.0, EST_CEIL, EST_DOOR_H, "wall", EST_INNER_T)
	_vwall_x(-1.0, -28.0, 28.0, [[-24.7, -23.3], [-8.0, -4.0, 2.7], [11.35, 12.65], [21.3, 22.7]], 0.0, EST_CEIL, EST_DOOR_H, "wall", EST_INNER_T)
	_vwall_z(-28.0, -5.0, 15.0, [], 0.0, EST_CEIL, EST_DOOR_H, "wall", EST_OUTER_T)
	_vwall_z(28.0, -5.0, 15.0, [], 0.0, EST_CEIL, EST_DOOR_H, "wall_plat", EST_OUTER_T)
	_vwall_x(15.0, -28.15, 28.15, [[-7.5, -4.5], [20.6, 23.4]], 0.0, EST_CEIL, EST_GATE_H, "wall", EST_OUTER_T)

	_zone = "bilheteria"
	_box("floor_bilheteria", Vector3(-24.0, -0.04, 3.0), Vector3(8.0, 0.08, 8.0))
	_ceil(-28.0, -20.0, -1.0, 7.0, EST_CEIL)
	_vwall_x(7.0, -28.0, -20.0, [], 0.0, EST_CEIL, EST_DOOR_H, "wall", EST_INNER_T)

	_zone = "banheiros"
	_box("floor_banheiros", Vector3(-24.0, -0.04, 11.0), Vector3(8.0, 0.08, 8.0))
	_ceil(-28.0, -20.0, 7.0, 15.0, EST_CEIL)
	_vwall_z(-20.0, -1.0, 15.0, [[2.35, 3.65], [10.4, 11.6]], 0.0, EST_CEIL, EST_DOOR_H, "wall", EST_INNER_T)

	_zone = "saguao"
	_box("floor_saguao", Vector3(-6.0, -0.04, 7.0), Vector3(28.0, 0.08, 16.0))
	_ceil(-20.0, 8.0, -1.0, 15.0, EST_CEIL)

	_zone = "controle"
	_box("floor_controle", Vector3(12.0, -0.04, 3.0), Vector3(8.0, 0.08, 8.0))
	_ceil(8.0, 16.0, -1.0, 7.0, EST_CEIL)
	_vwall_z(8.0, -1.0, 7.0, [[2.35, 3.65]], 0.0, EST_CEIL, EST_DOOR_H, "wall", EST_INNER_T)
	_vwall_x(7.0, 8.0, 16.0, [[11.4, 12.6]], 0.0, EST_CEIL, EST_DOOR_H, "wall", EST_INNER_T)

	_zone = "espera"
	_box("floor_espera", Vector3(12.0, -0.04, 11.0), Vector3(8.0, 0.08, 8.0))
	_ceil(8.0, 16.0, 7.0, 15.0, EST_CEIL)
	_vwall_z(8.0, 7.0, 15.0, [[10.35, 11.65]], 0.0, EST_CEIL, EST_DOOR_H, "wall", EST_INNER_T)

	_zone = "tunel"
	_box("floor_tunel", Vector3(22.0, -0.04, 7.0), Vector3(12.0, 0.08, 16.0))
	_ceil(16.0, 28.0, -1.0, 15.0, EST_CEIL)
	_vwall_z(16.0, -1.0, 15.0, [[2.35, 3.65], [10.35, 11.65]], 0.0, EST_CEIL, EST_DOOR_H, "wall_tunel", EST_INNER_T)

	# ---------------- Forro e perfis ----------------
	_zone = "forro"
	_ceil(-28.0, 28.0, -15.0, 15.0, EST_CEIL, 0.12, "ceiling")
	var x := -28.0 + 1.2
	while x < 28.0:
		_tbox(Color(0.36, 0.37, 0.37), Vector3(x, EST_CEIL - 0.015, -3.0), Vector3(0.035, 0.03, 4.0), 0.0, "flat")
		x += 1.2
	var z := -1.0 + 1.2
	while z < 15.0:
		_tbox(Color(0.36, 0.37, 0.37), Vector3(-6.0, EST_CEIL - 0.015, z), Vector3(28.0, 0.03, 0.035), 0.0, "flat")
		z += 1.2

	_zone = "luzes"
	var fx := -26.0
	while fx <= 26.0:
		_fixture(fx, -3.0, true, EST_CEIL - 0.06)
		fx += 5.2
	for fz in [1.5, 6.0, 10.5]:
		for gx in [-16.0, -10.0, -4.0, 2.0]:
			_fixture(gx, fz, true, EST_CEIL - 0.06)
	for gz in [0.0, 4.5]:
		_fixture(-24.0, gz, true, EST_CEIL - 0.06)
		_fixture(12.0, gz, true, EST_CEIL - 0.06)
	_fixture(-24.0, 11.0, false, EST_CEIL - 0.06)
	_fixture(12.0, 11.0, true, EST_CEIL - 0.06)
	for tz in [2.0, 7.0, 12.0]:
		_fixture(22.0, tz, false, EST_CEIL - 0.06)
	_fixture(-22.0, -10.0, true, EST_CEIL - 0.06)
	_fixture(-11.0, -10.0, true, EST_CEIL - 0.06)
	_fixture(0.0, -10.0, true, EST_CEIL - 0.06)
	_fixture(11.0, -10.0, true, EST_CEIL - 0.06)
	_fixture(22.0, -10.0, true, EST_CEIL - 0.06)
	_fixture(8.0, -7.2, true, EST_CEIL - 0.06)


# ---------------------------------------------------------------------------
# Portas dinâmicas
# ---------------------------------------------------------------------------

func _route_door_mat_est(d: Dictionary) -> ShaderMaterial:
	var did := str(d["id"])
	var look: Dictionary = ROUTE_LOOK.get(did, {"kind": 0, "paint": Color(0.35, 0.38, 0.42)})
	var m := ShaderMaterial.new()
	m.shader = SHADER_ROUTE_DOOR
	m.set_shader_parameter("paint_color", look["paint"])
	m.set_shader_parameter("door_size", Vector2(float(d["w"]) - 0.06, float(d["h"]) - 0.04))
	m.set_shader_parameter("kind", int(look["kind"]))
	m.set_shader_parameter("wear", 0.58)
	m.set_shader_parameter("emission_boost", 0.12)
	return m


func _build_estacao_doors() -> void:
	_zone = "portas"
	var doors_node := Node3D.new()
	doors_node.name = "Doors"
	_root.add_child(doors_node)
	var map_data: Dictionary = MapEstacao.build()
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
			leaf.material_override = _route_door_mat_est(d)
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
			_build_estacao_route_frame(d)
		else:
			leaf.material_override = _mats["door_leaf"]
			_build_door_trim(d, leaf, w, h, thick)
			_build_interior_frame(d)
		_door_nodes[did] = {"root": droot, "hinge": hinge, "leaf": leaf, "lock": lock, "open": 0.0, "type": dtype}


func _build_estacao_route_frame(d: Dictionary) -> void:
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
# Helpers de mobiliário da estação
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


## Banco de estação: assento em y=0,45 m, costas e pés de ferro.
func _station_bench(center: Vector3, yaw: float, length: float = 2.2) -> void:
	var fr := Transform3D(Basis(Vector3.UP, yaw), center)
	var wood := Color(0.42, 0.44, 0.40)
	var metal := Color(0.20, 0.22, 0.24)
	_tint_local(fr, wood, Vector3(0, 0.425, 0), Vector3(length, 0.05, 0.45), "flat")
	_tint_local(fr, wood, Vector3(0, 0.74, -0.21), Vector3(length, 0.42, 0.05), "flat")
	for sx in [-1.0, 1.0]:
		_tint_local(fr, metal, Vector3(sx * (length * 0.5 - 0.18), 0.21, 0), Vector3(0.06, 0.42, 0.4), "satin")
		_tint_local(fr, metal, Vector3(sx * (length * 0.5 - 0.18), 0.78, -0.2), Vector3(0.05, 0.62, 0.05), "satin")


## Carrinho de bagagem (plataforma em y=0,8 m).
func _luggage_cart(center: Vector3, yaw: float) -> void:
	var fr := Transform3D(Basis(Vector3.UP, yaw), center)
	var metal := Color(0.34, 0.36, 0.38)
	_tint_local(fr, metal, Vector3(0, 0.78, 0), Vector3(0.9, 0.05, 1.4), "satin")
	_tint_local(fr, metal.darkened(0.15), Vector3(0, 0.58, 0), Vector3(0.82, 0.05, 1.3), "satin")
	for sx in [-0.4, 0.4]:
		for sz in [-0.6, 0.6]:
			_push("cyl_lo", "flat", fr * Transform3D(Basis.from_euler(Vector3(0, 0, PI * 0.5)) * Basis.from_scale(Vector3(0.11, 0.06, 0.11)), Vector3(sx, 0.1, sz)), Color(0.08, 0.08, 0.09))
			_tint_local(fr, metal, Vector3(sx, 0.42, sz), Vector3(0.04, 0.7, 0.04), "satin")
	_tint_local(fr, metal, Vector3(0, 0.98, -0.66), Vector3(0.9, 0.04, 0.04), "satin")
	for sx in [-0.42, 0.42]:
		_tint_local(fr, metal, Vector3(sx, 0.9, -0.64), Vector3(0.04, 0.24, 0.04), "satin")


## Escada/plataforma de carga do pátio (tampo em y=0,9 m).
func _flatbed_cart(center: Vector3, yaw: float) -> void:
	var fr := Transform3D(Basis(Vector3.UP, yaw), center)
	var metal := Color(0.30, 0.32, 0.34)
	var deck := Color(0.38, 0.34, 0.27)
	_tint_local(fr, deck, Vector3(0, 0.87, 0), Vector3(1.5, 0.06, 0.95), "flat")
	_tint_local(fr, metal, Vector3(0, 0.72, 0), Vector3(1.4, 0.08, 0.86), "satin")
	for sx in [-0.55, 0.55]:
		_push("cyl_lo", "flat", fr * Transform3D(Basis.from_euler(Vector3(PI * 0.5, 0, 0)) * Basis.from_scale(Vector3(0.16, 0.08, 0.16)), Vector3(sx, 0.16, 0)), Color(0.08, 0.08, 0.09))
	_tint_local(fr, metal, Vector3(0, 0.5, 0.3), Vector3(0.06, 0.5, 0.05), "satin")


## Esconderijo visual: armário de aço com porta entreaberta.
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


## Esconderijo visual: banca/prateleira vazia com vão.
func _shelf_hideout(center: Vector3, yaw: float, col: Color = Color(0.36, 0.34, 0.30)) -> void:
	var fr := Transform3D(Basis(Vector3.UP, yaw), center)
	_tint_local(fr, col.darkened(0.2), Vector3(0, 0.95, -0.5), Vector3(1.1, 1.9, 0.08), "flat")
	for sx in [-1.0, 1.0]:
		_tint_local(fr, col, Vector3(sx * 0.5, 0.95, 0), Vector3(0.08, 1.9, 1.0), "flat")
	_tint_local(fr, col, Vector3(0, 1.86, 0), Vector3(1.1, 0.08, 1.0), "flat")
	for sy in [0.36, 0.92, 1.46]:
		_tint_local(fr, col.lightened(0.1), Vector3(0, sy, 0), Vector3(1.0, 0.04, 0.96), "flat")
	_tint_local(fr, Color(0.05, 0.05, 0.055), Vector3(0, 0.06, 0), Vector3(0.98, 0.02, 0.96), "flat")


## Esconderijo visual: balcão oco (quiosque).
func _counter_hideout(center: Vector3, yaw: float, col: Color = Color(0.44, 0.42, 0.38)) -> void:
	var fr := Transform3D(Basis(Vector3.UP, yaw), center)
	_tint_local(fr, col, Vector3(0, 1.62, 0), Vector3(1.1, 0.07, 1.0), "flat")
	for sx in [-1.0, 1.0]:
		_tint_local(fr, col.darkened(0.12), Vector3(sx * 0.48, 0.82, 0), Vector3(0.1, 1.62, 1.0), "flat")
	_tint_local(fr, col.darkened(0.25), Vector3(0, 0.82, -0.46), Vector3(1.1, 1.6, 0.08), "flat")
	_tint_local(fr, Color(0.05, 0.05, 0.055), Vector3(0, 0.05, 0.02), Vector3(0.88, 0.02, 0.86), "flat")


## Esconderijo visual: pequeno vagão de carga aberto (caixa 1,1 x 1,1).
func _ore_cart(center: Vector3, yaw: float) -> void:
	var fr := Transform3D(Basis(Vector3.UP, yaw), center)
	var metal := Color(0.28, 0.30, 0.32)
	_tint_local(fr, metal.darkened(0.2), Vector3(0, 0.18, 0), Vector3(1.1, 0.2, 1.1), "satin")
	_tint_local(fr, metal, Vector3(0, 0.5, 0.5), Vector3(1.05, 0.62, 0.08), "satin")
	_tint_local(fr, metal, Vector3(0, 0.5, -0.5), Vector3(1.05, 0.62, 0.08), "satin")
	_tint_local(fr, metal, Vector3(0.5, 0.5, 0), Vector3(0.08, 0.62, 1.0), "satin")
	_tint_local(fr, metal, Vector3(-0.5, 0.5, 0), Vector3(0.08, 0.62, 1.0), "satin")
	_tint_local(fr, Color(0.04, 0.045, 0.05), Vector3(0, 0.24, 0), Vector3(0.94, 0.03, 0.94), "flat")
	for sx in [-0.42, 0.42]:
		for sz in [-0.42, 0.42]:
			_push("cyl_lo", "flat", fr * Transform3D(Basis.from_euler(Vector3(0, 0, PI * 0.5)) * Basis.from_scale(Vector3(0.17, 0.06, 0.17)), Vector3(sx, 0.17, sz)), Color(0.07, 0.07, 0.08))


# ---------------------------------------------------------------------------
# Cômodos
# ---------------------------------------------------------------------------

func _build_patio_cargas() -> void:
	_zone = "patio_cargas"
	# Container de carga e caixotes (tampos em y=0,8 m).
	_tbox(Color(0.30, 0.36, 0.34), Vector3(-25.6, 1.3, -7.8), Vector3(3.2, 2.6, 2.4), 0.0, "satin")
	for i in 6:
		_tbox(Color(0.26, 0.32, 0.30), Vector3(-27.0 + i * 0.56, 1.3, -6.58), Vector3(0.08, 2.5, 0.04), 0.0, "satin")
	_crate(Vector3(-13.5, 0.0, -13.4), Vector3(0.95, 0.8, 0.95), 0.1)
	_crate(Vector3(-13.4, 0.8, -13.4), Vector3(0.6, 0.5, 0.6), 0.4)
	_crate(Vector3(-24.0, 0.0, -12.2), Vector3(0.95, 0.8, 0.95), -0.15)
	_crate(Vector3(-19.0, 0.0, -7.6), Vector3(0.95, 0.8, 0.95), 0.2)
	_crate(Vector3(-10.0, 0.0, -7.6), Vector3(0.95, 0.8, 0.95), 0.05)
	_crate(Vector3(-11.0, 0.0, -16.0 + 2.4), Vector3(0.9, 0.6, 0.9), 0.3)
	_flatbed_cart(Vector3(-21.0, 0.0, -11.5), 0.15)
	# Cerca do pátio: postes e tela (visual) junto ao muro norte.
	for i in 7:
		_tbox(Color(0.26, 0.28, 0.30), Vector3(-26.0 + i * 3.0, 1.2, -14.4), Vector3(0.08, 2.4, 0.08), 0.0, "satin")
	_tbox(Color(0.18, 0.20, 0.21), Vector3(-17.0, 1.2, -14.42), Vector3(18.0, 2.2, 0.02))
	_wall_sign("PÁTIO DE CARGAS", Vector3(-22.0, 2.6, -4.88), 180.0, 1.8, Color(0.86, 0.84, 0.78), 40, 0.0034)
	_wall_sign("SAÍDA C", Vector3(-21.0, 2.42, -14.82), 180.0, 0.82, Color(0.94, 0.98, 0.94), 40, 0.0040, Color(0.07, 0.09, 0.10), "emit_green")
	# Esconderijos: banca e caixote do pátio.
	_shelf_hideout(Vector3(-26.0, 0.0, -13.5), 0.0, Color(0.34, 0.36, 0.34))
	_crate_hideout(Vector3(-11.0, 0.0, -13.6))


func _build_plataforma() -> void:
	_zone = "plataforma"
	# Trilhos e dormentes (visual, sem colisão): duas linhas ao longo de x.
	for track_z in [-13.1, -10.2]:
		for rz in [-0.72, 0.72]:
			_tbox(Color(0.32, 0.34, 0.36), Vector3(10.0, 0.055, track_z + rz), Vector3(35.6, 0.07, 0.09), 0.0, "satin")
		var sx := -7.6
		while sx < 27.8:
			_tbox(Color(0.26, 0.22, 0.17), Vector3(sx, 0.03, track_z), Vector3(0.22, 0.05, 1.9), 0.0, "flat")
			sx += 0.66
	# Borda da plataforma (faixa amarela) e piso elevado da plataforma.
	_tbox(Color(0.62, 0.52, 0.20), Vector3(10.0, 0.007, -8.9), Vector3(35.4, 0.012, 0.14), 0.0, "flat")
	# Vagão de passageiros parado (visual) na linha norte.
	_wagon(Vector3(-2.0, 0.0, -13.1), 9.0)
	# Bancos, carrinho de bagagem e caixotes (superfícies das âncoras).
	_station_bench(Vector3(6.0, 0.0, -7.2), 0.0, 2.2)
	_luggage_cart(Vector3(16.0, 0.0, -7.2), 0.0)
	_crate(Vector3(4.0, 0.0, -12.6), Vector3(0.95, 0.8, 0.95), 0.1)
	_crate(Vector3(22.0, 0.0, -12.8), Vector3(1.2, 0.45, 0.9), -0.05)
	_crate(Vector3(10.5, 0.0, -12.6), Vector3(0.95, 0.8, 0.95), 0.2)
	# Placa de partidas e nome da estação.
	_wall_sign("LINHA MORTA  ·  PLATAFORMA 1", Vector3(10.0, 2.8, -14.88), 180.0, 3.4, Color(0.90, 0.86, 0.72), 42, 0.0038)
	_wall_sign("PARTIDAS", Vector3(-4.0, 2.56, -4.88), 0.0, 1.4, Color(0.86, 0.84, 0.78), 38, 0.0034)
	_wall_sign("SAÍDA A", Vector3(27.82, 2.42, -12.6), -90.0, 0.82, Color(0.94, 0.98, 0.94), 40, 0.0040, Color(0.07, 0.09, 0.10), "emit_green")
	# Esconderijos: vagão aberto e armário da plataforma.
	_ore_cart(Vector3(12.0, 0.0, -13.4), 0.15)
	_locker_hideout(Vector3(24.0, 0.0, -6.4), 0.0, Color(0.32, 0.36, 0.40))


func _wagon(center: Vector3, length: float) -> void:
	var fr := Transform3D(Basis.IDENTITY, center)
	var body := Color(0.24, 0.30, 0.34)
	var body_d := Color(0.18, 0.22, 0.25)
	_tint_local(fr, body_d, Vector3(0, 0.55, 0), Vector3(length, 0.6, 2.4), "satin")
	_tint_local(fr, body, Vector3(0, 1.72, 0), Vector3(length, 1.8, 2.7), "satin")
	_tint_local(fr, Color(0.12, 0.14, 0.16), Vector3(0, 2.66, 0), Vector3(length - 0.3, 0.14, 2.4), "satin")
	_tint_local(fr, Color(0.62, 0.50, 0.24), Vector3(0, 1.0, 0), Vector3(length + 0.04, 0.14, 2.74), "flat")
	# Janelas dos dois lados e portas nas pontas.
	var n := int(length / 1.4)
	for i in n:
		var wx := -length * 0.5 + 0.9 + i * 1.4
		for sz in [-1.0, 1.0]:
			_tint_local(fr, Color(0.08, 0.10, 0.14), Vector3(wx, 1.88, sz * 1.36), Vector3(0.9, 0.62, 0.03), "flat")
			_tint_local(fr, Color(0.30, 0.32, 0.34), Vector3(wx, 1.88, sz * 1.375), Vector3(0.96, 0.68, 0.02), "satin")
	for sx in [-1.0, 1.0]:
		_tint_local(fr, body_d.darkened(0.2), Vector3(sx * (length * 0.5 + 0.01), 1.5, 0), Vector3(0.05, 1.8, 0.9), "satin")
	# Truques e rodas.
	for bx in [-length * 0.32, length * 0.32]:
		_tint_local(fr, Color(0.14, 0.15, 0.16), Vector3(bx, 0.34, 0), Vector3(2.2, 0.28, 2.0), "satin")
		for sz in [-1.05, 1.05]:
			_push("cyl_lo", "flat", fr * Transform3D(Basis.from_euler(Vector3(PI * 0.5, 0, 0)) * Basis.from_scale(Vector3(0.36, 0.12, 0.36)), Vector3(bx - 0.6, 0.36, sz)), Color(0.07, 0.07, 0.08))
			_push("cyl_lo", "flat", fr * Transform3D(Basis.from_euler(Vector3(PI * 0.5, 0, 0)) * Basis.from_scale(Vector3(0.36, 0.12, 0.36)), Vector3(bx + 0.6, 0.36, sz)), Color(0.07, 0.07, 0.08))


func _build_corredor_est() -> void:
	_zone = "corredor"
	# Quadro de energia na parede norte do corredor (x=8, z=-5).
	_tbox(Color(0.34, 0.36, 0.38), Vector3(8.0, 1.55, -4.82), Vector3(0.78, 0.95, 0.14), 0.0, "satin")
	_tbox(Color(0.44, 0.46, 0.48), Vector3(8.0, 1.55, -4.74), Vector3(0.68, 0.84, 0.04), 0.0, "satin")
	_box("emit_amber", Vector3(8.0, 1.88, -4.70), Vector3(0.12, 0.06, 0.03))
	for i in 3:
		_tbox(Color(0.14, 0.15, 0.16), Vector3(7.82 + i * 0.18, 1.3, -4.70), Vector3(0.1, 0.2, 0.03), 0.0, "satin")
	_wall_sign("QUADRO DE ENERGIA", Vector3(8.0, 2.3, -4.88), 0.0, 1.5, Color(0.92, 0.78, 0.34), 36, 0.0032)
	_wall_sign("PÁTIO DE CARGAS", Vector3(-22.0, 2.5, -4.88), 0.0, 1.5, Color(0.84, 0.86, 0.84), 36, 0.0032)
	_wall_sign("PLATAFORMA", Vector3(2.0, 2.5, -4.88), 0.0, 1.3, Color(0.84, 0.86, 0.84), 36, 0.0032)
	_wall_sign("BILHETERIA", Vector3(-24.0, 2.5, -0.88), 180.0, 1.3, Color(0.84, 0.86, 0.84), 36, 0.0032)
	_wall_sign("SAGUÃO", Vector3(-6.0, 2.66, -0.88), 180.0, 1.2, Color(0.84, 0.86, 0.84), 38, 0.0034)
	_wall_sign("CONTROLE", Vector3(12.0, 2.5, -0.88), 180.0, 1.2, Color(0.84, 0.86, 0.84), 36, 0.0032)
	_wall_sign("TÚNEL", Vector3(22.0, 2.5, -0.88), 180.0, 1.1, Color(0.84, 0.86, 0.84), 36, 0.0032)
	_clock(Vector3(-6.0, 2.9, -4.88), 0.0)
	_notice_board(Vector3(-14.0, 1.65, -4.87), 0.0, 1.4, 0.9)
	_extinguisher(Vector3(17.0, 1.05, -4.82), 0.0)
	# Bancos do corredor e máquinas de bilhete.
	_station_bench(Vector3(-14.0, 0.0, -1.85), PI, 2.2)
	_station_bench(Vector3(10.0, 0.0, -1.85), PI, 2.2)
	_counter(Vector3(-18.0, 0.0, -1.6), 2.2, 0.6, 0.9, 0.0, Color(0.30, 0.32, 0.34), Color(0.44, 0.46, 0.48))
	for tx in [-18.6, -17.4]:
		_tbox(Color(0.12, 0.14, 0.16), Vector3(tx, 1.16, -1.75), Vector3(0.5, 0.4, 0.06), 0.0, "satin")
		_box("emit", Vector3(tx, 1.18, -1.71), Vector3(0.42, 0.3, 0.02))
		_tbox(Color(0.20, 0.22, 0.24), Vector3(tx, 1.06, -1.4), Vector3(0.4, 0.04, 0.2), 0.0, "satin")


func _build_bilheteria() -> void:
	_zone = "bilheteria"
	# Guichê comprido (tampo em y=0,95 m) com vidraças.
	_counter(Vector3(-26.0, 0.0, 2.2), 0.7, 2.8, 0.95, 0.0, Color(0.34, 0.32, 0.28), Color(0.46, 0.43, 0.36))
	for gz in [1.0, 2.2, 3.4]:
		_tbox(Color(0.34, 0.36, 0.38), Vector3(-25.9, 1.48, gz), Vector3(0.06, 0.9, 0.9), 0.0, "satin")
		_tbox(Color(0.10, 0.14, 0.18), Vector3(-25.9, 1.48, gz), Vector3(0.03, 0.8, 0.8), 0.0, "flat")
	_tbox(Color(0.34, 0.36, 0.38), Vector3(-25.9, 1.95, 2.2), Vector3(0.08, 0.08, 3.0), 0.0, "satin")
	_wall_shelf(Vector3(-22.0, 0.0, 5.6), 0.0, 1.2, 0.5, 1.2, [0.35, 0.7, 0.95], Color(0.38, 0.36, 0.32))
	_wall_sign("BILHETERIA", Vector3(-20.12, 2.5, 0.2), -90.0, 1.4, Color(0.86, 0.84, 0.78), 38, 0.0034)
	_locker_hideout(Vector3(-26.6, 0.0, 5.4), 0.0, Color(0.34, 0.36, 0.38))


func _build_banheiros() -> void:
	_zone = "banheiros"
	# Pias (tampo em y=0,9 m) e prateleira.
	_counter(Vector3(-26.35, 0.0, 9.0), 0.6, 1.8, 0.9, 0.0, Color(0.34, 0.38, 0.40), Color(0.62, 0.66, 0.68))
	for pz in [8.5, 9.5]:
		_tint_local(Transform3D(Basis.IDENTITY, Vector3(-26.35, 0.0, pz)), Color(0.80, 0.82, 0.82), Vector3(0, 0.92, 0), Vector3(0.4, 0.06, 0.5), "satin")
	_counter(Vector3(-22.0, 0.0, 8.75), 1.2, 0.6, 0.9, 0.0, Color(0.34, 0.38, 0.40), Color(0.62, 0.66, 0.68))
	_tint_local(Transform3D(Basis.IDENTITY, Vector3(-22.0, 0.0, 8.75)), Color(0.80, 0.82, 0.82), Vector3(0, 0.92, 0), Vector3(0.5, 0.06, 0.4), "satin")
	_wall_shelf(Vector3(-24.0, 0.0, 14.2), 0.0, 1.4, 0.5, 1.2, [0.35, 0.7, 0.95], Color(0.38, 0.40, 0.40))
	for cz in [12.6, 14.0]:
		_tint_local(Transform3D(Basis.IDENTITY, Vector3(-27.2, 0.0, cz)), Color(0.30, 0.33, 0.35), Vector3(0, 0.9, 0), Vector3(1.2, 1.8, 0.08), "satin")
	_wall_sign("BANHEIROS", Vector3(-20.12, 2.5, 12.6), -90.0, 1.3, Color(0.84, 0.86, 0.84), 36, 0.0032)
	_locker_hideout(Vector3(-26.6, 0.0, 13.6), 0.0, Color(0.32, 0.36, 0.38))


func _build_saguao() -> void:
	_zone = "saguao"
	# Balcão de informações (tampo em y=0,95 m).
	_counter(Vector3(-15.0, 0.0, 1.0), 2.6, 0.8, 0.95, 0.0, Color(0.34, 0.33, 0.29), Color(0.48, 0.45, 0.38))
	_tbox(Color(0.14, 0.16, 0.18), Vector3(-15.0, 1.55, 1.45), Vector3(1.8, 0.9, 0.06), 0.0, "satin")
	_wall_sign("INFORMAÇÕES", Vector3(-15.0, 1.72, 1.48), 0.0, 1.4, Color(0.90, 0.86, 0.72), 44, 0.0034, Color(0.09, 0.11, 0.12))
	# Três bancos centrais (assentos em y=0,45 m).
	_station_bench(Vector3(-11.0, 0.0, 4.5), PI * 0.5, 2.0)
	_station_bench(Vector3(-11.0, 0.0, 6.5), PI * 0.5, 2.0)
	_station_bench(Vector3(-11.0, 0.0, 8.5), PI * 0.5, 2.0)
	# Balcão do quiosque (tampo em y=0,95 m) e balcão de achados e perdidos.
	_counter(Vector3(-16.5, 0.0, 10.0), 0.8, 2.0, 0.95, 0.0, Color(0.36, 0.34, 0.30), Color(0.50, 0.46, 0.38))
	_tbox(Color(0.34, 0.36, 0.38), Vector3(-16.5, 1.35, 10.6), Vector3(0.7, 0.55, 0.4), 0.0, "satin")
	_counter(Vector3(-12.0, 0.0, 12.0), 1.6, 0.75, 0.95, 0.0, Color(0.34, 0.33, 0.29), Color(0.48, 0.45, 0.38))
	# Carrinho de bagagem (tampo em y=0,8 m).
	_luggage_cart(Vector3(2.0, 0.0, 5.0), 0.4)
	# Cancelas de saída (três catracas) perto da rota B.
	for gx in [-7.4, -6.0, -4.6]:
		_tbox(Color(0.34, 0.36, 0.38), Vector3(gx, 0.55, 12.0), Vector3(0.22, 1.1, 0.9), 0.0, "satin")
		_tbox(Color(0.44, 0.46, 0.48), Vector3(gx, 1.13, 12.0), Vector3(0.26, 0.06, 0.96), 0.0, "satin")
		if gx < -6.0:
			_tbox(Color(0.30, 0.32, 0.34), Vector3(gx + 0.3, 0.9, 12.0), Vector3(0.5, 0.04, 0.04), 0.0, "satin")
		if gx > -6.0:
			_tbox(Color(0.30, 0.32, 0.34), Vector3(gx - 0.3, 0.9, 12.0), Vector3(0.5, 0.04, 0.04), 0.0, "satin")
	# Painel de partidas na parede oeste do saguão e placa da estação.
	_tbox(Color(0.10, 0.12, 0.14), Vector3(-19.88, 2.3, 6.0), Vector3(0.06, 0.9, 3.2), 0.0, "satin")
	_wall_sign("PARTIDAS  ·  ATRASADAS", Vector3(-19.84, 2.45, 6.0), 90.0, 2.4, Color(0.92, 0.74, 0.32), 40, 0.0034, Color(0.06, 0.08, 0.09), "emit_amber")
	_wall_sign("SAGUÃO", Vector3(-6.0, 3.0, 14.88), 180.0, 1.8, Color(0.86, 0.84, 0.78), 42, 0.0036)
	_wall_sign("SAÍDA B", Vector3(-8.4, 2.42, 14.82), 180.0, 0.82, Color(0.94, 0.98, 0.94), 40, 0.0040, Color(0.07, 0.09, 0.10), "emit_green")
	# Esconderijo: quiosque do saguão.
	_counter_hideout(Vector3(-14.0, 0.0, 12.0), 0.0, Color(0.42, 0.40, 0.36))


func _build_controle() -> void:
	_zone = "controle"
	# Mesa de controle (tampo em y=0,9 m) com painéis e monitores.
	_counter(Vector3(11.0, 0.0, 5.0), 2.6, 0.8, 0.9, 0.0, Color(0.28, 0.30, 0.32), Color(0.40, 0.42, 0.44))
	for mx in [9.8, 11.0, 12.2]:
		_tbox(Color(0.12, 0.14, 0.16), Vector3(mx, 1.2, 5.1), Vector3(0.56, 0.4, 0.06), 0.0, "satin")
		_box("emit_green" if mx < 12.0 else "emit_red", Vector3(mx, 1.22, 5.06), Vector3(0.46, 0.3, 0.02))
	_tbox(Color(0.20, 0.22, 0.24), Vector3(11.0, 0.94, 4.6), Vector3(2.2, 0.05, 0.3), 0.0, "satin")
	# Prateleira (tampo em y=1,2 m) e console de alavancas (tampo em y=0,95 m).
	_wall_shelf(Vector3(8.35, 0.0, 0.4), PI * 0.5, 1.6, 0.6, 1.2, [0.4, 0.8, 1.0], Color(0.36, 0.38, 0.40))
	_counter(Vector3(13.2, 0.0, -0.35), 1.2, 0.6, 0.95, 0.0, Color(0.28, 0.30, 0.32), Color(0.40, 0.42, 0.44))
	for lx in [12.8, 13.2, 13.6]:
		_tbox(Color(0.50, 0.44, 0.30), Vector3(lx, 1.05, -0.35), Vector3(0.05, 0.22, 0.05), 0.0, "satin")
		_tbox(Color(0.62, 0.24, 0.20), Vector3(lx, 1.18, -0.35), Vector3(0.1, 0.06, 0.1), 0.0, "flat")
	_wall_sign("SALA DE CONTROLE", Vector3(12.0, 2.66, -0.88), 180.0, 1.8, Color(0.86, 0.84, 0.78), 38, 0.0034)
	# Armário do vigia (cabinet) entreaberto com placa.
	_locker_bank(Vector3(15.0, 0.0, 1.5), PI)
	_tbox(Color(0.44, 0.46, 0.48), Vector3(15.0, 0.98, 1.25), Vector3(1.02, 1.74, 0.06), 0.0, "satin")
	_tbox(Color(0.12, 0.14, 0.16), Vector3(15.0, 1.1, 1.21), Vector3(0.5, 0.42, 0.03), 0.0, "flat")
	_wall_sign("ARMÁRIO DO VIGIA", Vector3(15.0, 2.4, 6.88), 180.0, 1.5, Color(0.92, 0.80, 0.42), 36, 0.0032)
	_locker_hideout(Vector3(15.0, 0.0, 5.6), 0.0, Color(0.32, 0.36, 0.40))


func _build_espera() -> void:
	_zone = "espera"
	_station_bench(Vector3(10.0, 0.0, 10.0), PI * 0.5, 2.2)
	_counter(Vector3(11.0, 0.0, 13.4), 1.6, 0.8, 0.78, 0.0, Color(0.34, 0.32, 0.28), Color(0.46, 0.43, 0.36))
	for cx in [10.4, 11.6]:
		_office_chair(Transform3D(Basis(Vector3.UP, 0.0), Vector3(cx, 0.0, 14.0)))
	_counter(Vector3(13.6, 0.0, 9.4), 1.2, 0.7, 0.9, 0.0, Color(0.34, 0.34, 0.32), Color(0.46, 0.46, 0.44))
	_tbox(Color(0.84, 0.84, 0.80), Vector3(13.6, 1.04, 9.4), Vector3(0.5, 0.26, 0.34), 0.0, "flat")
	_wall_sign("SALA DE ESPERA", Vector3(12.0, 2.5, 6.88), 0.0, 1.6, Color(0.84, 0.86, 0.84), 36, 0.0032)
	_wall_sign("ESPERA", Vector3(7.88, 2.5, 11.0), 90.0, 1.1, Color(0.84, 0.86, 0.84), 36, 0.0032)
	_shelf_hideout(Vector3(14.6, 0.0, 13.6), 0.0, Color(0.36, 0.34, 0.30))


func _build_tunel() -> void:
	_zone = "tunel"
	# Boca do túnel: arco de concreto com escurecimento progressivo (visual).
	_tbox(Color(0.26, 0.27, 0.27), Vector3(17.4, 1.85, 7.0), Vector3(0.5, 3.6, 4.4), 0.0, "satin")
	_tbox(Color(0.20, 0.21, 0.21), Vector3(26.8, 1.85, 7.0), Vector3(0.5, 3.6, 4.4), 0.0, "satin")
	# Trilho do túnel e detritos.
	_tbox(Color(0.30, 0.32, 0.34), Vector3(22.0, 0.05, 7.0), Vector3(11.0, 0.06, 0.08), 0.0, "satin")
	_tbox(Color(0.30, 0.32, 0.34), Vector3(22.0, 0.05, 8.44), Vector3(11.0, 0.06, 0.08), 0.0, "satin")
	_crate(Vector3(20.0, 0.0, 6.0), Vector3(0.95, 0.8, 0.95), 0.1)
	_crate(Vector3(24.0, 0.0, 2.0), Vector3(0.9, 0.6, 0.9), -0.2)
	_wall_shelf(Vector3(26.0, 0.0, 12.0), 0.0, 1.4, 0.55, 1.2, [0.4, 0.8, 1.0], Color(0.32, 0.34, 0.34))
	for i in 3:
		_tbox(Color(0.34, 0.28, 0.22), Vector3(20.3, 0.5, 9.2 + i * 0.5), Vector3(0.9, 0.5, 0.4), 0.25 * i, "flat")
	_wall_sign("TÚNEL  ·  SEM SAÍDA", Vector3(22.0, 2.6, 14.88), 180.0, 2.2, Color(0.86, 0.80, 0.66), 40, 0.0034)
	_wall_sign("SAÍDA D", Vector3(25.2, 2.42, 14.82), 180.0, 0.82, Color(0.94, 0.98, 0.94), 40, 0.0040, Color(0.07, 0.09, 0.10), "emit_green")
	_crate_hideout(Vector3(26.2, 0.0, 5.0))


func _build_estacao_signs() -> void:
	_zone = "placas"
	_wall_sign("ESTAÇÃO LINHA MORTA", Vector3(-6.0, 3.02, -4.9), 0.0, 3.2, Color(0.92, 0.86, 0.70), 44, 0.0038)


# ---------------------------------------------------------------------------
# Luzes
# ---------------------------------------------------------------------------

func _build_estacao_lights() -> void:
	var holder := Node3D.new()
	holder.name = "Lights"
	_root.add_child(holder)
	var cool := Color(0.84, 0.90, 1.0)
	var warm := Color(1.0, 0.86, 0.66)
	# Corredor central
	var cx := -24.0
	var ci := 1
	while cx <= 24.0:
		_omni(holder, "Luz_Corredor_%d" % ci, Vector3(cx, 3.15, -3.0), cool, 1.05, 8.5)
		cx += 6.0
		ci += 1
	# Saguão
	for sz in [1.0, 5.5, 10.0]:
		for sx in [-15.0, -9.0, -3.0, 3.0]:
			_omni(holder, "Luz_Saguao_%d_%d" % [int(sz), int(sx + 30.0)], Vector3(sx, 3.15, sz), warm, 1.15, 10.0)
	# Pátio de cargas (luz fria de vapor)
	_omni(holder, "Luz_Patio_1", Vector3(-22.0, 3.15, -10.0), Color(0.74, 0.82, 0.92), 1.1, 11.0)
	_omni(holder, "Luz_Patio_2", Vector3(-11.0, 3.15, -10.0), Color(0.74, 0.82, 0.92), 1.1, 11.0)
	# Plataforma (luz fria e fraca, com refletores)
	for px in [-3.0, 6.0, 15.0, 24.0]:
		_omni(holder, "Luz_Plat_%d" % int(px + 30.0), Vector3(px, 3.15, -8.4), Color(0.78, 0.86, 0.98), 1.2, 11.0)
	_omni(holder, "Luz_Plat_Trilho", Vector3(8.0, 3.15, -12.8), Color(0.62, 0.72, 0.86), 0.9, 10.0)
	_omni(holder, "Luz_Plat_Trilho2", Vector3(-2.0, 2.6, -13.1), Color(0.82, 0.78, 0.62), 0.55, 6.0)
	# Ala sul
	_omni(holder, "Luz_Bilheteria_1", Vector3(-24.0, 3.15, 1.0), warm, 1.1, 8.5)
	_omni(holder, "Luz_Bilheteria_2", Vector3(-24.0, 3.15, 5.0), warm, 1.0, 8.0)
	_omni(holder, "Luz_Banheiros_1", Vector3(-24.0, 3.15, 9.5), cool, 0.95, 8.0)
	_omni(holder, "Luz_Banheiros_2", Vector3(-24.0, 3.15, 12.5), cool, 0.95, 8.0)
	_omni(holder, "Luz_Controle_1", Vector3(10.5, 3.15, 1.0), Color(0.76, 0.92, 1.0), 1.2, 9.0)
	_omni(holder, "Luz_Controle_2", Vector3(13.5, 3.15, 4.5), Color(0.76, 0.92, 1.0), 1.1, 8.5)
	_omni(holder, "Luz_Espera_1", Vector3(10.5, 3.15, 9.5), warm, 1.05, 9.0)
	_omni(holder, "Luz_Espera_2", Vector3(13.0, 3.15, 12.5), warm, 1.0, 8.5)
	_omni(holder, "Luz_Tunel_1", Vector3(20.0, 3.15, 3.0), Color(0.56, 0.64, 0.74), 0.8, 9.0)
	_omni(holder, "Luz_Tunel_2", Vector3(24.0, 3.15, 9.0), Color(0.56, 0.64, 0.74), 0.75, 8.5)
	_omni(holder, "Luz_Tunel_3", Vector3(22.0, 3.15, 12.6), Color(0.56, 0.64, 0.74), 0.7, 8.0)
	# Emergências nas quatro saídas
	_omni(holder, "Emergencia_A", Vector3(26.9, 2.55, -10.0), Color(0.45, 0.92, 0.62), 0.42, 4.2)
	_omni(holder, "Emergencia_B", Vector3(-6.0, 2.55, 14.0), Color(0.45, 0.92, 0.62), 0.42, 4.2)
	_omni(holder, "Emergencia_C", Vector3(-18.0, 2.55, -14.0), Color(0.45, 0.92, 0.62), 0.38, 4.0)
	_omni(holder, "Emergencia_D", Vector3(22.0, 2.55, 14.0), Color(1.0, 0.42, 0.32), 0.34, 4.0)
