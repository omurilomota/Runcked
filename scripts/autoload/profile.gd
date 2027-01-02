extends Node
## Perfil do jogador (v1.0.0): moedas, mochilas e duração da partida.
## Persistido em user://profile.cfg, seção [profile].

signal changed

const SAVE_PATH := "user://profile.cfg"
const DEFAULT_PACK := "pack_escolar"
const MATCH_MINUTES := [6, 8, 10]
const PACKS: Array = [
	{"id": "pack_escolar", "name": "Mochila Escolar", "price": 0, "color": Color(0.94, 0.69, 0.20), "blurb": "Lona azul com fivela amarela — a de sempre."},
	{"id": "pack_noturna", "name": "Mochila Noturna", "price": 120, "color": Color(0.42, 0.56, 0.72), "blurb": "Preta com faixa refletiva."},
	{"id": "pack_pronto_socorro", "name": "Mochila de Pronto-Socorro", "price": 200, "color": Color(0.80, 0.30, 0.28), "blurb": "Vermelha, com cruz clara."},
	{"id": "pack_tatica", "name": "Mochila Tática", "price": 300, "color": Color(0.42, 0.52, 0.40), "blurb": "Verde-oliva com bolsos laterais."},
	{"id": "pack_neon", "name": "Mochila Neon", "price": 450, "color": Color(0.56, 0.86, 0.78), "blurb": "Detalhes que brilham no escuro."},
]

# Caminho do arquivo; testes podem apontar para um perfil temporário.
var save_path: String = SAVE_PATH
var coins: int = 0
var owned: Array = [DEFAULT_PACK]
var equipped: String = DEFAULT_PACK
var match_minutes: int = 8

func _ready() -> void:
	load_profile()

func load_profile() -> void:
	# Padrões seguros: arquivo ausente, corrompido ou com valores inválidos.
	coins = 0
	owned = [DEFAULT_PACK]
	equipped = DEFAULT_PACK
	match_minutes = 8
	var cfg := ConfigFile.new()
	if cfg.load(save_path) == OK:
		coins = maxi(0, int(cfg.get_value("profile", "coins", 0)))
		var raw_owned = cfg.get_value("profile", "owned", owned)
		if raw_owned is Array:
			var clean: Array = []
			for id in raw_owned:
				var sid := str(id)
				if _pack_index(sid) >= 0 and not clean.has(sid):
					clean.append(sid)
			if not clean.is_empty():
				owned = clean
		var eq := str(cfg.get_value("profile", "equipped", equipped))
		equipped = eq if owned.has(eq) else str(owned[0])
		var mins := int(cfg.get_value("profile", "match_minutes", 8))
		match_minutes = mins if MATCH_MINUTES.has(mins) else 8
	changed.emit()

func save_profile() -> void:
	if save_path.strip_edges() == "":
		return
	var cfg := ConfigFile.new()
	cfg.set_value("profile", "coins", coins)
	cfg.set_value("profile", "owned", owned)
	cfg.set_value("profile", "equipped", equipped)
	cfg.set_value("profile", "match_minutes", match_minutes)
	if cfg.save(save_path) != OK:
		push_warning("Profile: não foi possível salvar em %s" % save_path)

func add_coins(n: int) -> void:
	if n <= 0:
		return
	coins += n
	save_profile()
	changed.emit()

func is_owned(pack_id: String) -> bool:
	return owned.has(pack_id)

func can_afford(pack_id: String) -> bool:
	var info := pack_info(pack_id)
	if info.is_empty():
		return false
	return coins >= int(info["price"])

func buy(pack_id: String) -> bool:
	var info := pack_info(pack_id)
	if info.is_empty() or is_owned(pack_id) or coins < int(info["price"]):
		return false
	coins -= int(info["price"])
	owned.append(pack_id)
	equipped = pack_id
	save_profile()
	changed.emit()
	return true

func equip(pack_id: String) -> bool:
	if pack_info(pack_id).is_empty() or not is_owned(pack_id):
		return false
	if equipped == pack_id:
		return true
	equipped = pack_id
	save_profile()
	changed.emit()
	return true

func pack_info(pack_id: String) -> Dictionary:
	var i := _pack_index(pack_id)
	if i < 0:
		return {}
	return (PACKS[i] as Dictionary).duplicate()

func equipped_color() -> Color:
	var i := _pack_index(equipped)
	var c: Color = PACKS[0]["color"] if i < 0 else PACKS[i]["color"]
	return c

func set_match_minutes(m: int) -> void:
	if not MATCH_MINUTES.has(m):
		return
	match_minutes = m
	save_profile()
	changed.emit()

func _pack_index(pack_id: String) -> int:
	for i in PACKS.size():
		if str(PACKS[i]["id"]) == pack_id:
			return i
	return -1
