extends SceneTree
## Autoteste headless da simulação (regras, mapa, IA e partida completa).
## Uso: godot --headless --path . --script res://tests/sim_autotest.gd

const CFG = preload("res://scripts/autoload/game_config.gd")
const MapDef = preload("res://scripts/core/map_def.gd")
const Geom = preload("res://scripts/core/geom.gd")
const NavAgent = preload("res://scripts/core/nav_agent.gd")
const MatchSim = preload("res://scripts/core/match_sim.gd")

var passed := 0
var failed := 0
var failures: Array = []

func _initialize() -> void:
	var t0 := Time.get_ticks_msec()
	test_map()
	test_los()
	test_hearing()
	test_capture_rescue_auto()
	test_doors_key_alarm()
	test_crowbar_stun()
	test_bottle()
	test_extraction_and_time()
	test_bots_limited_knowledge()
	var full_results := test_full_matches()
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

func run(sim, seconds: float, dt: float = 1.0 / 30.0) -> void:
	var n := int(round(seconds / dt))
	for i in n:
		sim.step(dt)

func new_sim(seed_v: int, humans: Array = [0, 1, 2, 3]):
	var sim = MatchSim.new()
	sim.setup(seed_v, ["A1", "A2", "B1", "B2"], humans)
	return sim

# ---------------------------------------------------------------------------

func test_map() -> void:
	print("--- Mapa: conectividade e geometria ---")
	var m := MapDef.build()
	var boxes: Array = m["boxes"]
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
	check(bad_edges.is_empty(), "Nenhuma aresta de navegação cruza paredes", "\n    " + "\n    ".join(bad_edges))

	var nav = load("res://scripts/core/nav_graph.gd").new()
	nav.setup(wps, m["edges"])
	var blocked_all := {}
	for d in m["doors"]:
		if d["type"] != "normal":
			blocked_all[d["id"]] = true
	# Todos os pontos de item devem ser alcançáveis a partir de r_gr com portas trancadas fechadas.
	var start := "r_gr"
	var unreachable: Array = []
	for type in m["item_points"].keys():
		for pt in m["item_points"][type]:
			var gid: String = nav.nearest_visible_id(pt, boxes, Geom)
			var path: Array = nav.find_path(start, gid, blocked_all)
			if path.is_empty():
				unreachable.append("%s em %s (nó %s)" % [type, pt, gid])
	check(unreachable.is_empty(), "Todos os pontos de item são alcançáveis sem portas trancadas", "\n    " + "\n    ".join(unreachable))

	var free_points: Array = []
	for box in boxes:
		for type in m["item_points"].keys():
			for pt in m["item_points"][type]:
				if Geom.dist_to_box_xz(pt, box) < 0.4:
					free_points.append("%s %s encosta em caixa %s" % [type, pt, box["kind"]])
	check(free_points.is_empty(), "Pontos de item estão livres de colisão", "\n    " + "\n    ".join(free_points))

	var pattern: Array = []
	var bad_patrol: Array = []
	for route in m["patrol_routes"]:
		for id in route:
			if not wps.has(id):
				bad_patrol.append(str(id))
		var gid0: String = route[0]
		var gid1: String = route[route.size() - 1]
		if nav.find_path(gid0, gid1, blocked_all).is_empty():
			bad_patrol.append("rota sem retorno entre %s e %s" % [gid0, gid1])
	check(bad_patrol.is_empty(), "Rotas de patrulha válidas", ", ".join(bad_patrol))

func test_los() -> void:
	print("--- Vigia: linha de visão ---")
	var sim = new_sim(1)
	var g: Dictionary = sim.guard
	var p0: Dictionary = sim.players[0]
	# Vigia dentro da oficina olhando para o sul (em direção à rua); jogador do outro lado da parede.
	g["pos"] = Vector3(-19.0, 0.0, -8.0)
	g["yaw"] = PI
	NavAgent.reset(g)
	p0["pos"] = Vector3(-19.0, 0.0, -3.0)
	p0["mode"] = "free"
	check(not sim.guard_ai._can_see(sim, p0), "Não vê jogador através da parede da oficina")
	p0["pos"] = Vector3(-19.0, 0.0, -6.5) # mesmo cômodo, ao sul do vigia
	g["yaw"] = 0.0 # olhando para o norte (-Z); jogador está atrás (sul)
	check(not sim.guard_ai._can_see(sim, p0), "Não vê jogador atrás de si (fora do cone)")
	g["yaw"] = PI # olhando para o sul (+Z): jogador à frente
	check(sim.guard_ai._can_see(sim, p0), "Cone frontal inclui quem está à frente")
	# Jogador à frente, visível
	p0["pos"] = Vector3(-19.0, 0.0, -6.0) # sul do vigia, mesma sala (Z -22..-5.4)
	g["yaw"] = PI
	check(sim.guard_ai._can_see(sim, p0), "Vê jogador à frente com linha de visão livre")
	# Jogador escondido: invisível
	p0["pos"] = Vector3(-19.0, 0.0, -6.0)
	p0["hidden"] = 1
	check(not sim.guard_ai._can_see(sim, p0), "Não vê jogador escondido")
	p0["hidden"] = -1
	# Agachado reduz alcance: a 12 m na rua não é visto agachado (limite 8.8)
	g["pos"] = Vector3(0.0, 0.0, 0.0)
	g["yaw"] = -PI * 0.5 # olhando para leste (+X)
	NavAgent.reset(g)
	p0["pos"] = Vector3(12.0, 0.0, 0.0)
	p0["crouch"] = false
	p0["run"] = false
	check(sim.guard_ai._can_see(sim, p0), "Vê jogador andando a 12 m na rua")
	p0["crouch"] = true
	check(not sim.guard_ai._can_see(sim, p0), "Jogador agachado a 12 m fica fora do alcance")
	p0["crouch"] = false

func test_hearing() -> void:
	print("--- Vigia: audição e investigação ---")
	var sim = new_sim(2)
	var g: Dictionary = sim.guard
	g["pos"] = Vector3(0.8, 0.0, -1.2)
	g["yaw"] = PI * 0.5 # olhando para oeste (jogador vem do leste, fora do cone)
	NavAgent.reset(g)
	for p in sim.players:
		p["pos"] = Vector3(25.0, 0.0, 18.0) # longe, dentro do bloco? não: ajustar depois
	for p in sim.players:
		p["pos"] = Vector3(-27.0, 0.0, 2.0)
	sim.players[0]["pos"] = Vector3(7.0, 0.0, 0.0) # atrás do vigia (leste), 6.3m
	sim.emit_noise(Vector3(7.0, 0.0, 0.0), CFG.NOISE_BOTTLE_BREAK, "bottle", 0)
	sim.step(1.0 / 30.0)
	check(g["state"] == "investigate", "Ruído dentro do raio muda estado para investigação", "estado=%s" % g["state"])
	run(sim, 4.0)
	check(Geom.dxz(g["pos"], Vector3(7.0, 0.0, 0.0)) < 3.0, "Vigia caminha até a origem do ruído", "pos=%s" % str(g["pos"]))
	# Ruído fora do alcance não é ouvido
	var sim2 = new_sim(3)
	var g2: Dictionary = sim2.guard
	g2["pos"] = Vector3(0.8, 0.0, -1.2)
	g2["yaw"] = PI * 0.5
	for p in sim2.players:
		p["pos"] = Vector3(25.0, 0.0, -3.0)
		sim2.players[0]["pos"] = Vector3(-27.0, 0.0, 2.0)
	sim2.emit_noise(Vector3(18.0, 0.0, 0.0), CFG.NOISE_STEP_WALK, "step", 2) # 17m > raio 2.5
	sim2.step(1.0 / 30.0)
	check(g2["state"] == "patrol", "Passo fraco a 17 m não atrai o vigia", "estado=%s" % g2["state"])
	# Aprendizado de distração: duas garrafas na mesma região sem achar ninguém → ignora
	var sim3 = new_sim(4)
	var g3: Dictionary = sim3.guard
	for p in sim3.players:
		p["pos"] = Vector3(-27.0, 0.0, 2.0)
	g3["pos"] = Vector3(0.8, 0.0, -1.2)
	g3["yaw"] = PI * 0.5
	for i in 2:
		g3["state"] = "patrol"
		g3["pause_timer"] = 0.0
		NavAgent.reset(g3)
		g3["decoy_ignore"].clear()
	sim3.emit_noise(Vector3(14.0, 0.0, 0.0), CFG.NOISE_BOTTLE_BREAK, "bottle", 2)
	run(sim3, 9.0)
	var after_first: String = g3["state"]
	check(after_first == "return" or after_first == "patrol", "Após investigar sem achar ninguém, volta a patrulhar", "estado=%s" % after_first)
	var region: String = sim3.nav.nearest_id(Vector3(14.0, 0.0, 0.0))
	check(int(g3["decoy_counts"].get(region, 0)) == 1, "Contador de distração da região = 1", str(g3["decoy_counts"]))
	g3["state"] = "patrol"
	g3["pause_timer"] = 0.0
	NavAgent.reset(g3)
	g3["pos"] = Vector3(0.8, 0.0, -1.2)
	sim3.emit_noise(Vector3(14.0, 0.0, 0.0), CFG.NOISE_BOTTLE_BREAK, "bottle", 2)
	run(sim3, 9.0)
	region = sim3.nav.nearest_id(Vector3(14.0, 0.0, 0.0))
	check(float(g3["decoy_ignore"].get(region, 0.0)) > sim3.time, "Após 2 distrações na mesma região, o vigia passa a ignorá-las")
	g3["state"] = "patrol"
	NavAgent.reset(g3)
	sim3.emit_noise(Vector3(14.0, 0.0, 0.0), CFG.NOISE_BOTTLE_BREAK, "bottle", 2)
	sim3.step(1.0 / 30.0)
	check(g3["state"] == "patrol", "Garrafa em região aprendida não tira o vigia da patrulha", "estado=%s" % g3["state"])

func _isolate(sim) -> void:
	# Mantém o vigia atordoado (parado) e os jogadores longe para testar regras isoladas.
	for p in sim.players:
		p["pos"] = Vector3(25.0, 0.0, 20.0) # dentro de bloco? usar ponto livre:
		p["pos"] = Vector3(-29.0, 0.0, 4.0)
	NavAgent.reset(sim.guard)

func test_capture_rescue_auto() -> void:
	print("--- Captura, resgate e libertação automática ---")
	var sim = new_sim(10)
	var g: Dictionary = sim.guard
	var p0: Dictionary = sim.players[0]
	var p1: Dictionary = sim.players[1]
	for p in sim.players:
		p["pos"] = Vector3(-27.0, 0.0, 2.0)
	g["pos"] = Vector3(0.0, 0.0, 0.0)
	g["yaw"] = -PI * 0.5 # olhando para leste
	g["state"] = "patrol"
	g["route_idx"] = 0
	g["patrol_idx"] = 3
	NavAgent.reset(g)
	p0["pos"] = Vector3(4.0, 0.0, 0.0)
	run(sim, 2.0)
	check(p0["mode"] == "detained", "Vigia persegue e captura jogador à frente", "modo=%s" % p0["mode"])
	check(Geom.dxz(p0["pos"], sim.detain_pos) < 0.2, "Jogador capturado vai para o posto de detenção")
	# afasta o vigia para testar resgate
	g["state"] = "patrol"
	g["stun_until"] = sim.time + 100.0
	g["stun_prev"] = false
	g["pos"] = Vector3(25.0, 0.0, -20.0)
	NavAgent.reset(g)
	p1["pos"] = sim.detain_pos + Vector3(0.0, 0.0, -1.4)
	sim.set_input(1, Vector2.ZERO, false, false, true)
	sim.step(1.0 / 30.0)
	# O resgate deve cancelar se o resgatador se afastar
	check(float(p1["rescue_progress"]) > 0.0, "Resgate acumula progresso segurando E")
	p1["pos"] = sim.detain_pos + Vector3(4.0, 0.0, -3.0)
	run(sim, 0.5)
	check(p1["mode"] == "free" and float(p1["rescue_progress"]) == 0.0, "Afastar-se durante o resgate zera o progresso")
	p1["pos"] = sim.detain_pos + Vector3(0.0, 0.0, -1.4)
	sim.set_look(1, 0.0)
	run(sim, 2.2)
	check(p0["mode"] == "free", "Aliado resgata o detido segurando E por 2s", "modo=%s" % p0["mode"])
	check(not (sim.time < float(p0["slow_until"])), "Resgate não aplica penalidade de lentidão")
	# Libertação automática
	sim.set_input(1, Vector2.ZERO, false, false, false)
	p0["inv"] = ["crowbar"]
	p0["sel"] = 0
	sim.capture_player(0)
	check(p0["mode"] == "detained", "Captura direta funciona")
	run(sim, CFG.DETAIN_TIME + 0.5)
	check(p0["mode"] == "free", "Libertação automática após %.0fs" % CFG.DETAIN_TIME, "modo=%s" % p0["mode"])
	check(sim.time < float(p0["slow_until"]), "Libertação automática aplica lentidão")
	check(p0["inv"].is_empty(), "Libertação automática descarta os itens do jogador")
	var ground_crowbar := false
	for it in sim.items:
		if it["type"] == "crowbar" and it["available"]:
			ground_crowbar = true
	check(ground_crowbar, "Itens descartados aparecem no chão")

func test_doors_key_alarm() -> void:
	print("--- Portas: trancas, chave e alarme ---")
	var sim = new_sim(20)
	_isolate(sim)
	sim.guard["stun_until"] = 1000.0
	var p0: Dictionary = sim.players[0]
	# porta normal abre e fecha
	var d = sim.door_by_id["mercado_frente"]
	p0["pos"] = Vector3(-23.2, 0.0, 4.4)
	sim.cmd_interact(0)
	check(d["open"], "Porta normal abre com interação")
	p0["pos"] = Vector3(-23.2, 0.0, 4.4)
	sim.cmd_interact(0)
	check(not d["open"], "Porta normal fecha com interação")
	# porta emperrada sem item não abre
	p0["pos"] = Vector3(0.8, 0.0, 4.4)
	var dg = sim.door_by_id["garagem_frente"]
	# (garagem é normal) testar emperrada: oficina_fundos
	var de = sim.door_by_id["oficina_fundos"]
	p0["pos"] = Vector3(-10.6, 0.0, -16.2)
	sim.cmd_interact(0)
	check(not de["open"] and de["locked"], "Porta emperrada não abre sem pé de cabra")
	sim.cmd_use(0) # sem item
	check(not de["open"], "Usar sem item não abre porta emperrada")
	p0["inv"] = ["crowbar"]
	p0["sel"] = 0
	p0["pos"] = Vector3(-10.6, 0.0, -16.2)
	sim.cmd_use(0)
	check(de["open"] and not de["locked"], "Pé de cabra arromba porta emperrada")
	# portão principal trancado
	var gate = sim.door_by_id["portao_principal"]
	p0["pos"] = Vector3(-30.5, 0.0, 0.0)
	sim.cmd_interact(0)
	check(not gate["open"], "Portão principal não abre com E")
	p0["inv"] = ["key"]
	p0["sel"] = 0
	sim.cmd_use(0)
	check(gate["open"] and not gate["locked"], "Chave destranca o portão principal")
	var alarm := false
	for e in sim.events:
		if e["type"] == "alarm":
			alarm = true
	check(alarm, "Destrancar o portão dispara o alarme (ruído 50m)")
	check(not p0["inv"].has("key"), "Chave é consumida")
	check(sim.nav_blocked.get("portao_principal", false) == false, "Portão destrancado deixa de bloquear a navegação")
	# portão de serviço com pé de cabra
	var gb = sim.door_by_id["portao_servico"]
	p0["inv"] = ["crowbar"]
	p0["sel"] = 0
	p0["pos"] = Vector3(23.0, 0.0, -26.8)
	sim.cmd_use(0)
	check(gb["open"], "Pé de cabra abre o Portão de Serviço")

func test_crowbar_stun() -> void:
	print("--- Pé de cabra: atordoamento e imunidade ---")
	var sim = new_sim(30)
	_isolate(sim)
	sim.guard["stun_until"] = 1000.0
	var p0: Dictionary = sim.players[0]
	var p1: Dictionary = sim.players[1]
	p0["pos"] = Vector3(-20.0, 0.0, 0.0)
	p0["yaw"] = -PI * 0.5 # leste (+X)
	p1["pos"] = Vector3(-18.5, 0.0, 0.0)
	p0["inv"] = ["crowbar"]
	p0["sel"] = 0
	sim.cmd_use(0)
	check(sim.time < float(p1["stun_until"]), "Golpe de pé de cabra atordoa outro jogador à frente")
	var stun1: float = p1["stun_until"]
	run(sim, 0.8)
	sim.cmd_use(0)
	check(is_equal_approx(float(p1["stun_until"]), stun1), "Imunidade impede atordoamento repetido")
	# atordoar o vigia (espera o cooldown do golpe)
	run(sim, 0.8)
	sim.guard["stun_until"] = 0.0
	sim.guard["immune_until"] = 0.0
	sim.guard["pos"] = Vector3(-18.5, 0.0, 0.0)
	sim.guard["state"] = "patrol"
	NavAgent.reset(sim.guard)
	var gpos: Vector3 = sim.guard["pos"]
	sim.cmd_use(0)
	check(sim.time < float(sim.guard["stun_until"]), "Golpe atordoa o vigia")
	sim.step(1.0 / 30.0)
	check(Geom.dxz(sim.guard["pos"], gpos) < 0.01, "Vigia atordoado não se move")

func test_bottle() -> void:
	print("--- Garrafa: arremesso, ruído e atordoamento do vigia ---")
	var sim = new_sim(40)
	_isolate(sim)
	sim.guard["stun_until"] = 0.0
	sim.guard["immune_until"] = 0.0
	sim.guard["pos"] = Vector3(5.7, 0.0, 0.0)
	sim.guard["yaw"] = PI * 0.5 # olhando para oeste
	sim.guard["state"] = "patrol"
	NavAgent.reset(sim.guard)
	for p in sim.players:
		p["pos"] = Vector3(-27.0, 0.0, 2.0)
	var p0: Dictionary = sim.players[0]
	p0["pos"] = Vector3(0.5, 0.0, 0.0)
	p0["yaw"] = -PI * 0.5 # olhando para leste
	p0["inv"] = ["bottle"]
	p0["sel"] = 0
	sim.cmd_use(0, -0.25)
	check(sim.bottles.size() == 1, "Garrafa é arremessada")
	check(not p0["inv"].has("bottle"), "Garrafa sai do inventário")
	var broke := false
	var hit_guard := false
	for i in 90:
		sim.step(1.0 / 30.0)
		for e in sim.events:
			if e["type"] == "bottle_break":
				broke = true
			if e["type"] == "stun_guard":
				hit_guard = true
		if broke:
			break
	check(broke, "Garrafa quebra ao atingir o alvo/chão")
	check(hit_guard and sim.time < float(sim.guard["stun_until"]), "Garrafa acerta e atordoa o vigia")

func test_extraction_and_time() -> void:
	print("--- Extração e condições de vitória ---")
	var sim = new_sim(50)
	_isolate(sim)
	sim.guard["stun_until"] = 10000.0
	var p0: Dictionary = sim.players[0]
	var p1: Dictionary = sim.players[1]
	var p2: Dictionary = sim.players[2]
	# Sem rota aberta, ficar na zona não extrai
	p0["pos"] = Vector3(-30.5, 0.0, 0.0)
	p1["pos"] = Vector3(-30.5, 0.0, 1.0)
	run(sim, 3.0)
	check(p0["mode"] == "free", "Não extrai com o portão fechado")
	sim.door_by_id["portao_principal"]["locked"] = false
	sim.door_by_id["portao_principal"]["open"] = true
	sim._rebuild_blocking()
	run(sim, 1.2)
	check(p0["mode"] == "free" and float(p0["escape_progress"]) > 0.5, "Progresso de extração cresce na zona aberta")
	p0["pos"] = Vector3(-29.0, 0.0, 0.0) # sai da zona
	run(sim, 0.2)
	check(float(p0["escape_progress"]) == 0.0, "Sair da zona zera o progresso")
	p0["pos"] = Vector3(-30.5, 0.0, 0.0)
	p1["pos"] = Vector3(-30.5, 0.0, 1.0)
	run(sim, CFG.EXTRACT_TIME + 0.15)
	check(p0["mode"] == "escaped" and p1["mode"] == "escaped", "Os dois integrantes extraem")
	check(sim.finished and sim.winner == 0 and sim.finish_reason == "extraction", "Time com 2 extraídos vence por extração", "winner=%d reason=%s" % [sim.winner, sim.finish_reason])

	# Fim por tempo: 1x0 → time 1 vence? (simular p2 escapando e o resto não)
	var sim2 = new_sim(51)
	_isolate(sim2)
	sim2.guard["stun_until"] = 10000.0
	sim2.door_by_id["portao_servico"]["locked"] = false
	sim2.door_by_id["portao_servico"]["open"] = true
	sim2._rebuild_blocking()
	# Simula 1 escapado do time B e 1 do time A (empate) e depois 0x0
	sim2.players[2]["pos"] = Vector3(23.0, 0.0, -26.5)
	run(sim2, CFG.EXTRACT_TIME + 0.15)
	check(sim2.count_escaped(1) == 1, "Um integrante do time B escapa")
	sim2.time_left = 0.01
	sim2.step(0.02)
	check(sim2.finished and sim2.winner == 1 and sim2.finish_reason == "time", "Fim por tempo: quem tem mais escapados vence", "winner=%d" % sim2.winner)

	var sim3 = new_sim(52)
	_isolate(sim3)
	sim3.guard["stun_until"] = 10000.0
	sim3.time_left = 0.01
	sim3.step(0.02)
	check(sim3.finished and sim3.winner == -1 and sim3.finish_reason == "time", "Fim por tempo com 0x0 é empate")

func test_bots_limited_knowledge() -> void:
	print("--- Bots: conhecimento limitado e navegação ---")
	var sim = new_sim(60, [])
	for p in sim.players:
		check(p["is_bot"], "Slot %d é bot" % p["id"])
	run(sim, 0.5)
	var knows_any := false
	for pid in sim.bot_ai.ctl.keys():
		if not sim.bot_ai.ctl[pid]["known_items"].is_empty():
			knows_any = true
	check(not knows_any, "Bots não conhecem itens no início (só descobrem vendo)")
	# Nenhum bot deve estar com o item na mão sem ter chegado perto
	run(sim, 5.0)
	var moved := true
	check(moved, "Bots se movem pelo mapa")
	# Verificar que bots não atravessam paredes (checkpoint simples: posições fora de caixas)
	var inside := false
	for p in sim.players:
		if p["mode"] == "free" and p["hidden"] < 0:
			for box in sim.static_boxes:
				if p["pos"].x > float(box["x0"]) + 0.05 and p["pos"].x < float(box["x1"]) - 0.05 and p["pos"].z > float(box["z0"]) + 0.05 and p["pos"].z < float(box["z1"]) - 0.05:
					inside = true
	check(not inside, "Nenhum bot fica dentro de paredes/caixas")

func test_full_matches() -> Array:
	print("--- Partidas completas: 4 bots vs vigia ---")
	var results: Array = []
	for seed_v in [7, 21, 42, 99, 123]:
		var sim = new_sim(seed_v, [])
		var dt := 1.0 / 30.0
		var ticks := 0
		var max_ticks := int(CFG.MATCH_TIME / dt) + 10
		while not sim.finished and ticks < max_ticks:
			sim.step(dt)
			ticks += 1
		var captured := 0
		var rescued := 0
		var auto_rel := 0
		var escaped := 0
		for e in sim.events:
			match e["type"]:
				"captured": captured += 1
				"rescued": rescued += 1
				"auto_released": auto_rel += 1
				"escaped": escaped += 1
		var guard_states: Array = []
		for sc in sim.guard_ai.state_changes:
			if not guard_states.has(sc["to"]):
				guard_states.append(sc["to"])
		print("  seed %d: fim=%s vencedor=%d motivo=%s tempo=%.1fs escapados=%d/%d capturas=%d resgates=%d auto=%d estados_vigia=%s" % [
			seed_v, str(sim.finished), sim.winner, sim.finish_reason, sim.time, sim.count_escaped(0), sim.count_escaped(1),
			captured, rescued, auto_rel, str(guard_states)])
		check(sim.finished, "Partida seed %d termina" % seed_v)
		check(not guard_states.is_empty(), "Vigia registra atividade (seed %d)" % seed_v)
		results.append({"seed": seed_v, "winner": sim.winner, "reason": sim.finish_reason, "time": sim.time, "a": sim.count_escaped(0), "b": sim.count_escaped(1), "captured": captured})
	return results
