extends RefCounted
## Módulo de compatibilidade dos mapas.
## Os dados vivem em scripts/core/maps/ (map_bairro.gd, map_escola.gd) e são
## escolhidos via MapRegistry. Aqui ficam os helpers históricos (door_box,
## build, _box/_wall_x/_wall_z) que outros scripts ainda importam.

const MapRegistry = preload("res://scripts/core/map_registry.gd")
const MB = preload("res://scripts/core/maps/map_build.gd")

const THICK := 0.4
const WALL_H := 4.0
const BUILDING_H := 5.0
const DOOR_H := 2.4
const GATE_H := 3.0
const THIN_WALL_H := 2.6

## Dados do mapa pedido (id vazio ou desconhecido = mapa padrão, a Escola).
static func build(id: String = "") -> Dictionary:
	return MapRegistry.get_map(id)

## Caixa de colisão de uma porta fechada (casa com o vão e a espessura da parede).
static func door_box(door: Dictionary) -> Dictionary:
	return MB.door_box(door)

## Lista compacta de [x0, x1, z0, z1] para colisão no plano XZ.
static func rect_of(box: Dictionary) -> Array:
	return MB.rect_of(box)

static func _box(boxes: Array, x0: float, x1: float, z0: float, z1: float, h: float = WALL_H, kind: String = "wall", y0: float = 0.0) -> void:
	MB.box(boxes, x0, x1, z0, z1, h, kind, y0)

static func _wall_x(boxes: Array, z: float, x0: float, x1: float, gaps: Array = [], h: float = WALL_H, kind: String = "wall", thick: float = THICK) -> void:
	MB.wall_x(boxes, z, x0, x1, gaps, h, kind, thick)

static func _wall_z(boxes: Array, x: float, z0: float, z1: float, gaps: Array = [], h: float = WALL_H, kind: String = "wall", thick: float = THICK) -> void:
	MB.wall_z(boxes, x, z0, z1, gaps, h, kind, thick)
