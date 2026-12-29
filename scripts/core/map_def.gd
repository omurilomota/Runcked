extends RefCounted
## Mapa "Bairro Abandonado" (graybox).
## Todos os dados do mapa vivem aqui: geometria sólida, portas, esconderijos,
## itens, waypoints de navegação, rotas do vigia e zonas de extração.
## O cliente usa os mesmos dados para construir o cenário visual.

const THICK := 0.4
const WALL_H := 4.0
const BUILDING_H := 5.0
const DOOR_H := 2.4
const GATE_H := 3.0
const THIN_WALL_H := 2.6

static func build() -> Dictionary:
	var boxes: Array = []

	# ---------------- Muros externos ----------------
	_wall_x(boxes, 28.3, -32.6, 32.6, [[-17.2, -14.4]]) # sul (vão do Bueiro da Viela Sul)
	_wall_z(boxes, 32.3, -28.6, 28.6, [[-23.2, -20.4]]) # leste (vão da Cerca do Pátio)
	_wall_z(boxes, -32.3, -28.6, 28.6, [[-2.0, 2.0]]) # oeste (vão do Portão Principal)
	_wall_x(boxes, -28.3, -32.6, 32.6, [[21.5, 24.5]]) # norte (vão do Portão de Serviço)

	# ---------------- Oficina (interior X -28..-12, Z -22..-5.4) ----------------
	_wall_x(boxes, -5.2, -28.4, -11.6, [[-22.0, -20.4]]) # fachada (rua)
	_wall_x(boxes, -22.2, -28.4, -11.6) # fundos
	_wall_z(boxes, -28.2, -22.4, -5.0) # oeste
	_wall_z(boxes, -11.8, -22.4, -5.0, [[-17.0, -15.4]]) # leste (para o Beco N1)

	# Blocos fechados ao redor da oficina
	_box(boxes, -32.6, -11.6, -28.6, -22.4, BUILDING_H, "building") # atrás da oficina
	_box(boxes, -32.6, -28.4, -22.4, -5.0, BUILDING_H, "building") # oeste da oficina

	# ---------------- Residência (interior X -7..8, Z -23..-5.4) ----------------
	_wall_z(boxes, -7.2, -23.4, -5.0) # oeste (divisa com o Beco N1)
	_wall_x(boxes, -5.2, -7.4, 8.4, [[-1.0, 0.6]]) # fachada (rua)
	_wall_z(boxes, 8.2, -23.4, -5.0) # leste
	_wall_x(boxes, -23.2, -7.4, 8.4, [[2.0, 3.6]]) # fundos (corredor)
	_box(boxes, 8.4, 11.6, -23.4, -5.0, BUILDING_H, "building") # bloco entre residência e pátio

	# ---------------- Pátio (interior X 12..32, Z -28..-5) ----------------
	_wall_z(boxes, 11.8, -28.0, -23.4, [[-26.6, -24.6]]) # oeste do pátio (porta do corredor)
	_wall_x(boxes, -5.2, 12.0, 32.4, [[16.0, 21.0]]) # fachada do pátio (vão aberto para a rua)

	# ---------------- Mercado (interior X -32..-12.4, Z 5.4..20) ----------------
	_wall_x(boxes, 5.2, -32.4, -11.6, [[-24.0, -22.4]]) # fachada (rua)
	_wall_x(boxes, 20.2, -32.4, -11.6, [[-26.0, -24.4]]) # fundos (viela sul)
	_wall_z(boxes, -12.2, 5.4, 20.0) # leste (Beco S1)

	# ---------------- Garagem (interior X -7.6..7.6, Z 5.4..20) ----------------
	_wall_x(boxes, 5.2, -8.0, 8.0, [[0.0, 1.6]]) # fachada (rua)
	_wall_x(boxes, 20.2, -8.0, 8.0, [[0.0, 1.6]]) # fundos (viela sul)
	_wall_z(boxes, -7.8, 5.0, 20.4) # oeste (Beco S1)
	_wall_z(boxes, 7.8, 5.0, 20.4) # leste (Beco S2)

	# ---------------- Blocos fechados ao sudeste e ao sul ----------------
	_box(boxes, 12.0, 32.6, 5.0, 28.6, BUILDING_H, "building") # leste do Beco S2 / sul-leste
	_box(boxes, -32.6, -17.2, 24.0, 28.6, BUILDING_H, "building") # atrás da viela sul (oeste do Bueiro)
	_box(boxes, -14.4, 12.0, 24.0, 28.6, BUILDING_H, "building") # atrás da viela sul (leste do Bueiro)

	# ---------------- Guarita / posto do vigia ----------------
	_box(boxes, -5.6, -2.8, 3.0, 5.0, THIN_WALL_H, "booth", 2.6)

	var doors: Array = [
		{"id": "portao_principal", "name": "Portão Principal", "x": -32.3, "z": 0.0, "w": 4.0, "h": GATE_H, "axis": "z", "type": "key"},
		{"id": "portao_servico", "name": "Portão de Serviço", "x": 23.0, "z": -28.3, "w": 3.0, "h": GATE_H, "axis": "x", "type": "crowbar"},
		{"id": "cerca_patio", "name": "Cerca do Pátio", "x": 32.3, "z": -21.8, "w": 2.8, "h": GATE_H, "axis": "z", "type": "cutter"},
		{"id": "bueiro_viela", "name": "Bueiro da Viela Sul", "x": -15.8, "z": 28.3, "w": 2.8, "h": GATE_H, "axis": "x", "type": "crowbar"},
		{"id": "oficina_frente", "name": "Porta da Oficina", "x": -21.2, "z": -5.2, "w": 1.6, "h": DOOR_H, "axis": "x", "type": "normal"},
		{"id": "oficina_fundos", "name": "Porta dos Fundos da Oficina", "x": -11.8, "z": -16.2, "w": 1.6, "h": DOOR_H, "axis": "z", "type": "crowbar"},
		{"id": "residencia_frente", "name": "Porta da Residência", "x": -0.2, "z": -5.2, "w": 1.6, "h": DOOR_H, "axis": "x", "type": "crowbar"},
		{"id": "residencia_fundos", "name": "Porta dos Fundos da Residência", "x": 2.8, "z": -23.2, "w": 1.6, "h": DOOR_H, "axis": "x", "type": "normal"},
		{"id": "patio_fundos", "name": "Porta do Corredor", "x": 11.8, "z": -25.6, "w": 2.0, "h": DOOR_H, "axis": "z", "type": "normal"},
		{"id": "mercado_frente", "name": "Porta do Mercado", "x": -23.2, "z": 5.2, "w": 1.6, "h": DOOR_H, "axis": "x", "type": "normal"},
		{"id": "mercado_fundos", "name": "Porta dos Fundos do Mercado", "x": -25.2, "z": 20.2, "w": 1.6, "h": DOOR_H, "axis": "x", "type": "normal"},
		{"id": "garagem_frente", "name": "Porta da Garagem", "x": 0.8, "z": 5.2, "w": 1.6, "h": DOOR_H, "axis": "x", "type": "normal"},
		{"id": "garagem_fundos", "name": "Porta dos Fundos da Garagem", "x": 0.8, "z": 20.2, "w": 1.6, "h": DOOR_H, "axis": "x", "type": "normal"},
	]

	# Esconderijos (caixas sólidas onde o jogador pode se esconder com E)
	var hideouts: Array = [
		{"id": "hid_oficina", "name": "Armário da Oficina", "x": -26.6, "z": -8.2, "size": 1.1},
		{"id": "hid_residencia", "name": "Armário da Residência", "x": 6.9, "z": -8.2, "size": 1.1},
		{"id": "hid_mercado1", "name": "Prateleira do Mercado", "x": -30.6, "z": 8.8, "size": 1.1},
		{"id": "hid_mercado2", "name": "Prateleira do Mercado", "x": -30.6, "z": 16.0, "size": 1.1},
		{"id": "hid_garagem", "name": "Caixote da Garagem", "x": 6.6, "z": 9.0, "size": 1.1},
		{"id": "hid_patio", "name": "Caçamba do Pátio", "x": 30.9, "z": -9.5, "size": 1.1},
		{"id": "hid_beco", "name": "Caixote do Beco", "x": -10.9, "z": -13.0, "size": 1.1},
	]
	for h in hideouts:
		var s: float = h["size"]
		boxes.append({
			"x0": h["x"] - s * 0.5, "x1": h["x"] + s * 0.5,
			"z0": h["z"] - s * 0.5, "z1": h["z"] + s * 0.5,
			"h": 1.9, "kind": "hideout", "id": h["id"],
		})

	var areas: Array = [
		{"id": "rua", "name": "Rua Principal", "x0": -32.0, "x1": 32.0, "z0": -5.0, "z1": 5.0, "color": Color(0.17, 0.18, 0.21)},
		{"id": "beco_n1", "name": "Beco da Oficina", "x0": -11.6, "x1": -7.0, "z0": -28.0, "z1": -5.0, "color": Color(0.22, 0.23, 0.27)},
		{"id": "corredor", "name": "Corredor dos Fundos", "x0": -7.0, "x1": 11.6, "z0": -28.0, "z1": -23.4, "color": Color(0.21, 0.22, 0.25)},
		{"id": "patio", "name": "Pátio", "x0": 12.0, "x1": 32.0, "z0": -28.0, "z1": -5.0, "color": Color(0.23, 0.25, 0.21)},
		{"id": "oficina", "name": "Oficina", "x0": -28.0, "x1": -12.0, "z0": -22.0, "z1": -5.4, "color": Color(0.26, 0.25, 0.23)},
		{"id": "residencia", "name": "Residência", "x0": -7.0, "x1": 8.0, "z0": -23.0, "z1": -5.4, "color": Color(0.27, 0.25, 0.23)},
		{"id": "mercado", "name": "Mercado", "x0": -32.0, "x1": -12.4, "z0": 5.4, "z1": 20.0, "color": Color(0.25, 0.27, 0.24)},
		{"id": "beco_s1", "name": "Beco do Mercado", "x0": -12.0, "x1": -8.0, "z0": 5.0, "z1": 24.0, "color": Color(0.22, 0.23, 0.27)},
		{"id": "garagem", "name": "Garagem", "x0": -7.6, "x1": 7.6, "z0": 5.4, "z1": 20.0, "color": Color(0.24, 0.25, 0.27)},
		{"id": "beco_s2", "name": "Beco da Garagem", "x0": 8.0, "x1": 12.0, "z0": 5.0, "z1": 24.0, "color": Color(0.22, 0.23, 0.27)},
		{"id": "viela", "name": "Viela Sul", "x0": -32.0, "x1": 12.0, "z0": 20.4, "z1": 24.0, "color": Color(0.21, 0.22, 0.25)},
		{"id": "bueiro", "name": "Passagem do Bueiro", "x0": -17.2, "x1": -14.4, "z0": 24.0, "z1": 28.3, "color": Color(0.18, 0.19, 0.22)},
	]

	var extraction: Array = [
		{"id": "A", "name": "Portão Principal", "x0": -31.6, "x1": -29.6, "z0": -1.6, "z1": 1.6, "door": "portao_principal"},
		{"id": "B", "name": "Portão de Serviço", "x0": 21.9, "x1": 24.1, "z0": -27.8, "z1": -25.4, "door": "portao_servico"},
		{"id": "C", "name": "Cerca do Pátio", "x0": 30.7, "x1": 32.1, "z0": -23.0, "z1": -20.6, "door": "cerca_patio"},
		{"id": "D", "name": "Bueiro da Viela Sul", "x0": -17.0, "x1": -14.6, "z0": 26.7, "z1": 28.1, "door": "bueiro_viela"},
	]

	var item_points: Dictionary = {
		"crowbar": [
			Vector3(-24.0, 0, -18.0), Vector3(-16.0, 0, -18.0), Vector3(-9.5, 0, -12.0),
			Vector3(-4.0, 0, 17.0), Vector3(-18.0, 0, 8.0),
		],
		"key": [
			Vector3(-4.0, 0, -16.5), Vector3(5.0, 0, -18.0), Vector3(4.0, 0, 14.5),
			Vector3(28.0, 0, -22.0), Vector3(-3.0, 0, -25.5), Vector3(25.0, 0, -12.0),
		],
		"cutter": [
			Vector3(-25.0, 0, -12.5), Vector3(-16.0, 0, -10.5), Vector3(-5.5, 0, 15.0),
		],
		"bottle": [
			Vector3(-18.0, 0, -19.0), Vector3(-18.0, 0, 14.0), Vector3(4.0, 0, 14.5), Vector3(28.0, 0, -22.0),
			Vector3(-9.5, 0, -20.0), Vector3(-10.0, 0, 13.5), Vector3(10.0, 0, 13.5), Vector3(-18.0, 0, 22.0),
		],
	}
	# Quantos itens de cada tipo são espalhados pelo mapa a cada partida.
	var item_counts: Dictionary = {"key": 2, "crowbar": 3, "cutter": 2, "bottle": 8}
	var bottle_count := 8

	# ---------------- Waypoints de navegação ----------------
	var wp_raw: Array = [
		# Rua principal
		["ext_a", -30.6, 0.0], ["r_w", -29.5, 0.0], ["r_mk", -23.2, 0.0], ["r_w1", -21.2, 0.0],
		["r_w2", -15.0, 0.0], ["r_bs1", -10.0, 0.0], ["r_w3", -6.0, 0.0], ["r_res", -0.2, 0.0],
		["r_gr", 0.8, 0.0], ["r_e1", 7.0, 0.0], ["r_bs2", 10.0, 0.0], ["r_e2", 14.0, 0.0],
		["r_e3", 18.5, 0.0], ["r_e4", 26.0, 0.0], ["r_e", 29.5, 0.0], ["det", -4.2, 1.7],
		# Oficina
		["of_in", -21.2, -7.5], ["of_h", -25.0, -8.5], ["of_a", -24.0, -12.0], ["of_b", -16.0, -12.0],
		["of_c", -24.0, -18.0], ["of_d", -16.0, -18.0], ["of_f", -13.5, -16.2], ["of_bt", -18.0, -19.0],
		# Residência
		["res_front", -0.2, -7.5], ["res_c", 0.0, -14.0], ["res_a", -4.0, -14.0], ["res_b", 4.0, -14.0],
		["res_k1", -4.0, -16.5], ["res_k2", 5.0, -18.0], ["res_back", 2.8, -21.5], ["res_h", 5.2, -8.2],
		# Mercado
		["mk_in", -23.2, 7.5], ["mk_a", -27.0, 11.0], ["mk_b", -18.0, 11.0], ["mk_c", -27.0, 16.5],
		["mk_d", -18.0, 16.5], ["mk_back", -25.2, 17.8], ["mk_h1", -29.4, 8.8], ["mk_h2", -29.4, 16.0],
		["mk_k", -26.0, 12.5], ["mk_bt", -18.0, 14.0],
		# Garagem
		["gr_in", 0.8, 7.5], ["gr_a", -4.0, 12.0], ["gr_b", 4.0, 12.0], ["gr_c", -4.0, 17.0],
		["gr_d", 4.0, 17.0], ["gr_back", 0.8, 17.8], ["gr_h", 5.4, 9.0], ["gr_k", -4.0, 14.0],
		["gr_bt", 4.0, 14.5],
		# Becos sul e viela
		["bs1_1", -10.0, 8.0], ["bs1_2", -10.0, 13.5], ["bs1_3", -10.0, 22.0],
		["bs2_1", 10.0, 8.0], ["bs2_2", 10.0, 13.5], ["bs2_3", 10.0, 22.0],
		["v_mk", -25.2, 22.0], ["v_a", -18.0, 22.0], ["v_gr", 0.8, 22.0],
		# Beco N1 e corredor dos fundos
		["bn_0", -9.3, -6.5], ["bn_cb", -9.5, -12.0], ["bn_1", -9.3, -16.2], ["bn_bt", -9.5, -20.0],
		["bn_2", -9.3, -25.5], ["cf_1", -3.0, -25.5], ["cf_2", 2.8, -25.5], ["cf_3", 10.5, -25.6],
		# Pátio
		["p_in", 18.5, -8.0], ["p_a", 25.0, -12.0], ["p_b", 14.5, -25.6], ["p_esc", 23.0, -26.3],
		["p_h", 29.3, -9.5], ["p_bt", 28.0, -22.0], ["p_cerca", 30.9, -21.8],
		# Passagem do Bueiro (viela sul -> muro sul)
		["v_mouth", -15.8, 22.6], ["v_cor", -15.8, 25.2], ["v_esc", -15.8, 27.3],
	]
	var waypoints: Dictionary = {}
	for w in wp_raw:
		waypoints[w[0]] = Vector3(w[1], 0.0, w[2])

	var edge_raw: Array = [
		# Rua (cadeia principal)
		["r_w", "ext_a"], ["r_w", "r_mk"], ["r_mk", "r_w1"], ["r_w1", "r_w2"], ["r_w2", "r_bs1"],
		["r_bs1", "r_w3"], ["r_w3", "r_res"], ["r_res", "r_gr"], ["r_gr", "r_e1"], ["r_e1", "r_bs2"],
		["r_bs2", "r_e2"], ["r_e2", "r_e3"], ["r_e3", "r_e4"], ["r_e4", "r_e"],
		["r_w3", "det"], ["det", "r_res"],
		# Oficina
		["r_w1", "of_in", "oficina_frente"], ["of_in", "of_a"], ["of_in", "of_b"], ["of_in", "of_h"],
		["of_a", "of_b"], ["of_a", "of_c"], ["of_b", "of_d"], ["of_c", "of_d"], ["of_b", "of_f"],
		["of_f", "bn_1", "oficina_fundos"], ["of_d", "of_bt"], ["of_c", "of_bt"], ["of_h", "of_a"],
		# Residência
		["r_res", "res_front", "residencia_frente"], ["res_front", "res_c"], ["res_front", "res_h"],
		["res_c", "res_a"], ["res_c", "res_b"], ["res_c", "res_back"], ["res_a", "res_k1"],
		["res_b", "res_k2"], ["res_b", "res_back"], ["res_back", "res_k2"], ["res_h", "res_c"],
		["res_back", "cf_2", "residencia_fundos"],
		# Mercado
		["r_mk", "mk_in", "mercado_frente"], ["mk_in", "mk_a"], ["mk_in", "mk_b"], ["mk_a", "mk_b"],
		["mk_a", "mk_c"], ["mk_b", "mk_d"], ["mk_c", "mk_d"], ["mk_c", "mk_back"], ["mk_d", "mk_back"],
		["mk_back", "v_mk", "mercado_fundos"], ["mk_in", "mk_h1"], ["mk_a", "mk_h1"], ["mk_a", "mk_h2"],
		["mk_c", "mk_h2"], ["mk_a", "mk_k"], ["mk_c", "mk_k"], ["mk_b", "mk_bt"], ["mk_d", "mk_bt"],
		# Garagem
		["r_gr", "gr_in", "garagem_frente"], ["gr_in", "gr_a"], ["gr_in", "gr_b"], ["gr_in", "gr_h"],
		["gr_a", "gr_c"], ["gr_b", "gr_d"], ["gr_c", "gr_d"], ["gr_c", "gr_back"], ["gr_d", "gr_back"],
		["gr_back", "v_gr", "garagem_fundos"], ["gr_b", "gr_h"], ["gr_a", "gr_k"], ["gr_b", "gr_bt"],
		["gr_d", "gr_bt"],
		# Becos sul e viela
		["r_bs1", "bs1_1"], ["bs1_1", "bs1_2"], ["bs1_2", "bs1_3"], ["bs1_3", "v_a"],
		["v_a", "v_gr"], ["v_gr", "bs2_3"], ["bs2_3", "bs2_2"], ["bs2_2", "bs2_1"], ["bs2_1", "r_bs2"],
		["v_mk", "v_a"], ["v_gr", "bs1_3"],
		# Beco N1 e corredor dos fundos
		["r_bs1", "bn_0"], ["bn_0", "bn_cb"], ["bn_cb", "bn_1"], ["bn_1", "bn_bt"], ["bn_bt", "bn_2"],
		["bn_2", "cf_1"], ["cf_1", "cf_2"], ["cf_2", "cf_3"], ["cf_3", "p_b", "patio_fundos"],
		# Pátio
		["r_e3", "p_in"], ["p_in", "p_a"], ["p_a", "p_b"], ["p_a", "p_esc"], ["p_a", "p_h"],
		["p_b", "p_esc"], ["p_a", "p_bt"], ["p_bt", "p_esc"], ["p_b", "p_bt"],
		["p_a", "p_cerca"], ["p_bt", "p_cerca"], ["p_esc", "p_cerca"],
		# Passagem do Bueiro
		["v_a", "v_mouth"], ["v_gr", "v_mouth"], ["v_mouth", "v_cor"], ["v_cor", "v_esc"],
	]
	var edges: Array = []
	for e in edge_raw:
		var door_id := ""
		if e.size() > 2:
			door_id = e[2]
		edges.append({"a": e[0], "b": e[1], "door": door_id})

	var patrol_routes: Array = [
		["r_w3", "r_res", "r_gr", "r_e1", "r_bs2", "r_e2", "r_e3", "p_in", "p_a", "p_esc", "p_b",
			"p_bt", "p_cerca", "p_bt", "p_b", "cf_3", "cf_2", "cf_1", "bn_2", "bn_1", "bn_0", "r_bs1", "r_w3"],
		["r_w3", "r_res", "r_gr", "r_e1", "r_bs2", "bs2_1", "bs2_2", "bs2_3", "v_gr", "v_mouth",
			"v_cor", "v_esc", "v_cor", "v_mouth", "v_a", "bs1_3", "bs1_2", "bs1_1", "r_bs1", "r_w3"],
	]

	return {
		"name": "Bairro Abandonado",
		"boxes": boxes,
		"doors": doors,
		"hideouts": hideouts,
		"areas": areas,
		"extraction": extraction,
		"item_points": item_points,
		"item_counts": item_counts,
		"bottle_count": bottle_count,
		"waypoints": waypoints,
		"edges": edges,
		"patrol_routes": patrol_routes,
		"spawns": {
			"solo": [
				Vector3(-24.0, 0, 2.5), Vector3(-19.0, 0, -2.5),
				Vector3(20.0, 0, 2.5), Vector3(25.0, 0, -2.5),
			],
			"guard": Vector3(24.0, 0, -10.0),
		},
		"guard_start_yaw": 0.0,
		"detain": Vector3(-4.2, 0, 1.8),
		"bounds": {"x0": -32.0, "x1": 32.0, "z0": -28.0, "z1": 28.0},
	}


# ---------------------------------------------------------------------------
# Helpers de construção
# ---------------------------------------------------------------------------

static func _box(boxes: Array, x0: float, x1: float, z0: float, z1: float, h: float = WALL_H, kind: String = "wall", y0: float = 0.0) -> void:
	boxes.append({"x0": x0, "x1": x1, "z0": z0, "z1": z1, "h": h, "kind": kind, "y0": y0})

static func _wall_x(boxes: Array, z: float, x0: float, x1: float, gaps: Array = [], h: float = WALL_H, kind: String = "wall", thick: float = THICK) -> void:
	var cur := x0
	var sorted := gaps.duplicate()
	sorted.sort_custom(func(a, b): return float(a[0]) < float(b[0]))
	for g in sorted:
		var g0: float = g[0]
		var g1: float = g[1]
		if g0 > cur + 0.01:
			_box(boxes, cur, minf(g0, x1), z - thick * 0.5, z + thick * 0.5, h, kind)
		cur = maxf(cur, g1)
	if cur < x1 - 0.01:
		_box(boxes, cur, x1, z - thick * 0.5, z + thick * 0.5, h, kind)

static func _wall_z(boxes: Array, x: float, z0: float, z1: float, gaps: Array = [], h: float = WALL_H, kind: String = "wall", thick: float = THICK) -> void:
	var cur := z0
	var sorted := gaps.duplicate()
	sorted.sort_custom(func(a, b): return float(a[0]) < float(b[0]))
	for g in sorted:
		var g0: float = g[0]
		var g1: float = g[1]
		if g0 > cur + 0.01:
			_box(boxes, x - thick * 0.5, x + thick * 0.5, cur, minf(g0, z1), h, kind)
		cur = maxf(cur, g1)
	if cur < z1 - 0.01:
		_box(boxes, x - thick * 0.5, x + thick * 0.5, cur, z1, h, kind)

## Caixa 2D/3D ocupada por uma porta fechada.
static func door_box(door: Dictionary) -> Dictionary:
	var x: float = door["x"]
	var z: float = door["z"]
	var w: float = door["w"]
	var h: float = door["h"]
	if door["axis"] == "x":
		return {"x0": x - w * 0.5, "x1": x + w * 0.5, "z0": z - THICK * 0.5, "z1": z + THICK * 0.5, "h": h, "y0": 0.0, "kind": "door", "id": door["id"]}
	return {"x0": x - THICK * 0.5, "x1": x + THICK * 0.5, "z0": z - w * 0.5, "z1": z + w * 0.5, "h": h, "y0": 0.0, "kind": "door", "id": door["id"]}

## Lista compacta de [x0, x1, z0, z1] para colisão no plano XZ.
static func rect_of(box: Dictionary) -> Array:
	return [box["x0"], box["x1"], box["z0"], box["z1"]]
