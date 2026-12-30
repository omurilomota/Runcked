extends RefCounted
## Construtor da cena da Escola Noturna (mapa "escola") — v0.7.0 "Escola Grande".
## Gera a árvore de nós visível (paredes, pisos, forros, portas dinâmicas,
## props em MultiMesh e luzes) tanto para o bake (tools/bake_escola.gd salva
## res://scenes/escola.tscn) quanto para uso em tempo de execução.
## Toda a colisão é lógica; aqui só existe geometria visual.

const SCENE_PATH := "res://scenes/escola.tscn"
const MAP_ID := "escola"

const SHADER_WALL := preload("res://scripts/world/shaders/escola_wall.gdshader")
const SHADER_FLOOR := preload("res://scripts/world/shaders/escola_floor.gdshader")
const SHADER_ROUTE_DOOR := preload("res://scripts/world/shaders/escola_route_door.gdshader")
const FONT_BOLD_PATH := "res://assets/fonts/ChakraPetch-Bold.ttf"

const CEIL_H := 3.2
const QUADRA_H := 5.8
const DOOR_H := 2.2
const GATE_H := 2.8
const INNER_T := 0.2
const OUTER_T := 0.3

# Portas do mapa (idênticas à especificação usada pelos dados do mapa).
const DOORS := [
	{"id": "porta_quadra", "x": -11.0, "z": -6.0, "w": 1.4, "h": DOOR_H, "axis": "z", "type": "normal"},
	{"id": "portao_quadra", "x": -23.0, "z": -5.0, "w": 3.0, "h": GATE_H, "axis": "z", "type": "crowbar"},
	{"id": "porta_refeitorio", "x": -6.0, "z": -8.0, "w": 2.0, "h": DOOR_H, "axis": "x", "type": "normal"},
	{"id": "porta_biblioteca", "x": 6.5, "z": -8.0, "w": 1.4, "h": DOOR_H, "axis": "x", "type": "normal"},
	{"id": "porta_laboratorio", "x": 17.5, "z": -8.0, "w": 1.4, "h": DOOR_H, "axis": "x", "type": "normal"},
	{"id": "porta_banheiro_m", "x": -2.0, "z": -4.0, "w": 1.2, "h": DOOR_H, "axis": "x", "type": "normal"},
	{"id": "porta_banheiro_f", "x": 2.0, "z": -4.0, "w": 1.2, "h": DOOR_H, "axis": "x", "type": "normal"},
	{"id": "porta_vestiario", "x": 6.5, "z": -4.0, "w": 1.3, "h": DOOR_H, "axis": "x", "type": "normal"},
	{"id": "porta_sala1", "x": 13.0, "z": 0.0, "w": 1.3, "h": DOOR_H, "axis": "z", "type": "normal"},
	{"id": "porta_sala2", "x": 9.0, "z": 9.5, "w": 1.3, "h": DOOR_H, "axis": "z", "type": "normal"},
	{"id": "porta_coord", "x": 13.0, "z": 9.5, "w": 1.3, "h": DOOR_H, "axis": "z", "type": "normal"},
	{"id": "janela_refeitorio", "x": -5.0, "z": -15.0, "w": 3.0, "h": GATE_H, "axis": "x", "type": "cutter"},
	{"id": "saida_incendio", "x": 23.0, "z": -6.0, "w": 3.0, "h": GATE_H, "axis": "z", "type": "key"},
	{"id": "portao_portaria", "x": -7.5, "z": 15.0, "w": 3.0, "h": GATE_H, "axis": "x", "type": "key"},
]

const ROUTE_KINDS := {
	"portao_portaria": 0,
	"portao_quadra": 1,
	"janela_refeitorio": 2,
	"saida_incendio": 3,
}
const ROUTE_PAINT := {
	"portao_portaria": Color(0.20, 0.34, 0.28),
	"portao_quadra": Color(0.30, 0.38, 0.48),
	"janela_refeitorio": Color(0.42, 0.46, 0.50),
	"saida_incendio": Color(0.52, 0.20, 0.18),
}

const COL_WOOD := Color(0.52, 0.45, 0.35)
const COL_WOOD_DARK := Color(0.33, 0.27, 0.19)
const COL_METAL := Color(0.22, 0.24, 0.27)
const COL_DOOR_BLUE := Color(0.32, 0.40, 0.48)
const COL_GREEN_SEAT := Color(0.27, 0.35, 0.33)
const COL_CHALK := Color(0.78, 0.80, 0.74, 0.85)
const BOOK_COLS := [Color(0.42, 0.30, 0.24), Color(0.26, 0.36, 0.40), Color(0.46, 0.42, 0.30), Color(0.34, 0.30, 0.38)]

const TINT_KEYS := ["flat", "satin"]
const SHADOW_KEYS := ["wall", "wall_quadra", "ceiling", "roof"]

static var _font_cache: Font = null

var _root: Node3D
var _mats: Dictionary = {}
var _meshes: Dictionary = {}
var _batches: Dictionary = {}
var _batch_order: Array = []
var _template_cache: Dictionary = {}
var _zone := "geral"
var _door_nodes: Dictionary = {}


# ---------------------------------------------------------------------------
# API estática
# ---------------------------------------------------------------------------

## Constrói a cena completa (não precisa de árvore/SceneTree).
static func build_scene() -> Node3D:
	var b = new()
	return b._build()

## Lê os nós dinâmicos de porta de uma instância de scenes/escola.tscn.
static func collect_door_nodes(scene_root: Node) -> Dictionary:
	var out := {}
	if scene_root == null:
		return out
	var doors_parent := scene_root.get_node_or_null("Doors")
	if doors_parent == null:
		return out
	for c in doors_parent.get_children():
		if not (c is Node3D) or not String(c.name).begins_with("Door_"):
			continue
		var did := String(c.name).substr(5)
		var hinge := c.get_node_or_null("Hinge")
		var leaf: MeshInstance3D = null
		var lock: MeshInstance3D = null
		if hinge != null:
			leaf = hinge.get_node_or_null("Leaf") as MeshInstance3D
			if leaf != null:
				lock = leaf.get_node_or_null("Lock") as MeshInstance3D
		out[did] = {
			"root": c, "hinge": hinge, "leaf": leaf, "lock": lock,
			"open": 0.0, "type": str(c.get_meta("type", "normal")),
		}
	return out

static func route_door_ids() -> Array:
	return ROUTE_KINDS.keys()


# ---------------------------------------------------------------------------
# Construção principal
# ---------------------------------------------------------------------------

func _build() -> Node3D:
	_root = Node3D.new()
	_root.name = "Escola"
	_root.set_meta("map_id", MAP_ID)
	_init_meshes()
	_init_materials()
	_build_environment()
	_build_architecture()
	_build_doors()
	_build_corridor()
	_build_refeitorio()
	_build_biblioteca()
	_build_laboratorio()
	_build_patio()
	_build_banheiros()
	_build_vestiario()
	_build_corredor_sul()
	_build_sala1()
	_build_sala2()
	_build_coordenacao()
	_build_portaria()
	_build_quadra()
	_build_lights()
	_commit()
	return _root


# ---------------------------------------------------------------------------
# Materiais, malhas e loteamento
# ---------------------------------------------------------------------------

func _std(color: Color, rough: float = 0.85, metallic: float = 0.0, emission: Color = Color(0, 0, 0), energy: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metallic
	if energy > 0.0:
		m.emission_enabled = true
		m.emission = emission
		m.emission_energy_multiplier = energy
	return m

func _tint_mat(rough: float, metallic: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color.WHITE
	m.vertex_color_use_as_albedo = true
	m.roughness = rough
	m.metallic = metallic
	return m

func _wall_mat(upper: Color, lower: Color, trim: Color, base: Color, band: float, wear: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER_WALL
	m.set_shader_parameter("upper_color", upper)
	m.set_shader_parameter("lower_color", lower)
	m.set_shader_parameter("trim_color", trim)
	m.set_shader_parameter("base_color", base)
	m.set_shader_parameter("band_height", band)
	m.set_shader_parameter("wear", wear)
	return m

func _floor_mat(a: Color, b: Color, tile: float, checker: float, joint: float, wear: float, speckle: float, gloss: float, x0: float, x1: float, z0: float, z1: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER_FLOOR
	m.set_shader_parameter("color_a", a)
	m.set_shader_parameter("color_b", b)
	m.set_shader_parameter("tile", tile)
	m.set_shader_parameter("checker", checker)
	m.set_shader_parameter("joint", joint)
	m.set_shader_parameter("wear", wear)
	m.set_shader_parameter("speckle", speckle)
	m.set_shader_parameter("gloss", gloss)
	m.set_shader_parameter("rect_center", Vector2((x0 + x1) * 0.5, (z0 + z1) * 0.5))
	m.set_shader_parameter("rect_half", Vector2((x1 - x0) * 0.5, (z1 - z0) * 0.5))
	return m

func _init_meshes() -> void:
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	_meshes["box"] = box
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.0
	cyl.bottom_radius = 1.0
	cyl.height = 1.0
	cyl.radial_segments = 14
	cyl.rings = 1
	_meshes["cyl"] = cyl
	var cyl_lo := CylinderMesh.new()
	cyl_lo.top_radius = 1.0
	cyl_lo.bottom_radius = 1.0
	cyl_lo.height = 1.0
	cyl_lo.radial_segments = 8
	cyl_lo.rings = 1
	_meshes["cyl_lo"] = cyl_lo
	var cone := CylinderMesh.new()
	cone.top_radius = 0.07
	cone.bottom_radius = 0.5
	cone.height = 1.0
	cone.radial_segments = 10
	cone.rings = 1
	_meshes["cone"] = cone
	var sph := SphereMesh.new()
	sph.radius = 0.5
	sph.height = 1.0
	sph.radial_segments = 12
	sph.rings = 6
	_meshes["sphere"] = sph
	var ring := TorusMesh.new()
	ring.inner_radius = 0.476
	ring.outer_radius = 0.5
	ring.rings = 28
	ring.ring_segments = 4
	_meshes["ring"] = ring

func _init_materials() -> void:
	_mats["wall"] = _wall_mat(
		Color(0.72, 0.71, 0.66), Color(0.29, 0.35, 0.31), Color(0.17, 0.22, 0.19),
		Color(0.09, 0.10, 0.10), 1.10, 0.45)
	_mats["wall_quadra"] = _wall_mat(
		Color(0.66, 0.66, 0.62), Color(0.30, 0.33, 0.31), Color(0.17, 0.20, 0.19),
		Color(0.09, 0.10, 0.10), 1.55, 0.55)
	_mats["ceiling"] = _std(Color(0.60, 0.60, 0.56), 0.95)
	_mats["roof"] = _std(Color(0.13, 0.14, 0.16), 0.92)

	_mats["floor_quadra"] = _floor_mat(Color(0.25, 0.31, 0.29), Color(0.27, 0.32, 0.30), 4.0, 0.0, 0.12, 0.55, 0.22, 0.50, -23.0, -11.0, -15.0, 15.0)
	_mats["floor_refeitorio"] = _floor_mat(Color(0.37, 0.37, 0.35), Color(0.42, 0.41, 0.38), 1.6, 0.0, 0.35, 0.45, 0.34, 0.36, -11.0, 1.0, -15.0, -8.0)
	_mats["floor_biblioteca"] = _floor_mat(Color(0.36, 0.31, 0.25), Color(0.44, 0.37, 0.29), 1.2, 0.0, 0.35, 0.42, 0.26, 0.34, 1.0, 12.0, -15.0, -8.0)
	_mats["floor_laboratorio"] = _floor_mat(Color(0.32, 0.36, 0.37), Color(0.42, 0.46, 0.46), 0.9, 1.0, 0.50, 0.40, 0.10, 0.46, 12.0, 23.0, -15.0, -8.0)
	_mats["floor_corredor"] = _floor_mat(Color(0.30, 0.35, 0.32), Color(0.48, 0.48, 0.42), 0.45, 1.0, 0.55, 0.45, 0.08, 0.42, -11.0, 23.0, -8.0, -4.0)
	_mats["floor_patio"] = _floor_mat(Color(0.33, 0.34, 0.32), Color(0.40, 0.40, 0.37), 0.8, 0.0, 0.40, 0.50, 0.20, 0.38, -11.0, -4.0, -4.0, 4.0)
	_mats["floor_banheiro_m"] = _floor_mat(Color(0.34, 0.38, 0.40), Color(0.42, 0.46, 0.48), 0.40, 1.0, 0.60, 0.45, 0.06, 0.50, -4.0, 0.0, -4.0, 4.0)
	_mats["floor_banheiro_f"] = _floor_mat(Color(0.38, 0.36, 0.40), Color(0.46, 0.44, 0.48), 0.40, 1.0, 0.60, 0.45, 0.06, 0.50, 0.0, 4.0, -4.0, 4.0)
	_mats["floor_vestiario"] = _floor_mat(Color(0.33, 0.35, 0.34), Color(0.40, 0.42, 0.40), 0.60, 0.0, 0.45, 0.50, 0.12, 0.42, 4.0, 9.0, -4.0, 4.0)
	_mats["floor_corredor_sul"] = _floor_mat(Color(0.30, 0.35, 0.32), Color(0.48, 0.48, 0.42), 0.45, 1.0, 0.55, 0.45, 0.08, 0.42, 9.0, 13.0, -4.0, 15.0)
	_mats["floor_sala1"] = _floor_mat(Color(0.40, 0.40, 0.35), Color(0.57, 0.54, 0.46), 0.45, 1.0, 0.55, 0.38, 0.08, 0.44, 13.0, 23.0, -4.0, 4.0)
	_mats["floor_sala2"] = _floor_mat(Color(0.40, 0.40, 0.35), Color(0.57, 0.54, 0.46), 0.45, 1.0, 0.55, 0.38, 0.08, 0.44, -4.0, 9.0, 4.0, 15.0)
	_mats["floor_coord"] = _floor_mat(Color(0.37, 0.37, 0.33), Color(0.52, 0.50, 0.43), 0.45, 1.0, 0.55, 0.35, 0.08, 0.44, 13.0, 23.0, 4.0, 15.0)
	_mats["floor_portaria"] = _floor_mat(Color(0.34, 0.35, 0.34), Color(0.40, 0.41, 0.39), 1.2, 0.0, 0.35, 0.55, 0.30, 0.40, -11.0, -4.0, 4.0, 15.0)

	_mats["flat"] = _tint_mat(0.86)
	_mats["satin"] = _tint_mat(0.46, 0.35)
	_mats["emit"] = _std(Color(0.88, 0.93, 1.0), 0.4, 0.0, Color(0.86, 0.92, 1.0), 1.9)
	_mats["emit_green"] = _std(Color(0.38, 0.90, 0.55), 0.45, 0.0, Color(0.28, 0.86, 0.48), 1.15)
	_mats["emit_red"] = _std(Color(0.92, 0.30, 0.24), 0.45, 0.0, Color(0.90, 0.20, 0.14), 1.25)
	_mats["emit_amber"] = _std(Color(0.95, 0.72, 0.24), 0.45, 0.0, Color(0.95, 0.66, 0.18), 1.15)
	_mats["glass_night"] = _std(Color(0.10, 0.14, 0.22), 0.25, 0.2, Color(0.24, 0.32, 0.50), 0.55)

	_mats["door_leaf"] = _std(COL_DOOR_BLUE, 0.56, 0.18, Color(0.30, 0.38, 0.46), 0.03)
	_mats["door_metal"] = _std(Color(0.50, 0.54, 0.58), 0.38, 0.65)
	_mats["lock"] = _std(Color(0.84, 0.70, 0.34), 0.38, 0.5, Color(0.84, 0.70, 0.34), 0.32)
	_mats["stripe"] = _std(Color(0.80, 0.82, 0.84), 0.35, 0.15, Color(0.78, 0.82, 0.86), 0.38)

func _route_door_mat(d: Dictionary) -> ShaderMaterial:
	var did := str(d["id"])
	var w: float = d["w"]
	var h: float = d["h"]
	var m := ShaderMaterial.new()
	m.shader = SHADER_ROUTE_DOOR
	m.set_shader_parameter("paint_color", ROUTE_PAINT.get(did, Color(0.35, 0.40, 0.45)))
	m.set_shader_parameter("door_size", Vector2(w - 0.06, h - 0.04))
	m.set_shader_parameter("kind", int(ROUTE_KINDS.get(did, 0)))
	m.set_shader_parameter("wear", 0.52)
	m.set_shader_parameter("emission_boost", 0.12)
	return m

func _push(mesh_key: String, mat_key: String, xf: Transform3D, color: Color = Color.WHITE) -> void:
	var key := _zone + "|" + mesh_key + "|" + mat_key
	if not _batches.has(key):
		_batches[key] = {"zone": _zone, "mesh": mesh_key, "mat": mat_key, "xf": [], "col": []}
		_batch_order.append(key)
	_batches[key]["xf"].append(xf)
	_batches[key]["col"].append(color)

func _box(mat_key: String, center: Vector3, size: Vector3, yaw: float = 0.0, color: Color = Color.WHITE) -> void:
	_push("box", mat_key, Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(size), center), color)

func _rbox(mat_key: String, center: Vector3, size: Vector3, euler: Vector3, color: Color = Color.WHITE) -> void:
	_push("box", mat_key, Transform3D(Basis.from_euler(euler) * Basis.from_scale(size), center), color)

func _tbox(color: Color, center: Vector3, size: Vector3, yaw: float = 0.0, finish: String = "flat") -> void:
	_box(finish, center, size, yaw, color)

func _tint_local(fr: Transform3D, color: Color, center: Vector3, size: Vector3, finish: String = "flat", rot: Vector3 = Vector3.ZERO) -> void:
	_push("box", finish, fr * Transform3D(Basis.from_euler(rot) * Basis.from_scale(size), center), color)

func _tcyl(color: Color, center: Vector3, radius: float, height: float, finish: String = "flat", rot: Vector3 = Vector3.ZERO, lo: bool = true) -> void:
	_push("cyl_lo" if lo else "cyl", finish, Transform3D(Basis.from_euler(rot) * Basis.from_scale(Vector3(radius, height, radius)), center), color)

func _tsphere(color: Color, center: Vector3, radius: float) -> void:
	_push("sphere", "flat", Transform3D(Basis.from_scale(Vector3.ONE * radius * 2.0), center), color)

func _tring(color: Color, center: Vector3, radius: float, thick_y: float = 0.02) -> void:
	_push("ring", "flat", Transform3D(Basis.from_scale(Vector3(radius * 2.0, thick_y, radius * 2.0)), center), color)

func _wall(mat_key: String, x0: float, x1: float, z0: float, z1: float, y0: float, y1: float) -> void:
	_box(mat_key, Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5, (z0 + z1) * 0.5), Vector3(x1 - x0, y1 - y0, z1 - z0))

func _ceil(x0: float, x1: float, z0: float, z1: float, y: float = CEIL_H, thick: float = 0.1, mat_key: String = "ceiling") -> void:
	_box(mat_key, Vector3((x0 + x1) * 0.5, y + thick * 0.5, (z0 + z1) * 0.5), Vector3(x1 - x0, thick, z1 - z0))

## Parede visual ao longo de x (mesma assinatura de map_build.wall_x).
## Vão: [g0, g1] usa gap_top; [g0, g1, topo] sobrescreve (topo >= y1 = sem verga).
func _vwall_x(z: float, x0: float, x1: float, gaps: Array, y0: float, y1: float, gap_top: float = DOOR_H, mat_key: String = "wall", thick: float = INNER_T) -> void:
	var cur := x0
	var sorted := gaps.duplicate()
	sorted.sort_custom(func(a, b): return float(a[0]) < float(b[0]))
	for g in sorted:
		var g0: float = g[0]
		var g1: float = g[1]
		var top: float = gap_top if g.size() < 3 else float(g[2])
		if g0 > cur + 0.01:
			_wall(mat_key, cur, minf(g0, x1), z - thick * 0.5, z + thick * 0.5, y0, y1)
		if top < y1 - 0.01:
			_wall(mat_key, maxf(g0, x0), minf(g1, x1), z - thick * 0.5, z + thick * 0.5, maxf(top, y0), y1)
		cur = maxf(cur, g1)
	if cur < x1 - 0.01:
		_wall(mat_key, cur, x1, z - thick * 0.5, z + thick * 0.5, y0, y1)

## Parede visual ao longo de z (mesma assinatura de map_build.wall_z).
func _vwall_z(x: float, z0: float, z1: float, gaps: Array, y0: float, y1: float, gap_top: float = DOOR_H, mat_key: String = "wall", thick: float = INNER_T) -> void:
	var cur := z0
	var sorted := gaps.duplicate()
	sorted.sort_custom(func(a, b): return float(a[0]) < float(b[0]))
	for g in sorted:
		var g0: float = g[0]
		var g1: float = g[1]
		var top: float = gap_top if g.size() < 3 else float(g[2])
		if g0 > cur + 0.01:
			_wall(mat_key, x - thick * 0.5, x + thick * 0.5, cur, minf(g0, z1), y0, y1)
		if top < y1 - 0.01:
			_wall(mat_key, x - thick * 0.5, x + thick * 0.5, maxf(g0, z0), minf(g1, z1), maxf(top, y0), y1)
		cur = maxf(cur, g1)
	if cur < z1 - 0.01:
		_wall(mat_key, x - thick * 0.5, x + thick * 0.5, cur, z1, y0, y1)

func _font() -> Font:
	if _font_cache == null and ResourceLoader.exists(FONT_BOLD_PATH):
		var f = load(FONT_BOLD_PATH)
		if f is Font:
			_font_cache = f
	return _font_cache

func _template_arrays(mesh_key: String) -> Array:
	# Arrays da malha primitiva (em cache) para fundir instâncias em ArrayMesh.
	if _template_cache.has(mesh_key):
		return _template_cache[mesh_key]
	var mesh: PrimitiveMesh = _meshes[mesh_key]
	var arr: Array = mesh.get_mesh_arrays()
	_template_cache[mesh_key] = arr
	return arr

func _commit() -> void:
	# Funde toda a geometria estática de cada (zona, material) numa única
	# ArrayMesh com cores por vértice nos materiais tingidos: poucas chamadas
	# de desenho, cena compacta e sem dependência de buffers de MultiMesh
	# (que o renderizador dummy descarta no bake headless).
	var holder := Node3D.new()
	holder.name = "Details"
	_root.add_child(holder)
	var groups := {}
	var group_order: Array = []
	for key in _batch_order:
		var b: Dictionary = _batches[key]
		if not _mats.has(b["mat"]) or not _meshes.has(b["mesh"]):
			continue
		var gkey: String = b["zone"] + "|" + b["mat"]
		if not groups.has(gkey):
			groups[gkey] = {"zone": b["zone"], "mat": b["mat"], "parts": []}
			group_order.append(gkey)
		groups[gkey]["parts"].append(b)
	for gkey in group_order:
		var g: Dictionary = groups[gkey]
		var mat_key: String = g["mat"]
		var tinted := TINT_KEYS.has(mat_key)
		var am := ArrayMesh.new()
		for b in g["parts"]:
			var arr: Array = _template_arrays(b["mesh"])
			var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
			var idxs: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
			var xf: Array = b["xf"]
			var cols: Array = b["col"]
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			var base := 0
			for i in xf.size():
				var t: Transform3D = xf[i]
				var nb := t.basis.inverse().transposed()
				var col_lin: Color = (cols[i] as Color) if tinted else Color.WHITE
				for vi in vs.size():
					st.set_normal((nb * ns[vi]).normalized())
					if tinted:
						st.set_color(col_lin)
					st.add_vertex(t * vs[vi])
				for ii in idxs.size():
					st.add_index(base + idxs[ii])
				base += vs.size()
			am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, st.commit_to_arrays())
		var mi := MeshInstance3D.new()
		mi.name = "%s_%s" % [g["zone"], mat_key]
		mi.mesh = am
		mi.material_override = _mats[mat_key]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if SHADOW_KEYS.has(mat_key) else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(mi)


# ---------------------------------------------------------------------------
# Ambiente e luzes
# ---------------------------------------------------------------------------

func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.008, 0.010, 0.016)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.16, 0.19, 0.26)
	env.ambient_light_energy = 0.42
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.06
	env.tonemap_white = 1.3
	env.glow_enabled = true
	env.glow_intensity = 0.12
	env.glow_strength = 0.75
	env.glow_bloom = 0.02
	env.glow_hdr_threshold = 1.12
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	env.fog_enabled = true
	env.fog_light_color = Color(0.06, 0.075, 0.10)
	env.fog_light_energy = 0.7
	env.fog_density = 0.006
	env.fog_sky_affect = 0.0
	env.adjustment_enabled = true
	env.adjustment_brightness = 1.0
	env.adjustment_contrast = 1.04
	env.adjustment_saturation = 0.92
	var we := WorldEnvironment.new()
	we.name = "Environment"
	we.environment = env
	_root.add_child(we)

func _omni(parent: Node3D, light_name: String, pos: Vector3, color: Color, energy: float, rng: float, attenuation: float = 1.05) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.name = light_name
	l.position = pos
	l.light_color = color
	l.light_energy = energy
	l.omni_range = rng
	l.omni_attenuation = attenuation
	l.shadow_enabled = false
	l.light_specular = 0.25
	parent.add_child(l)
	return l

func _build_lights() -> void:
	var holder := Node3D.new()
	holder.name = "Lights"
	_root.add_child(holder)
	var cool := Color(0.86, 0.92, 1.0)
	# Corredor principal, refeitório, biblioteca, laboratório e salas.
	_omni(holder, "Luz_Corredor_1", Vector3(-6.5, 2.94, -6.0), cool, 1.15, 9.0)
	_omni(holder, "Luz_Corredor_2", Vector3(0.5, 2.94, -6.0), cool, 1.15, 9.0)
	_omni(holder, "Luz_Corredor_3", Vector3(8.5, 2.94, -6.0), cool, 1.15, 9.0)
	_omni(holder, "Luz_Corredor_4", Vector3(16.5, 2.94, -6.0), cool, 1.15, 9.0)
	_omni(holder, "Luz_Refeitorio_1", Vector3(-8.0, 2.94, -11.5), cool, 1.2, 9.0)
	_omni(holder, "Luz_Refeitorio_2", Vector3(-2.5, 2.94, -11.5), cool, 1.2, 9.0)
	_omni(holder, "Luz_Biblioteca", Vector3(6.2, 2.94, -11.5), cool, 1.2, 10.0)
	_omni(holder, "Luz_Laboratorio", Vector3(17.5, 2.94, -11.5), cool, 1.2, 10.0)
	_omni(holder, "Luz_Patio", Vector3(-7.5, 2.94, 0.0), cool, 1.1, 8.0)
	_omni(holder, "Luz_BanheiroM", Vector3(-2.0, 2.94, 0.0), cool, 1.0, 7.0)
	_omni(holder, "Luz_BanheiroF", Vector3(2.0, 2.94, 0.0), cool, 1.0, 7.0)
	_omni(holder, "Luz_Vestiario", Vector3(6.5, 2.94, 0.0), cool, 1.05, 7.5)
	_omni(holder, "Luz_CorredorSul_1", Vector3(11.0, 2.94, 1.0), cool, 1.1, 8.0)
	_omni(holder, "Luz_CorredorSul_2", Vector3(11.0, 2.94, 10.0), cool, 1.1, 8.0)
	_omni(holder, "Luz_Sala1", Vector3(18.0, 2.94, 0.0), cool, 1.15, 9.0)
	_omni(holder, "Luz_Sala2_1", Vector3(2.5, 2.94, 7.0), cool, 1.15, 9.0)
	_omni(holder, "Luz_Sala2_2", Vector3(2.5, 2.94, 12.0), cool, 1.15, 9.0)
	_omni(holder, "Luz_Coordenacao_1", Vector3(16.5, 2.94, 7.5), cool, 1.15, 9.0)
	_omni(holder, "Luz_Coordenacao_2", Vector3(18.5, 2.94, 12.0), cool, 1.0, 8.5)
	_omni(holder, "Luz_Portaria_1", Vector3(-7.5, 2.94, 6.5), cool, 1.1, 8.0)
	_omni(holder, "Luz_Portaria_2", Vector3(-7.5, 2.94, 11.5), cool, 1.1, 8.0)
	# Quadra: refletores altos pendurados nas treliças.
	_omni(holder, "Luz_Quadra_1", Vector3(-17.0, 4.85, -9.0), cool, 1.55, 15.0, 0.95)
	_omni(holder, "Luz_Quadra_2", Vector3(-17.0, 4.85, 0.0), cool, 1.3, 14.0, 0.95)
	_omni(holder, "Luz_Quadra_3", Vector3(-17.0, 4.85, 9.0), cool, 1.55, 15.0, 0.95)
	# Luzes fracas de emergência nas saídas.
	_omni(holder, "Emergencia_Portaria", Vector3(-7.5, 2.55, 14.4), Color(0.45, 0.92, 0.62), 0.42, 4.2)
	_omni(holder, "Emergencia_Quadra", Vector3(-22.4, 2.55, -5.0), Color(0.45, 0.92, 0.62), 0.38, 4.0)
	_omni(holder, "Emergencia_Janela", Vector3(-5.0, 2.55, -14.4), Color(0.45, 0.92, 0.62), 0.34, 3.6)
	_omni(holder, "Emergencia_SaidaIncendio", Vector3(22.4, 2.6, -6.0), Color(1.0, 0.36, 0.30), 0.3, 3.6)
	# Luar fraco entrando pelas janelas altas das salas.
	_omni(holder, "Luar_Sala1", Vector3(22.3, 2.55, 0.0), Color(0.55, 0.66, 0.92), 0.42, 5.6)
	_omni(holder, "Luar_Sala2", Vector3(2.5, 2.55, 14.3), Color(0.55, 0.66, 0.92), 0.42, 5.6)


# ---------------------------------------------------------------------------
# Arquitetura: pisos, paredes, forros e grades de teto
# ---------------------------------------------------------------------------

func _build_architecture() -> void:
	# ---------------- Quadra coberta (x -23..-11) ----------------
	_zone = "quadra"
	_box("floor_quadra", Vector3(-17.0, -0.04, 0.0), Vector3(12.0, 0.08, 30.0))
	_ceil(-23.0, -11.0, -15.0, 15.0, QUADRA_H, 0.2, "roof")
	_vwall_z(-23.0, -15.15, 15.15, [[-6.5, -3.5]], 0.0, QUADRA_H, GATE_H, "wall_quadra", OUTER_T)
	_vwall_x(-15.0, -23.15, -11.0, [], 0.0, QUADRA_H, GATE_H, "wall_quadra", OUTER_T)
	_vwall_x(15.0, -23.15, -11.0, [], 0.0, QUADRA_H, GATE_H, "wall_quadra", OUTER_T)
	_vwall_z(-11.0, -15.0, 15.0, [[-6.7, -5.3]], 0.0, QUADRA_H, DOOR_H, "wall", INNER_T)

	# ---------------- Refeitório (x -11..1, z -15..-8) ----------------
	_zone = "refeitorio"
	_box("floor_refeitorio", Vector3(-5.0, -0.04, -11.5), Vector3(12.0, 0.08, 7.0))
	_ceil(-11.0, 1.0, -15.0, -8.0)
	# Parede externa norte do prédio (janela do refeitório é a rota C).
	_vwall_x(-15.0, -11.0, 23.0, [[-6.5, -3.5]], 0.0, QUADRA_H, GATE_H, "wall", OUTER_T)
	_vwall_z(1.0, -15.0, -8.0, [], 0.0, CEIL_H, DOOR_H, "wall", INNER_T)

	# ---------------- Biblioteca (x 1..12, z -15..-8) ----------------
	_zone = "biblioteca"
	_box("floor_biblioteca", Vector3(6.5, -0.04, -11.5), Vector3(11.0, 0.08, 7.0))
	_ceil(1.0, 12.0, -15.0, -8.0)
	_vwall_z(12.0, -15.0, -8.0, [], 0.0, CEIL_H, DOOR_H, "wall", INNER_T)

	# ---------------- Laboratório (x 12..23, z -15..-8) ----------------
	_zone = "laboratorio"
	_box("floor_laboratorio", Vector3(17.5, -0.04, -11.5), Vector3(11.0, 0.08, 7.0))
	_ceil(12.0, 23.0, -15.0, -8.0)
	# Parede externa leste do prédio (saída de incêndio é a rota D, no corredor).
	_vwall_z(23.0, -15.0, 15.0, [[-7.5, -4.5]], 0.0, QUADRA_H, GATE_H, "wall", OUTER_T)

	# ---------------- Corredor principal (x -11..23, z -8..-4) ----------------
	_zone = "corredor"
	_box("floor_corredor", Vector3(6.0, -0.04, -6.0), Vector3(34.0, 0.08, 4.0))
	_ceil(-11.0, 23.0, -8.0, -4.0)
	# Parede norte do corredor: portas do refeitório, biblioteca e laboratório.
	_vwall_x(-8.0, -11.0, 23.0, [[-7.0, -5.0], [5.8, 7.2], [16.8, 18.2]], 0.0, CEIL_H, DOOR_H, "wall", INNER_T)

	# ---------------- Pátio coberto (x -11..-4, z -4..4) ----------------
	_zone = "patio"
	_box("floor_patio", Vector3(-7.5, -0.04, 0.0), Vector3(7.0, 0.08, 8.0))
	_ceil(-11.0, -4.0, -4.0, 4.0)
	# Parede sul do corredor no trecho do pátio (arco de 2,6 m de altura).
	_vwall_x(-4.0, -11.0, -4.0, [[-9.5, -6.5, 2.6]], 0.0, CEIL_H, DOOR_H, "wall", INNER_T)
	_vwall_z(-4.0, -4.0, 4.0, [], 0.0, CEIL_H, DOOR_H, "wall", INNER_T)
	# Arco do pátio para a portaria (parede z=4, x -11..-4).
	_vwall_x(4.0, -11.0, -4.0, [[-9.5, -6.5, 2.6]], 0.0, CEIL_H, DOOR_H, "wall", INNER_T)

	# ---------------- Banheiro masculino (x -4..0, z -4..4) ----------------
	_zone = "banheiro_m"
	_box("floor_banheiro_m", Vector3(-2.0, -0.04, 0.0), Vector3(4.0, 0.08, 8.0))
	_ceil(-4.0, 0.0, -4.0, 4.0)
	_vwall_x(-4.0, -4.0, 0.0, [[-2.6, -1.4]], 0.0, CEIL_H, DOOR_H, "wall", INNER_T)
	_vwall_z(0.0, -4.0, 4.0, [], 0.0, CEIL_H, DOOR_H, "wall", INNER_T)

	# ---------------- Banheiro feminino (x 0..4, z -4..4) ----------------
	_zone = "banheiro_f"
	_box("floor_banheiro_f", Vector3(2.0, -0.04, 0.0), Vector3(4.0, 0.08, 8.0))
	_ceil(0.0, 4.0, -4.0, 4.0)
	_vwall_x(-4.0, 0.0, 4.0, [[1.4, 2.6]], 0.0, CEIL_H, DOOR_H, "wall", INNER_T)
	_vwall_z(4.0, -4.0, 4.0, [], 0.0, CEIL_H, DOOR_H, "wall", INNER_T)

	# ---------------- Vestiário (x 4..9, z -4..4) ----------------
	_zone = "vestiario"
	_box("floor_vestiario", Vector3(6.5, -0.04, 0.0), Vector3(5.0, 0.08, 8.0))
	_ceil(4.0, 9.0, -4.0, 4.0)
	_vwall_x(-4.0, 4.0, 9.0, [[5.85, 7.15]], 0.0, CEIL_H, DOOR_H, "wall", INNER_T)
	_vwall_z(9.0, -4.0, 15.0, [[8.85, 10.15]], 0.0, CEIL_H, DOOR_H, "wall", INNER_T)

	# ---------------- Corredor sul (x 9..13, z -4..15) ----------------
	_zone = "corredor_sul"
	_box("floor_corredor_sul", Vector3(11.0, -0.04, 5.5), Vector3(4.0, 0.08, 19.0))
	_ceil(9.0, 13.0, -4.0, 15.0)
	# Parede sul do corredor principal no trecho aberto para o corredor sul e na sala 1.
	_vwall_x(-4.0, 9.0, 23.0, [[9.2, 12.8, 99.0]], 0.0, CEIL_H, DOOR_H, "wall", INNER_T)
	# Parede z=4 do trecho do corredor sul (vão aberto) e da sala 1 (sem porta).
	_vwall_x(4.0, 9.0, 23.0, [[9.0, 13.0, 99.0]], 0.0, CEIL_H, DOOR_H, "wall", INNER_T)
	_vwall_x(4.0, -4.0, 9.0, [], 0.0, CEIL_H, DOOR_H, "wall", INNER_T)
	_vwall_z(13.0, -4.0, 15.0, [[-0.65, 0.65], [8.85, 10.15]], 0.0, CEIL_H, DOOR_H, "wall", INNER_T)

	# ---------------- Sala 1 (x 13..23, z -4..4) ----------------
	_zone = "sala1"
	_box("floor_sala1", Vector3(18.0, -0.04, 0.0), Vector3(10.0, 0.08, 8.0))
	_ceil(13.0, 23.0, -4.0, 4.0)

	# ---------------- Coordenação (x 13..23, z 4..15) ----------------
	_zone = "coord"
	_box("floor_coord", Vector3(18.0, -0.04, 9.5), Vector3(10.0, 0.08, 11.0))
	_ceil(13.0, 23.0, 4.0, 15.0)
	# Parede externa sul do prédio (portão da portaria é a rota A).
	_vwall_x(15.0, -11.0, 23.0, [[-9.0, -6.0]], 0.0, QUADRA_H, GATE_H, "wall", OUTER_T)

	# ---------------- Sala 2 (x -4..9, z 4..15) ----------------
	_zone = "sala2"
	_box("floor_sala2", Vector3(2.5, -0.04, 9.5), Vector3(13.0, 0.08, 11.0))
	_ceil(-4.0, 9.0, 4.0, 15.0)

	# ---------------- Portaria (x -11..-4, z 4..15) ----------------
	_zone = "portaria"
	_box("floor_portaria", Vector3(-7.5, -0.04, 9.5), Vector3(7.0, 0.08, 11.0))
	_ceil(-11.0, -4.0, 4.0, 15.0)

	_build_ceiling_grid()


func _build_ceiling_grid() -> void:
	# Grade do forro suspenso (perfis T a cada 1,2 m) no prédio (x -11..23, z -15..15).
	_zone = "forro"
	var x := -11.0 + 1.2
	while x < 23.0:
		_tbox(Color(0.40, 0.41, 0.41), Vector3(x, 3.185, 0.0), Vector3(0.035, 0.03, 30.0), 0.0, "flat")
		x += 1.2
	var z := -15.0 + 1.2
	while z < 15.0:
		_tbox(Color(0.40, 0.41, 0.41), Vector3(6.0, 3.185, z), Vector3(34.0, 0.03, 0.035), 0.0, "flat")
		z += 1.2


func _fixture(x: float, z: float, along_x: bool = true, y: float = 3.16) -> void:
	var sx := 1.24 if along_x else 0.64
	var sz := 0.64 if along_x else 1.24
	_tbox(Color(0.34, 0.36, 0.38), Vector3(x, y + 0.022, z), Vector3(sx, 0.045, sz), 0.0, "satin")
	_box("emit", Vector3(x, y - 0.012, z), Vector3(sx - 0.16, 0.03, sz - 0.16))

func _high_bay(x: float, z: float, y: float = 5.0) -> void:
	_tbox(Color(0.20, 0.22, 0.24), Vector3(x, y + 0.16, z), Vector3(0.5, 0.12, 0.5), 0.0, "satin")
	_tcyl(Color(0.22, 0.24, 0.26), Vector3(x, y + 0.62, z), 0.018, 0.85, "satin")
	_tcyl(Color(0.34, 0.36, 0.38), Vector3(x, y + 0.06, z), 0.34, 0.12, "satin", Vector3.ZERO, false)
	_push("cyl", "emit", Transform3D(Basis.from_scale(Vector3(0.26, 0.04, 0.26)), Vector3(x, y - 0.01, z)))


# ---------------------------------------------------------------------------
# Portas dinâmicas (contrato de game_view)
# ---------------------------------------------------------------------------

func _build_doors() -> void:
	_zone = "portas"
	var doors_node := Node3D.new()
	doors_node.name = "Doors"
	_root.add_child(doors_node)
	for d in DOORS:
		var did := str(d["id"])
		var w: float = d["w"]
		var h: float = d["h"]
		var dtype := str(d["type"])
		var is_route := ROUTE_KINDS.has(did)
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
			leaf.material_override = _route_door_mat(d)
			if int(ROUTE_KINDS[did]) != 2:
				var strip := MeshInstance3D.new()
				strip.name = "TypeStrip"
				var sm := BoxMesh.new()
				sm.size = Vector3(w - 0.34, 0.065, thick + 0.02)
				strip.mesh = sm
				strip.material_override = _mats["stripe"]
				strip.position = Vector3(0.0, (h - 0.04) * 0.5 - 0.2, 0.0)
				strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				leaf.add_child(strip)
			_build_route_frame(d)
		else:
			leaf.material_override = _mats["door_leaf"]
			_build_door_trim(d, leaf, w, h, thick)
			_build_interior_frame(d)

		_door_nodes[did] = {"root": droot, "hinge": hinge, "leaf": leaf, "lock": lock, "open": 0.0, "type": dtype}


func _build_door_trim(d: Dictionary, leaf: MeshInstance3D, w: float, h: float, thick: float) -> void:
	# Chapa de pontapé e puxador (filhos da folha; acompanham a abertura).
	var kick := MeshInstance3D.new()
	kick.name = "KickPlate"
	var km := BoxMesh.new()
	km.size = Vector3(w - 0.22, 0.2, thick + 0.012)
	kick.mesh = km
	kick.material_override = _mats["door_metal"]
	kick.position = Vector3(0.0, -(h - 0.04) * 0.5 + 0.16, 0.0)
	kick.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	leaf.add_child(kick)
	if str(d["id"]) == "porta_refeitorio":
		var seam := MeshInstance3D.new()
		seam.name = "CenterSeam"
		var sm := BoxMesh.new()
		sm.size = Vector3(0.035, h - 0.14, thick + 0.014)
		seam.mesh = sm
		seam.material_override = _mats["door_metal"]
		seam.position = Vector3(0.0, 0.0, 0.0)
		seam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		leaf.add_child(seam)
	var handle := MeshInstance3D.new()
	handle.name = "Handle"
	var hm := BoxMesh.new()
	hm.size = Vector3(0.13, 0.032, thick + 0.14)
	handle.mesh = hm
	handle.material_override = _mats["door_metal"]
	handle.position = Vector3((w - 0.06) * 0.5 - 0.2, -0.1, 0.0)
	handle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	leaf.add_child(handle)

func _build_interior_frame(d: Dictionary) -> void:
	# Marco da porta embutido no lote "portas" (estático, fora da folha).
	var prev := _zone
	_zone = "portas"
	var x: float = d["x"]
	var z: float = d["z"]
	var w: float = d["w"]
	var h: float = d["h"]
	var col := Color(0.20, 0.25, 0.30)
	if d["axis"] == "x":
		_tbox(col, Vector3(x - w * 0.5 - 0.035, (h + 0.02) * 0.5, z), Vector3(0.07, h + 0.02, 0.26), 0.0, "satin")
		_tbox(col, Vector3(x + w * 0.5 + 0.035, (h + 0.02) * 0.5, z), Vector3(0.07, h + 0.02, 0.26), 0.0, "satin")
		_tbox(col, Vector3(x, h + 0.035, z), Vector3(w + 0.14, 0.07, 0.26), 0.0, "satin")
	else:
		_tbox(col, Vector3(x, (h + 0.02) * 0.5, z - w * 0.5 - 0.035), Vector3(0.26, h + 0.02, 0.07), 0.0, "satin")
		_tbox(col, Vector3(x, (h + 0.02) * 0.5, z + w * 0.5 + 0.035), Vector3(0.26, h + 0.02, 0.07), 0.0, "satin")
		_tbox(col, Vector3(x, h + 0.035, z), Vector3(0.26, 0.07, w + 0.14), 0.0, "satin")
	_zone = prev

func _build_route_frame(d: Dictionary) -> void:
	var prev := _zone
	var did := str(d["id"])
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
	else:
		_tbox(col, Vector3(x, (h + 0.05) * 0.5, z - w * 0.5 - 0.06), Vector3(0.36, h + 0.1, 0.12), 0.0, "satin")
		_tbox(col, Vector3(x, (h + 0.05) * 0.5, z + w * 0.5 + 0.06), Vector3(0.36, h + 0.1, 0.12), 0.0, "satin")
		_tbox(col, Vector3(x, h + 0.06, z), Vector3(0.36, 0.12, w + 0.24), 0.0, "satin")
	# Batente inferior (trilho) para os portões de chapa.
	if did == "portao_portaria" or did == "portao_quadra":
		if d["axis"] == "x":
			_tbox(Color(0.15, 0.17, 0.19), Vector3(x, 0.025, z), Vector3(w, 0.05, 0.14), 0.0, "satin")
		else:
			_tbox(Color(0.15, 0.17, 0.19), Vector3(x, 0.025, z), Vector3(0.14, 0.05, w), 0.0, "satin")
	_zone = prev


# ---------------------------------------------------------------------------
# Helpers de mobiliário
# ---------------------------------------------------------------------------

func _wall_sign(text: String, pos: Vector3, yaw_deg: float, width: float, text_color: Color = Color(0.86, 0.87, 0.84), font_size: int = 46, pixel: float = 0.0042, plate_col: Color = Color(0.07, 0.09, 0.10), emit_key: String = "") -> void:
	var yaw := deg_to_rad(yaw_deg)
	var fwd := Vector3(sin(yaw), 0.0, cos(yaw))
	var h := width * 0.30
	if emit_key != "":
		_push("box", emit_key, Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3(width, h, 0.035)), pos - fwd * 0.018))
	else:
		_tint_local(Transform3D(Basis(Vector3.UP, yaw), pos - fwd * 0.015), plate_col, Vector3.ZERO, Vector3(width, h, 0.03), "satin")
	var lbl := Label3D.new()
	lbl.text = text
	var f := _font()
	if f != null:
		lbl.font = f
	lbl.font_size = font_size
	lbl.pixel_size = pixel
	lbl.modulate = text_color
	lbl.outline_size = 0
	lbl.shaded = false
	lbl.double_sided = false
	lbl.position = pos + fwd * 0.004
	lbl.rotation.y = yaw
	_root.add_child(lbl)

func _notice_board(center: Vector3, yaw: float, w: float = 1.4, h: float = 0.9) -> void:
	var fr := Transform3D(Basis(Vector3.UP, yaw), center)
	_tint_local(fr, Color(0.36, 0.29, 0.20), Vector3(0, 0, 0), Vector3(w, h, 0.04), "flat")
	_tint_local(fr, Color(0.44, 0.36, 0.25), Vector3(0, 0, 0.022), Vector3(w - 0.1, h - 0.1, 0.02), "flat")
	var papers := [
		[-w * 0.30, h * 0.16, 0.20, 0.27, Color(0.78, 0.77, 0.72)],
		[-w * 0.06, -h * 0.06, 0.24, 0.30, Color(0.72, 0.72, 0.66)],
		[w * 0.17, h * 0.14, 0.18, 0.24, Color(0.78, 0.74, 0.56)],
		[w * 0.32, -h * 0.12, 0.18, 0.22, Color(0.66, 0.72, 0.76)],
		[-w * 0.31, -h * 0.28, 0.16, 0.12, Color(0.74, 0.64, 0.56)],
	]
	for p in papers:
		_tint_local(fr, p[4], Vector3(p[0], p[1], 0.036), Vector3(p[2], p[3], 0.012), "flat")

func _clock(center: Vector3, yaw: float) -> void:
	var fr := Transform3D(Basis(Vector3.UP, yaw), center)
	var rot := Basis.from_euler(Vector3(PI * 0.5, 0, 0))
	_push("cyl", "satin", fr * Transform3D(rot * Basis.from_scale(Vector3(0.21, 0.04, 0.21)), Vector3.ZERO), Color(0.13, 0.15, 0.17))
	_push("cyl", "flat", fr * Transform3D(rot * Basis.from_scale(Vector3(0.185, 0.05, 0.185)), Vector3(0, 0, 0.0)), Color(0.76, 0.75, 0.69))
	_tint_local(fr, Color(0.08, 0.08, 0.09), Vector3(0, 0.05, 0.027), Vector3(0.018, 0.12, 0.008), "flat")
	_tint_local(fr, Color(0.08, 0.08, 0.09), Vector3(0.045, 0.0, 0.027), Vector3(0.10, 0.016, 0.008), "flat")
	_tint_local(fr, Color(0.08, 0.08, 0.09), Vector3(0, 0, 0.03), Vector3(0.03, 0.03, 0.012), "flat")

func _extinguisher(pos: Vector3, yaw: float = 0.0) -> void:
	var fr := Transform3D(Basis(Vector3.UP, yaw), pos)
	_tint_local(fr, Color(0.12, 0.13, 0.14), Vector3(0, 0.06, 0.03), Vector3(0.14, 0.05, 0.06), "satin")
	_push("cyl_lo", "flat", fr * Transform3D(Basis.from_scale(Vector3(0.072, 0.44, 0.072)), Vector3(0, 0, 0.085)), Color(0.60, 0.16, 0.13))
	_tint_local(fr, Color(0.12, 0.13, 0.14), Vector3(0, 0.25, 0.085), Vector3(0.05, 0.09, 0.05), "satin")
	_tint_local(fr, Color(0.10, 0.10, 0.11), Vector3(0.0, 0.3, 0.12), Vector3(0.03, 0.03, 0.15), "satin")

func _student_desk(center: Vector3, yaw: float) -> void:
	var fr := Transform3D(Basis(Vector3.UP, yaw), center)
	_tint_local(fr, COL_WOOD, Vector3(0, 0.74, 0), Vector3(0.64, 0.035, 0.46), "flat")
	_tint_local(fr, COL_WOOD_DARK, Vector3(0, 0.67, 0.02), Vector3(0.5, 0.08, 0.32), "flat")
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_tint_local(fr, COL_METAL, Vector3(sx * 0.27, 0.36, sz * 0.19), Vector3(0.032, 0.72, 0.032), "satin")
	var cf := fr * Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.46))
	_tint_local(cf, COL_GREEN_SEAT, Vector3(0, 0.44, 0), Vector3(0.4, 0.03, 0.38), "flat")
	_tint_local(cf, COL_GREEN_SEAT, Vector3(0, 0.68, -0.19), Vector3(0.4, 0.32, 0.03), "flat")
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_tint_local(cf, COL_METAL, Vector3(sx * 0.17, 0.22, sz * 0.16), Vector3(0.026, 0.44, 0.026), "satin")

func _teacher_desk(center: Vector3, yaw: float) -> void:
	var fr := Transform3D(Basis(Vector3.UP, yaw), center)
	_tint_local(fr, Color(0.42, 0.35, 0.26), Vector3(0, 0.76, 0), Vector3(1.5, 0.045, 0.65), "flat")
	_tint_local(fr, Color(0.30, 0.26, 0.20), Vector3(0, 0.72, 0), Vector3(1.4, 0.07, 0.56), "flat")
	for sx in [-1.0, 1.0]:
		_tint_local(fr, COL_METAL, Vector3(sx * 0.66, 0.38, 0), Vector3(0.06, 0.76, 0.52), "satin")
	_tint_local(fr, Color(0.42, 0.30, 0.24), Vector3(-0.38, 0.80, 0.05), Vector3(0.26, 0.035, 0.19), "flat")
	_tint_local(fr, Color(0.28, 0.36, 0.44), Vector3(-0.36, 0.835, 0.03), Vector3(0.24, 0.03, 0.18), "flat")
	_tint_local(fr, Color(0.18, 0.20, 0.22), Vector3(0.34, 0.79, -0.08), Vector3(0.22, 0.02, 0.09), "flat")
	var cf := fr * Transform3D(Basis.IDENTITY, Vector3(0, 0, -0.55))
	_tint_local(cf, COL_GREEN_SEAT, Vector3(0, 0.46, 0), Vector3(0.44, 0.035, 0.42), "flat")
	_tint_local(cf, COL_GREEN_SEAT, Vector3(0, 0.72, -0.2), Vector3(0.44, 0.36, 0.035), "flat")
	_tint_local(cf, COL_METAL, Vector3(0, 0.22, 0), Vector3(0.34, 0.44, 0.34), "satin")

func _office_chair(fr: Transform3D) -> void:
	_tint_local(fr, Color(0.16, 0.18, 0.20), Vector3(0, 0.05, 0), Vector3(0.5, 0.05, 0.5), "satin")
	_tint_local(fr, COL_METAL, Vector3(0, 0.26, 0), Vector3(0.07, 0.42, 0.07), "satin")
	_tint_local(fr, Color(0.24, 0.29, 0.34), Vector3(0, 0.5, 0), Vector3(0.46, 0.08, 0.44), "flat")
	_tint_local(fr, Color(0.24, 0.29, 0.34), Vector3(0, 0.78, -0.21), Vector3(0.44, 0.46, 0.06), "flat")

func _blackboard(center: Vector3, yaw: float, width: float, text: String) -> void:
	var fr := Transform3D(Basis(Vector3.UP, yaw), center)
	_tint_local(fr, Color(0.36, 0.29, 0.20), Vector3(0, 0, 0), Vector3(width + 0.12, 1.34, 0.05), "flat")
	_tint_local(fr, Color(0.055, 0.095, 0.08), Vector3(0, 0, 0.028), Vector3(width, 1.22, 0.03), "flat")
	_tint_local(fr, Color(0.30, 0.24, 0.17), Vector3(0, -0.71, 0.10), Vector3(width + 0.06, 0.05, 0.14), "flat")
	_tint_local(fr, Color(0.82, 0.82, 0.78), Vector3(-0.5, -0.675, 0.12), Vector3(0.08, 0.02, 0.02), "flat")
	_tint_local(fr, Color(0.82, 0.82, 0.78), Vector3(0.35, -0.675, 0.13), Vector3(0.06, 0.02, 0.02), "flat")
	_tint_local(fr, Color(0.25, 0.22, 0.20), Vector3(width * 0.36, -0.67, 0.12), Vector3(0.14, 0.05, 0.06), "flat")
	var lbl := Label3D.new()
	lbl.text = text
	var f := _font()
	if f != null:
		lbl.font = f
	lbl.font_size = 40
	lbl.pixel_size = 0.0036
	lbl.modulate = COL_CHALK
	lbl.outline_size = 0
	lbl.shaded = false
	lbl.double_sided = false
	lbl.transform = fr * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.2, 0.055))
	_root.add_child(lbl)

func _locker_bank(center: Vector3, yaw: float) -> void:
	# Armário com frestas de ventilação (vãos escuros entre as ripas).
	var fr := Transform3D(Basis(Vector3.UP, yaw), center)
	var body := Color(0.30, 0.38, 0.44)
	_tint_local(fr, Color(0.18, 0.22, 0.26), Vector3(0, 0.94, -0.02), Vector3(1.1, 1.88, 0.42), "satin")
	_tint_local(fr, Color(0.20, 0.25, 0.29), Vector3(0, 1.885, 0), Vector3(1.12, 0.035, 0.5), "satin")
	var n := 3
	var w := 1.08 / n
	for i in n:
		var x := -0.54 + w * (i + 0.5)
		_tint_local(fr, body, Vector3(x, 0.95, 0.005), Vector3(w - 0.025, 1.78, 0.47), "satin")
		for vy in [0.34, 1.58]:
			# Fresta: reentrância escura com ripas inclinadas por cima.
			_tint_local(fr, Color(0.035, 0.045, 0.055), Vector3(x, vy + 0.075, 0.243), Vector3(w - 0.17, 0.2, 0.014), "flat")
			for k in 4:
				_tint_local(fr, body.lightened(0.08), Vector3(x, vy + k * 0.045 + 0.02, 0.252), Vector3(w - 0.17, 0.024, 0.014), "satin")
		_tint_local(fr, Color(0.15, 0.17, 0.19), Vector3(x + w * 0.3, 1.12, 0.25), Vector3(0.022, 0.12, 0.02), "satin")

func _shelf_unit(center: Vector3, yaw: float, w: float, d: float, h: float, board_ys: Array, col: Color, books: bool = false) -> void:
	# Estante/prateleira: costas, laterais, teto, base e prateleiras nas alturas dadas.
	var fr := Transform3D(Basis(Vector3.UP, yaw), center)
	_tint_local(fr, col.darkened(0.25), Vector3(0, h * 0.5, -d * 0.5 + 0.02), Vector3(w, h, 0.04), "flat")
	for sx in [-1.0, 1.0]:
		_tint_local(fr, col, Vector3(sx * (w * 0.5 - 0.025), h * 0.5, 0), Vector3(0.05, h, d), "flat")
	_tint_local(fr, col, Vector3(0, h - 0.025, 0), Vector3(w, 0.05, d), "flat")
	_tint_local(fr, col, Vector3(0, 0.04, 0), Vector3(w, 0.08, d), "flat")
	for by in board_ys:
		_tint_local(fr, col.darkened(0.12), Vector3(0, float(by), 0), Vector3(w - 0.06, 0.035, d - 0.02), "flat")
	if books and board_ys.size() > 0:
		var n := int((w - 0.16) / 0.15)
		for bi in n:
			var bx := -(w - 0.16) * 0.5 + 0.07 + bi * 0.15
			var bh := 0.20 + 0.06 * float((bi * 7) % 3)
			var row: float = float(board_ys[(bi * 5) % board_ys.size()])
			_tint_local(fr, BOOK_COLS[bi % BOOK_COLS.size()], Vector3(bx, row + 0.018 + bh * 0.5, 0.02), Vector3(0.10, bh, d * 0.55), "flat")

func _simple_table(center: Vector3, yaw: float, w: float, d: float, top_y: float, col: Color) -> void:
	var fr := Transform3D(Basis(Vector3.UP, yaw), center)
	_tint_local(fr, col, Vector3(0, top_y - 0.025, 0), Vector3(w, 0.05, d), "flat")
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_tint_local(fr, COL_METAL, Vector3(sx * (w * 0.5 - 0.1), (top_y - 0.05) * 0.5, sz * (d * 0.5 - 0.08)), Vector3(0.05, top_y - 0.05, 0.05), "satin")

func _long_table(center: Vector3, w: float = 2.4, d: float = 0.8) -> void:
	# Mesa longa do refeitório: tampo em y=0,79 m e bancos dos dois lados.
	var fr := Transform3D(Basis.IDENTITY, center)
	_tint_local(fr, Color(0.52, 0.49, 0.42), Vector3(0, 0.765, 0), Vector3(w, 0.05, d), "flat")
	for sx in [-1.0, 1.0]:
		_tint_local(fr, COL_METAL, Vector3(sx * (w * 0.5 - 0.2), 0.37, 0), Vector3(0.06, 0.74, d - 0.22), "satin")
	for sz in [-1.0, 1.0]:
		_tint_local(fr, Color(0.33, 0.40, 0.42), Vector3(0, 0.45, sz * (d * 0.5 + 0.28)), Vector3(w, 0.045, 0.28), "flat")
		for sx in [-1.0, 1.0]:
			_tint_local(fr, COL_METAL, Vector3(sx * (w * 0.5 - 0.25), 0.22, sz * (d * 0.5 + 0.28)), Vector3(0.05, 0.44, 0.22), "satin")

func _bench(fr: Transform3D, length: float, col: Color, backrest: bool = true) -> void:
	_tint_local(fr, col, Vector3(0, 0.43, 0), Vector3(length, 0.05, 0.36), "flat")
	if backrest:
		_tint_local(fr, col, Vector3(0, 0.74, -0.19), Vector3(length, 0.42, 0.04), "flat")
	for sz in [-0.12, 0.12]:
		_tint_local(fr, COL_METAL, Vector3(-length * 0.5 + 0.15, 0.21, sz), Vector3(0.05, 0.42, 0.05), "satin")
		_tint_local(fr, COL_METAL, Vector3(length * 0.5 - 0.15, 0.21, sz), Vector3(0.05, 0.42, 0.05), "satin")

func _door_plant(pos: Vector3, scale_f: float = 1.0) -> void:
	_tint_local(Transform3D(Basis.IDENTITY, pos), Color(0.30, 0.22, 0.17), Vector3(0, 0.22 * scale_f, 0), Vector3(0.36, 0.44, 0.36) * scale_f, "flat")
	for li in 5:
		var ang := li * 1.256
		_tint_local(Transform3D(Basis.IDENTITY, pos), Color(0.16, 0.27, 0.18), Vector3(cos(ang) * 0.16, 0.7, sin(ang) * 0.16) * scale_f, Vector3(0.14, 0.56, 0.14) * scale_f, "flat", Vector3(sin(ang) * 0.4, ang, cos(ang) * 0.4))

func _high_window_east(zone: String, zc: float, yc: float = 2.35, width: float = 1.9, height: float = 0.8, blinds: bool = true) -> void:
	# Janela alta na parede leste (x=23) com vidro noturno, caixilho e persiana.
	_zone = zone
	var x := 22.955
	_tbox(Color(0.10, 0.14, 0.22), Vector3(x + 0.02, yc, zc), Vector3(0.03, height, width), 0.0, "flat")
	_box("glass_night", Vector3(x, yc, zc), Vector3(0.035, height - 0.06, width - 0.06))
	_tbox(Color(0.17, 0.19, 0.21), Vector3(x - 0.01, yc + height * 0.5 + 0.02, zc), Vector3(0.08, 0.06, width + 0.14), 0.0, "satin")
	_tbox(Color(0.17, 0.19, 0.21), Vector3(x - 0.01, yc - height * 0.5 - 0.02, zc), Vector3(0.10, 0.06, width + 0.14), 0.0, "satin")
	for sz in [-1.0, 1.0]:
		_tbox(Color(0.17, 0.19, 0.21), Vector3(x - 0.01, yc, zc + sz * (width * 0.5 + 0.02)), Vector3(0.08, height + 0.04, 0.06), 0.0, "satin")
	_tbox(Color(0.17, 0.19, 0.21), Vector3(x - 0.02, yc, zc), Vector3(0.05, height, 0.045), 0.0, "satin")
	if blinds:
		for i in 6:
			_tbox(Color(0.53, 0.54, 0.52), Vector3(x - 0.055, yc + height * 0.5 - 0.08 - i * 0.062, zc), Vector3(0.02, 0.045, width - 0.12), 0.0, "flat")

func _high_window_south(zone: String, xc: float, yc: float = 2.35, width: float = 1.9, height: float = 0.8) -> void:
	# Janela alta na parede sul (z=15) com vidro noturno e caixilho.
	_zone = zone
	var z := 14.955
	_tbox(Color(0.10, 0.14, 0.22), Vector3(xc, yc, z + 0.02), Vector3(width, height, 0.03), 0.0, "flat")
	_box("glass_night", Vector3(xc, yc, z), Vector3(width - 0.06, height - 0.06, 0.035))
	_tbox(Color(0.17, 0.19, 0.21), Vector3(xc, yc + height * 0.5 + 0.02, z - 0.01), Vector3(width + 0.14, 0.06, 0.08), 0.0, "satin")
	_tbox(Color(0.17, 0.19, 0.21), Vector3(xc, yc - height * 0.5 - 0.02, z - 0.01), Vector3(width + 0.14, 0.06, 0.10), 0.0, "satin")
	for sx in [-1.0, 1.0]:
		_tbox(Color(0.17, 0.19, 0.21), Vector3(xc + sx * (width * 0.5 + 0.02), yc, z - 0.01), Vector3(0.06, height + 0.04, 0.08), 0.0, "satin")
	_tbox(Color(0.17, 0.19, 0.21), Vector3(xc, yc, z - 0.02), Vector3(0.045, height, 0.05), 0.0, "satin")
	for i in 6:
		_tbox(Color(0.53, 0.54, 0.52), Vector3(xc, yc + height * 0.5 - 0.08 - i * 0.062, z - 0.055), Vector3(width - 0.12, 0.045, 0.02), 0.0, "flat")

func _high_window_west(zc: float, yc: float = 4.1, width: float = 2.2, height: float = 1.1) -> void:
	_zone = "quadra"
	var x := -22.955
	_tbox(Color(0.10, 0.14, 0.22), Vector3(x - 0.02, yc, zc), Vector3(0.03, height, width), 0.0, "flat")
	_box("glass_night", Vector3(x, yc, zc), Vector3(0.035, height - 0.08, width - 0.08))
	_tbox(Color(0.15, 0.17, 0.19), Vector3(x + 0.01, yc + height * 0.5 + 0.03, zc), Vector3(0.09, 0.07, width + 0.16), 0.0, "satin")
	_tbox(Color(0.15, 0.17, 0.19), Vector3(x + 0.01, yc - height * 0.5 - 0.03, zc), Vector3(0.11, 0.07, width + 0.16), 0.0, "satin")
	for sz in [-1.0, 1.0]:
		_tbox(Color(0.15, 0.17, 0.19), Vector3(x + 0.01, yc, zc + sz * (width * 0.5 + 0.03)), Vector3(0.09, height + 0.06, 0.07), 0.0, "satin")
	_tbox(Color(0.15, 0.17, 0.19), Vector3(x + 0.02, yc, zc - width * 0.17), Vector3(0.05, height, 0.05), 0.0, "satin")
	_tbox(Color(0.15, 0.17, 0.19), Vector3(x + 0.02, yc, zc + width * 0.17), Vector3(0.05, height, 0.05), 0.0, "satin")
	for i in 4:
		_tbox(Color(0.50, 0.51, 0.50), Vector3(x + 0.055, yc + height * 0.5 - 0.08 - i * 0.065, zc), Vector3(0.02, 0.045, width - 0.12), 0.0, "flat")


# ---------------------------------------------------------------------------
# Salas por ambiente
# ---------------------------------------------------------------------------

func _build_corridor() -> void:
	_zone = "corredor"
	# Corredor principal (x -11..23, z -8..-4): luminárias a cada ~6 m.
	for x in [-7.5, -1.5, 4.5, 10.5, 16.5]:
		_fixture(x, -6.0, true)
	# Quadro de energia na parede norte (z=-8) com conduíte e letreiro.
	_breaker(12.0, -8.0)
	_wall_sign("QUADRO DE ENERGIA", Vector3(11.78, 2.42, -7.885), 0.0, 1.0, Color(0.92, 0.84, 0.56), 28, 0.0032, Color(0.10, 0.10, 0.09))
	# Armários-esconderijo no corredor.
	_locker_bank(Vector3(8.0, 0.0, -7.67), 0.0)
	_locker_bank(Vector3(20.5, 0.0, -7.67), 0.0)
	# Quadro de avisos, relógio, extintor e placas de ambiente no lado do corredor.
	_notice_board(Vector3(-9.2, 1.65, -7.875), 0.0, 1.8, 1.0)
	_clock(Vector3(14.6, 2.45, -7.875), 0.0)
	_extinguisher(Vector3(-10.84, 1.05, -4.6), PI * 0.5)
	_wall_sign("REFEITÓRIO", Vector3(-3.4, 2.5, -7.875), 0.0, 1.2, Color(0.84, 0.85, 0.82), 38, 0.0034)
	_wall_sign("BIBLIOTECA", Vector3(9.6, 2.5, -7.875), 0.0, 1.2, Color(0.84, 0.85, 0.82), 38, 0.0034)
	_wall_sign("LABORATÓRIO", Vector3(20.2, 2.5, -7.875), 0.0, 1.35, Color(0.84, 0.85, 0.82), 38, 0.0034)
	_wall_sign("QUADRA", Vector3(-10.875, 2.55, -7.1), 90.0, 0.9, Color(0.84, 0.85, 0.82), 40, 0.0036)
	_wall_sign("PÁTIO", Vector3(-8.0, 2.62, -4.115), 180.0, 0.85, Color(0.84, 0.85, 0.82), 40, 0.0036)
	_wall_sign("BANHEIRO M", Vector3(-2.0, 2.58, -4.115), 180.0, 1.05, Color(0.84, 0.85, 0.82), 36, 0.0034)
	_wall_sign("BANHEIRO F", Vector3(2.0, 2.58, -4.115), 180.0, 1.05, Color(0.84, 0.85, 0.82), 36, 0.0034)
	_wall_sign("VESTIÁRIO", Vector3(6.5, 2.58, -4.115), 180.0, 1.15, Color(0.84, 0.85, 0.82), 38, 0.0034)
	_wall_sign("CORREDOR SUL", Vector3(11.0, 2.66, -4.115), 180.0, 1.45, Color(0.84, 0.85, 0.82), 36, 0.0034)
	# Saída D (saída de incêndio) — placa vermelha ao lado do portão, na parede leste.
	_wall_sign("SAÍDA", Vector3(22.825, 2.42, -8.0), -90.0, 0.78, Color(0.96, 0.93, 0.91), 40, 0.0040, Color(0.07, 0.09, 0.10), "emit_red")
	# Balde e placa de piso molhado no lado sul do corredor.
	_tcyl(Color(0.58, 0.48, 0.20), Vector3(15.2, 0.17, -4.55), 0.19, 0.34)
	_tint_local(Transform3D(Basis.IDENTITY, Vector3(15.2, 0.36, -4.55)), Color(0.30, 0.32, 0.34), Vector3(0, 0, 0.03), Vector3(0.3, 0.05, 0.22), "satin")
	_tint_local(Transform3D(Basis.IDENTITY, Vector3(15.2, 0.36, -4.55)), Color(0.55, 0.47, 0.32), Vector3(0.05, 0.62, -0.04), Vector3(0.028, 1.25, 0.028), "flat", Vector3(0.12, 0, 0.2))
	var wf := Transform3D(Basis(Vector3.UP, 0.35), Vector3(14.7, 0.0, -4.58))
	_tint_local(wf, Color(0.64, 0.54, 0.20), Vector3(0, 0.3, 0.06), Vector3(0.3, 0.58, 0.025), "flat", Vector3(-0.3, 0, 0))
	_tint_local(wf, Color(0.64, 0.54, 0.20), Vector3(0, 0.3, -0.06), Vector3(0.3, 0.58, 0.025), "flat", Vector3(0.3, 0, 0))

func _breaker(x: float, z: float) -> void:
	# Quadro de energia na parede do corredor (face sul da parede z=-8, y=1,1..2,0).
	var fr := Transform3D(Basis.IDENTITY, Vector3(x, 0.0, z + 0.1))
	_tint_local(fr, Color(0.22, 0.25, 0.28), Vector3(0, 1.55, 0.07), Vector3(0.72, 0.92, 0.14), "satin")
	_tint_local(fr, Color(0.36, 0.40, 0.44), Vector3(0, 1.55, 0.145), Vector3(0.64, 0.84, 0.02), "satin")
	# Alavanca geral (ligada), placa de alerta e sinaleiro.
	_tint_local(fr, Color(0.10, 0.11, 0.12), Vector3(-0.15, 1.74, 0.15), Vector3(0.12, 0.24, 0.03), "flat")
	_tint_local(fr, Color(0.84, 0.68, 0.20), Vector3(-0.15, 1.80, 0.17), Vector3(0.055, 0.14, 0.05), "satin")
	_tint_local(fr, Color(0.86, 0.72, 0.26), Vector3(0.12, 1.62, 0.16), Vector3(0.26, 0.30, 0.012), "flat")
	_tint_local(fr, Color(0.12, 0.12, 0.13), Vector3(0.12, 1.66, 0.166), Vector3(0.06, 0.16, 0.012), "flat")
	_tint_local(fr, Color(0.12, 0.12, 0.13), Vector3(0.06, 1.58, 0.166), Vector3(0.16, 0.04, 0.012), "flat")
	_push("box", "emit_amber", Transform3D(Basis.from_scale(Vector3(0.07, 0.07, 0.04)), Vector3(x + 0.24, 1.9, z + 0.27)))
	# Conduíte subindo pela parede até o forro (pela direita do quadro).
	_tint_local(fr, Color(0.26, 0.29, 0.31), Vector3(0.44, 2.6, 0.04), Vector3(0.06, 1.1, 0.06), "satin")
	_tint_local(fr, Color(0.26, 0.29, 0.31), Vector3(0.36, 2.02, 0.04), Vector3(0.22, 0.06, 0.06), "satin")

func _build_refeitorio() -> void:
	_zone = "refeitorio"
	for x in [-8.5, -4.5, -0.5]:
		_fixture(x, -11.5, true)
	# Balcão de servir na parede norte (oeste da janela-rota C): tampo em y=0,90 m.
	var cf := Transform3D(Basis.IDENTITY, Vector3(-8.85, 0.0, -14.225))
	_tint_local(cf, Color(0.34, 0.38, 0.36), Vector3(0, 0.42, 0), Vector3(3.3, 0.84, 0.75), "flat")
	_tint_local(cf, Color(0.62, 0.63, 0.61), Vector3(0, 0.875, 0), Vector3(3.4, 0.05, 0.85), "satin")
	_tint_local(cf, Color(0.56, 0.62, 0.64), Vector3(0, 1.36, 0.3), Vector3(3.1, 0.42, 0.025), "flat")
	for sx in [-1.0, 1.0]:
		_tint_local(cf, Color(0.24, 0.26, 0.28), Vector3(sx * 1.53, 1.36, 0.3), Vector3(0.05, 0.44, 0.05), "satin")
	# Passa-pratos (vão escuro com moldura metálica) acima do balcão.
	_tint_local(Transform3D(Basis.IDENTITY, Vector3(-9.4, 1.86, -14.875)), Color(0.025, 0.03, 0.035), Vector3.ZERO, Vector3(2.0, 0.62, 0.04), "flat")
	_tint_local(Transform3D(Basis.IDENTITY, Vector3(-9.4, 1.86, -14.86)), Color(0.30, 0.33, 0.35), Vector3(0, 0.34, 0), Vector3(2.12, 0.06, 0.06), "satin")
	_tint_local(Transform3D(Basis.IDENTITY, Vector3(-9.4, 1.86, -14.86)), Color(0.30, 0.33, 0.35), Vector3(0, -0.34, 0), Vector3(2.12, 0.06, 0.06), "satin")
	for sx in [-1.0, 1.0]:
		_tint_local(Transform3D(Basis.IDENTITY, Vector3(-9.4, 1.86, -14.86)), Color(0.30, 0.33, 0.35), Vector3(sx * 1.02, 0, 0), Vector3(0.06, 0.72, 0.06), "satin")
	# Mesas longas com bancos (tampos em y=0,79 m).
	_long_table(Vector3(-6.5, 0.0, -11.2))
	_long_table(Vector3(-2.5, 0.0, -11.2))
	# Prateleira de apoio na parede sul (y=1,2 m).
	_shelf_unit(Vector3(-9.8, 0.0, -8.7), PI, 1.2, 0.5, 1.9, [0.4, 0.8, 1.2, 1.6], Color(0.40, 0.34, 0.26), true)
	# Mesa deitada de lado (esconderijo) + banco caído.
	_overturned_table(Vector3(-8.5, 0.0, -9.0))
	_tint_local(Transform3D(Basis.from_euler(Vector3(0, 0.5, PI * 0.5)), Vector3(0.4, 0.16, -9.6)), Color(0.32, 0.39, 0.41), Vector3.ZERO, Vector3(1.9, 0.045, 0.28), "flat")
	# Lixeiras.
	for bx in [-10.4, 0.3]:
		_tcyl(Color(0.20, 0.24, 0.26), Vector3(bx, 0.29, -10.0), 0.2, 0.58, "satin")
	# Quadro de avisos, relógio, extintor e placas.
	_notice_board(Vector3(-2.6, 1.7, -8.125), PI, 1.5, 0.95)
	_clock(Vector3(-0.4, 2.45, -8.125), PI)
	_extinguisher(Vector3(0.84, 1.05, -13.6), -PI * 0.5)
	_wall_sign("REFEITÓRIO", Vector3(-4.0, 2.72, -8.13), 180.0, 1.7, Color(0.84, 0.85, 0.82), 44, 0.0038)
	_wall_sign("CARDÁPIO", Vector3(-9.4, 2.72, -14.875), 0.0, 1.0, Color(0.86, 0.82, 0.66), 36, 0.0034, Color(0.10, 0.10, 0.09))
	_wall_sign("SAÍDA", Vector3(-2.4, 2.42, -14.875), 0.0, 0.78, Color(0.94, 0.98, 0.94), 40, 0.0040, Color(0.07, 0.09, 0.10), "emit_green")

func _overturned_table(center: Vector3) -> void:
	# Mesa deitada de lado: tampo em pé apoiado (1,1 m de altura) e outro tampo
	# deitado como teto, deixando um vão de ~1 m embaixo para o jogador agachado.
	var fr := Transform3D(Basis.IDENTITY, center)
	var wood := Color(0.52, 0.49, 0.42)
	var wood_d := Color(0.40, 0.37, 0.31)
	# Tampo em pé (fundo do esconderijo).
	_tint_local(fr, wood, Vector3(0, 0.55, -0.50), Vector3(1.06, 1.10, 0.06), "flat")
	_tint_local(fr, wood_d, Vector3(0, 0.55, -0.465), Vector3(0.94, 0.96, 0.03), "flat")
	# Tampo deitado (teto do vão) apoiado nas pernas dobradas.
	_tint_local(fr, wood, Vector3(0, 1.10, -0.02), Vector3(1.06, 0.06, 0.94), "flat")
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_tint_local(fr, COL_METAL, Vector3(sx * 0.42, 0.53, sz * 0.34 + (-0.04 if sz < 0.0 else 0.0)), Vector3(0.05, 1.06, 0.05), "satin")
	# Pernas tombadas para fora e pano por cima do tampo.
	for sx in [-1.0, 1.0]:
		_tint_local(fr, COL_METAL, Vector3(sx * 0.42, 1.17, 0.43), Vector3(0.05, 0.05, 0.38), "satin")
	_tint_local(fr, Color(0.30, 0.33, 0.32), Vector3(0.0, 1.145, 0.05), Vector3(1.0, 0.03, 0.56), "flat")
	# Interior escuro do vão (sensação de abrigo).
	_tint_local(fr, Color(0.05, 0.055, 0.06), Vector3(0, 0.55, -0.44), Vector3(0.86, 0.9, 0.02), "flat")

func _build_biblioteca() -> void:
	_zone = "biblioteca"
	for x in [3.0, 9.6]:
		_fixture(x, -11.5, true)
	# Estantes na parede norte (prateleiras em y = 0,4/0,8/1,2/1,6 m).
	_shelf_unit(Vector3(4.5, 0.0, -14.475), 0.0, 2.0, 0.75, 1.9, [0.4, 0.8, 1.2, 1.6], Color(0.36, 0.28, 0.20), true)
	_shelf_unit(Vector3(9.0, 0.0, -14.475), 0.0, 2.0, 0.75, 1.9, [0.4, 0.8, 1.2, 1.6], Color(0.36, 0.28, 0.20), true)
	# Estante na parede oeste (x=1).
	_shelf_unit(Vector3(1.45, 0.0, -12.0), PI * 0.5, 3.0, 0.6, 1.9, [0.4, 0.8, 1.2, 1.6], Color(0.33, 0.26, 0.19), true)
	# Estante na parede leste (x=12), ao sul da porta.
	_shelf_unit(Vector3(11.55, 0.0, -10.4), -PI * 0.5, 2.4, 0.6, 1.9, [0.4, 0.8, 1.2, 1.6], Color(0.33, 0.26, 0.19), true)
	# Mesa de leitura com cadeiras (tampo em y=0,78 m).
	_simple_table(Vector3(8.0, 0.0, -11.3), 0.0, 1.8, 0.8, 0.78, Color(0.44, 0.36, 0.26))
	for cx in [7.25, 8.75]:
		for cz in [-11.85, -10.75]:
			_tint_local(Transform3D(Basis(Vector3.UP, 0.0 if cz < -11.3 else PI), Vector3(cx, 0.0, cz)), COL_WOOD_DARK, Vector3(0, 0.44, 0), Vector3(0.42, 0.035, 0.4), "flat")
			_tint_local(Transform3D(Basis(Vector3.UP, 0.0 if cz < -11.3 else PI), Vector3(cx, 0.0, cz)), COL_WOOD_DARK, Vector3(0, 0.68, -0.19), Vector3(0.42, 0.36, 0.035), "flat")
			for sx in [-1.0, 1.0]:
				_tint_local(Transform3D(Basis.IDENTITY, Vector3(cx, 0.0, cz)), COL_METAL, Vector3(sx * 0.17, 0.22, 0), Vector3(0.03, 0.44, 0.32), "satin")
	# Cadeira de leitura extra, planta e balcão de empréstimo.
	var dc := Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(10.4, 0.0, -11.8))
	_office_chair(dc)
	_door_plant(Vector3(1.6, 0.0, -9.0), 1.0)
	_tint_local(Transform3D(Basis.IDENTITY, Vector3(2.2, 0.0, -8.6)), Color(0.40, 0.32, 0.23), Vector3(0, 0.52, 0), Vector3(1.4, 1.04, 0.5), "flat")
	_tint_local(Transform3D(Basis.IDENTITY, Vector3(2.2, 0.0, -8.6)), Color(0.52, 0.44, 0.32), Vector3(0, 1.05, 0), Vector3(1.5, 0.05, 0.58), "flat")
	# Armário-esconderijo no canto nordeste.
	_locker_bank(Vector3(10.8, 0.0, -14.62), 0.0)
	_notice_board(Vector3(5.6, 1.7, -8.125), PI, 1.5, 0.95)
	_clock(Vector3(2.0, 2.45, -8.125), PI)
	_extinguisher(Vector3(11.84, 1.05, -8.7), -PI * 0.5)
	_wall_sign("BIBLIOTECA", Vector3(10.2, 2.72, -8.13), 180.0, 1.6, Color(0.84, 0.85, 0.82), 42, 0.0038)
	_wall_sign("SILÊNCIO", Vector3(3.0, 2.35, -14.875), 0.0, 0.9, Color(0.86, 0.82, 0.66), 34, 0.0034, Color(0.10, 0.10, 0.09))

func _build_laboratorio() -> void:
	_zone = "laboratorio"
	for x in [15.0, 20.0]:
		_fixture(x, -11.5, true)
	# Bancadas (tampo em y=0,90 m) com armários embaixo e pias.
	var bench := Color(0.20, 0.22, 0.24)
	var top := Color(0.62, 0.64, 0.62)
	var b1 := Transform3D(Basis.IDENTITY, Vector3(15.3, 0.0, -12.5))
	_tint_local(b1, bench, Vector3(0, 0.42, 0), Vector3(4.6, 0.84, 0.85), "satin")
	_tint_local(b1, top, Vector3(0, 0.875, 0), Vector3(4.72, 0.05, 0.95), "satin")
	for sx in [-1.4, -0.4, 0.6, 1.6]:
		_tint_local(b1, Color(0.30, 0.33, 0.35), Vector3(sx, 0.55, 0.43), Vector3(0.9, 0.5, 0.02), "satin")
	for sx in [-1.9, 0.4]:
		_tint_local(b1, Color(0.10, 0.12, 0.14), Vector3(sx, 0.80, 0.05), Vector3(0.5, 0.12, 0.4), "flat")
		_tint_local(b1, Color(0.55, 0.58, 0.60), Vector3(sx, 0.92, 0.05), Vector3(0.06, 0.18, 0.06), "satin")
	var b2 := Transform3D(Basis.IDENTITY, Vector3(19.5, 0.0, -10.5))
	_tint_local(b2, bench, Vector3(0, 0.42, 0), Vector3(2.6, 0.84, 0.85), "satin")
	_tint_local(b2, top, Vector3(0, 0.875, 0), Vector3(2.72, 0.05, 0.95), "satin")
	for sx in [-0.7, 0.3]:
		_tint_local(b2, Color(0.30, 0.33, 0.35), Vector3(sx, 0.55, 0.43), Vector3(0.9, 0.5, 0.02), "satin")
	_tint_local(b2, Color(0.10, 0.12, 0.14), Vector3(0.8, 0.80, 0.05), Vector3(0.5, 0.12, 0.4), "flat")
	_tint_local(b2, Color(0.55, 0.58, 0.60), Vector3(0.8, 0.92, 0.05), Vector3(0.06, 0.18, 0.06), "satin")
	# Vidraria e microscópios sobre as bancadas.
	for mv in [Vector3(13.6, 0.99, -12.5), Vector3(16.4, 0.99, -12.35), Vector3(18.8, 0.99, -10.5)]:
		_tint_local(Transform3D(Basis.IDENTITY, mv), Color(0.26, 0.28, 0.30), Vector3(0, 0.08, 0), Vector3(0.16, 0.16, 0.2), "satin")
		_tint_local(Transform3D(Basis.IDENTITY, mv), Color(0.16, 0.18, 0.20), Vector3(0, 0.24, -0.05), Vector3(0.05, 0.22, 0.05), "satin")
		_tint_local(Transform3D(Basis.IDENTITY, mv), Color(0.16, 0.18, 0.20), Vector3(0, 0.35, 0.02), Vector3(0.05, 0.05, 0.16), "satin")
	for gx in [14.4, 15.0, 15.6, 16.9, 19.2]:
		_tcyl(Color(0.38, 0.52, 0.56), Vector3(gx, 0.99, -12.25), 0.045, 0.18, "satin")
	# Prateleira de frascos na parede norte (y=1,2 m).
	_shelf_unit(Vector3(13.5, 0.0, -14.475), 0.0, 1.4, 0.75, 1.9, [0.4, 0.8, 1.2, 1.6], Color(0.30, 0.33, 0.35), false)
	for fi in 6:
		_tint_local(Transform3D(Basis.IDENTITY, Vector3(13.0 + fi * 0.2, 0.0, -14.45)), [Color(0.34, 0.50, 0.40), Color(0.44, 0.36, 0.22), Color(0.30, 0.40, 0.52)][fi % 3], Vector3(0, 1.30, 0), Vector3(0.11, 0.18, 0.14), "flat")
	# Estante lateral na parede leste e bancos altos.
	_shelf_unit(Vector3(22.45, 0.0, -12.4), -PI * 0.5, 2.6, 0.6, 1.9, [0.4, 0.8, 1.2, 1.6], Color(0.30, 0.33, 0.35), true)
	for st in [Vector3(15.0, 0.0, -11.65), Vector3(16.2, 0.0, -11.65), Vector3(19.3, 0.0, -9.65), Vector3(20.1, 0.0, -9.65)]:
		_tcyl(Color(0.26, 0.29, 0.31), st + Vector3(0, 0.32, 0), 0.16, 0.64, "satin")
		_tcyl(Color(0.36, 0.40, 0.42), st + Vector3(0, 0.66, 0), 0.2, 0.05, "satin")
	_notice_board(Vector3(20.6, 1.7, -8.125), PI, 1.4, 0.9)
	_extinguisher(Vector3(22.84, 1.05, -8.7), -PI * 0.5)
	_wall_sign("LABORATÓRIO", Vector3(20.4, 2.72, -8.13), 180.0, 1.7, Color(0.84, 0.85, 0.82), 42, 0.0038)
	_wall_sign("QUÍMICA", Vector3(20.0, 2.35, -14.875), 0.0, 0.9, Color(0.86, 0.82, 0.66), 34, 0.0034, Color(0.10, 0.10, 0.09))

func _build_patio() -> void:
	_zone = "patio"
	_fixture(-7.5, 0.0, false)
	# Pilares dos arcos (norte e sul) e vigas.
	for px in [-9.7, -6.3]:
		for pz in [-3.75, 3.75]:
			_tint_local(Transform3D(Basis.IDENTITY, Vector3(px, 0.0, pz)), Color(0.42, 0.42, 0.38), Vector3(0, 1.55, 0), Vector3(0.28, 2.9, 0.28), "flat")
			_tint_local(Transform3D(Basis.IDENTITY, Vector3(px, 0.0, pz)), Color(0.30, 0.30, 0.27), Vector3(0, 0.09, 0), Vector3(0.36, 0.18, 0.36), "flat")
	# Mesa do pátio (tampo em y=0,78 m) com dois bancos.
	_simple_table(Vector3(-8.0, 0.0, 1.0), 0.0, 1.4, 0.6, 0.78, Color(0.46, 0.38, 0.27))
	for sz in [-0.55, 0.55]:
		_tint_local(Transform3D(Basis.IDENTITY, Vector3(-8.0, 0.0, 1.0 + sz)), Color(0.34, 0.40, 0.42), Vector3(0, 0.44, 0), Vector3(1.4, 0.045, 0.3), "flat")
		for sx in [-0.55, 0.55]:
			_tint_local(Transform3D(Basis.IDENTITY, Vector3(-8.0 + sx, 0.0, 1.0 + sz)), COL_METAL, Vector3(0, 0.22, 0), Vector3(0.05, 0.44, 0.24), "satin")
	# Caixote aberto por cima (esconderijo) no canto noroeste.
	_crate_hideout(Vector3(-10.3, 0.0, -3.2))
	# Canteiro/vaso e banco de alvenaria junto à parede.
	_door_plant(Vector3(-4.7, 0.0, 3.3), 1.2)
	_door_plant(Vector3(-4.7, 0.0, -3.4), 1.0)
	var bfr := Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(-4.62, 0.0, 0.8))
	_bench(bfr, 1.8, Color(0.36, 0.38, 0.34))
	# Bebedouro e lixeira.
	_tint_local(Transform3D(Basis.IDENTITY, Vector3(-10.6, 0.0, 2.9)), Color(0.62, 0.64, 0.64), Vector3(0, 0.5, 0), Vector3(0.34, 0.95, 0.34), "flat")
	_tint_local(Transform3D(Basis.IDENTITY, Vector3(-10.6, 0.0, 2.9)), Color(0.16, 0.32, 0.46), Vector3(0, 0.98, 0), Vector3(0.2, 0.16, 0.2), "flat")
	_tcyl(Color(0.20, 0.24, 0.26), Vector3(-4.6, 0.29, -1.8), 0.2, 0.58, "satin")
	_notice_board(Vector3(-4.155, 1.65, -1.6), -PI * 0.5, 1.5, 0.95)
	_wall_sign("PÁTIO COBERTO", Vector3(-4.125, 2.68, 1.8), -90.0, 1.55, Color(0.84, 0.85, 0.82), 38, 0.0034)

func _build_banheiros() -> void:
	_restroom("banheiro_m", -4.0, 0.0, "BANHEIRO M")
	_restroom("banheiro_f", 0.0, 4.0, "BANHEIRO F")

func _restroom(zone: String, x0: float, x1: float, label: String) -> void:
	_zone = zone
	var cx := (x0 + x1) * 0.5
	_fixture(cx, 1.6, false)
	# Espelhos e pias na parede norte (z=-4, face z=-3,9).
	for i in 2:
		var sx := cx - 0.8 + i * 1.6
		_tint_local(Transform3D(Basis.IDENTITY, Vector3(sx, 1.62, -3.86)), Color(0.22, 0.30, 0.36), Vector3(0, 0, 0), Vector3(0.9, 0.7, 0.035), "satin")
		_tint_local(Transform3D(Basis.IDENTITY, Vector3(sx, 1.62, -3.875)), Color(0.62, 0.70, 0.74), Vector3(0, 0, 0), Vector3(0.82, 0.62, 0.02), "flat")
		_tint_local(Transform3D(Basis.IDENTITY, Vector3(sx, 0.84, -3.68)), Color(0.74, 0.76, 0.76), Vector3(0, 0, 0), Vector3(0.62, 0.14, 0.44), "satin")
		_tint_local(Transform3D(Basis.IDENTITY, Vector3(sx, 0.62, -3.72)), Color(0.60, 0.62, 0.62), Vector3(0, 0, 0), Vector3(0.16, 0.34, 0.2), "flat")
		_tint_local(Transform3D(Basis.IDENTITY, Vector3(sx, 1.02, -3.88)), Color(0.52, 0.56, 0.58), Vector3(0, 0, 0), Vector3(0.05, 0.14, 0.08), "satin")
	# Cabines sanitárias na parede sul (z=4, face z=3,9): 3 portas e divisórias.
	for i in 3:
		var bx := x0 + 0.75 + i * 1.1
		_tint_local(Transform3D(Basis.IDENTITY, Vector3(bx, 1.0, 3.86)), Color(0.36, 0.40, 0.42), Vector3(0, 0, 0), Vector3(0.95, 1.95, 0.05), "satin")
		_tint_local(Transform3D(Basis.IDENTITY, Vector3(bx, 1.0, 3.82)), Color(0.28, 0.32, 0.34), Vector3(0, 0, 0), Vector3(0.84, 1.82, 0.03), "flat")
		_tint_local(Transform3D(Basis.IDENTITY, Vector3(bx + 0.32, 1.0, 3.79)), Color(0.14, 0.16, 0.18), Vector3(0, 0, 0), Vector3(0.3, 0.36, 0.04), "flat")
		_tint_local(Transform3D(Basis.IDENTITY, Vector3(bx - 0.3, 1.02, 3.78)), Color(0.62, 0.64, 0.66), Vector3(0, 0, 0), Vector3(0.05, 0.08, 0.05), "satin")
		if i < 2:
			_tint_local(Transform3D(Basis.IDENTITY, Vector3(bx + 0.55, 1.0, 3.42)), Color(0.30, 0.34, 0.36), Vector3(0, 0, 0), Vector3(0.04, 1.95, 0.9), "satin")
	# Faixa de azulejo e ralo.
	_tbox(Color(0.46, 0.52, 0.55), Vector3(cx, 1.25, 3.885), Vector3(x1 - x0 - 0.2, 0.5, 0.03), 0.0, "flat")
	_tcyl(Color(0.14, 0.16, 0.17), Vector3(cx, 0.012, 0.8), 0.09, 0.02, "satin")
	_tcyl(Color(0.20, 0.24, 0.26), Vector3(x1 - 0.35, 0.29, -2.9), 0.19, 0.58, "satin")
	_wall_sign(label, Vector3(cx, 2.62, -3.875), 0.0, 1.25, Color(0.84, 0.85, 0.82), 34, 0.0034)

func _build_vestiario() -> void:
	_zone = "vestiario"
	_fixture(6.5, 0.6, false)
	# Armários com prateleiras na parede leste (x=9, face x=8,9; prateleiras em y=0,4/0,8/1,2/1,6).
	_shelf_unit(Vector3(8.475, 0.0, 0.0), -PI * 0.5, 7.0, 0.85, 1.9, [0.4, 0.8, 1.2, 1.6], Color(0.32, 0.37, 0.41), false)
	for i in 9:
		var sz := -3.2 + i * 0.8
		_tint_local(Transform3D(Basis.IDENTITY, Vector3(8.89, 1.0, sz)), Color(0.20, 0.25, 0.29), Vector3(0, 0, 0), Vector3(0.03, 1.75, 0.72), "satin")
		_tint_local(Transform3D(Basis.IDENTITY, Vector3(8.87, 1.75, sz + 0.25)), Color(0.14, 0.16, 0.18), Vector3(0, 0, 0), Vector3(0.03, 0.14, 0.03), "satin")
	# Banco central comprido (tampo em y=0,45 m) e banco menor.
	var bfr := Transform3D(Basis.IDENTITY, Vector3(6.5, 0.0, 1.5))
	_tint_local(bfr, Color(0.50, 0.44, 0.34), Vector3(0, 0.425, 0), Vector3(2.2, 0.05, 0.42), "flat")
	for sx in [-0.85, 0.85]:
		_tint_local(bfr, COL_METAL, Vector3(sx, 0.2, 0), Vector3(0.06, 0.4, 0.36), "satin")
	# Armário-esconderijo no canto noroeste.
	_locker_bank(Vector3(4.8, 0.0, -3.66), 0.0)
	# Ganchos e toalhas na parede sul (z=4, face z=3,9).
	for i in 4:
		_tint_local(Transform3D(Basis.IDENTITY, Vector3(5.6 + i * 0.8, 1.6, 3.87)), Color(0.30, 0.32, 0.34), Vector3(0, 0, 0), Vector3(0.05, 0.05, 0.08), "satin")
	_tint_local(Transform3D(Basis.IDENTITY, Vector3(6.4, 1.35, 3.85)), Color(0.40, 0.46, 0.50), Vector3(0, 0, 0), Vector3(0.36, 0.6, 0.05), "flat")
	_wall_sign("VESTIÁRIO", Vector3(6.5, 2.66, 3.875), 180.0, 1.35, Color(0.84, 0.85, 0.82), 38, 0.0034)

func _build_corredor_sul() -> void:
	_zone = "corredor_sul"
	for z in [1.5, 7.0, 12.0]:
		_fixture(11.0, z, false)
	_notice_board(Vector3(12.875, 1.65, 4.6), -PI * 0.5, 1.35, 0.9)
	_clock(Vector3(12.875, 2.45, 1.8), -PI * 0.5)
	_extinguisher(Vector3(9.16, 1.05, 2.4), PI * 0.5)
	_door_plant(Vector3(12.5, 0.0, 14.2), 1.0)
	_wall_sign("SALA 1", Vector3(12.875, 2.55, -1.7), -90.0, 0.9, Color(0.84, 0.85, 0.82), 38, 0.0034)
	_wall_sign("SALA 2", Vector3(8.875, 2.55, 11.4), 90.0, 0.9, Color(0.84, 0.85, 0.82), 38, 0.0034)
	_wall_sign("COORDENAÇÃO", Vector3(12.875, 2.55, 11.4), -90.0, 1.3, Color(0.84, 0.85, 0.82), 38, 0.0032)

func _build_sala1() -> void:
	_zone = "sala1"
	for x in [17.0, 21.4]:
		_fixture(x, 0.0, true)
	_blackboard(Vector3(22.79, 1.66, 0.0), -PI * 0.5, 3.6, "MATEMÁTICA\nRevisão — 3º bimestre")
	_teacher_desk(Vector3(21.35, 0.0, 0.0), -PI * 0.5)
	# Carteiras: colunas x = 15,5 / 17,4 / 19,3 e fileiras z = -2,7 / 0,0 / 2,7.
	for dx in [15.5, 17.4, 19.3]:
		for dz in [-2.7, 0.0, 2.7]:
			_student_desk(Vector3(dx, 0.0, dz), -PI * 0.5)
	_notice_board(Vector3(13.125, 1.75, 2.9), PI * 0.5, 1.15, 0.85)
	_clock(Vector3(13.125, 2.45, -2.5), PI * 0.5)
	_extinguisher(Vector3(13.16, 1.05, -3.4), -PI * 0.5)
	_wall_sign("SALA 1", Vector3(13.125, 2.7, 2.9), 90.0, 0.9, Color(0.84, 0.85, 0.82), 40, 0.0036)
	_door_plant(Vector3(14.1, 0.0, -3.3), 0.9)
	# Janelas altas na parede leste com luar e persianas.
	for wz in [-2.2, 2.0]:
		_high_window_east("sala1", wz)

func _build_sala2() -> void:
	_zone = "sala2"
	for x in [1.0, 6.0]:
		for z in [7.0, 11.5]:
			_fixture(x, z, true)
	_blackboard(Vector3(2.5, 1.66, 14.79), PI, 3.6, "PORTUGUÊS\nLeitura e interpretação")
	_teacher_desk(Vector3(2.5, 0.0, 13.55), PI)
	# Carteiras: colunas x = -2,2 / 0,6 / 3,4 / 6,2 e fileiras z = 6,0 / 8,0 / 10,0 / 12,0.
	for dx in [-2.2, 0.6, 3.4, 6.2]:
		for dz in [6.0, 8.0, 10.0, 12.0]:
			_student_desk(Vector3(dx, 0.0, dz), PI)
	_notice_board(Vector3(7.9, 1.75, 5.0), -PI * 0.5, 1.15, 0.85)
	_clock(Vector3(7.9, 2.45, 13.8), -PI * 0.5)
	_extinguisher(Vector3(8.84, 1.05, 5.2), PI * 0.5)
	_wall_sign("SALA 2", Vector3(8.875, 2.7, 5.2), -90.0, 0.9, Color(0.84, 0.85, 0.82), 40, 0.0036)
	_door_plant(Vector3(-3.3, 0.0, 14.2), 1.0)
	# Janelas altas na parede sul.
	for wx in [-1.0, 5.2]:
		_high_window_south("sala2", wx)

func _build_coordenacao() -> void:
	_zone = "coord"
	for x in [15.5, 20.0]:
		_fixture(x, 9.5, true)
	# Mesa de reunião (tampo em y=0,78 m) e cadeiras.
	_simple_table(Vector3(17.0, 0.0, 7.6), 0.0, 2.4, 1.1, 0.78, Color(0.44, 0.37, 0.28))
	_tint_local(Transform3D(Basis.IDENTITY, Vector3(17.0, 0.78, 7.6)), Color(0.78, 0.77, 0.72), Vector3(-0.5, 0.012, 0.1), Vector3(0.3, 0.012, 0.22), "flat")
	_office_chair(Transform3D(Basis(Vector3.UP, 0.0), Vector3(16.0, 0.0, 6.8)))
	_office_chair(Transform3D(Basis(Vector3.UP, PI), Vector3(18.2, 0.0, 8.4)))
	_office_chair(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(18.4, 0.0, 7.4)))
	# Mesa de trabalho (tampo em y=0,78 m) com monitor e papelada.
	var wd := Transform3D(Basis.IDENTITY, Vector3(16.0, 0.0, 11.0))
	_tint_local(wd, Color(0.42, 0.38, 0.32), Vector3(0, 0.755, 0), Vector3(1.8, 0.05, 0.8), "flat")
	for sx in [-1.0, 1.0]:
		_tint_local(wd, COL_METAL, Vector3(sx * 0.8, 0.38, 0), Vector3(0.06, 0.74, 0.66), "satin")
	_tint_local(wd, Color(0.08, 0.09, 0.10), Vector3(0.45, 1.02, -0.2), Vector3(0.5, 0.34, 0.05), "satin")
	_tint_local(wd, Color(0.20, 0.20, 0.20), Vector3(0.45, 0.82, -0.2), Vector3(0.18, 0.1, 0.06), "satin")
	_tint_local(wd, Color(0.78, 0.77, 0.72), Vector3(-0.55, 0.785, 0.1), Vector3(0.28, 0.012, 0.2), "flat")
	_office_chair(Transform3D(Basis(Vector3.UP, PI), Vector3(16.0, 0.0, 11.75)))
	# Estante na parede sul (prateleiras em y = 0,4/0,8/1,2/1,6 m).
	_shelf_unit(Vector3(18.0, 0.0, 14.475), PI, 2.0, 0.75, 1.9, [0.4, 0.8, 1.2, 1.6], Color(0.32, 0.27, 0.20), true)
	# Mesas de trabalho com monitores junto à parede leste.
	for tz in [5.6, 7.6]:
		_tint_local(Transform3D(Basis.IDENTITY, Vector3(22.35, 0.0, tz)), Color(0.42, 0.38, 0.32), Vector3(0, 0.75, 0), Vector3(0.75, 0.045, 1.15), "flat")
		_tint_local(Transform3D(Basis.IDENTITY, Vector3(22.35, 0.0, tz)), COL_METAL, Vector3(0, 0.37, 0), Vector3(0.66, 0.72, 0.08), "satin")
		_tint_local(Transform3D(Basis.IDENTITY, Vector3(22.62, 0.0, tz)), Color(0.08, 0.09, 0.10), Vector3(0, 1.02, 0), Vector3(0.05, 0.34, 0.48), "satin")
		_tint_local(Transform3D(Basis.IDENTITY, Vector3(22.62, 0.0, tz)), Color(0.2, 0.2, 0.2), Vector3(0, 0.82, 0), Vector3(0.06, 0.12, 0.18), "satin")
		_office_chair(Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(21.65, 0.0, tz)))
	# Armário-esconderijo no canto sudeste (contra a parede sul).
	_locker_bank(Vector3(21.0, 0.0, 14.62), PI)
	_notice_board(Vector3(14.6, 1.7, 4.125), 0.0, 1.5, 0.95)
	_clock(Vector3(21.4, 2.45, 4.125), 0.0)
	_extinguisher(Vector3(22.84, 1.05, 12.8), -PI * 0.5)
	_door_plant(Vector3(13.7, 0.0, 14.2), 1.0)
	_wall_sign("COORDENAÇÃO", Vector3(18.2, 2.72, 4.13), 0.0, 1.6, Color(0.84, 0.85, 0.82), 40, 0.0034)
	# Janelas altas na parede leste (coordenação).
	for wz in [9.5, 12.3]:
		_high_window_east("coord", wz, 2.45, 1.7, 0.8, false)

func _build_portaria() -> void:
	_zone = "portaria"
	for z in [6.5, 11.5]:
		_fixture(-7.5, z, false)
	# Balcão de recepção (tampo em y=0,87 m) no centro do salão.
	var cf := Transform3D(Basis.IDENTITY, Vector3(-6.0, 0.0, 6.5))
	_tint_local(cf, Color(0.30, 0.36, 0.34), Vector3(0, 0.42, 0), Vector3(1.8, 0.84, 0.9), "flat")
	_tint_local(cf, Color(0.56, 0.54, 0.46), Vector3(0, 0.845, 0), Vector3(1.9, 0.05, 1.0), "flat")
	_tint_local(cf, Color(0.08, 0.09, 0.10), Vector3(-0.35, 1.06, -0.1), Vector3(0.5, 0.34, 0.05), "satin")
	_tint_local(cf, Color(0.20, 0.20, 0.20), Vector3(-0.35, 0.88, -0.1), Vector3(0.18, 0.1, 0.06), "satin")
	_tint_local(cf, Color(0.18, 0.20, 0.22), Vector3(0.4, 0.90, 0.15), Vector3(0.24, 0.05, 0.3), "flat")
	_office_chair(Transform3D(Basis(Vector3.UP, 0.0), Vector3(-6.0, 0.0, 7.35)))
	# Bancos de espera na parede oeste.
	for bz in [7.6, 9.8]:
		_bench(Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(-10.55, 0.0, bz)), 1.9, Color(0.34, 0.40, 0.42))
	# Armário do vigia (6 nichos) na parede oeste, ao lado do posto de detenção.
	_guard_cabinet(Vector3(-10.45, 0.0, 12.5))
	_wall_sign("ARMÁRIO DO VIGIA", Vector3(-10.875, 2.62, 12.5), 90.0, 1.45, Color(0.92, 0.84, 0.56), 34, 0.0034, Color(0.10, 0.10, 0.09))
	# Catracas estilizadas junto ao portão (lado leste/oeste do vão central).
	for sx in [-9.05, -5.95]:
		_tint_local(Transform3D(Basis.IDENTITY, Vector3(sx, 0.0, 13.35)), Color(0.30, 0.33, 0.36), Vector3(0, 0.5, 0), Vector3(0.2, 1.0, 0.34), "satin")
		_tint_local(Transform3D(Basis.IDENTITY, Vector3(sx, 0.0, 13.35)), Color(0.62, 0.64, 0.66), Vector3(0, 1.02, 0), Vector3(0.24, 0.045, 0.38), "satin")
		_tint_local(Transform3D(Basis.IDENTITY, Vector3(sx + (0.3 if sx < -7.5 else -0.3), 0.0, 13.35)), Color(0.62, 0.64, 0.66), Vector3(0, 0.98, 0), Vector3(0.46, 0.03, 0.03), "satin")
	# Guarda-corpos ladeando o corredor central do salão (x=-8,9 e -6,1, de z=9,8 a 13,0).
	for sx in [-8.95, -6.05]:
		_tint_local(Transform3D(Basis.IDENTITY, Vector3(sx, 0.0, 11.4)), Color(0.42, 0.45, 0.47), Vector3(0, 0.92, 0), Vector3(0.05, 0.05, 3.2), "satin")
		for pz in [9.9, 11.4, 12.9]:
			_tint_local(Transform3D(Basis.IDENTITY, Vector3(sx, 0.0, pz)), Color(0.26, 0.29, 0.31), Vector3(0, 0.46, 0), Vector3(0.055, 0.92, 0.055), "satin")
	# Quadro de avisos, extintor, planta e placas.
	_notice_board(Vector3(-10.875, 1.65, 5.4), PI * 0.5, 1.3, 0.9)
	_extinguisher(Vector3(-4.16, 1.05, 14.2), -PI * 0.5)
	_door_plant(Vector3(-4.65, 0.0, 4.7), 1.0)
	_wall_sign("PORTARIA", Vector3(-8.0, 2.95, 4.125), 0.0, 1.5, Color(0.84, 0.85, 0.82), 44, 0.0038)
	_wall_sign("SAÍDA", Vector3(-10.0, 2.42, 14.875), 180.0, 0.82, Color(0.94, 0.98, 0.94), 40, 0.0040, Color(0.07, 0.09, 0.10), "emit_green")

func _guard_cabinet(center: Vector3) -> void:
	# Armário do vigia: 6 nichos (3 prateleiras x 2 colunas) para os itens confiscados.
	var fr := Transform3D(Basis(Vector3.UP, PI * 0.5), center)
	var wood := Color(0.36, 0.32, 0.26)
	_tint_local(fr, wood.darkened(0.3), Vector3(0, 1.0, -0.33), Vector3(1.5, 2.0, 0.05), "flat")
	for sx in [-1.0, 1.0]:
		_tint_local(fr, wood, Vector3(sx * 0.72, 1.0, 0.0), Vector3(0.06, 2.0, 0.7), "flat")
	_tint_local(fr, wood, Vector3(0, 1.99, 0.0), Vector3(1.5, 0.06, 0.72), "flat")
	_tint_local(fr, wood, Vector3(0, 0.05, 0.0), Vector3(1.5, 0.1, 0.72), "flat")
	_tint_local(fr, wood, Vector3(0, 1.24, 0.02), Vector3(0.05, 1.84, 0.66), "flat")
	for sy in [0.62, 1.24, 1.84]:
		_tint_local(fr, wood.lightened(0.05), Vector3(0, sy, 0.02), Vector3(1.4, 0.045, 0.66), "flat")
	for col_i in 2:
		for row_i in 3:
			var nx := -0.36 + col_i * 0.72
			var ny := 0.62 + row_i * 0.62
			_tint_local(fr, Color(0.80, 0.78, 0.70), Vector3(nx, ny + 0.3, 0.36), Vector3(0.24, 0.07, 0.012), "flat")
			_tint_local(fr, Color(0.84, 0.70, 0.34), Vector3(nx + 0.3, ny + 0.07, 0.37), Vector3(0.05, 0.08, 0.02), "satin")

func _build_quadra() -> void:
	_zone = "quadra"
	# --- Piso da quadra: linhas de marcação (geometria fina sobre o piso) ---
	var line_col := Color(0.74, 0.72, 0.64)
	var y_l := 0.004
	# Perímetro (x -21,0..-13,0; z -12,4..12,4).
	_tint_local(Transform3D(Basis.IDENTITY, Vector3(-17.0, y_l, -12.4)), line_col, Vector3.ZERO, Vector3(8.06, 0.006, 0.06), "flat")
	_tint_local(Transform3D(Basis.IDENTITY, Vector3(-17.0, y_l, 12.4)), line_col, Vector3.ZERO, Vector3(8.06, 0.006, 0.06), "flat")
	_tint_local(Transform3D(Basis.IDENTITY, Vector3(-21.0, y_l, 0.0)), line_col, Vector3.ZERO, Vector3(0.06, 0.006, 24.86), "flat")
	_tint_local(Transform3D(Basis.IDENTITY, Vector3(-13.0, y_l, 0.0)), line_col, Vector3.ZERO, Vector3(0.06, 0.006, 24.86), "flat")
	# Linha central e círculo central.
	_tint_local(Transform3D(Basis.IDENTITY, Vector3(-17.0, y_l, 0.0)), line_col, Vector3.ZERO, Vector3(8.06, 0.006, 0.06), "flat")
	_tring(line_col, Vector3(-17.0, y_l + 0.002, 0.0), 1.8, 0.008)
	# Garrafões (chaves) nas duas quadras.
	for sgn in [-1.0, 1.0]:
		var z_base: float = sgn * 12.4
		var z_ft: float = sgn * 9.2
		_tint_local(Transform3D(Basis.IDENTITY, Vector3(-18.5, y_l, (z_base + z_ft) * 0.5)), line_col, Vector3.ZERO, Vector3(0.06, 0.006, absf(z_base - z_ft)), "flat")
		_tint_local(Transform3D(Basis.IDENTITY, Vector3(-15.5, y_l, (z_base + z_ft) * 0.5)), line_col, Vector3.ZERO, Vector3(0.06, 0.006, absf(z_base - z_ft)), "flat")
		_tint_local(Transform3D(Basis.IDENTITY, Vector3(-17.0, y_l, z_ft)), line_col, Vector3.ZERO, Vector3(3.06, 0.006, 0.06), "flat")
		_tring(line_col, Vector3(-17.0, y_l + 0.002, z_ft), 0.95, 0.008)
		_hoop(sgn)
	# --- Arquibancadas na parede oeste (fora do vão do portão B) ---
	_bleachers(-13.5, -8.5)
	_bleachers(-2.5, 1.0)
	_bleachers(2.5, 6.5)
	_bleachers(8.0, 13.0)
	# --- Caixote aberto + manta (esconderijo) no canto noroeste ---
	_crate_hideout(Vector3(-20.0, 0.0, -13.6))
	# --- Bolas e cones ---
	for b in [Vector3(-13.0, 0.12, 9.4), Vector3(-13.5, 0.12, 9.8), Vector3(-21.0, 0.12, 2.8)]:
		_tsphere(Color(0.56, 0.30, 0.16), b, 0.12)
	for cpos in [Vector3(-12.4, 0.0, 13.6), Vector3(-13.2, 0.0, 13.6), Vector3(-12.2, 0.0, -13.9)]:
		_push("cone", "flat", Transform3D(Basis.from_scale(Vector3(0.3, 0.32, 0.3)), cpos + Vector3(0, 0.17, 0)), Color(0.64, 0.36, 0.17))
		_tint_local(Transform3D(Basis.IDENTITY, cpos), Color(0.12, 0.13, 0.14), Vector3(0, 0.012, 0), Vector3(0.34, 0.024, 0.34), "flat")
	# --- Treliças de aço e terças do teto alto ---
	for tz in [-12.0, -8.0, -4.0, 0.0, 4.0, 8.0, 12.0]:
		_truss(tz)
	for px in [-21.8, -20.2, -18.6, -17.0, -15.4, -13.8, -12.2]:
		_tint_local(Transform3D(Basis.IDENTITY, Vector3(px, 0.0, 0.0)), Color(0.15, 0.17, 0.19), Vector3(0, 5.82, 0), Vector3(0.08, 0.1, 30.0), "satin")
	# --- Refletores altos (4) ---
	for hp in [Vector2(-19.5, -8.0), Vector2(-14.5, -8.0), Vector2(-19.5, 8.0), Vector2(-14.5, 8.0)]:
		_high_bay(hp.x, hp.y, 5.0)
	# --- Janelas altas da parede oeste (luar) ---
	for wz in [-13.0, -10.0, 0.2, 3.8, 10.5, 13.0]:
		_high_window_west(wz)
	# Saída B (portão de serviço da quadra) — placa verde ao lado do vão (parede oeste, x=-23).
	_wall_sign("SAÍDA", Vector3(-22.825, 2.42, -8.0), 90.0, 0.82, Color(0.94, 0.98, 0.94), 40, 0.0040, Color(0.07, 0.09, 0.10), "emit_green")
	# Placa de ambiente + relógio + extintor na parede leste da quadra (face x=-11,1).
	_wall_sign("QUADRA COBERTA", Vector3(-11.115, 3.1, -1.0), -90.0, 1.9, Color(0.84, 0.85, 0.82), 40, 0.0034)
	_clock(Vector3(-11.115, 2.9, -3.0), -PI * 0.5)
	_extinguisher(Vector3(-11.16, 1.05, 1.0), -PI * 0.5)

func _truss(z: float) -> void:
	var col := Color(0.15, 0.17, 0.19)
	var fr := Transform3D(Basis.IDENTITY, Vector3(-17.0, 0.0, z))
	_tint_local(fr, col, Vector3(0, 5.0, 0), Vector3(12.0, 0.12, 0.14), "satin")
	_tint_local(fr, col, Vector3(0, 5.72, 0), Vector3(12.0, 0.12, 0.14), "satin")
	for i in 9:
		var x := -6.0 + i * 1.5
		_tint_local(fr, col, Vector3(x, 5.36, 0), Vector3(0.07, 0.62, 0.07), "satin")
	for i in 8:
		var x := -5.25 + i * 1.5
		var sgn := 1.0 if i % 2 == 0 else -1.0
		_tint_local(fr, col, Vector3(x, 5.36, 0), Vector3(1.2, 0.055, 0.065), "satin", Vector3(0, 0, sgn * 0.62))

func _hoop(sgn: float) -> void:
	var col := Color(0.16, 0.18, 0.20)
	var x := -17.0
	var pole_z: float = sgn * 13.95
	var board_z: float = sgn * 13.05
	var rim_z: float = sgn * 12.72
	# Poste + braço + painel + aro.
	_tint_local(Transform3D(Basis.IDENTITY, Vector3(x, 0.0, pole_z)), col, Vector3(0, 1.95, 0), Vector3(0.15, 3.9, 0.15), "satin")
	_tint_local(Transform3D(Basis.IDENTITY, Vector3(x, 0.0, pole_z)), col, Vector3(0, 0.1, 0), Vector3(0.5, 0.2, 0.5), "flat")
	_tint_local(Transform3D(Basis.IDENTITY, Vector3(x, 3.62, (pole_z + board_z) * 0.5)), col, Vector3.ZERO, Vector3(0.1, 0.1, absf(pole_z - board_z)), "satin")
	_tint_local(Transform3D(Basis.IDENTITY, Vector3(x, 3.62, board_z + sgn * 0.04)), Color(0.78, 0.78, 0.75), Vector3.ZERO, Vector3(1.8, 1.05, 0.045), "flat")
	_tint_local(Transform3D(Basis.IDENTITY, Vector3(x, 3.4, board_z - sgn * 0.02)), Color(0.62, 0.20, 0.16), Vector3.ZERO, Vector3(0.62, 0.46, 0.02), "flat")
	_tint_local(Transform3D(Basis.IDENTITY, Vector3(x, 3.4, board_z - sgn * 0.02)), Color(0.78, 0.78, 0.75), Vector3.ZERO, Vector3(0.5, 0.34, 0.022), "flat")
	var rfr := Transform3D(Basis.IDENTITY, Vector3(x, 3.05, rim_z))
	_push("ring", "flat", rfr * Transform3D(Basis.from_scale(Vector3(0.46, 0.05, 0.46)), Vector3.ZERO), Color(0.72, 0.36, 0.18))
	_tint_local(Transform3D(Basis.IDENTITY, Vector3(x, 3.05, (rim_z + board_z) * 0.5)), col, Vector3.ZERO, Vector3(0.14, 0.04, absf(rim_z - board_z)), "satin")

func _bleachers(z0: float, z1: float) -> void:
	# Arquibancada em 4 degraus contra a parede oeste (x=-23): alturas 0,43 / 0,79 / 1,15 / 1,51 m.
	var zc := (z0 + z1) * 0.5
	var len := z1 - z0
	var seat := Color(0.36, 0.41, 0.40)
	var riser := Color(0.22, 0.26, 0.27)
	for k in 4:
		var x := -22.72 + k * 0.26
		var h := 0.38 + k * 0.36
		_tint_local(Transform3D(Basis.IDENTITY, Vector3(x, 0.0, zc)), riser, Vector3(0, h * 0.5, 0), Vector3(0.26, h, len), "flat")
		_tint_local(Transform3D(Basis.IDENTITY, Vector3(x, h + 0.025, zc)), seat, Vector3(0, 0, 0), Vector3(0.28, 0.05, len + 0.04), "flat")
	# Corrimão frontal.
	_tint_local(Transform3D(Basis.IDENTITY, Vector3(-21.68, 0.0, zc)), Color(0.42, 0.45, 0.46), Vector3(0, 0.95, 0), Vector3(0.05, 0.05, len), "satin")
	for pz in [z0 + 0.15, z1 - 0.15]:
		_tint_local(Transform3D(Basis.IDENTITY, Vector3(-21.68, 0.0, pz)), Color(0.42, 0.45, 0.46), Vector3(0, 0.48, 0), Vector3(0.05, 0.95, 0.05), "satin")

func _crate_hideout(center: Vector3) -> void:
	# Caixote aberto por cima (vão interno escuro) com manta dobrada na borda.
	var fr := Transform3D(Basis(Vector3.UP, 0.2), center)
	var wood := Color(0.42, 0.34, 0.24)
	var wood_d := Color(0.30, 0.24, 0.17)
	var half := 0.55
	var h := 1.12
	_tint_local(fr, wood, Vector3(0, 0.04, 0), Vector3(1.1, 0.08, 1.1), "flat")
	# Quatro paredes (sem tampa).
	_tint_local(fr, wood, Vector3(0, h * 0.5, -half + 0.04), Vector3(1.1, h, 0.08), "flat")
	_tint_local(fr, wood, Vector3(0, h * 0.5, half - 0.04), Vector3(1.1, h, 0.08), "flat")
	_tint_local(fr, wood, Vector3(-half + 0.04, h * 0.5, 0), Vector3(0.08, h, 1.1), "flat")
	_tint_local(fr, wood, Vector3(half - 0.04, h * 0.5, 0), Vector3(0.08, h, 1.1), "flat")
	# Interior escuro (vê-se o fundo pelo topo aberto).
	_tint_local(fr, Color(0.06, 0.06, 0.065), Vector3(0, 0.085, 0), Vector3(0.96, 0.02, 0.96), "flat")
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_tint_local(fr, wood_d, Vector3(sx * 0.52, h * 0.5, sz * 0.52), Vector3(0.07, h + 0.04, 0.07), "satin")
	# Aros superiores das bordas.
	for sz in [-1.0, 1.0]:
		_tint_local(fr, wood_d, Vector3(0, h + 0.01, sz * (half - 0.04)), Vector3(1.14, 0.06, 0.1), "satin")
	for sx in [-1.0, 1.0]:
		_tint_local(fr, wood_d, Vector3(sx * (half - 0.04), h + 0.01, 0), Vector3(0.1, 0.06, 1.14), "satin")
	# Manta dobrada apoiada na borda (não tampa o topo).
	_tint_local(fr, Color(0.34, 0.38, 0.36), Vector3(0.36, h + 0.05, 0.3), Vector3(0.34, 0.08, 0.46), "flat", Vector3(0.0, 0.3, 0.08))


# ---------------------------------------------------------------------------
# Pós-processamento: donos para o bake
# ---------------------------------------------------------------------------

static func set_owners(node: Node, owner: Node) -> void:
	for c in node.get_children():
		c.owner = owner
		set_owners(c, owner)
