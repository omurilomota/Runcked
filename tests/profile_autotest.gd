extends SceneTree
## Autoteste headless do perfil do jogador (v1.0.0: Mochilas & Moedas).
## - Catálogo de 5 mochilas, moedas, compra, equipar e duração da partida.
## - Persistência em user://profile_test.cfg e saneamento de arquivo inválido.
## Uso: godot --headless --path . --script res://tests/profile_autotest.gd

const Profile = preload("res://scripts/autoload/profile.gd")

const TEST_CFG := "user://profile_test.cfg"

var passed := 0
var failed := 0
var failures: Array = []

func _initialize() -> void:
	var t0 := Time.get_ticks_msec()
	_remove_test_cfg()
	test_catalog()
	test_coins()
	test_buy()
	test_equip()
	test_match_minutes()
	test_persist()
	test_sanitize()
	_remove_test_cfg()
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

func _remove_test_cfg() -> void:
	if FileAccess.file_exists(TEST_CFG):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_CFG))

func _fresh():
	_remove_test_cfg()
	var p = Profile.new()
	p.save_path = TEST_CFG
	return p

# ---------------------------------------------------------------------------
# Catálogo
# ---------------------------------------------------------------------------

func test_catalog() -> void:
	print("--- Catálogo de mochilas ---")
	var p = _fresh()
	check(Profile.PACKS.size() == 5, "catálogo tem 5 mochilas", str(Profile.PACKS.size()))
	var ids_ok := true
	var fields_ok := true
	var prices_ok := true
	var free_count := 0
	for pack in Profile.PACKS:
		if not pack is Dictionary:
			fields_ok = false
			continue
		for k in ["id", "name", "price", "color", "blurb"]:
			if not pack.has(k):
				fields_ok = false
		if not pack.has("id") or str(pack.get("id", "")) == "":
			ids_ok = false
		var price := int(pack.get("price", -1))
		if price == 0:
			free_count += 1
		elif price < 0:
			prices_ok = false
		if str(pack.get("blurb", "")).strip_edges() == "":
			fields_ok = false
	check(ids_ok, "todo pack tem id")
	check(fields_ok, "todo pack tem id/name/price/color/blurb preenchidos")
	check(free_count == 1 and int(Profile.PACKS[0]["price"]) == 0, "só o primeiro pack é grátis")
	check(prices_ok, "preços dos demais packs são positivos")
	check(str(Profile.PACKS[0]["id"]) == "pack_escolar", "pack padrão é pack_escolar")
	check(p.pack_info("pack_escolar").get("name", "") == "Mochila Escolar", "pack_info devolve nome do pack")
	check(p.pack_info("nao_existe").is_empty(), "pack_info desconhecido devolve {}")
	check(p.owned == ["pack_escolar"] and p.equipped == "pack_escolar", "perfil novo começa com o pack escolar")
	check(p.coins == 0, "perfil novo começa com 0 moedas")
	check(p.match_minutes == 8, "perfil novo começa com partida de 8 minutos")
	check(p.is_owned("pack_escolar") and not p.is_owned("pack_neon"), "is_owned reflete o perfil novo")
	check(p.equipped_color() == Color(0.94, 0.69, 0.20), "equipped_color do pack padrão")
	p.free()

# ---------------------------------------------------------------------------
# Moedas
# ---------------------------------------------------------------------------

func test_coins() -> void:
	print("--- Moedas ---")
	var p = _fresh()
	var emits := [0]
	p.changed.connect(func(): emits[0] += 1)
	p.add_coins(0)
	p.add_coins(-30)
	check(p.coins == 0, "add_coins ignora n <= 0")
	check(emits[0] == 0, "add_coins inválido não emite changed")
	p.add_coins(120)
	check(p.coins == 120, "add_coins soma moedas")
	check(emits[0] == 1, "add_coins emite changed")
	p.add_coins(80)
	check(p.coins == 200, "add_coins acumula")
	check(p.can_afford("pack_noturna") and p.can_afford("pack_pronto_socorro"), "can_afford com moedas suficientes")
	check(not p.can_afford("pack_tatica"), "can_afford falso sem moedas suficientes")
	check(not p.can_afford("nao_existe"), "can_afford falso para pack desconhecido")
	p.free()

# ---------------------------------------------------------------------------
# Compra
# ---------------------------------------------------------------------------

func test_buy() -> void:
	print("--- Compra ---")
	var p = _fresh()
	check(not p.buy("pack_noturna"), "comprar sem moedas falha")
	check(not p.is_owned("pack_noturna") and p.coins == 0, "compra falha não altera nada")
	check(not p.buy("nao_existe"), "comprar pack desconhecido falha")
	check(not p.buy("pack_escolar"), "comprar pack já possuído falha")
	p.add_coins(150)
	check(p.buy("pack_noturna"), "comprar com moedas suficientes funciona")
	check(p.is_owned("pack_noturna") and p.equipped == "pack_noturna", "compra já equipa o pack")
	check(p.coins == 30, "compra desconta o preço", str(p.coins))
	check(p.equipped_color() == Color(0.42, 0.56, 0.72), "equipped_color acompanha o pack comprado")
	check(not p.buy("pack_noturna"), "comprar de novo falha")
	check(p.coins == 30, "compra duplicada não desconta")
	check(not p.buy("pack_pronto_socorro"), "sem moedas para o próximo pack falha")
	p.free()

# ---------------------------------------------------------------------------
# Equipar
# ---------------------------------------------------------------------------

func test_equip() -> void:
	print("--- Equipar ---")
	var p = _fresh()
	check(not p.equip("pack_tatica"), "equipar pack não possuído falha")
	check(not p.equip("nao_existe"), "equipar pack desconhecido falha")
	check(p.equipped == "pack_escolar", "equip falho não troca o equipado")
	p.add_coins(120)
	p.buy("pack_noturna")
	check(p.equip("pack_escolar"), "equipar pack possuído funciona")
	check(p.equipped == "pack_escolar", "equipped volta ao pack escolar")
	check(p.equip("pack_noturna"), "reequipar pack comprado funciona")
	check(p.equipped == "pack_noturna", "equipped muda para o pack noturno")
	check(p.owned.size() == 2, "equipar não altera owned")
	p.free()

# ---------------------------------------------------------------------------
# Duração da partida
# ---------------------------------------------------------------------------

func test_match_minutes() -> void:
	print("--- Duração da partida ---")
	var p = _fresh()
	p.set_match_minutes(6)
	check(p.match_minutes == 6, "aceita 6 minutos")
	p.set_match_minutes(10)
	check(p.match_minutes == 10, "aceita 10 minutos")
	p.set_match_minutes(8)
	check(p.match_minutes == 8, "aceita 8 minutos")
	p.set_match_minutes(99)
	p.set_match_minutes(0)
	check(p.match_minutes == 8, "ignora valor inválido")
	p.free()

# ---------------------------------------------------------------------------
# Persistência
# ---------------------------------------------------------------------------

func test_persist() -> void:
	print("--- Persistência ---")
	var p = _fresh()
	p.add_coins(400)
	p.buy("pack_tatica")
	p.set_match_minutes(10)
	check(FileAccess.file_exists(TEST_CFG), "save_profile grava o arquivo")
	var q = Profile.new()
	q.save_path = TEST_CFG
	q.load_profile()
	check(q.coins == 100, "moedas persistem", str(q.coins))
	check(q.is_owned("pack_escolar") and q.is_owned("pack_tatica") and q.owned.size() == 2, "packs possuídos persistem", str(q.owned))
	check(q.equipped == "pack_tatica", "pack equipado persiste", q.equipped)
	check(q.match_minutes == 10, "duração da partida persiste", str(q.match_minutes))
	var cfg := ConfigFile.new()
	check(cfg.load(TEST_CFG) == OK and cfg.has_section("profile"), "arquivo tem a seção [profile]")
	check(int(cfg.get_value("profile", "coins", -1)) == 100, "chave coins na seção [profile]")
	p.free()
	q.free()

# ---------------------------------------------------------------------------
# Saneamento de arquivo inválido
# ---------------------------------------------------------------------------

func test_sanitize() -> void:
	print("--- Saneamento de arquivo inválido ---")
	_remove_test_cfg()
	var cfg := ConfigFile.new()
	cfg.set_value("profile", "coins", -50)
	cfg.set_value("profile", "owned", ["pack_escolar", "pack_estranho", "pack_neon", "pack_neon"])
	cfg.set_value("profile", "equipped", "pack_tatica")
	cfg.set_value("profile", "match_minutes", 99)
	cfg.save(TEST_CFG)
	var p = Profile.new()
	p.save_path = TEST_CFG
	p.load_profile()
	check(p.coins == 0, "coins negativo vira 0", str(p.coins))
	check(p.owned == ["pack_escolar", "pack_neon"], "ids desconhecidos e duplicados saem de owned", str(p.owned))
	check(p.equipped == "pack_escolar", "equipped fora de owned volta ao primeiro pack", p.equipped)
	check(p.match_minutes == 8, "minutos inválidos voltam a 8", str(p.match_minutes))
	p.free()

	# Equipado válido fora de owned: cai para o primeiro pack possuído.
	cfg = ConfigFile.new()
	cfg.set_value("profile", "owned", ["pack_neon"])
	cfg.set_value("profile", "equipped", "pack_escolar")
	cfg.save(TEST_CFG)
	var q = Profile.new()
	q.save_path = TEST_CFG
	q.load_profile()
	check(q.equipped == "pack_neon", "equipped cai para o primeiro pack de owned", q.equipped)
	check(q.coins == 0 and q.match_minutes == 8, "chaves ausentes usam os padrões")
	q.free()

	# Owned só com ids desconhecidos: volta ao pack padrão.
	cfg = ConfigFile.new()
	cfg.set_value("profile", "owned", ["pack_fantasma", 42])
	cfg.save(TEST_CFG)
	var r = Profile.new()
	r.save_path = TEST_CFG
	r.load_profile()
	check(r.owned == ["pack_escolar"] and r.equipped == "pack_escolar", "owned sem ids válidos volta ao pack escolar", str(r.owned))
	r.free()

	# Arquivo corrompido: não quebra e usa os padrões.
	_remove_test_cfg()
	var f := FileAccess.open(TEST_CFG, FileAccess.WRITE)
	f.store_string("isto nao e um cfg {{{ [profile\n")
	f.close()
	var c = Profile.new()
	c.save_path = TEST_CFG
	c.load_profile()
	check(c.coins == 0 and c.owned == ["pack_escolar"] and c.equipped == "pack_escolar" and c.match_minutes == 8, "arquivo corrompido cai nos padrões")
	# Save continua funcionando por cima do arquivo corrompido.
	c.add_coins(10)
	var d = Profile.new()
	d.save_path = TEST_CFG
	d.load_profile()
	check(d.coins == 10, "save por cima de arquivo corrompido funciona", str(d.coins))
	c.free()
	d.free()

	# Arquivo ausente: padrões sem erro.
	_remove_test_cfg()
	var e = Profile.new()
	e.save_path = TEST_CFG
	e.load_profile()
	check(e.coins == 0 and e.owned == ["pack_escolar"] and e.equipped == "pack_escolar" and e.match_minutes == 8, "arquivo ausente usa os padrões")
	e.free()
