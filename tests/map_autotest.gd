extends SceneTree
## Autoteste dos mapas (Escola e Bairro): registro, âncoras de itens, geometria
## das portas vs vãos, conectividade da navegação, rotas de extração e patrulha.
## Uso: godot --headless --path . --script res://tests/map_autotest.gd

const Geom = preload("res://scripts/core/geom.gd")
const MapRegistry = preload("res://scripts/core/map_registry.gd")
const MapDef = preload("res://scripts/core/map_def.gd")
const NavGraph = preload("res://scripts/core/nav_graph.gd")

const ANCHOR_CLEARANCE := 0.45
const TOOL_ROUTE_MIN := 12.0
const ROUTE := {"key": 2.8, "crowbar": 2.6, "cutter": 2.6, "card": 2.6, "shovel": 3.0, "energy": 2.6}
const TOOL_ROUTE_TYPES := ["key", "crowbar", "cutter", "card", "shovel"]
const SCHOOL_ROOMS := [
	"quadra", "refeitorio", "biblioteca", "laboratorio", "corredor", "corredor_sul",
	"patio", "portaria", "banheiro_m", "banheiro_f", "vestiario", "sala1", "sala2", "coord",
]
const SCHOOL_DOORS := {
	"porta_quadra": "normal", "porta_refeitorio": "normal", "porta_biblioteca": "normal",
	"porta_laboratorio": "normal", "porta_banheiro_m": "normal", "porta_banheiro_f": "normal",
	"porta_vestiario": "normal", "porta_sala1": "normal", "porta_sala2": "normal", "porta_coord": "normal",
	"portao_portaria": "key", "portao_quadra": "crowbar",
	"janela_refeitorio": "cutter", "saida_incendio": "key",
}
const SCHOOL_HIDEOUT_ROOMS := {
	"corredor": 2, "refeitorio": 1, "quadra": 1, "coord": 1, "biblioteca": 1, "vestiario": 1, "patio": 1,
}
const ANCHOR_SURFACE_MIN := 0.35
const ANCHOR_SURFACE_MAX := 1.6
const MARKET_ROOMS := [
	"camara", "acougue", "estoque", "doca", "corredor", "banheiro_m", "banheiro_f",
	"vestiario", "salao", "escritorio", "adega", "copa", "estacionamento",
]
const MARKET_DOORS := {
	"porta_camara": "normal", "porta_acougue": "normal", "porta_estoque": "normal", "porta_doca": "normal",
	"porta_banheiro_m": "normal", "porta_banheiro_f": "normal", "porta_escritorio_corr": "normal",
	"porta_copa": "normal", "porta_vestiario": "normal", "porta_escritorio": "normal", "porta_adega": "normal",
	"porta_est_vest": "normal", "porta_est_salao": "normal", "porta_est_adega": "normal", "porta_est_copa": "normal",
	"portao_doca": "cutter", "portao_funcionarios": "crowbar",
	"saida_camara": "key", "portao_estacionamento": "key",
}
const STATION_ROOMS := [
	"patio_cargas", "plataforma", "corredor", "bilheteria", "banheiros", "saguao",
	"controle", "espera", "tunel",
]
const STATION_DOORS := {
	"porta_patio_corr": "normal", "porta_plataforma": "normal", "porta_plataforma_leste": "normal",
	"porta_bilheteria": "normal", "porta_controle": "normal", "porta_tunel": "normal",
	"porta_bilheteria_sag": "normal", "porta_banheiros": "normal", "porta_espera": "normal",
	"porta_controle_sag": "normal", "porta_controle_espera": "normal", "porta_tunel_controle": "normal",
	"porta_tunel_espera": "normal",
	"portao_plataforma": "crowbar", "cancelas": "key", "cerca_cargas": "cutter", "boca_tunel": "key",
}
const HOSPITAL_ROOMS := [
	"enfermaria", "uti", "centro_cirurgico", "corredor", "recepcao", "banheiros", "farmacia",
	"corredor_sul", "ambulatorio", "expurgo", "vestiario", "copa", "estacionamento",
]
const HOSPITAL_DOORS := {
	"porta_enfermaria": "normal", "porta_uti": "normal", "porta_centro": "normal",
	"porta_recepcao_corr": "normal", "porta_ambulatorio": "normal", "porta_vestiario": "normal",
	"porta_copa": "normal", "porta_recepcao_sul": "normal", "porta_banheiros": "normal",
	"porta_farmacia": "normal", "porta_ambulatorio_sul": "normal", "porta_expurgo_sul": "normal",
	"porta_est_vestiario": "normal", "porta_est_copa": "normal", "porta_expurgo_est": "normal",
	"porta_recepcao": "card", "portao_ambulancia": "crowbar",
	"janela_farmacia": "cutter", "porta_expurgo": "key",
}
const FAZENDA_ROOMS := [
	"celeiro", "galinheiro", "curral", "horta", "patio", "sala", "quarto", "cozinha", "silo", "pasto", "estufa",
]
const FAZENDA_DOORS := {
	"porta_celeiro": "normal", "porta_horta": "normal", "porta_curral_celeiro": "normal",
	"porta_curral_horta": "normal", "porta_galinheiro": "normal", "porta_sala": "normal",
	"porta_silo": "normal", "porta_estufa": "normal", "porta_quarto": "normal",
	"porta_cozinha_sala": "normal", "porta_cozinha_quarto": "normal", "porta_cozinha_silo": "normal",
	"porta_pasto": "normal", "porta_silo_pasto": "normal", "porta_silo_estufa": "normal",
	"porta_pasto_estufa": "normal",
	"saida_vala": "shovel", "cerca_eletrica": "energy", "porteira": "key", "tela_estufa": "cutter",
}
const MAP_START := {"escola": "c_mid", "mercado": "c_arch", "estacao": "c_arch", "hospital": "c_arch", "fazenda": "p_c", "bairro": "r_gr"}
const SCHOOL_PATROL_SEQ := [
	"coord", "corredor_sul", "sala1", "corredor_sul", "corredor", "biblioteca", "corredor",
	"refeitorio", "corredor", "laboratorio", "corredor", "banheiro_f", "corredor",
	"banheiro_m", "corredor", "vestiario", "corredor", "quadra", "corredor", "patio",
	"portaria", "patio", "corredor", "corredor_sul", "sala2", "corredor_sul", "coord",
]

var passed := 0
var failed := 0
var failures: Array = []

func _initialize() -> void:
	var t0 := Time.get_ticks_msec()
	test_registry()
	for id in ["escola", "mercado", "estacao", "hospital", "fazenda", "bairro"]:
		test_map(id)
	var dt_ms := Time.get_ticks_msec() - t0
	print("")
	print("=== RESULTADO: %d passaram, %d falharam (%.1fs) ===" % [passed, failed, dt_ms / 1000.0])
	for f in failures:
		print("FALHA: " + str(f))
	quit(0 if failed == 0 else 1)

func check(cond: bool, name: String, detail: String = "") -> void:
	if cond:
		passed += 1
		print("  [OK] " + name)
	else:
		failed += 1
		var msg := name + (" — " + detail if detail != "" else "")
		failures.append(msg)
		print("  [FALHA] " + msg)

# ---------------------------------------------------------------------------

func test_registry() -> void:
	print("--- Registro de mapas ---")
	check(MapRegistry.DEFAULT_MAP == "escola", "Mapa padrão é 'escola'")
	var lst: Array = MapRegistry.list()
	check(lst.size() == 6, "Registro lista 6 mapas", str(lst.size()))
	check(str(lst[0].get("id", "")) == "escola" and str(lst[1].get("id", "")) == "mercado" and str(lst[2].get("id", "")) == "estacao" and str(lst[3].get("id", "")) == "hospital" and str(lst[4].get("id", "")) == "fazenda" and str(lst[5].get("id", "")) == "bairro", "Ordem: escola, mercado, estacao, hospital, fazenda, bairro")
	check(str(lst[0].get("name", "")) == "Escola Municipal" and str(lst[1].get("name", "")) == "Mercado Municipal" and str(lst[2].get("name", "")) == "Estação Linha Morta" and str(lst[3].get("name", "")) == "Hospital São Camilo" and str(lst[4].get("name", "")) == "Fazenda Santa Helena" and str(lst[5].get("name", "")) == "Bairro Abandonado", "Nomes dos mapas")
	check(str(lst[0].get("blurb", "")) != "" and str(lst[1].get("blurb", "")) != "" and str(lst[2].get("blurb", "")) != "" and str(lst[3].get("blurb", "")) != "" and str(lst[4].get("blurb", "")) != "" and str(lst[5].get("blurb", "")) != "", "Blurbs preenchidos")
	var d0: Dictionary = MapRegistry.get_map("")
	check(str(d0.get("id", "")) == "escola", "get_map('') devolve o mapa padrão (escola)")
	check(str(MapRegistry.get_map("nao_existe").get("id", "")) == "escola", "get_map desconhecido devolve o padrão")
	check(str(MapRegistry.get_map("bairro").get("id", "")) == "bairro", "get_map('bairro') devolve bairro")
	check(str(MapRegistry.get_map("mercado").get("id", "")) == "mercado", "get_map('mercado') devolve mercado")
	check(str(MapRegistry.get_map("estacao").get("id", "")) == "estacao", "get_map('estacao') devolve estacao")
	check(str(MapRegistry.get_map("hospital").get("id", "")) == "hospital", "get_map('hospital') devolve hospital")
	check(str(MapRegistry.get_map("fazenda").get("id", "")) == "fazenda", "get_map('fazenda') devolve fazenda")
	check(MapRegistry.name_of("escola") == "Escola Municipal" and MapRegistry.name_of("mercado") == "Mercado Municipal" and MapRegistry.name_of("estacao") == "Estação Linha Morta" and MapRegistry.name_of("hospital") == "Hospital São Camilo" and MapRegistry.name_of("fazenda") == "Fazenda Santa Helena" and MapRegistry.name_of("bairro") == "Bairro Abandonado" and MapRegistry.name_of("") == "Escola Municipal", "name_of por id")
	check(str(MapDef.build().get("id", "")) == "escola" and str(MapDef.build("mercado").get("id", "")) == "mercado" and str(MapDef.build("estacao").get("id", "")) == "estacao" and str(MapDef.build("hospital").get("id", "")) == "hospital" and str(MapDef.build("fazenda").get("id", "")) == "fazenda" and str(MapDef.build("bairro").get("id", "")) == "bairro", "MapDef.build(id) delega ao registro")

func test_map(map_id: String) -> void:
	print("--- Mapa: %s ---" % map_id)
	var m: Dictionary = MapRegistry.get_map(map_id)
	var boxes: Array = m["boxes"]
	var doors: Array = m["doors"]
	var areas: Dictionary = {}
	for a in m["areas"]:
		areas[str(a["id"])] = a
	var bounds: Dictionary = m["bounds"]

	# --- Cômodos / portas esperados no mapa da escola ---
	if map_id == "escola":
		var missing_rooms: Array = []
		for rid in SCHOOL_ROOMS:
			if not areas.has(rid):
				missing_rooms.append(rid)
		check(missing_rooms.is_empty(), "Escola: cômodos esperados presentes", str(missing_rooms))
		var missing_doors: Array = []
		for did in SCHOOL_DOORS.keys():
			var found: Dictionary = {}
			for d in doors:
				if str(d["id"]) == did:
					found = d
			if found.is_empty() or str(found["type"]) != str(SCHOOL_DOORS[did]):
				missing_doors.append(did)
		check(missing_doors.is_empty(), "Escola: portas e rotas esperadas presentes", str(missing_doors))
		check(is_equal_approx(float(bounds["x1"]) - float(bounds["x0"]), 46.0) and is_equal_approx(float(bounds["z1"]) - float(bounds["z0"]), 30.0), "Escola: planta 46 x 30 m")
		check(m["hideouts"].size() >= 6, "Escola: pelo menos 6 esconderijos", str(m["hideouts"].size()))
		# Os esconderijos geram caixas "hideout" de 1,1 m em map_escola.
		var hideout_boxes := {}
		for b in boxes:
			if str(b.get("kind", "")) == "hideout":
				hideout_boxes[str(b.get("id", ""))] = b
		var hideout_problems: Array = []
		for h in m["hideouts"]:
			var hb: Dictionary = hideout_boxes.get(str(h["id"]), {})
			if hb.is_empty():
				hideout_problems.append("%s sem caixa hideout" % str(h["id"]))
				continue
			var sw: float = float(hb["x1"]) - float(hb["x0"])
			var sd: float = float(hb["z1"]) - float(hb["z0"])
			if absf(sw - 1.1) > 0.01 or absf(sd - 1.1) > 0.01:
				hideout_problems.append("%s com caixa %.2f x %.2f" % [str(h["id"]), sw, sd])
		var by_area := {}
		for h in m["hideouts"]:
			var hr := _room_of(Vector3(h["x"], 0.0, h["z"]), areas)
			by_area[hr] = int(by_area.get(hr, 0)) + 1
		check(hideout_problems.is_empty(), "Escola: cada esconderijo tem caixa hideout de 1,1 x 1,1 m", str(hideout_problems))
		var dist_ok := true
		for rid in SCHOOL_HIDEOUT_ROOMS.keys():
			if int(by_area.get(rid, 0)) != int(SCHOOL_HIDEOUT_ROOMS[rid]):
				dist_ok = false
		check(dist_ok, "Escola: esconderijos distribuídos pelos cômodos", str(by_area))
		# Quadro de energia (breaker) no corredor com waypoint de navegação ao lado.
		var brk: Dictionary = m.get("breaker", {})
		var brk_ok := not brk.is_empty() and str(brk.get("name", "")) != "" and brk.has("x") and brk.has("z") and wps_has(m, str(brk.get("waypoint", "")))
		var brk_room := ""
		var brk_wall_d := INF
		if brk_ok:
			var bpos := Vector3(float(brk["x"]), 0.0, float(brk["z"]))
			brk_room = _room_of(m["waypoints"][str(brk["waypoint"])], areas)
			var cor: Dictionary = areas.get("corredor", {})
			if not cor.is_empty():
				# O quadro fica na parede do corredor: o ponto (x,z) toca o retângulo do corredor.
				brk_wall_d = Vector2(maxf(maxf(float(cor["x0"]) - bpos.x, 0.0), bpos.x - float(cor["x1"])), maxf(maxf(float(cor["z0"]) - bpos.z, 0.0), bpos.z - float(cor["z1"]))).length()
		var brk_wp: Vector3 = (m["waypoints"][str(brk.get("waypoint", ""))] if brk_ok else Vector3.ZERO)
		var brk_d := Vector2(brk_wp.x - float(brk.get("x", 0.0)), brk_wp.z - float(brk.get("z", 0.0))).length() if brk_ok else INF
		check(brk_ok and brk_room == "corredor" and brk_d <= 3.5 and brk_wall_d <= 0.25, "Escola: breaker 'Quadro de Energia' na parede do corredor com waypoint ao lado", "wp_room=%s d=%.2f wall_d=%.2f wp=%s" % [brk_room, brk_d, brk_wall_d, str(brk.get("waypoint", ""))])
		# Armário do vigia (cabinet) com 6 lugares, perto do posto/detenção.
		var cab: Dictionary = m.get("cabinet", {})
		var cab_ok := not cab.is_empty() and str(cab.get("name", "")) != "" and cab.has("x") and cab.has("z") and int(cab.get("slots", 0)) == 6
		var cab_room := _room_of(Vector3(float(cab.get("x", 0.0)), 0.0, float(cab.get("z", 0.0))), areas) if cab_ok else ""
		var cab_det := Vector2(float(cab.get("x", 0.0)) - m["detain"].x, float(cab.get("z", 0.0)) - m["detain"].z).length() if cab_ok else INF
		var cab_in_box := false
		if cab_ok:
			for b in boxes:
				if float(cab["x"]) >= float(b["x0"]) and float(cab["x"]) <= float(b["x1"]) and float(cab["z"]) >= float(b["z0"]) and float(cab["z"]) <= float(b["z1"]):
					cab_in_box = true
		check(cab_ok and cab_room == "portaria" and cab_det <= 6.0 and not cab_in_box, "Escola: cabinet 'Armário do Vigia' com 6 lugares na portaria, perto da detenção", "room=%s d=%.2f" % [cab_room, cab_det])

	# --- Cômodos / portas esperados no mapa do mercado ---
	if map_id == "mercado":
		var m_missing_rooms: Array = []
		for rid in MARKET_ROOMS:
			if not areas.has(rid):
				m_missing_rooms.append(rid)
		check(m_missing_rooms.is_empty(), "Mercado: cômodos esperados presentes", str(m_missing_rooms))
		var m_missing_doors: Array = []
		for did in MARKET_DOORS.keys():
			var found_m: Dictionary = {}
			for d in doors:
				if str(d["id"]) == did:
					found_m = d
			if found_m.is_empty() or str(found_m["type"]) != str(MARKET_DOORS[did]):
				m_missing_doors.append(did)
		check(m_missing_doors.is_empty(), "Mercado: portas e rotas esperadas presentes", str(m_missing_doors))
		check(is_equal_approx(float(bounds["x1"]) - float(bounds["x0"]), 52.0) and is_equal_approx(float(bounds["z1"]) - float(bounds["z0"]), 34.0), "Mercado: planta 52 x 34 m")
		check(m["hideouts"].size() >= 8, "Mercado: pelo menos 8 esconderijos", str(m["hideouts"].size()))
		var m_hideout_boxes := {}
		for b in boxes:
			if str(b.get("kind", "")) == "hideout":
				m_hideout_boxes[str(b.get("id", ""))] = b
		var m_hideout_problems: Array = []
		for h in m["hideouts"]:
			var hb: Dictionary = m_hideout_boxes.get(str(h["id"]), {})
			if hb.is_empty():
				m_hideout_problems.append("%s sem caixa hideout" % str(h["id"]))
				continue
			var sw: float = float(hb["x1"]) - float(hb["x0"])
			var sd: float = float(hb["z1"]) - float(hb["z0"])
			if absf(sw - 1.1) > 0.01 or absf(sd - 1.1) > 0.01:
				m_hideout_problems.append("%s com caixa %.2f x %.2f" % [str(h["id"]), sw, sd])
			if _room_of(Vector3(h["x"], 0.0, h["z"]), areas) == "":
				m_hideout_problems.append("%s fora de cômodo" % str(h["id"]))
		check(m_hideout_problems.is_empty(), "Mercado: cada esconderijo tem caixa hideout de 1,1 x 1,1 m dentro de um cômodo", str(m_hideout_problems))
		var m_brk: Dictionary = m.get("breaker", {})
		var m_brk_ok := not m_brk.is_empty() and str(m_brk.get("name", "")) != "" and wps_has(m, str(m_brk.get("waypoint", "")))
		var m_brk_room := ""
		var m_brk_wall_d := INF
		var m_brk_d := INF
		if m_brk_ok:
			var bpos := Vector3(float(m_brk["x"]), 0.0, float(m_brk["z"]))
			m_brk_room = _room_of(m["waypoints"][str(m_brk["waypoint"])], areas)
			var cor_m: Dictionary = areas.get("corredor", {})
			if not cor_m.is_empty():
				m_brk_wall_d = Vector2(maxf(maxf(float(cor_m["x0"]) - bpos.x, 0.0), bpos.x - float(cor_m["x1"])), maxf(maxf(float(cor_m["z0"]) - bpos.z, 0.0), bpos.z - float(cor_m["z1"]))).length()
			var bwp: Vector3 = m["waypoints"][str(m_brk["waypoint"])]
			m_brk_d = Vector2(bwp.x - bpos.x, bwp.z - bpos.z).length()
		check(m_brk_ok and m_brk_room == "corredor" and m_brk_d <= 3.5 and m_brk_wall_d <= 0.25, "Mercado: breaker 'Quadro de Energia' na parede do corredor com waypoint ao lado", "wp_room=%s d=%.2f wall_d=%.2f" % [m_brk_room, m_brk_d, m_brk_wall_d])
		var m_cab: Dictionary = m.get("cabinet", {})
		var m_cab_ok := not m_cab.is_empty() and str(m_cab.get("name", "")) != "" and int(m_cab.get("slots", 0)) == 6
		var m_cab_room := _room_of(Vector3(float(m_cab.get("x", 0.0)), 0.0, float(m_cab.get("z", 0.0))), areas) if m_cab_ok else ""
		var m_cab_det := Vector2(float(m_cab.get("x", 0.0)) - m["detain"].x, float(m_cab.get("z", 0.0)) - m["detain"].z).length() if m_cab_ok else INF
		var m_cab_in_box := false
		if m_cab_ok:
			for b in boxes:
				if float(m_cab["x"]) >= float(b["x0"]) and float(m_cab["x"]) <= float(b["x1"]) and float(m_cab["z"]) >= float(b["z0"]) and float(m_cab["z"]) <= float(b["z1"]):
					m_cab_in_box = true
		check(m_cab_ok and m_cab_room == "escritorio" and m_cab_det <= 6.0 and not m_cab_in_box, "Mercado: cabinet 'Armário do Vigia' com 6 lugares no escritório, perto da detenção", "room=%s d=%.2f" % [m_cab_room, m_cab_det])

	# --- Cômodos / portas esperados no mapa do hospital ---
	if map_id == "hospital":
		var h_missing_rooms: Array = []
		for rid in HOSPITAL_ROOMS:
			if not areas.has(rid):
				h_missing_rooms.append(rid)
		check(h_missing_rooms.is_empty(), "Hospital: cômodos esperados presentes", str(h_missing_rooms))
		var h_missing_doors: Array = []
		for did in HOSPITAL_DOORS.keys():
			var found_h: Dictionary = {}
			for d in doors:
				if str(d["id"]) == did:
					found_h = d
			if found_h.is_empty() or str(found_h["type"]) != str(HOSPITAL_DOORS[did]):
				h_missing_doors.append(did)
		check(h_missing_doors.is_empty(), "Hospital: portas e rotas esperadas presentes", str(h_missing_doors))
		check(is_equal_approx(float(bounds["x1"]) - float(bounds["x0"]), 50.0) and is_equal_approx(float(bounds["z1"]) - float(bounds["z0"]), 32.0), "Hospital: planta 50 x 32 m")
		check(m["hideouts"].size() >= 8, "Hospital: pelo menos 8 esconderijos", str(m["hideouts"].size()))
		var h_macas := 0
		for h in m["hideouts"]:
			if str(h["name"]).begins_with("Maca"):
				h_macas += 1
		check(h_macas >= 4, "Hospital: pelo menos 4 macas como esconderijo", str(h_macas))
		var h_hideout_boxes := {}
		for b in boxes:
			if str(b.get("kind", "")) == "hideout":
				h_hideout_boxes[str(b.get("id", ""))] = b
		var h_hideout_problems: Array = []
		for h in m["hideouts"]:
			var hb: Dictionary = h_hideout_boxes.get(str(h["id"]), {})
			if hb.is_empty():
				h_hideout_problems.append("%s sem caixa hideout" % str(h["id"]))
				continue
			var sw: float = float(hb["x1"]) - float(hb["x0"])
			var sd: float = float(hb["z1"]) - float(hb["z0"])
			if absf(sw - 1.1) > 0.01 or absf(sd - 1.1) > 0.01:
				h_hideout_problems.append("%s com caixa %.2f x %.2f" % [str(h["id"]), sw, sd])
			if _room_of(Vector3(h["x"], 0.0, h["z"]), areas) == "":
				h_hideout_problems.append("%s fora de cômodo" % str(h["id"]))
		check(h_hideout_problems.is_empty(), "Hospital: cada esconderijo tem caixa hideout de 1,1 x 1,1 m dentro de um cômodo", str(h_hideout_problems))
		var h_brk: Dictionary = m.get("breaker", {})
		var h_brk_ok := not h_brk.is_empty() and str(h_brk.get("name", "")) != "" and wps_has(m, str(h_brk.get("waypoint", "")))
		var h_brk_room := ""
		var h_brk_wall_d := INF
		var h_brk_d := INF
		if h_brk_ok:
			var bpos_h := Vector3(float(h_brk["x"]), 0.0, float(h_brk["z"]))
			h_brk_room = _room_of(m["waypoints"][str(h_brk["waypoint"])], areas)
			var cor_h: Dictionary = areas.get("corredor", {})
			if not cor_h.is_empty():
				h_brk_wall_d = Vector2(maxf(maxf(float(cor_h["x0"]) - bpos_h.x, 0.0), bpos_h.x - float(cor_h["x1"])), maxf(maxf(float(cor_h["z0"]) - bpos_h.z, 0.0), bpos_h.z - float(cor_h["z1"]))).length()
			var bwp_h: Vector3 = m["waypoints"][str(h_brk["waypoint"])]
			h_brk_d = Vector2(bwp_h.x - bpos_h.x, bwp_h.z - bpos_h.z).length()
		check(h_brk_ok and h_brk_room == "corredor" and h_brk_d <= 3.5 and h_brk_wall_d <= 0.25, "Hospital: breaker 'Quadro de Energia' na parede do corredor com waypoint ao lado", "wp_room=%s d=%.2f wall_d=%.2f" % [h_brk_room, h_brk_d, h_brk_wall_d])
		var h_cab: Dictionary = m.get("cabinet", {})
		var h_cab_ok := not h_cab.is_empty() and str(h_cab.get("name", "")) != "" and int(h_cab.get("slots", 0)) == 6
		var h_cab_room := _room_of(Vector3(float(h_cab.get("x", 0.0)), 0.0, float(h_cab.get("z", 0.0))), areas) if h_cab_ok else ""
		var h_cab_det := Vector2(float(h_cab.get("x", 0.0)) - m["detain"].x, float(h_cab.get("z", 0.0)) - m["detain"].z).length() if h_cab_ok else INF
		var h_cab_in_box := false
		if h_cab_ok:
			for b in boxes:
				if float(h_cab["x"]) >= float(b["x0"]) and float(h_cab["x"]) <= float(b["x1"]) and float(h_cab["z"]) >= float(b["z0"]) and float(h_cab["z"]) <= float(b["z1"]):
					h_cab_in_box = true
		check(h_cab_ok and h_cab_room == "recepcao" and h_cab_det <= 6.0 and not h_cab_in_box, "Hospital: cabinet 'Armário do Vigia' com 6 lugares na recepção, perto da detenção", "room=%s d=%.2f" % [h_cab_room, h_cab_det])

	# --- Cômodos / portas esperados no mapa da fazenda ---
	if map_id == "fazenda":
		var f_missing_rooms: Array = []
		for rid in FAZENDA_ROOMS:
			if not areas.has(rid):
				f_missing_rooms.append(rid)
		check(f_missing_rooms.is_empty(), "Fazenda: cômodos esperados presentes", str(f_missing_rooms))
		var f_missing_doors: Array = []
		for did in FAZENDA_DOORS.keys():
			var found_f: Dictionary = {}
			for d in doors:
				if str(d["id"]) == did:
					found_f = d
			if found_f.is_empty() or str(found_f["type"]) != str(FAZENDA_DOORS[did]):
				f_missing_doors.append(did)
		check(f_missing_doors.is_empty(), "Fazenda: portas e rotas esperadas presentes", str(f_missing_doors))
		check(is_equal_approx(float(bounds["x1"]) - float(bounds["x0"]), 52.0) and is_equal_approx(float(bounds["z1"]) - float(bounds["z0"]), 32.0), "Fazenda: planta 52 x 32 m")
		check(m["hideouts"].size() >= 8, "Fazenda: pelo menos 8 esconderijos", str(m["hideouts"].size()))
		var f_hideout_boxes := {}
		for b in boxes:
			if str(b.get("kind", "")) == "hideout":
				f_hideout_boxes[str(b.get("id", ""))] = b
		var f_hideout_problems: Array = []
		for h in m["hideouts"]:
			var hb: Dictionary = f_hideout_boxes.get(str(h["id"]), {})
			if hb.is_empty():
				f_hideout_problems.append("%s sem caixa hideout" % str(h["id"]))
				continue
			var sw: float = float(hb["x1"]) - float(hb["x0"])
			var sd: float = float(hb["z1"]) - float(hb["z0"])
			if absf(sw - 1.1) > 0.01 or absf(sd - 1.1) > 0.01:
				f_hideout_problems.append("%s com caixa %.2f x %.2f" % [str(h["id"]), sw, sd])
			if _room_of(Vector3(h["x"], 0.0, h["z"]), areas) == "":
				f_hideout_problems.append("%s fora de cômodo" % str(h["id"]))
		check(f_hideout_problems.is_empty(), "Fazenda: cada esconderijo tem caixa hideout de 1,1 x 1,1 m dentro de um cômodo", str(f_hideout_problems))
		var f_brk: Dictionary = m.get("breaker", {})
		var f_brk_ok := not f_brk.is_empty() and str(f_brk.get("name", "")) != "" and wps_has(m, str(f_brk.get("waypoint", "")))
		var f_brk_room := ""
		var f_brk_wall_d := INF
		var f_brk_d := INF
		if f_brk_ok:
			var bpos_f := Vector3(float(f_brk["x"]), 0.0, float(f_brk["z"]))
			f_brk_room = _room_of(m["waypoints"][str(f_brk["waypoint"])], areas)
			var pat_f: Dictionary = areas.get("patio", {})
			if not pat_f.is_empty():
				f_brk_wall_d = Vector2(maxf(maxf(float(pat_f["x0"]) - bpos_f.x, 0.0), bpos_f.x - float(pat_f["x1"])), maxf(maxf(float(pat_f["z0"]) - bpos_f.z, 0.0), bpos_f.z - float(pat_f["z1"]))).length()
			var bwp_f: Vector3 = m["waypoints"][str(f_brk["waypoint"])]
			f_brk_d = Vector2(bwp_f.x - bpos_f.x, bwp_f.z - bpos_f.z).length()
		check(f_brk_ok and f_brk_room == "patio" and f_brk_d <= 3.5 and f_brk_wall_d <= 0.25, "Fazenda: breaker 'Quadro de Energia' na parede do pátio com waypoint ao lado", "wp_room=%s d=%.2f wall_d=%.2f" % [f_brk_room, f_brk_d, f_brk_wall_d])
		var f_cab: Dictionary = m.get("cabinet", {})
		var f_cab_ok := not f_cab.is_empty() and str(f_cab.get("name", "")) != "" and int(f_cab.get("slots", 0)) == 6
		var f_cab_room := _room_of(Vector3(float(f_cab.get("x", 0.0)), 0.0, float(f_cab.get("z", 0.0))), areas) if f_cab_ok else ""
		var f_cab_det := Vector2(float(f_cab.get("x", 0.0)) - m["detain"].x, float(f_cab.get("z", 0.0)) - m["detain"].z).length() if f_cab_ok else INF
		var f_cab_in_box := false
		if f_cab_ok:
			for b in boxes:
				if float(f_cab["x"]) >= float(b["x0"]) and float(f_cab["x"]) <= float(b["x1"]) and float(f_cab["z"]) >= float(b["z0"]) and float(f_cab["z"]) <= float(b["z1"]):
					f_cab_in_box = true
		check(f_cab_ok and f_cab_room == "sala" and f_cab_det <= 6.0 and not f_cab_in_box, "Fazenda: cabinet 'Armário do Vigia' com 6 lugares na sala, perto da detenção", "room=%s d=%.2f" % [f_cab_room, f_cab_det])
		# Cão de guarda no pátio e galinhas no galinheiro.
		var f_dog: Dictionary = m.get("dog", {})
		var f_dog_ok := f_dog.has("x") and f_dog.has("z") and float(f_dog.get("radius", 0.0)) > 0.0
		var f_dog_room := _room_of(Vector3(float(f_dog.get("x", 0.0)), 0.0, float(f_dog.get("z", 0.0))), areas) if f_dog_ok else ""
		check(f_dog_ok and f_dog_room == "patio", "Fazenda: cão de guarda posicionado no pátio", "room=%s" % f_dog_room)
		var f_ck: Array = m.get("chickens", [])
		var f_ck_bad: Array = []
		for ck in f_ck:
			var cpos := Vector3(float(ck.get("x", 0.0)) if ck is Dictionary else ck.x, 0.0, float(ck.get("z", 0.0)) if ck is Dictionary else ck.z)
			if _room_of(cpos, areas) != "galinheiro":
				f_ck_bad.append(str(cpos))
			for b in boxes:
				if cpos.x >= float(b["x0"]) - 0.3 and cpos.x <= float(b["x1"]) + 0.3 and cpos.z >= float(b["z0"]) - 0.3 and cpos.z <= float(b["z1"]) + 0.3:
					f_ck_bad.append("%s dentro/perto de caixa %s" % [str(cpos), str(b.get("kind", "?"))])
		check(f_ck.size() >= 3 and f_ck_bad.is_empty(), "Fazenda: pelo menos 3 galinhas livres no galinheiro", str(f_ck_bad))

	# --- Cômodos / portas esperados no mapa da estação ---
	if map_id == "estacao":
		var e_missing_rooms: Array = []
		for rid in STATION_ROOMS:
			if not areas.has(rid):
				e_missing_rooms.append(rid)
		check(e_missing_rooms.is_empty(), "Estação: cômodos esperados presentes", str(e_missing_rooms))
		var e_missing_doors: Array = []
		for did in STATION_DOORS.keys():
			var found_e: Dictionary = {}
			for d in doors:
				if str(d["id"]) == did:
					found_e = d
			if found_e.is_empty() or str(found_e["type"]) != str(STATION_DOORS[did]):
				e_missing_doors.append(did)
		check(e_missing_doors.is_empty(), "Estação: portas e rotas esperadas presentes", str(e_missing_doors))
		check(is_equal_approx(float(bounds["x1"]) - float(bounds["x0"]), 56.0) and is_equal_approx(float(bounds["z1"]) - float(bounds["z0"]), 30.0), "Estação: planta 56 x 30 m")
		check(m["hideouts"].size() >= 8, "Estação: pelo menos 8 esconderijos", str(m["hideouts"].size()))
		var e_hideout_boxes := {}
		for b in boxes:
			if str(b.get("kind", "")) == "hideout":
				e_hideout_boxes[str(b.get("id", ""))] = b
		var e_hideout_problems: Array = []
		for h in m["hideouts"]:
			var hb: Dictionary = e_hideout_boxes.get(str(h["id"]), {})
			if hb.is_empty():
				e_hideout_problems.append("%s sem caixa hideout" % str(h["id"]))
				continue
			var sw: float = float(hb["x1"]) - float(hb["x0"])
			var sd: float = float(hb["z1"]) - float(hb["z0"])
			if absf(sw - 1.1) > 0.01 or absf(sd - 1.1) > 0.01:
				e_hideout_problems.append("%s com caixa %.2f x %.2f" % [str(h["id"]), sw, sd])
			if _room_of(Vector3(h["x"], 0.0, h["z"]), areas) == "":
				e_hideout_problems.append("%s fora de cômodo" % str(h["id"]))
		check(e_hideout_problems.is_empty(), "Estação: cada esconderijo tem caixa hideout de 1,1 x 1,1 m dentro de um cômodo", str(e_hideout_problems))
		var e_brk: Dictionary = m.get("breaker", {})
		var e_brk_ok := not e_brk.is_empty() and str(e_brk.get("name", "")) != "" and wps_has(m, str(e_brk.get("waypoint", "")))
		var e_brk_room := ""
		var e_brk_wall_d := INF
		var e_brk_d := INF
		if e_brk_ok:
			var bpos_e := Vector3(float(e_brk["x"]), 0.0, float(e_brk["z"]))
			e_brk_room = _room_of(m["waypoints"][str(e_brk["waypoint"])], areas)
			var cor_e: Dictionary = areas.get("corredor", {})
			if not cor_e.is_empty():
				e_brk_wall_d = Vector2(maxf(maxf(float(cor_e["x0"]) - bpos_e.x, 0.0), bpos_e.x - float(cor_e["x1"])), maxf(maxf(float(cor_e["z0"]) - bpos_e.z, 0.0), bpos_e.z - float(cor_e["z1"]))).length()
			var bwp_e: Vector3 = m["waypoints"][str(e_brk["waypoint"])]
			e_brk_d = Vector2(bwp_e.x - bpos_e.x, bwp_e.z - bpos_e.z).length()
		check(e_brk_ok and e_brk_room == "corredor" and e_brk_d <= 3.5 and e_brk_wall_d <= 0.25, "Estação: breaker 'Quadro de Energia' na parede do corredor com waypoint ao lado", "wp_room=%s d=%.2f wall_d=%.2f" % [e_brk_room, e_brk_d, e_brk_wall_d])
		var e_cab: Dictionary = m.get("cabinet", {})
		var e_cab_ok := not e_cab.is_empty() and str(e_cab.get("name", "")) != "" and int(e_cab.get("slots", 0)) == 6
		var e_cab_room := _room_of(Vector3(float(e_cab.get("x", 0.0)), 0.0, float(e_cab.get("z", 0.0))), areas) if e_cab_ok else ""
		var e_cab_det := Vector2(float(e_cab.get("x", 0.0)) - m["detain"].x, float(e_cab.get("z", 0.0)) - m["detain"].z).length() if e_cab_ok else INF
		var e_cab_in_box := false
		if e_cab_ok:
			for b in boxes:
				if float(e_cab["x"]) >= float(b["x0"]) and float(e_cab["x"]) <= float(b["x1"]) and float(e_cab["z"]) >= float(b["z0"]) and float(e_cab["z"]) <= float(b["z1"]):
					e_cab_in_box = true
		check(e_cab_ok and e_cab_room == "controle" and e_cab_det <= 6.0 and not e_cab_in_box, "Estação: cabinet 'Armário do Vigia' com 6 lugares no controle, perto da detenção", "room=%s d=%.2f" % [e_cab_room, e_cab_det])

	# --- Caixas de porta: espessura e vão ---
	var door_boxes: Array = []
	for d in doors:
		door_boxes.append(MapDef.door_box(d))
	var all_boxes: Array = []
	for b in boxes:
		all_boxes.append(b)
	for db in door_boxes:
		all_boxes.append(db)

	var gap_problems: Array = []
	for d in doors:
		gap_problems.append_array(_door_gap_problems(m, d))
	check(gap_problems.is_empty(), "%s: caixa de cada porta casa com o vão da parede" % map_id, "\n    " + "\n    ".join(gap_problems))

	# --- Âncoras de itens ---
	var anchors: Dictionary = m.get("item_anchors", {})
	check(not anchors.is_empty(), "%s: mapa define item_anchors" % map_id)
	var counts: Dictionary = m["item_counts"]
	var bad_anchors: Array = []
	var total := 0
	for type in anchors.keys():
		for a in anchors[type]:
			total += 1
			var pos: Vector3 = a["pos"]
			var room := str(a.get("room", ""))
			if not areas.has(room):
				bad_anchors.append("%s %s: cômodo '%s' inexistente" % [type, str(pos), room])
			else:
				var ar: Dictionary = areas[room]
				if pos.x < float(ar["x0"]) or pos.x > float(ar["x1"]) or pos.z < float(ar["z0"]) or pos.z > float(ar["z1"]):
					bad_anchors.append("%s %s fora do cômodo %s" % [type, str(pos), room])
			if pos.x < float(bounds["x0"]) or pos.x > float(bounds["x1"]) or pos.z < float(bounds["z0"]) or pos.z > float(bounds["z1"]):
				bad_anchors.append("%s %s fora dos limites do mapa" % [type, str(pos)])
			for b in all_boxes:
				var dist := Geom.dist_to_box_xz(pos, b)
				if dist < ANCHOR_CLEARANCE:
					bad_anchors.append("%s %s a %.2f m de caixa %s (%s) — mínimo %.2f" % [type, str(pos), dist, str(b.get("kind", "?")), str(b.get("id", "")), ANCHOR_CLEARANCE])
	check(bad_anchors.is_empty(), "%s: âncoras dentro do cômodo e a >= %.2f m de paredes/portas/esconderijos" % [map_id, ANCHOR_CLEARANCE], "\n    " + "\n    ".join(bad_anchors))
	# Altura da âncora: chão (0) ou superfície real (mesa, balcão, prateleira, bancada, arquibancada).
	var bad_y: Array = []
	var on_surface := 0
	for type in anchors.keys():
		for a in anchors[type]:
			var pos_y: Vector3 = a["pos"]
			if is_zero_approx(pos_y.y):
				continue
			on_surface += 1
			if pos_y.y < ANCHOR_SURFACE_MIN or pos_y.y > ANCHOR_SURFACE_MAX:
				bad_y.append("%s %s: y=%.2f fora de [%.2f, %.2f]" % [type, str(pos_y), pos_y.y, ANCHOR_SURFACE_MIN, ANCHOR_SURFACE_MAX])
	check(bad_y.is_empty(), "%s: y das âncoras é chão (0) ou altura de superfície" % map_id, "\n    ".join(bad_y))
	if map_id == "escola" or map_id == "mercado" or map_id == "estacao" or map_id == "hospital" or map_id == "fazenda":
		check(on_surface >= 12, "%s: âncoras apoiadas em superfícies (mesas, balcões, prateleiras, bancadas)" % map_id, str(on_surface))
	print("  (%s: %d âncoras no total)" % [map_id, total])
	for type in ["key", "crowbar", "cutter", "card", "shovel", "bottle"]:
		var n_anchors: int = (anchors.get(type, []) as Array).size()
		var need: int = int(counts.get(type, 0))
		check(n_anchors >= need, "%s: âncoras de %s (%d) >= quantidade sorteada (%d)" % [map_id, type, n_anchors, need])
		if type != "bottle" and (map_id == "escola" or map_id == "mercado" or map_id == "estacao" or map_id == "hospital" or map_id == "fazenda"):
			if n_anchors > 0:
				check(n_anchors >= 8, "%s: pelo menos 8 âncoras de %s" % [map_id, type], str(n_anchors))
	# Ferramentas ficam longe (>= 12 m) e fora do cômodo de toda rota que abrem.
	var door_by_id := {}
	for d in doors:
		door_by_id[str(d["id"])] = d
	for type in ["key", "crowbar", "cutter", "card", "shovel"]:
		var route_doors: Array = []
		for z in m["extraction"]:
			var rd: Dictionary = door_by_id.get(str(z["door"]), {})
			if not rd.is_empty() and str(rd["type"]) == type:
				route_doors.append(rd)
		var far_problems: Array = []
		var min_dist := INF
		for a in anchors.get(type, []):
			var pos: Vector3 = a["pos"]
			var room := str(a.get("room", ""))
			for rd in route_doors:
				var dist := Vector2(pos.x, pos.z).distance_to(Vector2(float(rd["x"]), float(rd["z"])))
				min_dist = minf(min_dist, dist)
				if dist < TOOL_ROUTE_MIN:
					far_problems.append("%s %s a %.2f m de %s (mínimo %.2f)" % [type, str(pos), dist, str(rd["id"]), TOOL_ROUTE_MIN])
				var door_room := _door_room(rd, areas)
				if room == door_room:
					far_problems.append("%s %s no mesmo cômodo (%s) da porta %s" % [type, str(pos), room, str(rd["id"])])
		check(far_problems.is_empty(), "%s: âncoras de %s a >= %.0f m e fora do cômodo das rotas de %s" % [map_id, type, TOOL_ROUTE_MIN, type], "\n    " + "\n    ".join(far_problems))
		if min_dist < INF:
			print("  (%s: %s distância mínima até a porta da rota: %.2f m)" % [map_id, type, min_dist])
	# Regras de rota: ferramentas das rotas cabem nas quantidades sorteadas.
	var tool_need := {}
	for z in m["extraction"]:
		var t := ""
		for d in doors:
			if str(d["id"]) == str(z["door"]):
				t = str(d["type"])
		tool_need[t] = int(tool_need.get(t, 0)) + 1
	var fit_problems: Array = []
	for t in tool_need.keys():
		if not TOOL_ROUTE_TYPES.has(str(t)):
			continue
		if int(counts.get(t, 0)) < int(tool_need[t]):
			fit_problems.append("%s: rotas=%d, itens=%d" % [t, int(tool_need[t]), int(counts.get(t, 0))])
		if (anchors.get(t, []) as Array).size() < int(counts.get(t, 0)):
			fit_problems.append("%s: âncoras=%d < itens=%d" % [t, (anchors.get(t, []) as Array).size(), int(counts.get(t, 0))])
	check(fit_problems.is_empty(), "%s: quantidades de itens atendem às rotas" % map_id, str(fit_problems))

	# --- Waypoints, arestas e conectividade ---
	var wps: Dictionary = m["waypoints"]
	var bad_edges: Array = []
	for e in m["edges"]:
		if not wps.has(e["a"]) or not wps.has(e["b"]):
			bad_edges.append("aresta com nó inexistente: %s-%s" % [e["a"], e["b"]])
			continue
		var a: Vector3 = wps[e["a"]]
		var b: Vector3 = wps[e["b"]]
		for box in boxes:
			if Geom.segment_hits_rect_xz(a.x, a.z, b.x, b.z, float(box["x0"]) - 0.32, float(box["x1"]) + 0.32, float(box["z0"]) - 0.32, float(box["z1"]) + 0.32):
				bad_edges.append("%s-%s cruza caixa (%s) em %.1f,%.1f..%.1f,%.1f" % [e["a"], e["b"], box["kind"], a.x, a.z, b.x, b.z])
				break
	check(bad_edges.is_empty(), "%s: nenhuma aresta de navegação cruza paredes" % map_id, "\n    " + "\n    ".join(bad_edges))

	var nav = NavGraph.new()
	nav.setup(wps, m["edges"])
	var blocked_routes := {}
	for d in doors:
		if d["type"] != "normal":
			blocked_routes[d["id"]] = true
	var start_id: String = str(MAP_START.get(map_id, "r_gr"))
	var unreachable: Array = []
	for wid in wps.keys():
		if wid != start_id and nav.find_path(start_id, str(wid), blocked_routes).is_empty():
			unreachable.append(str(wid))
	check(unreachable.is_empty(), "%s: todos os waypoints alcançáveis com rotas trancadas" % map_id, str(unreachable))

	var anchor_unreachable: Array = []
	for type in anchors.keys():
		for a in anchors[type]:
			var gid: String = nav.nearest_visible_id(a["pos"], boxes, Geom)
			if nav.find_path(start_id, gid, blocked_routes).is_empty():
				anchor_unreachable.append("%s %s (nó %s)" % [type, str(a["pos"]), gid])
	check(anchor_unreachable.is_empty(), "%s: todas as âncoras são alcançáveis sem portas de rota" % map_id, "\n    " + "\n    ".join(anchor_unreachable))

	# --- Rotas de extração ---
	check(m["extraction"].size() == 4, "%s: 4 rotas de extração" % map_id, str(m["extraction"].size()))
	var zero_problems: Array = []
	var seen_route_ids := {}
	for z in m["extraction"]:
		var zid := str(z["id"])
		seen_route_ids[zid] = true
		var door_match: Dictionary = {}
		for d in doors:
			if str(d["id"]) == str(z["door"]):
				door_match = d
		if door_match.is_empty():
			zero_problems.append("rota %s aponta para porta inexistente %s" % [zid, str(z["door"])])
			continue
		if str(door_match["type"]) == "normal":
			zero_problems.append("rota %s usa porta normal %s" % [zid, str(z["door"])])
		var cx: float = (float(z["x0"]) + float(z["x1"])) * 0.5
		var cz: float = (float(z["z0"]) + float(z["z1"])) * 0.5
		var center := Vector3(cx, 0.0, cz)
		if center.x < float(bounds["x0"]) or center.x > float(bounds["x1"]) or center.z < float(bounds["z0"]) or center.z > float(bounds["z1"]):
			zero_problems.append("zona %s fora dos limites" % zid)
		for b in boxes:
			if center.x >= float(b["x0"]) and center.x <= float(b["x1"]) and center.z >= float(b["z0"]) and center.z <= float(b["z1"]):
				zero_problems.append("centro da zona %s dentro de caixa %s" % [zid, b["kind"]])
		var gid: String = nav.nearest_visible_id(center, boxes, Geom)
		if nav.find_path(start_id, gid, blocked_routes).is_empty():
			zero_problems.append("zona %s inalcançável (nó %s)" % [zid, gid])
		# Aproximação da porta acessível e dentro do alcance da ferramenta.
		var db: Dictionary = MapDef.door_box(door_match)
		var best_wp := ""
		var best_d := INF
		for wid in wps.keys():
			var dtw: float = Geom.dist_to_box_xz(wps[wid], db)
			if dtw < best_d:
				best_d = dtw
				best_wp = str(wid)
		var ttype := str(door_match["type"])
		if best_d > float(ROUTE.get(ttype, 2.6)):
			zero_problems.append("porta %s sem waypoint de aproximação no alcance (%.2f m)" % [str(door_match["id"]), best_d])
		if nav.find_path(start_id, best_wp, blocked_routes).is_empty():
			zero_problems.append("aproximação %s da porta %s inalcançável" % [best_wp, str(door_match["id"])])
	check(zero_problems.is_empty(), "%s: zonas de extração válidas, alcançáveis e com aproximação" % map_id, "\n    " + "\n    ".join(zero_problems))

	# --- Rotas de patrulha do vigia ---
	var bad_patrol: Array = []
	for route in m["patrol_routes"]:
		for wid in route:
			if not wps.has(wid):
				bad_patrol.append("waypoint inexistente %s" % str(wid))
		for i in range(1, route.size()):
			if nav.find_path(str(route[i - 1]), str(route[i]), blocked_routes).is_empty():
				bad_patrol.append("sem caminho %s -> %s" % [str(route[i - 1]), str(route[i])])
	check(bad_patrol.is_empty(), "%s: rotas de patrulha válidas" % map_id, ", ".join(bad_patrol))

	# Patrulha da escola cobre os cômodos pedidos, na ordem.
	if map_id == "escola":
		var route: Array = m["patrol_routes"][0]
		var seq: Array = []
		for wid in route:
			var rname := _room_of(wps[wid], areas)
			if seq.is_empty() or seq[seq.size() - 1] != rname:
				seq.append(rname)
		var wanted: Array = SCHOOL_PATROL_SEQ
		var ok_seq := seq.size() >= wanted.size()
		if ok_seq:
			for i in wanted.size():
				if str(seq[i]) != str(wanted[i]):
					ok_seq = false
		check(ok_seq, "Escola: patrulha cobre coordenação, sala 1, biblioteca, refeitório, laboratório, banheiros, vestiário, quadra, portaria (via pátio), sala 2 e volta", str(seq))
		var missing_patrol: Array = []
		for a in areas.keys():
			if not seq.has(str(a)):
				missing_patrol.append(str(a))
		check(missing_patrol.is_empty(), "Escola: patrulha passa por todos os cômodos", str(missing_patrol))
		# Spawn do vigia na coordenação e detenção na portaria; spawns solo válidos.
		check(_room_of(m["spawns"]["guard"], areas) == "coord", "Escola: vigia nasce na coordenação")
		check(_room_of(m["detain"], areas) == "portaria", "Escola: detenção na portaria")
		var bad_spawns: Array = []
		for sp in m["spawns"]["solo"]:
			if _room_of(sp, areas) == "":
				bad_spawns.append(str(sp))
			for b in boxes:
				if sp.x > float(b["x0"]) - 0.35 and sp.x < float(b["x1"]) + 0.35 and sp.z > float(b["z0"]) - 0.35 and sp.z < float(b["z1"]) + 0.35:
					bad_spawns.append("%s perto de caixa %s" % [str(sp), str(b.get("kind", "?"))])
		check(bad_spawns.is_empty() and m["spawns"]["solo"].size() == 4, "Escola: 4 spawns solo livres", str(bad_spawns))

	# Patrulha do mercado cobre todos os cômodos; spawn do vigia e detenção no escritório.
	if map_id == "mercado":
		var m_route: Array = m["patrol_routes"][0]
		var m_seq: Array = []
		for wid in m_route:
			var rname := _room_of(wps[wid], areas)
			if m_seq.is_empty() or m_seq[m_seq.size() - 1] != rname:
				m_seq.append(rname)
		var m_missing_patrol: Array = []
		for a in areas.keys():
			if not m_seq.has(str(a)):
				m_missing_patrol.append(str(a))
		check(m_missing_patrol.is_empty(), "Mercado: patrulha passa por todos os cômodos", str(m_missing_patrol))
		check(_room_of(m["spawns"]["guard"], areas) == "escritorio", "Mercado: vigia nasce no escritório")
		check(_room_of(m["detain"], areas) == "escritorio", "Mercado: detenção no escritório")
		var m_bad_spawns: Array = []
		for sp in m["spawns"]["solo"]:
			if _room_of(sp, areas) == "":
				m_bad_spawns.append(str(sp))
			for b in boxes:
				if sp.x > float(b["x0"]) - 0.35 and sp.x < float(b["x1"]) + 0.35 and sp.z > float(b["z0"]) - 0.35 and sp.z < float(b["z1"]) + 0.35:
					m_bad_spawns.append("%s perto de caixa %s" % [str(sp), str(b.get("kind", "?"))])
		check(m_bad_spawns.is_empty() and m["spawns"]["solo"].size() == 4, "Mercado: 4 spawns solo livres", str(m_bad_spawns))

	# Patrulha da estação cobre todos os cômodos; vigia e detenção no controle.
	if map_id == "estacao":
		var e_route: Array = m["patrol_routes"][0]
		var e_seq: Array = []
		for wid in e_route:
			var rname := _room_of(wps[wid], areas)
			if e_seq.is_empty() or e_seq[e_seq.size() - 1] != rname:
				e_seq.append(rname)
		var e_missing_patrol: Array = []
		for a in areas.keys():
			if not e_seq.has(str(a)):
				e_missing_patrol.append(str(a))
		check(e_missing_patrol.is_empty(), "Estação: patrulha passa por todos os cômodos", str(e_missing_patrol))
		check(_room_of(m["spawns"]["guard"], areas) == "controle", "Estação: vigia nasce na sala de controle")
		check(_room_of(m["detain"], areas) == "controle", "Estação: detenção na sala de controle")
		var e_bad_spawns: Array = []
		for sp in m["spawns"]["solo"]:
			if _room_of(sp, areas) == "":
				e_bad_spawns.append(str(sp))
			for b in boxes:
				if sp.x > float(b["x0"]) - 0.35 and sp.x < float(b["x1"]) + 0.35 and sp.z > float(b["z0"]) - 0.35 and sp.z < float(b["z1"]) + 0.35:
					e_bad_spawns.append("%s perto de caixa %s" % [str(sp), str(b.get("kind", "?"))])
		check(e_bad_spawns.is_empty() and m["spawns"]["solo"].size() == 4, "Estação: 4 spawns solo livres", str(e_bad_spawns))

	# Patrulha do hospital cobre todos os cômodos; vigia e detenção na recepção.
	if map_id == "hospital":
		var h_route: Array = m["patrol_routes"][0]
		var h_seq: Array = []
		for wid in h_route:
			var rname := _room_of(wps[wid], areas)
			if h_seq.is_empty() or h_seq[h_seq.size() - 1] != rname:
				h_seq.append(rname)
		var h_missing_patrol: Array = []
		for a in areas.keys():
			if not h_seq.has(str(a)):
				h_missing_patrol.append(str(a))
		check(h_missing_patrol.is_empty(), "Hospital: patrulha passa por todos os cômodos", str(h_missing_patrol))
		check(_room_of(m["spawns"]["guard"], areas) == "recepcao", "Hospital: vigia nasce na recepção")
		check(_room_of(m["detain"], areas) == "recepcao", "Hospital: detenção na recepção")
		var h_bad_spawns: Array = []
		for sp in m["spawns"]["solo"]:
			if _room_of(sp, areas) == "":
				h_bad_spawns.append(str(sp))
			for b in boxes:
				if sp.x > float(b["x0"]) - 0.35 and sp.x < float(b["x1"]) + 0.35 and sp.z > float(b["z0"]) - 0.35 and sp.z < float(b["z1"]) + 0.35:
					h_bad_spawns.append("%s perto de caixa %s" % [str(sp), str(b.get("kind", "?"))])
		check(h_bad_spawns.is_empty() and m["spawns"]["solo"].size() == 4, "Hospital: 4 spawns solo livres", str(h_bad_spawns))

	# Patrulha da fazenda cobre todos os cômodos; vigia e detenção na sala.
	if map_id == "fazenda":
		var f_route: Array = m["patrol_routes"][0]
		var f_seq: Array = []
		for wid in f_route:
			var rname := _room_of(wps[wid], areas)
			if f_seq.is_empty() or f_seq[f_seq.size() - 1] != rname:
				f_seq.append(rname)
		var f_missing_patrol: Array = []
		for a in areas.keys():
			if not f_seq.has(str(a)):
				f_missing_patrol.append(str(a))
		check(f_missing_patrol.is_empty(), "Fazenda: patrulha passa por todos os cômodos", str(f_missing_patrol))
		check(_room_of(m["spawns"]["guard"], areas) == "sala", "Fazenda: vigia nasce na sala")
		check(_room_of(m["detain"], areas) == "sala", "Fazenda: detenção na sala")
		var f_bad_spawns: Array = []
		for sp in m["spawns"]["solo"]:
			if _room_of(sp, areas) == "":
				f_bad_spawns.append(str(sp))
			for b in boxes:
				if sp.x > float(b["x0"]) - 0.35 and sp.x < float(b["x1"]) + 0.35 and sp.z > float(b["z0"]) - 0.35 and sp.z < float(b["z1"]) + 0.35:
					f_bad_spawns.append("%s perto de caixa %s" % [str(sp), str(b.get("kind", "?"))])
		check(f_bad_spawns.is_empty() and m["spawns"]["solo"].size() == 4, "Fazenda: 4 spawns solo livres", str(f_bad_spawns))

func wps_has(m: Dictionary, wid: String) -> bool:
	if wid == "":
		return false
	var wps: Dictionary = m.get("waypoints", {})
	return wps.has(wid)

func _room_of(pos: Vector3, areas: Dictionary) -> String:
	for a in areas.values():
		if pos.x >= float(a["x0"]) and pos.x <= float(a["x1"]) and pos.z >= float(a["z0"]) and pos.z <= float(a["z1"]):
			return str(a["id"])
	return ""

## Cômodo da porta: o que a contém ou, se ela está na face externa do muro, o mais próximo.
func _door_room(door: Dictionary, areas: Dictionary) -> String:
	var best := ""
	var best_d := INF
	for a in areas.values():
		var cx := clampf(float(door["x"]), float(a["x0"]), float(a["x1"]))
		var cz := clampf(float(door["z"]), float(a["z0"]), float(a["z1"]))
		var d := Vector2(cx - float(door["x"]), cz - float(door["z"])).length()
		if d < best_d:
			best_d = d
			best = str(a["id"])
	return best

# ---------------------------------------------------------------------------
# Geometria: caixa da porta x vão real na parede
# ---------------------------------------------------------------------------

func _door_gap_problems(m: Dictionary, door: Dictionary) -> Array:
	var out: Array = []
	var b: Dictionary = MapDef.door_box(door)
	var did := str(door["id"])
	var axis := str(door["axis"])
	var x: float = door["x"]
	var z: float = door["z"]
	var w: float = door["w"]
	var half := w * 0.5
	# 1) Nenhuma caixa de parede ou esconderijo pode invadir o vão da porta.
	for box in m["boxes"]:
		if str(box["kind"]) != "wall" and str(box["kind"]) != "hideout":
			continue
		var ox: float = minf(float(box["x1"]), float(b["x1"])) - maxf(float(box["x0"]), float(b["x0"]))
		var oz: float = minf(float(box["z1"]), float(b["z1"])) - maxf(float(box["z0"]), float(b["z0"]))
		if ox > 0.001 and oz > 0.001:
			out.append("%s: %s (%s) invade o vão em %.2f x %.2f m" % [did, str(box["kind"]), str(box.get("id", "")), ox, oz])
	# 2) Ombreiras: logo fora do vão (0,15 m) tem parede, e a espessura dela é a da porta.
	var jambs: Array = []
	if axis == "x":
		jambs = [Vector3(x - half - 0.15, 0.0, z), Vector3(x + half + 0.15, 0.0, z)]
	else:
		jambs = [Vector3(x, 0.0, z - half - 0.15), Vector3(x, 0.0, z + half + 0.15)]
	for jp in jambs:
		var wall_box: Dictionary = {}
		for box in m["boxes"]:
			if str(box["kind"]) != "wall":
				continue
			if jp.x >= float(box["x0"]) and jp.x <= float(box["x1"]) and jp.z >= float(box["z0"]) and jp.z <= float(box["z1"]):
				wall_box = box
				break
		if wall_box.is_empty():
			out.append("%s: sem parede na ombreira %s (vão maior que a porta?)" % [did, str(jp)])
			continue
		if axis == "x":
			if absf(float(wall_box["z0"]) - float(b["z0"])) > 0.02 or absf(float(wall_box["z1"]) - float(b["z1"])) > 0.02:
				out.append("%s: espessura da porta (%.2f) difere da parede (%.2f)" % [did, float(b["z1"]) - float(b["z0"]), float(wall_box["z1"]) - float(wall_box["z0"])])
		else:
			if absf(float(wall_box["x0"]) - float(b["x0"])) > 0.02 or absf(float(wall_box["x1"]) - float(b["x1"])) > 0.02:
				out.append("%s: espessura da porta (%.2f) difere da parede (%.2f)" % [did, float(b["x1"]) - float(b["x0"]), float(wall_box["x1"]) - float(wall_box["x0"])])
	# 3) Largura do vão: logo dentro do vão (0,15 m da borda) NÃO pode haver parede.
	var inside_edges: Array = []
	if axis == "x":
		inside_edges = [Vector3(x - half + 0.15, 0.0, z), Vector3(x + half - 0.15, 0.0, z)]
	else:
		inside_edges = [Vector3(x, 0.0, z - half + 0.15), Vector3(x, 0.0, z + half - 0.15)]
	for ip in inside_edges:
		for box in m["boxes"]:
			if str(box["kind"]) != "wall":
				continue
			if ip.x >= float(box["x0"]) and ip.x <= float(box["x1"]) and ip.z >= float(box["z0"]) and ip.z <= float(box["z1"]):
				out.append("%s: parede sobra dentro do vão em %s (vão menor que a porta?)" % [did, str(ip)])
				break
	return out
