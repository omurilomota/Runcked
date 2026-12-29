extends RefCounted
## Mapa "Escola Municipal à noite" (graybox).
## Planta retangular de 30 x 22 m (x -15..15, z -11..11), pé-direito 3,2 m:
## quadra coberta a oeste; refeitório ao norte; corredor central; portaria ao
## sul; salas 1 e 2 e coordenação a leste. Quatro rotas de fuga nas paredes
## externas (A portaria, B quadra, C janela do refeitório, D saída de incêndio).

const MB = preload("res://scripts/core/maps/map_build.gd")

const H := 3.2 # pé-direito
const OUTER_T := 0.3
const INNER_T := 0.2
const DOOR_H := 2.2
const ROUTE_H := 2.8

static func build() -> Dictionary:
	var boxes: Array = []

	# ---------------- Paredes externas (0,3 m) ----------------
	MB.wall_x(boxes, -11.0, -15.15, 15.15, [[2.0, 5.0]], H, "wall", OUTER_T) # norte (janela do refeitório)
	MB.wall_x(boxes, 11.0, -15.15, 15.15, [[-1.5, 1.5]], H, "wall", OUTER_T) # sul (portão da portaria)
	MB.wall_z(boxes, -15.0, -11.15, 11.15, [[4.5, 7.5]], H, "wall", OUTER_T) # oeste (portão da quadra)
	MB.wall_z(boxes, 15.0, -11.15, 11.15, [[-10.0, -7.0]], H, "wall", OUTER_T) # leste (saída de incêndio)

	# ---------------- Paredes internas (0,2 m) ----------------
	# Quadra (x -15..-4) | resto do prédio — vão da porta da quadra (z 0.8..2.2)
	MB.wall_z(boxes, -4.0, -11.0, 11.0, [[0.8, 2.2]], H, "wall", INNER_T)
	# Refeitório (z -11..-6) | corredor + sala 1 — vão da porta do refeitório (x -1.6..0.4)
	MB.wall_x(boxes, -6.0, -4.0, 15.0, [[-1.6, 0.4]], H, "wall", INNER_T)
	# Corredor (x -4..6) | salas 1 e 2 — vãos das portas das salas (z -3.85..-2.55 e 1.65..2.95)
	MB.wall_z(boxes, 6.0, -6.0, 5.0, [[-3.85, -2.55], [1.65, 2.95]], H, "wall", INNER_T)
	# Sala 1 | sala 2
	MB.wall_x(boxes, -0.4, 6.0, 15.0, [], H, "wall", INNER_T)
	# Corredor/portaria | coordenação/sala 2 — vãos do arco (x -1.2..1.2) e da porta da coordenação (x 4.35..5.65)
	MB.wall_x(boxes, 5.0, -4.0, 15.0, [[-1.2, 1.2], [4.35, 5.65]], H, "wall", INNER_T)
	# Portaria | coordenação
	MB.wall_z(boxes, 4.0, 5.0, 11.0, [], H, "wall", INNER_T)

	var doors: Array = [
		# Rotas de fuga (paredes externas)
		{"id": "portao_portaria", "name": "Portão da Portaria", "x": 0.0, "z": 11.0, "w": 3.0, "h": ROUTE_H, "axis": "x", "type": "key", "thick": OUTER_T},
		{"id": "portao_quadra", "name": "Portão da Quadra", "x": -15.0, "z": 6.0, "w": 3.0, "h": ROUTE_H, "axis": "z", "type": "crowbar", "thick": OUTER_T},
		{"id": "janela_refeitorio", "name": "Janela do Refeitório", "x": 3.5, "z": -11.0, "w": 3.0, "h": ROUTE_H, "axis": "x", "type": "cutter", "thick": OUTER_T},
		{"id": "saida_incendio", "name": "Saída de Incêndio", "x": 15.0, "z": -8.5, "w": 3.0, "h": ROUTE_H, "axis": "z", "type": "key", "thick": OUTER_T},
		# Portas normais (paredes internas)
		{"id": "porta_quadra", "name": "Porta da Quadra", "x": -4.0, "z": 1.5, "w": 1.4, "h": DOOR_H, "axis": "z", "type": "normal", "thick": INNER_T},
		{"id": "porta_refeitorio", "name": "Porta do Refeitório", "x": -0.6, "z": -6.0, "w": 2.0, "h": DOOR_H, "axis": "x", "type": "normal", "thick": INNER_T},
		{"id": "porta_sala1", "name": "Porta da Sala 1", "x": 6.0, "z": -3.2, "w": 1.3, "h": DOOR_H, "axis": "z", "type": "normal", "thick": INNER_T},
		{"id": "porta_sala2", "name": "Porta da Sala 2", "x": 6.0, "z": 2.3, "w": 1.3, "h": DOOR_H, "axis": "z", "type": "normal", "thick": INNER_T},
		{"id": "porta_coord", "name": "Porta da Coordenação", "x": 5.0, "z": 5.0, "w": 1.3, "h": DOOR_H, "axis": "x", "type": "normal", "thick": INNER_T},
	]

	# Esconderijos (armários, mesa virada, caixote)
	var hideouts: Array = [
		{"id": "hid_armario1", "name": "Armário do Corredor", "x": -3.2, "z": -2.0, "size": 1.1},
		{"id": "hid_armario2", "name": "Armário do Corredor", "x": -3.2, "z": 2.5, "size": 1.1},
		{"id": "hid_mesa", "name": "Mesa Virada do Refeitório", "x": 9.5, "z": -8.5, "size": 1.1},
		{"id": "hid_caixote", "name": "Caixote da Quadra", "x": -12.5, "z": -8.5, "size": 1.1},
		{"id": "hid_armario_coord", "name": "Armário da Coordenação", "x": 12.5, "z": 7.5, "size": 1.1},
	]
	for h in hideouts:
		var s: float = h["size"]
		boxes.append({
			"x0": h["x"] - s * 0.5, "x1": h["x"] + s * 0.5,
			"z0": h["z"] - s * 0.5, "z1": h["z"] + s * 0.5,
			"h": 1.9, "kind": "hideout", "id": h["id"],
		})

	var areas: Array = [
		{"id": "quadra", "name": "Quadra Coberta", "x0": -15.0, "x1": -4.0, "z0": -11.0, "z1": 11.0, "color": Color(0.24, 0.24, 0.20)},
		{"id": "refeitorio", "name": "Refeitório", "x0": -4.0, "x1": 15.0, "z0": -11.0, "z1": -6.0, "color": Color(0.27, 0.26, 0.23)},
		{"id": "corredor", "name": "Corredor Principal", "x0": -4.0, "x1": 6.0, "z0": -6.0, "z1": 5.0, "color": Color(0.22, 0.23, 0.26)},
		{"id": "portaria", "name": "Portaria", "x0": -4.0, "x1": 4.0, "z0": 5.0, "z1": 11.0, "color": Color(0.23, 0.24, 0.22)},
		{"id": "sala1", "name": "Sala 1", "x0": 6.0, "x1": 15.0, "z0": -6.0, "z1": -0.4, "color": Color(0.26, 0.25, 0.23)},
		{"id": "sala2", "name": "Sala 2", "x0": 6.0, "x1": 15.0, "z0": -0.4, "z1": 5.0, "color": Color(0.25, 0.26, 0.24)},
		{"id": "coord", "name": "Coordenação", "x0": 4.0, "x1": 15.0, "z0": 5.0, "z1": 11.0, "color": Color(0.25, 0.24, 0.27)},
	]

	var extraction: Array = [
		{"id": "A", "name": "Portão da Portaria", "x0": -1.3, "x1": 1.3, "z0": 9.6, "z1": 10.7, "door": "portao_portaria"},
		{"id": "B", "name": "Portão da Quadra", "x0": -14.4, "x1": -12.4, "z0": 4.7, "z1": 7.3, "door": "portao_quadra"},
		{"id": "C", "name": "Janela do Refeitório", "x0": 2.2, "x1": 4.8, "z0": -10.3, "z1": -8.9, "door": "janela_refeitorio"},
		{"id": "D", "name": "Saída de Incêndio", "x0": 13.5, "x1": 14.6, "z0": -9.8, "z1": -7.2, "door": "saida_incendio"},
	]

	# Âncoras de itens: posição (x, altura da superfície, z) + cômodo.
	# Todas ficam a >= 0,45 m de paredes, portas e esconderijos.
	var item_anchors: Dictionary = {
		"key": [
			{"pos": Vector3(-1.6, 1.0, 7.0), "room": "portaria"},     # balcão da portaria
			{"pos": Vector3(9.5, 0.95, 7.0), "room": "coord"},       # mesa da coordenação
			{"pos": Vector3(6.5, 1.0, -9.6), "room": "refeitorio"},  # balcão do refeitório
			{"pos": Vector3(11.8, 0.9, -4.2), "room": "sala1"},      # mesa da professora (sala 1)
			{"pos": Vector3(11.8, 0.9, 0.9), "room": "sala2"},       # mesa da professora (sala 2)
			{"pos": Vector3(0.6, 0.0, -1.5), "room": "corredor"},    # chão do corredor
			{"pos": Vector3(-8.0, 0.0, -4.0), "room": "quadra"},     # chão da quadra
			{"pos": Vector3(-2.9, 0.95, -7.5), "room": "refeitorio"},
			{"pos": Vector3(13.2, 0.0, -1.4), "room": "sala1"},
		],
		"crowbar": [
			{"pos": Vector3(-11.0, 0.0, 0.0), "room": "quadra"},
			{"pos": Vector3(-13.6, 0.0, -4.0), "room": "quadra"},    # canto de materiais
			{"pos": Vector3(5.5, 0.0, -9.8), "room": "refeitorio"},
			{"pos": Vector3(13.0, 0.0, -6.9), "room": "refeitorio"},
			{"pos": Vector3(-1.8, 0.0, -4.5), "room": "corredor"},
			{"pos": Vector3(6.0, 0.0, 9.0), "room": "coord"},
			{"pos": Vector3(13.8, 0.0, 4.0), "room": "sala2"},
			{"pos": Vector3(-3.0, 0.0, 9.8), "room": "portaria"},
			{"pos": Vector3(-13.6, 0.0, 9.0), "room": "quadra"},
		],
		"cutter": [
			{"pos": Vector3(8.0, 0.0, -1.4), "room": "sala1"},
			{"pos": Vector3(13.5, 0.0, -4.8), "room": "sala1"},
			{"pos": Vector3(7.6, 0.0, 4.0), "room": "sala2"},
			{"pos": Vector3(-6.0, 0.0, 8.5), "room": "quadra"},
			{"pos": Vector3(-8.5, 0.0, -9.0), "room": "quadra"},
			{"pos": Vector3(11.5, 0.0, -9.8), "room": "refeitorio"},
			{"pos": Vector3(5.2, 0.0, 6.0), "room": "coord"},
			{"pos": Vector3(3.0, 0.0, -1.0), "room": "corredor"},
		],
		"bottle": [
			{"pos": Vector3(2.2, 0.95, -7.4), "room": "refeitorio"},
			{"pos": Vector3(6.3, 0.95, -7.4), "room": "refeitorio"},
			{"pos": Vector3(12.0, 0.0, -9.0), "room": "refeitorio"},
			{"pos": Vector3(-7.0, 0.0, 5.0), "room": "quadra"},
			{"pos": Vector3(-11.5, 0.0, -2.0), "room": "quadra"},
			{"pos": Vector3(2.0, 0.0, 2.8), "room": "corredor"},
			{"pos": Vector3(1.5, 0.0, -5.0), "room": "corredor"},
			{"pos": Vector3(-2.0, 0.0, 6.3), "room": "portaria"},
			{"pos": Vector3(7.0, 0.0, 10.0), "room": "coord"},
			{"pos": Vector3(9.0, 0.95, 3.0), "room": "sala2"},
		],
	}
	var item_counts: Dictionary = {"key": 2, "crowbar": 2, "cutter": 2, "bottle": 6}

	# ---------------- Waypoints de navegação ----------------
	var wp_raw: Array = [
		# Quadra
		["q_n", -9.0, -7.5], ["q_h", -12.5, -6.2], ["q_c", -9.0, 0.0], ["q_s", -9.0, 8.0],
		["q_s1", -9.0, 4.0], ["q_door", -4.8, 1.5], ["q_ext", -13.2, 6.0],
		# Refeitório
		["r_in", -0.6, -7.4], ["r_c", 4.5, -7.6], ["r_ext_c", 3.5, -9.2], ["r_e1", 9.0, -6.9],
		["r_e2", 12.5, -7.0], ["r_ext_d", 13.2, -8.5],
		# Corredor principal
		["c_ref", -0.6, -4.6], ["c_quad", -2.4, 1.0], ["c_c", 1.0, 0.0], ["c_rooms", 4.6, -3.2],
		["c_rooms2", 4.6, 2.3], ["c_s", 1.0, 3.6], ["c_coord", 5.0, 4.0], ["c_arch", 0.0, 4.0],
		# Portaria
		["p_in", 0.0, 6.0], ["p_c", 0.0, 8.0], ["p_ext", 0.0, 9.2], ["p_desk", -1.6, 7.3],
		# Sala 1
		["s1_in", 7.0, -3.2], ["s1_c", 10.5, -1.6], ["s1_desk", 11.5, -4.2], ["s1_se", 13.5, -1.4],
		# Sala 2
		["s2_in", 7.0, 2.3], ["s2_c", 10.0, 2.5], ["s2_desk", 11.8, 0.9], ["s2_se", 13.5, 3.5],
		# Coordenação
		["g_coord", 9.0, 8.0], ["co_in", 5.0, 6.0], ["co_table", 9.5, 7.0], ["co_h", 10.6, 7.5],
		["co_s", 12.0, 9.6],
	]
	var waypoints: Dictionary = {}
	for w in wp_raw:
		waypoints[w[0]] = Vector3(w[1], 0.0, w[2])

	var edge_raw: Array = [
		# Corredor principal
		["c_quad", "c_c"], ["c_c", "c_ref"], ["c_c", "c_rooms"], ["c_c", "c_s"],
		["c_s", "c_rooms2"], ["c_s", "c_arch"], ["c_s", "c_coord"], ["c_rooms", "c_rooms2"],
		# Quadra (porta normal para o corredor)
		["c_quad", "q_door", "porta_quadra"], ["q_door", "q_c"], ["q_c", "q_n"], ["q_n", "q_h"],
		["q_c", "q_s1"], ["q_s1", "q_s"], ["q_s", "q_ext"], ["q_ext", "q_h"],
		# Refeitório (porta normal para o corredor)
		["c_ref", "r_in", "porta_refeitorio"], ["r_in", "r_c"], ["r_c", "r_ext_c"], ["r_c", "r_e1"],
		["r_e1", "r_e2"], ["r_e2", "r_ext_d"], ["r_ext_c", "r_in"],
		# Portaria (arco aberto para o corredor)
		["c_arch", "p_in"], ["p_in", "p_c"], ["p_c", "p_ext"], ["p_c", "p_desk"], ["p_in", "p_desk"],
		# Sala 1
		["c_rooms", "s1_in", "porta_sala1"], ["s1_in", "s1_c"], ["s1_c", "s1_desk"],
		["s1_c", "s1_se"], ["s1_in", "s1_desk"],
		# Sala 2
		["c_rooms2", "s2_in", "porta_sala2"], ["s2_in", "s2_c"], ["s2_c", "s2_desk"],
		["s2_c", "s2_se"], ["s2_desk", "s2_se"],
		# Coordenação
		["c_coord", "co_in", "porta_coord"], ["co_in", "co_table"], ["co_table", "g_coord"],
		["g_coord", "co_h"], ["co_table", "co_h"], ["co_table", "co_s"],
	]
	var edges: Array = []
	for e in edge_raw:
		var door_id := ""
		if e.size() > 2:
			door_id = e[2]
		edges.append({"a": e[0], "b": e[1], "door": door_id})

	# Vigia: coordenação -> corredor -> refeitório -> corredor -> portaria -> corredor -> quadra -> corredor
	# Voltas dentro de cada cômodo alongam o ciclo do vigia e abrem janelas para os fugitivos.
	var patrol_route: Array = []
	var coord_loop := ["co_table", "g_coord", "co_table", "co_in"]
	var ref_loop := ["r_in", "r_c", "r_ext_c", "r_c"]
	var port_loop := ["p_in", "p_desk", "p_c", "p_desk"]
	var quad_loop := ["q_door", "q_c", "q_s1", "q_s", "q_ext", "q_s", "q_s1", "q_c"]
	for _i in 6:
		patrol_route.append_array(coord_loop)
	patrol_route.append_array(["c_coord", "c_s", "c_c", "c_ref"])
	for _i in 4:
		patrol_route.append_array(ref_loop)
	patrol_route.append_array(["c_ref", "c_c", "c_s", "c_arch"])
	for _i in 4:
		patrol_route.append_array(port_loop)
	patrol_route.append_array(["c_arch", "c_s", "c_c", "c_quad"])
	for _i in 4:
		patrol_route.append_array(quad_loop)
	patrol_route.append_array(["c_quad", "c_c", "c_s", "c_coord", "co_in", "co_table"])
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
		"spawns": {
			"solo": [
				Vector3(-2.2, 0, 8.5), Vector3(2.2, 0, 8.5),
				Vector3(-2.0, 0, 0.0), Vector3(-8.5, 0, 2.5),
			],
			"guard": Vector3(9.0, 0, 8.0),
		},
		"guard_start_yaw": 0.93,
		"detain": Vector3(2.8, 0, 8.6),
		"bounds": {"x0": -15.0, "x1": 15.0, "z0": -11.0, "z1": 11.0},
	}
