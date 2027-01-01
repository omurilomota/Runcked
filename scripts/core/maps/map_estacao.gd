extends RefCounted
## Mapa "Estação Linha Morta" (graybox) — v0.8.0 "Mercado & Estação".
## Planta retangular de 56 x 30 m (x -28..28, z -15..15), pé-direito 3,6 m:
## ao norte o pátio de cargas e a plataforma com trilhos e vagões parados;
## o corredor central cruza a estação de leste a oeste; ao sul ficam o saguão
## com as cancelas, a bilheteria, os banheiros, a sala de controle, a sala de
## espera e o túnel. Quatro rotas de fuga nas paredes externas (A portão da
## plataforma, B cancelas, C cerca do pátio, D boca do túnel), o quadro de
## energia no corredor e o armário do vigia na sala de controle.

const MB = preload("res://scripts/core/maps/map_build.gd")

const H := 3.6 # pé-direito
const OUTER_T := 0.3
const INNER_T := 0.2
const DOOR_H := 2.2
const ROUTE_H := 2.8

static func build() -> Dictionary:
	var boxes: Array = []

	# ---------------- Paredes externas (0,3 m) ----------------
	MB.wall_x(boxes, -15.0, -28.15, 28.15, [[-19.5, -16.5]], H, "wall", OUTER_T) # norte (cerca do pátio)
	MB.wall_x(boxes, 15.0, -28.15, 28.15, [[-7.5, -4.5], [20.6, 23.4]], H, "wall", OUTER_T) # sul (cancelas, boca do túnel)
	MB.wall_z(boxes, -28.0, -15.15, 15.15, [], H, "wall", OUTER_T) # oeste
	MB.wall_z(boxes, 28.0, -15.15, 15.15, [[-11.5, -8.5]], H, "wall", OUTER_T) # leste (portão da plataforma)

	# ---------------- Paredes internas (0,2 m) ----------------
	# Ala norte | corredor central: portas do pátio e da plataforma (duas).
	MB.wall_x(boxes, -5.0, -28.0, 28.0, [[-22.8, -21.2], [0.8, 3.2], [19.3, 20.7]], H, "wall", INNER_T)
	# Pátio de cargas | plataforma: arco aberto de 4 m.
	MB.wall_z(boxes, -8.0, -15.0, -5.0, [[-12.0, -8.0]], H, "wall", INNER_T)
	# Corredor central | ala sul: porta da bilheteria, arco do saguão, controle e túnel.
	MB.wall_x(boxes, -1.0, -28.0, 28.0, [[-24.7, -23.3], [-8.0, -4.0], [11.35, 12.65], [21.3, 22.7]], H, "wall", INNER_T)
	# Bilheteria/banheiros | saguão (x=-20).
	MB.wall_z(boxes, -20.0, -1.0, 15.0, [[2.35, 3.65], [10.4, 11.6]], H, "wall", INNER_T)
	# Bilheteria | banheiros (z=7).
	MB.wall_x(boxes, 7.0, -28.0, -20.0, [], H, "wall", INNER_T)
	# Saguão | controle/espera (x=8).
	MB.wall_z(boxes, 8.0, -1.0, 15.0, [[2.35, 3.65], [10.35, 11.65]], H, "wall", INNER_T)
	# Controle | espera (z=7).
	MB.wall_x(boxes, 7.0, 8.0, 16.0, [[11.4, 12.6]], H, "wall", INNER_T)
	# Controle/espera | túnel (x=16).
	MB.wall_z(boxes, 16.0, -1.0, 15.0, [[2.35, 3.65], [10.35, 11.65]], H, "wall", INNER_T)

	var doors: Array = [
		# Rotas de fuga (paredes externas)
		{"id": "portao_plataforma", "name": "Portão da Plataforma", "x": 28.0, "z": -10.0, "w": 3.0, "h": ROUTE_H, "axis": "z", "type": "crowbar", "thick": OUTER_T},
		{"id": "cancelas", "name": "Saída das Cancelas", "x": -6.0, "z": 15.0, "w": 3.0, "h": ROUTE_H, "axis": "x", "type": "key", "thick": OUTER_T},
		{"id": "cerca_cargas", "name": "Cerca do Pátio de Cargas", "x": -18.0, "z": -15.0, "w": 3.0, "h": ROUTE_H, "axis": "x", "type": "cutter", "thick": OUTER_T},
		{"id": "boca_tunel", "name": "Boca do Túnel", "x": 22.0, "z": 15.0, "w": 2.8, "h": ROUTE_H, "axis": "x", "type": "key", "thick": OUTER_T},
		# Portas normais (paredes internas)
		{"id": "porta_patio_corr", "name": "Porta do Pátio de Cargas", "x": -22.0, "z": -5.0, "w": 1.6, "h": DOOR_H, "axis": "x", "type": "normal", "thick": INNER_T},
		{"id": "porta_plataforma", "name": "Porta da Plataforma", "x": 2.0, "z": -5.0, "w": 2.4, "h": DOOR_H, "axis": "x", "type": "normal", "thick": INNER_T},
		{"id": "porta_plataforma_leste", "name": "Porta Leste da Plataforma", "x": 20.0, "z": -5.0, "w": 1.4, "h": DOOR_H, "axis": "x", "type": "normal", "thick": INNER_T},
		{"id": "porta_bilheteria", "name": "Porta da Bilheteria", "x": -24.0, "z": -1.0, "w": 1.4, "h": DOOR_H, "axis": "x", "type": "normal", "thick": INNER_T},
		{"id": "porta_controle", "name": "Porta da Sala de Controle", "x": 12.0, "z": -1.0, "w": 1.3, "h": DOOR_H, "axis": "x", "type": "normal", "thick": INNER_T},
		{"id": "porta_tunel", "name": "Porta do Túnel", "x": 22.0, "z": -1.0, "w": 1.4, "h": DOOR_H, "axis": "x", "type": "normal", "thick": INNER_T},
		{"id": "porta_bilheteria_sag", "name": "Porta da Bilheteria (Saguão)", "x": -20.0, "z": 3.0, "w": 1.3, "h": DOOR_H, "axis": "z", "type": "normal", "thick": INNER_T},
		{"id": "porta_banheiros", "name": "Porta dos Banheiros", "x": -20.0, "z": 11.0, "w": 1.2, "h": DOOR_H, "axis": "z", "type": "normal", "thick": INNER_T},
		{"id": "porta_espera", "name": "Porta da Sala de Espera", "x": 8.0, "z": 11.0, "w": 1.3, "h": DOOR_H, "axis": "z", "type": "normal", "thick": INNER_T},
		{"id": "porta_controle_sag", "name": "Porta do Controle (Saguão)", "x": 8.0, "z": 3.0, "w": 1.3, "h": DOOR_H, "axis": "z", "type": "normal", "thick": INNER_T},
		{"id": "porta_controle_espera", "name": "Porta Controle/Espera", "x": 12.0, "z": 7.0, "w": 1.2, "h": DOOR_H, "axis": "x", "type": "normal", "thick": INNER_T},
		{"id": "porta_tunel_controle", "name": "Porta do Túnel (Controle)", "x": 16.0, "z": 3.0, "w": 1.3, "h": DOOR_H, "axis": "z", "type": "normal", "thick": INNER_T},
		{"id": "porta_tunel_espera", "name": "Porta do Túnel (Espera)", "x": 16.0, "z": 11.0, "w": 1.3, "h": DOOR_H, "axis": "z", "type": "normal", "thick": INNER_T},
	]

	# Esconderijos (bancas, caixotes, armários, vagão aberto, quiosque)
	var hideouts: Array = [
		{"id": "hid_banca_patio", "name": "Banca do Pátio", "x": -26.0, "z": -13.5, "size": 1.1},
		{"id": "hid_caixote_patio", "name": "Caixote do Pátio", "x": -11.0, "z": -13.6, "size": 1.1},
		{"id": "hid_vagao", "name": "Vagão Aberto", "x": 12.0, "z": -13.4, "size": 1.1},
		{"id": "hid_armario_plataforma", "name": "Armário da Plataforma", "x": 24.0, "z": -6.4, "size": 1.1},
		{"id": "hid_armario_bilheteria", "name": "Armário da Bilheteria", "x": -26.6, "z": 5.4, "size": 1.1},
		{"id": "hid_armario_banheiros", "name": "Armário dos Banheiros", "x": -26.6, "z": 13.6, "size": 1.1},
		{"id": "hid_quiosque_sag", "name": "Quiosque do Saguão", "x": -14.0, "z": 12.0, "size": 1.1},
		{"id": "hid_armario_controle", "name": "Armário do Controle", "x": 15.0, "z": 5.6, "size": 1.1},
		{"id": "hid_banca_espera", "name": "Banca da Espera", "x": 14.6, "z": 13.6, "size": 1.1},
		{"id": "hid_caixote_tunel", "name": "Caixote do Túnel", "x": 26.2, "z": 5.0, "size": 1.1},
	]
	for h in hideouts:
		var s: float = h["size"]
		boxes.append({
			"x0": h["x"] - s * 0.5, "x1": h["x"] + s * 0.5,
			"z0": h["z"] - s * 0.5, "z1": h["z"] + s * 0.5,
			"h": 1.9, "kind": "hideout", "id": h["id"],
		})

	var areas: Array = [
		{"id": "patio_cargas", "name": "Pátio de Cargas", "x0": -28.0, "x1": -8.0, "z0": -15.0, "z1": -5.0, "color": Color(0.23, 0.24, 0.23)},
		{"id": "plataforma", "name": "Plataforma", "x0": -8.0, "x1": 28.0, "z0": -15.0, "z1": -5.0, "color": Color(0.23, 0.24, 0.26)},
		{"id": "corredor", "name": "Corredor Central", "x0": -28.0, "x1": 28.0, "z0": -5.0, "z1": -1.0, "color": Color(0.24, 0.24, 0.25)},
		{"id": "bilheteria", "name": "Bilheteria", "x0": -28.0, "x1": -20.0, "z0": -1.0, "z1": 7.0, "color": Color(0.27, 0.25, 0.22)},
		{"id": "banheiros", "name": "Banheiros", "x0": -28.0, "x1": -20.0, "z0": 7.0, "z1": 15.0, "color": Color(0.24, 0.27, 0.29)},
		{"id": "saguao", "name": "Saguão de Passageiros", "x0": -20.0, "x1": 8.0, "z0": -1.0, "z1": 15.0, "color": Color(0.27, 0.26, 0.23)},
		{"id": "controle", "name": "Sala de Controle", "x0": 8.0, "x1": 16.0, "z0": -1.0, "z1": 7.0, "color": Color(0.24, 0.26, 0.27)},
		{"id": "espera", "name": "Sala de Espera", "x0": 8.0, "x1": 16.0, "z0": 7.0, "z1": 15.0, "color": Color(0.26, 0.24, 0.24)},
		{"id": "tunel", "name": "Túnel", "x0": 16.0, "x1": 28.0, "z0": -1.0, "z1": 15.0, "color": Color(0.19, 0.20, 0.21)},
	]

	var extraction: Array = [
		{"id": "A", "name": "Portão da Plataforma", "x0": 26.4, "x1": 27.4, "z0": -11.3, "z1": -8.7, "door": "portao_plataforma"},
		{"id": "B", "name": "Saída das Cancelas", "x0": -7.3, "x1": -4.7, "z0": 13.4, "z1": 14.4, "door": "cancelas"},
		{"id": "C", "name": "Cerca do Pátio de Cargas", "x0": -19.3, "x1": -16.7, "z0": -14.4, "z1": -13.4, "door": "cerca_cargas"},
		{"id": "D", "name": "Boca do Túnel", "x0": 20.8, "x1": 23.2, "z0": 13.4, "z1": 14.4, "door": "boca_tunel"},
	]

	# Âncoras de itens: posição (x, altura da superfície, z) + cômodo.
	# Todas ficam a >= 0,45 m de paredes, portas e esconderijos, e cada âncora
	# repousa sobre uma superfície real da cena (chão, banco, balcão, prateleira,
	# mesa, caixote ou carrinho).
	var item_anchors: Dictionary = {
		"key": [
			{"pos": Vector3(16.0, 0.8, -7.2), "room": "plataforma"},     # carrinho de bagagem
			{"pos": Vector3(4.0, 0.8, -12.6), "room": "plataforma"},     # caixote junto ao vagão
			{"pos": Vector3(22.0, 0.45, -12.8), "room": "plataforma"},   # caixa baixa da plataforma
			{"pos": Vector3(-13.5, 0.8, -13.4), "room": "patio_cargas"}, # caixote do pátio
			{"pos": Vector3(-24.0, 0.8, -12.2), "room": "patio_cargas"}, # caixote do pátio (oeste)
			{"pos": Vector3(-22.0, 1.2, 5.6), "room": "bilheteria"},     # prateleira da bilheteria
			{"pos": Vector3(-24.0, 1.2, 14.2), "room": "banheiros"},     # prateleira dos banheiros
			{"pos": Vector3(11.0, 0.9, 5.0), "room": "controle"},        # mesa de controle
			{"pos": Vector3(10.0, 0.45, 10.0), "room": "espera"},        # banco da espera
			{"pos": Vector3(-14.0, 0.45, -1.85), "room": "corredor"},    # banco do corredor
		],
		"crowbar": [
			{"pos": Vector3(-15.0, 0.95, 1.0), "room": "saguao"},        # balcão de informações
			{"pos": Vector3(-16.5, 0.95, 10.0), "room": "saguao"},       # balcão do quiosque
			{"pos": Vector3(2.0, 0.8, 5.0), "room": "saguao"},           # carrinho de bagagem
			{"pos": Vector3(-11.0, 0.45, 4.5), "room": "saguao"},        # banco do saguão
			{"pos": Vector3(-19.0, 0.8, -7.6), "room": "patio_cargas"},  # caixote do pátio (sul)
			{"pos": Vector3(-26.0, 0.95, 1.0), "room": "bilheteria"},    # guichê da bilheteria
			{"pos": Vector3(-26.2, 0.9, 9.0), "room": "banheiros"},      # pia dos banheiros
			{"pos": Vector3(8.6, 1.2, 0.2), "room": "controle"},         # prateleira do controle
			{"pos": Vector3(11.0, 0.78, 13.4), "room": "espera"},        # mesa da espera
			{"pos": Vector3(20.0, 0.8, 6.0), "room": "tunel"},           # caixote do túnel
			{"pos": Vector3(10.0, 0.45, -1.85), "room": "corredor"},     # banco do corredor
		],
		"cutter": [
			{"pos": Vector3(6.0, 0.45, -7.2), "room": "plataforma"},     # banco da plataforma
			{"pos": Vector3(-12.0, 0.95, 12.0), "room": "saguao"},       # balcão de achados e perdidos
			{"pos": Vector3(-18.0, 0.9, -1.6), "room": "corredor"},      # máquinas de bilhete
			{"pos": Vector3(-26.0, 0.95, 3.4), "room": "bilheteria"},    # guichê da bilheteria
			{"pos": Vector3(13.6, 0.9, 9.4), "room": "espera"},          # balcão da espera
			{"pos": Vector3(26.0, 1.2, 12.0), "room": "tunel"},          # prateleira do túnel
			{"pos": Vector3(13.2, 0.95, -0.2), "room": "controle"},      # painel de alavancas
			{"pos": Vector3(-22.0, 0.9, 8.6), "room": "banheiros"},      # pia dos banheiros
		],
		"bottle": [
			{"pos": Vector3(-11.0, 0.45, 6.5), "room": "saguao"},        # banco do saguão
			{"pos": Vector3(-11.0, 0.45, 8.5), "room": "saguao"},        # banco do saguão
			{"pos": Vector3(-21.0, 0.9, -11.5), "room": "patio_cargas"}, # carrinho de carga do pátio
			{"pos": Vector3(-10.0, 0.8, -7.6), "room": "patio_cargas"},  # caixote do pátio (leste)
			{"pos": Vector3(10.5, 0.8, -12.6), "room": "plataforma"},    # caixote junto ao vagão aberto
			{"pos": Vector3(24.0, 0.6, 2.0), "room": "tunel"},           # caixote do túnel (norte)
		],
	}
	var item_counts: Dictionary = {"key": 2, "crowbar": 2, "cutter": 2, "bottle": 6}

	# ---------------- Waypoints de navegação ----------------
	var wp_raw: Array = [
		# Corredor central (espinha)
		["c_w", -26.5, -3.0], ["c_bil", -24.0, -3.0], ["c_patio", -22.0, -3.0],
		["c_arch", -6.0, -3.0], ["c_plata", 2.0, -3.0], ["c_brk", 8.0, -3.0],
		["c_ctrl", 12.0, -3.0], ["c_plat_l", 20.0, -3.0], ["c_tun", 22.0, -3.0], ["c_e", 26.5, -3.0],
		# Pátio de cargas
		["pa_in", -22.0, -6.4], ["pa_c", -22.0, -10.0], ["pa_ext", -18.0, -13.4], ["pa_arch", -9.6, -10.0],
		# Plataforma
		["pl_arch", -6.4, -10.0], ["pl_c", -1.0, -10.0], ["pl_mid", 8.0, -10.0], ["pl_e", 18.0, -10.0],
		["pl_ext", 26.4, -10.0], ["pl_in", 2.0, -6.4], ["pl_in2", 20.0, -6.4],
		# Bilheteria
		["bil_in", -24.0, 0.6], ["bil_c", -24.0, 3.0],
		# Banheiros
		["bh_in", -21.6, 11.0], ["bh_s", -24.5, 11.0],
		# Saguão
		["sg_in", -6.0, 0.8], ["sg_c", -6.0, 6.0], ["sg_bil", -18.4, 3.0], ["sg_bh", -18.4, 11.0],
		["sg_cont", 6.4, 3.0], ["sg_esp", 6.4, 11.0], ["sg_ext", -6.0, 13.4], ["sg_kiosk", -13.0, 6.0],
		# Sala de controle
		["ct_in", 12.0, 0.6], ["ct_c", 12.0, 3.0], ["ct_esp", 12.0, 5.4],
		# Sala de espera
		["es_cont", 12.0, 8.6], ["es_c", 12.0, 11.0], ["es_in", 9.6, 11.0],
		# Túnel
		["tn_in", 22.0, 0.6], ["tn_c", 22.0, 7.0], ["tn_ct", 18.4, 3.0], ["tn_esp", 18.4, 11.0],
		["tn_ext", 22.0, 13.4],
	]
	var waypoints: Dictionary = {}
	for w in wp_raw:
		waypoints[w[0]] = Vector3(w[1], 0.0, w[2])

	var edge_raw: Array = [
		# Corredor central
		["c_w", "c_bil"], ["c_bil", "c_patio"], ["c_patio", "c_arch"], ["c_arch", "c_plata"],
		["c_plata", "c_brk"], ["c_brk", "c_ctrl"], ["c_ctrl", "c_plat_l"], ["c_plat_l", "c_tun"],
		["c_tun", "c_e"],
		# Pátio de cargas
		["c_patio", "pa_in", "porta_patio_corr"], ["pa_in", "pa_c"], ["pa_c", "pa_ext"], ["pa_c", "pa_arch"],
		# Plataforma
		["pa_arch", "pl_arch"], ["pl_arch", "pl_c"], ["pl_c", "pl_mid"], ["pl_mid", "pl_e"],
		["pl_e", "pl_ext"], ["pl_in", "pl_mid"], ["pl_in", "pl_c"], ["pl_in2", "pl_e"],
		["c_plata", "pl_in", "porta_plataforma"], ["c_plat_l", "pl_in2", "porta_plataforma_leste"],
		# Bilheteria
		["c_bil", "bil_in", "porta_bilheteria"], ["bil_in", "bil_c"],
		# Banheiros
		["sg_bh", "bh_in", "porta_banheiros"], ["bh_in", "bh_s"],
		# Saguão (arco aberto para o corredor)
		["c_arch", "sg_in"], ["sg_in", "sg_c"], ["sg_c", "sg_bil"], ["sg_c", "sg_bh"], ["sg_c", "sg_cont"],
		["sg_c", "sg_esp"], ["sg_c", "sg_ext"], ["sg_c", "sg_kiosk"],
		["bil_c", "sg_bil", "porta_bilheteria_sag"],
		# Sala de controle
		["c_ctrl", "ct_in", "porta_controle"], ["ct_in", "ct_c"], ["ct_c", "ct_esp"],
		["ct_c", "sg_cont", "porta_controle_sag"], ["ct_c", "tn_ct", "porta_tunel_controle"],
		["ct_esp", "es_cont", "porta_controle_espera"],
		# Sala de espera
		["es_cont", "es_c"], ["es_c", "es_in"], ["sg_esp", "es_in", "porta_espera"],
		["es_c", "tn_esp", "porta_tunel_espera"],
		# Túnel
		["c_tun", "tn_in", "porta_tunel"], ["tn_in", "tn_ct"], ["tn_in", "tn_c"], ["tn_ct", "tn_c"],
		["tn_c", "tn_esp"], ["tn_c", "tn_ext"],
	]
	var edges: Array = []
	for e in edge_raw:
		var door_id := ""
		if e.size() > 2:
			door_id = e[2]
		edges.append({"a": e[0], "b": e[1], "door": door_id})

	# Vigia: controle -> corredor -> plataforma -> pátio de cargas -> corredor ->
	# bilheteria -> corredor -> saguão -> sala de espera -> túnel -> banheiros ->
	# saguão -> corredor -> controle.
	var patrol_route: Array = []
	var ct_loop := ["ct_c", "ct_in", "ct_c", "ct_esp", "ct_c"]
	var pl_loop := [
		"pl_in", "pl_mid", "pl_e", "pl_ext", "pl_e", "pl_in2", "pl_e", "pl_mid",
		"pl_c", "pl_arch", "pl_c", "pl_mid", "pl_in",
	]
	var pa_loop := ["pa_arch", "pa_c", "pa_ext", "pa_c", "pa_in"]
	var bil_loop := ["bil_in", "bil_c", "bil_in"]
	var sg_loop := [
		"sg_in", "sg_kiosk", "sg_c", "sg_bil", "sg_c", "sg_bh", "sg_c", "sg_ext",
		"sg_c", "sg_cont", "sg_c", "sg_esp", "sg_c", "sg_in",
	]
	var es_loop := ["es_in", "es_c", "es_cont", "es_c", "es_in"]
	var tn_loop := ["tn_in", "tn_ct", "tn_c", "tn_esp", "tn_c", "tn_ext", "tn_c", "tn_in"]
	var bh_loop := ["bh_in", "bh_s", "bh_in"]
	for _i in 3:
		patrol_route.append_array(ct_loop)
	patrol_route.append_array(["c_ctrl"])
	patrol_route.append_array(pl_loop)
	patrol_route.append_array(["c_plat_l"])
	patrol_route.append_array(pa_loop)
	patrol_route.append_array(["c_patio"])
	patrol_route.append_array(bil_loop)
	patrol_route.append_array(["c_arch"])
	patrol_route.append_array(sg_loop)
	patrol_route.append_array(es_loop)
	patrol_route.append_array(tn_loop)
	patrol_route.append_array(bh_loop)
	patrol_route.append_array(["sg_bh", "sg_c", "sg_in", "c_arch", "c_ctrl"])
	patrol_route.append_array(["ct_in"])
	var patrol_routes: Array = [patrol_route]

	return {
		"id": "estacao",
		"name": "Estação Linha Morta",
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
		"breaker": {"name": "Quadro de Energia", "x": 8.0, "z": -5.0, "waypoint": "c_brk"},
		"cabinet": {"name": "Armário do Vigia", "x": 15.0, "z": 1.5, "slots": 6},
		"spawns": {
			"solo": [
				Vector3(-12.0, 0, 2.0), Vector3(14.0, 0, -8.0),
				Vector3(-25.0, 0, -9.0), Vector3(17.5, 0, 7.0),
			],
			"guard": Vector3(12.0, 0, 1.0),
		},
		"guard_start_yaw": 1.5708,
		"detain": Vector3(12.0, 0, 4.0),
		"bounds": {"x0": -28.0, "x1": 28.0, "z0": -15.0, "z1": 15.0},
	}
