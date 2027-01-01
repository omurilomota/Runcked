extends Node
## Toca os efeitos sonoros da biblioteca CC0 (Sfx) com pool de players 2D/3D,
## ambiência noturna em loop, camada de tensão e batimento cardíaco reativo à
## proximidade do vigia. Barramentos: UI (play_ui), SFX (mundo/feedbacks),
## Ambient (ambiência) e Music (tensão); o Master tem compressor + limitador
## em default_bus_layout.tres. As variações de amostra são sorteadas pelo Sfx
## e ganham jitter de pitch (±4%) e volume (±1 dB) para não soar repetitivo.

const Sfx = preload("res://scripts/world/sfx.gd")

const BUS_UI := "UI"
const BUS_SFX := "SFX"
const BUS_AMBIENT := "Ambient"
const BUS_MUSIC := "Music"

const AMBIENT_CITY_DB := -17.0
const AMBIENT_CRICKETS_DB := -21.0
const AMBIENT_PROCEDURAL_DB := -10.0
const AMBIENT_PROCEDURAL_BED_DB := -18.0
const TENSION_DB := -10.0
const SILENCE_DB := -80.0
const TENSION_FADE_RATE := 38.0

## Batimento cardíaco: audível a partir de HEARTBEAT_RANGE metros; em
## perseguição o piso garante que ele continue presente mesmo com o vigia longe.
const HEARTBEAT_RANGE := 12.0
const HEARTBEAT_MIN_DB := -25.0
const HEARTBEAT_MAX_DB := -3.0
const HEARTBEAT_MIN_PITCH := 0.88
const HEARTBEAT_MAX_PITCH := 1.5
const HEARTBEAT_CHASE_FLOOR := 0.66
const HEARTBEAT_FADE_IN_RATE := 40.0
const HEARTBEAT_FADE_OUT_RATE := 34.0
const HEARTBEAT_PITCH_RATE := 0.6

const POOL_3D_SIZE := 14
const POOL_2D_SIZE := 8
const STEP_VOLUME_DB := -11.0
const DOOR_VOLUME_DB := -3.0
const GATE_VOLUME_DB := 0.0
const ITEM_VOLUME_DB := -5.0
const BOTTLE_BREAK_DB := 6.0
const STINGER_VOLUME_DB := -4.0
const UI_VOLUME_DB := -6.0
const STEP_PITCH_JITTER := 0.05

var _pool3d: Array = []
var _pool2d: Array = []
var _next3d := 0
var _next2d := 0
var _step_surface := "asphalt"
var _ambient_players: Array = []
var _tension_player: AudioStreamPlayer
var _tension_target := SILENCE_DB
var _tension_current := SILENCE_DB
var _heartbeat_player: AudioStreamPlayer
var _heartbeat_target_db := SILENCE_DB
var _heartbeat_current_db := SILENCE_DB
var _heartbeat_target_pitch := HEARTBEAT_MIN_PITCH
var _heartbeat_current_pitch := HEARTBEAT_MIN_PITCH

func _ready() -> void:
	for i in POOL_3D_SIZE:
		var p := AudioStreamPlayer3D.new()
		p.unit_size = 6.0
		p.max_distance = 42.0
		p.max_db = 3.0
		p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		_set_bus(p, BUS_SFX)
		add_child(p)
		_pool3d.append(p)
	for i in POOL_2D_SIZE:
		var p2 := AudioStreamPlayer.new()
		_set_bus(p2, BUS_UI)
		add_child(p2)
		_pool2d.append(p2)
	_start_ambient()
	_tension_player = AudioStreamPlayer.new()
	_tension_player.name = "Tension"
	_set_bus(_tension_player, BUS_MUSIC)
	_tension_player.stream = Sfx.tension_stream()
	_tension_player.volume_db = SILENCE_DB
	add_child(_tension_player)
	_heartbeat_player = AudioStreamPlayer.new()
	_heartbeat_player.name = "Heartbeat"
	_set_bus(_heartbeat_player, BUS_SFX)
	_heartbeat_player.stream = Sfx.heartbeat_stream()
	_heartbeat_player.volume_db = SILENCE_DB
	_heartbeat_player.pitch_scale = HEARTBEAT_MIN_PITCH
	add_child(_heartbeat_player)
	set_process(true)

func _start_ambient() -> void:
	# Camada 1: ruído urbano CC0 (ou loop procedural completo como fallback).
	var used_external := false
	if _file_available(Sfx.AMBIENT_PATH):
		_start_ambient_layer("AmbientCity", Sfx.ambient_stream(), AMBIENT_CITY_DB)
		used_external = true
	else:
		_start_ambient_layer("AmbientProcedural", Sfx.ambient_stream(), AMBIENT_PROCEDURAL_DB)
	# Camada 2: grilos CC0. Sem o arquivo, a síntese procedural cobre o fundo.
	var crickets := Sfx.crickets_stream()
	if crickets != null:
		_start_ambient_layer("AmbientCrickets", crickets, AMBIENT_CRICKETS_DB)
	elif used_external:
		_start_ambient_layer("AmbientProceduralBed", Sfx.ambient_stream(), AMBIENT_PROCEDURAL_BED_DB)

func _start_ambient_layer(node_name: String, stream: AudioStream, volume_db: float) -> void:
	var p := AudioStreamPlayer.new()
	p.name = node_name
	p.stream = stream
	p.volume_db = volume_db
	_set_bus(p, BUS_AMBIENT)
	add_child(p)
	p.play()
	_ambient_players.append(p)

func _file_available(res_path: String) -> bool:
	if ResourceLoader.exists(res_path):
		return true
	return FileAccess.file_exists(ProjectSettings.globalize_path(res_path))

func _set_bus(p, bus_name: String) -> void:
	if AudioServer.get_bus_index(bus_name) >= 0:
		p.bus = bus_name

## Liga/desliga o loop de tensão (chamado quando o vigia se aproxima).
func set_tension(active: bool) -> void:
	_tension_target = TENSION_DB if active else SILENCE_DB
	if active and _tension_player != null and not _tension_player.playing:
		_tension_current = -60.0
		_tension_player.volume_db = _tension_current
		_tension_player.play()

func is_tension_active() -> bool:
	return _tension_target > SILENCE_DB

## Informa a distância até o vigia mais próximo (metros; negativo silencia) e
## se ele está perseguindo. O batimento acelera e sobe de volume conforme o
## vigia se aproxima de HEARTBEAT_RANGE; em perseguição nunca fica abaixo de
## HEARTBEAT_CHASE_FLOOR. Pode ser chamado todo frame (só faz aritmética).
func set_guard_proximity(distance: float, chasing: bool) -> void:
	var near := 0.0
	if distance >= 0.0:
		near = clampf(1.0 - distance / HEARTBEAT_RANGE, 0.0, 1.0)
	if chasing:
		near = maxf(near, HEARTBEAT_CHASE_FLOOR)
	if near <= 0.0:
		_heartbeat_target_db = SILENCE_DB
		_heartbeat_target_pitch = HEARTBEAT_MIN_PITCH
		return
	var p := pow(near, 0.85)
	_heartbeat_target_db = lerpf(HEARTBEAT_MIN_DB, HEARTBEAT_MAX_DB, p)
	_heartbeat_target_pitch = lerpf(HEARTBEAT_MIN_PITCH, HEARTBEAT_MAX_PITCH, p)

func is_guard_proximity_active() -> bool:
	return _heartbeat_target_db > SILENCE_DB

func _process(delta: float) -> void:
	_update_tension(delta)
	_update_heartbeat(delta)

func _update_tension(delta: float) -> void:
	if _tension_player == null:
		return
	if _tension_current != _tension_target:
		_tension_current = move_toward(_tension_current, _tension_target, delta * TENSION_FADE_RATE)
		_tension_player.volume_db = _tension_current
	if _tension_target <= SILENCE_DB and _tension_current <= SILENCE_DB + 0.1 and _tension_player.playing:
		_tension_player.stop()

func _update_heartbeat(delta: float) -> void:
	if _heartbeat_player == null:
		return
	var fade_rate := HEARTBEAT_FADE_IN_RATE if _heartbeat_target_db > _heartbeat_current_db else HEARTBEAT_FADE_OUT_RATE
	_heartbeat_current_db = move_toward(_heartbeat_current_db, _heartbeat_target_db, delta * fade_rate)
	_heartbeat_current_pitch = move_toward(_heartbeat_current_pitch, _heartbeat_target_pitch, delta * HEARTBEAT_PITCH_RATE)
	_heartbeat_player.volume_db = _heartbeat_current_db
	_heartbeat_player.pitch_scale = _heartbeat_current_pitch
	if _heartbeat_target_db > SILENCE_DB:
		if not _heartbeat_player.playing:
			_heartbeat_current_db = maxf(_heartbeat_current_db, -46.0)
			_heartbeat_player.volume_db = _heartbeat_current_db
			_heartbeat_player.play()
	elif _heartbeat_current_db <= SILENCE_DB + 0.1 and _heartbeat_player.playing:
		_heartbeat_player.stop()

## Efeito posicional (AudioStreamPlayer3D no barramento SFX). Prefere uma voz
## livre do pool para um som curto (ex.: garrafa quebrando) não ser cortado
## pelo passo seguinte; sem voz livre, reaproveita a mais antiga (round-robin).
func play_at(kind: String, pos: Vector3, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	if _pool3d.is_empty():
		return
	var idx3 := _free3d_index()
	var p: AudioStreamPlayer3D = _pool3d[idx3]
	if not _assign(p, kind, pitch, BUS_SFX):
		return
	p.global_position = pos + Vector3(0.0, 1.0, 0.0)
	p.volume_db = volume_db + _jitter_db()
	p.play()

func _free3d_index() -> int:
	for k in _pool3d.size():
		var idx: int = (_next3d + k) % _pool3d.size()
		if not (_pool3d[idx] as AudioStreamPlayer3D).playing:
			_next3d = (idx + 1) % _pool3d.size()
			return idx
	var old := _next3d
	_next3d = (_next3d + 1) % _pool3d.size()
	return old

## Garrafa quebrando: one-shot 3D destacado (o vidro é o alarme de distração
## do jogo, precisa atravessar o corredor e não sumir na ambiência).
func play_bottle_break(pos: Vector3, volume_db: float = BOTTLE_BREAK_DB) -> void:
	play_at("bottle_break", pos, volume_db)

## Efeito não posicional de interface (AudioStreamPlayer no barramento UI).
func play_ui(kind: String, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	play_2d(kind, volume_db, pitch, BUS_UI)

## Efeito não posicional genérico; padrão no barramento SFX.
func play_2d(kind: String, volume_db: float = 0.0, pitch: float = 1.0, bus_name: String = BUS_SFX) -> void:
	if _pool2d.is_empty():
		return
	var p: AudioStreamPlayer = _pool2d[_next2d]
	_next2d = (_next2d + 1) % _pool2d.size()
	if not _assign(p, kind, pitch, bus_name):
		return
	p.volume_db = volume_db + _jitter_db()
	p.play()

## Alias explícito para fontes do mundo; use play_at para escolher a posição.
func play_3d(kind: String, pos: Vector3, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	play_at(kind, pos, volume_db, pitch)

## Superfície padrão dos passos locais (game_view chama play_ui/play_at("step")).
func set_step_surface(surface: String) -> void:
	if Sfx.STEP_SURFACES.has(surface):
		_step_surface = surface

func get_step_surface() -> String:
	return _step_surface

## Passos posicionais com superfície explícita (asfalto/concreto/terra/grama).
func play_step_at(pos: Vector3, surface: String = "", volume_db: float = STEP_VOLUME_DB, pitch: float = 1.0) -> void:
	var s := surface if not surface.is_empty() else _step_surface
	play_at(Sfx.step_kind(s), pos, volume_db, pitch)

## Portas posicionais: action = "open", "close", "lock", "locked", "force".
func play_door_at(pos: Vector3, action: String = "open", volume_db: float = DOOR_VOLUME_DB) -> void:
	play_at("door_" + action, pos, volume_db)

## Portões metálicos posicionais: action = "unlock", "open", "close".
func play_gate_at(pos: Vector3, action: String = "open", volume_db: float = GATE_VOLUME_DB) -> void:
	play_at("gate_" + action, pos, volume_db)

## Rotas de fuga posicionais: action = "fence_cut", "drain_pry".
func play_route_at(pos: Vector3, action: String = "fence_cut", volume_db: float = 0.0) -> void:
	play_at(action, pos, volume_db)

## Coleta posicional: item = "key", "crowbar", "cutter", "bottle".
func play_item_at(pos: Vector3, item: String = "key", volume_db: float = ITEM_VOLUME_DB) -> void:
	play_at("pickup_" + item, pos, volume_db)

## Stingers de partida (escape/win/lose/alarm) no barramento UI.
func play_stinger(kind: String, volume_db: float = STINGER_VOLUME_DB) -> void:
	play_ui(kind, volume_db)

## Atalho para sons de interface: kind = "hover", "click" ou "error".
func play_ui_sound(kind: String, volume_db: float = UI_VOLUME_DB) -> void:
	var resolved := kind if kind.begins_with("ui_") else "ui_" + kind
	play_ui(resolved, volume_db)

func _assign(p, kind: String, pitch: float, bus_name: String) -> bool:
	var stream_kind := kind
	var jitter := STEP_PITCH_JITTER if kind == "step" else Sfx.PITCH_JITTER
	if kind == "step":
		stream_kind = Sfx.step_kind(_step_surface)
	var stream: AudioStream = Sfx.pick(stream_kind)
	if stream == null:
		return false
	p.stream = stream
	p.pitch_scale = clampf(pitch * (1.0 + randf_range(-jitter, jitter)), 0.25, 4.0)
	_set_bus(p, bus_name)
	return true

func _jitter_db() -> float:
	return randf_range(-Sfx.VOLUME_JITTER_DB, Sfx.VOLUME_JITTER_DB)
