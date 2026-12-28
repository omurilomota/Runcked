extends RefCounted
## Utilitários de geometria: colisão círculo x caixa (plano XZ) e linha de visão.

static func dxz(a: Vector3, b: Vector3) -> float:
	var dx := a.x - b.x
	var dz := a.z - b.z
	return sqrt(dx * dx + dz * dz)

static func dxz2(ax: float, az: float, bx: float, bz: float) -> float:
	var dx := ax - bx
	var dz := az - bz
	return sqrt(dx * dx + dz * dz)

## Empurra um círculo (raio r) para fora de todas as caixas (x0, x1, z0, z1).
static func resolve_circle(p: Vector3, r: float, boxes: Array) -> Vector3:
	for _iter in 3:
		var moved := false
		for b in boxes:
			var x0: float = b["x0"]
			var x1: float = b["x1"]
			var z0: float = b["z0"]
			var z1: float = b["z1"]
			# Teste rápido de AABB expandida
			if p.x < x0 - r or p.x > x1 + r or p.z < z0 - r or p.z > z1 + r:
				continue
			var cx := clampf(p.x, x0, x1)
			var cz := clampf(p.z, z0, z1)
			var dx := p.x - cx
			var dz := p.z - cz
			var d2 := dx * dx + dz * dz
			if d2 >= r * r:
				continue
			if d2 > 0.000001:
				var d := sqrt(d2)
				var push := r - d
				p.x += dx / d * push
				p.z += dz / d * push
			else:
				# Centro dentro da caixa: empurra pela face mais próxima.
				var dl := p.x - x0
				var dr := x1 - p.x
				var dt := p.z - z0
				var db := z1 - p.z
				var m := minf(minf(dl, dr), minf(dt, db))
				if m == dl:
					p.x = x0 - r
				elif m == dr:
					p.x = x1 + r
				elif m == dt:
					p.z = z0 - r
				else:
					p.z = z1 + r
			moved = true
		if not moved:
			break
	return p

## Distância de um ponto à caixa (XZ). Retorna 0 se estiver dentro.
static func dist_to_box_xz(pos: Vector3, b: Dictionary) -> float:
	var cx := clampf(pos.x, b["x0"], b["x1"])
	var cz := clampf(pos.z, b["z0"], b["z1"])
	return dxz2(pos.x, pos.z, cx, cz)

## Segmento 3D contra caixa (slab test). Retorna true se colide.
static func segment_hits_box(a: Vector3, b: Vector3, box: Dictionary) -> bool:
	var y0: float = box.get("y0", 0.0)
	var minx: float = box["x0"]
	var maxx: float = box["x1"]
	var miny: float = y0
	var maxy: float = y0 + float(box["h"])
	var minz: float = box["z0"]
	var maxz: float = box["z1"]
	var dx := b.x - a.x
	var dy := b.y - a.y
	var dz := b.z - a.z
	var tmin := 0.0
	var tmax := 1.0
	# X
	if absf(dx) < 0.000001:
		if a.x < minx or a.x > maxx:
			return false
	else:
		var t1 := (minx - a.x) / dx
		var t2 := (maxx - a.x) / dx
		if t1 > t2:
			var tmp := t1
			t1 = t2
			t2 = tmp
		tmin = maxf(tmin, t1)
		tmax = minf(tmax, t2)
		if tmin > tmax:
			return false
	# Y
	if absf(dy) < 0.000001:
		if a.y < miny or a.y > maxy:
			return false
	else:
		var t1y := (miny - a.y) / dy
		var t2y := (maxy - a.y) / dy
		if t1y > t2y:
			var tmpy := t1y
			t1y = t2y
			t2y = tmpy
		tmin = maxf(tmin, t1y)
		tmax = minf(tmax, t2y)
		if tmin > tmax:
			return false
	# Z
	if absf(dz) < 0.000001:
		if a.z < minz or a.z > maxz:
			return false
	else:
		var t1z := (minz - a.z) / dz
		var t2z := (maxz - a.z) / dz
		if t1z > t2z:
			var tmpz := t1z
			t1z = t2z
			t2z = tmpz
		tmin = maxf(tmin, t1z)
		tmax = minf(tmax, t2z)
		if tmin > tmax:
			return false
	return tmin <= 1.0 and tmax >= 0.0

## Linha de visão 3D: true se nada bloquear entre a e b.
static func los_clear(a: Vector3, b: Vector3, boxes: Array) -> bool:
	for box in boxes:
		if segment_hits_box(a, b, box):
			return false
	return true

## Segmento 2D (plano XZ) contra um retângulo.
static func segment_hits_rect_xz(ax: float, az: float, bx: float, bz: float, x0: float, x1: float, z0: float, z1: float) -> bool:
	var dx := bx - ax
	var dz := bz - az
	var tmin := 0.0
	var tmax := 1.0
	if absf(dx) < 0.000001:
		if ax < x0 or ax > x1:
			return false
	else:
		var t1 := (x0 - ax) / dx
		var t2 := (x1 - ax) / dx
		if t1 > t2:
			var tmp := t1
			t1 = t2
			t2 = tmp
		tmin = maxf(tmin, t1)
		tmax = minf(tmax, t2)
		if tmin > tmax:
			return false
	if absf(dz) < 0.000001:
		if az < z0 or az > z1:
			return false
	else:
		var t1z := (z0 - az) / dz
		var t2z := (z1 - az) / dz
		if t1z > t2z:
			var tmpz := t1z
			t1z = t2z
			t2z = tmpz
		tmin = maxf(tmin, t1z)
		tmax = minf(tmax, t2z)
		if tmin > tmax:
			return false
	return tmin <= 1.0 and tmax >= 0.0

## Linha de visão no plano XZ (ignora altura): true se nada bloquear.
static func los_clear_xz(a: Vector3, b: Vector3, boxes: Array) -> bool:
	for box in boxes:
		if segment_hits_rect_xz(a.x, a.z, b.x, b.z, box["x0"], box["x1"], box["z0"], box["z1"]):
			return false
	return true

## Distância de um ponto (px, pz) ao segmento (ax, az)-(bx, bz) no plano XZ.
static func dist_point_segment_xz(px: float, pz: float, ax: float, az: float, bx: float, bz: float) -> float:
	var vx := bx - ax
	var vz := bz - az
	var wx := px - ax
	var wz := pz - az
	var len2 := vx * vx + vz * vz
	var t := 0.0
	if len2 > 0.000001:
		t = clampf((wx * vx + wz * vz) / len2, 0.0, 1.0)
	var cx := ax + vx * t
	var cz := az + vz * t
	return dxz2(px, pz, cx, cz)

## Limita o ângulo (radianos) ao intervalo [-PI, PI].
static func wrap_angle(a: float) -> float:
	return wrapf(a, -PI, PI)

## Yaw (Godot: -Z é a frente) que aponta para a direção XZ informada.
static func yaw_from_dir(dir: Vector3) -> float:
	return atan2(-dir.x, -dir.z)

static func dir_from_yaw(yaw: float) -> Vector3:
	return Vector3(-sin(yaw), 0.0, -cos(yaw))

## Interpola o yaw atual em direção ao alvo com limite de velocidade angular.
static func turn_toward(current: float, target: float, max_step: float) -> float:
	var diff := wrapf(target - current, -PI, PI)
	if absf(diff) <= max_step:
		return target
	return wrap_angle(current + signf(diff) * max_step)
