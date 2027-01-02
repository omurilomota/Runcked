extends Node
## Configurações locais do jogador (salvas em user://settings.cfg).

const PATH := "user://settings.cfg"
const MAP_REGISTRY_PATH := "res://scripts/core/map_registry.gd"
const DEFAULT_MAP_ID := "escola"
# Usado só enquanto o registro de mapas não está disponível (ex.: branch isolada).
const FALLBACK_MAPS := [
	{"id": "escola", "name": "Escola Municipal", "blurb": "Portaria, pátio, quadra e refeitório."},
	{"id": "mercado", "name": "Mercado Municipal", "blurb": "Salão de vendas, doca de carga, câmara fria e estacionamento."},
	{"id": "estacao", "name": "Estação Linha Morta", "blurb": "Plataforma com trilhos, pátio de cargas, saguão com cancelas e túnel."},
	{"id": "hospital", "name": "Hospital São Camilo", "blurb": "Enfermaria, UTI, centro cirúrgico, recepção, farmácia e estacionamento."},
	{"id": "fazenda", "name": "Fazenda Santa Helena", "blurb": "Celeiro, galinheiro, curral com cerca elétrica, horta, casa, silo, pasto e estufa."},
	{"id": "bairro", "name": "Bairro Abandonado", "blurb": "O bairro original, com oficina, mercado e garagem."},
]

## Textos das dicas contextuais de primeira vez (id -> texto curto).
const TIP_TEXTS := {
	"item": "E para pegar o item.",
	"locked": "Selecione a ferramenta [1/2/3] e segure E junto à rota para destrancá-la.",
	"alarm": "O vigia vai investigar a rota — aproveite os 22 s.",
	"stamina": "Fôlego baixo — pare de correr para recuperar.",
	"hideout": "E para se esconder: olhe em volta de dentro do esconderijo.",
	"bottle": "Clique para arremessar e atrair o vigia.",
}

var mouse_sensitivity := 0.0022
var master_volume := 0.8
var music_volume := 1.0
var sfx_volume := 1.0
var ambient_volume := 1.0
var ui_volume := 1.0
var fullscreen := false
var player_name := "Fugitivo"
var show_fps := false
# Mapa padrão das partidas offline e do treino (id do registro de mapas).
var map_id := DEFAULT_MAP_ID
# Onboarding (persistido em [onboarding]): treino concluído e dicas de primeira vez já vistas.
var tutorial_done := false
var tips_seen: Dictionary = {}
# Caminho do arquivo; testes podem apontar para um perfil temporário.
var settings_path := PATH

func _ready() -> void:
	load_settings()
	apply()

func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(settings_path) != OK:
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
	map_id = sanitize_map_id(str(cfg.get_value("game", "map_id", map_id)))
	tutorial_done = bool(cfg.get_value("onboarding", "tutorial_done", tutorial_done))
	var tips_raw = cfg.get_value("onboarding", "tips_seen", tips_seen)
	tips_seen = tips_raw.duplicate() if tips_raw is Dictionary else {}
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
	cfg.set_value("game", "map_id", sanitize_map_id(map_id))
	cfg.set_value("onboarding", "tutorial_done", tutorial_done)
	cfg.set_value("onboarding", "tips_seen", tips_seen)
	cfg.save(settings_path)

# ---------------------------------------------------------------------------
# Mapas (registro em scripts/core/map_registry.gd, carregado sob demanda)
# ---------------------------------------------------------------------------

static func _map_registry():
	if ResourceLoader.exists(MAP_REGISTRY_PATH):
		var reg = load(MAP_REGISTRY_PATH)
		if reg != null:
			return reg
	return null

## Lista de mapas disponíveis: [{"id", "name", "blurb"}].
static func maps() -> Array:
	var reg = _map_registry()
	if reg != null:
		return reg.list()
	return FALLBACK_MAPS

## Nome legível do mapa (ou do mapa padrão, se o id for desconhecido).
static func map_name(id: String) -> String:
	var reg = _map_registry()
	if reg != null:
		return str(reg.name_of(id))
	for m in FALLBACK_MAPS:
		if str(m["id"]) == id:
			return str(m["name"])
	return str(FALLBACK_MAPS[0]["name"])

## Id válido: devolve o próprio id se existir; senão, o mapa padrão.
static func sanitize_map_id(id: String) -> String:
	for m in maps():
		if str(m["id"]) == id:
			return id
	return DEFAULT_MAP_ID

## A dica de primeira vez já foi mostrada?
func has_tip(id: String) -> bool:
	return bool(tips_seen.get(id, false))

## Marca a dica como vista; retorna true somente na primeira vez (e persiste).
func claim_tip(id: String) -> bool:
	if has_tip(id):
		return false
	tips_seen[id] = true
	save_settings()
	return true

## Marca o treino como concluído e persiste.
func mark_tutorial_done() -> void:
	if tutorial_done:
		return
	tutorial_done = true
	save_settings()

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
