extends Node
## Toca os sons sintetizados: pool de players 2D e 3D, além da ambiência
## noturna em loop. A ambiência usa os loops CC0 de assets/audio/ (volume
## baixo) e cai para a síntese procedural se o arquivo não existir.

const Sfx = preload("res://scripts/world/sfx.gd")

const AMBIENT_CITY_PATH := "res://assets/audio/amb_city.ogg"
const AMBIENT_CRICKETS_PATH := "res://assets/audio/amb_crickets.mp3"
const TENSION_PATH := "res://assets/audio/tense_suspense.ogg"

const AMBIENT_CITY_DB := -17.0
const AMBIENT_CRICKETS_DB := -21.0
const AMBIENT_PROCEDURAL_DB := -10.0
const AMBIENT_PROCEDURAL_BED_DB := -18.0
const TENSION_DB := -10.0
const SILENCE_DB := -80.0

var _pool3d: Array = []
var _pool2d: Array = []
var _next3d := 0
var _next2d := 0
var _ambient_players: Array = []
var _tension_player: AudioStreamPlayer
var _tension_target := SILENCE_DB
var _tension_current := SILENCE_DB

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
	_start_ambient()
	_tension_player = AudioStreamPlayer.new()
	_tension_player.name = "Tension"
	_tension_player.stream = _load_loop(TENSION_PATH, "tension")
	_tension_player.volume_db = SILENCE_DB
	add_child(_tension_player)
	set_process(true)

func _start_ambient() -> void:
	# Camada 1: ruído urbano CC0 (ou loop procedural completo como fallback).
	var used_external := false
	var city := _load_loop(AMBIENT_CITY_PATH, "")
	if city != null:
		_start_ambient_layer("AmbientCity", city, AMBIENT_CITY_DB)
		used_external = true
	else:
		_start_ambient_layer("AmbientProcedural", Sfx.ambient_stream(), AMBIENT_PROCEDURAL_DB)
	# Camada 2: grilos CC0. Sem o arquivo, a síntese procedural cobre o fundo.
	var crickets := _load_loop(AMBIENT_CRICKETS_PATH, "")
	if crickets != null:
		_start_ambient_layer("AmbientCrickets", crickets, AMBIENT_CRICKETS_DB)
	elif used_external:
		_start_ambient_layer("AmbientProcedural", Sfx.ambient_stream(), AMBIENT_PROCEDURAL_BED_DB)

func _start_ambient_layer(node_name: String, stream: AudioStream, volume_db: float) -> void:
	var p := AudioStreamPlayer.new()
	p.name = node_name
	p.stream = stream
	p.volume_db = volume_db
	add_child(p)
	p.play()
	_ambient_players.append(p)

func _load_loop(path: String, fallback_kind: String) -> AudioStream:
	var stream: AudioStream = null
	if ResourceLoader.exists(path):
		var loaded = load(path)
		if loaded is AudioStream:
			stream = loaded
	if stream == null and not fallback_kind.is_empty():
		stream = Sfx.stream(fallback_kind)
	if stream == null:
		return null
	if stream is AudioStreamOggVorbis:
		stream.loop = true
	elif stream is AudioStreamMP3:
		stream.loop = true
	elif stream is AudioStreamWAV:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		var bytes_per_frame := 4 if stream.stereo else 2
		if stream.loop_end <= 0 and bytes_per_frame > 0:
			stream.loop_end = stream.data.size() / bytes_per_frame
	return stream

## Liga/desliga o loop de tensão (chamado quando o vigia se aproxima).
func set_tension(active: bool) -> void:
	_tension_target = TENSION_DB if active else SILENCE_DB
	if active and _tension_player != null and not _tension_player.playing:
		_tension_current = -60.0
		_tension_player.volume_db = _tension_current
		_tension_player.play()

func is_tension_active() -> bool:
	return _tension_target > SILENCE_DB

func _process(delta: float) -> void:
	if _tension_player == null:
		return
	if absf(_tension_current - _tension_target) > 0.05:
		_tension_current = move_toward(_tension_current, _tension_target, delta * 26.0)
		_tension_player.volume_db = _tension_current
		if _tension_target <= SILENCE_DB and _tension_current <= SILENCE_DB + 0.1 and _tension_player.playing:
			_tension_player.stop()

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
