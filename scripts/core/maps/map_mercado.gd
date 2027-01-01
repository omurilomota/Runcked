extends RefCounted
## Mapa "Mercado Municipal à noite" (graybox) — v0.8.0 "Mercado & Estação".
## Planta retangular de 52 x 34 m (x -26..26, z -17..17), pé-direito 3,4 m:
## ao norte a câmara fria, o açougue, o estoque e a doca de carga; o corredor
## central cruza o prédio de leste a oeste; ao sul ficam o salão de vendas com
## gôndolas, os banheiros, o vestiário, o escritório do vigia, a adega, a copa
## e o estacionamento. Quatro rotas de fuga nas paredes externas (A portão da
## doca, B portão de serviço, C saída da câmara, D portão do estacionamento),
## o quadro de energia no corredor e o armário do vigia no escritório.

const MB = preload("res://scripts/core/maps/map_build.gd")

const H := 3.4 # pé-direito
const OUTER_T := 0.3
const INNER_T := 0.2
const DOOR_H := 2.2
const ROUTE_H := 2.8

static func build() -> Dictionary:
	var boxes: Array = []

	# ---------------- Paredes externas (0,3 m) ----------------
	MB.wall_x(boxes, -17.0, -26.15, 26.15, [], H, "wall", OUTER_T) # norte
	MB.wall_x(boxes, 17.0, -26.15, 26.15, [[-13.4, -10.6]], H, "wall", OUTER_T) # sul (portão do estacionamento)
	MB.wall_z(boxes, -26.0, -17.15, 17.15, [[-14.3, -11.7]], H, "wall", OUTER_T) # oeste (saída da câmara)
	MB.wall_z(boxes, 26.0, -17.15, 17.15, [[-14.4, -11.6], [-8.3, -5.7]], H, "wall", OUTER_T) # leste (doca e serviço)

	# ---------------- Paredes internas (0,2 m) ----------------
	# Ala norte (z -17..-9) | corredor central: portas da câmara, açougue, estoque e doca.
	MB.wall_x(boxes, -9.0, -26.0, 26.0, [[-21.7, -20.3], [-10.8, -9.2], [1.3, 2.7], [15.8, 18.2]], H, "wall", INNER_T)
	# Divisórias da ala norte: câmara | açougue | estoque | doca.
	MB.wall_z(boxes, -16.0, -17.0, -9.0, [], H, "wall", INNER_T)
	MB.wall_z(boxes, -4.0, -17.0, -9.0, [], H, "wall", INNER_T)
	MB.wall_z(boxes, 8.0, -17.0, -9.0, [], H, "wall", INNER_T)
	# Corredor central | ala sul: arco do salão, portas dos banheiros, escritório e copa.
	MB.wall_x(boxes, -5.0, -26.0, 26.0, [[-24.05, -22.95], [-19.05, -17.95], [-6.0, -2.0], [12.4, 13.6], [21.4, 22.6]], H, "wall", INNER_T)
	# Ala sul | estacionamento (z=11).
	MB.wall_x(boxes, 11.0, -26.0, 26.0, [[-21.7, -20.3], [-7.0, -5.0], [12.3, 13.7], [21.4, 22.6]], H, "wall", INNER_T)
	# Banheiros (z -5..1) | vestiário (z 1..11); salão | banheiros/vestiário.
	MB.wall_z(boxes, -21.0, -5.0, 1.0, [], H, "wall", INNER_T)
	MB.wall_x(boxes, 1.0, -26.0, -16.0, [], H, "wall", INNER_T)
	MB.wall_z(boxes, -16.0, -5.0, 11.0, [[5.35, 6.65]], H, "wall", INNER_T)
	# Salão | escritório e adega; escritório | adega; escritório/adega | copa.
	MB.wall_z(boxes, 8.0, -5.0, 11.0, [[-1.65, -0.35], [6.35, 7.65]], H, "wall", INNER_T)
	MB.wall_x(boxes, 3.0, 8.0, 18.0, [], H, "wall", INNER_T)
	MB.wall_z(boxes, 18.0, -5.0, 11.0, [], H, "wall", INNER_T)

	var doors: Array = [
		# Rotas de fuga (paredes externas)
		{"id": "portao_doca", "name": "Portão da Doca", "x": 26.0, "z": -13.0, "w": 2.8, "h": ROUTE_H, "axis": "z", "type": "cutter", "thick": OUTER_T},
		{"id": "portao_funcionarios", "name": "Portão de Serviço", "x": 26.0, "z": -7.0, "w": 2.6, "h": ROUTE_H, "axis": "z", "type": "crowbar", "thick": OUTER_T},
		{"id": "saida_camara", "name": "Saída da Câmara Fria", "x": -26.0, "z": -13.0, "w": 2.6, "h": ROUTE_H, "axis": "z", "type": "key", "thick": OUTER_T},
		{"id": "portao_estacionamento", "name": "Portão do Estacionamento", "x": -12.0, "z": 17.0, "w": 2.8, "h": ROUTE_H, "axis": "x", "type": "key", "thick": OUTER_T},
		# Portas normais (paredes internas)
		{"id": "porta_camara", "name": "Porta da Câmara Fria", "x": -21.0, "z": -9.0, "w": 1.4, "h": DOOR_H, "axis": "x", "type": "normal", "thick": INNER_T},
		{"id": "porta_acougue", "name": "Porta do Açougue", "x": -10.0, "z": -9.0, "w": 1.6, "h": DOOR_H, "axis": "x", "type": "normal", "thick": INNER_T},
		{"id": "porta_estoque", "name": "Porta do Estoque", "x": 2.0, "z": -9.0, "w": 1.4, "h": DOOR_H, "axis": "x", "type": "normal", "thick": INNER_T},
		{"id": "porta_doca", "name": "Porta da Doca", "x": 17.0, "z": -9.0, "w": 2.4, "h": DOOR_H, "axis": "x", "type": "normal", "thick": INNER_T},
		{"id": "porta_banheiro_m", "name": "Porta do Banheiro Masculino", "x": -23.5, "z": -5.0, "w": 1.1, "h": DOOR_H, "axis": "x", "type": "normal", "thick": INNER_T},
		{"id": "porta_banheiro_f", "name": "Porta do Banheiro Feminino", "x": -18.5, "z": -5.0, "w": 1.1, "h": DOOR_H, "axis": "x", "type": "normal", "thick": INNER_T},
		{"id": "porta_escritorio_corr", "name": "Porta do Escritório (Corredor)", "x": 13.0, "z": -5.0, "w": 1.2, "h": DOOR_H, "axis": "x", "type": "normal", "thick": INNER_T},
		{"id": "porta_copa", "name": "Porta da Copa", "x": 22.0, "z": -5.0, "w": 1.2, "h": DOOR_H, "axis": "x", "type": "normal", "thick": INNER_T},
		{"id": "porta_vestiario", "name": "Porta do Vestiário", "x": -16.0, "z": 6.0, "w": 1.3, "h": DOOR_H, "axis": "z", "type": "normal", "thick": INNER_T},
		{"id": "porta_escritorio", "name": "Porta do Escritório", "x": 8.0, "z": -1.0, "w": 1.3, "h": DOOR_H, "axis": "z", "type": "normal", "thick": INNER_T},
		{"id": "porta_adega", "name": "Porta da Adega", "x": 8.0, "z": 7.0, "w": 1.3, "h": DOOR_H, "axis": "z", "type": "normal", "thick": INNER_T},
		{"id": "porta_est_vest", "name": "Porta do Estacionamento (Vestiário)", "x": -21.0, "z": 11.0, "w": 1.4, "h": DOOR_H, "axis": "x", "type": "normal", "thick": INNER_T},
		{"id": "porta_est_salao", "name": "Porta do Estacionamento (Salão)", "x": -6.0, "z": 11.0, "w": 2.0, "h": DOOR_H, "axis": "x", "type": "normal", "thick": INNER_T},
		{"id": "porta_est_adega", "name": "Porta do Estacionamento (Adega)", "x": 13.0, "z": 11.0, "w": 1.4, "h": DOOR_H, "axis": "x", "type": "normal", "thick": INNER_T},
		{"id": "porta_est_copa", "name": "Porta do Estacionamento (Copa)", "x": 22.0, "z": 11.0, "w": 1.2, "h": DOOR_H, "axis": "x", "type": "normal", "thick": INNER_T},
	]

	# Esconderijos (caixotes, armários, gôndola virada)
	var hideouts: Array = [
		{"id": "hid_gondola", "name": "Gôndola Virada do Salão", "x": -12.0, "z": 9.9, "size": 1.1},
		{"id": "hid_caixote_doca", "name": "Caixote da Doca", "x": 10.5, "z": -15.6, "size": 1.1},
		{"id": "hid_caixote_estoque", "name": "Caixote do Estoque", "x": -1.8, "z": -15.6, "size": 1.1},
		{"id": "hid_armario_acougue", "name": "Armário do Açougue", "x": -15.2, "z": -16.0, "size": 1.1},
		{"id": "hid_prateleira_camara", "name": "Prateleira da Câmara", "x": -17.2, "z": -15.8, "size": 1.1},
		{"id": "hid_armario_vestiario", "name": "Armário do Vestiário", "x": -24.5, "z": 2.6, "size": 1.1},
		{"id": "hid_armario_escritorio", "name": "Armário do Escritório", "x": 16.5, "z": 1.8, "size": 1.1},
		{"id": "hid_prateleira_adega", "name": "Prateleira da Adega", "x": 16.5, "z": 9.5, "size": 1.1},
		{"id": "hid_balcao_copa", "name": "Balcão da Copa", "x": 24.5, "z": 8.6, "size": 1.1},
		{"id": "hid_caixote_estacionamento", "name": "Caixote do Estacionamento", "x": -1.0, "z": 14.6, "size": 1.1},
	]
	for h in hideouts:
		var s: float = h["size"]
		boxes.append({
			"x0": h["x"] - s * 0.5, "x1": h["x"] + s * 0.5,
			"z0": h["z"] - s * 0.5, "z1": h["z"] + s * 0.5,
			"h": 1.9, "kind": "hideout", "id": h["id"],
		})

	var areas: Array = [
		{"id": "camara", "name": "Câmara Fria", "x0": -26.0, "x1": -16.0, "z0": -17.0, "z1": -9.0, "color": Color(0.22, 0.27, 0.30)},
		{"id": "acougue", "name": "Açougue", "x0": -16.0, "x1": -4.0, "z0": -17.0, "z1": -9.0, "color": Color(0.29, 0.24, 0.24)},
		{"id": "estoque", "name": "Estoque", "x0": -4.0, "x1": 8.0, "z0": -17.0, "z1": -9.0, "color": Color(0.26, 0.25, 0.22)},
		{"id": "doca", "name": "Doca de Carga", "x0": 8.0, "x1": 26.0, "z0": -17.0, "z1": -9.0, "color": Color(0.24, 0.25, 0.27)},
		{"id": "corredor", "name": "Corredor Central", "x0": -26.0, "x1": 26.0, "z0": -9.0, "z1": -5.0, "color": Color(0.23, 0.24, 0.26)},
		{"id": "banheiro_m", "name": "Banheiro Masculino", "x0": -26.0, "x1": -21.0, "z0": -5.0, "z1": 1.0, "color": Color(0.24, 0.27, 0.29)},
		{"id": "banheiro_f", "name": "Banheiro Feminino", "x0": -21.0, "x1": -16.0, "z0": -5.0, "z1": 1.0, "color": Color(0.27, 0.25, 0.28)},
		{"id": "vestiario", "name": "Vestiário", "x0": -26.0, "x1": -16.0, "z0": 1.0, "z1": 11.0, "color": Color(0.24, 0.25, 0.24)},
		{"id": "salao", "name": "Salão de Vendas", "x0": -16.0, "x1": 8.0, "z0": -5.0, "z1": 11.0, "color": Color(0.28, 0.27, 0.23)},
		{"id": "escritorio", "name": "Escritório", "x0": 8.0, "x1": 18.0, "z0": -5.0, "z1": 3.0, "color": Color(0.25, 0.24, 0.27)},
		{"id": "adega", "name": "Adega de Bebidas", "x0": 8.0, "x1": 18.0, "z0": 3.0, "z1": 11.0, "color": Color(0.25, 0.26, 0.24)},
		{"id": "copa", "name": "Copa dos Funcionários", "x0": 18.0, "x1": 26.0, "z0": -5.0, "z1": 11.0, "color": Color(0.27, 0.26, 0.24)},
		{"id": "estacionamento", "name": "Estacionamento", "x0": -26.0, "x1": 26.0, "z0": 11.0, "z1": 17.0, "color": Color(0.22, 0.23, 0.22)},
	]

	var extraction: Array = [
		{"id": "A", "name": "Portão da Doca", "x0": 24.4, "x1": 25.4, "z0": -14.3, "z1": -11.7, "door": "portao_doca"},
		{"id": "B", "name": "Portão de Serviço", "x0": 24.4, "x1": 25.4, "z0": -8.2, "z1": -5.8, "door": "portao_funcionarios"},
		{"id": "C", "name": "Saída da Câmara Fria", "x0": -25.4, "x1": -24.4, "z0": -14.3, "z1": -11.7, "door": "saida_camara"},
		{"id": "D", "name": "Portão do Estacionamento", "x0": -13.3, "x1": -10.7, "z0": 15.5, "z1": 16.6, "door": "portao_estacionamento"},
	]

	# Âncoras de itens: posição (x, altura da superfície, z) + cômodo.
	# Todas ficam a >= 0,45 m de paredes, portas e esconderijos, e cada âncora
	# repousa sobre uma superfície real da cena (chão, gôndola, balcão, prateleira,
	# bancada, mesa ou caixote).
	var item_anchors: Dictionary = {
		"key": [
			{"pos": Vector3(-6.0, 1.5, 2.0), "room": "salao"},          # topo da gôndola 2
			{"pos": Vector3(-1.0, 1.5, 6.0), "room": "salao"},          # topo da gôndola 3
			{"pos": Vector3(1.0, 0.95, -3.0), "room": "salao"},         # balcão do caixa
			{"pos": Vector3(-10.0, 0.95, -16.25), "room": "acougue"},   # balcão do açougue
			{"pos": Vector3(7.2, 1.2, -13.5), "room": "estoque"},       # prateleira do estoque
			{"pos": Vector3(13.0, 0.8, -15.5), "room": "doca"},         # caixote da doca
			{"pos": Vector3(20.0, 0.8, -11.5), "room": "doca"},         # caixote da doca (leste)
			{"pos": Vector3(-17.0, 1.2, 2.0), "room": "vestiario"},     # prateleira do vestiário
			{"pos": Vector3(12.5, 0.78, 1.0), "room": "escritorio"},    # mesa do escritório
			{"pos": Vector3(11.0, 0.8, 9.8), "room": "adega"},          # caixote da adega
			{"pos": Vector3(21.0, 0.78, 4.0), "room": "copa"},          # mesa da copa
			{"pos": Vector3(-16.8, 0.9, -2.0), "room": "banheiro_f"},   # bancada do banheiro
		],
		"crowbar": [
			{"pos": Vector3(-11.0, 1.5, 2.0), "room": "salao"},         # topo da gôndola 1
			{"pos": Vector3(4.0, 1.5, 2.0), "room": "salao"},           # topo da gôndola 4
			{"pos": Vector3(-14.0, 0.85, 1.0), "room": "salao"},        # bancada de hortifrúti
			{"pos": Vector3(-7.5, 0.85, -11.5), "room": "acougue"},     # mesa de corte
			{"pos": Vector3(-0.5, 0.75, -11.5), "room": "estoque"},     # caixote do estoque
			{"pos": Vector3(-21.0, 1.2, -16.35), "room": "camara"},     # prateleira da câmara (norte)
			{"pos": Vector3(-25.3, 1.2, -10.0), "room": "camara"},      # prateleira da câmara (oeste)
			{"pos": Vector3(-25.35, 1.2, 6.0), "room": "vestiario"},    # armário do vestiário
			{"pos": Vector3(10.0, 1.2, 5.0), "room": "adega"},          # prateleira da adega
			{"pos": Vector3(19.0, 1.2, 8.0), "room": "copa"},           # prateleira da copa
			{"pos": Vector3(-25.2, 0.9, -2.0), "room": "banheiro_m"},   # bancada do banheiro
			{"pos": Vector3(-22.0, 0.8, 16.0), "room": "estacionamento"}, # caixote do estacionamento
		],
		"cutter": [
			{"pos": Vector3(-11.0, 1.5, 5.5), "room": "salao"},         # topo da gôndola 1
			{"pos": Vector3(-1.0, 1.5, 2.5), "room": "salao"},          # topo da gôndola 3
			{"pos": Vector3(-6.0, 1.5, 3.5), "room": "salao"},          # topo da gôndola 2
			{"pos": Vector3(4.0, 1.5, 4.0), "room": "salao"},           # topo da gôndola 4
			{"pos": Vector3(3.0, 0.95, -3.0), "room": "salao"},         # balcão do caixa
			{"pos": Vector3(9.0, 1.2, -4.0), "room": "escritorio"},     # prateleira do escritório
			{"pos": Vector3(15.0, 0.8, 7.0), "room": "adega"},          # caixote da adega
			{"pos": Vector3(24.8, 0.9, 1.0), "room": "copa"},           # bancada da copa
		],
		"bottle": [
			{"pos": Vector3(-6.0, 1.5, 5.0), "room": "salao"},          # topo da gôndola 2
			{"pos": Vector3(4.0, 1.5, 6.0), "room": "salao"},           # topo da gôndola 4
			{"pos": Vector3(-14.0, 0.85, 3.5), "room": "salao"},        # bancada de hortifrúti
			{"pos": Vector3(-8.0, 0.95, -16.25), "room": "acougue"},    # balcão do açougue
			{"pos": Vector3(4.5, 0.75, -15.5), "room": "estoque"},      # caixote do estoque
			{"pos": Vector3(22.5, 0.0, -15.8), "room": "doca"},         # pallet da doca (chão)
			{"pos": Vector3(-23.0, 0.8, -15.0), "room": "camara"},      # caixote da câmara
			{"pos": Vector3(-21.0, 0.45, 10.3), "room": "vestiario"},   # banco do vestiário
			{"pos": Vector3(17.3, 1.2, -2.0), "room": "escritorio"},    # arquivo do escritório
			{"pos": Vector3(-22.0, 1.2, 0.4), "room": "banheiro_m"},    # prateleira do banheiro
			{"pos": Vector3(-20.2, 1.2, 0.4), "room": "banheiro_f"},    # prateleira do banheiro
			{"pos": Vector3(8.0, 0.8, 16.0), "room": "estacionamento"}, # caixote do estacionamento
			{"pos": Vector3(18.0, 0.8, 16.0), "room": "estacionamento"}, # caixote do estacionamento
			{"pos": Vector3(2.0, 0.0, 12.2), "room": "estacionamento"}, # chão do estacionamento
		],
	}
	var item_counts: Dictionary = {"key": 2, "crowbar": 2, "cutter": 2, "bottle": 6}

	# ---------------- Waypoints de navegação ----------------
	var wp_raw: Array = [
		# Corredor central (espinha)
		["c_a", -25.0, -7.0], ["c_bm", -23.5, -7.0], ["c_cam", -21.0, -7.0], ["c_bf", -18.5, -7.0],
		["c_ac", -10.0, -7.0], ["c_arch", -4.0, -7.0], ["c_est", 2.0, -7.0], ["c_brk", 5.0, -7.0],
		["c_esc", 13.0, -7.0], ["c_doca", 17.0, -7.0], ["c_copa", 22.0, -7.0], ["c_ext", 24.4, -7.0],
		# Câmara fria
		["cam_in", -21.0, -10.2], ["cam_c", -21.0, -13.0], ["cam_ext", -24.4, -13.0],
		# Açougue
		["ac_in", -10.0, -10.3], ["ac_c", -10.0, -13.0], ["ac_w", -14.0, -13.0], ["ac_e", -6.0, -13.5],
		# Estoque
		["es_in", 2.0, -10.2], ["es_c", 2.0, -13.0], ["es_w", -1.5, -14.5], ["es_e", 6.0, -13.0],
		# Doca
		["do_in", 17.0, -10.3], ["do_c", 17.0, -13.0], ["do_w", 11.5, -13.0], ["do_ext", 24.4, -13.0],
		# Salão de vendas
		["s_in", -4.0, -3.4], ["s_n1", -13.5, -1.5], ["s_n2", -8.5, -1.5], ["s_n3", -3.5, -1.5],
		["s_n4", 1.5, -1.5], ["s_e", 6.2, -1.0],
		["a1_n", -8.5, 1.2], ["a1_s", -8.5, 6.4], ["a2_n", -3.5, 1.2], ["a2_s", -3.5, 6.4],
		["a3_n", 1.5, 1.2], ["a3_s", 1.5, 6.4],
		["s_s1", -8.5, 8.7], ["s_s2", -3.5, 8.7], ["s_s3", 1.5, 8.7], ["s_s4", 6.2, 9.0],
		["s_sw", -13.4, 8.6], ["s_wdoor", -14.7, 6.0], ["s_est", -6.0, 9.9], ["s_adega", 6.2, 7.0],
		# Vestiário
		["v_in", -17.6, 6.0], ["v_c", -21.0, 6.0], ["v_s", -21.0, 9.7],
		# Banheiros
		["bm_in", -23.5, -3.7], ["bm_s", -23.5, -0.6],
		["bf_in", -18.5, -3.7], ["bf_s", -18.5, -0.6],
		# Escritório
		["esc_in", 13.0, -3.7], ["esc_c", 13.0, -1.0], ["esc_door_w", 9.4, -1.0],
		# Adega
		["ad_door_w", 9.4, 7.0], ["ad_c", 13.0, 7.0], ["ad_est", 13.0, 9.7],
		# Copa
		["co_in", 22.0, -3.7], ["co_c", 22.0, 3.0], ["co_s", 22.0, 9.7],
		# Estacionamento
		["e_vest", -21.0, 12.6], ["e_mid", -13.0, 14.2], ["e_route", -12.0, 15.3],
		["e_salao", -6.0, 12.6], ["e_mid2", 3.5, 13.2], ["e_adega", 13.0, 12.6], ["e_copa", 22.0, 12.6],
	]
	var waypoints: Dictionary = {}
	for w in wp_raw:
		waypoints[w[0]] = Vector3(w[1], 0.0, w[2])

	var edge_raw: Array = [
		# Corredor central
		["c_a", "c_bm"], ["c_bm", "c_cam"], ["c_cam", "c_bf"], ["c_bf", "c_ac"],
		["c_ac", "c_arch"], ["c_arch", "c_est"], ["c_est", "c_brk"], ["c_brk", "c_esc"],
		["c_esc", "c_doca"], ["c_doca", "c_copa"], ["c_copa", "c_ext"],
		# Câmara fria
		["c_cam", "cam_in", "porta_camara"], ["cam_in", "cam_c"], ["cam_c", "cam_ext"],
		# Açougue
		["c_ac", "ac_in", "porta_acougue"], ["ac_in", "ac_c"], ["ac_c", "ac_w"], ["ac_c", "ac_e"],
		# Estoque
		["c_est", "es_in", "porta_estoque"], ["es_in", "es_c"], ["es_c", "es_w"], ["es_c", "es_e"],
		# Doca
		["c_doca", "do_in", "porta_doca"], ["do_in", "do_c"], ["do_c", "do_w"], ["do_c", "do_ext"],
		# Salão (arco aberto para o corredor)
		["c_arch", "s_in"], ["s_in", "s_n1"], ["s_n1", "s_n2"], ["s_n2", "s_n3"],
		["s_n3", "s_n4"], ["s_n4", "s_e"],
		["s_n2", "a1_n"], ["a1_n", "a1_s"], ["a1_s", "s_s1"],
		["s_n3", "a2_n"], ["a2_n", "a2_s"], ["a2_s", "s_s2"],
		["s_n4", "a3_n"], ["a3_n", "a3_s"], ["a3_s", "s_s3"],
		["s_s1", "s_s2"], ["s_s2", "s_s3"], ["s_s3", "s_s4"],
		["s_s1", "s_sw"], ["s_sw", "s_wdoor"], ["s_s2", "s_est"], ["s_s4", "s_adega"],
		# Vestiário
		["s_wdoor", "v_in", "porta_vestiario"], ["v_in", "v_c"], ["v_c", "v_s"],
		["v_s", "e_vest", "porta_est_vest"],
		# Banheiros
		["c_bm", "bm_in", "porta_banheiro_m"], ["bm_in", "bm_s"],
		["c_bf", "bf_in", "porta_banheiro_f"], ["bf_in", "bf_s"],
		# Escritório
		["c_esc", "esc_in", "porta_escritorio_corr"], ["esc_in", "esc_c"],
		["esc_c", "esc_door_w"], ["esc_door_w", "s_e", "porta_escritorio"],
		# Adega
		["s_adega", "ad_door_w", "porta_adega"], ["ad_door_w", "ad_c"], ["ad_c", "ad_est"],
		["ad_est", "e_adega", "porta_est_adega"],
		# Copa
		["c_copa", "co_in", "porta_copa"], ["co_in", "co_c"], ["co_c", "co_s"],
		["co_s", "e_copa", "porta_est_copa"],
		# Estacionamento
		["s_est", "e_salao", "porta_est_salao"],
		["e_vest", "e_mid"], ["e_mid", "e_route"], ["e_mid", "e_salao"],
		["e_salao", "e_mid2"], ["e_mid2", "e_adega"], ["e_adega", "e_copa"],
	]
	var edges: Array = []
	for e in edge_raw:
		var door_id := ""
		if e.size() > 2:
			door_id = e[2]
		edges.append({"a": e[0], "b": e[1], "door": door_id})

	# Vigia: escritório -> corredor -> doca -> estoque -> açougue -> câmara ->
	# banheiros -> salão (corredores de gôndola) -> vestiário -> estacionamento
	# -> salão -> adega -> copa -> corredor -> escritório.
	var patrol_route: Array = []
	var esc_loop := ["esc_c", "esc_in", "esc_c", "esc_door_w", "esc_c", "esc_in"]
	var doca_loop := ["do_in", "do_c", "do_w", "do_c", "do_ext", "do_c", "do_in"]
	var est_loop := ["es_in", "es_c", "es_w", "es_c", "es_e", "es_c", "es_in"]
	var ac_loop := ["ac_in", "ac_c", "ac_w", "ac_c", "ac_e", "ac_c", "ac_in"]
	var cam_loop := ["cam_in", "cam_c", "cam_ext", "cam_c", "cam_in"]
	var bf_loop := ["bf_in", "bf_s", "bf_in"]
	var bm_loop := ["bm_in", "bm_s", "bm_in"]
	var sal_loop := [
		"s_in", "s_n1", "a1_n", "a1_s", "s_s1", "s_s2", "a2_s", "a2_n", "s_n3", "s_n4",
		"a3_n", "a3_s", "s_s3", "s_s4", "s_e", "s_n4",
	]
	var vest_loop := ["v_in", "v_c", "v_s", "v_c", "v_in"]
	var estac_loop := [
		"e_salao", "e_mid", "e_route", "e_mid", "e_vest", "e_mid", "e_salao",
		"e_mid2", "e_adega", "e_mid2", "e_copa",
	]
	var adega_loop := ["s_adega", "ad_door_w", "ad_c", "ad_est", "ad_c", "ad_door_w", "s_adega"]
	var copa_loop := ["co_in", "co_c", "co_s", "co_c", "co_in"]
	for _i in 3:
		patrol_route.append_array(esc_loop)
	patrol_route.append_array(["c_esc"])
	patrol_route.append_array(doca_loop)
	patrol_route.append_array(["c_doca"])
	patrol_route.append_array(est_loop)
	patrol_route.append_array(["c_est"])
	patrol_route.append_array(ac_loop)
	patrol_route.append_array(["c_ac"])
	patrol_route.append_array(cam_loop)
	patrol_route.append_array(["c_cam"])
	patrol_route.append_array(bf_loop)
	patrol_route.append_array(["c_bf"])
	patrol_route.append_array(bm_loop)
	patrol_route.append_array(["c_bm"])
	patrol_route.append_array(["c_arch"])
	patrol_route.append_array(sal_loop)
	patrol_route.append_array(vest_loop)
	patrol_route.append_array(["s_s1"])
	patrol_route.append_array(estac_loop)
	patrol_route.append_array(["s_e"])
	patrol_route.append_array(adega_loop)
	patrol_route.append_array(["s_adega", "s_s4", "s_s3", "s_s2", "s_s1", "s_sw", "s_wdoor", "s_s1", "s_n1", "s_in"])
	patrol_route.append_array(["c_arch"])
	patrol_route.append_array(copa_loop)
	patrol_route.append_array(["c_copa"])
	patrol_route.append_array(["esc_in"])
	var patrol_routes: Array = [patrol_route]

	return {
		"id": "mercado",
		"name": "Mercado Municipal",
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
		"breaker": {"name": "Quadro de Energia", "x": 5.0, "z": -9.0, "waypoint": "c_brk"},
		"cabinet": {"name": "Armário do Vigia", "x": 15.0, "z": -3.0, "slots": 6},
		"spawns": {
			"solo": [
				Vector3(-9.0, 0, 14.5), Vector3(23.0, 0, 4.5),
				Vector3(5.5, 0, -11.0), Vector3(6.2, 0, 3.0),
			],
			"guard": Vector3(13.0, 0, 0.8),
		},
		"guard_start_yaw": 1.5708,
		"detain": Vector3(13.0, 0, 2.0),
		"bounds": {"x0": -26.0, "x1": 26.0, "z0": -17.0, "z1": 17.0},
	}
