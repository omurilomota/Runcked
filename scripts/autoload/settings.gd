extends Node
## Configurações locais do jogador (salvas em user://settings.cfg).

const PATH := "user://settings.cfg"

var mouse_sensitivity := 0.0022
var master_volume := 0.8
var music_volume := 1.0
var sfx_volume := 1.0
var ambient_volume := 1.0
var ui_volume := 1.0
var fullscreen := false
var player_name := "Fugitivo"
var show_fps := false

func _ready() -> void:
	load_settings()
	apply()

func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK:
		return
	mouse_sensitivity = float(cfg.get_value("input", "mouse_sensitivity", mouse_sensitivity))
	master_volume = float(cfg.get_value("audio", "master_volume", master_volume))
	music_volume = float(cfg.get_value("audio", "music_volume", music_volume))
	sfx_volume = float(cfg.get_value("audio", "sfx_volume", sfx_volume))
	ambient_volume = float(cfg.get_value("audio", "ambient_volume", ambient_volume))
	ui_volume = float(cfg.get_value("audio", "ui_volume", ui_volume))
	fullscreen = bool(cfg.get_value("video", "fullscreen", fullscreen))
	player_name = str(cfg.get_value("player", "name", player_name))
	show_fps = bool(cfg.get_value("video", "show_fps", show_fps))
	mouse_sensitivity = clampf(mouse_sensitivity, 0.0004, 0.01)
	master_volume = clampf(master_volume, 0.0, 1.0)
	music_volume = clampf(music_volume, 0.0, 1.0)
	sfx_volume = clampf(sfx_volume, 0.0, 1.0)
	ambient_volume = clampf(ambient_volume, 0.0, 1.0)
	ui_volume = clampf(ui_volume, 0.0, 1.0)
	if player_name.strip_edges() == "":
		player_name = "Fugitivo"

func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("input", "mouse_sensitivity", mouse_sensitivity)
	cfg.set_value("audio", "master_volume", master_volume)
	cfg.set_value("audio", "music_volume", music_volume)
	cfg.set_value("audio", "sfx_volume", sfx_volume)
	cfg.set_value("audio", "ambient_volume", ambient_volume)
	cfg.set_value("audio", "ui_volume", ui_volume)
	cfg.set_value("video", "fullscreen", fullscreen)
	cfg.set_value("player", "name", player_name)
	cfg.set_value("video", "show_fps", show_fps)
	cfg.save(PATH)

func apply() -> void:
	apply_audio()
	apply_fullscreen()

func apply_audio() -> void:
	_set_bus_volume("Master", master_volume)
	_set_bus_volume("Music", music_volume)
	_set_bus_volume("SFX", sfx_volume)
	_set_bus_volume("Ambient", ambient_volume)
	_set_bus_volume("UI", ui_volume)

func _set_bus_volume(bus_name: String, volume: float) -> void:
	var bus := AudioServer.get_bus_index(bus_name)
	if bus >= 0:
		AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(volume, 0.0001)))
		AudioServer.set_bus_mute(bus, volume <= 0.001)

func apply_fullscreen() -> void:
	if DisplayServer.get_name() == "headless":
		return
	if OS.has_feature("web"):
		# No navegador, o modo tela cheia depende de gesto do usuário.
		var js := "if (%s) { if (document.fullscreenElement) { document.exitFullscreen(); } else if (document.documentElement.requestFullscreen) { document.documentElement.requestFullscreen().catch(function(){}); } }" % ("true" if fullscreen else "false")
		var bridge := Engine.get_singleton("JavaScriptBridge") if Engine.has_singleton("JavaScriptBridge") else null
		if bridge != null:
			bridge.eval(js)
		return
	var mode := DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
	if DisplayServer.window_get_mode() != mode:
		DisplayServer.window_set_mode(mode)
