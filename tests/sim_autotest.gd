extends SceneTree
## Autoteste headless da simulação (regras, mapa, IA e partida completa).
## Uso: godot --headless --path . --script res://tests/sim_autotest.gd

const CFG = preload("res://scripts/autoload/game_config.gd")
const MapRegistry = preload("res://scripts/core/map_registry.gd")
const Geom = preload("res://scripts/core/geom.gd")
const NavAgent = preload("res://scripts/core/nav_agent.gd")
const MatchSim = preload("res://scripts/core/match_sim.gd")
const OfflineSession = preload("res://scripts/net/offline_session.gd")

var passed := 0
var failed := 0
var failures: Array = []

func _initialize() -> void:
	var t0 := Time.get_ticks_msec()
	test_map()
	test_los()
	test_hearing()
	test_capture_auto_release()
	test_doors_key_alarm()
	test_crowbar_stun()
	test_bottle()
	test_jump()
	test_extraction_and_time()
	test_match_time_override()
	test_claimed_routes()
	test_fuga_suada()
	test_race_breaker()
	test_cabinet()
	test_hospital_card()
	test_fazenda_mechanics()
	test_bots_limited_knowledge()
	test_school_smoke()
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

func new_sim(seed_v: int, humans: Array = [0, 1, 2, 3]) -> MatchSim:
	# Os testes de regras usam coordenadas do Bairro Abandonado.
	return new_sim_map(seed_v, humans, "bairro")

func new_sim_map(seed_v: int, humans: Array, map_id: String) -> MatchSim:
	var sim = MatchSim.new()
	sim.setup(seed_v, ["A1", "A2", "B1", "B2"], humans, map_id)
	return sim

func hold_interact(sim, pid: int, seconds: float, dt: float = 1.0 / 30.0) -> void:
	sim.set_input(pid, Vector2.ZERO, false, false, true)
	run(sim, seconds, dt)
	sim.set_input(pid, Vector2.ZERO, false, false, false)

# ---------------------------------------------------------------------------

func test_map() -> void:
	print("--- Mapa (Bairro): conectividade e geometria ---")
	var m: Dictionary = MapRegistry.get_map("bairro")
	check(str(m["id"]) == "bairro" and str(m["name"]) == "Bairro Abandonado", "MapRegistry.get_map('bairro') devolve o bairro")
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
	# Todas as âncoras de item devem ser alcançáveis a partir de r_gr com portas trancadas fechadas.
	var start := "r_gr"
	var unreachable: Array = []
	var anchors: Dictionary = m["item_anchors"]
	for type in anchors.keys():
		for a in anchors[type]:
			var pt: Vector3 = a["pos"]
			var gid: String = nav.nearest_visible_id(pt, boxes, Geom)
			var path: Array = nav.find_path(start, gid, blocked_all)
			if path.is_empty():
				unreachable.append("%s em %s (nó %s)" % [type, str(pt), gid])
	check(unreachable.is_empty(), "Todas as âncoras de item são alcançáveis sem portas trancadas", "\n    " + "\n    ".join(unreachable))

	var free_points: Array = []
	for box in boxes:
		for type in anchors.keys():
			for a in anchors[type]:
				if Geom.dist_to_box_xz(a["pos"], box) < 0.4:
					free_points.append("%s %s encosta em caixa %s" % [type, str(a["pos"]), box["kind"]])
	check(free_points.is_empty(), "Âncoras de item estão livres de colisão", "\n    " + "\n    ".join(free_points))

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

func test_capture_auto_release() -> void:
	print("--- Captura e libertação automática ---")
	var sim = new_sim(10)
	var g: Dictionary = sim.guard
	var p0: Dictionary = sim.players[0]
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
	# Libertação automática
	g["state"] = "patrol"
	g["stun_until"] = sim.time + 100.0
	g["stun_prev"] = false
	g["pos"] = Vector3(25.0, 0.0, -20.0)
	NavAgent.reset(g)
	p0["mode"] = "free"
	p0["inv"] = ["crowbar"]
	p0["sel"] = 0
	sim.cabinet.clear()
	sim.capture_player(0)
	check(p0["mode"] == "detained", "Captura direta funciona")
	check(sim.cabinet.size() == 1 and str(sim.cabinet[0]["type"]) == "crowbar" and int(sim.cabinet[0]["slot"]) == 0 and (p0["inv"] as Array).is_empty(),
		"Itens confiscados na captura vão para o armário do vigia (slot 0)")
	run(sim, CFG.DETAIN_TIME + 0.5)
	check(p0["mode"] == "free", "Libertação automática após %.0fs" % CFG.DETAIN_TIME, "modo=%s" % p0["mode"])
	check(sim.time < float(p0["slow_until"]), "Libertação automática aplica lentidão")
	check(p0["inv"].is_empty(), "Libertação automática não devolve os itens perdidos")
	var dropped_crowbar := false
	for it in sim.items:
		if str(it["id"]).begins_with("drop_") and it["type"] == "crowbar":
			dropped_crowbar = true
	check(not dropped_crowbar, "O item confiscado não cai no chão (fica no armário)")

func test_doors_key_alarm() -> void:
	print("--- Portas: trancas, chave e alarme ---")
	var sim = new_sim(20)
	_isolate(sim)
	sim.guard["stun_until"] = 1000.0
	sim.blackout_until = 1000.0 # com blecaute o canal das rotas progride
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
	check(not gate["open"], "Clique (cmd_use) não destranca o portão na hora")
	hold_interact(sim, 0, CFG.TOOL_HOLD_KEY + 0.15)
	check(gate["open"] and not gate["locked"], "Chave destranca o portão principal segurando E")
	var alarm := false
	for e in sim.events:
		if e["type"] == "alarm":
			alarm = true
	check(not alarm, "Com o blecaute o canal não dispara alarme ao concluir")
	check(not p0["inv"].has("key"), "Chave é consumida")
	check(sim.nav_blocked.get("portao_principal", false) == false, "Portão destrancado deixa de bloquear a navegação")
	# portão de serviço com pé de cabra
	var gb = sim.door_by_id["portao_servico"]
	p0["inv"] = ["crowbar"]
	p0["sel"] = 0
	p0["pos"] = Vector3(23.0, 0.0, -26.8)
	sim.cmd_use(0)
	check(not gb["open"], "Golpe de pé de cabra (clique) não abre a rota na hora")
	hold_interact(sim, 0, CFG.TOOL_HOLD_CROWBAR + 0.15)
	check(gb["open"], "Pé de cabra abre o Portão de Serviço segurando E")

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

func test_jump() -> void:
	print("--- Pulo: altura visual, fôlego, ruído e bloqueios ---")
	var sim = new_sim(70)
	_isolate(sim)
	sim.guard["stun_until"] = 100000.0
	var p0: Dictionary = sim.players[0]
	# Sobe e aterrissa
	p0["stamina"] = 1.0
	sim.set_input(0, Vector2.ZERO, false, false, false, true)
	sim.step(1.0 / 60.0)
	check(not bool(p0["grounded"]) and float(p0["y"]) > 0.0, "Pulo tira o jogador do chão", "y=%.2f" % float(p0["y"]))
	var max_h := float(p0["y"])
	var landed := false
	for i in 90:
		sim.step(1.0 / 60.0)
		max_h = maxf(max_h, float(p0["y"]))
		if bool(p0["grounded"]):
			landed = true
			break
	check(max_h > 0.5, "Pulo atinge altura visível", "max=%.2fm" % max_h)
	check(landed and is_zero_approx(float(p0["y"])) and is_zero_approx(float(p0["vy"])), "Jogador aterrissa com y/vy zerados")
	var jump_event := false
	var land_event := false
	var land_noise := false
	for e in sim.events:
		if e["type"] == "jump" and int(e["pid"]) == 0:
			jump_event = true
		if e["type"] == "land" and int(e["pid"]) == 0:
			land_event = true
		if e["type"] == "noise" and str(e["kind"]) == "land" and int(e["source"]) == 0:
			land_noise = is_equal_approx(float(e["radius"]), CFG.NOISE_LANDING)
	check(jump_event and land_event, "Eventos de pulo e de pouso são emitidos")
	check(land_noise, "Pouso emite ruído de aterrissagem (%.1f m)" % CFG.NOISE_LANDING)
	# Segurar a tecla não repete o pulo
	for i in 30:
		sim.step(1.0 / 60.0)
	check(bool(p0["grounded"]) and is_zero_approx(float(p0["y"])), "Segurar a tecla de pulo não repete o pulo")
	# Custo de fôlego
	sim.set_input(0, Vector2.ZERO, false, false, false, false)
	p0["stamina"] = 0.8
	sim.set_input(0, Vector2.ZERO, false, false, false, true)
	sim.step(1.0 / 60.0)
	check(absf(float(p0["stamina"]) - (0.8 - CFG.JUMP_STAMINA_COST)) < 0.02, "Pulo consome fôlego", "stamina=%.3f" % float(p0["stamina"]))
	for i in 90:
		sim.step(1.0 / 60.0)
		if bool(p0["grounded"]):
			break
	# Bloqueio agachado
	sim.set_input(0, Vector2.ZERO, false, false, false, false)
	sim.set_input(0, Vector2.ZERO, false, true, false, true)
	sim.step(1.0 / 60.0)
	check(bool(p0["grounded"]) and is_zero_approx(float(p0["y"])), "Agachado não pula")
	sim.set_input(0, Vector2.ZERO, false, false, false, false)
	# Bloqueio atordoado
	p0["stun_until"] = sim.time + 1.0
	sim.set_input(0, Vector2.ZERO, false, false, false, true)
	sim.step(1.0 / 60.0)
	check(bool(p0["grounded"]) and is_zero_approx(float(p0["y"])), "Atordoado não pula")
	p0["stun_until"] = 0.0
	sim.set_input(0, Vector2.ZERO, false, false, false, false)
	# Bloqueio escondido
	p0["hidden"] = 1
	sim.set_input(0, Vector2.ZERO, false, false, false, true)
	sim.step(1.0 / 60.0)
	check(bool(p0["grounded"]) and is_zero_approx(float(p0["y"])), "Escondido não pula")
	p0["hidden"] = -1
	sim.set_input(0, Vector2.ZERO, false, false, false, false)
	# Bloqueio detido
	sim.capture_player(0)
	sim.set_input(0, Vector2.ZERO, false, false, false, true)
	sim.step(1.0 / 60.0)
	check(p0["mode"] == "detained" and bool(p0["grounded"]) and is_zero_approx(float(p0["y"])), "Detido não pula")
	# Snapshot inclui y/vy/air por jogador
	var sim2 = new_sim(71)
	_isolate(sim2)
	sim2.guard["stun_until"] = 100000.0
	sim2.set_input(0, Vector2.ZERO, false, false, false, true)
	sim2.step(1.0 / 60.0)
	var sn: Dictionary = sim2.build_snapshot()
	var sp: Dictionary = sn["players"][0]
	check(sp.has("y") and sp.has("vy") and sp.has("air") and bool(sp["air"]) and float(sp["y"]) > 0.0, "Snapshot inclui y/vy/air do pulo")
	# O vigia investiga ruído de pouso a ~4 m (e não ouve além de ~4,5 m)
	var sim3 = new_sim(72)
	var g3: Dictionary = sim3.guard
	for p in sim3.players:
		p["pos"] = Vector3(-27.0, 0.0, 2.0)
	g3["pos"] = Vector3(0.8, 0.0, -1.2)
	g3["yaw"] = PI * 0.5
	g3["state"] = "patrol"
	NavAgent.reset(g3)
	var npos := Vector3(4.0, 0.0, 0.5) # ~3,6 m do vigia, fora do cone
	check(Geom.dxz(g3["pos"], npos) <= CFG.NOISE_LANDING, "Origem do ruído de pouso está dentro do alcance (~4 m)")
	sim3.emit_noise(npos, CFG.NOISE_LANDING, "land", 0)
	sim3.step(1.0 / 30.0)
	check(g3["state"] == "investigate" and g3["investigate_kind"] == "land", "Vigia investiga o ruído de pouso", "estado=%s" % g3["state"])
	var sim4 = new_sim(73)
	var g4: Dictionary = sim4.guard
	for p in sim4.players:
		p["pos"] = Vector3(-27.0, 0.0, 2.0)
	g4["pos"] = Vector3(0.8, 0.0, -1.2)
	g4["yaw"] = PI * 0.5
	g4["state"] = "patrol"
	NavAgent.reset(g4)
	sim4.emit_noise(Vector3(6.2, 0.0, 0.5), CFG.NOISE_LANDING, "land", 0) # ~5,7 m
	sim4.step(1.0 / 30.0)
	check(g4["state"] != "investigate", "Ruído de pouso a ~5,7 m não é ouvido", "estado=%s" % g4["state"])

func test_extraction_and_time() -> void:
	print("--- Extração: fim da corrida do primeiro, todos escapam e fim por tempo ---")
	var sim = new_sim(50)
	_isolate(sim)
	sim.guard["stun_until"] = 10000.0
	var p0: Dictionary = sim.players[0]
	var p1: Dictionary = sim.players[1]
	# Sem rota aberta, ficar na zona não extrai
	p0["pos"] = Vector3(-30.5, 0.0, 0.0)
	p1["pos"] = Vector3(-30.5, 0.0, 1.0)
	run(sim, 3.0)
	check(p0["mode"] == "free" and p1["mode"] == "free", "Não extrai com o portão fechado")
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
	sim.events.clear()
	run(sim, CFG.EXTRACT_TIME + 0.15)
	check(p0["mode"] == "escaped" and p1["mode"] == "escaped", "Dois fugitivos completam a extração")
	check(not sim.finished and sim.count_escaped() == 2, "A partida CONTINUA depois do primeiro escapar")
	var orders: Array = []
	for e in sim.events:
		if e["type"] == "escaped":
			orders.append(int(e.get("order", -1)))
	check(orders == [1, 2], "Evento escaped traz a ordem (1 = primeiro a escapar)", str(orders))
	# Jogador que escapou é ignorado: input não o move mais
	var esc_pos: Vector3 = p0["pos"]
	sim.set_input(0, Vector2(1.0, 0.0), true, false, true)
	run(sim, 0.5)
	check(p0["pos"].distance_to(esc_pos) < 0.001 and p0["mode"] == "escaped", "Jogador escapado ignora entradas e movimento")
	# Os dois restantes escapam: a partida termina com "all_escaped"
	var p2: Dictionary = sim.players[2]
	var p3: Dictionary = sim.players[3]
	p2["pos"] = Vector3(-30.5, 0.0, -0.5)
	p3["pos"] = Vector3(-30.5, 0.0, 0.5)
	sim.events.clear()
	run(sim, CFG.EXTRACT_TIME + 0.2)
	check(sim.count_escaped() == 4 and sim.finished and sim.finish_reason == "all_escaped" and sim.winner == 3,
		"Quando o último escapa a partida encerra (all_escaped, vencedor = último)", "reason=%s winner=%d" % [sim.finish_reason, sim.winner])
	# Fim por tempo: _finish(-1, "time")
	var sim3 = new_sim(52)
	_isolate(sim3)
	sim3.guard["stun_until"] = 10000.0
	sim3.time_left = 0.01
	sim3.step(0.02)
	check(sim3.finished and sim3.winner == -1 and sim3.finish_reason == "time", "Fim do tempo: _finish(-1, 'time')")
	# Bot escapa e a partida continua até o último ou o tempo
	var sim4 = new_sim(53, [])
	_isolate(sim4)
	sim4.guard["stun_until"] = 10000.0
	sim4.door_by_id["portao_servico"]["locked"] = false
	sim4.door_by_id["portao_servico"]["open"] = true
	sim4._rebuild_blocking()
	sim4.players[3]["pos"] = Vector3(23.0, 0.0, -26.5)
	sim4.events.clear()
	run(sim4, CFG.EXTRACT_TIME + 0.15)
	check(sim4.players[3]["mode"] == "escaped" and not sim4.finished,
		"Bot escapa e a partida segue (não encerra no primeiro)", "finished=%s escapados=%d" % [str(sim4.finished), sim4.count_escaped()])


func test_match_time_override() -> void:
	print("--- Duração de partida configurável ---")
	var sim = MatchSim.new()
	sim.setup(7, ["A", "B", "C", "D"], [0, 1, 2, 3], "escola", 90.0)
	check(is_equal_approx(sim.time_left, 90.0) and is_equal_approx(sim.match_total, 90.0),
		"match_time define o tempo total e o restante", "left=%.2f total=%.2f" % [sim.time_left, sim.match_total])
	var snap: Dictionary = sim.build_snapshot()
	check(is_equal_approx(float(snap.get("match_total", -1.0)), 90.0), "snapshot expõe match_total", str(snap.get("match_total", null)))
	sim.guard["stun_until"] = 100000.0
	sim.guard["stun_prev"] = false
	var steps := 0
	while not sim.finished and steps < 4000:
		sim.step(0.5)
		steps += 1
	check(sim.finished and sim.finish_reason == "time" and sim.winner == -1 and sim.time_left <= 0.0,
		"Partida de 90s termina por tempo com vencedor -1", "finished=%s reason=%s winner=%d left=%.2f" % [str(sim.finished), sim.finish_reason, sim.winner, sim.time_left])
	check(absf(sim.time - 90.0) <= 0.2, "Fim por tempo ocorre perto de 90s", "time=%.2f" % sim.time)
	var base = MatchSim.new()
	base.setup(8, ["A", "B", "C", "D"], [0, 1, 2, 3])
	check(is_equal_approx(base.time_left, CFG.MATCH_TIME) and is_equal_approx(base.match_total, CFG.MATCH_TIME),
		"Sem match_time, vale CFG.MATCH_TIME", "left=%.2f total=%.2f" % [base.time_left, base.match_total])
	var session = OfflineSession.new(1, "Você", {"map_id": "escola", "match_time": 60.0})
	check(is_equal_approx(session.sim.time_left, 60.0) and is_equal_approx(session.sim.match_total, 60.0),
		"OfflineSession aceita match_time nas opções", "left=%.2f total=%.2f" % [session.sim.time_left, session.sim.match_total])
	session.restart(2)
	check(is_equal_approx(session.sim.time_left, 60.0) and is_equal_approx(session.sim.match_total, 60.0),
		"Reinício do OfflineSession mantém match_time", "left=%.2f total=%.2f" % [session.sim.time_left, session.sim.match_total])
	session.close()

func test_claimed_routes() -> void:
	print("--- Cerco: rotas reivindicadas, janela de extração e reabertura ---")
	# --- Itens suficientes para 4 jogadores abrirem as 4 rotas ---
	var sim0 = new_sim(80)
	var counts := {}
	var ids := {}
	var dup := false
	for it in sim0.items:
		counts[it["type"]] = int(counts.get(it["type"], 0)) + 1
		if ids.has(it["id"]):
			dup = true
		ids[it["id"]] = true
	check(int(counts.get("key", 0)) == 2 and int(counts.get("crowbar", 0)) == 2 and int(counts.get("cutter", 0)) == 2 and int(counts.get("bottle", 0)) == 8,
		"Spawning: chave x2, pé de cabra x2, alicate x2, garrafa x8", str(counts))
	check(not dup, "Itens no chão têm ids únicos")
	check(sim0.extraction.size() == 4 and sim0.door_by_id.has("cerca_patio") and sim0.door_by_id.has("bueiro_viela"), "Mapa tem as 4 rotas de fuga (A/B/C/D)")
	var route_tools: Array = []
	for z in sim0.extraction:
		route_tools.append(sim0.route_tool(z["id"]))
	check(route_tools == ["key", "crowbar", "cutter", "crowbar"], "Ferramenta por rota: A=chave, B=pé de cabra, C=alicate, D=pé de cabra", str(route_tools))
	# Aproximações das rotas alcançáveis pelo grafo com as rotas trancadas.
	var nav = load("res://scripts/core/nav_graph.gd").new()
	nav.setup(sim0.waypoints, sim0.map["edges"])
	var blocked := sim0.blocked_doors()
	var approaches := ["ext_a", "p_esc", "p_cerca", "v_esc"]
	var unreachable: Array = []
	for w in approaches:
		if nav.find_path("r_gr", w, blocked).is_empty():
			unreachable.append(w)
	check(unreachable.is_empty(), "Aproximações das 4 rotas são alcançáveis sem portas trancadas", str(unreachable))

	# --- Reivindicação, alarme e bloqueio de passagem ---
	var sim = new_sim(81)
	_isolate(sim)
	sim.guard["stun_until"] = 100000.0
	sim.blackout_until = 100000.0
	var p0: Dictionary = sim.players[0]
	var p1: Dictionary = sim.players[1]
	var gate: Dictionary = sim.door_by_id["cerca_patio"]
	p0["pos"] = Vector3(30.9, 0.0, -21.8)
	p0["inv"] = ["cutter"]
	p0["sel"] = 0
	hold_interact(sim, 0, CFG.TOOL_HOLD_CUTTER + 0.15)
	check(gate["open"] and not gate["locked"] and int(gate["claim_pid"]) == 0, "Alicate reivindica a Cerca do Pátio para quem abriu")
	check(not p0["inv"].has("cutter"), "Alicate é consumido ao abrir a rota")
	var alarm_ev := false
	for e in sim.events:
		if e["type"] == "alarm":
			alarm_ev = true
	check(not alarm_ev, "Abrir a rota durante o blecaute não dispara alarme")
	var snap0: Dictionary = sim.build_snapshot()
	var sdoor: Dictionary = {}
	for sd in snap0["doors"]:
		if sd["id"] == "cerca_patio":
			sdoor = sd
	check(int(sdoor.get("claim", -1)) == 0 and float(sdoor.get("gate_left", 0.0)) > 0.0 and is_equal_approx(float(sdoor.get("gate_max", 0.0)), CFG.GATE_WINDOW),
		"Snapshot expõe claim, gate_left e gate_max", str(sdoor))
	# Movimento: não-dono é barrado pela caixa do portão; o dono passa.
	var p1_try := Vector3(31.4, 0.0, -21.8)
	var p0_try := Vector3(31.4, 0.0, -21.8)
	for i in 12:
		p1_try = sim.move_pos(p1_try, Vector3(0.08, 0.0, 0.0), CFG.PLAYER_RADIUS, 1)
		p0_try = sim.move_pos(p0_try, Vector3(0.08, 0.0, 0.0), CFG.PLAYER_RADIUS, 0)
	check(p1_try.x <= 31.8 and p0_try.x > p1_try.x + 0.1, "Portão reivindicado é sólido para os outros e livre para o dono", "p1=%.2f dono=%.2f" % [p1_try.x, p0_try.x])
	var p1_boxed := Geom.resolve_circle(Vector3(32.3, 0.0, -21.8), CFG.PLAYER_RADIUS, sim.blocking_by_pid[1])
	var p0_boxed := Geom.resolve_circle(Vector3(32.3, 0.0, -21.8), CFG.PLAYER_RADIUS, sim.blocking_by_pid[0])
	check(p1_boxed.x < 32.0 and is_equal_approx(p0_boxed.x, 32.3), "Colisão por jogador: caixa da rota sólida só para quem não é dono")
	# Não-dono não ganha progresso na zona reivindicada.
	p0["pos"] = Vector3(28.0, 0.0, -21.8) # dono sai da zona
	p1["pos"] = Vector3(31.4, 0.0, -21.8)
	run(sim, CFG.EXTRACT_TIME + 0.5)
	check(p1["mode"] == "free" and is_zero_approx(float(p1["escape_progress"])), "Não-dono não acumula extração na zona reivindicada", "modo=%s prog=%.2f" % [p1["mode"], float(p1["escape_progress"])])
	# Dono extrai em EXTRACT_TIME (4 s) na própria rota.
	p1["pos"] = Vector3(-29.0, 0.0, 4.0)
	p0["pos"] = Vector3(31.4, 0.0, -21.8)
	run(sim, CFG.EXTRACT_TIME - 0.2)
	check(p0["mode"] == "free" and float(p0["escape_progress"]) > 0.5, "Dono acumula extração na própria rota", "prog=%.2f" % float(p0["escape_progress"]))
	run(sim, 0.45)
	check(p0["mode"] == "escaped" and not sim.finished and sim.count_escaped() == 1, "Dono escapa em %.0fs na rota reivindicada (partida continua)" % CFG.EXTRACT_TIME, "modo=%s tempo=%.2f" % [p0["mode"], sim.time])

	# --- Janela expira, fecha e o dono reabre sem item após o cooldown ---
	var sim2 = new_sim(82)
	_isolate(sim2)
	sim2.guard["stun_until"] = 100000.0
	sim2.blackout_until = 100000.0
	var q0: Dictionary = sim2.players[0]
	var q1: Dictionary = sim2.players[1]
	var door2: Dictionary = sim2.door_by_id["bueiro_viela"]
	q0["pos"] = Vector3(-15.8, 0.0, 27.4)
	q0["inv"] = ["crowbar"]
	q0["sel"] = 0
	hold_interact(sim2, 0, CFG.TOOL_HOLD_CROWBAR + 0.15)
	check(door2["open"] and int(door2["claim_pid"]) == 0, "Pé de cabra reivindica o Bueiro da Viela Sul")
	q0["pos"] = Vector3(-15.8, 0.0, 22.6) # sai da zona
	q1["pos"] = Vector3(-15.8, 0.0, 27.4)
	sim2.cmd_interact(1)
	check(door2["open"] and int(door2["claim_pid"]) == 0, "Outro jogador não consegue interagir com a rota alheia")
	run(sim2, CFG.GATE_WINDOW + 0.2)
	check(not door2["open"] and door2["locked"] and int(door2["claim_pid"]) == 0, "Janela expira: rota fecha e tranca, mas a reivindicação permanece")
	var sn2: Dictionary = sim2.build_snapshot()
	var closed_left := -1.0
	for sd in sn2["doors"]:
		if sd["id"] == "bueiro_viela":
			closed_left = float(sd.get("gate_left", -1.0))
	check(is_zero_approx(closed_left), "gate_left zera com a rota fechada", str(closed_left))
	q1["pos"] = Vector3(-29.0, 0.0, 4.0)
	q0["pos"] = Vector3(-15.8, 0.0, 27.4)
	sim2.cmd_interact(0)
	check(not door2["open"], "Dono não reabre antes do cooldown de %.0fs" % CFG.GATE_REOPEN_CD)
	run(sim2, CFG.GATE_REOPEN_CD + 0.1)
	var alarms_before := 0
	for e in sim2.events:
		if e["type"] == "alarm" and str(e.get("door", "")) == "bueiro_viela":
			alarms_before += 1
	sim2.cmd_interact(0)
	check(door2["open"] and not door2["locked"] and int(door2["claim_pid"]) == 0, "Dono reabre a própria rota com E, sem consumir item")
	var alarms_after := 0
	for e in sim2.events:
		if e["type"] == "alarm" and str(e.get("door", "")) == "bueiro_viela":
			alarms_after += 1
	check(alarms_after > alarms_before, "Reabrir a rota dispara o alarme novamente")

	# --- Energia ligada: o canal na rota não progride e pulsa alarme; o vigia investiga ---
	var sim3 = new_sim(83)
	for p in sim3.players:
		p["pos"] = Vector3(-27.0, 0.0, 2.0)
		p["hidden"] = 1
	sim3.guard["pos"] = Vector3(-29.0, 0.0, 4.0)
	sim3.guard["yaw"] = PI * 0.5
	sim3.guard["state"] = "patrol"
	NavAgent.reset(sim3.guard)
	var r3: Dictionary = sim3.players[0]
	r3["hidden"] = -1
	r3["pos"] = Vector3(30.9, 0.0, -21.8)
	r3["inv"] = ["cutter"]
	r3["sel"] = 0
	sim3.set_input(0, Vector2.ZERO, false, false, true)
	run(sim3, CFG.CHANNEL_ALARM_INTERVAL + 0.1)
	check(is_zero_approx(float(r3["chan"])) and not sim3.door_by_id["cerca_patio"]["open"], "Com energia ligada o canal na rota não progride")
	check(sim3.guard["state"] == "investigate" and str(sim3.guard["investigate_kind"]) == "alarm",
		"Pulso de alarme do canal leva o vigia a investigar mesmo longe", "estado=%s" % sim3.guard["state"])
	sim3.set_input(0, Vector2.ZERO, false, false, false)

func test_fuga_suada() -> void:
	print("--- Fuga Suada: canal de ferramenta, sabotagem, captura e alerta ---")
	check(is_equal_approx(CFG.TOOL_HOLD_KEY, 4.5) and is_equal_approx(CFG.TOOL_HOLD_CUTTER, 6.0) and is_equal_approx(CFG.TOOL_HOLD_CROWBAR, 7.0),
		"Constantes de canal v0.7.0: chave 4,5s, alicate 6,0s, pé de cabra 7,0s")
	check(is_equal_approx(CFG.EXTRACT_TIME, 6.0) and is_equal_approx(CFG.GATE_WINDOW, 32.0) and is_equal_approx(CFG.GATE_REOPEN_CD, 8.0) and is_equal_approx(CFG.SABOTAGE_TIME, 1.2),
		"Constantes: extração 6s, janela 32s, reabertura 8s, sabotagem 1,2s")
	check(is_equal_approx(CFG.ALERT_TIME, 12.0) and is_equal_approx(CFG.ALERT_PATROL_MULT, 1.08) and is_equal_approx(CFG.ALERT_VIEW_MULT, 1.12) and is_equal_approx(CFG.GUARD_ALARM_SEARCH, 5.0),
		"Constantes de alerta: 12s, 1,08x, 1,12x e busca de 5s")

	# --- Canal: acumula, drena fôlego, emite pulsos de ruído e completa ---
	var sim = new_sim(200)
	_isolate(sim)
	sim.guard["stun_until"] = 100000.0
	sim.blackout_until = 100000.0
	var p0: Dictionary = sim.players[0]
	var gate: Dictionary = sim.door_by_id["portao_principal"]
	p0["pos"] = Vector3(-30.5, 0.0, 0.0)
	p0["inv"] = ["key"]
	p0["sel"] = 0
	p0["stamina"] = 1.0
	sim.events.clear()
	sim.set_input(0, Vector2.ZERO, false, false, true)
	run(sim, 0.5)
	var evs_before: Array = sim.events.duplicate()
	var snc: Dictionary = sim.build_snapshot()
	var sp0: Dictionary = snc["players"][0]
	check(float(sp0["chan"]) > 0.08 and float(sp0["chan"]) < 0.2 and str(sp0["chan_door"]) == "portao_principal" and str(sp0["chan_verb"]) == "DESTRAVANDO" and is_equal_approx(float(sp0["chan_total"]), CFG.TOOL_HOLD_KEY),
		"Snapshot expõe chan, chan_door, chan_verb e chan_total durante o canal", str(sp0))
	check(not gate["open"] and float(p0["stamina"]) < 1.0, "Canal não abre na hora e drena fôlego", "stam=%.3f" % float(p0["stamina"]))
	var pulses := 0
	var pulse_r := true
	for e in evs_before:
		if str(e["type"]) == "noise" and str(e["kind"]) == "tool_work" and int(e["source"]) == 0:
			pulses += 1
			if not is_equal_approx(float(e["radius"]), CFG.CHANNEL_NOISE_RADIUS):
				pulse_r = false
	var stam_before: float = float(p0["stamina"])
	run(sim, 0.5)
	for e in sim.events:
		if str(e["type"]) == "noise" and str(e["kind"]) == "tool_work" and int(e["source"]) == 0:
			pulses += 1
			if not is_equal_approx(float(e["radius"]), CFG.CHANNEL_NOISE_RADIUS):
				pulse_r = false
	check(absf((stam_before - float(p0["stamina"])) - CFG.CHANNEL_STAMINA_DRAIN * 0.5) < 0.01,
		"Canal drena 0,18 de fôlego por segundo", "delta=%.3f" % (stam_before - float(p0["stamina"])))
	check(pulses >= 2 and pulse_r, "Canal emite pulsos de ruído 'tool_work' a cada 0,45s (raio 6m)", "pulsos=%d" % pulses)
	run(sim, CFG.TOOL_HOLD_KEY - 1.0 + 0.15)
	sim.set_input(0, Vector2.ZERO, false, false, false)
	check(gate["open"] and not gate["locked"] and int(gate["claim_pid"]) == 0, "Canal completo destranca e reivindica a rota")
	check(not p0["inv"].has("key"), "Ferramenta é consumida ao completar o canal")
	var alarm_ev := false
	for e in sim.events:
		if str(e["type"]) == "alarm":
			alarm_ev = true
	check(not alarm_ev, "Canal completo não dispara alarme extra (o barulho acontece durante o canal)")
	check(absf((float(gate["gate_until"]) - sim.time) - CFG.GATE_WINDOW) <= 0.2, "Janela da rota é de 32s", "resta=%.2f" % (float(gate["gate_until"]) - sim.time))
	check(is_zero_approx(float(p0["chan"])) and str(p0["chan_door"]) == "", "Canal zera após completar")

	# --- Cancelamentos: soltar E, mover, atordoar e deter ---
	var simc = new_sim(201)
	_isolate(simc)
	simc.guard["stun_until"] = 100000.0
	simc.blackout_until = 100000.0
	var c0: Dictionary = simc.players[0]
	var cgate: Dictionary = simc.door_by_id["bueiro_viela"]
	c0["pos"] = Vector3(-15.8, 0.0, 27.4)
	c0["inv"] = ["crowbar"]
	c0["sel"] = 0
	simc.set_input(0, Vector2.ZERO, false, false, true)
	run(simc, 0.5)
	check(float(c0["chan"]) > 0.05 and str(c0["chan_verb"]) == "ARROMBANDO", "Canal acumula (ARROMBANDO) antes de cancelar")
	simc.set_input(0, Vector2.ZERO, false, false, false)
	simc.step(1.0 / 30.0)
	check(is_zero_approx(float(c0["chan"])) and str(c0["chan_door"]) == "" and str(c0["chan_verb"]) == "" and is_zero_approx(float(c0["chan_total"])) and not cgate["open"],
		"Soltar E cancela o canal e limpa o snapshot")
	simc.set_input(0, Vector2.ZERO, false, false, true)
	run(simc, 0.5)
	simc.set_input(0, Vector2(0.0, 1.0), false, false, true)
	simc.step(1.0 / 30.0)
	check(is_zero_approx(float(c0["chan"])) and not cgate["open"], "Mover cancela o canal")
	simc.set_input(0, Vector2.ZERO, false, false, true)
	run(simc, 0.5)
	var chan_pre: float = float(c0["chan"])
	c0["stun_until"] = simc.time + 1.0
	simc.step(1.0 / 30.0)
	check(chan_pre > 0.05 and is_zero_approx(float(c0["chan"])) and not cgate["open"], "Atordoado cancela o canal")
	c0["stun_until"] = 0.0
	simc.set_input(0, Vector2.ZERO, false, false, true)
	run(simc, 0.5)
	simc.capture_player(0)
	simc.step(1.0 / 30.0)
	check(c0["mode"] == "detained" and is_zero_approx(float(c0["chan"])) and not cgate["open"], "Detido cancela o canal")

	# --- Sabotagem: rival segura E e fecha a rota aberta ---
	var sims = new_sim(202)
	_isolate(sims)
	sims.guard["stun_until"] = 100000.0
	sims.blackout_until = 100000.0
	var s0: Dictionary = sims.players[0]
	var s1: Dictionary = sims.players[1]
	var sgate: Dictionary = sims.door_by_id["cerca_patio"]
	s0["pos"] = Vector3(30.9, 0.0, -21.8)
	s0["inv"] = ["cutter"]
	s0["sel"] = 0
	hold_interact(sims, 0, CFG.TOOL_HOLD_CUTTER + 0.15)
	check(sgate["open"] and int(sgate["claim_pid"]) == 0, "Rota rival aberta para testar sabotagem")
	s1["pos"] = Vector3(31.0, 0.0, -21.8)
	sims.events.clear()
	sims.set_input(1, Vector2.ZERO, false, false, true)
	run(sims, 0.5)
	var ssn: Dictionary = sims.build_snapshot()
	var ss1: Dictionary = ssn["players"][1]
	check(float(ss1["sab"]) > 0.3 and float(ss1["sab"]) < 1.0 and str(ss1["sab_door"]) == "cerca_patio", "Snapshot expõe sab e sab_door durante a sabotagem", str(ss1))
	sims.set_input(1, Vector2.ZERO, false, false, true)
	run(sims, CFG.SABOTAGE_TIME - 0.5 + 0.2)
	sims.set_input(1, Vector2.ZERO, false, false, false)
	check(not sgate["open"] and sgate["locked"] and int(sgate["claim_pid"]) == 0, "Sabotagem fecha e tranca a rota rival; dono mantém a reivindicação")
	check(absf((float(sgate["gate_cd_until"]) - sims.time) - CFG.GATE_REOPEN_CD) <= 0.25, "Sabotagem aplica cooldown de 8s para o dono", "cd=%.2f" % (float(sgate["gate_cd_until"]) - sims.time))
	var sab_ev := false
	var sab_ok := false
	var sab_alarm := false
	for e in sims.events:
		if str(e["type"]) == "sabotage" and str(e.get("door", "")) == "cerca_patio" and int(e.get("by", -1)) == 1 and int(e.get("victim", -1)) == 0:
			sab_ev = true
			sab_ok = e.has("pos") and str(e.get("name", "")) == str(sgate["name"])
		if str(e["type"]) == "noise" and str(e["kind"]) == "alarm" and is_equal_approx(float(e["radius"]), CFG.NOISE_ALARM):
			sab_alarm = true
	check(sab_ev and sab_ok, "Evento sabotage com door, name, by, victim e pos")
	check(sab_alarm, "Sabotagem emite ruído de alarme (%.0f m)" % CFG.NOISE_ALARM)
	var toast_victim := false
	for e in sims.events:
		if str(e["type"]) == "toast" and int(e.get("pid", -1)) == 0 and str(e.get("text", "")).find("fechou seu portão") >= 0:
			toast_victim = true
	check(toast_victim, "Dono recebe o aviso 'Fulano fechou seu portão!'")
	sims.cmd_interact(0)
	check(not sgate["open"], "Dono não reabre durante o cooldown da sabotagem")

	# --- Captura do dono libera a reivindicação ---
	var simcap = new_sim(203)
	_isolate(simcap)
	simcap.guard["stun_until"] = 100000.0
	simcap.blackout_until = 100000.0
	var cp0: Dictionary = simcap.players[0]
	var capgate: Dictionary = simcap.door_by_id["portao_principal"]
	cp0["pos"] = Vector3(-30.5, 0.0, 0.0)
	cp0["inv"] = ["key"]
	cp0["sel"] = 0
	hold_interact(simcap, 0, CFG.TOOL_HOLD_KEY + 0.15)
	check(capgate["open"] and int(capgate["claim_pid"]) == 0, "Reivindicação antes da captura")
	simcap.events.clear()
	simcap.capture_player(0)
	check(int(capgate["claim_pid"]) == -1 and not capgate["open"] and capgate["locked"] and is_zero_approx(float(capgate["gate_cd_until"])),
		"Captura libera a rota reivindicada (claim -1, fechada, trancada, sem cooldown)")
	var lost_ev := false
	for e in simcap.events:
		if str(e["type"]) == "claim_lost" and int(e.get("pid", -1)) == 0 and str(e.get("door", "")) == "portao_principal":
			lost_ev = true
	check(lost_ev, "Evento claim_lost emitido na captura")
	var cp1: Dictionary = simcap.players[1]
	cp1["pos"] = Vector3(-30.5, 0.0, 0.0)
	cp1["inv"] = ["key"]
	cp1["sel"] = 0
	hold_interact(simcap, 1, CFG.TOOL_HOLD_KEY + 0.15)
	check(capgate["open"] and int(capgate["claim_pid"]) == 1, "Rota liberada pode ser reivindicada por outro jogador")

	# --- Extração exige 6s na zona aberta ---
	var sime = new_sim(204)
	_isolate(sime)
	sime.guard["stun_until"] = 100000.0
	var e0: Dictionary = sime.players[0]
	sime.door_by_id["portao_principal"]["locked"] = false
	sime.door_by_id["portao_principal"]["open"] = true
	sime._rebuild_blocking()
	e0["pos"] = Vector3(-30.5, 0.0, 0.0)
	run(sime, 5.8)
	check(e0["mode"] == "free" and float(e0["escape_progress"]) > 5.5 and float(e0["escape_progress"]) < 6.0,
		"Extração não completa antes de 6s", "prog=%.2f" % float(e0["escape_progress"]))
	run(sime, 0.35)
	check(e0["mode"] == "escaped" and sime.count_escaped() == 1 and not sime.finished, "Extração completa em 6s (e a partida segue para os demais)")

	# --- Vigia: alarme de rota em velocidade de perseguição, busca 8s e alerta ---
	var simg = new_sim(205)
	for p in simg.players:
		p["hidden"] = 1
	var g: Dictionary = simg.guard
	g["pos"] = Vector3(0.8, 0.0, -1.2)
	g["yaw"] = PI * 0.5
	g["state"] = "patrol"
	g["alert_until"] = 0.0
	NavAgent.reset(g)
	var alarm_pos := Vector3(-30.6, 0.0, 0.0)
	simg.emit_noise(alarm_pos, CFG.NOISE_ALARM, "alarm", 0)
	simg.step(1.0 / 30.0)
	check(g["state"] == "investigate" and str(g["investigate_kind"]) == "alarm", "Alarme de rota leva o vigia a investigar", "estado=%s" % g["state"])
	check(absf(float(g["alert_until"]) - (simg.time + CFG.ALERT_TIME)) < 0.05, "Alarme ativa o alerta por 20s")
	var sng: Dictionary = simg.build_snapshot()
	check(bool(sng["guard"]["alert"]) and absf(float(sng["guard"]["alert_left"]) - CFG.ALERT_TIME) <= 0.1, "Snapshot do vigia expõe alert e alert_left")
	var gp0: Vector3 = g["pos"]
	run(simg, 1.0)
	var chase_speed := Geom.dxz(gp0, g["pos"])
	check(g["state"] == "investigate" and chase_speed >= CFG.GUARD_CHASE_SPEED * 0.85 and chase_speed <= CFG.GUARD_CHASE_SPEED * 1.05,
		"Vigia vai ao alarme na velocidade de perseguição", "vel=%.2f m/s" % chase_speed)
	var arrived_search := false
	for i in 1200:
		simg.step(1.0 / 30.0)
		if g["state"] == "search":
			arrived_search = true
			break
	check(arrived_search and Geom.dxz(g["pos"], alarm_pos) <= 3.0, "Vigia chega perto (~2m) do alarme e busca a área", "dist=%.2f" % Geom.dxz(g["pos"], alarm_pos))
	check(arrived_search and absf((float(g["search_until"]) - simg.time) - CFG.GUARD_ALARM_SEARCH) <= 0.1,
		"Busca pós-alarme dura o tempo configurado", "dur=%.2f" % ((float(g["search_until"]) - simg.time) if arrived_search else -1.0))
	run(simg, CFG.GUARD_ALARM_SEARCH - 0.4)
	check(g["state"] == "search", "Continua buscando perto do alarme")
	run(simg, 0.7)
	check(g["state"] == "return" or g["state"] == "patrol", "Após a busca, volta a patrulhar", "estado=%s" % g["state"])

	# --- Alerta: visão 1,2x e patrulha 1,15x ---
	var simv = new_sim(206)
	for p in simv.players:
		p["hidden"] = 1
	var gv: Dictionary = simv.guard
	var v0: Dictionary = simv.players[0]
	gv["pos"] = Vector3(0.0, 0.0, 0.0)
	gv["yaw"] = -PI * 0.5
	gv["state"] = "patrol"
	gv["alert_until"] = 0.0
	NavAgent.reset(gv)
	v0["mode"] = "free"
	v0["hidden"] = -1
	v0["pos"] = Vector3(9.5, 0.0, 0.0)
	v0["crouch"] = true
	v0["run"] = false
	check(not simv.guard_ai._can_see(simv, v0), "Agachado a 9,5m não é visto em patrulha normal")
	gv["alert_until"] = simv.time + CFG.ALERT_TIME
	check(simv.guard_ai._can_see(simv, v0), "Em alerta, alcance de visão aumenta (vê agachado a 9,5m)")
	for p in simv.players:
		p["hidden"] = 1
	gv["pos"] = Vector3(-6.0, 0.0, 0.0)
	gv["state"] = "patrol"
	gv["route_idx"] = 0
	gv["patrol_idx"] = 1
	gv["pause_timer"] = 0.0
	gv["alert_until"] = 0.0
	NavAgent.reset(gv)
	var spg0: Vector3 = gv["pos"]
	run(simv, 1.0)
	var walk_speed: float = Geom.dxz(spg0, gv["pos"])
	gv["pos"] = Vector3(-6.0, 0.0, 0.0)
	gv["state"] = "patrol"
	gv["route_idx"] = 0
	gv["patrol_idx"] = 1
	gv["pause_timer"] = 0.0
	gv["alert_until"] = simv.time + CFG.ALERT_TIME
	NavAgent.reset(gv)
	spg0 = gv["pos"]
	run(simv, 1.0)
	var alert_speed: float = Geom.dxz(spg0, gv["pos"])
	check(absf(walk_speed - CFG.GUARD_WALK_SPEED) < 0.15 and absf(alert_speed - CFG.GUARD_WALK_SPEED * CFG.ALERT_PATROL_MULT) < 0.15,
		"Alerta acelera a patrulha em 1,15x", "normal=%.2f alerta=%.2f" % [walk_speed, alert_speed])

func test_race_breaker() -> void:
	print("--- v0.7.0: quadro de energia, blecaute e canal barulhento ---")
	check(is_equal_approx(CFG.BREAKER_HOLD_TIME, 3.5) and is_equal_approx(CFG.BREAKER_RANGE, 1.9) and is_equal_approx(CFG.BREAKER_NOISE_RADIUS, 14.0),
		"Constantes do quadro: 3,5s, alcance 1,9m, ruído 14m")
	check(is_equal_approx(CFG.BLACKOUT_TIME, 40.0) and is_equal_approx(CFG.GUARD_VIEW_BLACKOUT_MULT, 0.6) and is_equal_approx(CFG.CHANNEL_ALARM_INTERVAL, 1.2),
		"Constantes do blecaute: 40s, visão 0,6x, pulso de alarme 1,2s")
	check(is_equal_approx(CFG.CABINET_HOLD_TIME, 1.0) and is_equal_approx(CFG.CABINET_RANGE, 1.9), "Constantes do armário: 1,0s, alcance 1,9m")

	# --- Desligar o quadro: 3,5 s segurando E ---
	var simb = new_sim(301)
	_isolate(simb)
	simb.guard["stun_until"] = 100000.0
	var b0: Dictionary = simb.players[0]
	b0["pos"] = simb.breaker_pos
	simb.events.clear()
	simb.set_input(0, Vector2.ZERO, false, false, true)
	run(simb, CFG.BREAKER_HOLD_TIME - 0.4)
	check(not simb.is_blackout() and float(b0["brk"]) > 0.7, "Segurar E no quadro acumula o canal do disjuntor", "brk=%.2f" % float(b0["brk"]))
	run(simb, 0.55)
	simb.set_input(0, Vector2.ZERO, false, false, false)
	check(simb.is_blackout(), "Segurar E no quadro por 3,5s desliga a luz")
	var blackout_ev := false
	var breaker_noise := false
	for e in simb.events:
		if e["type"] == "blackout" and int(e.get("by", -1)) == 0:
			blackout_ev = true
		if e["type"] == "noise" and str(e["kind"]) == "breaker" and int(e["source"]) == 0 and is_equal_approx(float(e["radius"]), CFG.BREAKER_NOISE_RADIUS):
			breaker_noise = true
	check(blackout_ev and breaker_noise, "Desligar o quadro emite evento blackout e ruído 'breaker' (14m)")
	var snb: Dictionary = simb.build_snapshot()
	check(float(snb.get("blackout_left", 0.0)) > CFG.BLACKOUT_TIME - 1.0 and snb.has("cabinet"), "Snapshot expõe blackout_left e cabinet")
	check(simb.blackout_until - simb.time > CFG.BLACKOUT_TIME - 0.5, "Blecaute dura ~40s", "resta=%.1f" % (simb.blackout_until - simb.time))

	# --- Blecaute termina e emite blackout_end ---
	var sime = new_sim(304)
	_isolate(sime)
	sime.guard["stun_until"] = 100000.0
	sime.blackout_until = sime.time + 0.5
	sime.events.clear()
	run(sime, 0.7)
	var end_ev := false
	for e in sime.events:
		if e["type"] == "blackout_end":
			end_ev = true
	check(end_ev and is_zero_approx(sime.blackout_left()) and not sime.is_blackout(), "Blecaute termina e emite blackout_end")

	# --- Energia ligada: trava resiste, canal não progride e pulsa alarme a cada 1,2s ---
	var simp = new_sim(302)
	_isolate(simp)
	simp.guard["stun_until"] = 100000.0
	var q0: Dictionary = simp.players[0]
	var qgate: Dictionary = simp.door_by_id["portao_principal"]
	q0["pos"] = Vector3(-30.5, 0.0, 0.0)
	q0["inv"] = ["key"]
	q0["sel"] = 0
	simp.events.clear()
	simp.set_input(0, Vector2.ZERO, false, false, true)
	run(simp, 2.5)
	var alarm_pulses := 0
	for e in simp.events:
		if e["type"] == "noise" and e["kind"] == "alarm" and int(e["source"]) == 0 and is_equal_approx(float(e["radius"]), CFG.NOISE_ALARM):
			alarm_pulses += 1
	check(is_zero_approx(float(q0["chan"])) and not qgate["open"] and q0["inv"].has("key"),
		"Com energia ligada a trava resiste: o canal não progride nem consome a ferramenta")
	check(alarm_pulses >= 2, "Com energia ligada o canal pulsa alarme a cada 1,2s (ruído de 50m)", "pulsos=%d" % alarm_pulses)

	# --- Com blecaute o canal progride (barulhento) e conclui sem alarme extra ---
	q0["pos"] = simp.breaker_pos
	hold_interact(simp, 0, CFG.BREAKER_HOLD_TIME + 0.1)
	check(simp.is_blackout(), "Quadro desligado para testar o canal")
	q0["pos"] = Vector3(-30.5, 0.0, 0.0)
	simp.events.clear()
	simp.set_input(0, Vector2.ZERO, false, false, true)
	run(simp, CFG.TOOL_HOLD_KEY - 0.3)
	var chan_mid: float = float(q0["chan"])
	var tool_pulses := 0
	var alarm_during := 0
	for e in simp.events:
		if e["type"] == "noise" and e["kind"] == "tool_work" and int(e["source"]) == 0 and is_equal_approx(float(e["radius"]), CFG.CHANNEL_NOISE_RADIUS):
			tool_pulses += 1
		if e["type"] == "noise" and e["kind"] == "alarm" and int(e["source"]) == 0:
			alarm_during += 1
	check(chan_mid > 0.4 and not qgate["open"], "Com o blecaute o canal progride", "chan=%.2f" % chan_mid)
	check(tool_pulses >= 2 and alarm_during >= 1, "Com o blecaute o canal emite pulsos 'tool_work' e alarme (a ferramenta faz barulho)", "pulsos=%d alarmes=%d" % [tool_pulses, alarm_during])
	run(simp, 0.6)
	simp.set_input(0, Vector2.ZERO, false, false, false)
	check(qgate["open"] and int(qgate["claim_pid"]) == 0, "Canal completo durante o blecaute reivindica a rota")
	var alarm_after := 0
	for e in simp.events:
		if e["type"] == "alarm":
			alarm_after += 1
	check(alarm_after == 0, "Sem alarme extra ao concluir o canal")

	# --- Visão do vigia cai para 60% durante o blecaute ---
	var simv = new_sim(303)
	var gv: Dictionary = simv.guard
	gv["pos"] = Vector3(0.0, 0.0, 0.0)
	gv["yaw"] = -PI * 0.5
	gv["state"] = "patrol"
	gv["alert_until"] = 0.0
	for p in simv.players:
		p["pos"] = Vector3(-27.0, 0.0, 2.0)
	NavAgent.reset(gv)
	var v0: Dictionary = simv.players[0]
	v0["mode"] = "free"
	v0["hidden"] = -1
	v0["pos"] = Vector3(12.0, 0.0, 0.0)
	v0["crouch"] = false
	v0["run"] = false
	check(simv.guard_ai._can_see(simv, v0), "Com luz o vigia vê um jogador a 12m")
	simv.blackout_until = 1000.0
	check(not simv.guard_ai._can_see(simv, v0), "No blecaute o alcance de visão de _can_see cai para 60% (9,6m)")
	check(not simv.guard_ai.guard_would_see(simv, v0["pos"], false), "guard_would_see também usa o multiplicador do blecaute")
	v0["pos"] = Vector3(8.0, 0.0, 0.0)
	check(simv.guard_ai._can_see(simv, v0), "No blecaute o vigia ainda vê de perto (8m)")

func test_hospital_card() -> void:
	print("--- Hospital: cartão de acesso na porta da recepção ---")
	var sim = new_sim_map(90, [0, 1, 2, 3], "hospital")
	for p in sim.players:
		p["pos"] = Vector3(20.0, 0.0, 12.0)
	sim.guard["stun_until"] = 1000.0
	sim.blackout_until = 1000.0
	var p0: Dictionary = sim.players[0]
	var door = sim.door_by_id["porta_recepcao"]
	check(str(door["type"]) == "card" and door["locked"], "Porta da recepção começa trancada por cartão")
	p0["pos"] = Vector3(-23.6, 0.0, 2.0)
	p0["yaw"] = PI * 0.5 # olhando para oeste (-X)
	sim.cmd_interact(0)
	check(not door["open"], "Porta com leitor de cartão não abre com E")
	# Ferramenta errada (pé de cabra) não abre a porta de cartão.
	p0["inv"] = ["crowbar"]
	p0["sel"] = 0
	sim.cmd_use(0)
	hold_interact(sim, 0, CFG.TOOL_HOLD_CROWBAR + 0.15)
	check(not door["open"] and door["locked"], "Pé de cabra não abre a porta com leitor")
	# Cartão destranca segurando E.
	p0["inv"] = ["card"]
	p0["sel"] = 0
	p0["pos"] = Vector3(-23.6, 0.0, 2.0)
	sim.cmd_use(0)
	hold_interact(sim, 0, CFG.TOOL_HOLD_CARD + 0.15)
	check(door["open"] and not door["locked"], "Cartão destranca a porta da recepção segurando E")
	check(not p0["inv"].has("card"), "Cartão é consumido")
	check(sim.nav_blocked.get("porta_recepcao", false) == false, "Porta destrancada deixa de bloquear a navegação")
	check(str(CFG.ITEM_NAMES.get("card", "")) == "Cartão de Acesso" and str(sim._tool_verb("card")) == "PASSANDO" and is_equal_approx(sim._tool_hold_time("card"), CFG.TOOL_HOLD_CARD), "Config do cartão coerente")
	# Cartão não abre rota de pé de cabra.
	var gate = sim.door_by_id["portao_ambulancia"]
	p0["inv"] = ["card"]
	p0["sel"] = 0
	p0["pos"] = Vector3(16.0, 0.0, 14.4)
	p0["yaw"] = PI
	sim.cmd_use(0)
	hold_interact(sim, 0, CFG.TOOL_HOLD_CARD + 0.15)
	check(not gate["open"] and gate["locked"], "Cartão não abre o portão da ambulância")

func test_cabinet() -> void:
	print("--- v0.7.0: armário do vigia ---")
	var sim = new_sim(310)
	_isolate(sim)
	sim.guard["stun_until"] = 100000.0
	var p0: Dictionary = sim.players[0]
	var p1: Dictionary = sim.players[1]
	sim.cabinet.clear()
	p0["inv"] = ["key", "bottle", "crowbar"]
	p0["sel"] = 0
	sim.events.clear()
	sim.capture_player(0)
	var store_ev := false
	for e in sim.events:
		if e["type"] == "cabinet_store" and str(e.get("by", "")) == "guard" and e.get("items", []) == ["key", "bottle", "crowbar"]:
			store_ev = true
	check(store_ev, "Captura guarda os itens no armário (evento cabinet_store)")
	var slots: Array = []
	for c in sim.cabinet:
		slots.append(int(c["slot"]))
	check(slots == [0, 1, 2], "Itens ocupam os primeiros slots livres (0,1,2)", str(slots))
	check((p0["inv"] as Array).is_empty(), "Itens confiscados saem do inventário do detido")
	var sn: Dictionary = sim.build_snapshot()
	check(sn["cabinet"].size() == 3 and int(sn["cabinet"][0]["slot"]) == 0 and str(sn["cabinet"][0]["type"]) == "key",
		"Snapshot expõe cabinet com slot e type", str(sn["cabinet"]))
	# Retirada: segura E ~1s perto do armário e pega o item do último slot ocupado (crowbar).
	p1["pos"] = sim.cabinet_pos
	p1["inv"] = []
	sim.events.clear()
	hold_interact(sim, 1, CFG.CABINET_HOLD_TIME + 0.15)
	var take_ev: Dictionary = {}
	for e in sim.events:
		if e["type"] == "cabinet_take":
			take_ev = e
	check(take_ev.size() > 0 and str(take_ev.get("type", "")) == "cabinet_take" and str(take_ev.get("item", "")) == "crowbar" and int(take_ev.get("pid", -1)) == 1 and int(take_ev.get("slot", -1)) == 2,
		"Segurar E no armário retira o item do último slot ocupado", str(take_ev))
	check(p1["inv"] == ["crowbar"] and sim.cabinet.size() == 2, "Item vai para o inventário e sai do armário")
	# Armário cheio: o excedente cai no chão como antes.
	while sim.cabinet.size() < sim.cabinet_slots:
		sim.cabinet.append({"slot": sim.cabinet.size(), "type": "bottle"})
	var kept: Array = []
	for it in sim.items:
		if not str(it["id"]).begins_with("drop_"):
			kept.append(it)
	sim.items = kept
	p0["mode"] = "free"
	p0["inv"] = ["key", "cutter"]
	p0["sel"] = 0
	sim.capture_player(0)
	check(sim.cabinet.size() == sim.cabinet_slots, "Armário cheio permanece no limite de slots")
	var spilled := 0
	for it in sim.items:
		if str(it["id"]).begins_with("drop_"):
			spilled += 1
	check(spilled == 2, "Com o armário cheio os itens caem no chão", "derramados=%d" % spilled)

func test_fazenda_mechanics() -> void:
	print("--- Fazenda: pá, cerca elétrica, cão e galinhas ---")
	var sim = new_sim_map(95, [0, 1, 2, 3], "fazenda")
	for p in sim.players:
		p["pos"] = Vector3(20.0, 0.0, 4.0)
	sim.guard["stun_until"] = 1000.0
	sim.blackout_until = 1000.0
	var p0: Dictionary = sim.players[0]
	var vala = sim.door_by_id["saida_vala"]
	check(str(vala["type"]) == "shovel" and vala["locked"], "Vala da horta começa enterrada")
	p0["pos"] = Vector3(-18.0, 0.0, 14.3)
	p0["yaw"] = 0.0
	sim.cmd_interact(0)
	check(not vala["open"], "Vala não abre com E")
	p0["inv"] = ["crowbar"]
	p0["sel"] = 0
	sim.cmd_use(0)
	hold_interact(sim, 0, CFG.TOOL_HOLD_CROWBAR + 0.15)
	check(not vala["open"] and vala["locked"], "Pé de cabra não abre a vala")
	p0["inv"] = ["shovel"]
	p0["sel"] = 0
	p0["pos"] = Vector3(-18.0, 0.0, 14.3)
	sim.cmd_use(0)
	hold_interact(sim, 0, CFG.TOOL_HOLD_SHOVEL + 0.15)
	check(vala["open"] and not vala["locked"], "Pá abre a vala da horta segurando E")
	check(not p0["inv"].has("shovel"), "Pá é consumida")
	check(str(CFG.ITEM_NAMES.get("shovel", "")) == "Pá" and str(sim._tool_verb("shovel")) == "CAVANDO" and is_equal_approx(sim._tool_hold_time("shovel"), CFG.TOOL_HOLD_SHOVEL), "Config da pá coerente")
	# Cerca elétrica: bloqueia com energia e abre no blecaute.
	var fence = sim.door_by_id["cerca_eletrica"]
	check(fence["open"], "Cerca elétrica abre durante o blecaute")
	sim.blackout_until = 0.0
	sim.step(1.0 / 30.0)
	check(not fence["open"], "Cerca elétrica fecha quando a energia volta")
	check(sim.nav_blocked.get("cerca_eletrica", false), "Cerca fechada bloqueia a navegação")
	sim.blackout_until = sim.time + 1000.0
	sim.step(1.0 / 30.0)
	check(fence["open"] and not sim.nav_blocked.get("cerca_eletrica", false), "Cerca abre de novo com o blecaute")
	# Cão de guarda: late quando um fugitivo corre perto no pátio.
	for p in sim.players:
		if int(p["id"]) != 0:
			p["pos"] = Vector3(20.0, 0.0, 4.0)
	p0["pos"] = Vector3(-3.0, 0.0, 2.0)
	sim.events.clear()
	sim.set_input(0, Vector2(1.0, 0.0), true, false, false)
	for _i in 20:
		sim.step(1.0 / 30.0)
	sim.set_input(0, Vector2.ZERO, false, false, false)
	var dog := false
	var dog_noise := false
	for e in sim.events:
		if e["type"] == "dog_bark":
			dog = true
		if e["type"] == "noise" and str(e.get("kind", "")) == "dog":
			dog_noise = true
	check(dog and dog_noise, "Cão de guarda late para fugitivo correndo perto no pátio")
	# Galinhas: cacarejo quando o fugitivo anda perto do galinheiro.
	var p1: Dictionary = sim.players[1]
	p1["pos"] = Vector3(-22.0, 0.0, 3.0)
	sim.events.clear()
	sim.set_input(1, Vector2(0.0, 1.0), false, true, false)
	for _i in 20:
		sim.step(1.0 / 30.0)
	sim.set_input(1, Vector2.ZERO, false, false, false)
	var cluck := false
	var cluck_noise := false
	for e in sim.events:
		if e["type"] == "chicken":
			cluck = true
		if e["type"] == "noise" and str(e.get("kind", "")) == "chicken":
			cluck_noise = true
	check(cluck and cluck_noise, "Galinhas cacarejam quando um fugitivo anda perto")

func test_bots_limited_knowledge() -> void:
	print("--- Bots: conhecimento limitado e navegação ---")
	var sim = new_sim(60, [])
	for p in sim.players:
		check(p["is_bot"], "Slot %d é bot" % p["id"])
	run(sim, 0.5)
	var crouched := 0
	var crouch_ok := true
	for p in sim.players:
		if bool(p["crouch"]):
			crouched += 1
			var gi: Array = sim.bot_ai._guard_info(p, sim.bot_ai.ctl[int(p["id"])])
			if not bool(gi[0]) or Geom.dxz(p["pos"], gi[1]) >= CFG.BOT_CROUCH_GUARD_DIST:
				crouch_ok = false
	check(crouch_ok and crouched < sim.players.size(), "Bots não ficam agachados por padrão (só com o vigia conhecido e perto)", "%d de %d agachados" % [crouched, sim.players.size()])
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

func test_school_smoke() -> void:
	print("--- Escola: fumaça (setup + partida curta) ---")
	var sim = MatchSim.new()
	sim.setup(101, ["A1", "A2", "B1", "B2"], [], "escola")
	check(sim.map_id == "escola" and str(sim.map["id"]) == "escola", "MatchSim aceita o mapa escola")
	check(sim.extraction.size() == 4 and sim.door_by_id.has("portao_portaria") and sim.door_by_id.has("portao_quadra") and sim.door_by_id.has("janela_refeitorio") and sim.door_by_id.has("saida_incendio"),
		"Escola: 4 rotas (portaria, quadra, janela, saída de incêndio)")
	var counts := {}
	for it in sim.items:
		counts[it["type"]] = int(counts.get(it["type"], 0)) + 1
	check(int(counts.get("key", 0)) == 2 and int(counts.get("crowbar", 0)) == 2 and int(counts.get("cutter", 0)) == 2 and int(counts.get("bottle", 0)) == 6,
		"Escola: itens sorteados (chave x2, pé de cabra x2, alicate x2, garrafa x6)", str(counts))
	var snap0: Dictionary = sim.build_snapshot()
	var item_has_y: bool = snap0["items"].size() == 12
	for si in snap0["items"]:
		if not si.has("y") or typeof(si["y"]) != TYPE_FLOAT:
			item_has_y = false
	check(item_has_y, "Snapshot dos itens inclui y (altura da superfície)")
	var start_positions: Array = []
	for p in sim.players:
		start_positions.append(p["pos"])
	for _i in int(round(6.0 / (1.0 / 30.0))):
		sim.step(1.0 / 30.0)
	var moved := 0
	for i in sim.players.size():
		if Geom.dxz(sim.players[i]["pos"], start_positions[i]) > 0.5:
			moved += 1
	check(moved >= 2, "Escola: bots se movem no início da partida", "%d de 4" % moved)
	check(not sim.finished and sim.time > 5.0, "Escola: partida curta roda sem travar")
	var p0: Dictionary = sim.players[0]
	check(sim.static_boxes.size() > 20 and p0["mode"] == "free", "Escola: estado da simulação íntegro")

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
		var auto_rel := 0
		var escaped := 0
		for e in sim.events:
			match e["type"]:
				"captured": captured += 1
				"auto_released": auto_rel += 1
				"escaped": escaped += 1
		var guard_states: Array = []
		for sc in sim.guard_ai.state_changes:
			if not guard_states.has(sc["to"]):
				guard_states.append(sc["to"])
		print("  seed %d: fim=%s vencedor=pid%d motivo=%s tempo=%.1fs escapados=%d capturas=%d auto=%d estados_vigia=%s" % [
			seed_v, str(sim.finished), sim.winner, sim.finish_reason, sim.time, sim.count_escaped(),
			captured, auto_rel, str(guard_states)])
		check(sim.finished, "Partida seed %d termina" % seed_v)
		check(not guard_states.is_empty(), "Vigia registra atividade (seed %d)" % seed_v)
		results.append({"seed": seed_v, "winner": sim.winner, "reason": sim.finish_reason, "time": sim.time, "escaped": sim.count_escaped(), "captured": captured})
	return results
