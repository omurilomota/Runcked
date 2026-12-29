extends RefCounted
## Acumula geometria repetida em lotes MultiMesh.
## Cada lote (malha + material) vira um único MultiMeshInstance3D, o que mantém
## o número de draw calls baixo mesmo com milhares de detalhes de fachada.

const MESH_BOX := "box"
const MESH_CYL := "cyl"
const MESH_CYL_LO := "cyl_lo"
const MESH_SPHERE := "sphere"
const MESH_PLANE := "plane"
const MESH_TORUS := "torus"

var _mats: Dictionary
var _meshes: Dictionary = {}
var _batches: Dictionary = {}
var _order: Array = []
var _masses: Dictionary = {}
var _mass_order: Array = []
var _tints: Dictionary = {}

func _init(mats: Dictionary) -> void:
	_mats = mats
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	_meshes[MESH_BOX] = box
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.0
	cyl.bottom_radius = 1.0
	cyl.height = 1.0
	cyl.radial_segments = 12
	cyl.rings = 1
	_meshes[MESH_CYL] = cyl
	var cyl_lo := CylinderMesh.new()
	cyl_lo.top_radius = 1.0
	cyl_lo.bottom_radius = 1.0
	cyl_lo.height = 1.0
	cyl_lo.radial_segments = 6
	cyl_lo.rings = 1
	_meshes[MESH_CYL_LO] = cyl_lo
	var sph := SphereMesh.new()
	sph.radius = 0.5
	sph.height = 1.0
	sph.radial_segments = 10
	sph.rings = 5
	_meshes[MESH_SPHERE] = sph
	var pl := PlaneMesh.new()
	pl.size = Vector2(1.0, 1.0)
	_meshes[MESH_PLANE] = pl
	var tor := TorusMesh.new()
	tor.inner_radius = 0.28
	tor.outer_radius = 0.5
	tor.rings = 12
	tor.ring_segments = 8
	_meshes[MESH_TORUS] = tor

func register_mesh(mesh_key: String, mesh: Mesh) -> void:
	_meshes[mesh_key] = mesh

func has_mesh(mesh_key: String) -> bool:
	return _meshes.has(mesh_key)

## Cor por instância para materiais compartilhados (vertex_color_use_as_albedo).
func set_tint(mat_key: String, color: Color) -> void:
	_tints[mat_key] = color.srgb_to_linear()

func _tint_of(mat_key: String) -> Color:
	return _tints.get(mat_key, Color.WHITE)

func _push(mesh_key: String, mat_key: String, t: Transform3D) -> void:
	var key := mesh_key + "|" + mat_key
	if not _batches.has(key):
		_batches[key] = {"mesh": mesh_key, "mat": mat_key, "xf": [], "col": []}
		_order.append(key)
	_batches[key]["xf"].append(t)
	_batches[key]["col"].append(_tint_of(mat_key))

func add_box(mat_key: String, center: Vector3, size: Vector3, yaw: float = 0.0, fr: Transform3D = Transform3D.IDENTITY) -> void:
	var b := Basis(Vector3.UP, yaw) * Basis.from_scale(size)
	_push(MESH_BOX, mat_key, fr * Transform3D(b, center))

## Massa de parede/prédio: entra num lote próprio que ainda projeta sombra.
func add_box_mass(mat_key: String, center: Vector3, size: Vector3) -> void:
	var key := "box|" + mat_key
	if not _masses.has(key):
		_masses[key] = {"mesh": MESH_BOX, "mat": mat_key, "xf": []}
		_mass_order.append(key)
	_masses[key]["xf"].append(Transform3D(Basis.from_scale(size), center))

func add_box_rot(mat_key: String, center: Vector3, size: Vector3, euler: Vector3, fr: Transform3D = Transform3D.IDENTITY) -> void:
	var b := Basis.from_euler(euler) * Basis.from_scale(size)
	_push(MESH_BOX, mat_key, fr * Transform3D(b, center))

func add_box_basis(mat_key: String, center: Vector3, basis: Basis, fr: Transform3D = Transform3D.IDENTITY) -> void:
	_push(MESH_BOX, mat_key, fr * Transform3D(basis, center))

func add_cyl(mat_key: String, center: Vector3, radius: float, height: float, yaw: float = 0.0, fr: Transform3D = Transform3D.IDENTITY) -> void:
	var b := Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3(radius, height, radius))
	_push(MESH_CYL, mat_key, fr * Transform3D(b, center))

func add_cyl_lo(mat_key: String, center: Vector3, radius: float, height: float, fr: Transform3D = Transform3D.IDENTITY) -> void:
	var b := Basis.from_scale(Vector3(radius, height, radius))
	_push(MESH_CYL_LO, mat_key, fr * Transform3D(b, center))

func add_cyl_between(mat_key: String, a: Vector3, b: Vector3, radius: float, fr: Transform3D = Transform3D.IDENTITY, lo: bool = false) -> void:
	var d := b - a
	var ln := d.length()
	if ln < 0.001:
		return
	var y_axis := d / ln
	var ref := Vector3.RIGHT if absf(y_axis.x) < 0.9 else Vector3.BACK
	var x_axis := ref.cross(y_axis).normalized()
	var z_axis := x_axis.cross(y_axis).normalized()
	var basis := Basis(x_axis, y_axis, z_axis) * Basis.from_scale(Vector3(radius, ln, radius))
	_push(MESH_CYL_LO if lo else MESH_CYL, mat_key, fr * Transform3D(basis, (a + b) * 0.5))

func add_sphere(mat_key: String, center: Vector3, size: Vector3, fr: Transform3D = Transform3D.IDENTITY) -> void:
	var b := Basis.from_scale(size)
	_push(MESH_SPHERE, mat_key, fr * Transform3D(b, center))

func add_plane(mat_key: String, center: Vector3, size_xz: Vector2, yaw: float = 0.0, fr: Transform3D = Transform3D.IDENTITY) -> void:
	var b := Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3(size_xz.x, 1.0, size_xz.y))
	_push(MESH_PLANE, mat_key, fr * Transform3D(b, center))

func add_mesh_xf(mesh_key: String, mat_key: String, t: Transform3D, fr: Transform3D = Transform3D.IDENTITY) -> void:
	_push(mesh_key, mat_key, fr * t)

## Cabo com catenária simples (vários segmentos finos) entre dois pontos locais.
func add_wire(mat_key: String, a: Vector3, b: Vector3, sag: float, radius: float = 0.018, segs: int = 5, fr: Transform3D = Transform3D.IDENTITY) -> void:
	var prev := a
	for i in range(1, segs + 1):
		var t := float(i) / float(segs)
		var p := a.lerp(b, t)
		p.y -= sag * 4.0 * t * (1.0 - t)
		add_cyl_between(mat_key, prev, p, radius, fr, true)
		prev = p

func batch_count() -> int:
	return _order.size() + _mass_order.size()

func instance_count() -> int:
	var n := 0
	for key in _order:
		n += (_batches[key]["xf"] as Array).size()
	for key in _mass_order:
		n += (_masses[key]["xf"] as Array).size()
	return n

func _emit(holder: Node3D, b: Dictionary, cast_shadow: bool, name_prefix: String = "") -> void:
	var xf: Array = b["xf"]
	if xf.is_empty():
		return
	var mat: Material = _mats.get(b["mat"])
	var mesh: Mesh = _meshes.get(b["mesh"])
	if mat == null or mesh == null:
		return
	var cols: Array = b.get("col", [])
	var tinted := false
	if not cols.is_empty() and mat is BaseMaterial3D:
		tinted = (mat as BaseMaterial3D).vertex_color_use_as_albedo
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = tinted
	mm.mesh = mesh
	mm.instance_count = xf.size()
	for i in xf.size():
		mm.set_instance_transform(i, xf[i])
		if tinted:
			mm.set_instance_color(i, cols[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = name_prefix + String(b["mat"]) + "_" + String(b["mesh"])
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(mmi)

func _merge_by_material(order: Array, source: Dictionary) -> Array:
	# Lotes que compartilham a mesma malha e a mesma instância de material
	# viram um único MultiMesh (reduz draw calls quando há aliases); a cor
	# por instância mantém a variação de tons.
	var groups: Dictionary = {}
	var out: Array = []
	for key in order:
		var b: Dictionary = source[key]
		var mat: Material = _mats.get(b["mat"])
		if mat == null:
			continue
		var gkey := String(b["mesh"]) + "|" + str(mat.get_instance_id())
		if not groups.has(gkey):
			groups[gkey] = {"mesh": b["mesh"], "mat": b["mat"], "xf": [], "col": []}
			out.append(gkey)
		(groups[gkey]["xf"] as Array).append_array(b["xf"])
		(groups[gkey]["col"] as Array).append_array(b.get("col", []))
	var result: Array = []
	for gkey in out:
		result.append(groups[gkey])
	return result

func commit(parent: Node3D, node_name: String = "Batched") -> Node3D:
	var holder := Node3D.new()
	holder.name = node_name
	parent.add_child(holder)
	for b in _merge_by_material(_order, _batches):
		_emit(holder, b, false)
	for b in _merge_by_material(_mass_order, _masses):
		_emit(holder, b, true, "Mass_")
	return holder

func make_multimesh(parent: Node3D, mm_name: String, mesh_key: String, mat: Material, xf: Array) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _meshes[mesh_key]
	mm.instance_count = xf.size()
	for i in xf.size():
		mm.set_instance_transform(i, xf[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = mm_name
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi)
	return mmi
