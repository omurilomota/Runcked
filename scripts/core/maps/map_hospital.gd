extends RefCounted
## Mapa "Hospital São Camilo" (graybox) — v0.9.0 "Hospital & Fazenda".
## Planta retangular de 50 x 32 m (x -25..25, z -16..16), pé-direito 3,3 m:
## ao norte a enfermaria, a UTI e o centro cirúrgico; o corredor central cruza
## o hospital de leste a oeste; ao sul ficam a recepção, os banheiros, a
## farmácia, o corredor sul, o ambulatório, o expurgo, o vestiário, a copa e o
## estacionamento da ambulância. Quatro rotas de fuga nas paredes externas
## (A porta da recepção, B portão da ambulância, C janela da farmácia, D porta
## do expurgo), o quadro de energia no corredor e o armário do vigia na
## recepção. Macas servem de esconderijos.

const MB = preload("res://scripts/core/maps/map_build.gd")

const H := 3.3 # pé-direito
const OUTER_T := 0.3
const INNER_T := 0.2
const DOOR_H := 2.2
const ROUTE_H := 2.8

static func build() -> Dictionary:
	var boxes: Array = []

	# ---------------- Paredes externas (0,3 m) ----------------
	MB.wall_x(boxes, -16.0, -25.15, 25.15, [], H, "wall", OUTER_T) # norte
	MB.wall_x(boxes, 16.0, -25.15, 25.15, [[-14.3, -11.7], [-0.3, 2.3], [14.5, 17.5]], H, "wall", OUTER_T) # sul
	MB.wall_z(boxes, -25.0, -16.15, 16.15, [[0.7, 3.3]], H, "wall", OUTER_T) # oeste (porta da recepção, cartão)
	MB.wall_z(boxes, 25.0, -16.15, 16.15, [], H, "wall", OUTER_T) # leste

	# ---------------- Paredes internas (0,2 m) ----------------
	# Ala norte | corredor central: portas da enfermaria, UTI e centro cirúrgico.
	MB.wall_x(boxes, -8.0, -25.0, 25.0, [[-17.8, -16.2], [-2.8, -1.2], [9.1, 10.9]], H, "wall", INNER_T)
	# Divisórias da ala norte: enfermaria | UTI | centro cirúrgico.
	MB.wall_z(boxes, -9.0, -16.0, -8.0, [], H, "wall", INNER_T)
	MB.wall_z(boxes, 5.0, -16.0, -8.0, [], H, "wall", INNER_T)
	# Corredor central | ala sul (porta da recepção, arco do corredor sul, ambulatório, vestiário e copa).
	MB.wall_x(boxes, -4.0, -25.0, 25.0, [[-21.1, -18.9], [-9.0, -5.0], [0.2, 1.8], [10.85, 12.15], [19.85, 21.15]], H, "wall", INNER_T)
	# Recepção | corredor sul (z -4..8) e farmácia | corredor sul (z 8..16).
	MB.wall_z(boxes, -9.0, -4.0, 8.0, [[1.3, 2.7]], H, "wall", INNER_T)
	MB.wall_z(boxes, -9.0, 8.0, 16.0, [[11.35, 12.65]], H, "wall", INNER_T)
	# Recepção | banheiros/farmácia (z=8) e banheiros | farmácia (x=-17).
	MB.wall_x(boxes, 8.0, -25.0, -9.0, [[-21.6, -20.4]], H, "wall", INNER_T)
	MB.wall_z(boxes, -17.0, 8.0, 16.0, [], H, "wall", INNER_T)
	# Corredor sul | ambulatório/expurgo (x=-5), com portas para os dois.
	MB.wall_z(boxes, -5.0, -4.0, 16.0, [[1.3, 2.7], [11.35, 12.65]], H, "wall", INNER_T)
	# Ambulatório | expurgo (z=8) e expurgo | estacionamento (x=7).
	MB.wall_x(boxes, 8.0, -5.0, 7.0, [], H, "wall", INNER_T)
	MB.wall_z(boxes, 7.0, -4.0, 6.0, [], H, "wall", INNER_T)
	MB.wall_z(boxes, 7.0, 6.0, 16.0, [[10.35, 11.65]], H, "wall", INNER_T)
	# Vestiário | copa (x=16) e vestiário/copa | estacionamento (z=6).
	MB.wall_z(boxes, 16.0, -4.0, 6.0, [], H, "wall", INNER_T)
	MB.wall_x(boxes, 6.0, 7.0, 16.0, [[10.85, 12.15]], H, "wall", INNER_T)
	MB.wall_x(boxes, 6.0, 16.0, 25.0, [[19.85, 21.15]], H, "wall", INNER_T)

	var doors: Array = [
		# Rotas de fuga (paredes externas)
		{"id": "porta_recepcao", "name": "Porta da Recepção", "x": -25.0, "z": 2.0, "w": 2.6, "h": ROUTE_H, "axis": "z", "type": "card", "thick": OUTER_T},
		{"id": "portao_ambulancia", "name": "Portão da Ambulância", "x": 16.0, "z": 16.0, "w": 3.0, "h": ROUTE_H, "axis": "x", "type": "crowbar", "thick": OUTER_T},
		{"id": "janela_farmacia", "name": "Janela da Farmácia", "x": -13.0, "z": 16.0, "w": 2.6, "h": ROUTE_H, "axis": "x", "type": "cutter", "thick": OUTER_T},
		{"id": "porta_expurgo", "name": "Porta do Expurgo", "x": 1.0, "z": 16.0, "w": 2.6, "h": ROUTE_H, "axis": "x", "type": "key", "thick": OUTER_T},
		# Portas normais (paredes internas)
		{"id": "porta_enfermaria", "name": "Porta da Enfermaria", "x": -17.0, "z": -8.0, "w": 1.6, "h": DOOR_H, "axis": "x", "type": "normal", "thick": INNER_T},
		{"id": "porta_uti", "name": "Porta da UTI", "x": -2.0, "z": -8.0, "w": 1.6, "h": DOOR_H, "axis": "x", "type": "normal", "thick": INNER_T},
		{"id": "porta_centro", "name": "Porta do Centro Cirúrgico", "x": 10.0, "z": -8.0, "w": 1.8, "h": DOOR_H, "axis": "x", "type": "normal", "thick": INNER_T},
		{"id": "porta_recepcao_corr", "name": "Porta da Recepção (Corredor)", "x": -20.0, "z": -4.0, "w": 2.2, "h": DOOR_H, "axis": "x", "type": "normal", "thick": INNER_T},
		{"id": "porta_ambulatorio", "name": "Porta do Ambulatório", "x": 1.0, "z": -4.0, "w": 1.6, "h": DOOR_H, "axis": "x", "type": "normal", "thick": INNER_T},
		{"id": "porta_vestiario", "name": "Porta do Vestiário", "x": 11.5, "z": -4.0, "w": 1.3, "h": DOOR_H, "axis": "x", "type": "normal", "thick": INNER_T},
		{"id": "porta_copa", "name": "Porta da Copa", "x": 20.5, "z": -4.0, "w": 1.3, "h": DOOR_H, "axis": "x", "type": "normal", "thick": INNER_T},
		{"id": "porta_recepcao_sul", "name": "Porta da Recepção (Sul)", "x": -9.0, "z": 2.0, "w": 1.4, "h": DOOR_H, "axis": "z", "type": "normal", "thick": INNER_T},
		{"id": "porta_banheiros", "name": "Porta dos Banheiros", "x": -21.0, "z": 8.0, "w": 1.2, "h": DOOR_H, "axis": "x", "type": "normal", "thick": INNER_T},
		{"id": "porta_farmacia", "name": "Porta da Farmácia", "x": -9.0, "z": 12.0, "w": 1.3, "h": DOOR_H, "axis": "z", "type": "normal", "thick": INNER_T},
		{"id": "porta_ambulatorio_sul", "name": "Porta do Ambulatório (Sul)", "x": -5.0, "z": 2.0, "w": 1.4, "h": DOOR_H, "axis": "z", "type": "normal", "thick": INNER_T},
		{"id": "porta_expurgo_sul", "name": "Porta do Expurgo (Sul)", "x": -5.0, "z": 12.0, "w": 1.3, "h": DOOR_H, "axis": "z", "type": "normal", "thick": INNER_T},
		{"id": "porta_est_vestiario", "name": "Porta do Estacionamento (Vestiário)", "x": 11.5, "z": 6.0, "w": 1.3, "h": DOOR_H, "axis": "x", "type": "normal", "thick": INNER_T},
		{"id": "porta_est_copa", "name": "Porta do Estacionamento (Copa)", "x": 20.5, "z": 6.0, "w": 1.3, "h": DOOR_H, "axis": "x", "type": "normal", "thick": INNER_T},
		{"id": "porta_expurgo_est", "name": "Porta do Expurgo (Estacionamento)", "x": 7.0, "z": 11.0, "w": 1.3, "h": DOOR_H, "axis": "z", "type": "normal", "thick": INNER_T},
	]

	# Esconderijos (macas, armários, caixote)
	var hideouts: Array = [
		{"id": "hid_maca_enf1", "name": "Maca da Enfermaria", "x": -21.5, "z": -14.0, "size": 1.1},
		{"id": "hid_maca_enf2", "name": "Maca da Enfermaria", "x": -12.5, "z": -14.0, "size": 1.1},
		{"id": "hid_maca_uti", "name": "Maca da UTI", "x": 1.5, "z": -14.0, "size": 1.1},
		{"id": "hid_maca_expurgo", "name": "Maca do Expurgo", "x": 3.5, "z": 13.0, "size": 1.1},
		{"id": "hid_armario_recepcao", "name": "Armário da Recepção", "x": -10.0, "z": 6.0, "size": 1.1},
		{"id": "hid_armario_ambulatorio", "name": "Armário do Ambulatório", "x": 5.6, "z": 6.0, "size": 1.1},
		{"id": "hid_armario_vestiario", "name": "Armário do Vestiário", "x": 14.5, "z": 4.6, "size": 1.1},
		{"id": "hid_armario_copa", "name": "Armário da Copa", "x": 23.6, "z": 4.4, "size": 1.1},
		{"id": "hid_armario_centro", "name": "Armário do Centro Cirúrgico", "x": 23.5, "z": -13.0, "size": 1.1},
		{"id": "hid_caixote_estacionamento", "name": "Caixote do Estacionamento", "x": 23.0, "z": 13.5, "size": 1.1},
	]
	for h in hideouts:
		var s: float = h["size"]
		boxes.append({
			"x0": h["x"] - s * 0.5, "x1": h["x"] + s * 0.5,
			"z0": h["z"] - s * 0.5, "z1": h["z"] + s * 0.5,
			"h": 1.9, "kind": "hideout", "id": h["id"],
		})

	var areas: Array = [
		{"id": "enfermaria", "name": "Enfermaria", "x0": -25.0, "x1": -9.0, "z0": -16.0, "z1": -8.0, "color": Color(0.25, 0.27, 0.26)},
		{"id": "uti", "name": "UTI", "x0": -9.0, "x1": 5.0, "z0": -16.0, "z1": -8.0, "color": Color(0.23, 0.27, 0.29)},
		{"id": "centro_cirurgico", "name": "Centro Cirúrgico", "x0": 5.0, "x1": 25.0, "z0": -16.0, "z1": -8.0, "color": Color(0.25, 0.29, 0.30)},
		{"id": "corredor", "name": "Corredor Central", "x0": -25.0, "x1": 25.0, "z0": -8.0, "z1": -4.0, "color": Color(0.23, 0.25, 0.26)},
		{"id": "recepcao", "name": "Recepção", "x0": -25.0, "x1": -9.0, "z0": -4.0, "z1": 8.0, "color": Color(0.27, 0.26, 0.23)},
		{"id": "banheiros", "name": "Banheiros", "x0": -25.0, "x1": -17.0, "z0": 8.0, "z1": 16.0, "color": Color(0.24, 0.27, 0.29)},
		{"id": "farmacia", "name": "Farmácia", "x0": -17.0, "x1": -9.0, "z0": 8.0, "z1": 16.0, "color": Color(0.25, 0.27, 0.24)},
		{"id": "corredor_sul", "name": "Corredor Sul", "x0": -9.0, "x1": -5.0, "z0": -4.0, "z1": 16.0, "color": Color(0.23, 0.25, 0.26)},
		{"id": "ambulatorio", "name": "Ambulatório", "x0": -5.0, "x1": 7.0, "z0": -4.0, "z1": 8.0, "color": Color(0.26, 0.25, 0.24)},
		{"id": "expurgo", "name": "Expurgo", "x0": -5.0, "x1": 7.0, "z0": 8.0, "z1": 16.0, "color": Color(0.24, 0.25, 0.24)},
		{"id": "vestiario", "name": "Vestiário", "x0": 7.0, "x1": 16.0, "z0": -4.0, "z1": 6.0, "color": Color(0.24, 0.25, 0.24)},
		{"id": "copa", "name": "Copa", "x0": 16.0, "x1": 25.0, "z0": -4.0, "z1": 6.0, "color": Color(0.27, 0.26, 0.24)},
		{"id": "estacionamento", "name": "Estacionamento da Ambulância", "x0": 7.0, "x1": 25.0, "z0": 6.0, "z1": 16.0, "color": Color(0.22, 0.23, 0.23)},
	]

	var extraction: Array = [
		{"id": "A", "name": "Porta da Recepção", "x0": -24.4, "x1": -23.4, "z0": 0.7, "z1": 3.3, "door": "porta_recepcao"},
		{"id": "B", "name": "Portão da Ambulância", "x0": 14.7, "x1": 17.3, "z0": 14.4, "z1": 15.4, "door": "portao_ambulancia"},
		{"id": "C", "name": "Janela da Farmácia", "x0": -14.3, "x1": -11.7, "z0": 14.4, "z1": 15.4, "door": "janela_farmacia"},
		{"id": "D", "name": "Porta do Expurgo", "x0": -0.3, "x1": 2.3, "z0": 14.4, "z1": 15.4, "door": "porta_expurgo"},
	]

	# Âncoras de itens: posição (x, altura da superfície, z) + cômodo.
	var item_anchors: Dictionary = {
		"card": [
			{"pos": Vector3(-17.0, 0.95, -11.0), "room": "enfermaria"}, # posto de enfermagem
			{"pos": Vector3(-14.5, 0.78, -14.5), "room": "enfermaria"}, # mesinha de cabeceira
			{"pos": Vector3(-5.0, 0.9, -13.0), "room": "uti"}, # carrinho de monitor
			{"pos": Vector3(3.5, 0.95, -14.5), "room": "uti"}, # bancada da UTI
			{"pos": Vector3(12.0, 0.9, -14.0), "room": "centro_cirurgico"}, # mesa de instrumentos
			{"pos": Vector3(17.0, 0.85, -11.0), "room": "centro_cirurgico"}, # mesa de cirurgia
			{"pos": Vector3(-2.0, 0.8, 5.0), "room": "ambulatorio"}, # mesa de exame
			{"pos": Vector3(8.0, 1.2, 0.0), "room": "vestiario"}, # prateleira do vestiário
			{"pos": Vector3(19.0, 0.78, 2.0), "room": "copa"}, # mesa da copa
			{"pos": Vector3(11.0, 0.6, 13.0), "room": "estacionamento"}, # maca do estacionamento
		],
		"key": [
			{"pos": Vector3(-9.6, 1.2, -12.0), "room": "enfermaria"}, # prateleira leste
			{"pos": Vector3(-8.4, 1.2, -11.0), "room": "uti"}, # prateleira da UTI
			{"pos": Vector3(16.0, 1.2, -15.35), "room": "centro_cirurgico"}, # prateleira do centro
			{"pos": Vector3(18.0, 0.45, -7.1), "room": "corredor"}, # banco do corredor
			{"pos": Vector3(4.0, 0.78, 0.0), "room": "ambulatorio"}, # mesa do consultório
			{"pos": Vector3(-15.0, 0.95, 12.5), "room": "farmacia"}, # balcão da farmácia
			{"pos": Vector3(24.2, 0.9, 0.0), "room": "copa"}, # bancada da copa
			{"pos": Vector3(-19.5, 1.2, 15.2), "room": "banheiros"}, # prateleira dos banheiros
		],
		"crowbar": [
			{"pos": Vector3(-14.0, 0.95, 1.0), "room": "recepcao"}, # balcão da recepção
			{"pos": Vector3(-21.0, 0.45, -1.0), "room": "recepcao"}, # cadeira de espera
			{"pos": Vector3(-11.5, 0.8, 4.5), "room": "recepcao"}, # carrinho de medicação
			{"pos": Vector3(-24.3, 1.2, 5.0), "room": "recepcao"}, # prateleira da recepção
			{"pos": Vector3(6.0, 0.9, -7.2), "room": "corredor"}, # carrinho de parada
			{"pos": Vector3(9.0, 0.45, 4.9), "room": "vestiario"}, # banco do vestiário
			{"pos": Vector3(-10.0, 1.2, 9.0), "room": "farmacia"}, # prateleira da farmácia
			{"pos": Vector3(-24.3, 0.9, 12.0), "room": "banheiros"}, # pia dos banheiros
		],
		"cutter": [
			{"pos": Vector3(-21.0, 0.45, 1.5), "room": "recepcao"}, # cadeira de espera
			{"pos": Vector3(-24.3, 1.2, -12.0), "room": "enfermaria"}, # armário de remédios
			{"pos": Vector3(0.0, 0.9, 9.4), "room": "expurgo"}, # bancada do expurgo
			{"pos": Vector3(5.8, 1.2, 15.2), "room": "expurgo"}, # prateleira do expurgo
			{"pos": Vector3(21.5, 0.8, 14.6), "room": "estacionamento"}, # caixote do estacionamento
			{"pos": Vector3(15.0, 1.2, 15.2), "room": "estacionamento"}, # prateleira do estacionamento
			{"pos": Vector3(8.0, 0.9, -10.0), "room": "centro_cirurgico"}, # pia de escrubagem
			{"pos": Vector3(6.2, 1.2, 2.0), "room": "ambulatorio"}, # prateleira do ambulatório
		],
		"bottle": [
			{"pos": Vector3(-16.4, 1.2, 14.8), "room": "farmacia"}, # prateleira da farmácia
			{"pos": Vector3(-3.0, 0.45, -2.0), "room": "ambulatorio"}, # banco de espera
			{"pos": Vector3(-8.4, 1.2, -14.5), "room": "uti"}, # prateleira da UTI (sul)
			{"pos": Vector3(0.0, 0.9, -7.2), "room": "corredor"}, # carrinho do corredor
			{"pos": Vector3(20.0, 0.9, -14.8), "room": "centro_cirurgico"}, # bandeja do centro
			{"pos": Vector3(14.0, 0.45, 0.0), "room": "vestiario"}, # banco do vestiário
		],
	}
	var item_counts: Dictionary = {"key": 2, "crowbar": 2, "cutter": 2, "card": 2, "bottle": 6}

	# ---------------- Waypoints de navegação ----------------
	var wp_raw: Array = [
		# Corredor central (espinha)
		["c_w", -23.0, -6.0], ["c_rec", -20.0, -6.0], ["c_enf", -17.0, -6.0], ["c_arch", -7.0, -6.0],
		["c_brk", -5.0, -6.4], ["c_uti", -2.0, -6.0], ["c_amb", 1.0, -6.0], ["c_cent", 10.0, -6.0],
		["c_vest", 11.5, -6.0], ["c_copa", 20.5, -6.0], ["c_e", 23.0, -6.0],
		# Corredor sul
		["cs_in", -7.0, -2.8], ["cs_1", -7.0, 2.0], ["cs_2", -7.0, 8.0], ["cs_3", -7.0, 12.0], ["cs_s", -7.0, 13.4],
		# Enfermaria
		["en_in", -17.0, -9.6], ["en_n", -17.0, -13.5], ["en_w", -22.0, -12.0], ["en_e", -12.0, -12.0],
		# UTI
		["ut_in", -2.0, -9.6], ["ut_c", -2.0, -12.0], ["ut_w", -7.0, -12.5], ["ut_e", 3.0, -12.0],
		# Centro cirúrgico
		["cc_in", 10.0, -9.6], ["cc_c", 11.0, -12.0], ["cc_e", 20.0, -12.0], ["cc_d", 15.0, -14.0],
		# Recepção
		["r_in", -20.0, -2.4], ["r_c", -16.0, 2.5], ["r_ext", -23.4, 2.0], ["r_desk", -14.0, 1.0],
		["r_s", -12.0, 6.0], ["r_banh", -21.0, 6.4], ["r_door_sul", -10.6, 2.0],
		# Banheiros
		["b_in", -21.0, 9.6], ["b_c", -21.0, 12.5],
		# Farmácia
		["f_in", -10.6, 12.0], ["f_c", -13.0, 12.0], ["f_ext", -13.0, 14.4],
		# Ambulatório
		["a_in", 1.0, -2.4], ["a_c", 1.0, 2.0], ["a_sul", -3.4, 2.0],
		# Expurgo
		["x_in", -3.4, 12.0], ["x_c", 1.0, 11.5], ["x_ext", 1.0, 14.4], ["x_est", 8.6, 11.0],
		# Vestiário
		["ve_in", 11.5, -2.4], ["ve_c", 11.5, 2.0], ["ve_est", 11.5, 7.6],
		# Copa
		["co_in", 20.5, -2.4], ["co_c", 20.5, 2.0], ["co_est", 20.5, 7.6],
		# Estacionamento
		["es_c", 16.0, 11.0], ["es_ext", 16.0, 14.4],
	]
	var waypoints: Dictionary = {}
	for w in wp_raw:
		waypoints[w[0]] = Vector3(w[1], 0.0, w[2])

	var edge_raw: Array = [
		# Corredor central
		["c_w", "c_rec"], ["c_rec", "c_enf"], ["c_enf", "c_arch"], ["c_arch", "c_brk"],
		["c_brk", "c_uti"], ["c_uti", "c_amb"], ["c_amb", "c_cent"], ["c_cent", "c_vest"],
		["c_vest", "c_copa"], ["c_copa", "c_e"],
		# Corredor sul (arco aberto para o corredor)
		["c_arch", "cs_in"], ["cs_in", "cs_1"], ["cs_1", "cs_2"], ["cs_2", "cs_3"], ["cs_3", "cs_s"],
		# Enfermaria
		["c_enf", "en_in", "porta_enfermaria"], ["en_in", "en_n"], ["en_n", "en_w"], ["en_n", "en_e"],
		# UTI
		["c_uti", "ut_in", "porta_uti"], ["ut_in", "ut_c"], ["ut_c", "ut_w"], ["ut_c", "ut_e"],
		# Centro cirúrgico
		["c_cent", "cc_in", "porta_centro"], ["cc_in", "cc_c"], ["cc_c", "cc_e"], ["cc_c", "cc_d"], ["cc_d", "cc_e"],
		# Recepção
		["c_rec", "r_in", "porta_recepcao_corr"], ["r_in", "r_c"], ["r_c", "r_ext"], ["r_c", "r_desk"],
		["r_c", "r_s"], ["r_s", "r_banh"], ["r_banh", "b_in", "porta_banheiros"], ["r_c", "r_door_sul"],
		["r_door_sul", "cs_1", "porta_recepcao_sul"],
		# Banheiros
		["b_in", "b_c"],
		# Farmácia
		["cs_3", "f_in", "porta_farmacia"], ["f_in", "f_c"], ["f_c", "f_ext"],
		# Ambulatório
		["c_amb", "a_in", "porta_ambulatorio"], ["a_in", "a_c"], ["a_c", "a_sul"],
		["a_sul", "cs_1", "porta_ambulatorio_sul"],
		# Expurgo
		["cs_3", "x_in", "porta_expurgo_sul"], ["x_in", "x_c"], ["x_c", "x_ext"], ["x_c", "x_est"],
		# Vestiário
		["c_vest", "ve_in", "porta_vestiario"], ["ve_in", "ve_c"], ["ve_c", "ve_est"],
		# Copa
		["c_copa", "co_in", "porta_copa"], ["co_in", "co_c"], ["co_c", "co_est"],
		# Estacionamento
		["ve_est", "es_c", "porta_est_vestiario"], ["co_est", "es_c", "porta_est_copa"],
		["x_est", "es_c"], ["es_c", "es_ext"], ["ve_est", "co_est"],
	]
	var edges: Array = []
	for e in edge_raw:
		var door_id := ""
		if e.size() > 2:
			door_id = e[2]
		edges.append({"a": e[0], "b": e[1], "door": door_id})

	# Vigia: recepção -> corredor -> enfermaria -> UTI -> centro cirúrgico ->
	# corredor sul -> farmácia -> banheiros -> recepção -> corredor ->
	# ambulatório -> expurgo -> estacionamento -> vestiário -> copa -> recepção.
	var patrol_route: Array = []
	var r_loop := ["r_c", "r_in", "r_c", "r_desk", "r_c", "r_s", "r_c", "r_banh", "r_c", "r_door_sul", "r_c"]
	var en_loop := ["en_in", "en_n", "en_w", "en_n", "en_e", "en_n", "en_in"]
	var ut_loop := ["ut_in", "ut_c", "ut_w", "ut_c", "ut_e", "ut_c", "ut_in"]
	var cc_loop := ["cc_in", "cc_c", "cc_d", "cc_e", "cc_c", "cc_in"]
	var b_loop := ["b_in", "b_c", "b_in"]
	var f_loop := ["f_in", "f_c", "f_ext", "f_c", "f_in"]
	var a_loop := ["a_in", "a_c", "a_sul", "a_c", "a_in"]
	var x_loop := ["x_in", "x_c", "x_ext", "x_c", "x_est", "x_c", "x_in"]
	var ve_loop := ["ve_in", "ve_c", "ve_est", "ve_c", "ve_in"]
	var co_loop := ["co_in", "co_c", "co_est", "co_c", "co_in"]
	for _i in 3:
		patrol_route.append_array(r_loop)
	patrol_route.append_array(["c_rec", "c_enf"])
	patrol_route.append_array(en_loop)
	patrol_route.append_array(["c_enf", "c_uti"])
	patrol_route.append_array(ut_loop)
	patrol_route.append_array(["c_uti", "c_cent"])
	patrol_route.append_array(cc_loop)
	patrol_route.append_array(["c_cent", "c_arch", "cs_1", "cs_2", "cs_3"])
	patrol_route.append_array(f_loop)
	patrol_route.append_array(["cs_3", "cs_1", "r_door_sul", "r_c", "r_banh"])
	patrol_route.append_array(b_loop)
	patrol_route.append_array(["r_banh", "r_s", "r_c", "r_in"])
	patrol_route.append_array(["c_rec", "c_amb"])
	patrol_route.append_array(a_loop)
	patrol_route.append_array(["cs_1", "cs_3", "x_in"])
	patrol_route.append_array(x_loop)
	patrol_route.append_array(["es_c", "es_ext", "es_c", "ve_est", "ve_c", "ve_in"])
	patrol_route.append_array(["c_vest", "c_copa"])
	patrol_route.append_array(co_loop)
	patrol_route.append_array(["c_copa", "c_rec", "r_in", "r_c"])
	var patrol_routes: Array = [patrol_route]

	return {
		"id": "hospital",
		"name": "Hospital São Camilo",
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
		"breaker": {"name": "Quadro de Energia", "x": -5.0, "z": -8.0, "waypoint": "c_brk"},
		"cabinet": {"name": "Armário do Vigia", "x": -14.5, "z": 6.5, "slots": 6},
		"spawns": {
			"solo": [
				Vector3(-21.0, 0, -12.0), Vector3(18.0, 0, -12.0),
				Vector3(20.0, 0, 12.0), Vector3(2.0, 0, 3.0),
			],
			"guard": Vector3(-12.0, 0, 4.0),
		},
		"guard_start_yaw": 1.5708,
		"detain": Vector3(-12.0, 0, 5.5),
		"bounds": {"x0": -25.0, "x1": 25.0, "z0": -16.0, "z1": 16.0},
	}
