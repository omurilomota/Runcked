extends SceneTree
## Autoteste de portas para os dois mapas: colisão com a porta fechada, passagem
## aberta, regras de reivindicação das rotas, bloqueio por jogador e casamento
## entre a caixa de colisão da porta e o vão real na parede.
## Uso: godot --headless --path . --script res://tests/doors_autotest.gd

const CFG = preload("res://scripts/autoload/game_config.gd")
const Geom = preload("res://scripts/core/geom.gd")
const MapRegistry = preload("res://scripts/core/map_registry.gd")
const MapDef = preload("res://scripts/core/map_def.gd")
const MatchSim = preload("res://scripts/core/match_sim.gd")

var passed := 0
var failed := 0
var failures: Array = []

func _initialize() -> void:
	var t0 := Time.get_ticks_msec()
	for map_id in ["escola", "mercado", "estacao", "hospital", "fazenda", "bairro"]:
		test_map(map_id)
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
# Simulação de travessia: anda em direção à porta e devolve a projeção final
# ao longo da normal (positivo = lado de partida, negativo = lado oposto).
# ---------------------------------------------------------------------------

func _cross(sim, door: Dictionary, inward: Vector3, pid: int, start_proj: float, dist: float) -> float:
	var center := Vector3(float(door["x"]), 0.0, float(door["z"]))
	var pos := center + inward * start_proj
	var steps := int(ceil(dist / 0.06))
	for _i in steps:
		pos = sim.move_pos(pos, -inward * 0.06, CFG.PLAYER_RADIUS, pid)
	return (pos - center).dot(inward)

func _inward_of(door: Dictionary) -> Vector3:
	# Normal da parede apontando para o interior do mapa (em direção ao centro 0,0).
	if str(door["axis"]) == "x":
		return Vector3(0.0, 0.0, 1.0 if float(door["z"]) < 0.0 else -1.0)
	return Vector3(1.0 if float(door["x"]) < 0.0 else -1.0, 0.0, 0.0)

func _has_door_box(boxes: Array, door_id: String) -> bool:
	for b in boxes:
		if str(b.get("kind", "")) == "door" and str(b.get("id", "")) == door_id:
			return true
	return false

func _blocked_for_any_player(sim, door_id: String) -> bool:
	if _has_door_box(sim.blocking, door_id):
		return true
	for pid in sim.blocking_by_pid.keys():
		if _has_door_box(sim.blocking_by_pid[pid], door_id):
			return true
	return false

func test_map(map_id: String) -> void:
	print("--- Portas: %s ---" % map_id)
	var m: Dictionary = MapRegistry.get_map(map_id)
	var sim = MatchSim.new()
	sim.setup(17, ["P0", "P1", "P2", "P3"], [0, 1, 2, 3], map_id)
	sim.guard["stun_until"] = 10000000.0
	sim.guard["immune_until"] = 10000000.0
	check(sim.map_id == map_id, "simulação carregou o mapa %s" % map_id)

	# 1) Geometria: caixa da porta x vão da parede.
	var gap_problems: Array = []
	for d in sim.doors:
		gap_problems.append_array(_door_gap_problems(m, d))
	check(gap_problems.is_empty(), "%s: caixa de colisão de cada porta casa com o vão (sem parede sobrando)" % map_id, "\n    " + "\n    ".join(gap_problems))

	# 2) Porta fechada bloqueia TODOS os jogadores.
	var closed_bad: Array = []
	for d in sim.doors:
		var thick: float = float(d.get("thick", MapDef.THICK))
		var inward: Vector3 = _inward_of(d)
		var min_stop := 0.5 * thick + CFG.PLAYER_RADIUS - 0.06
		if _has_door_box(sim.blocking, d["id"]) == false:
			closed_bad.append("%s: sem caixa na colisão global" % str(d["id"]))
		for pid in 4:
			if _has_door_box(sim.blocking_by_pid[pid], d["id"]) == false:
				closed_bad.append("%s: sem caixa para pid %d" % [str(d["id"]), pid])
			var final_proj: float = _cross(sim, d, inward, pid, 1.25, 2.6)
			if final_proj < min_stop or final_proj < 0.05:
				closed_bad.append("%s pid %d atravessou fechada (proj=%.2f)" % [str(d["id"]), pid, final_proj])
	check(closed_bad.is_empty(), "%s: porta fechada bloqueia os 4 jogadores" % map_id, "; ".join(closed_bad))

	# 3) Porta normal aberta: sem caixa bloqueante para nenhum jogador e passagem livre.
	var normal_bad: Array = []
	var normal_count := 0
	for d in sim.doors:
		if str(d["type"]) != "normal":
			continue
		normal_count += 1
		sim.force_open_door(str(d["id"]), "teste")
		if not bool(d["open"]):
			normal_bad.append("%s não abriu" % str(d["id"]))
			continue
		var thick: float = float(d.get("thick", MapDef.THICK))
		var inward: Vector3 = _inward_of(d)
		for pid in 4:
			if _has_door_box(sim.blocking_by_pid[pid], str(d["id"])):
				normal_bad.append("%s ainda bloqueia pid %d aberta" % [str(d["id"]), pid])
			var final_proj: float = _cross(sim, d, inward, pid, 1.25, 2.8)
			if final_proj > 0.5 * thick + CFG.PLAYER_RADIUS - 0.15:
				normal_bad.append("%s pid %d não atravessou aberta (proj=%.2f)" % [str(d["id"]), pid, final_proj])
		d["open"] = false
		sim._rebuild_blocking()
	check(normal_count >= 5, "%s: mapa tem portas normais para testar (%d)" % [map_id, normal_count])
	check(normal_bad.is_empty(), "%s: porta normal aberta não bloqueia ninguém e deixa passar" % map_id, "; ".join(normal_bad))

	# 4) Rotas: fechada bloqueia; ao reivindicar, só o dono passa (aberta e reivindicada).
	var route_bad: Array = []
	var route_count := 0
	var claimable_total := 0
	var energy_total := 0
	for d in sim.doors:
		if not sim.route_door_to_zone.has(str(d["id"])):
			continue
		if str(d["type"]) == "energy":
			energy_total += 1
		elif str(d["type"]) != "normal":
			claimable_total += 1
	for d in sim.doors:
		var did := str(d["id"])
		if str(d["type"]) == "normal" or str(d["type"]) == "energy" or not sim.route_door_to_zone.has(did):
			continue
		route_count += 1
		var tool := str(d["type"])
		var thick: float = float(d.get("thick", MapDef.THICK))
		var inward: Vector3 = _inward_of(d)
		var owner: Dictionary = sim.players[0]
		# posiciona o dono logo dentro da porta e entrega a ferramenta certa
		owner["pos"] = Vector3(float(d["x"]), 0.0, float(d["z"])) + inward * 1.25
		owner["inv"] = [tool]
		owner["sel"] = 0
		# O canal da trava só progride com a energia desligada (blecaute).
		sim.blackout_until = sim.time + 1000.0
		sim.set_input(0, Vector2.ZERO, false, false, true)
		for _i in int(ceil(CFG.TOOL_HOLD_CROWBAR * 30.0)) + 4:
			sim.step(1.0 / 30.0)
			if bool(d["open"]):
				break
		sim.set_input(0, Vector2.ZERO, false, false, false)
		if not (bool(d["open"]) and not bool(d["locked"]) and int(d.get("claim_pid", -1)) == 0):
			route_bad.append("%s não foi reivindicada pelo dono" % did)
			continue
		if not sim.door_is_open_for(0, did):
			route_bad.append("%s aberta mas não acessível ao dono" % did)
		if _has_door_box(sim.blocking_by_pid[0], did):
			route_bad.append("%s ainda bloqueia o dono" % did)
		var owner_proj: float = _cross(sim, d, inward, 0, 1.25, 2.8)
		if owner_proj > 0.5 * thick + CFG.PLAYER_RADIUS - 0.15:
			route_bad.append("%s dono não atravessou (proj=%.2f)" % [did, owner_proj])
		for pid in [1, 2, 3]:
			if sim.door_is_open_for(pid, did):
				route_bad.append("%s aberta para não-dono pid %d" % [did, pid])
			if not _has_door_box(sim.blocking_by_pid[pid], did):
				route_bad.append("%s sem bloqueio para não-dono pid %d" % [did, pid])
			var other_proj: float = _cross(sim, d, inward, pid, 1.25, 2.8)
			if other_proj < 0.5 * thick + CFG.PLAYER_RADIUS - 0.06:
				route_bad.append("%s não-dono pid %d atravessou (proj=%.2f)" % [did, pid, other_proj])
		# Interação de outro jogador não altera a rota alheia.
		sim.players[1]["pos"] = owner["pos"]
		sim.cmd_interact(1)
		if not bool(d["open"]) or int(d.get("claim_pid", -1)) != 0:
			route_bad.append("%s outro jogador mexeu na rota reivindicada" % did)
	check(route_count == claimable_total and route_count + energy_total == 4, "%s: 4 rotas de fuga testadas (%d com ferramenta, %d cerca elétrica)" % [map_id, route_count, energy_total], str(route_count))
	check(route_bad.is_empty(), "%s: rota reivindicada aberta só passa para o dono; outros bloqueados" % map_id, "; ".join(route_bad))

	# 4b) Cerca elétrica: bloqueada com energia, aberta para todos durante o blecaute.
	if energy_total > 0:
		var energy_bad: Array = []
		for d in sim.doors:
			if str(d["type"]) != "energy":
				continue
			var eid := str(d["id"])
			sim.blackout_until = 0.0
			sim.step(1.0 / 30.0)
			if bool(d["open"]) or not _has_door_box(sim.blocking, eid):
				energy_bad.append("%s aberta com energia ligada" % eid)
			sim.blackout_until = sim.time + 1000.0
			sim.step(1.0 / 30.0)
			if not bool(d["open"]):
				energy_bad.append("%s não abriu no blecaute" % eid)
			for pid in 4:
				if not sim.door_is_open_for(pid, eid) or _has_door_box(sim.blocking_by_pid[pid], eid):
					energy_bad.append("%s ainda bloqueia pid %d no blecaute" % [eid, pid])
		check(energy_bad.is_empty(), "%s: cerca elétrica bloqueia com energia e abre no blecaute" % map_id, "; ".join(energy_bad))

	# 5) Consistência global: nenhuma caixa de porta aberta bloqueia quem pode passar.
	var gate_bad: Array = []
	for d in sim.doors:
		for pid in [-1, 0, 1, 2, 3]:
			var can_pass: bool = (bool(d["open"]) and sim.door_is_open_for(pid, str(d["id"]))) if pid >= 0 else (bool(d["open"]) and int(d.get("claim_pid", -1)) < 0)
			var pb: Array = sim.blocking_by_pid[pid]
			var has_box: bool = _has_door_box(pb, str(d["id"]))
			if can_pass and has_box:
				gate_bad.append("%s: caixa presente para pid %d que deveria passar" % [str(d["id"]), pid])
			if not can_pass and not has_box:
				gate_bad.append("%s: caixa ausente para pid %d que deveria ser bloqueado" % [str(d["id"]), pid])
	check(gate_bad.is_empty(), "%s: colisão por jogador coerente com o estado das portas" % map_id, "; ".join(gate_bad))

	# 6) Escola grande (v0.7.0): confere o conjunto de portas e o vínculo rota -> zona de extração.
	if map_id == "escola":
		var expect_routes := {
			"portao_portaria": ["Portão da Portaria", "key"],
			"portao_quadra": ["Portão da Quadra", "crowbar"],
			"janela_refeitorio": ["Janela do Refeitório", "cutter"],
			"saida_incendio": ["Saída de Incêndio", "key"],
		}
		var expect_normal := [
			"porta_quadra", "porta_refeitorio", "porta_biblioteca", "porta_laboratorio",
			"porta_banheiro_m", "porta_banheiro_f", "porta_vestiario",
			"porta_sala1", "porta_sala2", "porta_coord",
		]
		var by_id := {}
		for d in sim.doors:
			by_id[str(d["id"])] = d
		var missing: Array = []
		for did in expect_routes.keys():
			var d: Dictionary = by_id.get(did, {})
			if d.is_empty() or str(d["type"]) != str(expect_routes[did][1]) or str(d["name"]) != str(expect_routes[did][0]):
				missing.append(did)
		for did in expect_normal:
			var d: Dictionary = by_id.get(did, {})
			if d.is_empty() or str(d["type"]) != "normal":
				missing.append(did)
		check(missing.is_empty(), "escola: 4 rotas nomeadas + 10 portas normais novas presentes", str(missing))
		var zone_bad: Array = []
		for z in sim.extraction:
			var rd: Dictionary = by_id.get(str(z["door"]), {})
			if rd.is_empty() or str(rd["type"]) == "normal":
				zone_bad.append("zona %s aponta para porta inválida" % str(z["id"]))
			elif not sim.route_door_to_zone.has(str(rd["id"])):
				zone_bad.append("porta %s fora do mapa de rotas" % str(rd["id"]))
		check(zone_bad.is_empty(), "escola: cada zona de extração usa uma rota de fuga válida", "; ".join(zone_bad))

	if map_id == "mercado":
		var m_expect_routes := {
			"portao_doca": ["Portão da Doca", "cutter"],
			"portao_funcionarios": ["Portão de Serviço", "crowbar"],
			"saida_camara": ["Saída da Câmara Fria", "key"],
			"portao_estacionamento": ["Portão do Estacionamento", "key"],
		}
		var m_expect_normal := [
			"porta_camara", "porta_acougue", "porta_estoque", "porta_doca", "porta_banheiro_m",
			"porta_banheiro_f", "porta_escritorio_corr", "porta_copa", "porta_vestiario",
			"porta_escritorio", "porta_adega", "porta_est_vest", "porta_est_salao",
			"porta_est_adega", "porta_est_copa",
		]
		var m_by_id := {}
		for d in sim.doors:
			m_by_id[str(d["id"])] = d
		var m_missing: Array = []
		for did in m_expect_routes.keys():
			var dm: Dictionary = m_by_id.get(did, {})
			if dm.is_empty() or str(dm["type"]) != str(m_expect_routes[did][1]) or str(dm["name"]) != str(m_expect_routes[did][0]):
				m_missing.append(did)
		for did in m_expect_normal:
			var dn: Dictionary = m_by_id.get(did, {})
			if dn.is_empty() or str(dn["type"]) != "normal":
				m_missing.append(did)
		check(m_missing.is_empty(), "mercado: 4 rotas nomeadas + 15 portas normais presentes", str(m_missing))
		var m_zone_bad: Array = []
		for z in sim.extraction:
			var rd2: Dictionary = m_by_id.get(str(z["door"]), {})
			if rd2.is_empty() or str(rd2["type"]) == "normal":
				m_zone_bad.append("zona %s aponta para porta inválida" % str(z["id"]))
			elif not sim.route_door_to_zone.has(str(rd2["id"])):
				m_zone_bad.append("porta %s fora do mapa de rotas" % str(rd2["id"]))
		check(m_zone_bad.is_empty(), "mercado: cada zona de extração usa uma rota de fuga válida", "; ".join(m_zone_bad))

	if map_id == "estacao":
		var e_expect_routes := {
			"portao_plataforma": ["Portão da Plataforma", "crowbar"],
			"cancelas": ["Saída das Cancelas", "key"],
			"cerca_cargas": ["Cerca do Pátio de Cargas", "cutter"],
			"boca_tunel": ["Boca do Túnel", "key"],
		}
		var e_expect_normal := [
			"porta_patio_corr", "porta_plataforma", "porta_plataforma_leste", "porta_bilheteria",
			"porta_controle", "porta_tunel", "porta_bilheteria_sag", "porta_banheiros",
			"porta_espera", "porta_controle_sag", "porta_controle_espera", "porta_tunel_controle",
			"porta_tunel_espera",
		]
		var e_by_id := {}
		for d in sim.doors:
			e_by_id[str(d["id"])] = d
		var e_missing: Array = []
		for did in e_expect_routes.keys():
			var de: Dictionary = e_by_id.get(did, {})
			if de.is_empty() or str(de["type"]) != str(e_expect_routes[did][1]) or str(de["name"]) != str(e_expect_routes[did][0]):
				e_missing.append(did)
		for did in e_expect_normal:
			var dne: Dictionary = e_by_id.get(did, {})
			if dne.is_empty() or str(dne["type"]) != "normal":
				e_missing.append(did)
		check(e_missing.is_empty(), "estacao: 4 rotas nomeadas + 13 portas normais presentes", str(e_missing))
		var e_zone_bad: Array = []
		for z in sim.extraction:
			var rde: Dictionary = e_by_id.get(str(z["door"]), {})
			if rde.is_empty() or str(rde["type"]) == "normal":
				e_zone_bad.append("zona %s aponta para porta inválida" % str(z["id"]))
			elif not sim.route_door_to_zone.has(str(rde["id"])):
				e_zone_bad.append("porta %s fora do mapa de rotas" % str(rde["id"]))
		check(e_zone_bad.is_empty(), "estacao: cada zona de extração usa uma rota de fuga válida", "; ".join(e_zone_bad))

	if map_id == "hospital":
		var h_expect_routes := {
			"porta_recepcao": ["Porta da Recepção", "card"],
			"portao_ambulancia": ["Portão da Ambulância", "crowbar"],
			"janela_farmacia": ["Janela da Farmácia", "cutter"],
			"porta_expurgo": ["Porta do Expurgo", "key"],
		}
		var h_expect_normal := [
			"porta_enfermaria", "porta_uti", "porta_centro", "porta_recepcao_corr",
			"porta_ambulatorio", "porta_vestiario", "porta_copa", "porta_recepcao_sul",
			"porta_banheiros", "porta_farmacia", "porta_ambulatorio_sul", "porta_expurgo_sul",
			"porta_est_vestiario", "porta_est_copa", "porta_expurgo_est",
		]
		var h_by_id := {}
		for d in sim.doors:
			h_by_id[str(d["id"])] = d
		var h_missing: Array = []
		for did in h_expect_routes.keys():
			var dh: Dictionary = h_by_id.get(did, {})
			if dh.is_empty() or str(dh["type"]) != str(h_expect_routes[did][1]) or str(dh["name"]) != str(h_expect_routes[did][0]):
				h_missing.append(did)
		for did in h_expect_normal:
			var dnh: Dictionary = h_by_id.get(did, {})
			if dnh.is_empty() or str(dnh["type"]) != "normal":
				h_missing.append(did)
		check(h_missing.is_empty(), "hospital: 4 rotas nomeadas + 15 portas normais presentes", str(h_missing))
		var h_zone_bad: Array = []
		for z in sim.extraction:
			var rdh: Dictionary = h_by_id.get(str(z["door"]), {})
			if rdh.is_empty() or str(rdh["type"]) == "normal":
				h_zone_bad.append("zona %s aponta para porta inválida" % str(z["id"]))
			elif not sim.route_door_to_zone.has(str(rdh["id"])):
				h_zone_bad.append("porta %s fora do mapa de rotas" % str(rdh["id"]))
		check(h_zone_bad.is_empty(), "hospital: cada zona de extração usa uma rota de fuga válida", "; ".join(h_zone_bad))

	if map_id == "fazenda":
		var f_expect_routes := {
			"saida_vala": ["Vala da Horta", "shovel"],
			"cerca_eletrica": ["Cerca Elétrica do Curral", "energy"],
			"porteira": ["Porteira do Pátio", "key"],
			"tela_estufa": ["Tela da Estufa", "cutter"],
		}
		var f_expect_normal := [
			"porta_celeiro", "porta_horta", "porta_curral_celeiro", "porta_curral_horta",
			"porta_galinheiro", "porta_sala", "porta_silo", "porta_estufa", "porta_quarto",
			"porta_cozinha_sala", "porta_cozinha_quarto", "porta_cozinha_silo", "porta_pasto",
			"porta_silo_pasto", "porta_silo_estufa", "porta_pasto_estufa",
		]
		var f_by_id := {}
		for d in sim.doors:
			f_by_id[str(d["id"])] = d
		var f_missing: Array = []
		for did in f_expect_routes.keys():
			var df: Dictionary = f_by_id.get(did, {})
			if df.is_empty() or str(df["type"]) != str(f_expect_routes[did][1]) or str(df["name"]) != str(f_expect_routes[did][0]):
				f_missing.append(did)
		for did in f_expect_normal:
			var dnf: Dictionary = f_by_id.get(did, {})
			if dnf.is_empty() or str(dnf["type"]) != "normal":
				f_missing.append(did)
		check(f_missing.is_empty(), "fazenda: 4 rotas nomeadas + 16 portas normais presentes", str(f_missing))
		var f_zone_bad: Array = []
		for z in sim.extraction:
			var rdf: Dictionary = f_by_id.get(str(z["door"]), {})
			if rdf.is_empty() or str(rdf["type"]) == "normal":
				f_zone_bad.append("zona %s aponta para porta inválida" % str(z["id"]))
			elif not sim.route_door_to_zone.has(str(rdf["id"])):
				f_zone_bad.append("porta %s fora do mapa de rotas" % str(rdf["id"]))
		check(f_zone_bad.is_empty(), "fazenda: cada zona de extração usa uma rota de fuga válida", "; ".join(f_zone_bad))

func _door_gap_problems(m: Dictionary, door: Dictionary) -> Array:
	var out: Array = []
	var b: Dictionary = MapDef.door_box(door)
	var did := str(door["id"])
	var axis := str(door["axis"])
	var x: float = door["x"]
	var z: float = door["z"]
	var w: float = door["w"]
	var half := w * 0.5
	for box in m["boxes"]:
		if str(box["kind"]) != "wall" and str(box["kind"]) != "hideout":
			continue
		var ox: float = minf(float(box["x1"]), float(b["x1"])) - maxf(float(box["x0"]), float(b["x0"]))
		var oz: float = minf(float(box["z1"]), float(b["z1"])) - maxf(float(box["z0"]), float(b["z0"]))
		if ox > 0.001 and oz > 0.001:
			out.append("%s: %s invade o vão (%.2f x %.2f m)" % [did, str(box["kind"]), ox, oz])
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
			out.append("%s: sem parede na ombreira %s" % [did, str(jp)])
			continue
		if axis == "x":
			if absf(float(wall_box["z0"]) - float(b["z0"])) > 0.02 or absf(float(wall_box["z1"]) - float(b["z1"])) > 0.02:
				out.append("%s: espessura da caixa da porta (%.2f) difere da parede (%.2f)" % [did, float(b["z1"]) - float(b["z0"]), float(wall_box["z1"]) - float(wall_box["z0"])])
		else:
			if absf(float(wall_box["x0"]) - float(b["x0"])) > 0.02 or absf(float(wall_box["x1"]) - float(b["x1"])) > 0.02:
				out.append("%s: espessura da caixa da porta (%.2f) difere da parede (%.2f)" % [did, float(b["x1"]) - float(b["x0"]), float(wall_box["x1"]) - float(wall_box["x0"])])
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
				out.append("%s: parede sobra dentro do vão em %s" % [did, str(ip)])
				break
	return out
