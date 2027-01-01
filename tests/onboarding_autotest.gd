extends SceneTree
## Autoteste headless do onboarding (v0.4.1).
## - Conduz a TutorialSession pelos 5 objetivos (sem atalhos de teletransporte).
## - Verifica que cada dica de primeira vez aparece uma única vez e que os
##   flags persistem via Settings save/load.
## - Usa um perfil temporário (user://onboarding_test.cfg) e o remove no fim,
##   sem sujar as configurações da máquina.
## Uso: godot --headless --path . --script res://tests/onboarding_autotest.gd

const TutorialSession = preload("res://scripts/net/tutorial_session.gd")
const OfflineSession = preload("res://scripts/net/offline_session.gd")
const Geom = preload("res://scripts/core/geom.gd")
const CFG = preload("res://scripts/autoload/game_config.gd")

const TEST_CFG := "user://onboarding_test.cfg"
const DT := 1.0 / 60.0
const TIP_IDS := ["item", "locked", "alarm", "stamina", "hideout", "bottle"]

var passed := 0
var failed := 0
var failures: Array = []

func _initialize() -> void:
	var t0 := Time.get_ticks_msec()
	test_tutorial_flow()
	test_tips_once_and_persist()
	test_map_default_e_treino()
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
# Treino guiado
# ---------------------------------------------------------------------------

func _walk_to(sess, target: Vector3, tol: float, max_seconds: float) -> bool:
	var t := 0.0
	while t < max_seconds:
		var p: Dictionary = sess.sim.players[0]
		var pos: Vector3 = p["pos"]
		if Geom.dxz2(pos.x, pos.z, target.x, target.z) <= tol:
			sess.step_offline(DT, {"move": Vector2.ZERO, "yaw": float(p["yaw"])})
			return true
		var yaw := atan2(-(target.x - pos.x), -(target.z - pos.z))
		sess.step_offline(DT, {"move": Vector2(0.0, 1.0), "yaw": yaw})
		t += DT
	return false

func test_map_default_e_treino() -> void:
	print("--- Mapa padrão e treino na escola ---")
	var S = root.get_node("Settings")
	var real_path: String = str(S.settings_path)
	var real_map: String = str(S.map_id)
	var cfg_abs := ProjectSettings.globalize_path(TEST_CFG)
	if FileAccess.file_exists(TEST_CFG):
		DirAccess.remove_absolute(cfg_abs)
	S.settings_path = TEST_CFG
	S.map_id = "escola"
	S.save_settings()
	S.map_id = "bairro"
	S.load_settings()
	check(str(S.map_id) == "escola", "map_id persiste em user://settings.cfg (padrão escola)")
	S.map_id = "nao_existe"
	S.save_settings()
	S.map_id = "escola"
	S.load_settings()
	check(str(S.map_id) == "escola", "map_id desconhecido cai no mapa padrão")
	S.settings_path = real_path
	S.map_id = real_map
	if FileAccess.file_exists(TEST_CFG):
		DirAccess.remove_absolute(cfg_abs)
	var sess = TutorialSession.new(11, "Teste")
	check(str(sess.sim.map.get("id", "")) == "escola", "treino roda na Escola Municipal")
	check(str(sess.route_door) != "", "treino encontra a rota de chave do mapa")
	check(str(sess.route_name) == "Portão da Portaria", "passo 3 cita o Portão da Portaria", str(sess.route_name))

func _idle(sess, seconds: float) -> void:
	var n := int(round(seconds / DT))
	for _i in n:
		sess.step_offline(DT, {"move": Vector2.ZERO, "yaw": float(sess.sim.players[0]["yaw"])})

## Segura E (interact) por até max_seconds e devolve quanto tempo levou até cond() virar true.
func _hold_interact(sess, max_seconds: float, cond: Callable) -> float:
	var t0 := float(sess.sim.time)
	var n := int(ceil(max_seconds / DT))
	for _i in n:
		sess.step_offline(DT, {"move": Vector2.ZERO, "yaw": float(sess.sim.players[0]["yaw"]), "interact": true})
		if cond.call():
			return float(sess.sim.time) - t0
	return -1.0

func test_tutorial_flow() -> void:
	print("--- Treino guiado: 5 ou 6 objetivos ---")
	var sess = TutorialSession.new(4242, "Teste")
	var total: int = int(sess.total_steps)
	check(sess.is_tutorial(), "sessão se identifica como treino")
	check(sess.sim.players.size() == 1, "treino sem bots (só o jogador local)")
	var snap0: Dictionary = sess.snapshot()
	check(snap0["players"].size() == 1, "snapshot traz só o jogador")
	check(int(sess.objective_info()["step"]) == 1 and int(sess.objective_info()["total"]) == total, "começa no passo 1 de %d" % total)
	check(total == (6 if bool(sess.has_breaker) else 5), "total de passos acompanha o quadro de energia", "has_breaker=%s total=%d" % [str(sess.has_breaker), total])
	var mk0: Dictionary = sess.marker_info()
	check(bool(mk0["valid"]), "marcador do passo 1 ativo")
	var has_key := false
	for it in sess.sim.items:
		if it["type"] == "key" and bool(it["available"]):
			has_key = true
	check(has_key, "chave do treino disponível no mundo")
	var start_pos: Vector3 = sess.sim.players[0]["pos"]
	var m0: Vector3 = mk0["pos"]
	var d0 := Geom.dxz2(start_pos.x, start_pos.z, m0.x, m0.z)
	check(d0 >= 2.0 and d0 <= 7.0, "marcador fica a alguns metros do início", "dist=%.2f" % d0)

	# (1) Andar até o marcador
	var ok1 := _walk_to(sess, m0, 0.6, 8.0)
	check(ok1, "alcança o marcador andando (WASD)")
	check(int(sess.objective_info()["step"]) == 2, "passo 1 concluído -> passo 2 (pegar a chave)")

	# (2) Pegar a chave
	var mk1: Dictionary = sess.marker_info()
	check(bool(mk1["valid"]), "marcador aponta para a chave")
	var ok2 := _walk_to(sess, mk1["pos"], 1.0, 8.0)
	check(ok2, "chega perto da chave")
	sess.action("interact")
	var p0: Dictionary = sess.sim.players[0]
	check((p0["inv"] as Array).has("key"), "E pega a chave (inventário)")

	if bool(sess.has_breaker):
		# (2b) Desligar o quadro de energia (segurar E ~3,5 s)
		var ob2: Dictionary = sess.objective_info()
		check(int(ob2["step"]) == 3 and str(ob2["title"]).to_lower().contains("quadro"), "passo 3: desligar o quadro de energia", str(ob2["title"]))
		check(str(ob2["body"]).contains("3,5"), "texto do quadro cita 3,5 s", str(ob2["body"]))
		var mk_b: Dictionary = sess.marker_info()
		check(bool(mk_b["valid"]), "marcador aponta para o quadro de energia")
		var ok_b := _walk_to(sess, mk_b["pos"], 1.2, 8.0)
		check(ok_b, "chega ao quadro de energia")
		var breaker_off := func(): return bool(sess._breaker_off())
		var hold_b := _hold_interact(sess, 5.5, breaker_off)
		check(hold_b >= 3.0 and hold_b <= 4.6, "segurar E por ~3,5 s desliga o quadro", "t=%.2f" % hold_b)
		check(int(sess.objective_info()["step"]) == 4, "passo 3 concluído -> passo 4 (reivindicar)")
	else:
		check(int(sess.objective_info()["step"]) == 3, "passo 2 concluído -> passo 3 (reivindicar)")

	# (3) Selecionar a chave e segurar E no Portão da Portaria
	var mk2: Dictionary = sess.marker_info()
	check(bool(mk2["valid"]), "marcador aponta para o Portão da Portaria")
	var ok3 := _walk_to(sess, mk2["pos"], 0.6, 8.0)
	check(ok3, "chega ao Portão da Portaria")
	sess.action("select", 0)
	var route_door: String = str(sess.route_door)
	var me_snap: Dictionary = sess.snapshot()["players"][0]
	var hold_key := maxf(1.8, float(CFG.TOOL_HOLD_KEY))
	if me_snap.has("chan"):
		var claimed := func(): return sess.sim.route_claim_pid(route_door) == 0
		var hold_t := _hold_interact(sess, hold_key + 1.2, claimed)
		check(hold_t >= hold_key - 0.3 and hold_t <= hold_key + 0.6, "segurar E por ~%s s destranca a rota" % str(hold_key).replace(".", ","), "t=%.2f" % hold_t)
	else:
		# Ramo ainda sem o canal de segurar E: mantém o fluxo antigo do sim.
		sess.action("use", {"pitch": 0.0})
	check(sess.sim.route_claim_pid(route_door) == 0, "chave + E destranca e reivindica a rota")
	var dossie: Dictionary = {}
	for d in sess.snapshot()["doors"]:
		if str(d["id"]) == route_door:
			dossie = d
	check(bool(dossie.get("open", false)), "portão da rota abre após reivindicar")
	var extract_n := int(sess.objective_info()["step"])
	check(extract_n == total - 1, "rota reivindicada -> passo de extração (%d)" % (total - 1), "step=%d" % extract_n)

	# (4) Segurar a extração (4 s no sim antigo, 6 s com a regra Fuga Suada)
	var ok4 := _walk_to(sess, sess.extract_pos, 0.4, 6.0)
	check(ok4, "entra na área de extração")
	var t_hold := float(sess.sim.time)
	var hold_s := -1.0
	for i in int(ceil(9.0 / DT)):
		sess.step_offline(DT, {"move": Vector2.ZERO, "yaw": float(sess.sim.players[0]["yaw"])})
		if str(sess.sim.players[0]["mode"]) == "escaped":
			hold_s = float(sess.sim.time) - t_hold
			break
	check(hold_s >= 3.8 and hold_s <= 6.4, "extração segura 6 s e escapa", "t=%.2f" % hold_s)
	var snap1: Dictionary = sess.snapshot()
	check(bool(snap1["finished"]) and int(snap1["winner"]) == 0, "treino termina com a extração do jogador")
	var obj5: Dictionary = sess.objective_info()
	check(int(obj5["step"]) == total and str(obj5["title"]) == "Dicas opcionais", "último passo: dicas opcionais")
	check(sess.recap().size() >= 3, "recap traz as dicas finais")
	check(not bool(sess.marker_info()["valid"]), "marcador some no recap")

	# (5) Continuar na escola (pós-recap)
	check(sess.continue_after_finish(), "continuar após o recap")
	check(str(sess.sim.players[0]["mode"]) == "free" and not sess.sim.finished, "jogador volta a explorar livremente")
	var before: Vector3 = sess.sim.players[0]["pos"]
	# Volta pelo vão da portaria até o corredor (sempre livre na escola).
	_walk_to(sess, Vector3(0.0, 0.0, 3.0), 0.6, 5.0)
	var after: Vector3 = sess.sim.players[0]["pos"]
	check(Geom.dxz2(before.x, before.z, after.x, after.z) > 1.0, "movimento funciona depois do recap")

	# Vigia passivo: mesmo perto e com alarme, nunca persegue nem captura
	_idle(sess, 2.0)
	check(str(sess.sim.guard["state"]) == "patrol", "vigia do treino fica passivo")
	check(str(sess.sim.players[0]["mode"]) == "free", "jogador não é capturado no treino")

	# Sessão normal continua com 4 jogadores e guarda ativa (não regrediu)
	var normal = OfflineSession.new(7, "Normal")
	check(normal.sim.players.size() == 4, "OfflineSession normal mantém 4 jogadores")

# ---------------------------------------------------------------------------
# Dicas de primeira vez + persistência
# ---------------------------------------------------------------------------

func test_tips_once_and_persist() -> void:
	print("--- Dicas de primeira vez, HUD e persistência ---")
	var S = root.get_node("Settings")
	var real_path: String = str(S.settings_path)
	var real_done: bool = bool(S.tutorial_done)
	var real_tips: Dictionary = S.tips_seen.duplicate()
	var cfg_abs := ProjectSettings.globalize_path(TEST_CFG)
	if FileAccess.file_exists(TEST_CFG):
		DirAccess.remove_absolute(cfg_abs)
	S.settings_path = TEST_CFG
	S.tutorial_done = false
	S.tips_seen = {}
	S.save_settings()
	S.tutorial_done = true
	S.tips_seen = {"stale": true}
	S.load_settings()
	check(S.tutorial_done == false, "load restaura tutorial_done=false do perfil de teste")
	check(not S.has_tip("stale"), "load descarta dicas ausentes no arquivo")

	for id in TIP_IDS:
		var first: bool = S.claim_tip(id)
		var second: bool = S.claim_tip(id)
		check(first and not second, "dica '%s' aparece só uma vez" % id)

	# Zera a memória e recarrega do disco: os flags precisam persistir.
	S.tips_seen = {}
	S.tutorial_done = false
	S.load_settings()
	var all_persisted := true
	for id in TIP_IDS:
		if not S.has_tip(id):
			all_persisted = false
	check(all_persisted, "tips_seen persiste após save/load")
	check(not S.claim_tip("item"), "dica já vista não reaparece depois do load")

	S.tutorial_done = false
	S.save_settings()
	S.mark_tutorial_done()
	S.tutorial_done = false
	S.load_settings()
	check(S.tutorial_done == true, "tutorial_done persiste após save/load")

	# Textos das dicas (fonte única: Settings.TIP_TEXTS)
	var texts_ok: bool = S.TIP_TEXTS.size() == TIP_IDS.size()
	for id in TIP_IDS:
		if str(S.TIP_TEXTS.get(id, "")).strip_edges() == "":
			texts_ok = false
	check(texts_ok, "as 6 dicas de primeira vez têm texto curto definido")

	# Restaura o perfil real e remove o arquivo temporário.
	S.settings_path = real_path
	S.tutorial_done = real_done
	S.tips_seen = real_tips
	if FileAccess.file_exists(TEST_CFG):
		DirAccess.remove_absolute(cfg_abs)
	check(not FileAccess.file_exists(TEST_CFG), "perfil temporário removido")
