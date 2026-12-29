extends RefCounted
## Primitivas e materiais compartilhados pelo viewmodel em primeira pessoa.
## As malhas do viewmodel vivem na layer 2 para que a luz de preenchimento
## presa à câmera ilumine só os braços/ferramentas, sem tocar no mundo.

const UI = preload("res://scripts/ui/design.gd")

const VM_LAYER := 2

static func mat(color: Color, roughness: float = 0.65, metallic: float = 0.0, emission: Color = Color(0, 0, 0), emission_energy: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	m.metallic = metallic
	if emission_energy > 0.0:
		m.emission_enabled = true
		m.emission = emission
		m.emission_energy_multiplier = emission_energy
	return m

static func rim(m: StandardMaterial3D, amount: float = 0.55, tint: float = 0.35) -> StandardMaterial3D:
	m.rim_enabled = true
	m.rim = amount
	m.rim_tint = tint
	return m

static func glass(color: Color, alpha: float, emission: Color, energy: float) -> StandardMaterial3D:
	var m := mat(Color(color.r, color.g, color.b, alpha), 0.08, 0.12, emission, energy)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

static func _mi(mesh: PrimitiveMesh, material: Material, pos: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material
	mi.position = pos
	mi.layers = VM_LAYER
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

static func box(size: Vector3, material: Material, pos: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = size
	return _mi(b, material, pos)

static func capsule(radius: float, height: float, material: Material, pos: Vector3 = Vector3.ZERO, radial: int = 14, rings: int = 6) -> MeshInstance3D:
	var c := CapsuleMesh.new()
	c.radius = radius
	c.height = maxf(height, radius * 2.0 + 0.001)
	c.radial_segments = radial
	c.rings = rings
	return _mi(c, material, pos)

static func cylinder(top_radius: float, bottom_radius: float, height: float, material: Material, pos: Vector3 = Vector3.ZERO, segs: int = 12) -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.top_radius = top_radius
	c.bottom_radius = bottom_radius
	c.height = height
	c.radial_segments = segs
	c.rings = 1
	return _mi(c, material, pos)

static func sphere(radius: float, material: Material, pos: Vector3 = Vector3.ZERO, segs: int = 14, rings: int = 7) -> MeshInstance3D:
	var s := SphereMesh.new()
	s.radius = radius
	s.height = radius * 2.0
	s.radial_segments = segs
	s.rings = rings
	return _mi(s, material, pos)

static func torus(inner_radius: float, outer_radius: float, material: Material, pos: Vector3 = Vector3.ZERO, rings: int = 16, ring_segs: int = 6) -> MeshInstance3D:
	var t := TorusMesh.new()
	t.inner_radius = inner_radius
	t.outer_radius = outer_radius
	t.rings = rings
	t.ring_segments = ring_segs
	return _mi(t, material, pos)

static func prism(size: Vector3, material: Material, pos: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var p := PrismMesh.new()
	p.size = size
	return _mi(p, material, pos)

## Cápsula esticada entre dois pontos (barras, hastes, ganchos).
static func rod(a: Vector3, b: Vector3, radius: float, material: Material, radial: int = 10) -> MeshInstance3D:
	var d := b - a
	var length := maxf(d.length(), 0.001)
	var mi := capsule(radius, length + radius * 1.1, material, (a + b) * 0.5, radial)
	var y := d / length
	var x := y.cross(Vector3(0, 0, 1))
	if x.length() < 0.05:
		x = y.cross(Vector3(1, 0, 0))
	x = x.normalized()
	var z := x.cross(y).normalized()
	mi.basis = Basis(x, y, z)
	return mi

## Orienta uma malha (que nasce ao longo de +Y) para apontar em `dir`.
static func align_y(mi: MeshInstance3D, dir: Vector3) -> void:
	var y := dir.normalized()
	var x := y.cross(Vector3(0, 0, 1))
	if x.length() < 0.05:
		x = y.cross(Vector3(1, 0, 0))
	x = x.normalized()
	var z := x.cross(y).normalized()
	mi.basis = Basis(x, y, z)
