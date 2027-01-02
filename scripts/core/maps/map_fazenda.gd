extends RefCounted
## Mapa "Fazenda Santa Helena" (graybox) — v0.9.0 "Hospital & Fazenda".
## Planta de 52 x 32 m (x -26..26, z -16..16), pé-direito 3,2 m: o pátio central
## liga o celeiro, o galinheiro, o curral (com a cerca elétrica), a horta, a casa
## (sala, quarto, cozinha), o silo, o pasto e a estufa. Quatro rotas de fuga:
## A vala escavada na horta (pá), B cerca elétrica do curral (só passa no
## blecaute), C porteira do pátio (chave) e D tela da estufa (alicate). O cão de
## guarda ronda o pátio e as galinhas ficam no galinheiro.

const MB = preload("res://scripts/core/maps/map_build.gd")

const H := 3.2 # pé-direito
const OUTER_T := 0.3
const INNER_T := 0.2
const DOOR_H := 2.2
const ROUTE_H := 2.8

static func build() -> Dictionary:
	var boxes: Array = []

	# ---------------- Paredes externas (0,3 m) ----------------
	MB.wall_x(boxes, -16.0, -26.15, 26.15, [], H, "wall", OUTER_T) # norte
	MB.wall_x(boxes, 16.0, -26.15, 26.15, [[-19.3, -16.7], [-1.6, 1.6], [16.7, 19.3]], H, "wall", OUTER_T) # sul (vala, porteira, tela)
	MB.wall_z(boxes, -26.0, -16.15, 16.15, [], H, "wall", OUTER_T) # oeste
	MB.wall_z(boxes, 26.0, -16.15, 16.15, [], H, "wall", OUTER_T) # leste

	# ---------------- Paredes internas (0,2 m) ----------------
	# Pátio | celeiro/curral/horta (x=-10): porta do celeiro, cerca elétrica e porta da horta.
	MB.wall_z(boxes, -10.0, -16.0, 16.0, [[-10.9, -9.1], [2.8, 5.2], [11.2, 12.8]], H, "wall", INNER_T)
	# Celeiro | galinheiro/curral (z=0) e galinheiro | curral (x=-18) e curral | horta (z=8).
	MB.wall_x(boxes, 0.0, -26.0, -10.0, [[-14.7, -13.3]], H, "wall", INNER_T)
	MB.wall_z(boxes, -18.0, 0.0, 8.0, [[3.35, 4.65]], H, "wall", INNER_T)
	MB.wall_x(boxes, 8.0, -26.0, -10.0, [[-14.7, -13.3]], H, "wall", INNER_T)
	# Pátio | casa/silo/estufa (x=10): portas da sala, do silo e da estufa.
	MB.wall_z(boxes, 10.0, -16.0, 16.0, [[-12.8, -11.2], [2.3, 3.7], [11.3, 12.7]], H, "wall", INNER_T)
	# Sala | quarto (x=18, z -16..-8) e sala/quarto | cozinha (z=-8).
	MB.wall_z(boxes, 18.0, -16.0, -8.0, [[-12.65, -11.35]], H, "wall", INNER_T)
	MB.wall_x(boxes, -8.0, 10.0, 26.0, [[13.35, 14.65], [21.35, 22.65]], H, "wall", INNER_T)
	# Cozinha | silo/pasto (z=-2), silo | pasto (x=18) e silo/pasto | estufa (z=8).
	MB.wall_x(boxes, -2.0, 10.0, 26.0, [[12.35, 13.65], [21.2, 22.8]], H, "wall", INNER_T)
	MB.wall_z(boxes, 18.0, -2.0, 8.0, [[2.35, 3.65]], H, "wall", INNER_T)
	MB.wall_x(boxes, 8.0, 10.0, 26.0, [[12.35, 13.65], [21.3, 22.7]], H, "wall", INNER_T)

	var doors: Array = [
		# Rotas de fuga (paredes externas / cerca)
		{"id": "saida_vala", "name": "Vala da Horta", "x": -18.0, "z": 16.0, "w": 2.6, "h": ROUTE_H, "axis": "x", "type": "shovel", "thick": OUTER_T},
		{"id": "cerca_eletrica", "name": "Cerca Elétrica do Curral", "x": -10.0, "z": 4.0, "w": 2.4, "h": ROUTE_H, "axis": "z", "type": "energy", "thick": INNER_T},
		{"id": "porteira", "name": "Porteira do Pátio", "x": 0.0, "z": 16.0, "w": 3.2, "h": ROUTE_H, "axis": "x", "type": "key", "thick": OUTER_T},
		{"id": "tela_estufa", "name": "Tela da Estufa", "x": 18.0, "z": 16.0, "w": 2.6, "h": ROUTE_H, "axis": "x", "type": "cutter", "thick": OUTER_T},
		# Portas normais (paredes internas)
		{"id": "porta_celeiro", "name": "Porta do Celeiro", "x": -10.0, "z": -10.0, "w": 1.8, "h": DOOR_H, "axis": "z", "type": "normal", "thick": INNER_T},
		{"id": "porta_horta", "name": "Porta da Horta", "x": -10.0, "z": 12.0, "w": 1.6, "h": DOOR_H, "axis": "z", "type": "normal", "thick": INNER_T},
		{"id": "porta_curral_celeiro", "name": "Porta do Curral (Celeiro)", "x": -14.0, "z": 0.0, "w": 1.4, "h": DOOR_H, "axis": "x", "type": "normal", "thick": INNER_T},
		{"id": "porta_curral_horta", "name": "Porta do Curral (Horta)", "x": -14.0, "z": 8.0, "w": 1.4, "h": DOOR_H, "axis": "x", "type": "normal", "thick": INNER_T},
		{"id": "porta_galinheiro", "name": "Porta do Galinheiro", "x": -18.0, "z": 4.0, "w": 1.3, "h": DOOR_H, "axis": "z", "type": "normal", "thick": INNER_T},
		{"id": "porta_sala", "name": "Porta da Sala", "x": 10.0, "z": -12.0, "w": 1.6, "h": DOOR_H, "axis": "z", "type": "normal", "thick": INNER_T},
		{"id": "porta_silo", "name": "Porta do Silo", "x": 10.0, "z": 3.0, "w": 1.4, "h": DOOR_H, "axis": "z", "type": "normal", "thick": INNER_T},
		{"id": "porta_estufa", "name": "Porta da Estufa", "x": 10.0, "z": 12.0, "w": 1.4, "h": DOOR_H, "axis": "z", "type": "normal", "thick": INNER_T},
		{"id": "porta_quarto", "name": "Porta do Quarto", "x": 18.0, "z": -12.0, "w": 1.3, "h": DOOR_H, "axis": "z", "type": "normal", "thick": INNER_T},
		{"id": "porta_cozinha_sala", "name": "Porta da Cozinha (Sala)", "x": 14.0, "z": -8.0, "w": 1.3, "h": DOOR_H, "axis": "x", "type": "normal", "thick": INNER_T},
		{"id": "porta_cozinha_quarto", "name": "Porta da Cozinha (Quarto)", "x": 22.0, "z": -8.0, "w": 1.3, "h": DOOR_H, "axis": "x", "type": "normal", "thick": INNER_T},
		{"id": "porta_cozinha_silo", "name": "Porta da Cozinha (Silo)", "x": 13.0, "z": -2.0, "w": 1.3, "h": DOOR_H, "axis": "x", "type": "normal", "thick": INNER_T},
		{"id": "porta_pasto", "name": "Porta do Pasto", "x": 22.0, "z": -2.0, "w": 1.6, "h": DOOR_H, "axis": "x", "type": "normal", "thick": INNER_T},
		{"id": "porta_silo_pasto", "name": "Porta do Silo (Pasto)", "x": 18.0, "z": 3.0, "w": 1.3, "h": DOOR_H, "axis": "z", "type": "normal", "thick": INNER_T},
		{"id": "porta_silo_estufa", "name": "Porta do Silo (Estufa)", "x": 13.0, "z": 8.0, "w": 1.3, "h": DOOR_H, "axis": "x", "type": "normal", "thick": INNER_T},
		{"id": "porta_pasto_estufa", "name": "Porta do Pasto (Estufa)", "x": 22.0, "z": 8.0, "w": 1.4, "h": DOOR_H, "axis": "x", "type": "normal", "thick": INNER_T},
	]

	# Esconderijos (fardos, caixotes, armários)
	var hideouts: Array = [
		{"id": "hid_fardo_celeiro1", "name": "Fardo de Feno", "x": -24.0, "z": -13.0, "size": 1.1},
		{"id": "hid_fardo_celeiro2", "name": "Fardo de Feno", "x": -16.0, "z": -14.0, "size": 1.1},
		{"id": "hid_fardo_celeiro3", "name": "Fardo de Feno", "x": -24.5, "z": -5.0, "size": 1.1},
		{"id": "hid_caixote_galinheiro", "name": "Caixote do Galinheiro", "x": -24.5, "z": 6.5, "size": 1.1},
		{"id": "hid_caixote_curral", "name": "Caixote do Curral", "x": -17.0, "z": 6.0, "size": 1.1},
		{"id": "hid_caixote_horta", "name": "Caixote da Horta", "x": -24.5, "z": 13.5, "size": 1.1},
		{"id": "hid_sacos_silo", "name": "Sacos do Silo", "x": 16.5, "z": 6.0, "size": 1.1},
		{"id": "hid_caixote_estufa", "name": "Caixote da Estufa", "x": 24.0, "z": 13.0, "size": 1.1},
		{"id": "hid_armario_quarto", "name": "Armário do Quarto", "x": 24.5, "z": -14.5, "size": 1.1},
		{"id": "hid_armario_sala", "name": "Armário da Sala", "x": 16.5, "z": -14.5, "size": 1.1},
	]
	for h in hideouts:
		var s: float = h["size"]
		boxes.append({
			"x0": h["x"] - s * 0.5, "x1": h["x"] + s * 0.5,
			"z0": h["z"] - s * 0.5, "z1": h["z"] + s * 0.5,
			"h": 1.9, "kind": "hideout", "id": h["id"],
		})

	var areas: Array = [
		{"id": "celeiro", "name": "Celeiro", "x0": -26.0, "x1": -10.0, "z0": -16.0, "z1": 0.0, "color": Color(0.27, 0.24, 0.20)},
		{"id": "galinheiro", "name": "Galinheiro", "x0": -26.0, "x1": -18.0, "z0": 0.0, "z1": 8.0, "color": Color(0.28, 0.26, 0.21)},
		{"id": "curral", "name": "Curral", "x0": -18.0, "x1": -10.0, "z0": 0.0, "z1": 8.0, "color": Color(0.25, 0.24, 0.21)},
		{"id": "horta", "name": "Horta", "x0": -26.0, "x1": -10.0, "z0": 8.0, "z1": 16.0, "color": Color(0.22, 0.25, 0.20)},
		{"id": "patio", "name": "Pátio", "x0": -10.0, "x1": 10.0, "z0": -16.0, "z1": 16.0, "color": Color(0.25, 0.24, 0.22)},
		{"id": "sala", "name": "Sala", "x0": 10.0, "x1": 18.0, "z0": -16.0, "z1": -8.0, "color": Color(0.27, 0.25, 0.22)},
		{"id": "quarto", "name": "Quarto", "x0": 18.0, "x1": 26.0, "z0": -16.0, "z1": -8.0, "color": Color(0.26, 0.25, 0.25)},
		{"id": "cozinha", "name": "Cozinha", "x0": 10.0, "x1": 26.0, "z0": -8.0, "z1": -2.0, "color": Color(0.27, 0.26, 0.23)},
		{"id": "silo", "name": "Silo", "x0": 10.0, "x1": 18.0, "z0": -2.0, "z1": 8.0, "color": Color(0.25, 0.24, 0.22)},
		{"id": "pasto", "name": "Pasto", "x0": 18.0, "x1": 26.0, "z0": -2.0, "z1": 8.0, "color": Color(0.22, 0.25, 0.21)},
		{"id": "estufa", "name": "Estufa", "x0": 10.0, "x1": 26.0, "z0": 8.0, "z1": 16.0, "color": Color(0.21, 0.26, 0.23)},
	]

	var extraction: Array = [
		{"id": "A", "name": "Vala da Horta", "x0": -19.3, "x1": -16.7, "z0": 14.4, "z1": 15.4, "door": "saida_vala"},
		{"id": "B", "name": "Cerca Elétrica do Curral", "x0": -9.4, "x1": -8.4, "z0": 2.8, "z1": 5.2, "door": "cerca_eletrica"},
		{"id": "C", "name": "Porteira do Pátio", "x0": -1.6, "x1": 1.6, "z0": 14.4, "z1": 15.4, "door": "porteira"},
		{"id": "D", "name": "Tela da Estufa", "x0": 16.7, "x1": 19.3, "z0": 14.4, "z1": 15.4, "door": "tela_estufa"},
	]

	# Âncoras de itens: posição (x, altura da superfície, z) + cômodo.
	var item_anchors: Dictionary = {
		"shovel": [
			{"pos": Vector3(-16.0, 0.9, -6.0), "room": "celeiro"}, # bancada do celeiro
			{"pos": Vector3(-25.3, 1.2, -2.0), "room": "celeiro"}, # prateleira do celeiro
			{"pos": Vector3(-12.5, 0.85, -3.0), "room": "celeiro"}, # tambor de ração
			{"pos": Vector3(-10.75, 1.2, -13.0), "room": "celeiro"}, # prateleira leste
			{"pos": Vector3(-24.5, 0.8, 2.0), "room": "galinheiro"}, # poleiro
			{"pos": Vector3(-11.0, 0.8, 1.4), "room": "curral"}, # caixa do curral
			{"pos": Vector3(-8.0, 0.9, -13.0), "room": "patio"}, # bancada do pátio
			{"pos": Vector3(13.0, 0.78, -10.0), "room": "sala"}, # mesa da sala
			{"pos": Vector3(24.6, 0.9, -4.6), "room": "cozinha"}, # fogão
			{"pos": Vector3(11.4, 0.75, 6.6), "room": "silo"}, # sacos do silo
		],
		"key": [
			{"pos": Vector3(-13.5, 0.6, -13.5), "room": "celeiro"}, # saco de ração
			{"pos": Vector3(-19.5, 1.2, -1.0), "room": "celeiro"}, # prateleira sul
			{"pos": Vector3(-19.0, 0.6, 6.6), "room": "galinheiro"}, # ninho
			{"pos": Vector3(-24.4, 0.9, 9.0), "room": "horta"}, # bancada da horta
			{"pos": Vector3(24.3, 0.85, -10.5), "room": "quarto"}, # cômoda
			{"pos": Vector3(18.0, 0.78, -5.6), "room": "cozinha"}, # mesa da cozinha
			{"pos": Vector3(17.3, 1.2, 0.9), "room": "silo"}, # prateleira do silo
			{"pos": Vector3(25.2, 0.6, 3.0), "room": "pasto"}, # cocho do pasto
		],
		"crowbar": [
			{"pos": Vector3(4.0, 0.78, -9.0), "room": "patio"}, # mesa do pátio
			{"pos": Vector3(-2.0, 0.45, -10.0), "room": "patio"}, # banco do pátio
			{"pos": Vector3(8.6, 0.6, 6.0), "room": "patio"}, # caixote do pátio
			{"pos": Vector3(-4.0, 0.75, 10.5), "room": "patio"}, # carroça
			{"pos": Vector3(3.0, 1.0, 5.5), "room": "patio"}, # poço
			{"pos": Vector3(7.0, 0.9, -3.0), "room": "patio"}, # barril
			{"pos": Vector3(13.0, 0.45, -15.2), "room": "sala"}, # sofá
			{"pos": Vector3(-16.0, 0.6, 2.0), "room": "curral"}, # cocho do curral
		],
		"cutter": [
			{"pos": Vector3(-22.0, 0.7, -8.5), "room": "celeiro"}, # fardo
			{"pos": Vector3(-21.5, 0.5, 1.0), "room": "galinheiro"}, # comedouro
			{"pos": Vector3(-13.0, 0.6, 10.0), "room": "horta"}, # caixote da horta
			{"pos": Vector3(-11.0, 0.7, 14.6), "room": "horta"}, # carrinho
			{"pos": Vector3(19.4, 0.6, -15.2), "room": "quarto"}, # mesinha
			{"pos": Vector3(10.9, 0.9, -6.6), "room": "cozinha"}, # pia
			{"pos": Vector3(14.0, 1.2, -2.8), "room": "cozinha"}, # prateleira da cozinha
			{"pos": Vector3(15.5, 0.45, -13.0), "room": "sala"}, # poltrona
		],
		"bottle": [
			{"pos": Vector3(-12.0, 0.6, 6.6), "room": "curral"}, # cocho do curral
			{"pos": Vector3(19.0, 0.8, 6.8), "room": "pasto"}, # fardo do pasto
			{"pos": Vector3(12.0, 0.9, 15.0), "room": "estufa"}, # bancada da estufa
			{"pos": Vector3(24.6, 0.84, 10.0), "room": "estufa"}, # mesa da estufa
			{"pos": Vector3(22.0, 1.2, 15.2), "room": "estufa"}, # prateleira da estufa
			{"pos": Vector3(15.0, 0.6, 10.0), "room": "estufa"}, # canteiro
		],
	}
	var item_counts: Dictionary = {"key": 2, "crowbar": 2, "cutter": 2, "shovel": 2, "bottle": 6}

	# ---------------- Waypoints de navegação ----------------
	var wp_raw: Array = [
		# Pátio
		["p_n", 0.0, -12.0], ["p_nw", -7.0, -10.0], ["p_ne", 7.0, -12.0], ["p_c", 0.0, -5.0],
		["p_bkr", -8.6, -4.0], ["p_mid", 0.0, 2.0], ["p_w", -6.0, 4.0], ["p_e", 6.0, 3.0],
		["p_s", 0.0, 9.0], ["p_sw", -6.0, 12.0], ["p_se", 6.0, 12.0], ["p_gate", 0.0, 14.2],
		["p_celeb", -8.6, -10.0], ["p_energy", -8.6, 4.0], ["p_horta", -8.6, 12.0],
		["p_sala", 8.6, -12.0], ["p_silo", 8.6, 3.0], ["p_estufa", 8.6, 12.0],
		# Celeiro
		["ce_in", -11.6, -10.0], ["ce_c", -16.0, -8.0], ["ce_w", -21.0, -10.0], ["ce_n", -18.0, -13.5],
		["ce_sw", -22.0, -4.0], ["ce_s", -14.0, -2.0],
		# Galinheiro
		["ga_in", -19.6, 4.0], ["ga_c", -22.0, 4.0],
		# Curral
		["cu_in", -14.0, 1.6], ["cu_e", -11.6, 4.0], ["cu_g", -16.4, 4.0], ["cu_h", -14.0, 6.4],
		# Horta
		["ho_in", -14.0, 9.6], ["ho_w", -21.0, 12.0], ["ho_ex", -18.0, 14.2], ["ho_e", -11.6, 12.0],
		# Sala
		["sa_in", 11.6, -12.0], ["sa_e", 16.4, -12.0], ["sa_n", 14.0, -14.0], ["sa_s", 14.0, -9.6],
		# Quarto
		["qu_in", 19.6, -12.0], ["qu_c", 22.0, -10.0], ["qu_n", 22.0, -14.0], ["qu_s", 22.0, -9.6],
		# Cozinha
		["co_sala", 14.0, -6.4], ["co_qu", 22.0, -6.4], ["co_c", 18.0, -4.5], ["co_silo", 13.0, -3.4],
		["co_pasto", 22.0, -3.4],
		# Silo
		["si_in", 11.6, 3.0], ["si_n", 13.0, -0.4], ["si_c", 14.0, 3.0], ["si_e", 16.4, 3.0], ["si_s", 13.0, 6.4],
		# Pasto
		["pa_n", 22.0, -0.4], ["pa_w", 19.6, 3.0], ["pa_c", 22.0, 3.0], ["pa_s", 22.0, 6.4],
		# Estufa
		["es_in", 11.6, 12.0], ["es_n", 13.0, 9.6], ["es_p", 22.0, 9.6], ["es_c", 16.0, 12.0], ["es_ext", 18.0, 14.2],
	]
	var waypoints: Dictionary = {}
	for w in wp_raw:
		waypoints[w[0]] = Vector3(w[1], 0.0, w[2])

	var edge_raw: Array = [
		# Pátio
		["p_n", "p_c"], ["p_c", "p_mid"], ["p_mid", "p_s"], ["p_s", "p_gate"],
		["p_nw", "p_n"], ["p_nw", "p_c"], ["p_nw", "p_celeb"], ["p_ne", "p_n"], ["p_ne", "p_sala"],
		["p_ne", "p_c"], ["p_w", "p_mid"], ["p_w", "p_energy"], ["p_e", "p_mid"], ["p_e", "p_silo"],
		["p_sw", "p_s"], ["p_sw", "p_horta"], ["p_se", "p_s"], ["p_se", "p_estufa"],
		["p_bkr", "p_c"], ["p_w", "p_bkr"],
		# Celeiro
		["p_celeb", "ce_in", "porta_celeiro"], ["ce_in", "ce_c"], ["ce_c", "ce_w"], ["ce_c", "ce_n"],
		["ce_w", "ce_sw"], ["ce_c", "ce_s"],
		# Galinheiro
		["cu_g", "ga_in", "porta_galinheiro"], ["ga_in", "ga_c"],
		# Curral
		["ce_s", "cu_in", "porta_curral_celeiro"], ["cu_in", "cu_e"], ["cu_e", "cu_g"], ["cu_in", "cu_h"],
		["cu_e", "p_energy", "cerca_eletrica"],
		# Horta
		["cu_h", "ho_in", "porta_curral_horta"], ["ho_in", "ho_w"], ["ho_w", "ho_ex"], ["ho_in", "ho_e"],
		["ho_e", "p_horta", "porta_horta"],
		# Sala
		["p_sala", "sa_in", "porta_sala"], ["sa_in", "sa_e"], ["sa_in", "sa_n"], ["sa_in", "sa_s"],
		# Quarto
		["sa_e", "qu_in", "porta_quarto"], ["qu_in", "qu_c"], ["qu_c", "qu_n"], ["qu_c", "qu_s"],
		# Cozinha
		["sa_s", "co_sala", "porta_cozinha_sala"], ["qu_s", "co_qu", "porta_cozinha_quarto"],
		["co_sala", "co_c"], ["co_qu", "co_c"], ["co_c", "co_silo"], ["co_c", "co_pasto"],
		# Silo
		["p_silo", "si_in", "porta_silo"], ["co_silo", "si_n", "porta_cozinha_silo"], ["si_in", "si_c"],
		["si_n", "si_c"], ["si_c", "si_e"], ["si_c", "si_s"],
		# Pasto
		["co_pasto", "pa_n", "porta_pasto"], ["si_e", "pa_w", "porta_silo_pasto"], ["pa_n", "pa_c"],
		["pa_c", "pa_w"], ["pa_c", "pa_s"],
		# Estufa
		["p_estufa", "es_in", "porta_estufa"], ["si_s", "es_n", "porta_silo_estufa"],
		["pa_s", "es_p", "porta_pasto_estufa"], ["es_in", "es_c"], ["es_n", "es_c"], ["es_c", "es_ext"],
		["es_p", "es_c"],
	]
	var edges: Array = []
	for e in edge_raw:
		var door_id := ""
		if e.size() > 2:
			door_id = e[2]
		edges.append({"a": e[0], "b": e[1], "door": door_id})

	# Vigia: patrulha a casa (sala, quarto, cozinha), o silo, o pasto, a estufa,
	# o pátio, o celeiro, o curral, o galinheiro, a horta e volta ao pátio.
	var patrol_route: Array = [
		"sa_in", "sa_e", "sa_n", "sa_e", "qu_in", "qu_c", "qu_n", "qu_c", "qu_s", "co_qu",
		"co_c", "co_silo", "si_n", "si_c", "si_e", "pa_w", "pa_c", "pa_n", "pa_c", "pa_s",
		"es_p", "es_c", "es_ext", "es_c", "es_n", "si_s", "si_c", "si_in", "p_silo", "p_e",
		"p_mid", "p_w", "p_bkr", "p_c", "p_n", "p_nw", "p_celeb", "ce_in", "ce_c", "ce_w",
		"ce_sw", "ce_w", "ce_c", "ce_n", "ce_c", "ce_s", "cu_in", "cu_g", "ga_in", "ga_c",
		"ga_in", "cu_g", "cu_h", "ho_in", "ho_w", "ho_ex", "ho_w", "ho_e", "p_horta", "p_sw",
		"p_s", "p_gate", "p_s", "p_se", "p_estufa", "es_in", "es_c", "es_in", "p_estufa",
		"p_se", "p_s", "p_mid", "p_e", "p_silo", "p_c", "p_nw", "p_ne", "p_sala", "sa_in",
	]
	var patrol_routes: Array = [patrol_route]

	return {
		"id": "fazenda",
		"name": "Fazenda Santa Helena",
		"boxes": boxes,
		"doors": doors,
		"hideouts": hideouts,
		"areas": areas,
		"extraction": extraction,
		"item_anchors": item_anchors,
		"item_counts": item_counts,
		"waypoints": waypoints,
		"edges": edges,
		"patrol_routes": patrol_routes,
		"breaker": {"name": "Quadro de Energia", "x": -10.0, "z": -4.0, "waypoint": "p_bkr"},
		"cabinet": {"name": "Armário do Vigia", "x": 17.2, "z": -10.0, "slots": 6},
		"spawns": {
			"solo": [
				Vector3(-21.0, 0, -11.0), Vector3(22.0, 0, 12.0),
				Vector3(-13.0, 0, 12.0), Vector3(20.0, 0, 4.0),
			],
			"guard": Vector3(13.5, 0, -12.5),
		},
		"guard_start_yaw": 1.5708,
		"detain": Vector3(15.0, 0, -12.5),
		"dog": {"x": -3.0, "z": -2.0, "radius": 6.0},
		"chickens": [Vector3(-22.0, 0, 2.0), Vector3(-21.0, 0, 5.5), Vector3(-23.5, 0, 4.0)],
		"bounds": {"x0": -26.0, "x1": 26.0, "z0": -16.0, "z1": 16.0},
	}
