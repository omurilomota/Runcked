extends RefCounted
## Mapa "Escola Municipal à noite" (graybox) — v0.7.0 "Escola Grande".
## Planta retangular de 46 x 30 m (x -23..23, z -15..15), pé-direito 3,2 m:
## quadra coberta a oeste; refeitório, biblioteca e laboratório ao norte;
## corredor principal leste-oeste; pátio coberto e portaria a sudoeste;
## banheiros, vestiário, sala 1, coordenação e sala 2 ao sul, ligados pelo
## corredor sul. Quatro rotas de fuga nas paredes externas (A portaria,
## B quadra, C janela do refeitório, D saída de incêndio), além do quadro de
## energia no corredor e do armário do vigia na portaria.

const MB = preload("res://scripts/core/maps/map_build.gd")

const H := 3.2 # pé-direito
const OUTER_T := 0.3
const INNER_T := 0.2
const DOOR_H := 2.2
const ROUTE_H := 2.8

static func build() -> Dictionary:
	var boxes: Array = []

	# ---------------- Paredes externas (0,3 m) ----------------
	MB.wall_x(boxes, -15.0, -23.15, 23.15, [[-6.5, -3.5]], H, "wall", OUTER_T) # norte (janela do refeitório)
	MB.wall_x(boxes, 15.0, -23.15, 23.15, [[-9.0, -6.0]], H, "wall", OUTER_T) # sul (portão da portaria)
	MB.wall_z(boxes, -23.0, -15.15, 15.15, [[-6.5, -3.5]], H, "wall", OUTER_T) # oeste (portão da quadra)
	MB.wall_z(boxes, 23.0, -15.15, 15.15, [[-7.5, -4.5]], H, "wall", OUTER_T) # leste (saída de incêndio)

	# ---------------- Paredes internas (0,2 m) ----------------
	# Quadra (x -23..-11) | prédio — vão da porta da quadra (z -6,7..-5,3)
	MB.wall_z(boxes, -11.0, -15.0, 15.0, [[-6.7, -5.3]], H, "wall", INNER_T)
	# Refeitório (x -11..1) | biblioteca (x 1..12) | laboratório (x 12..23), z -15..-8
	MB.wall_z(boxes, 1.0, -15.0, -8.0, [], H, "wall", INNER_T)
	MB.wall_z(boxes, 12.0, -15.0, -8.0, [], H, "wall", INNER_T)
	# Corredor principal (z -8..-4) | salas do norte — portas refeitório, biblioteca e laboratório
	MB.wall_x(boxes, -8.0, -11.0, 23.0, [[-7.0, -5.0], [5.8, 7.2], [16.8, 18.2]], H, "wall", INNER_T)
	# Corredor principal (z -8..-4) | pátio/banheiros/vestiário/corredor sul/sala 1
	# (arco do pátio, portas dos banheiros e vestiário, vão aberto do corredor sul)
	MB.wall_x(boxes, -4.0, -11.0, 23.0, [[-9.5, -6.5], [-2.6, -1.4], [1.4, 2.6], [5.85, 7.15], [9.2, 12.8]], H, "wall", INNER_T)
	# Pátio | banheiro M | banheiro F | vestiário
	MB.wall_z(boxes, -4.0, -4.0, 4.0, [], H, "wall", INNER_T)
	MB.wall_z(boxes, 0.0, -4.0, 4.0, [], H, "wall", INNER_T)
	MB.wall_z(boxes, 4.0, -4.0, 4.0, [], H, "wall", INNER_T)
	# Muro sul dos banheiros/vestiário (z=4) — arco pátio/portaria e vão do corredor sul
	MB.wall_x(boxes, 4.0, -11.0, 23.0, [[-9.5, -6.5], [9.0, 13.0]], H, "wall", INNER_T)
	# Corredor sul (x 9..13, z -4..15) | sala 2 (porta) e sala 1 / coordenação (portas)
	MB.wall_z(boxes, 9.0, -4.0, 15.0, [[8.85, 10.15]], H, "wall", INNER_T)
	MB.wall_z(boxes, 13.0, -4.0, 15.0, [[-0.65, 0.65], [8.85, 10.15]], H, "wall", INNER_T)

	var doors: Array = [
		# Rotas de fuga (paredes externas)
		{"id": "portao_portaria", "name": "Portão da Portaria", "x": -7.5, "z": 15.0, "w": 3.0, "h": ROUTE_H, "axis": "x", "type": "key", "thick": OUTER_T},
		{"id": "portao_quadra", "name": "Portão da Quadra", "x": -23.0, "z": -5.0, "w": 3.0, "h": ROUTE_H, "axis": "z", "type": "crowbar", "thick": OUTER_T},
		{"id": "janela_refeitorio", "name": "Janela do Refeitório", "x": -5.0, "z": -15.0, "w": 3.0, "h": ROUTE_H, "axis": "x", "type": "cutter", "thick": OUTER_T},
		{"id": "saida_incendio", "name": "Saída de Incêndio", "x": 23.0, "z": -6.0, "w": 3.0, "h": ROUTE_H, "axis": "z", "type": "key", "thick": OUTER_T},
		# Portas normais (paredes internas)
		{"id": "porta_quadra", "name": "Porta da Quadra", "x": -11.0, "z": -6.0, "w": 1.4, "h": DOOR_H, "axis": "z", "type": "normal", "thick": INNER_T},
		{"id": "porta_refeitorio", "name": "Porta do Refeitório", "x": -6.0, "z": -8.0, "w": 2.0, "h": DOOR_H, "axis": "x", "type": "normal", "thick": INNER_T},
		{"id": "porta_biblioteca", "name": "Porta da Biblioteca", "x": 6.5, "z": -8.0, "w": 1.4, "h": DOOR_H, "axis": "x", "type": "normal", "thick": INNER_T},
		{"id": "porta_laboratorio", "name": "Porta do Laboratório", "x": 17.5, "z": -8.0, "w": 1.4, "h": DOOR_H, "axis": "x", "type": "normal", "thick": INNER_T},
		{"id": "porta_banheiro_m", "name": "Porta do Banheiro Masculino", "x": -2.0, "z": -4.0, "w": 1.2, "h": DOOR_H, "axis": "x", "type": "normal", "thick": INNER_T},
		{"id": "porta_banheiro_f", "name": "Porta do Banheiro Feminino", "x": 2.0, "z": -4.0, "w": 1.2, "h": DOOR_H, "axis": "x", "type": "normal", "thick": INNER_T},
		{"id": "porta_vestiario", "name": "Porta do Vestiário", "x": 6.5, "z": -4.0, "w": 1.3, "h": DOOR_H, "axis": "x", "type": "normal", "thick": INNER_T},
		{"id": "porta_sala1", "name": "Porta da Sala 1", "x": 13.0, "z": 0.0, "w": 1.3, "h": DOOR_H, "axis": "z", "type": "normal", "thick": INNER_T},
		{"id": "porta_sala2", "name": "Porta da Sala 2", "x": 9.0, "z": 9.5, "w": 1.3, "h": DOOR_H, "axis": "z", "type": "normal", "thick": INNER_T},
		{"id": "porta_coord", "name": "Porta da Coordenação", "x": 13.0, "z": 9.5, "w": 1.3, "h": DOOR_H, "axis": "z", "type": "normal", "thick": INNER_T},
	]

	# Esconderijos (armários, mesa deitada de lado, caixotes)
	var hideouts: Array = [
		{"id": "hid_armario1", "name": "Armário do Corredor", "x": 8.0, "z": -7.45, "size": 1.1},
		{"id": "hid_armario2", "name": "Armário do Corredor", "x": 20.5, "z": -7.45, "size": 1.1},
		{"id": "hid_mesa", "name": "Mesa Virada do Refeitório", "x": -8.5, "z": -9.0, "size": 1.1},
		{"id": "hid_caixote", "name": "Caixote da Quadra", "x": -20.0, "z": -13.6, "size": 1.1},
		{"id": "hid_armario_coord", "name": "Armário da Coordenação", "x": 21.0, "z": 13.8, "size": 1.1},
		{"id": "hid_armario_bib", "name": "Armário da Biblioteca", "x": 10.8, "z": -14.25, "size": 1.1},
		{"id": "hid_armario_vest", "name": "Armário do Vestiário", "x": 4.8, "z": -3.2, "size": 1.1},
		{"id": "hid_caixote_patio", "name": "Caixote do Pátio", "x": -10.3, "z": -3.2, "size": 1.1},
	]
	for h in hideouts:
		var s: float = h["size"]
		boxes.append({
			"x0": h["x"] - s * 0.5, "x1": h["x"] + s * 0.5,
			"z0": h["z"] - s * 0.5, "z1": h["z"] + s * 0.5,
			"h": 1.9, "kind": "hideout", "id": h["id"],
		})

	var areas: Array = [
		{"id": "quadra", "name": "Quadra Coberta", "x0": -23.0, "x1": -11.0, "z0": -15.0, "z1": 15.0, "color": Color(0.24, 0.24, 0.20)},
		{"id": "refeitorio", "name": "Refeitório", "x0": -11.0, "x1": 1.0, "z0": -15.0, "z1": -8.0, "color": Color(0.27, 0.26, 0.23)},
		{"id": "biblioteca", "name": "Biblioteca", "x0": 1.0, "x1": 12.0, "z0": -15.0, "z1": -8.0, "color": Color(0.26, 0.24, 0.22)},
		{"id": "laboratorio", "name": "Laboratório", "x0": 12.0, "x1": 23.0, "z0": -15.0, "z1": -8.0, "color": Color(0.22, 0.26, 0.27)},
		{"id": "corredor", "name": "Corredor Principal", "x0": -11.0, "x1": 23.0, "z0": -8.0, "z1": -4.0, "color": Color(0.22, 0.23, 0.26)},
		{"id": "patio", "name": "Pátio Coberto", "x0": -11.0, "x1": -4.0, "z0": -4.0, "z1": 4.0, "color": Color(0.25, 0.26, 0.22)},
		{"id": "banheiro_m", "name": "Banheiro Masculino", "x0": -4.0, "x1": 0.0, "z0": -4.0, "z1": 4.0, "color": Color(0.24, 0.27, 0.29)},
		{"id": "banheiro_f", "name": "Banheiro Feminino", "x0": 0.0, "x1": 4.0, "z0": -4.0, "z1": 4.0, "color": Color(0.27, 0.25, 0.28)},
		{"id": "vestiario", "name": "Vestiário", "x0": 4.0, "x1": 9.0, "z0": -4.0, "z1": 4.0, "color": Color(0.24, 0.25, 0.24)},
		{"id": "corredor_sul", "name": "Corredor Sul", "x0": 9.0, "x1": 13.0, "z0": -4.0, "z1": 15.0, "color": Color(0.22, 0.23, 0.26)},
		{"id": "sala1", "name": "Sala 1", "x0": 13.0, "x1": 23.0, "z0": -4.0, "z1": 4.0, "color": Color(0.26, 0.25, 0.23)},
		{"id": "coord", "name": "Coordenação", "x0": 13.0, "x1": 23.0, "z0": 4.0, "z1": 15.0, "color": Color(0.25, 0.24, 0.27)},
		{"id": "sala2", "name": "Sala 2", "x0": -4.0, "x1": 9.0, "z0": 4.0, "z1": 15.0, "color": Color(0.25, 0.26, 0.24)},
		{"id": "portaria", "name": "Portaria", "x0": -11.0, "x1": -4.0, "z0": 4.0, "z1": 15.0, "color": Color(0.23, 0.24, 0.22)},
	]

	var extraction: Array = [
		{"id": "A", "name": "Portão da Portaria", "x0": -8.8, "x1": -6.2, "z0": 13.6, "z1": 14.7, "door": "portao_portaria"},
		{"id": "B", "name": "Portão da Quadra", "x0": -22.4, "x1": -21.4, "z0": -6.3, "z1": -3.7, "door": "portao_quadra"},
		{"id": "C", "name": "Janela do Refeitório", "x0": -6.3, "x1": -3.7, "z0": -14.3, "z1": -13.0, "door": "janela_refeitorio"},
		{"id": "D", "name": "Saída de Incêndio", "x0": 21.4, "x1": 22.4, "z0": -7.3, "z1": -4.7, "door": "saida_incendio"},
	]

	# Âncoras de itens: posição (x, altura da superfície, z) + cômodo.
	# Todas ficam a >= 0,45 m de paredes, portas e esconderijos, e cada âncora
	# repousa sobre uma superfície real da cena (chão, mesa, balcão, prateleira,
	# bancada ou degrau da arquibancada).
	var item_anchors: Dictionary = {
		"key": [
			{"pos": Vector3(-9.8, 1.2, -8.7), "room": "refeitorio"},    # prateleira do refeitório
			{"pos": Vector3(-6.8, 0.8, -11.2), "room": "refeitorio"},  # mesa longa 1
			{"pos": Vector3(4.0, 0.0, -12.0), "room": "biblioteca"},   # corredor entre estantes
			{"pos": Vector3(5.0, 1.2, -14.15), "room": "biblioteca"},  # estante norte A
			{"pos": Vector3(8.5, 0.78, -11.4), "room": "biblioteca"},  # mesa de leitura
			{"pos": Vector3(5.5, 0.0, 2.0), "room": "vestiario"},      # chão do vestiário
			{"pos": Vector3(15.2, 0.78, 11.0), "room": "coord"},       # mesa de trabalho
			{"pos": Vector3(18.0, 1.2, 14.15), "room": "coord"},       # estante da coordenação
			{"pos": Vector3(13.6, 0.0, 2.5), "room": "sala1"},         # chão da sala 1
		],
		"crowbar": [
			{"pos": Vector3(-8.5, 0.0, -6.0), "room": "corredor"},
			{"pos": Vector3(-6.0, 0.87, 6.5), "room": "portaria"},      # balcão da recepção
			{"pos": Vector3(2.0, 0.0, 9.0), "room": "sala2"},
			{"pos": Vector3(6.2, 0.76, 10.0), "room": "sala2"},         # carteira
			{"pos": Vector3(17.4, 0.76, 0.0), "room": "sala1"},         # carteira
			{"pos": Vector3(17.0, 0.9, -12.5), "room": "laboratorio"},  # bancada 1
			{"pos": Vector3(-3.0, 0.0, -10.5), "room": "refeitorio"},
			{"pos": Vector3(13.5, 1.2, -14.15), "room": "laboratorio"}, # prateleira norte
		],
		"cutter": [
			{"pos": Vector3(7.6, 0.78, -11.3), "room": "biblioteca"},   # mesa de leitura
			{"pos": Vector3(9.0, 1.2, -14.15), "room": "biblioteca"},   # estante norte B
			{"pos": Vector3(19.5, 0.9, -10.5), "room": "laboratorio"},  # bancada 2
			{"pos": Vector3(6.5, 0.0, 0.0), "room": "vestiario"},
			{"pos": Vector3(13.8, 0.0, 1.5), "room": "sala1"},
			{"pos": Vector3(0.6, 0.76, 12.0), "room": "sala2"},         # carteira
			{"pos": Vector3(17.0, 0.78, 8.0), "room": "coord"},         # mesa de reunião
			{"pos": Vector3(11.0, 0.0, 10.0), "room": "corredor_sul"},
			{"pos": Vector3(-3.0, 0.0, 6.0), "room": "sala2"},
		],
		"bottle": [
			{"pos": Vector3(-9.0, 0.9, -14.2), "room": "refeitorio"},   # balcão de servir
			{"pos": Vector3(-6.0, 0.8, -11.2), "room": "refeitorio"},   # mesa longa 1
			{"pos": Vector3(-2.0, 0.8, -11.2), "room": "refeitorio"},   # mesa longa 2
			{"pos": Vector3(-22.2, 1.15, -10.0), "room": "quadra"},     # arquibancada (degrau 3)
			{"pos": Vector3(-12.5, 0.0, 10.0), "room": "quadra"},
			{"pos": Vector3(3.4, 0.76, 12.0), "room": "sala2"},         # carteira
			{"pos": Vector3(1.5, 0.0, -6.0), "room": "corredor"},
			{"pos": Vector3(18.0, 0.0, -6.0), "room": "corredor"},
			{"pos": Vector3(16.6, 0.78, 11.0), "room": "coord"},        # mesa de trabalho
			{"pos": Vector3(-8.5, 0.0, 9.0), "room": "portaria"},
			{"pos": Vector3(-8.0, 0.78, 1.0), "room": "patio"},         # mesa do pátio
			{"pos": Vector3(8.2, 1.2, -1.0), "room": "vestiario"},      # prateleira dos armários
		],
	}
	var item_counts: Dictionary = {"key": 2, "crowbar": 2, "cutter": 2, "bottle": 6}

	# ---------------- Waypoints de navegação ----------------
	var wp_raw: Array = [
		# Quadra
		["q_in", -12.8, -6.0], ["q_c", -17.0, 0.0], ["q_n", -17.0, -12.5], ["q_s", -17.0, 11.0],
		["q_s1", -17.0, 5.5], ["q_ext", -21.4, -5.0],
		# Refeitório
		["r_in", -6.0, -9.4], ["r_c", -4.2, -11.6], ["r_w", -9.6, -11.2],
		["r_ext_c", -5.5, -12.9], ["r_se", -1.5, -12.0], ["r_s", -1.0, -9.3],
		# Biblioteca
		["b_in", 6.5, -9.4], ["b_c", 6.0, -11.6], ["b_w", 2.5, -11.5], ["b_s", 3.2, -13.2], ["b_e", 10.0, -10.5],
		# Laboratório
		["l_in", 17.5, -9.4], ["l_c", 16.5, -11.0], ["l_w", 13.5, -13.8], ["l_e", 20.5, -13.5], ["l_s", 19.5, -9.2],
		# Corredor principal
		["q_door", -9.5, -6.0], ["c_pat", -8.0, -5.6], ["c_ref", -6.0, -6.4], ["c_mid", -1.0, -6.0],
		["c_bib", 6.5, -6.4], ["c_brk", 12.0, -6.0], ["c_lab", 17.5, -6.4], ["d_ext", 21.3, -6.0],
		["c_bh", -2.0, -5.0], ["c_bh2", 2.0, -5.0], ["c_vest", 6.5, -5.0], ["c_cs", 11.0, -5.6],
		# Pátio
		["pt_in", -8.0, -2.0], ["pt_s", -8.0, 2.0],
		# Portaria
		["p_in", -8.0, 5.6], ["p_c", -7.5, 9.0], ["p_ext", -7.5, 13.4], ["p_desk", -5.0, 8.0], ["p_cab", -9.0, 12.0],
		# Banheiros e vestiário
		["bm_in", -2.0, -2.0], ["bm_s", -2.0, 2.0],
		["bf_in", 2.0, -2.0], ["bf_s", 2.0, 2.0],
		["v_in", 6.5, -2.0], ["v_c", 6.5, 1.2],
		# Corredor sul
		["cs_n", 11.0, -2.3], ["cs_1", 11.0, 0.0], ["cs_2", 11.0, 9.5], ["cs_s", 11.0, 12.5],
		# Sala 1
		["s1_in", 14.6, 0.0], ["s1_c", 18.0, 0.0], ["s1_n", 18.4, -2.6], ["s1_s", 18.4, 2.6],
		# Sala 2
		["s2_in", 7.5, 9.5], ["s2_c", 4.0, 9.5], ["s2_w", -0.5, 9.5], ["s2_n", 2.0, 5.4], ["s2_s", 2.0, 12.8],
		# Coordenação
		["co_in", 14.6, 9.5], ["co_c", 17.0, 9.5], ["co_n", 17.2, 6.0], ["co_s", 17.5, 12.6], ["co_e", 20.5, 10.5],
	]
	var waypoints: Dictionary = {}
	for w in wp_raw:
		waypoints[w[0]] = Vector3(w[1], 0.0, w[2])

	var edge_raw: Array = [
		# Corredor principal (espinha)
		["q_door", "c_pat"], ["c_pat", "c_ref"], ["c_ref", "c_mid"], ["c_mid", "c_bib"],
		["c_bib", "c_brk"], ["c_brk", "c_lab"], ["c_lab", "d_ext"],
		["c_mid", "c_bh"], ["c_mid", "c_bh2"], ["c_bib", "c_vest"], ["c_brk", "c_cs"],
		# Quadra
		["q_door", "q_in", "porta_quadra"], ["q_in", "q_ext"], ["q_in", "q_c"], ["q_c", "q_n"],
		["q_c", "q_s1"], ["q_s1", "q_s"], ["q_s", "q_ext"], ["q_s", "q_n"],
		# Refeitório
		["c_ref", "r_in", "porta_refeitorio"], ["r_in", "r_c"], ["r_c", "r_w"], ["r_c", "r_ext_c"],
		["r_c", "r_se"], ["r_se", "r_s"], ["r_s", "r_in"], ["r_w", "r_ext_c"],
		# Biblioteca
		["c_bib", "b_in", "porta_biblioteca"], ["b_in", "b_c"], ["b_c", "b_w"], ["b_c", "b_e"],
		["b_w", "b_s"], ["b_s", "b_c"],
		# Laboratório
		["c_lab", "l_in", "porta_laboratorio"], ["l_in", "l_c"], ["l_c", "l_w"], ["l_c", "l_e"],
		["l_in", "l_s"], ["l_s", "l_e"],
		# Pátio (arcos abertos)
		["c_pat", "pt_in"], ["pt_in", "pt_s"],
		# Portaria (arco aberto do pátio)
		["pt_s", "p_in"], ["p_in", "p_c"], ["p_c", "p_ext"], ["p_c", "p_desk"], ["p_in", "p_desk"],
		["p_c", "p_cab"], ["p_cab", "p_ext"], ["p_cab", "p_in"],
		# Banheiros e vestiário
		["c_bh", "bm_in", "porta_banheiro_m"], ["bm_in", "bm_s"],
		["c_bh2", "bf_in", "porta_banheiro_f"], ["bf_in", "bf_s"],
		["c_vest", "v_in", "porta_vestiario"], ["v_in", "v_c"],
		# Corredor sul (vão aberto para o corredor principal)
		["c_cs", "cs_n"], ["cs_n", "cs_1"], ["cs_1", "cs_2"], ["cs_2", "cs_s"],
		# Sala 1
		["cs_1", "s1_in", "porta_sala1"], ["s1_in", "s1_c"], ["s1_c", "s1_n"], ["s1_c", "s1_s"],
		# Sala 2
		["cs_2", "s2_in", "porta_sala2"], ["s2_in", "s2_c"], ["s2_c", "s2_w"], ["s2_c", "s2_n"],
		["s2_c", "s2_s"], ["s2_w", "s2_n"], ["s2_w", "s2_s"], ["s2_n", "s2_s"],
		# Coordenação
		["cs_2", "co_in", "porta_coord"], ["co_in", "co_c"], ["co_c", "co_n"], ["co_c", "co_s"], ["co_c", "co_e"],
	]
	var edges: Array = []
	for e in edge_raw:
		var door_id := ""
		if e.size() > 2:
			door_id = e[2]
		edges.append({"a": e[0], "b": e[1], "door": door_id})

	# Vigia: coordenação -> corredor sul -> sala 1 -> corredor -> biblioteca ->
	# refeitório -> laboratório -> banheiros -> vestiário -> quadra -> portaria
	# (via pátio) -> corredor sul -> sala 2 -> coordenação.
	# Voltas dentro de cada cômodo alongam o ciclo e abrem janelas para os fugitivos.
	var patrol_route: Array = []
	var coord_loop := ["co_c", "co_n", "co_c", "co_s", "co_c", "co_in"]
	var s1_loop := ["s1_in", "s1_c", "s1_n", "s1_c", "s1_s", "s1_c", "s1_in"]
	var bib_loop := ["b_in", "b_c", "b_e", "b_c", "b_w", "b_s", "b_c", "b_in"]
	var ref_loop := ["r_in", "r_c", "r_ext_c", "r_c", "r_w", "r_c", "r_in"]
	var lab_loop := ["l_in", "l_c", "l_e", "l_c", "l_w", "l_c", "l_in"]
	var bfs_loop := ["bf_in", "bf_s", "bf_in"]
	var bms_loop := ["bm_in", "bm_s", "bm_in"]
	var vest_loop := ["v_in", "v_c", "v_in"]
	var quad_loop := ["q_in", "q_c", "q_s1", "q_s", "q_c", "q_n", "q_c", "q_ext", "q_c", "q_in"]
	var port_loop := ["p_in", "p_desk", "p_c", "p_ext", "p_c", "p_cab", "p_c", "p_in"]
	var s2_loop := ["s2_in", "s2_c", "s2_w", "s2_c", "s2_s", "s2_c", "s2_n", "s2_c", "s2_in"]
	for _i in 4:
		patrol_route.append_array(coord_loop)
	patrol_route.append_array(["cs_2", "cs_1"])
	patrol_route.append_array(s1_loop)
	patrol_route.append_array(["cs_1", "cs_n", "c_cs", "c_brk", "c_bib"])
	patrol_route.append_array(bib_loop)
	patrol_route.append_array(["c_bib", "c_ref"])
	patrol_route.append_array(ref_loop)
	patrol_route.append_array(["c_ref", "c_lab"])
	patrol_route.append_array(lab_loop)
	patrol_route.append_array(["c_lab", "c_brk", "c_mid", "c_bh2"])
	patrol_route.append_array(bfs_loop)
	patrol_route.append_array(["c_bh2", "c_mid", "c_bh"])
	patrol_route.append_array(bms_loop)
	patrol_route.append_array(["c_bh", "c_mid", "c_vest"])
	patrol_route.append_array(vest_loop)
	patrol_route.append_array(["c_vest", "c_bib", "c_mid", "q_door"])
	patrol_route.append_array(quad_loop)
	patrol_route.append_array(["q_door", "c_pat", "pt_in", "pt_s"])
	patrol_route.append_array(port_loop)
	patrol_route.append_array(["pt_s", "pt_in", "c_pat", "c_ref", "c_mid", "c_brk", "c_cs", "cs_n", "cs_2"])
	patrol_route.append_array(s2_loop)
	patrol_route.append_array(["cs_2", "cs_n", "co_in"])
	var patrol_routes: Array = [patrol_route]

	return {
		"id": "escola",
		"name": "Escola Municipal",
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
		"breaker": {"name": "Quadro de Energia", "x": 12.0, "z": -8.0, "waypoint": "c_brk"},
		"cabinet": {"name": "Armário do Vigia", "x": -10.4, "z": 12.5, "slots": 6},
		"spawns": {
			"solo": [
				Vector3(-8.6, 0, 5.2), Vector3(-5.6, 0, 9.6),
				Vector3(-6.0, 0, -6.0), Vector3(-14.0, 0, 6.0),
			],
			"guard": Vector3(17.5, 0, 9.5),
		},
		"guard_start_yaw": 1.5708,
		"detain": Vector3(-7.5, 0, 11.5),
		"bounds": {"x0": -23.0, "x1": 23.0, "z0": -15.0, "z1": 15.0},
	}
