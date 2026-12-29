extends RefCounted
## Helpers de construção compartilhados pelos mapas (caixas, paredes com vãos e
## caixa de colisão de portas).

const THICK := 0.4
const WALL_H := 4.0

static func box(boxes: Array, x0: float, x1: float, z0: float, z1: float, h: float = WALL_H, kind: String = "wall", y0: float = 0.0) -> void:
	boxes.append({"x0": x0, "x1": x1, "z0": z0, "z1": z1, "h": h, "kind": kind, "y0": y0})

static func wall_x(boxes: Array, z: float, x0: float, x1: float, gaps: Array = [], h: float = WALL_H, kind: String = "wall", thick: float = THICK) -> void:
	var cur := x0
	var sorted := gaps.duplicate()
	sorted.sort_custom(func(a, b): return float(a[0]) < float(b[0]))
	for g in sorted:
		var g0: float = g[0]
		var g1: float = g[1]
		if g0 > cur + 0.01:
			box(boxes, cur, minf(g0, x1), z - thick * 0.5, z + thick * 0.5, h, kind)
		cur = maxf(cur, g1)
	if cur < x1 - 0.01:
		box(boxes, cur, x1, z - thick * 0.5, z + thick * 0.5, h, kind)

static func wall_z(boxes: Array, x: float, z0: float, z1: float, gaps: Array = [], h: float = WALL_H, kind: String = "wall", thick: float = THICK) -> void:
	var cur := z0
	var sorted := gaps.duplicate()
	sorted.sort_custom(func(a, b): return float(a[0]) < float(b[0]))
	for g in sorted:
		var g0: float = g[0]
		var g1: float = g[1]
		if g0 > cur + 0.01:
			box(boxes, x - thick * 0.5, x + thick * 0.5, cur, minf(g0, z1), h, kind)
		cur = maxf(cur, g1)
	if cur < z1 - 0.01:
		box(boxes, x - thick * 0.5, x + thick * 0.5, cur, z1, h, kind)

## Caixa 2D/3D ocupada por uma porta fechada. Usa a espessura declarada na porta
## ("thick") para casar exatamente com o vão da parede; padrão é THICK.
static func door_box(door: Dictionary) -> Dictionary:
	var x: float = door["x"]
	var z: float = door["z"]
	var w: float = door["w"]
	var h: float = door["h"]
	var thick: float = float(door.get("thick", THICK))
	if door["axis"] == "x":
		return {"x0": x - w * 0.5, "x1": x + w * 0.5, "z0": z - thick * 0.5, "z1": z + thick * 0.5, "h": h, "y0": 0.0, "kind": "door", "id": door["id"]}
	return {"x0": x - thick * 0.5, "x1": x + thick * 0.5, "z0": z - w * 0.5, "z1": z + w * 0.5, "h": h, "y0": 0.0, "kind": "door", "id": door["id"]}

## Lista compacta de [x0, x1, z0, z1] para colisão no plano XZ.
static func rect_of(box: Dictionary) -> Array:
	return [box["x0"], box["x1"], box["z0"], box["z1"]]
