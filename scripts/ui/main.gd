extends Node
## Cena principal: menu (Jogar agora, Jogar com amigos, Como jogar, Como
## hospedar, Configurações) e modo servidor dedicado (`--server` ou feature
## `dedicated_server`).

const CFG = preload("res://scripts/autoload/game_config.gd")
const Ui = preload("res://scripts/ui/ui_theme.gd")
const OfflineSession = preload("res://scripts/net/offline_session.gd")
const OnlineSession = preload("res://scripts/net/online_session.gd")
const DedicatedServer = preload("res://scripts/net/dedicated_server.gd")
const GameViewScript = preload("res://scripts/ui/game_view.gd")

var ui_layer: CanvasLayer
var screen_root: Control
var _game_view: Node = null

func _ready() -> void:
	if _is_server_mode():
		_start_dedicated_server()
		return
	_build_menu_ui()
	_show_main()

# ---------------------------------------------------------------------------
# Modo servidor dedicado (headless)
# ---------------------------------------------------------------------------

func _is_server_mode() -> bool:
	if OS.has_feature("dedicated_server"):
		return true
	for a in OS.get_cmdline_user_args():
		if a == "--server":
			return true
	return false

func _env_bool(name: String, default_value: bool) -> bool:
	var v := OS.get_environment(name).strip_edges().to_lower()
	if v == "":
		return default_value
	return v in ["1", "true", "yes", "on", "sim"]

func _start_dedicated_server() -> void:
	var pwd := OS.get_environment("FUGA_PASSWORD")
	var pwd_file := OS.get_environment("FUGA_PASSWORD_FILE").strip_edges()
	if pwd == "" and pwd_file != "":
		if FileAccess.file_exists(pwd_file):
			var f := FileAccess.open(pwd_file, FileAccess.READ)
			if f != null:
				pwd = f.get_as_text().strip_edges()
				f.close()
		else:
			printerr("[FUGA] AVISO: FUGA_PASSWORD_FILE aponta para um arquivo inexistente (%s)." % pwd_file)
	var port := int(CFG.NET_DEFAULT_PORT)
	var port_env := OS.get_environment("FUGA_PORT").strip_edges()
	if port_env != "":
		if port_env.is_valid_int():
			port = clampi(int(port_env), 1, 65535)
		else:
			printerr("[FUGA] AVISO: FUGA_PORT inválido ('%s'); usando %d." % [port_env, port])
	var bind_addr := OS.get_environment("FUGA_BIND").strip_edges()
	if bind_addr == "":
		bind_addr = "*"
	var autostart := _env_bool("FUGA_AUTOSTART", false)
	var delay := 8.0
	var delay_env := OS.get_environment("FUGA_START_DELAY").strip_edges()
	if delay_env != "" and delay_env.is_valid_float():
		delay = clampf(float(delay_env), 2.0, 600.0)
	var srv := DedicatedServer.new()
	srv.name = "Net"
	srv.configure({
		"port": port,
		"bind": bind_addr,
		"password_hash": pwd.sha256_text() if pwd != "" else "",
		"autostart": autostart,
		"autostart_delay": delay,
	})
	get_tree().root.add_child.call_deferred(srv)

# ---------------------------------------------------------------------------
# Estrutura da UI de menus
# ---------------------------------------------------------------------------

func _build_menu_ui() -> void:
	ui_layer = CanvasLayer.new()
	ui_layer.name = "MenuLayer"
	ui_layer.layer = 5
	add_child(ui_layer)
	var bg := ColorRect.new()
	bg.color = Ui.COL_BG
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_layer.add_child(bg)
	screen_root = Control.new()
	screen_root.name = "Screens"
	screen_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen_root.theme = Ui.make_theme()
	ui_layer.add_child(screen_root)

func _clear_screen() -> void:
	if screen_root == null:
		return
	for c in screen_root.get_children():
		screen_root.remove_child(c)
		c.queue_free()

func _new_screen(scroll: bool = false, panel_w: float = 720.0, scroll_h: float = 560.0) -> VBoxContainer:
	_clear_screen()
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 18)
	margin.add_theme_constant_override("margin_bottom", 18)
	screen_root.add_child(margin)
	var center := CenterContainer.new()
	margin.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(panel_w, 0)
	center.add_child(panel)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 12)
	if scroll:
		var sc := ScrollContainer.new()
		sc.custom_minimum_size = Vector2(panel_w - 36, scroll_h)
		sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		panel.add_child(sc)
		body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sc.add_child(body)
	else:
		panel.add_child(body)
	return body

func _text(text_value: String, size: int = 16, color: Color = Ui.COL_TEXT, wrap_w: float = 0.0) -> Label:
	var l := Ui.label(text_value, size, color)
	if wrap_w > 0.0:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(wrap_w, 0)
	return l

func _spacer(h: float = 4.0) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	return c

func _capture_mouse_off() -> void:
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

# ---------------------------------------------------------------------------
# Menu principal
# ---------------------------------------------------------------------------

func _show_main() -> void:
	_capture_mouse_off()
	var v := _new_screen(false, 760.0)
	v.add_theme_constant_override("separation", 12)
	if ResourceLoader.exists("res://assets/icons/logo.svg"):
		var logo := TextureRect.new()
		logo.texture = load("res://assets/icons/logo.svg")
		logo.custom_minimum_size = Vector2(132, 132)
		logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		logo.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(logo)
	var title := Ui.title_label("FUGA", 104, Ui.COL_ACCENT)
	v.add_child(title)
	var sub := Ui.label("Furtividade · sabotagem · fuga competitiva", 20, Ui.COL_MUTED)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(sub)
	var desc := _text("Quatro fugitivos. Um bairro abandonado. Um vigia que não é de ninguém.\nEncontre ferramentas, abra uma rota e escape antes de todos.", 16, Ui.COL_TEXT, 600.0)
	desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(desc)
	v.add_child(_spacer(8.0))
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	col.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(col)

	var b_play := Ui.button("Jogar agora", 420.0, 54.0)
	b_play.add_theme_font_size_override("font_size", 22)
	b_play.pressed.connect(_on_play_now)
	col.add_child(b_play)

	var b_friends := Ui.button("Jogar com amigos", 420.0, 46.0)
	b_friends.pressed.connect(_show_join)
	col.add_child(b_friends)

	var b_how := Ui.button("Como jogar", 420.0, 46.0)
	b_how.pressed.connect(_show_how)
	col.add_child(b_how)

	var b_host := Ui.button("Como hospedar uma partida", 420.0, 46.0)
	b_host.pressed.connect(_show_hosting)
	col.add_child(b_host)

	var b_cfg := Ui.button("Configurações", 420.0, 46.0)
	b_cfg.pressed.connect(_show_settings)
	col.add_child(b_cfg)

	if not OS.has_feature("web"):
		var b_quit := Ui.button("Sair", 420.0, 40.0)
		b_quit.pressed.connect(func(): get_tree().quit())
		col.add_child(b_quit)

	v.add_child(_spacer(6.0))
	var foot := Ui.label("Protótipo v0.2 · partida individual: você + 3 bots rivais + vigia", 13, Ui.COL_MUTED)
	foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(foot)
	b_play.grab_focus.call_deferred()

# ---------------------------------------------------------------------------
# Jogar agora (offline)
# ---------------------------------------------------------------------------

func _on_play_now() -> void:
	var pname: String = str(Settings.player_name).strip_edges()
	if pname == "":
		pname = "Você"
	var seed_v := (int(Time.get_ticks_usec()) % 1000000) + 1
	var session = OfflineSession.new(seed_v, pname)
	_start_game(session, false)

func _start_game(session, online: bool) -> void:
	if ui_layer != null:
		ui_layer.visible = false
	_capture_mouse_off()
	var gv := GameViewScript.new()
	gv.name = "GameView"
	gv.session = session
	gv.is_online = online
	gv.local_name = str(Settings.player_name)
	gv.exit_to_menu.connect(_on_game_exit.bind(gv))
	add_child(gv)
	_game_view = gv

func _on_game_exit(gv: Node) -> void:
	if gv != null:
		gv.queue_free()
	_game_view = null
	if ui_layer != null:
		ui_layer.visible = true
	_show_main()

# ---------------------------------------------------------------------------
# Jogar com amigos (online)
# ---------------------------------------------------------------------------

func _normalize_url(raw: String) -> String:
	var s := raw.strip_edges()
	if s == "":
		return ""
	var low := s.to_lower()
	if low.begins_with("https://"):
		s = "wss://" + s.substr(8)
	elif low.begins_with("http://"):
		s = "ws://" + s.substr(7)
	elif not low.begins_with("ws://") and not low.begins_with("wss://"):
		s = "ws://" + s
	return s

func _show_join() -> void:
	var v := _new_screen(false, 760.0)
	v.add_child(Ui.title_label("JOGAR COM AMIGOS", 44, Ui.COL_ACCENT))
	v.add_child(_text("Um amigo (ou você) precisa hospedar o servidor em uma VPS simples. Quem hospeda compartilha o endereço e a senha; todos entram por aqui, direto no navegador — ninguém precisa instalar o jogo. As vagas que sobrarem são completadas por bots.", 16, Ui.COL_MUTED, 640.0))
	v.add_child(_spacer(4.0))

	var row_name := HBoxContainer.new()
	row_name.add_theme_constant_override("separation", 10)
	var l_name := Ui.label("Seu nome", 16, Ui.COL_TEXT)
	l_name.custom_minimum_size = Vector2(170, 0)
	row_name.add_child(l_name)
	var e_name := LineEdit.new()
	e_name.text = str(Settings.player_name)
	e_name.max_length = 16
	e_name.placeholder_text = "Fugitivo"
	e_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row_name.add_child(e_name)
	v.add_child(row_name)

	var row_url := HBoxContainer.new()
	row_url.add_theme_constant_override("separation", 10)
	var l_url := Ui.label("Endereço", 16, Ui.COL_TEXT)
	l_url.custom_minimum_size = Vector2(170, 0)
	row_url.add_child(l_url)
	var e_url := LineEdit.new()
	e_url.placeholder_text = "wss://jogo.seudominio.com  ou  localhost:9000"
	e_url.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row_url.add_child(e_url)
	v.add_child(row_url)

	var row_pw := HBoxContainer.new()
	row_pw.add_theme_constant_override("separation", 10)
	var l_pw := Ui.label("Senha da sala", 16, Ui.COL_TEXT)
	l_pw.custom_minimum_size = Vector2(170, 0)
	row_pw.add_child(l_pw)
	var e_pw := LineEdit.new()
	e_pw.secret = true
	e_pw.placeholder_text = "senha combinada com o anfitrião"
	e_pw.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row_pw.add_child(e_pw)
	v.add_child(row_pw)

	var hint := _text("Dica: em páginas HTTPS (o jogo no navegador) use wss://. Em teste local use localhost:9000 com o servidor em ws://.", 13, Ui.COL_MUTED, 640.0)
	v.add_child(hint)

	var err := Ui.label("", 15, Ui.COL_DANGER)
	err.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	err.custom_minimum_size = Vector2(640, 0)
	v.add_child(err)

	v.add_child(_spacer(4.0))
	var b_join := Ui.button("Entrar na partida", 340.0, 48.0)
	b_join.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(b_join)
	b_join.pressed.connect(func():
		var url := _normalize_url(e_url.text)
		if url == "":
			err.text = "Informe o endereço do servidor."
			return
		var pname := e_name.text.strip_edges()
		if pname == "":
			pname = "Fugitivo"
		Settings.player_name = pname
		Settings.save_settings()
		var session = OnlineSession.new(get_tree(), url, e_pw.text, pname)
		if session.status == "error":
			err.text = str(session.error_text)
			session.close()
			return
		_start_game(session, true)
	)

	var b_tut := Ui.button("Ver tutorial completo para hospedar (VPS)", 340.0, 42.0)
	b_tut.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b_tut.pressed.connect(_show_hosting)
	v.add_child(b_tut)

	var b_back := Ui.button("Voltar", 340.0, 42.0)
	b_back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b_back.pressed.connect(_show_main)
	v.add_child(b_back)
	b_join.grab_focus.call_deferred()

# ---------------------------------------------------------------------------
# Como jogar
# ---------------------------------------------------------------------------

func _show_how() -> void:
	var v := _new_screen(true, 940.0, 580.0)
	var w := 840.0
	v.add_child(Ui.title_label("COMO JOGAR", 44, Ui.COL_ACCENT))
	v.add_child(_text("OBJETIVO", 18, Ui.COL_ACCENT))
	v.add_child(_text("Você é um dos 4 fugitivos — cada um por si. O vigia (escuro, com lanterna) é uma ameaça neutra: ele prende qualquer um que vir ou ouvir. Quem escapar primeiro vence. Se o tempo acabar sem ninguém escapar, o vigia vence.", 16, Ui.COL_TEXT, w))
	v.add_child(_text("CONTROLES", 18, Ui.COL_ACCENT))
	v.add_child(_text("WASD  mover   ·   Mouse  olhar\nShift  correr (faz barulho e gasta fôlego)   ·   C  agachar (silencioso e mais difícil de ver)\nE  interagir (portas, itens, esconderijos)   ·   Clique esquerdo  usar o item selecionado\n1  2  3  selecionar item   ·   Q  trocar de item   ·   G  descartar\nEsc  menu de pausa (no navegador, Esc também solta o mouse; um clique na tela prende de novo)", 15, Ui.COL_TEXT, w))
	v.add_child(_text("FERRAMENTAS", 18, Ui.COL_ACCENT))
	v.add_child(_text("Pé de Cabra — abre portas e passagens trancadas com o pé de cabra e atordoa o vigia (ou outro fugitivo) por alguns segundos. Faz barulho. Depois de um atordoamento, o alvo fica imune por um tempo.\nGarrafa — clique para arremessar; ao quebrar, faz ruído e atrai o vigia até o local. Arremessar com a mira inclinada para baixo joga perto.\nChave do Portão — destranca o Portão Principal (rota A).", 16, Ui.COL_TEXT, w))
	v.add_child(_text("DUAS ROTAS DE FUGA", 18, Ui.COL_ACCENT))
	v.add_child(_text("ROTA A — Portão Principal (oeste da rua principal): use a Chave no portão. A extração é rápida, mas dispara o alarme e leva o vigia até a região.\nROTA B — Portão de Serviço (canto nordeste, atrás do mercado): use o Pé de Cabra. Não precisa de chave nem dispara alarme, mas a extração é mais demorada.\nPara extrair, fique dentro da zona marcada no chão (verde quando o portão está aberto) até a barra completar.", 16, Ui.COL_TEXT, w))
	v.add_child(_text("VIGIA, CAPTURA E FUGA", 18, Ui.COL_ACCENT))
	v.add_child(_text("O vigia patrulha o bairro, investiga barulhos e persegue quem enxerga. Ele não sabe onde você está: use becos, agache, feche portas e esconda-se em armários/caixas (E) para quebrar a linha de visão.\nSe for capturado, você fica detido no posto da guarita e é libertado automaticamente depois de alguns segundos, mas perde os itens e fica mais lento por um período.\nDistrações repetidas no mesmo lugar ensinam o vigia a desconfiar: varie o local.", 16, Ui.COL_TEXT, w))
	v.add_child(_text("DICAS", 18, Ui.COL_ACCENT))
	v.add_child(_text("· Andar agachado é quase silencioso; correr é bem audível.\n· Abrir e forçar portas faz barulho — o vigia investiga a origem.\n· Você pode atirar uma garrafa para longe e levar o vigia até lá — inclusive para cima de outro fugitivo.\n· Quem escapar primeiro vence: não deixe outro fugitivo abrir a rota sozinho.\n· Depois de escapar, você vira espectador até o resultado (a câmera mostra o bairro de cima).", 16, Ui.COL_TEXT, w))
	v.add_child(_spacer(6.0))
	var b_back := Ui.button("Voltar", 300.0, 44.0)
	b_back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b_back.pressed.connect(_show_main)
	v.add_child(b_back)
	b_back.grab_focus.call_deferred()

# ---------------------------------------------------------------------------
# Como hospedar uma partida (tutorial VPS)
# ---------------------------------------------------------------------------

func _show_hosting() -> void:
	_capture_mouse_off()
	var v := _new_screen(true, 960.0, 590.0)
	var w := 860.0
	v.add_child(Ui.title_label("HOSPEDAR UMA PARTIDA (VPS)", 40, Ui.COL_ACCENT))
	v.add_child(_text("Uma instância do servidor dedicado = uma sala privada. Você aluga uma VPS Linux barata (1 vCPU e 512 MB–1 GB já bastam), roda o servidor em modo headless e compartilha o endereço e a senha com os amigos. O servidor é a autoridade: ele valida movimentos, itens, portas, capturas, o vigia e a vitória.", 16, Ui.COL_TEXT, w))
	v.add_child(_text("1) ENVIE O SERVIDOR PARA A VPS", 18, Ui.COL_ACCENT))
	v.add_child(_text("Gere o binário Linux no seu computador (ou baixe o artefato da release):\ngodot --headless --path . --export-release \"Linux Server\" build/fuga-server-linux/fuga-server.x86_64\n\nCopie para a VPS:\nscp -r build/fuga-server-linux/* usuario@IP_DA_VPS:/opt/fuga/\n\nInstale a pasta deploy/ junto (deploy/fuga.env.example, deploy/fuga-server.service, deploy/Caddyfile.example, deploy/start-server.sh).", 14, Ui.COL_TEXT, w))
	v.add_child(_text("2) CONFIGURE PORTA, BIND E SENHA", 18, Ui.COL_ACCENT))
	v.add_child(_text("Crie /opt/fuga/fuga.env (baseado em deploy/fuga.env.example):\nFUGA_PORT=9000\nFUGA_BIND=127.0.0.1\nFUGA_PASSWORD=troque-por-uma-senha-forte\nFUGA_AUTOSTART=0\n\nFUGA_PASSWORD_FILE também é aceito (arquivo com chmod 600) — nunca coloque a senha no Git. FUGA_BIND=127.0.0.1 deixa o Godot acessível só localmente, atrás do Caddy; use 0.0.0.0 apenas se não houver proxy (ex.: testes na rede local). FUGA_AUTOSTART=1 inicia uma partida só-bots imediatamente e reinicia partidas sozinho.", 14, Ui.COL_TEXT, w))
	v.add_child(_text("3) INICIE O SERVIDOR EM MODO HEADLESS", 18, Ui.COL_ACCENT))
	v.add_child(_text("Manual (para testar):\nset -a; . /opt/fuga/fuga.env; set +a\n/opt/fuga/fuga-server.x86_64 --headless -- --server\n\nOu use o script: ./start-server.sh (lê fuga.env e executa com --headless --server).\nO servidor escreve logs no stdout/stderr sem nunca imprimir a senha.", 14, Ui.COL_TEXT, w))
	v.add_child(_text("4) MANTENHA RODANDO E VEJA OS LOGS", 18, Ui.COL_ACCENT))
	v.add_child(_text("sudo cp /opt/fuga/fuga-server.service /etc/systemd/system/\nsudo systemctl daemon-reload\nsudo systemctl enable --now fuga-server\n\nLogs: sudo journalctl -u fuga-server -f\nReiniciar: sudo systemctl restart fuga-server\nAtualizar: substitua o binário e rode sudo systemctl restart fuga-server", 14, Ui.COL_TEXT, w))
	v.add_child(_text("5) FIREWALL E WSS COM CADDY (PARA NAVEGADORES)", 18, Ui.COL_ACCENT))
	v.add_child(_text("Páginas HTTPS só podem abrir conexões wss://. Aponte um subdomínio para o IP da VPS (registro A/AAAA), libere as portas 80 e 443 (TCP e UDP) no firewall e rode o Caddy com deploy/Caddyfile.example:\n\njogo.seudominio.com {\n    reverse_proxy 127.0.0.1:9000\n}\n\nO Caddy emite e renova o certificado sozinho e encaminha o WebSocket para o servidor Godot. Não exponha a porta 9000 na internet quando usar o proxy. Não desative a validação de certificados.", 14, Ui.COL_TEXT, w))
	v.add_child(_text("6) CONECTE OS AMIGOS PELO NAVEGADOR", 18, Ui.COL_ACCENT))
	v.add_child(_text("Cada amigo abre o jogo no navegador, entra em \"Jogar com amigos\", informa wss://jogo.seudominio.com, a senha e o nome, e clica em \"Entrar na partida\". O primeiro a entrar vira anfitrião e pode iniciar a partida (\"Iniciar partida\" aparece quando ele está na sala); vagas vazias são preenchidas por bots. Quem cair durante a partida é substituído por um bot.", 14, Ui.COL_TEXT, w))
	v.add_child(_text("Tutorial completo e detalhado no repositório: docs/hosting-vps.md", 15, Ui.COL_ACCENT, w))
	v.add_child(_spacer(6.0))
	var b_back := Ui.button("Voltar", 300.0, 44.0)
	b_back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b_back.pressed.connect(_show_main_from_hosting)
	v.add_child(b_back)
	b_back.grab_focus.call_deferred()

func _show_main_from_hosting() -> void:
	_show_main()

# ---------------------------------------------------------------------------
# Configurações
# ---------------------------------------------------------------------------

func _show_settings() -> void:
	var v := _new_screen(false, 760.0)
	v.add_child(Ui.title_label("CONFIGURAÇÕES", 44, Ui.COL_ACCENT))
	v.add_child(_spacer(4.0))

	var row_n := HBoxContainer.new()
	row_n.add_theme_constant_override("separation", 10)
	var l_n := Ui.label("Seu nome", 16, Ui.COL_TEXT)
	l_n.custom_minimum_size = Vector2(230, 0)
	row_n.add_child(l_n)
	var e_name := LineEdit.new()
	e_name.text = str(Settings.player_name)
	e_name.max_length = 16
	e_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row_n.add_child(e_name)
	v.add_child(row_n)

	var row_s := HBoxContainer.new()
	row_s.add_theme_constant_override("separation", 10)
	var l_s := Ui.label("Sensibilidade do mouse", 16, Ui.COL_TEXT)
	l_s.custom_minimum_size = Vector2(230, 0)
	row_s.add_child(l_s)
	var s_slider := HSlider.new()
	s_slider.min_value = 0.0004
	s_slider.max_value = 0.008
	s_slider.step = 0.0001
	s_slider.value = float(Settings.mouse_sensitivity)
	s_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row_s.add_child(s_slider)
	var s_val := Ui.label("%.1f" % (float(Settings.mouse_sensitivity) * 1000.0), 14, Ui.COL_MUTED)
	s_val.custom_minimum_size = Vector2(46, 0)
	row_s.add_child(s_val)
	s_slider.value_changed.connect(func(val: float):
		Settings.mouse_sensitivity = val
		s_val.text = "%.1f" % (val * 1000.0)
		Settings.save_settings()
	)
	v.add_child(row_s)

	var row_v := HBoxContainer.new()
	row_v.add_theme_constant_override("separation", 10)
	var l_v := Ui.label("Volume geral", 16, Ui.COL_TEXT)
	l_v.custom_minimum_size = Vector2(230, 0)
	row_v.add_child(l_v)
	var v_slider := HSlider.new()
	v_slider.min_value = 0.0
	v_slider.max_value = 1.0
	v_slider.step = 0.01
	v_slider.value = float(Settings.master_volume)
	v_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row_v.add_child(v_slider)
	var v_val := Ui.label("%d%%" % int(float(Settings.master_volume) * 100.0), 14, Ui.COL_MUTED)
	v_val.custom_minimum_size = Vector2(46, 0)
	row_v.add_child(v_val)
	v_slider.value_changed.connect(func(val: float):
		Settings.master_volume = val
		v_val.text = "%d%%" % int(val * 100.0)
		Settings.apply_audio()
		Settings.save_settings()
	)
	v.add_child(row_v)

	var c_full := Ui.toggle("Tela cheia", bool(Settings.fullscreen))
	c_full.toggled.connect(func(on: bool):
		Settings.fullscreen = on
		Settings.save_settings()
		Settings.apply_fullscreen()
	)
	v.add_child(c_full)

	var c_fps := Ui.toggle("Mostrar FPS", bool(Settings.show_fps))
	c_fps.toggled.connect(func(on: bool):
		Settings.show_fps = on
		Settings.save_settings()
	)
	v.add_child(c_fps)

	if OS.has_feature("web"):
		v.add_child(_text("No navegador, a tela cheia e o som só são ativados após um clique na página. O mouse é preso à janela durante a partida (Esc solta).", 13, Ui.COL_MUTED, 640.0))

	v.add_child(_spacer(6.0))
	var row_b := HBoxContainer.new()
	row_b.alignment = BoxContainer.ALIGNMENT_CENTER
	row_b.add_theme_constant_override("separation", 12)
	var b_save := Ui.button("Salvar", 240.0, 46.0)
	b_save.pressed.connect(func():
		var n := e_name.text.strip_edges()
		if n != "":
			Settings.player_name = n.substr(0, 16)
		Settings.save_settings()
		_show_main()
	)
	row_b.add_child(b_save)
	var b_back := Ui.button("Voltar", 240.0, 46.0)
	b_back.pressed.connect(func():
		Settings.save_settings()
		_show_main()
	)
	row_b.add_child(b_back)
	v.add_child(row_b)
	b_save.grab_focus.call_deferred()
