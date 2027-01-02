extends RefCounted
## Registro de mapas jogáveis. Fonte única para o menu, sessões e servidor.

const DEFAULT_MAP := "escola"

const MapBairro = preload("res://scripts/core/maps/map_bairro.gd")
const MapEscola = preload("res://scripts/core/maps/map_escola.gd")
const MapMercado = preload("res://scripts/core/maps/map_mercado.gd")
const MapEstacao = preload("res://scripts/core/maps/map_estacao.gd")
const MapHospital = preload("res://scripts/core/maps/map_hospital.gd")
const MapFazenda = preload("res://scripts/core/maps/map_fazenda.gd")

const _INFO := {
	"escola": {
		"id": "escola",
		"name": "Escola Municipal",
		"short": "Escola",
		"blurb": "Escola pública abandonada à noite: quadra, refeitório, salas e coordenação em volta do corredor principal.",
	},
	"mercado": {
		"id": "mercado",
		"name": "Mercado Municipal",
		"short": "Mercado",
		"blurb": "Mercado público à noite: salão de vendas, doca de carga, câmara fria, açougue, estoque, escritório e estacionamento.",
	},
	"estacao": {
		"id": "estacao",
		"name": "Estação Linha Morta",
		"short": "Estação",
		"blurb": "Estação ferroviária abandonada: plataforma com trilhos, pátio de cargas, saguão com cancelas, bilheteria, controle, espera e túnel.",
	},
	"hospital": {
		"id": "hospital",
		"name": "Hospital São Camilo",
		"short": "Hospital",
		"blurb": "Hospital abandonado à noite: enfermaria, UTI, centro cirúrgico, recepção, farmácia e estacionamento de ambulância em volta do corredor central.",
	},
	"fazenda": {
		"id": "fazenda",
		"name": "Fazenda Santa Helena",
		"short": "Fazenda",
		"blurb": "Fazenda abandonada: celeiro, galinheiro com galinhas, curral com cerca elétrica, horta, casa, silo, pasto e estufa em volta do pátio.",
	},
	"bairro": {
		"id": "bairro",
		"name": "Bairro Abandonado",
		"short": "Bairro",
		"blurb": "Rua principal entre oficina, residência, mercado, garagem e pátio — o mapa clássico.",
	},
}
const _ORDER := ["escola", "mercado", "estacao", "hospital", "fazenda", "bairro"]

## Lista de mapas disponíveis (ordem do menu; o primeiro é o padrão).
static func list() -> Array:
	var out: Array = []
	for id in _ORDER:
		out.append(_INFO[id].duplicate())
	return out

## Id válido para um mapa: o próprio id se conhecido, senão o padrão.
static func resolve_id(id) -> String:
	var key := str(id) if id != null else ""
	if _INFO.has(key):
		return key
	return DEFAULT_MAP

## Dados completos do mapa. Id vazio ou desconhecido devolve o mapa padrão.
static func get_map(id: String = "") -> Dictionary:
	var key := resolve_id(id)
	var data: Dictionary
	if key == "bairro":
		data = MapBairro.build()
	elif key == "mercado":
		data = MapMercado.build()
	elif key == "estacao":
		data = MapEstacao.build()
	elif key == "hospital":
		data = MapHospital.build()
	elif key == "fazenda":
		data = MapFazenda.build()
	else:
		data = MapEscola.build()
	data["id"] = key
	data["name"] = str(_INFO[key]["name"])
	return data

static func name_of(id) -> String:
	return str(_INFO[resolve_id(id)]["name"])
