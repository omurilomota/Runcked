extends Node
## Toca os sons sintetizados: pool de players 2D e 3D.

const Sfx = preload("res://scripts/world/sfx.gd")

var _pool3d: Array = []
var _pool2d: Array = []
var _next3d := 0
var _next2d := 0

func _ready() -> void:
	for i in 14:
		var p := AudioStreamPlayer3D.new()
		p.unit_size = 6.0
		p.max_distance = 42.0
		p.max_db = 3.0
		p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		add_child(p)
		_pool3d.append(p)
	for i in 6:
		var p2 := AudioStreamPlayer.new()
		add_child(p2)
		_pool2d.append(p2)

func play_at(kind: String, pos: Vector3, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	if _pool3d.is_empty():
		return
	var p: AudioStreamPlayer3D = _pool3d[_next3d]
	_next3d = (_next3d + 1) % _pool3d.size()
	p.stream = Sfx.stream(kind)
	p.global_position = pos + Vector3(0.0, 1.0, 0.0)
	p.volume_db = volume_db
	p.pitch_scale = pitch
	p.play()

func play_ui(kind: String, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	if _pool2d.is_empty():
		return
	var p: AudioStreamPlayer = _pool2d[_next2d]
	_next2d = (_next2d + 1) % _pool2d.size()
	p.stream = Sfx.stream(kind)
	p.volume_db = volume_db
	p.pitch_scale = pitch
	p.play()
