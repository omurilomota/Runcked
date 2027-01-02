extends CanvasLayer
## HUD da partida "Perímetro Noturno": tempo, placar individual, mira, prompt
## de interação, inventário, fôlego, toasts, feed de eventos, pausa, resultado,
## conexão e sala de espera. Funciona com snapshots do offline e do online.

signal resume_requested
signal exit_requested
signal restart_requested
signal start_requested

const D = preload("res://scripts/ui/design.gd")
const CFG = preload("res://scripts/autoload/game_config.gd")
const W = preload("res://scripts/ui/hud_widgets.gd")
const TOOL_ARTICLE := {"crowbar": "o", "key": "a", "cutter": "o", "bottle": "a", "card": "o", "shovel": "a"}
## Duração (s) de cada canal de ferramenta e da sabotagem (contrato v0.7).
const TOOL_HOLD := {"key": 4.5, "cutter": 6.0, "crowbar": 7.0, "card": 2.5, "shovel": 5.5}
const SABOTAGE_TIME := 1.2
const CABINET_SLOTS := 4

## Interior de armário/caixote visto por dentro: portas laterais com ripas
## verticais, travessas e venezianas no topo/base, vinheta suave nas bordas.
## O centro fica limpo para observar a sala e o vigia; nunca é uma tela preta.
const HIDE_SHADER := """
shader_type canvas_item;
uniform float amount : hint_range(0.0, 1.0) = 0.0;
uniform float near : hint_range(0.0, 1.0) = 0.0;

float band(float v, float a, float b, float s) {
	return smoothstep(a - s, a + s, v) * (1.0 - smoothstep(b - s, b + s, v));
}

void fragment() {
	vec2 uv = UV;
	vec4 ink = vec4(0.035, 0.047, 0.063, 1.0);
	vec4 door = vec4(0.075, 0.088, 0.105, 1.0);
	float s = 0.0035;
	float bow = 0.020 * sin(uv.y * 3.14159265);
	float side = 0.165 + bow;
	float left = 1.0 - smoothstep(side - s, side + s, uv.x);
	float right = smoothstep(1.0 - side - s, 1.0 - side + s, uv.x);
	float groove_l = band(fract((uv.x + bow * 0.5) / 0.056), 0.40, 0.60, 0.045) * left;
	float groove_r = band(fract((1.0 - uv.x + bow * 0.5) / 0.056), 0.40, 0.60, 0.045) * right;
	float top = 1.0 - smoothstep(0.115 - s, 0.115 + s, uv.y);
	float bot = smoothstep(0.885 - s, 0.885 + s, uv.y);
	float slat_top = step(0.50, fract((uv.y - 0.155) / 0.040)) * band(uv.y, 0.155, 0.262, 0.004);
	float slat_bot = step(0.50, fract((uv.y - 0.742) / 0.040)) * band(uv.y, 0.742, 0.848, 0.004);
	float panel = max(max(left, right), max(top, bot));
	float slats = max(slat_top, slat_bot) * 0.94;
	vec2 q = (uv - 0.5) * vec2(1.0, 0.84);
	float r = length(q);
	float vig = smoothstep(0.39, 0.80, r) * (0.52 + near * 0.16);
	float a = max(max(panel, slats), vig);
	vec4 col = mix(door, ink, clamp(max(panel, slats), 0.0, 1.0));
	col = mix(col, vec4(0.020, 0.024, 0.030, 1.0), max(groove_l, groove_r) * 0.55);
	float edge_line = (band(uv.x, side - 0.007, side - 0.001, s) + band(uv.x, 1.0 - side + 0.001, 1.0 - side + 0.007, s)) * 0.45;
	col = mix(col, vec4(0.19, 0.21, 0.24, 1.0), edge_line);
	col.rgb = mix(col.rgb, col.rgb * vec3(1.10, 1.03, 0.92), near * 0.55);
	col.a = clamp(a * amount, 0.0, 0.96);
	COLOR = col;
}
"""

var _root: Control
var _hud_root: Control
var _hide_overlay: ColorRect
var _hide_mat: ShaderMaterial
var _hide_amt := 0.0
var _hide_target := 0.0
var _hide_near_target := 0.0
var _hide_near := 0.0
var _flash: ColorRect
var _flash_alpha := 0.0
var _flash_color := Color(0.9, 0.15, 0.15)
var _time := 0.0
var _show_fps := false
var _font_regular: Font
var _font_semibold: Font

# Topo
var _card_board: PanelContainer
var _card_mode: PanelContainer
var _timer_label: Label
var _timer_sb: StyleBoxFlat
var _timer_low := false
var _time_bar
var _escaped_label: Label
var _board_rows: Array = []
var _net_pill: PanelContainer
var _net_dot: ColorRect
var _net_label: Label
var _fps_label: Label

# Centro
var _reticle
var _prompt_wrap: CenterContainer
var _prompt_card: PanelContainer
var _prompt_hb: HBoxContainer
var _prompt_key: PanelContainer
var _prompt_key_lbl: Label
var _prompt_icon
var _prompt_text: Label
var _chips_wrap: CenterContainer
var _chips_box: HBoxContainer
var _chips_sig := ""

# Extração
var _extract_wrap: CenterContainer
var _extract_pct: Label
var _extract_ring

# Canal (segurar E): destrancar/arrombar/cortar ou puxar o alarme
var _chan_wrap: CenterContainer
var _chan_pct: Label
var _chan_ring
var _chan_on := false
var _chan_prog := -1.0
var _chan_pct_int := -1
var _chan_secs_str := ""
var _chan_head := ""
var _chan_label := ""
var _chan_sab := false

# --- Rotas de fuga (Cerco) ---
var _routes_panel: PanelContainer
var _route_rows: Array = []
var _route_flash: Dictionary = {}
var _route_letters: Array = []
var _routes_div: ColorRect
var _routes_helper: Label
var _routes_letters_sig := ""
var _routes_focus := ""

# Linha de objetivo: uma frase discreta sob o painel de rotas.
var _obj_line: PanelContainer
var _obj_line_dot: ColorRect
var _obj_line_label: Label
var _obj_line_sig := ""
var _obj_line_shown := false
var _obj_line_intro := false

# Armário do vigia: itens confiscados (snap["cabinet"]) em slots discretos.
var _cabinet_panel: PanelContainer
var _cabinet_slots: Array = []
var _cabinet_sig := ""
var _cabinet_on := false

# Inventário e fôlego
var _inv_bar: HBoxContainer
var _inv_slots: Array = []
var _stamina_bar
var _stamina_label: Label
var _stamina_pct: Label
var _stamina_val := 1.0
var _stamina_low := false
var _hints_label: Label
var _hints_panel: PanelContainer

# Aviso do vigia
var _guard_strip: PanelContainer
var _guard_sb: StyleBoxFlat
var _guard_arrow
var _guard_label: Label
var _guard_sub: Label
var _guard_wanted := false
var _guard_chasing := false
var _guard_state := ""

# Alertas, toasts e feed
var _overlay_col: VBoxContainer
var _alert_banner: PanelContainer
var _alert_sb: StyleBoxFlat
var _alert_icon
var _alert_label: Label
var _alert_time := 0.0
var _alert_tween: Tween
var _toasts_box: VBoxContainer
var _toasts: Array = []
var _feed_box: VBoxContainer
var _feed_items: Array = []

# Caches de atualização (HUD change-driven: só toca em texto/estilo quando muda)
var _timer_bar_f := -1.0
var _timer_bar_col := Color(0, 0, 0, 0)
var _board_sig: Array = ["", "", "", ""]
var _escaped_text := ""
var _net_sig := ""
var _fps_timer := 0.0
var _stamina_bar_val := -1.0
var _stamina_pct_int := -1
var _prompt_sig := ""
var _prompt_shifted := false
var _extract_on := false
var _extract_pct_int := -1
var _extract_prog := -1.0
var _hints_left := 22.0
var _inv_last: Array = []
var _inv_sel_last := -1

# Estatísticas acompanhadas nos snapshots
var _local_pid := 0
var _prev_modes: Dictionary = {}
var _captures: Dictionary = {}
var _escape_order: Array = []
var _prev_guard_stun := false
var _prev_players: Array = []
var _last_left := 0.0
var _last_t := 0.0
var _last_winner := -1
var _last_finished := false
var _match_total := CFG.MATCH_TIME
var _local_color := Color(0, 0, 0, 0)

# Pausa
var _pause_panel: Control
var _pause_tag: Label
var _pause_title: Label
var _pause_hint: Label
var _pause_btn_resume: Button
var _sens_slider: HSlider
var _sens_value: Label
var _fullscreen_check: Button
var _pause_btn_exit: Button
var _pause_foot_label: Label

# Resultado
var _result_panel: Control
var _result_tag: Label
var _result_title: Label
var _result_sub: Label
var _result_score: Label
var _result_coins: Label
var _result_stats_wrap: HBoxContainer
var _stat_time: Label
var _stat_caps: Label
var _stat_escaped: Label
var _result_recap_box: VBoxContainer
var _result_rank_wrap: VBoxContainer
var _result_rank_box: VBoxContainer
var _result_btn_again: Button
var _result_btn_menu: Button

# Conexão
var _connect_panel: Control
var _connect_spinner
var _connect_heading: Label
var _connect_label: Label
var _connect_btn: Button

# Onboarding: cartão de objetivo do treino e dica contextual de primeira vez
var _tutorial_mode := false
var _objective_card: PanelContainer
var _obj_step_lbl: Label
var _obj_title: Label
var _obj_body: Label
var _obj_dots: Label
var _obj_sig := ""
var _obj_card_on := false
var _hidden_now := false
var _tip_wrap: CenterContainer
var _tip_panel: PanelContainer
var _tip_label: Label
var _tip_time := 0.0
var _tip_tween: Tween

# Sala de espera
var _lobby_panel: Control
var _lobby_hint: Label
var _lobby_slots_box: VBoxContainer
var _lobby_btns: HBoxContainer
var _lobby_status: Label
var _lobby_btn_start: Button
var _lobby_btn_leave: Button
var _lobby_net_label: Label
var _lobby_net_dot: ColorRect

func _ready() -> void:
	layer = 10
	_show_fps = bool(Settings.show_fps)
	_build()
	set_process(true)

# ---------------------------------------------------------------------------
# Construção
# ---------------------------------------------------------------------------

func _build() -> void:
	_font_regular = D.font_regular()
	_font_semibold = D.font_semibold()
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	_hide_overlay = ColorRect.new()
	_hide_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hide_overlay.color = Color.WHITE
	_hide_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hide_sh := Shader.new()
	hide_sh.code = HIDE_SHADER
	_hide_mat = ShaderMaterial.new()
	_hide_mat.shader = hide_sh
	_hide_mat.set_shader_parameter("amount", 0.0)
	_hide_mat.set_shader_parameter("near", 0.0)
	_hide_overlay.material = _hide_mat
	_hide_overlay.visible = false
	_root.add_child(_hide_overlay)

	_hud_root = Control.new()
	_hud_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hud_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_hud_root)

	_build_net()
	_build_top()
	_build_routes()
	_build_objective_line()
	_build_cabinet()
	_build_reticle()
	_build_prompt()
	_build_chips()
	_build_extract()
	_build_channel()
	_build_inventory()
	_build_hints()
	_build_overlay_column()
	_build_feed()
	_build_objective()
	_build_tip()

	_flash = ColorRect.new()
	_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_flash.color = Color(_flash_color.r, _flash_color.g, _flash_color.b, 0.0)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_flash)

	_build_pause()
	_build_result()
	_build_connect()
	_build_lobby()

	_update_inventory([], 0)
	_stamina_bar.set_value(1.0, D.AMBER)
	_stamina_bar.snap_to(1.0)

func _build_net() -> void:
	_net_pill = PanelContainer.new()
	_net_pill.position = Vector2(14, 12)
	_net_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := D.style_panel(Color(D.INK_DEEP.r, D.INK_DEEP.g, D.INK_DEEP.b, 0.72), Color(D.LINE.r, D.LINE.g, D.LINE.b, 0.8), 4, 1, 0)
	sb.content_margin_left = 9
	sb.content_margin_right = 10
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	_net_pill.add_theme_stylebox_override("panel", sb)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 6)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_net_dot = D.dot(D.FAINT, 6.0)
	hb.add_child(_net_dot)
	_net_label = D.heading("OFFLINE · BOTS", D.FS_TINY, D.MUTED)
	hb.add_child(_net_label)
	_net_pill.add_child(hb)
	_hud_root.add_child(_net_pill)

	_fps_label = D.label("", D.FS_TINY, D.FAINT)
	_fps_label.anchor_left = 1.0
	_fps_label.anchor_right = 1.0
	_fps_label.offset_left = -150
	_fps_label.offset_right = -16
	_fps_label.offset_top = 16
	_fps_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_fps_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.add_child(_fps_label)

func _build_top() -> void:
	var top := HBoxContainer.new()
	top.anchor_left = 0.5
	top.anchor_right = 0.5
	top.offset_left = -320
	top.offset_right = 320
	top.offset_top = 10
	top.offset_bottom = 158
	top.alignment = BoxContainer.ALIGNMENT_CENTER
	top.add_theme_constant_override("separation", 10)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.add_child(top)

	# --- Faixa mínima dos fugitivos: ponto de cor + nome (sem chips de status) ---
	_card_board = PanelContainer.new()
	_card_board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card_board.custom_minimum_size = Vector2(196, 0)
	_card_board.add_theme_stylebox_override("panel", W.card_style())
	var board_v := VBoxContainer.new()
	board_v.add_theme_constant_override("separation", 3)
	board_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	board_v.add_child(W.section("FUGITIVOS"))
	for i in CFG.PLAYER_COUNT:
		var row_panel := PanelContainer.new()
		row_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var row_sb := D.style_panel(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 3, 1, 0)
		row_sb.content_margin_left = 4
		row_sb.content_margin_right = 4
		row_sb.content_margin_top = 1
		row_sb.content_margin_bottom = 1
		row_panel.add_theme_stylebox_override("panel", row_sb)
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 7)
		hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var dot: ColorRect = D.dot(D.PLAYER_COLORS[i % D.PLAYER_COLORS.size()], 6.0)
		hb.add_child(dot)
		var nm_lbl := D.label("Fugitivo %d" % (i + 1), D.FS_SMALL, D.TEXT)
		nm_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nm_lbl.clip_text = true
		nm_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		hb.add_child(nm_lbl)
		row_panel.add_child(hb)
		board_v.add_child(row_panel)
		_board_rows.append({"sb": row_sb, "dot": dot, "name": nm_lbl})
	_card_board.add_child(board_v)
	top.add_child(_card_board)

	# --- Cartão central de tempo ---
	var card_t := PanelContainer.new()
	card_t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card_t.custom_minimum_size = Vector2(148, 0)
	_timer_sb = W.card_style()
	card_t.add_theme_stylebox_override("panel", _timer_sb)
	var tv := VBoxContainer.new()
	tv.alignment = BoxContainer.ALIGNMENT_CENTER
	tv.add_theme_constant_override("separation", 4)
	tv.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tl := W.section("TEMPO")
	tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tv.add_child(tl)
	_timer_label = D.title("08:00", 32, D.TEXT)
	_timer_label.custom_minimum_size = Vector2(120, 0)
	tv.add_child(_timer_label)
	_time_bar = W.SegmentBar.new(22, 7.0)
	tv.add_child(_time_bar)
	card_t.add_child(tv)
	top.add_child(card_t)

	# --- Cartão de modo ---
	var card_m := PanelContainer.new()
	_card_mode = card_m
	card_m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card_m.custom_minimum_size = Vector2(162, 0)
	card_m.add_theme_stylebox_override("panel", W.card_style())
	var mv := VBoxContainer.new()
	mv.alignment = BoxContainer.ALIGNMENT_CENTER
	mv.add_theme_constant_override("separation", 5)
	mv.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ml := W.section("MODO")
	ml.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mv.add_child(ml)
	var mode_lbl := D.heading("CADA UM POR SI", 14, D.TEXT)
	mode_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mv.add_child(mode_lbl)
	var div := D.divider(Color(D.LINE.r, D.LINE.g, D.LINE.b, 0.8))
	div.custom_minimum_size = Vector2(0, 1)
	mv.add_child(div)
	_escaped_label = D.label("0 já escaparam", D.FS_TINY, D.MUTED)
	_escaped_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mv.add_child(_escaped_label)
	card_m.add_child(mv)
	top.add_child(card_m)

func _build_reticle() -> void:
	_reticle = W.Reticle.new()
	_reticle.anchor_left = 0.5
	_reticle.anchor_right = 0.5
	_reticle.anchor_top = 0.5
	_reticle.anchor_bottom = 0.5
	_reticle.offset_left = -32
	_reticle.offset_right = 32
	_reticle.offset_top = -32
	_reticle.offset_bottom = 32
	_hud_root.add_child(_reticle)

func _build_prompt() -> void:
	_prompt_wrap = CenterContainer.new()
	_prompt_wrap.anchor_left = 0.5
	_prompt_wrap.anchor_right = 0.5
	_prompt_wrap.anchor_top = 0.5
	_prompt_wrap.anchor_bottom = 0.5
	_prompt_wrap.offset_left = -440
	_prompt_wrap.offset_right = 440
	_prompt_wrap.offset_top = 38
	_prompt_wrap.offset_bottom = 84
	_prompt_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.add_child(_prompt_wrap)

	_prompt_card = PanelContainer.new()
	_prompt_card.visible = false
	_prompt_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prompt_card.add_theme_stylebox_override("panel", W.prompt_style(D.AMBER))
	_prompt_hb = HBoxContainer.new()
	_prompt_hb.add_theme_constant_override("separation", 9)
	_prompt_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prompt_key = D.keycap("E", D.FS_SMALL)
	_prompt_key.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prompt_key_lbl = _prompt_key.get_child(0) as Label
	_prompt_hb.add_child(_prompt_key)
	_prompt_icon = W.Icon.new("info", D.INFO, 17.0)
	_prompt_icon.visible = false
	_prompt_hb.add_child(_prompt_icon)
	_prompt_text = D.heading("", D.FS_BODY, D.TEXT)
	_prompt_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_prompt_hb.add_child(_prompt_text)
	_prompt_card.add_child(_prompt_hb)
	_prompt_wrap.add_child(_prompt_card)

func _build_chips() -> void:
	_chips_wrap = CenterContainer.new()
	_chips_wrap.anchor_left = 0.5
	_chips_wrap.anchor_right = 0.5
	_chips_wrap.anchor_top = 0.5
	_chips_wrap.anchor_bottom = 0.5
	_chips_wrap.offset_left = -360
	_chips_wrap.offset_right = 360
	_chips_wrap.offset_top = 90
	_chips_wrap.offset_bottom = 124
	_chips_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.add_child(_chips_wrap)
	_chips_box = HBoxContainer.new()
	_chips_box.add_theme_constant_override("separation", 6)
	_chips_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_chips_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chips_wrap.add_child(_chips_box)

func _build_routes() -> void:
	_routes_panel = PanelContainer.new()
	_routes_panel.anchor_left = 0.0
	_routes_panel.anchor_right = 0.0
	_routes_panel.anchor_top = 0.0
	_routes_panel.anchor_bottom = 0.0
	_routes_panel.offset_left = 14
	_routes_panel.offset_right = 14
	_routes_panel.offset_top = 46
	_routes_panel.offset_bottom = 46
	_routes_panel.grow_horizontal = Control.GROW_DIRECTION_END
	_routes_panel.grow_vertical = Control.GROW_DIRECTION_END
	_routes_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := W.card_style(Color(D.PANEL.r, D.PANEL.g, D.PANEL.b, 0.90), Color(D.LINE.r, D.LINE.g, D.LINE.b, 0.85), 6, 10, Color(0, 0, 0, 0.30), 8)
	sb.content_margin_left = 9
	sb.content_margin_right = 9
	sb.content_margin_top = 6
	sb.content_margin_bottom = 7
	_routes_panel.add_theme_stylebox_override("panel", sb)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 5)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Resumo compacto: só as letras das rotas; a sua fica em âmbar.
	var head := HBoxContainer.new()
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_theme_constant_override("separation", 8)
	var sec := W.section("ROTAS")
	sec.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(sec)
	for i in 4:
		var letter_lbl := D.heading("ABCD".substr(i, 1), D.FS_TINY, D.MUTED)
		letter_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		head.add_child(letter_lbl)
		_route_letters.append(letter_lbl)
	v.add_child(head)
	_routes_div = D.divider(Color(D.LINE.r, D.LINE.g, D.LINE.b, 0.6))
	_routes_div.visible = false
	v.add_child(_routes_div)
	for _i in 4:
		var row := _make_route_row()
		row["panel"].visible = false
		v.add_child(row["panel"])
		_route_rows.append(row)
	_routes_helper = D.label("Sem rota sua: pegue a ferramenta certa e segure E no portão.", D.FS_TINY, D.MUTED)
	_routes_helper.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_routes_helper.custom_minimum_size = Vector2(214, 0)
	v.add_child(_routes_helper)
	_routes_panel.add_child(v)
	_hud_root.add_child(_routes_panel)

func _make_route_row() -> Dictionary:
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := D.style_panel(Color(D.PANEL_HI.r, D.PANEL_HI.g, D.PANEL_HI.b, 0.55), Color(D.LINE.r, D.LINE.g, D.LINE.b, 0.6), 4, 1, 0)
	sb.content_margin_left = 7
	sb.content_margin_right = 7
	sb.content_margin_top = 3
	sb.content_margin_bottom = 4
	panel.add_theme_stylebox_override("panel", sb)
	panel.custom_minimum_size = Vector2(230, 0)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 6)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var lpanel := PanelContainer.new()
	lpanel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lpanel.custom_minimum_size = Vector2(20, 18)
	var lsb := D.style_panel(Color(D.INK_DEEP.r, D.INK_DEEP.g, D.INK_DEEP.b, 0.92), D.LINE_HI, 3, 1, 0)
	lsb.content_margin_left = 0
	lsb.content_margin_right = 0
	lsb.content_margin_top = 0
	lsb.content_margin_bottom = 0
	lpanel.add_theme_stylebox_override("panel", lsb)
	var l_lbl := D.heading("A", D.FS_TINY, D.TEXT)
	l_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lpanel.add_child(l_lbl)
	top.add_child(lpanel)
	var name_lbl := D.heading("—", D.FS_SMALL, D.TEXT)
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_lbl.clip_text = true
	name_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	top.add_child(name_lbl)
	var badge := PanelContainer.new()
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bsb := W.neutral_badge_style()
	badge.add_theme_stylebox_override("panel", bsb)
	var b_lbl := D.heading("LIVRE", D.FS_TINY, D.TEXT)
	b_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge.add_child(b_lbl)
	top.add_child(badge)
	v.add_child(top)
	var bot := HBoxContainer.new()
	bot.add_theme_constant_override("separation", 5)
	bot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var claim_dot: ColorRect = D.dot(D.MUTED, 6.0)
	claim_dot.visible = false
	bot.add_child(claim_dot)
	var icon = W.ItemIcon.new("", 18.0)
	icon.visible = false
	bot.add_child(icon)
	var detail := D.label("", D.FS_TINY, D.MUTED)
	detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail.clip_text = true
	detail.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	bot.add_child(detail)
	var bar = W.SegmentBar.new(12, 5.0)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.visible = false
	bot.add_child(bar)
	var secs := D.heading("", D.FS_TINY, D.AMBER_GLOW)
	secs.visible = false
	bot.add_child(secs)
	v.add_child(bot)
	panel.add_child(v)
	return {
		"panel": panel, "sb": sb, "letter_sb": lsb, "letter": l_lbl, "name": name_lbl,
		"badge": badge, "badge_sb": bsb, "badge_lbl": b_lbl, "icon": icon,
		"claim_dot": claim_dot, "detail": detail, "bar": bar, "secs": secs, "door_id": "",
	}

## Painel de rotas discreto: resumo compacto (letras) e detalhe apenas do que
## importa para você — sua rota reivindicada (com timer) ou a rota que você
## está mirando/encostando (focus_door). O estado das rotas dos outros fica no mundo.
func _update_routes(routes: Array, ps: Array, pid: int, focus_door: String = "") -> void:
	if _route_rows.is_empty():
		return
	_routes_focus = focus_door
	var names_by_pid := {}
	var colors_by_pid := {}
	for p in ps:
		var i := int(p["id"])
		names_by_pid[i] = _player_name(p)
		colors_by_pid[i] = D.PLAYER_COLORS[i % D.PLAYER_COLORS.size()]
	var has_own := false
	var own_letters := ""
	for r in routes:
		if int(r.get("claim", -1)) == pid:
			has_own = true
			own_letters += str(r.get("id", ""))
	var letters_sig := "%s|%d" % [own_letters, routes.size()]
	if letters_sig != _routes_letters_sig:
		_routes_letters_sig = letters_sig
		for i in _route_letters.size():
			var l: Label = _route_letters[i]
			var col: Color = D.FAINT
			if i < routes.size():
				col = D.AMBER if own_letters.contains(str(routes[i].get("id", ""))) else D.MUTED
			l.add_theme_color_override("font_color", col)
	var any_detail := false
	for i in _route_rows.size():
		var row: Dictionary = _route_rows[i]
		var panel: Control = row["panel"]
		if i >= routes.size():
			if panel.visible:
				panel.visible = false
				row["sig"] = ""
			continue
		var r: Dictionary = routes[i]
		var door_id := str(r.get("door", ""))
		var claim := int(r.get("claim", -1))
		var relevant := claim == pid or (focus_door != "" and door_id == focus_door)
		if not relevant:
			if panel.visible:
				panel.visible = false
				row["sig"] = ""
			continue
		any_detail = true
		var open := bool(r.get("open", false))
		var tool := str(r.get("tool", ""))
		var left := float(r.get("gate_left", 0.0))
		var gmax := maxf(1.0, float(r.get("gate_max", CFG.GATE_WINDOW)))
		var cd := float(r.get("gate_cd", 0.0))
		var badge_text := "LIVRE"
		var badge_col: Color = D.TEXT
		var neutral_badge := true
		var detail_text := ""
		var detail_col: Color = D.MUTED
		var tool_type := ""
		var show_bar := false
		var bar_f := 0.0
		var bar_col: Color = D.AMBER
		var secs_text := ""
		var secs_col: Color = D.MUTED
		var row_border := Color(D.LINE.r, D.LINE.g, D.LINE.b, 0.7)
		var row_bg := Color(D.PANEL_HI.r, D.PANEL_HI.g, D.PANEL_HI.b, 0.45)
		var dot_col: Color = D.MUTED
		var show_dot := false
		if claim < 0:
			tool_type = tool
			detail_text = str(CFG.ITEM_NAMES.get(tool, tool))
		elif claim == pid:
			badge_text = "SUA"
			badge_col = D.AMBER
			neutral_badge = false
			show_bar = true
			bar_f = clampf(left / gmax, 0.0, 1.0) if open else 0.0
			bar_col = D.AMBER
			if open:
				secs_text = "%ds" % int(ceil(left))
			elif cd > 0.0:
				secs_text = "REABRE %ds" % int(ceil(cd))
			else:
				secs_text = "E REABRIR"
			secs_col = D.AMBER_GLOW
			row_border = Color(D.AMBER.r, D.AMBER.g, D.AMBER.b, 0.55)
			row_bg = D.PANEL_HI.lerp(D.AMBER, 0.07)
		else:
			var ocol: Color = colors_by_pid.get(claim, D.MUTED)
			badge_text = "REIV."
			badge_col = D.MUTED
			show_dot = true
			dot_col = ocol
			detail_text = "REIVINDICADA POR %s" % str(names_by_pid.get(claim, "Jogador")).to_upper()
			detail_col = ocol
			secs_text = "ABERTA" if open else "FECHADA"
			secs_col = D.MUTED
		var rname := str(r.get("name", "Rota"))
		var flash_on := float(_route_flash.get(door_id, 0.0)) > 0.0 or float(_route_flash.get("name:" + rname, 0.0)) > 0.0
		var sig := "%s|%s|%s|%d|%s|%s|%s|%s|%s|%d|%s" % [
			door_id, str(r.get("id", "?")), rname, claim, str(open),
			badge_text, detail_text, secs_text, str(flash_on), int(round(bar_f * 200.0)), str(neutral_badge),
		]
		if sig == str(row.get("sig", "")) and panel.visible:
			continue
		row["sig"] = sig
		row["door_id"] = door_id
		if not panel.visible:
			panel.visible = true
		var rsb: StyleBoxFlat = row["sb"]
		rsb.bg_color = row_bg
		rsb.border_color = row_border
		(row["letter"] as Label).text = str(r.get("id", "?"))
		var name_lbl: Label = row["name"]
		if name_lbl.text != rname:
			name_lbl.text = rname
		var blbl: Label = row["badge_lbl"]
		if blbl.text != badge_text:
			blbl.text = badge_text
		blbl.add_theme_color_override("font_color", badge_col)
		var bsb: StyleBoxFlat = row["badge_sb"]
		if neutral_badge:
			bsb.bg_color = Color(D.INK_DEEP.r, D.INK_DEEP.g, D.INK_DEEP.b, 0.45)
			bsb.border_color = Color(D.LINE_HI.r, D.LINE_HI.g, D.LINE_HI.b, 0.85)
		else:
			bsb.bg_color = Color(badge_col.r, badge_col.g, badge_col.b, 0.12)
			bsb.border_color = Color(badge_col.r, badge_col.g, badge_col.b, 0.55)
		var icon = row["icon"]
		icon.visible = tool_type != ""
		icon.set_item(tool_type)
		var cdot: ColorRect = row["claim_dot"]
		cdot.visible = show_dot
		if show_dot:
			cdot.color = dot_col
		var detail: Label = row["detail"]
		detail.visible = detail_text != ""
		if detail.text != detail_text:
			detail.text = detail_text
		detail.add_theme_color_override("font_color", detail_col)
		var bar = row["bar"]
		bar.visible = show_bar
		if show_bar:
			bar.set_value(bar_f, bar_col)
		var secs: Label = row["secs"]
		secs.visible = secs_text != ""
		if secs.text != secs_text:
			secs.text = secs_text
		secs.add_theme_color_override("font_color", secs_col)
		panel.modulate = Color(1.24, 1.18, 1.10, 1.0) if flash_on else Color(1.0, 1.0, 1.0, 1.0)
	if _routes_div.visible != any_detail:
		_routes_div.visible = any_detail
	# Fora do treino a linha de objetivo abaixo do painel já diz qual é o próximo passo.
	var show_helper := not has_own and _tutorial_mode
	if _routes_helper.visible != show_helper:
		_routes_helper.visible = show_helper

func _build_objective_line() -> void:
	_obj_line = PanelContainer.new()
	_obj_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_obj_line.anchor_left = 0.0
	_obj_line.anchor_right = 0.0
	_obj_line.anchor_top = 0.0
	_obj_line.anchor_bottom = 0.0
	_obj_line.offset_left = 14
	_obj_line.offset_right = 14
	_obj_line.offset_top = 120
	_obj_line.offset_bottom = 120
	_obj_line.grow_horizontal = Control.GROW_DIRECTION_END
	_obj_line.grow_vertical = Control.GROW_DIRECTION_END
	var sb := D.style_panel(Color(D.INK_DEEP.r, D.INK_DEEP.g, D.INK_DEEP.b, 0.72), Color(D.LINE.r, D.LINE.g, D.LINE.b, 0.8), 4, 1, 0)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 5
	sb.content_margin_bottom = 5
	_obj_line.add_theme_stylebox_override("panel", sb)
	var hb := HBoxContainer.new()
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_theme_constant_override("separation", 7)
	_obj_line_dot = D.dot(D.MUTED, 5.0)
	_obj_line_dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(_obj_line_dot)
	_obj_line_label = D.label("", D.FS_TINY, D.TEXT)
	_obj_line_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(_obj_line_label)
	_obj_line.add_child(hb)
	_obj_line.visible = false
	_obj_line.modulate.a = 0.0
	_hud_root.add_child(_obj_line)

func _build_cabinet() -> void:
	_cabinet_panel = PanelContainer.new()
	_cabinet_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cabinet_panel.anchor_left = 0.0
	_cabinet_panel.anchor_right = 0.0
	_cabinet_panel.anchor_top = 0.0
	_cabinet_panel.anchor_bottom = 0.0
	_cabinet_panel.offset_left = 14
	_cabinet_panel.offset_right = 14
	_cabinet_panel.offset_top = 152
	_cabinet_panel.offset_bottom = 152
	_cabinet_panel.grow_horizontal = Control.GROW_DIRECTION_END
	_cabinet_panel.grow_vertical = Control.GROW_DIRECTION_END
	var sb := D.style_panel(Color(D.INK_DEEP.r, D.INK_DEEP.g, D.INK_DEEP.b, 0.72), Color(D.LINE.r, D.LINE.g, D.LINE.b, 0.8), 4, 1, 0)
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 5
	sb.content_margin_bottom = 6
	_cabinet_panel.add_theme_stylebox_override("panel", sb)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(W.section("ARMÁRIO DO VIGIA", D.MUTED))
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 5)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in CABINET_SLOTS:
		var slot := PanelContainer.new()
		slot.custom_minimum_size = Vector2(30, 30)
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.add_theme_stylebox_override("panel", D.style_panel(Color(D.PANEL_HI.r, D.PANEL_HI.g, D.PANEL_HI.b, 0.55), Color(D.LINE.r, D.LINE.g, D.LINE.b, 0.7), 3, 1, 0))
		var ic = W.ItemIcon.new("", 18.0)
		ic.visible = false
		slot.add_child(ic)
		hb.add_child(slot)
		_cabinet_slots.append({"panel": slot, "icon": ic})
	v.add_child(hb)
	_cabinet_panel.add_child(v)
	_cabinet_panel.visible = false
	_hud_root.add_child(_cabinet_panel)

## Desenha os itens confiscados (snap["cabinet"] = [{"slot": int, "type": String}]).
func _update_cabinet(snap: Dictionary) -> void:
	if _cabinet_panel == null:
		return
	if not snap.has("cabinet"):
		if _cabinet_panel.visible:
			_cabinet_panel.visible = false
		_cabinet_on = false
		return
	var items = snap.get("cabinet", [])
	var by_slot := {}
	if items is Array:
		for it in items:
			if it is Dictionary:
				by_slot[int(it.get("slot", 0))] = str(it.get("type", ""))
	var sig := ""
	for i in _cabinet_slots.size():
		sig += "%s|" % str(by_slot.get(i, ""))
	if sig != _cabinet_sig:
		_cabinet_sig = sig
		for i in _cabinet_slots.size():
			var t := str(by_slot.get(i, ""))
			var ic = _cabinet_slots[i]["icon"]
			if ic.visible != (t != ""):
				ic.visible = t != ""
			ic.set_item(t)
	if not _cabinet_panel.visible:
		_cabinet_panel.visible = true
	_cabinet_on = true

func _tool_phrase(type: String) -> String:
	return "%s %s" % [str(TOOL_ARTICLE.get(type, "a")), str(CFG.ITEM_NAMES.get(type, type))]

## Ferramenta de rota carregada (a selecionada tem preferência); "" se só há garrafas.
func _carried_route_tool(me: Dictionary) -> String:
	var inv: Array = me.get("inv", [])
	var sel := clampi(int(me.get("sel", 0)), 0, maxi(0, inv.size() - 1))
	if sel < inv.size() and TOOL_ARTICLE.has(str(inv[sel])) and str(inv[sel]) != "bottle":
		return str(inv[sel])
	for it in inv:
		if TOOL_ARTICLE.has(str(it)) and str(it) != "bottle":
			return str(it)
	return ""

## Próxima ação do jogador, em uma linha: rota própria aberta, rota reivindicada
## ou o passo anterior (pegar ferramenta / ir até a rota certa e segurar E).
## Durante o canal (segurando E) o anel junto à mira fala sozinho.
func _objective_line_for(me: Dictionary, routes: Array, pid: int, blackout_feature: bool = false, power_on: bool = false) -> Dictionary:
	if me.is_empty() or _mode_of(me) != "free":
		return {"text": "", "action": false}
	if float(me.get("chan", 0.0)) > 0.0 or float(me.get("sab", 0.0)) > 0.0:
		return {"text": "", "action": false}
	for r in routes:
		if int(r.get("claim", -1)) != pid:
			continue
		if bool(r.get("open", false)):
			return {"text": "Extraia (%ds)" % int(ceil(float(r.get("gate_left", 0.0)))), "action": true}
		var cd := float(r.get("gate_cd", 0.0))
		if cd > 0.0:
			return {"text": "Seu portão reabre em %ds" % int(ceil(cd)), "action": false}
		if blackout_feature and power_on:
			return {"text": "Desligue o quadro de energia e volte ao seu portão", "action": true}
		return {"text": "Volte ao seu portão e SEGURE E", "action": true}
	var tool := _carried_route_tool(me)
	if tool == "":
		return {"text": "Pegue uma ferramenta e reivindique uma rota", "action": false}
	if blackout_feature and power_on:
		return {"text": "Desligue o quadro de energia no corredor e SEGURE E", "action": true}
	for r in routes:
		if int(r.get("claim", -1)) >= 0:
			continue
		if str(r.get("tool", "")) == tool:
			return {"text": "Vá até %s e SEGURE E" % str(r.get("name", "a rota")), "action": true}
	return {"text": "Vá até uma rota e SEGURE E com %s" % _tool_phrase(tool), "action": true}

func _update_objective_line(me: Dictionary, info: Dictionary) -> void:
	if _obj_line == null:
		return
	var routes: Array = info.get("routes", [])
	var snap: Dictionary = info.get("snap", {})
	var blackout_feature := snap.has("blackout_left")
	var power_on := blackout_feature and float(snap.get("blackout_left", 0.0)) <= 0.0
	var res := _objective_line_for(me, routes, _local_pid, blackout_feature, power_on)
	var text := str(res["text"])
	var visible_now := text != "" and not _tutorial_mode and not bool(info.get("paused", false)) and not bool(info.get("hidden", false))
	if not visible_now:
		_obj_line_sig = ""
		_obj_line_shown = false
		if _obj_line.visible:
			_obj_line.visible = false
		return
	var action := bool(res["action"])
	var col: Color = D.AMBER_GLOW if action else D.TEXT
	var sig := "%s|%s" % [text, str(action)]
	if sig != _obj_line_sig:
		_obj_line_sig = sig
		if _obj_line_label.text != text:
			_obj_line_label.text = text
		_obj_line_label.add_theme_color_override("font_color", col)
		_obj_line_dot.color = D.AMBER if action else D.MUTED
	if not _obj_line.visible:
		_obj_line.visible = true
		# Entrada única por partida: fade curto de 0,6 s depois de o cenário abrir.
		if not _obj_line_intro:
			_obj_line_intro = true
			_obj_line.modulate.a = 0.0
			var tw := create_tween()
			tw.tween_interval(0.4)
			tw.tween_property(_obj_line, "modulate:a", 1.0, 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		else:
			_obj_line.modulate.a = 1.0
	_obj_line_shown = true

func show_gate_alarm(route_name: String, player_name: String, by_pid: int) -> void:
	show_alert("ALARME · %s abriu %s" % [player_name, route_name], D.AMBER, 3.2)
	_route_flash["name:" + route_name] = 1.5

func _build_extract() -> void:
	_extract_wrap = CenterContainer.new()
	_extract_wrap.anchor_left = 0.5
	_extract_wrap.anchor_right = 0.5
	_extract_wrap.anchor_top = 0.5
	_extract_wrap.anchor_bottom = 0.5
	_extract_wrap.offset_left = -110
	_extract_wrap.offset_right = 110
	_extract_wrap.offset_top = 34
	_extract_wrap.offset_bottom = 160
	_extract_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_extract_wrap.visible = false
	_hud_root.add_child(_extract_wrap)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_extract_ring = W.ExtractRing.new()
	_extract_ring.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(_extract_ring)
	var pill := PanelContainer.new()
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var psb := D.style_panel(Color(D.INK_DEEP.r, D.INK_DEEP.g, D.INK_DEEP.b, 0.86), Color(D.LINE_HI.r, D.LINE_HI.g, D.LINE_HI.b, 0.9), 4, 1, 0)
	psb.content_margin_left = 10
	psb.content_margin_right = 10
	psb.content_margin_top = 3
	psb.content_margin_bottom = 3
	pill.add_theme_stylebox_override("panel", psb)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 7)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_extract_pct = D.heading("EXTRAINDO 0%", D.FS_TINY, D.TEXT)
	hb.add_child(_extract_pct)
	pill.add_child(hb)
	v.add_child(pill)
	_extract_wrap.add_child(v)

func _build_channel() -> void:
	_chan_wrap = CenterContainer.new()
	_chan_wrap.anchor_left = 0.5
	_chan_wrap.anchor_right = 0.5
	_chan_wrap.anchor_top = 0.5
	_chan_wrap.anchor_bottom = 0.5
	_chan_wrap.offset_left = -170
	_chan_wrap.offset_right = 170
	_chan_wrap.offset_top = 34
	_chan_wrap.offset_bottom = 160
	_chan_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chan_wrap.visible = false
	_hud_root.add_child(_chan_wrap)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chan_ring = W.ExtractRing.new()
	_chan_ring.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(_chan_ring)
	var pill := PanelContainer.new()
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var psb := D.style_panel(Color(D.INK_DEEP.r, D.INK_DEEP.g, D.INK_DEEP.b, 0.86), Color(D.LINE_HI.r, D.LINE_HI.g, D.LINE_HI.b, 0.9), 4, 1, 0)
	psb.content_margin_left = 10
	psb.content_margin_right = 10
	psb.content_margin_top = 3
	psb.content_margin_bottom = 3
	pill.add_theme_stylebox_override("panel", psb)
	_chan_pct = D.heading("", D.FS_TINY, D.TEXT)
	_chan_pct.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pill.add_child(_chan_pct)
	v.add_child(pill)
	_chan_wrap.add_child(v)

func _build_inventory() -> void:
	var wrap := Control.new()
	wrap.anchor_left = 0.0
	wrap.anchor_right = 0.0
	wrap.anchor_top = 1.0
	wrap.anchor_bottom = 1.0
	wrap.offset_left = 16
	wrap.offset_right = 528
	wrap.offset_top = -116
	wrap.offset_bottom = -16
	wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.add_child(wrap)

	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.add_theme_constant_override("separation", 8)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrap.add_child(v)

	var st_row := HBoxContainer.new()
	st_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stamina_label = D.heading("FÔLEGO", D.FS_TINY, D.MUTED)
	_stamina_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	st_row.add_child(_stamina_label)
	_stamina_pct = D.heading("100%", D.FS_TINY, D.MUTED)
	st_row.add_child(_stamina_pct)
	v.add_child(st_row)

	_stamina_bar = W.SegmentBar.new(14, 10.0)
	v.add_child(_stamina_bar)

	_inv_bar = HBoxContainer.new()
	_inv_bar.add_theme_constant_override("separation", 10)
	_inv_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(_inv_bar)

	for i in CFG.INVENTORY_SIZE:
		var slot := PanelContainer.new()
		slot.custom_minimum_size = Vector2(164, 64)
		slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sb := D.style_panel(Color(D.PANEL.r, D.PANEL.g, D.PANEL.b, 0.92), D.LINE, 5, 1, 8)
		sb.content_margin_left = 10
		sb.content_margin_right = 10
		slot.add_theme_stylebox_override("panel", sb)
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 8)
		hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var icon = W.ItemIcon.new("", 26.0)
		icon.visible = false
		hb.add_child(icon)
		var vv := VBoxContainer.new()
		vv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vv.alignment = BoxContainer.ALIGNMENT_CENTER
		vv.add_theme_constant_override("separation", 1)
		vv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var top_row := HBoxContainer.new()
		top_row.add_theme_constant_override("separation", 6)
		top_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var kc := D.keycap(str(i + 1), D.FS_TINY)
		kc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top_row.add_child(kc)
		var sub := D.label("VAZIO", D.FS_TINY, D.FAINT)
		sub.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		top_row.add_child(sub)
		vv.add_child(top_row)
		var nm := D.heading("—", D.FS_SMALL, D.MUTED)
		nm.clip_text = true
		nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		vv.add_child(nm)
		hb.add_child(vv)
		slot.add_child(hb)
		_inv_bar.add_child(slot)
		_inv_slots.append({
			"panel": slot, "sb": sb, "icon": icon, "name": nm, "sub": sub,
			"key_lbl": kc.get_child(0) as Label, "key_sb": kc.get_theme_stylebox("panel") as StyleBoxFlat,
			"state": "",
		})

func _build_hints() -> void:
	_hints_panel = PanelContainer.new()
	_hints_panel.anchor_left = 1.0
	_hints_panel.anchor_right = 1.0
	_hints_panel.anchor_top = 1.0
	_hints_panel.anchor_bottom = 1.0
	_hints_panel.offset_left = -14
	_hints_panel.offset_right = -14
	_hints_panel.offset_top = -10
	_hints_panel.offset_bottom = -10
	_hints_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_hints_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_hints_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := D.style_panel(Color(D.INK_DEEP.r, D.INK_DEEP.g, D.INK_DEEP.b, 0.55), Color(0, 0, 0, 0), 3, 0, 0)
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 3
	sb.content_margin_bottom = 3
	_hints_panel.add_theme_stylebox_override("panel", sb)
	_hints_label = D.label("WASD mover · Shift correr · Espaço pular · C agachar · E interagir · Clique usar · Q trocar · G descartar · Esc menu", D.FS_TINY, D.MUTED)
	_hints_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hints_panel.add_child(_hints_label)
	_hud_root.add_child(_hints_panel)

## Esconde a dica de controles do rodapé (some sozinha após ~22 s ou no primeiro uso).
func dismiss_hints() -> void:
	_hints_left = 0.0
	if _hints_panel != null and _hints_panel.visible:
		_hints_panel.visible = false

func _build_overlay_column() -> void:
	_overlay_col = VBoxContainer.new()
	_overlay_col.anchor_left = 0.5
	_overlay_col.anchor_right = 0.5
	_overlay_col.offset_left = -400
	_overlay_col.offset_right = 400
	_overlay_col.offset_top = 166
	_overlay_col.offset_bottom = 460
	_overlay_col.add_theme_constant_override("separation", 8)
	_overlay_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.add_child(_overlay_col)

	# Banner de alerta
	_alert_banner = PanelContainer.new()
	_alert_banner.visible = false
	_alert_banner.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_alert_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_alert_sb = W.banner_style(D.AMBER)
	_alert_banner.add_theme_stylebox_override("panel", _alert_sb)
	var ahb := HBoxContainer.new()
	ahb.add_theme_constant_override("separation", 10)
	ahb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_alert_icon = W.Icon.new("alert", D.AMBER, 18.0)
	ahb.add_child(_alert_icon)
	_alert_label = D.heading("", D.FS_H2, D.AMBER)
	ahb.add_child(_alert_label)
	_alert_banner.add_child(ahb)
	_overlay_col.add_child(_alert_banner)

	# Aviso do vigia: discreto, sem seta nem direção — só quando ele persegue você.
	_guard_strip = PanelContainer.new()
	_guard_strip.visible = false
	_guard_strip.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_guard_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_guard_sb = D.style_panel(Color(D.INK_DEEP.r, D.INK_DEEP.g, D.INK_DEEP.b, 0.88), Color(D.DANGER.r, D.DANGER.g, D.DANGER.b, 0.40), 4, 1, 0)
	_guard_sb.border_width_left = 2
	_guard_sb.border_color = D.DANGER
	_guard_sb.content_margin_left = 12
	_guard_sb.content_margin_right = 16
	_guard_sb.content_margin_top = 5
	_guard_sb.content_margin_bottom = 5
	_guard_strip.add_theme_stylebox_override("panel", _guard_sb)
	var ghb := HBoxContainer.new()
	ghb.add_theme_constant_override("separation", 8)
	ghb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_guard_arrow = W.Icon.new("alert", D.DANGER, 14.0)
	ghb.add_child(_guard_arrow)
	var gv := VBoxContainer.new()
	gv.add_theme_constant_override("separation", 0)
	gv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_guard_label = D.heading("VIGIA ATRÁS DE VOCÊ", D.FS_SMALL, D.DANGER)
	gv.add_child(_guard_label)
	_guard_sub = D.label("Corra ou esconda-se", D.FS_TINY, D.MUTED)
	gv.add_child(_guard_sub)
	ghb.add_child(gv)
	_guard_strip.add_child(ghb)
	_overlay_col.add_child(_guard_strip)

	# Toasts
	_toasts_box = VBoxContainer.new()
	_toasts_box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_toasts_box.add_theme_constant_override("separation", 6)
	_toasts_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay_col.add_child(_toasts_box)

func _build_feed() -> void:
	_feed_box = VBoxContainer.new()
	_feed_box.anchor_left = 1.0
	_feed_box.anchor_right = 1.0
	_feed_box.offset_left = -312
	_feed_box.offset_right = -14
	_feed_box.offset_top = 54
	_feed_box.offset_bottom = 320
	_feed_box.add_theme_constant_override("separation", 4)
	_feed_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.add_child(_feed_box)

# ---------------------------------------------------------------------------
# Onboarding: cartão de objetivo (treino) e dica contextual
# ---------------------------------------------------------------------------

func _build_objective() -> void:
	_objective_card = PanelContainer.new()
	_objective_card.anchor_left = 1.0
	_objective_card.anchor_right = 1.0
	_objective_card.anchor_top = 0.0
	_objective_card.anchor_bottom = 0.0
	_objective_card.offset_left = -312
	_objective_card.offset_right = -14
	_objective_card.offset_top = 54
	_objective_card.offset_bottom = 54
	_objective_card.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_objective_card.grow_vertical = Control.GROW_DIRECTION_END
	_objective_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_objective_card.visible = false
	var sb := W.card_style(Color(D.PANEL.r, D.PANEL.g, D.PANEL.b, 0.92), Color(D.LINE.r, D.LINE.g, D.LINE.b, 0.9), 6, 10, Color(0, 0, 0, 0.30), 8)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 9
	sb.content_margin_bottom = 10
	_objective_card.add_theme_stylebox_override("panel", sb)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 5)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var head := HBoxContainer.new()
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_theme_constant_override("separation", 8)
	_obj_step_lbl = W.section("TREINO · PASSO 1 DE 5", D.AMBER)
	_obj_step_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_obj_step_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(_obj_step_lbl)
	_obj_dots = D.label("●○○○○", D.FS_TINY, D.AMBER)
	_obj_dots.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(_obj_dots)
	v.add_child(head)
	_obj_title = D.heading("", D.FS_BODY, D.TEXT)
	_obj_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_obj_title)
	_obj_body = D.label("", D.FS_SMALL, D.MUTED)
	_obj_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_obj_body.custom_minimum_size = Vector2(266, 0)
	v.add_child(_obj_body)
	_objective_card.add_child(v)
	_hud_root.add_child(_objective_card)

## Atualiza o cartão de objetivo do treino (só toca na UI quando o texto muda).
func set_objective(step: int, total: int, title: String, body: String, on: bool = true) -> void:
	if _objective_card == null:
		return
	var sig := "%s|%d|%d|%s|%s" % [str(on), step, total, title, body]
	if sig == _obj_sig:
		return
	_obj_sig = sig
	_obj_card_on = on
	var card_vis := on and not _hidden_now
	if _objective_card.visible != card_vis:
		_objective_card.visible = card_vis
	if not on:
		return
	_obj_step_lbl.text = "TREINO · PASSO %d DE %d" % [step, total]
	var dots := ""
	for i in total:
		dots += "●" if i < step else "○"
	_obj_dots.text = dots
	_obj_title.text = title
	_obj_body.text = body

## Modo treino: HUD enxuta — sem placar de fugitivos, cartão de modo nem feed.
func set_tutorial_mode(on: bool) -> void:
	_tutorial_mode = on
	if _card_board != null:
		_card_board.visible = not on
	if _card_mode != null:
		_card_mode.visible = not on
	if _feed_box != null:
		_feed_box.visible = not on

func _build_tip() -> void:
	_tip_wrap = CenterContainer.new()
	_tip_wrap.anchor_left = 0.0
	_tip_wrap.anchor_right = 1.0
	_tip_wrap.anchor_top = 1.0
	_tip_wrap.anchor_bottom = 1.0
	_tip_wrap.offset_top = -96
	_tip_wrap.offset_bottom = -60
	_tip_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.add_child(_tip_wrap)
	_tip_panel = PanelContainer.new()
	_tip_panel.visible = false
	_tip_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tip_panel.add_theme_stylebox_override("panel", W.toast_style(D.AMBER))
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(W.icon_badge("info", D.AMBER, 11.0))
	_tip_label = D.label("", D.FS_SMALL, D.TEXT)
	_tip_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(_tip_label)
	_tip_panel.add_child(hb)
	_tip_wrap.add_child(_tip_panel)

## Mostra uma dica curta — uma por vez. Retorna false se já há uma na tela.
func show_tip(id: String, text: String, duration: float = 4.4) -> bool:
	if _tip_panel == null or _tip_time > 0.0:
		return false
	_tip_time = duration
	_tip_label.text = text
	if _tip_tween != null and _tip_tween.is_valid():
		_tip_tween.kill()
	_tip_panel.visible = true
	_tip_panel.modulate.a = 0.0
	_tip_tween = create_tween()
	_tip_tween.tween_property(_tip_panel, "modulate:a", 1.0, D.T_FAST + 0.02).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	return true

func tip_busy() -> bool:
	return _tip_time > 0.0

# ---------------------------------------------------------------------------
# Overlays: pausa, resultado, conexão, sala de espera
# ---------------------------------------------------------------------------

func _overlay_base() -> Control:
	var panel := Control.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.visible = false
	_root.add_child(panel)
	panel.add_child(W.dim_layer(0.72))
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.add_child(cc)
	return panel

func _center_cc(panel: Control) -> CenterContainer:
	for c in panel.get_children():
		if c is CenterContainer:
			return c
	return null

func _build_pause() -> void:
	_pause_panel = _overlay_base()
	var cc := _center_cc(_pause_panel)
	var card := PanelContainer.new()
	var sb := D.style_glow(D.PANEL, D.LINE_HI, 8, 1, 0, Color(0, 0, 0, 0.55), 26)
	sb.content_margin_left = 26
	sb.content_margin_right = 26
	sb.content_margin_top = 22
	sb.content_margin_bottom = 22
	card.add_theme_stylebox_override("panel", sb)
	cc.add_child(card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 13)
	v.custom_minimum_size = Vector2(470, 0)
	card.add_child(v)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	var bar := ColorRect.new()
	bar.color = D.AMBER
	bar.custom_minimum_size = Vector2(3, 14)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(bar)
	_pause_tag = D.heading("PARTIDA PAUSADA", D.FS_TINY, D.AMBER)
	head.add_child(_pause_tag)
	v.add_child(head)
	_pause_title = D.title("PAUSA", 40, D.AMBER)
	_pause_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	v.add_child(_pause_title)
	_pause_hint = D.label("", D.FS_SMALL, D.MUTED)
	_pause_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_pause_hint)
	v.add_child(D.divider())
	_pause_btn_resume = W.button("Continuar", "primary", 470, 48)
	_pause_btn_resume.pressed.connect(func(): resume_requested.emit())
	v.add_child(_pause_btn_resume)

	var settings := PanelContainer.new()
	settings.add_theme_stylebox_override("panel", W.soft_style(12))
	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 10)
	settings.add_child(sv)
	sv.add_child(W.section("AJUSTES RÁPIDOS"))
	var srow := HBoxContainer.new()
	srow.add_theme_constant_override("separation", 10)
	var sl := D.label("Sensibilidade", D.FS_SMALL, D.TEXT)
	sl.custom_minimum_size = Vector2(140, 0)
	srow.add_child(sl)
	_sens_slider = HSlider.new()
	_sens_slider.min_value = 0.0004
	_sens_slider.max_value = 0.008
	_sens_slider.step = 0.0001
	_sens_slider.value = Settings.mouse_sensitivity
	_sens_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sens_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_sens_slider.custom_minimum_size = Vector2(0, 22)
	_sens_slider.focus_mode = Control.FOCUS_ALL
	W.style_slider(_sens_slider)
	_sens_slider.value_changed.connect(_on_sens_changed)
	srow.add_child(_sens_slider)
	_sens_value = D.heading("%.1f" % (Settings.mouse_sensitivity * 1000.0), D.FS_SMALL, D.AMBER_GLOW)
	_sens_value.custom_minimum_size = Vector2(44, 0)
	_sens_value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	srow.add_child(_sens_value)
	sv.add_child(srow)
	_fullscreen_check = W.toggle_button("Tela cheia", 40)
	_fullscreen_check.toggled.connect(_on_fullscreen_toggled)
	sv.add_child(_fullscreen_check)
	v.add_child(settings)

	_pause_btn_exit = W.button("Sair para o menu", "danger", 470, 46)
	_pause_btn_exit.pressed.connect(func(): exit_requested.emit())
	v.add_child(_pause_btn_exit)

	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	foot.add_theme_constant_override("separation", 6)
	var kc := D.keycap("ESC", D.FS_TINY)
	foot.add_child(kc)
	_pause_foot_label = D.label("continuar", D.FS_TINY, D.FAINT)
	foot.add_child(_pause_foot_label)
	v.add_child(foot)

func _stat_tile(caption: String) -> Dictionary:
	var tile := PanelContainer.new()
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tile.add_theme_stylebox_override("panel", W.soft_style(8))
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 0)
	tile.add_child(tv)
	var val := D.title("—", 26, D.TEXT)
	tv.add_child(val)
	var cap := W.section(caption)
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tv.add_child(cap)
	return {"tile": tile, "value": val}

func _build_result() -> void:
	_result_panel = _overlay_base()
	var cc := _center_cc(_result_panel)
	var card := PanelContainer.new()
	var sb := D.style_glow(D.PANEL, D.LINE_HI, 8, 1, 0, Color(0, 0, 0, 0.55), 26)
	sb.content_margin_left = 26
	sb.content_margin_right = 26
	sb.content_margin_top = 22
	sb.content_margin_bottom = 22
	card.add_theme_stylebox_override("panel", sb)
	cc.add_child(card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 11)
	v.custom_minimum_size = Vector2(560, 0)
	card.add_child(v)

	_result_tag = W.section("FIM DE PARTIDA")
	_result_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_result_tag)
	_result_title = D.title("", 42, D.AMBER)
	_result_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_result_title)
	_result_sub = D.label("", D.FS_BODY, D.TEXT)
	_result_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_result_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_result_sub)
	_result_score = D.label("", D.FS_SMALL, D.MUTED)
	_result_score.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_result_score)
	_result_coins = D.heading("", D.FS_SMALL + 1, D.AMBER_GLOW)
	_result_coins.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_result_coins.visible = false
	v.add_child(_result_coins)
	_result_recap_box = VBoxContainer.new()
	_result_recap_box.add_theme_constant_override("separation", 6)
	_result_recap_box.visible = false
	v.add_child(_result_recap_box)
	v.add_child(D.divider())

	_result_stats_wrap = HBoxContainer.new()
	_result_stats_wrap.add_theme_constant_override("separation", 10)
	v.add_child(_result_stats_wrap)
	var t1 := _stat_tile("TEMPO")
	_stat_time = t1["value"]
	_result_stats_wrap.add_child(t1["tile"])
	var t2 := _stat_tile("CAPTURAS")
	_stat_caps = t2["value"]
	_result_stats_wrap.add_child(t2["tile"])
	var t3 := _stat_tile("ESCAPARAM")
	_stat_escaped = t3["value"]
	_result_stats_wrap.add_child(t3["tile"])

	_result_rank_wrap = VBoxContainer.new()
	_result_rank_wrap.add_theme_constant_override("separation", 6)
	v.add_child(_result_rank_wrap)
	var rhead := HBoxContainer.new()
	rhead.add_theme_constant_override("separation", 8)
	var h0 := W.section("")
	h0.custom_minimum_size = Vector2(22, 0)
	rhead.add_child(h0)
	var h1 := W.section("")
	h1.custom_minimum_size = Vector2(8, 0)
	rhead.add_child(h1)
	var h2 := W.section("FUGITIVO")
	h2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rhead.add_child(h2)
	var h3 := W.section("CAPTURAS")
	h3.custom_minimum_size = Vector2(78, 0)
	h3.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rhead.add_child(h3)
	var h4 := W.section("STATUS")
	h4.custom_minimum_size = Vector2(92, 0)
	h4.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rhead.add_child(h4)
	_result_rank_wrap.add_child(rhead)
	_result_rank_box = VBoxContainer.new()
	_result_rank_box.add_theme_constant_override("separation", 4)
	_result_rank_wrap.add_child(_result_rank_box)

	var bdiv := D.divider()
	v.add_child(bdiv)
	var bts := HBoxContainer.new()
	bts.add_theme_constant_override("separation", 10)
	v.add_child(bts)
	_result_btn_again = W.button("Jogar novamente", "primary", 0, 48)
	_result_btn_again.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_result_btn_again.pressed.connect(func(): restart_requested.emit())
	bts.add_child(_result_btn_again)
	_result_btn_menu = W.button("Menu principal", "secondary", 0, 48)
	_result_btn_menu.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_result_btn_menu.pressed.connect(func(): exit_requested.emit())
	bts.add_child(_result_btn_menu)

func _build_connect() -> void:
	_connect_panel = _overlay_base()
	var cc := _center_cc(_connect_panel)
	var card := PanelContainer.new()
	var sb := D.style_glow(D.PANEL, D.LINE_HI, 8, 1, 0, Color(0, 0, 0, 0.55), 26)
	sb.content_margin_left = 26
	sb.content_margin_right = 26
	sb.content_margin_top = 24
	sb.content_margin_bottom = 24
	card.add_theme_stylebox_override("panel", sb)
	cc.add_child(card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	v.custom_minimum_size = Vector2(400, 0)
	card.add_child(v)
	_connect_spinner = W.Icon.new("spinner", D.AMBER, 36.0)
	v.add_child(_connect_spinner)
	_connect_heading = D.heading("CONECTANDO", D.FS_SMALL, D.AMBER)
	_connect_heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_connect_heading)
	_connect_label = D.label("Conectando...", D.FS_BODY, D.TEXT)
	_connect_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_connect_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_connect_label)
	v.add_child(D.divider())
	_connect_btn = W.button("Voltar", "secondary", 400, 46)
	_connect_btn.pressed.connect(func(): exit_requested.emit())
	v.add_child(_connect_btn)

func _build_lobby() -> void:
	_lobby_panel = _overlay_base()
	var cc := _center_cc(_lobby_panel)
	var card := PanelContainer.new()
	var sb := D.style_glow(D.PANEL, D.LINE_HI, 8, 1, 0, Color(0, 0, 0, 0.55), 26)
	sb.content_margin_left = 24
	sb.content_margin_right = 24
	sb.content_margin_top = 22
	sb.content_margin_bottom = 22
	card.add_theme_stylebox_override("panel", sb)
	cc.add_child(card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	v.custom_minimum_size = Vector2(568, 0)
	card.add_child(v)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	var hv := VBoxContainer.new()
	hv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hv.add_theme_constant_override("separation", 2)
	var tag_row := HBoxContainer.new()
	tag_row.add_theme_constant_override("separation", 8)
	var bar := ColorRect.new()
	bar.color = D.AMBER
	bar.custom_minimum_size = Vector2(3, 14)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag_row.add_child(bar)
	tag_row.add_child(W.section("SALA PRIVADA", D.AMBER))
	hv.add_child(tag_row)
	var title := D.title("SALA DE ESPERA", 34, D.AMBER)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	hv.add_child(title)
	head.add_child(hv)
	var pill := PanelContainer.new()
	pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var pill_sb := D.style_panel(Color(D.INK_DEEP.r, D.INK_DEEP.g, D.INK_DEEP.b, 0.72), D.LINE, 4, 1, 0)
	pill_sb.content_margin_left = 9
	pill_sb.content_margin_right = 10
	pill_sb.content_margin_top = 4
	pill_sb.content_margin_bottom = 4
	pill.add_theme_stylebox_override("panel", pill_sb)
	var pill_hb := HBoxContainer.new()
	pill_hb.add_theme_constant_override("separation", 6)
	_lobby_net_dot = D.dot(D.INFO, 6.0)
	pill_hb.add_child(_lobby_net_dot)
	_lobby_net_label = D.heading("ONLINE · SALA PRIVADA", D.FS_TINY, D.MUTED)
	pill_hb.add_child(_lobby_net_label)
	pill.add_child(pill_hb)
	head.add_child(pill)
	v.add_child(head)

	_lobby_hint = D.label("", D.FS_SMALL, D.MUTED)
	_lobby_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_lobby_hint)
	v.add_child(D.divider())
	_lobby_slots_box = VBoxContainer.new()
	_lobby_slots_box.add_theme_constant_override("separation", 6)
	v.add_child(_lobby_slots_box)

	var status_panel := PanelContainer.new()
	status_panel.add_theme_stylebox_override("panel", W.soft_style(10))
	var shb := HBoxContainer.new()
	shb.add_theme_constant_override("separation", 8)
	var sdot := D.dot(D.AMBER, 7.0)
	shb.add_child(sdot)
	_lobby_status = D.label("", D.FS_SMALL, D.TEXT)
	_lobby_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lobby_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	shb.add_child(_lobby_status)
	status_panel.add_child(shb)
	v.add_child(status_panel)

	var bts := HBoxContainer.new()
	bts.add_theme_constant_override("separation", 10)
	v.add_child(bts)
	_lobby_btns = bts
	_lobby_btn_start = W.button("Iniciar partida", "primary", 0, 48)
	_lobby_btn_start.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lobby_btn_start.pressed.connect(func(): start_requested.emit())
	bts.add_child(_lobby_btn_start)
	_lobby_btn_leave = W.button("Sair da sala", "secondary", 170, 48)
	_lobby_btn_leave.pressed.connect(func(): exit_requested.emit())
	bts.add_child(_lobby_btn_leave)

# ---------------------------------------------------------------------------
# Sinais internos
# ---------------------------------------------------------------------------

func _on_sens_changed(value: float) -> void:
	Settings.mouse_sensitivity = value
	Settings.save_settings()
	_sens_value.text = "%.1f" % (value * 1000.0)

func _on_fullscreen_toggled(on: bool) -> void:
	Settings.fullscreen = on
	Settings.save_settings()
	Settings.apply_fullscreen()
	_refresh_fullscreen_text()

func _refresh_fullscreen_text() -> void:
	if _fullscreen_check == null:
		return
	var on := bool(Settings.fullscreen)
	_fullscreen_check.text = "Tela cheia    ·    %s" % ("ATIVADA" if on else "DESATIVADA")

# ---------------------------------------------------------------------------
# API chamada pelo GameView
# ---------------------------------------------------------------------------

func show_pause(on: bool, online: bool = false, title: String = "PAUSA") -> void:
	_pause_panel.visible = on
	_pause_title.text = title
	_pause_tag.text = "PARTIDA ONLINE" if online else "PARTIDA PAUSADA"
	if online:
		_pause_hint.text = "Partida online em andamento — o jogo continua enquanto este menu está aberto."
		_pause_btn_resume.text = "Fechar menu"
		_pause_btn_exit.text = "Sair da partida"
		_pause_foot_label.text = "fechar menu"
	else:
		_pause_hint.text = "A partida está pausada."
		_pause_btn_resume.text = "Continuar"
		_pause_btn_exit.text = "Sair para o menu"
		_pause_foot_label.text = "continuar"
	if on:
		_sens_slider.set_value_no_signal(Settings.mouse_sensitivity)
		_sens_value.text = "%.1f" % (Settings.mouse_sensitivity * 1000.0)
		_fullscreen_check.set_pressed_no_signal(Settings.fullscreen)
		_refresh_fullscreen_text()
		_pause_panel.modulate.a = 0.0
		var tw := create_tween()
		tw.tween_property(_pause_panel, "modulate:a", 1.0, D.T_BASE).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_pause_btn_resume.grab_focus.call_deferred()
	else:
		_pause_panel.modulate.a = 1.0

func show_result(data: Dictionary) -> void:
	var was_visible := _result_panel.visible
	_result_panel.visible = true
	_result_title.text = str(data.get("title", ""))
	_result_title.add_theme_color_override("font_color", data.get("color", D.TEXT))
	_result_sub.text = str(data.get("subtitle", ""))
	var score := str(data.get("score", ""))
	_result_score.text = score
	_result_score.visible = score != ""
	if data.has("coins"):
		var gained := int(data.get("coins", 0))
		var coins_txt := "MOEDAS +%d" % gained
		var prof: Variant = get_node_or_null("/root/Profile")
		if prof != null:
			coins_txt += "  ·  total: %d" % int(prof.coins)
		_result_coins.text = coins_txt
		_result_coins.visible = true
	else:
		_result_coins.visible = false
	_result_btn_again.visible = bool(data.get("can_restart", false))
	_result_btn_again.text = str(data.get("restart_text", "Jogar novamente"))
	_result_btn_menu.text = str(data.get("menu_text", "Menu principal"))
	_fill_recap(data.get("recap", []))
	_fill_result()
	if not was_visible:
		_result_panel.modulate.a = 0.0
		var tw := create_tween()
		tw.tween_property(_result_panel, "modulate:a", 1.0, D.T_BASE).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	else:
		_result_panel.modulate.a = 1.0

func hide_result() -> void:
	_result_panel.visible = false

## Lista curta de recapitulação (usada no fim do treino).
func _fill_recap(items: Array) -> void:
	for c in _result_recap_box.get_children():
		_result_recap_box.remove_child(c)
		c.queue_free()
	_result_recap_box.visible = not items.is_empty()
	for it in items:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var bullet := D.label("›", D.FS_SMALL, D.AMBER)
		bullet.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		row.add_child(bullet)
		var lbl := D.label(str(it), D.FS_SMALL, D.TEXT)
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(lbl)
		_result_recap_box.add_child(row)

func show_connection(text: String, button_text: String = "Voltar") -> void:
	_connect_panel.visible = true
	_connect_label.text = text
	_connect_btn.text = button_text
	var lower := text.to_lower()
	var is_error := lower.contains("tentar novamente") or lower.contains("erro") or lower.contains("falha") or lower.contains("recus")
	if is_error:
		_connect_spinner.set_kind("alert", D.DANGER)
		_connect_heading.text = "CONEXÃO INTERROMPIDA"
		_connect_heading.add_theme_color_override("font_color", D.DANGER)
	else:
		_connect_spinner.set_kind("spinner", D.AMBER)
		_connect_heading.text = "CONECTANDO"
		_connect_heading.add_theme_color_override("font_color", D.AMBER)

func hide_connection() -> void:
	_connect_panel.visible = false

func show_lobby(info: Dictionary, is_host: bool, local_pid: int) -> void:
	_lobby_panel.visible = true
	_hud_root.visible = false
	_lobby_net_label.text = "ONLINE · SALA PRIVADA · HOST" if is_host else "ONLINE · SALA PRIVADA"
	_lobby_net_dot.color = D.INFO
	for c in _lobby_slots_box.get_children():
		_lobby_slots_box.remove_child(c)
		c.queue_free()
	var slots: Array = info.get("slots", [])
	var host_pid := int(info.get("host_pid", -1))
	var humans := 0
	for i in slots.size():
		var s: Dictionary = slots[i]
		var human := bool(s.get("human", false))
		if human:
			humans += 1
		var row := PanelContainer.new()
		row.custom_minimum_size = Vector2(0, 46)
		var row_bg := D.PANEL_HI if human else Color(D.PANEL_LO.r, D.PANEL_LO.g, D.PANEL_LO.b, 0.65)
		var row_border := D.LINE_HI if human else Color(D.LINE.r, D.LINE.g, D.LINE.b, 0.6)
		var row_sb := D.style_panel(row_bg, row_border, 5, 1, 0)
		row_sb.content_margin_left = 12
		row_sb.content_margin_right = 12
		row_sb.content_margin_top = 7
		row_sb.content_margin_bottom = 7
		row.add_theme_stylebox_override("panel", row_sb)
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 10)
		var dot: ColorRect = D.dot(D.PLAYER_COLORS[i % D.PLAYER_COLORS.size()], 10.0)
		if not human:
			dot.modulate.a = 0.45
		hb.add_child(dot)
		var pos_lbl := D.heading("Fugitivo %d" % (i + 1), D.FS_SMALL, D.MUTED)
		pos_lbl.custom_minimum_size = Vector2(86, 0)
		hb.add_child(pos_lbl)
		var name_text := str(s.get("name", "")) if human else "Vaga livre · bot assume"
		var name_lbl := D.heading(name_text, D.FS_BODY, D.TEXT) if human else D.label(name_text, D.FS_BODY, D.FAINT)
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_lbl.clip_text = true
		name_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		hb.add_child(name_lbl)
		if human and i == host_pid:
			hb.add_child(W.chip("ANFITRIÃO", D.AMBER))
		if human and i == local_pid:
			hb.add_child(W.chip("VOCÊ", D.OK))
		row.add_child(hb)
		_lobby_slots_box.add_child(row)
	_lobby_hint.text = "Compartilhe o endereço e a senha com seus amigos. Vagas vazias são preenchidas por bots. (%d/%d humanos)" % [humans, CFG.NET_MAX_PLAYERS]
	if is_host:
		_lobby_status.text = "Você é o anfitrião. Inicie a partida quando estiver pronto."
		_lobby_btn_start.visible = true
		_lobby_btn_start.disabled = false
		_lobby_btn_start.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_lobby_btn_leave.size_flags_horizontal = Control.SIZE_FILL
		_lobby_btn_leave.custom_minimum_size = Vector2(170, 48)
		_lobby_btns.alignment = BoxContainer.ALIGNMENT_BEGIN
		_lobby_btn_start.grab_focus.call_deferred()
	else:
		_lobby_status.text = "Aguardando o anfitrião iniciar a partida..."
		_lobby_btn_start.visible = false
		_lobby_btn_leave.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		_lobby_btn_leave.custom_minimum_size = Vector2(280, 48)
		_lobby_btns.alignment = BoxContainer.ALIGNMENT_CENTER

func hide_lobby() -> void:
	_lobby_panel.visible = false
	_hud_root.visible = true

func set_menu_visible(_any: bool) -> void:
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE

## Cosmético equipado (mochila): tinge só o marcador do jogador local.
func set_local_color(c: Color) -> void:
	_local_color = c

func add_toast(text: String, color: Color = D.TEXT) -> void:
	if text == "":
		return
	for t in _toasts:
		if str(t["text"]) == text and float(t["time"]) > 0.6 and not bool(t["closing"]):
			t["time"] = 2.4
			return
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	panel.add_theme_stylebox_override("panel", W.toast_style(color))
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 9)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(W.Icon.new(_toast_icon(color), color, 16.0))
	var lbl := D.label(text, D.FS_SMALL, D.TEXT)
	var text_w := 0.0
	if _font_regular != null:
		text_w = _font_regular.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, D.FS_SMALL).x
	var max_w := 560.0
	if text_w > max_w:
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl.custom_minimum_size = Vector2(max_w, 0)
	hb.add_child(lbl)
	panel.add_child(hb)
	_toasts_box.add_child(panel)
	panel.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(panel, "modulate:a", 1.0, D.T_FAST + 0.02).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_toasts.append({"panel": panel, "text": text, "time": 2.4, "closing": false})
	while _toasts.size() > 3:
		var old = _toasts.pop_front()
		if is_instance_valid(old["panel"]):
			old["panel"].queue_free()

func show_alert(text: String, color: Color = D.AMBER, duration: float = 3.0) -> void:
	if text == "":
		_hide_alert()
		return
	_alert_time = duration
	_alert_label.text = text
	_alert_label.add_theme_color_override("font_color", color)
	_alert_icon.set_kind(_alert_icon_for(color), color)
	var sb := W.banner_style(color)
	_alert_banner.add_theme_stylebox_override("panel", sb)
	_alert_sb = sb
	if _alert_tween != null and _alert_tween.is_valid():
		_alert_tween.kill()
	if not _alert_banner.visible:
		_alert_banner.visible = true
		_alert_banner.modulate.a = 0.0
		_alert_tween = create_tween()
		_alert_tween.tween_property(_alert_banner, "modulate:a", 1.0, D.T_FAST + 0.03).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	else:
		_alert_banner.modulate.a = 1.0
	_guard_strip.visible = false

func _hide_alert() -> void:
	_alert_time = 0.0
	if _alert_tween != null and _alert_tween.is_valid():
		_alert_tween.kill()
	if _alert_banner.visible:
		_alert_banner.visible = false
	_guard_strip.visible = _guard_wanted

func flash(color: Color = Color(0.9, 0.15, 0.15), alpha: float = 0.35) -> void:
	_flash_color = color
	_flash_alpha = alpha

func update_view(info: Dictionary) -> void:
	var snap: Dictionary = info.get("snap", {})
	if snap.is_empty():
		return
	var pid: int = int(info.get("pid", 0))
	_local_pid = pid
	var ps: Array = snap.get("players", [])
	var me: Dictionary = {}
	for p in ps:
		if int(p["id"]) == pid:
			me = p
			break
	_track_events(snap, ps)

	# --- Tempo (discreto) ---
	var left: float = float(snap.get("left", 0.0))
	var secs := int(ceil(left))
	var tstr := "%02d:%02d" % [secs / 60, secs % 60]
	if _timer_label.text != tstr:
		_timer_label.text = tstr
	var low := secs <= 30
	if low != _timer_low:
		_timer_low = low
		if low:
			_timer_sb.border_color = Color(D.AMBER.r, D.AMBER.g, D.AMBER.b, 0.70)
			_timer_sb.shadow_color = Color(D.AMBER, 0.14)
			_timer_sb.shadow_size = 7
		else:
			_timer_sb.border_color = D.LINE
			_timer_sb.shadow_color = Color(0.0, 0.0, 0.0, 0.35)
			_timer_sb.shadow_size = 10
			_timer_label.add_theme_color_override("font_color", D.TEXT)
	var match_total := float(snap.get("match_total", CFG.MATCH_TIME))
	if match_total <= 0.0:
		match_total = CFG.MATCH_TIME
	var bar_f := clampf(left / match_total, 0.0, 1.0)
	var bar_col: Color = D.AMBER if low else D.MUTED
	if absf(bar_f - _timer_bar_f) > 0.002 or bar_col != _timer_bar_col:
		_timer_bar_f = bar_f
		_timer_bar_col = bar_col
		_time_bar.set_value(bar_f, bar_col)

	# --- Faixa dos fugitivos: ponto + nome; só "escapou" é destacado ---
	var escaped_n := 0
	for p in ps:
		var i := int(p["id"])
		if i < 0 or i >= _board_rows.size():
			continue
		var mode := _mode_of(p)
		if mode == "escaped":
			escaped_n += 1
		_update_board_row(i, p, mode, i == pid)
	var esc_txt := "%d de %d já escaparam" % [escaped_n, maxi(CFG.PLAYER_COUNT, ps.size())]
	if _escaped_text != esc_txt:
		_escaped_text = esc_txt
		_escaped_label.text = esc_txt

	var online: bool = bool(info.get("online", false))
	var net_txt := str(info.get("net_label", "ONLINE" if online else "OFFLINE · BOTS"))
	if not online and not _tutorial_mode:
		# Offline: o selo discreto assume o nome do mapa escolhido.
		net_txt = "%s · OFFLINE" % Settings.map_name(str(Settings.map_id)).to_upper()
	var net_sig := net_txt + ("|1" if online else "|0")
	if net_sig != _net_sig:
		_net_sig = net_sig
		_net_label.text = net_txt
		_net_dot.color = D.INFO if online else D.FAINT
	if _show_fps:
		_fps_timer -= 1.0
		if _fps_timer <= 0.0:
			_fps_timer = 30.0
			_fps_label.text = "%d FPS" % Engine.get_frames_per_second()
	elif _fps_label.text != "":
		_fps_label.text = ""

	# --- Inventário e fôlego ---
	if not me.is_empty():
		_update_inventory(me.get("inv", []), int(me.get("sel", 0)))
		var stam := clampf(float(me.get("stam", 1.0)), 0.0, 1.0)
		_stamina_val = stam
		var pct := int(round(stam * 100.0))
		if pct != _stamina_pct_int:
			_stamina_pct_int = pct
			_stamina_pct.text = "%d%%" % pct
		var is_low := stam < 0.25
		if is_low != _stamina_low:
			_stamina_low = is_low
			var col: Color = D.DANGER if is_low else D.AMBER
			_stamina_bar.set_value(stam, col)
			_stamina_bar_val = stam
			_stamina_label.add_theme_color_override("font_color", D.DANGER if is_low else D.MUTED)
			_stamina_pct.add_theme_color_override("font_color", D.DANGER if is_low else D.MUTED)
			if not is_low:
				_stamina_label.modulate.a = 1.0
				_stamina_pct.modulate.a = 1.0
		elif absf(stam - _stamina_bar_val) > 0.003:
			_stamina_bar_val = stam
			_stamina_bar.set_value(stam, D.DANGER if is_low else D.AMBER, 0.0)
		if not is_low and _stamina_label.modulate.a != 1.0:
			_stamina_label.modulate.a = 1.0
			_stamina_pct.modulate.a = 1.0

	# --- Prompt, mira e indicadores ---
	var guard: Dictionary = snap.get("guard", {})
	var hidden_now := bool(info.get("hidden", false))
	_hidden_now = hidden_now
	var card_vis := _obj_card_on and not hidden_now
	if _objective_card.visible != card_vis:
		_objective_card.visible = card_vis
	var near_hidden := _guard_near_hidden(guard, me, hidden_now)
	var prompt: String = str(info.get("prompt", ""))
	_set_prompt(prompt)
	var ret_active := prompt != ""
	if _reticle.active != ret_active:
		_reticle.active = ret_active
	var blackout_left := maxf(0.0, float(snap.get("blackout_left", 0.0)))
	_update_chips(me, guard, near_hidden, blackout_left)
	_update_cabinet(snap)

	# --- Extração (anel junto à mira) ---
	var prog: float = float(info.get("progress", -1.0))
	var ext_on := prog >= 0.0
	if ext_on:
		var p2 := clampf(prog, 0.0, 1.0)
		if not _extract_on:
			_extract_on = true
			_extract_prog = p2
			_extract_pct_int = int(round(p2 * 100.0))
			_extract_wrap.visible = true
			_extract_ring.set_value(p2, D.AMBER)
			_extract_pct.text = "EXTRAINDO %d%%" % _extract_pct_int
		else:
			if absf(p2 - _extract_prog) > 0.004:
				_extract_prog = p2
				_extract_ring.set_value(p2, D.AMBER)
			var pi := int(round(p2 * 100.0))
			if pi != _extract_pct_int:
				_extract_pct_int = pi
				_extract_pct.text = "EXTRAINDO %d%%" % pi
	elif _extract_on:
		_extract_on = false
		_extract_wrap.visible = false

	# --- Canal (segurar E): anel compacto com verbo, % e segundos restantes ---
	var chan_on := _update_channel(me, info)
	# Durante a extração/canal o anel ocupa o centro; o prompt desce para não sobrepor.
	var ring_focus := ext_on or chan_on
	if _prompt_shifted != ring_focus:
		_prompt_shifted = ring_focus
		_prompt_wrap.offset_top = 170 if ring_focus else 38
		_prompt_wrap.offset_bottom = 216 if ring_focus else 84

	# --- Rotas de fuga: resumo compacto; detalhe só do que é seu ou está sob seu foco ---
	_update_routes(info.get("routes", []), ps, pid, str(info.get("route_focus", "")))
	_update_objective_line(me, info)

	# --- Aviso do vigia (só perseguição) ---
	_update_guard(guard, me)

	# --- Overlays de tela: interior do esconderijo (transição suave de 0,2 s) ---
	_hide_target = 1.0 if hidden_now else 0.0
	_hide_near_target = 1.0 if near_hidden else 0.0
	var spectator := bool(info.get("spectator", false))
	var ret_vis := not spectator and not hidden_now
	if _reticle.visible != ret_vis:
		_reticle.visible = ret_vis
	var hints_vis := not bool(info.get("paused", false)) and _hints_left > 0.0
	if _hints_panel.visible != hints_vis:
		_hints_panel.visible = hints_vis

# ---------------------------------------------------------------------------
# Atualizações internas
# ---------------------------------------------------------------------------

## Canal de segurar E: "ARROMBANDO 62% · 1,3 s" ou "PUXANDO O ALARME 40% · 0,7 s".
## Retorna true enquanto o anel está visível (o prompt desce para não sobrepor).
func _update_channel(me: Dictionary, info: Dictionary) -> bool:
	if me.is_empty() or bool(info.get("hidden", false)):
		_stop_channel()
		return false
	var chan := clampf(float(me.get("chan", 0.0)), 0.0, 1.0)
	var sab := clampf(float(me.get("sab", 0.0)), 0.0, 1.0)
	var is_sab := sab > 0.0 and sab >= chan
	var p := sab if is_sab else chan
	if p <= 0.0:
		_stop_channel()
		return false
	var head := ""
	var total := 0.0
	if is_sab:
		head = "PUXANDO O ALARME"
		total = SABOTAGE_TIME
	else:
		head = str(me.get("chan_verb", "")).to_upper()
		if head == "":
			head = "DESTRAVANDO"
		total = float(me.get("chan_total", 0.0))
		if total <= 0.0:
			total = 1.8
	var pct := int(round(p * 100.0))
	var rem := maxf(0.0, (1.0 - p) * total)
	var secs_str := ("%.1f" % rem).replace(".", ",")
	if not _chan_on:
		_chan_on = true
		_chan_sab = is_sab
		_chan_prog = p
		_chan_pct_int = pct
		_chan_secs_str = secs_str
		_chan_head = head
		_chan_label = "%s %d%% · %s s" % [head, pct, secs_str]
		_chan_wrap.visible = true
		_chan_ring.set_value(p, D.AMBER)
		_chan_pct.text = _chan_label
		return true
	if _chan_sab != is_sab or _chan_head != head:
		_chan_sab = is_sab
		_chan_head = head
		_chan_prog = p
		_chan_ring.set_value(p, D.AMBER)
	if absf(p - _chan_prog) > 0.004:
		_chan_prog = p
		_chan_ring.set_value(p, D.AMBER)
	if pct != _chan_pct_int or secs_str != _chan_secs_str:
		_chan_pct_int = pct
		_chan_secs_str = secs_str
		_chan_label = "%s %d%% · %s s" % [head, pct, secs_str]
		_chan_pct.text = _chan_label
	return true

func _stop_channel() -> void:
	if not _chan_on and not _chan_wrap.visible:
		return
	_chan_on = false
	_chan_prog = -1.0
	_chan_pct_int = -1
	_chan_secs_str = ""
	_chan_head = ""
	_chan_wrap.visible = false

## Fecha o anel do canal na hora (ex.: portão sabotado ou rota perdida na prisão).
func clear_channel_feedback() -> void:
	_stop_channel()
	_obj_line_sig = ""

func _guard_near_hidden(guard: Dictionary, me: Dictionary, hidden_now: bool) -> bool:
	if not hidden_now or me.is_empty() or guard.is_empty():
		return false
	var dx := float(guard.get("x", 0.0)) - float(me.get("x", 0.0))
	var dz := float(guard.get("z", 0.0)) - float(me.get("z", 0.0))
	return Vector2(dx, dz).length() <= 5.0

func _update_board_row(i: int, p: Dictionary, mode: String, is_me: bool) -> void:
	var row: Dictionary = _board_rows[i]
	var nm := _player_name(p)
	var suffix := ""
	if mode == "escaped":
		suffix = " · %dº" % _esc_order_of(p)
	var sig := "%s|%s|%s" % [nm, suffix, str(is_me)]
	if sig == str(_board_sig[i]):
		return
	_board_sig[i] = sig
	var lbl: Label = row["name"]
	lbl.text = nm + suffix
	var f := _font_semibold if is_me else _font_regular
	if f != null:
		lbl.add_theme_font_override("font", f)
	var nm_col: Color = D.AMBER_GLOW if is_me else D.TEXT
	if mode == "escaped":
		nm_col = D.OK if not is_me else D.AMBER_GLOW
	elif mode == "detained":
		nm_col = D.MUTED
	lbl.add_theme_color_override("font_color", nm_col)
	var row_sb: StyleBoxFlat = row["sb"]
	row_sb.bg_color = Color(D.AMBER.r, D.AMBER.g, D.AMBER.b, 0.07) if is_me else Color(0, 0, 0, 0)
	row_sb.border_color = Color(0, 0, 0, 0)
	var dot: ColorRect = row["dot"]
	if is_me and _local_color.a > 0.0:
		dot.color = _local_color
	dot.modulate.a = 0.40 if (mode == "detained" or mode == "escaped") else 1.0

func _mode_of(p: Dictionary) -> String:
	var mode := str(p.get("mode", "free"))
	if mode == "free" and _last_finished and _last_winner >= 0 and int(p.get("id", -1)) == _last_winner:
		return "escaped"
	return mode

## Ordem de saída (1 = primeiro): campo explícito do snapshot, senão a ordem
## observada nos snapshots (ou o vencedor legado do sim antigo).
func _esc_order_of(p: Dictionary) -> int:
	var id := int(p.get("id", -1))
	var ord := int(p.get("esc_order", 0))
	if ord <= 0:
		ord = int(p.get("order", 0))
	if ord <= 0:
		ord = _escape_order.find(id) + 1
	if ord <= 0 and _mode_of(p) == "escaped":
		ord = 1
	return ord

func _player_name(p: Dictionary) -> String:
	var nm := str(p.get("name", ""))
	if nm == "":
		var i := int(p.get("id", 0)) + 1
		nm = ("Bot %d" % i) if bool(p.get("bot", false)) else ("Fugitivo %d" % i)
	return nm

func _reset_match_stats() -> void:
	_prev_modes.clear()
	_captures.clear()
	_escape_order.clear()
	_prev_guard_stun = false

func _track_events(snap: Dictionary, ps: Array) -> void:
	var t: float = float(snap.get("t", 0.0))
	var left: float = float(snap.get("left", 0.0))
	if t + 0.01 < _last_t or left > _last_left + 5.0:
		_reset_match_stats()
	_last_t = t
	_last_left = left
	var mt := float(snap.get("match_total", CFG.MATCH_TIME))
	if mt > 0.0:
		_match_total = mt
	_last_winner = int(snap.get("winner", -1))
	_last_finished = bool(snap.get("finished", false))
	for p in ps:
		var id := int(p["id"])
		var mode := str(p.get("mode", "free"))
		if _prev_modes.has(id):
			var prev := str(_prev_modes[id])
			if prev == "free" and mode == "detained":
				_captures[id] = int(_captures.get(id, 0)) + 1
			elif prev != "escaped" and mode == "escaped":
				if not _escape_order.has(id):
					_escape_order.append(id)
				_push_feed("%s escapou (%dº)" % [_player_name(p), _esc_order_of(p)])
		if not _captures.has(id):
			_captures[id] = 0
		_prev_modes[id] = mode
	_prev_players = ps

func _parse_prompt(p: String) -> Dictionary:
	var sp := p.find("  ")
	if sp == 1:
		var key := p.substr(0, 1)
		if key == key.to_upper() and key != key.to_lower():
			return {"kind": "action", "key": key, "text": p.substr(sp + 2).strip_edges()}
	var upper := p.to_upper()
	if upper.begins_with("SEGURE E"):
		return {"kind": "action", "key": "E", "text": "SEGURE" + p.substr(8)}
	if upper.begins_with("TRANCADA") or upper.begins_with("ROTA FECHADA") or upper.begins_with("SEM ENERGIA"):
		return {"kind": "locked", "key": "", "text": p}
	return {"kind": "notice", "key": "", "text": p}

func _set_prompt(prompt: String) -> void:
	if prompt == "":
		if _prompt_sig != "":
			_prompt_sig = ""
			_prompt_card.visible = false
		return
	if _prompt_card.visible and prompt == _prompt_sig:
		return
	_prompt_sig = prompt
	var parsed := _parse_prompt(prompt)
	var kind := str(parsed["kind"])
	var text := str(parsed["text"])
	if _prompt_text.text != text:
		_prompt_text.text = text
	var col: Color = D.AMBER
	if kind == "action":
		_prompt_key.visible = true
		_prompt_icon.visible = false
		var k := str(parsed["key"])
		if _prompt_key_lbl.text != k:
			_prompt_key_lbl.text = k
		col = D.AMBER
	elif kind == "locked":
		_prompt_key.visible = false
		_prompt_icon.visible = true
		_prompt_icon.set_kind("lock", D.AMBER)
		col = D.AMBER
	else:
		_prompt_key.visible = false
		_prompt_icon.visible = true
		_prompt_icon.set_kind("info", D.MUTED)
		col = D.LINE_HI
	_prompt_card.add_theme_stylebox_override("panel", W.prompt_style(col, kind == "action"))
	if not _prompt_card.visible:
		_prompt_card.visible = true
		_prompt_card.modulate.a = 0.0
		var tw := create_tween()
		tw.tween_property(_prompt_card, "modulate:a", 1.0, D.T_FAST).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

## Indicadores permanentes: só ícones minúsculos e neutros (sem texto nem cor).
## Texto apenas para estados terminais (DETIDO/ESCAPOU/ESCONDIDO), para o
## alerta do vigia (âmbar discreto) e para o vigia perto do esconderijo.
func _update_chips(me: Dictionary, guard: Dictionary = {}, near_hidden: bool = false, blackout_left: float = 0.0) -> void:
	var mode := "" if me.is_empty() else str(me.get("mode", "free"))
	var det_left := 0
	if mode == "detained":
		det_left = int(ceil(float(me.get("det", 0.0))))
	var stun := not me.is_empty() and bool(me.get("stun", false))
	var slow := not me.is_empty() and bool(me.get("slow", false)) and mode == "free"
	var hid := not me.is_empty() and bool(me.get("hid", false))
	var crouch := not me.is_empty() and bool(me.get("crouch", false)) and not hid
	var alert_on := bool(guard.get("alert", false))
	var alert_left := int(ceil(float(guard.get("alert_left", 0.0)))) if alert_on else 0
	var near_ok := hid and near_hidden
	var out_left := int(ceil(maxf(0.0, blackout_left))) if blackout_left > 0.0 else 0
	var sig := "%s|%d|%s|%s|%s|%s|%s|%d|%s|%d" % [mode, det_left, str(stun), str(slow), str(hid), str(crouch), str(alert_on), alert_left, str(near_ok), out_left]
	if sig == _chips_sig:
		return
	_chips_sig = sig
	for c in _chips_box.get_children():
		_chips_box.remove_child(c)
		c.queue_free()
	if alert_on:
		_chips_box.add_child(W.chip(("ALERTA · %ds" % alert_left) if alert_left > 0 else "ALERTA", D.AMBER, D.FS_TINY))
	if out_left > 0:
		_chips_box.add_child(W.chip("LUZES FORA · %ds" % out_left, D.INFO, D.FS_TINY))
	if mode == "escaped":
		_chips_box.add_child(W.chip("ESCAPOU · ASSISTINDO", D.TEXT, D.FS_TINY))
	elif mode == "detained":
		_chips_box.add_child(W.chip(("DETIDO · %ds" % det_left) if det_left > 0 else "DETIDO", D.DANGER, D.FS_TINY))
	if stun:
		_chips_box.add_child(W.icon_badge("bolt"))
	if slow:
		_chips_box.add_child(W.icon_badge("wind"))
	if hid:
		_chips_box.add_child(W.chip("ESCONDIDO", D.MUTED, D.FS_TINY))
		if near_ok:
			_chips_box.add_child(W.chip("VIGIA PERTO", D.AMBER, D.FS_TINY))
	elif crouch:
		_chips_box.add_child(W.icon_badge("crouch"))

## Aviso do vigia: só quando ele está de fato perseguindo você (chase/capture).
## Sem seta nem direção — um aviso discreto, sem revelar posição.
func _update_guard(g: Dictionary, me: Dictionary) -> void:
	var gstate := str(g.get("state", ""))
	var active: bool = (gstate == "chase" or gstate == "capture") and not me.is_empty()
	_guard_wanted = active
	_guard_chasing = active
	if _alert_time > 0.0:
		if _guard_strip.visible:
			_guard_strip.visible = false
		return
	if _guard_strip.visible != active:
		_guard_strip.visible = active

func _col_near(a: Color, b: Color) -> bool:
	return absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b) < 0.3

func _color_icon_kind(color: Color) -> String:
	if _col_near(color, D.DANGER):
		return "alert"
	if _col_near(color, D.OK):
		return "check"
	if _col_near(color, D.AMBER) or _col_near(color, D.AMBER_GLOW):
		return "bolt"
	return "info"

func _toast_icon(color: Color) -> String:
	return _color_icon_kind(color)

func _alert_icon_for(color: Color) -> String:
	return _color_icon_kind(color)

func _push_feed(text: String) -> void:
	var row := PanelContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.size_flags_horizontal = Control.SIZE_SHRINK_END
	row.add_theme_stylebox_override("panel", W.feed_style(D.MUTED))
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 7)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(W.Icon.new("arrow", D.OK, 11.0))
	var lbl := D.label(text, D.FS_SMALL, D.MUTED)
	hb.add_child(lbl)
	row.add_child(hb)
	_feed_box.add_child(row)
	_feed_box.move_child(row, 0)
	row.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(row, "modulate:a", 1.0, D.T_FAST + 0.04).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_feed_items.push_front({"panel": row, "time": 4.0, "closing": false})
	while _feed_items.size() > 4:
		var old = _feed_items.pop_back()
		if is_instance_valid(old["panel"]):
			old["panel"].queue_free()

func _item_kind_label(type: String) -> String:
	match type:
		"crowbar":
			return "FERRAMENTA"
		"bottle":
			return "DISTRAÇÃO"
		"key":
			return "CHAVE"
		"cutter":
			return "FERRAMENTA"
		"shovel":
			return "FERRAMENTA"
		"card":
			return "CARTÃO"
	return "ITEM"

func _update_inventory(inv: Array, sel: int) -> void:
	var n := inv.size()
	if sel == _inv_sel_last and n == _inv_last.size():
		var same := true
		for i in n:
			if str(inv[i]) != str(_inv_last[i]):
				same = false
				break
		if same:
			return
	_inv_sel_last = sel
	_inv_last.clear()
	for t in inv:
		_inv_last.append(str(t))
	var counts: Dictionary = {}
	for t in inv:
		counts[t] = int(counts.get(t, 0)) + 1
	for i in _inv_slots.size():
		var s: Dictionary = _inv_slots[i]
		var has_item := i < n
		var selected := has_item and i == sel
		var icon = s["icon"]
		var nm_lbl: Label = s["name"]
		var sub_lbl: Label = s["sub"]
		var nm := "—"
		var sub := "VAZIO"
		var item_type := ""
		if has_item:
			item_type = str(inv[i])
			nm = str(CFG.ITEM_NAMES.get(item_type, item_type))
			if item_type == "bottle":
				nm = "Garrafa x%d" % int(counts.get("bottle", 1))
			sub = _item_kind_label(item_type)
		if nm_lbl.text != nm:
			nm_lbl.text = nm
		if sub_lbl.text != sub:
			sub_lbl.text = sub
		if icon.visible != has_item:
			icon.visible = has_item
		icon.set_item(item_type)
		var state := "empty" if not has_item else ("sel" if selected else "idle")
		if str(s["state"]) == state:
			continue
		s["state"] = state
		_style_slot(s, state)

func _style_slot(s: Dictionary, state: String) -> void:
	var sb: StyleBoxFlat = s["sb"]
	var nm: Label = s["name"]
	var sub: Label = s["sub"]
	var key_lbl: Label = s["key_lbl"]
	var key_sb: StyleBoxFlat = s["key_sb"]
	var icon: Control = s["icon"]
	var target_bg := Color(D.PANEL.r, D.PANEL.g, D.PANEL.b, 0.92)
	var target_border := D.LINE
	var border_w := 1
	var glow := Color(0, 0, 0, 0)
	var glow_size := 0
	var name_col := D.TEXT
	var sub_col := D.MUTED
	var key_col := D.AMBER_GLOW
	var key_border := D.AMBER_DIM
	var icon_tint := Color(1, 1, 1, 1)
	match state:
		"sel":
			target_bg = Color(D.PANEL.r, D.PANEL.g, D.PANEL.b, 0.97).lerp(D.AMBER, 0.13)
			target_border = D.AMBER
			border_w = 2
			glow = Color(D.AMBER, 0.28)
			glow_size = 7
			name_col = D.AMBER_GLOW
			sub_col = D.AMBER
			key_col = D.AMBER_GLOW
			key_border = D.AMBER
			icon_tint = Color(1.0, 0.90, 0.66, 1.0)
		"idle":
			name_col = D.TEXT
			sub_col = D.MUTED
			key_col = D.AMBER_GLOW
			key_border = D.AMBER_DIM
		_:
			name_col = D.FAINT
			sub_col = D.FAINT
			key_col = D.FAINT
			key_border = D.LINE
			icon_tint = Color(1, 1, 1, 1)
	sb.set_border_width_all(border_w)
	sb.shadow_color = glow
	sb.shadow_size = glow_size
	var tw := create_tween().set_parallel(true)
	tw.tween_property(sb, "bg_color", target_bg, D.T_FAST).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(sb, "border_color", target_border, D.T_FAST).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	nm.add_theme_color_override("font_color", name_col)
	sub.add_theme_color_override("font_color", sub_col)
	key_lbl.add_theme_color_override("font_color", key_col)
	key_sb.border_color = key_border
	icon.self_modulate = icon_tint

# ---------------------------------------------------------------------------
# Resultado: estatísticas e ranking
# ---------------------------------------------------------------------------

func _fill_result() -> void:
	var has_snap := not _prev_players.is_empty()
	_result_stats_wrap.visible = has_snap
	_result_rank_wrap.visible = has_snap
	for c in _result_rank_box.get_children():
		_result_rank_box.remove_child(c)
		c.queue_free()
	if not has_snap:
		return
	var total := _match_total if _match_total > 0.0 else CFG.MATCH_TIME
	var elapsed := clampf(total - _last_left, 0.0, total)
	var esecs := int(round(elapsed))
	_stat_time.text = "%02d:%02d" % [esecs / 60, esecs % 60]
	var total_caps := 0
	for k in _captures.keys():
		total_caps += int(_captures[k])
	_stat_caps.text = str(total_caps)
	var escaped := 0
	for p in _prev_players:
		if _mode_of(p) == "escaped":
			escaped += 1
	_stat_escaped.text = "%d/%d" % [escaped, CFG.PLAYER_COUNT]
	_stat_caps.add_theme_color_override("font_color", D.AMBER_GLOW if total_caps > 0 else D.TEXT)
	_stat_escaped.add_theme_color_override("font_color", D.OK if escaped > 0 else D.TEXT)

	var ps: Array = _prev_players.duplicate(true)
	ps.sort_custom(func(a, b): return _rank_key(a) < _rank_key(b))
	var place := 1
	for p in ps:
		_result_rank_box.add_child(_make_rank_row(p, place))
		place += 1

func _rank_key(p: Dictionary) -> String:
	var id := int(p.get("id", 0))
	var mode := _mode_of(p)
	var group := 0
	if mode == "escaped":
		group = 0
	elif mode == "free":
		group = 1
	else:
		group = 2
	var esc_idx := 99
	if group == 0:
		var ord := _esc_order_of(p)
		esc_idx = (ord - 1) if ord > 0 else 98
	var caps := int(_captures.get(id, 0))
	return "%d-%03d-%03d-%03d" % [group, esc_idx, caps, id]

func _make_rank_row(p: Dictionary, place: int) -> Control:
	var id := int(p.get("id", 0))
	var is_me := id == _local_pid
	var mode := _mode_of(p)
	var row := PanelContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.custom_minimum_size = Vector2(0, 36)
	var bg: Color = Color(D.PANEL_HI.r, D.PANEL_HI.g, D.PANEL_HI.b, 0.95) if is_me else Color(D.PANEL_LO.r, D.PANEL_LO.g, D.PANEL_LO.b, 0.85)
	var border: Color = Color(D.AMBER.r, D.AMBER.g, D.AMBER.b, 0.55) if is_me else D.LINE
	var sb := D.style_panel(bg, border, 4, 1, 0)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 5
	sb.content_margin_bottom = 5
	row.add_theme_stylebox_override("panel", sb)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pos_lbl := D.heading("%dº" % place, D.FS_SMALL, D.AMBER if place == 1 else D.MUTED)
	pos_lbl.custom_minimum_size = Vector2(22, 0)
	hb.add_child(pos_lbl)
	var dot_col: Color = D.PLAYER_COLORS[id % D.PLAYER_COLORS.size()]
	if is_me and _local_color.a > 0.0:
		dot_col = _local_color
	var dot: ColorRect = D.dot(dot_col, 8.0)
	if mode == "detained" or mode == "escaped":
		dot.modulate.a = 0.55
	hb.add_child(dot)
	var nm := _player_name(p)
	if is_me and nm.to_lower() != "você":
		nm += "  ·  você"
	var name_lbl := D.heading(nm, D.FS_SMALL, D.AMBER_GLOW if is_me else D.TEXT)
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_lbl.clip_text = true
	name_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	hb.add_child(name_lbl)
	var caps := int(_captures.get(id, 0))
	var caps_lbl := D.heading(str(caps), D.FS_SMALL, D.AMBER_GLOW if caps > 0 else D.FAINT)
	caps_lbl.custom_minimum_size = Vector2(78, 0)
	caps_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hb.add_child(caps_lbl)
	var st := "NÃO ESCAPOU"
	var st_col: Color = D.MUTED
	if mode == "escaped":
		st = "ESCAPOU · %dº" % _esc_order_of(p)
		st_col = D.OK
	elif mode == "detained":
		st = "DETIDO"
		st_col = D.DANGER
	var chip := PanelContainer.new()
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.custom_minimum_size = Vector2(92, 0)
	chip.add_theme_stylebox_override("panel", W.chip_style(st_col))
	var st_lbl := D.heading(st, D.FS_TINY, st_col)
	st_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	chip.add_child(st_lbl)
	hb.add_child(chip)
	row.add_child(hb)
	return row

# ---------------------------------------------------------------------------
# Processo (animações e temporizadores)
# ---------------------------------------------------------------------------

func _process(delta: float) -> void:
	_time += delta
	if _hints_left > 0.0:
		_hints_left = maxf(0.0, _hints_left - delta)
		if _hints_left <= 0.0 and _hints_panel.visible:
			_hints_panel.visible = false
	if _tip_time > 0.0:
		_tip_time -= delta
		if _tip_time <= 0.0:
			_tip_time = 0.0
			if _tip_panel.visible:
				if _tip_tween != null and _tip_tween.is_valid():
					_tip_tween.kill()
				_tip_tween = create_tween()
				_tip_tween.tween_property(_tip_panel, "modulate:a", 0.0, D.T_BASE - 0.04).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
				_tip_tween.tween_callback(func():
					if _tip_time <= 0.0:
						_tip_panel.visible = false
				)
	if _alert_time > 0.0:
		_alert_time -= delta
		if _alert_time <= 0.0:
			_hide_alert()
	if _timer_low:
		var pulse: float = 0.5 + 0.5 * sin(_time * 6.0)
		_timer_label.add_theme_color_override("font_color", D.AMBER.lerp(D.AMBER_GLOW, pulse))
	if _stamina_low:
		var sp: float = 0.5 + 0.5 * sin(_time * 7.5)
		_stamina_bar.set_value(_stamina_val, D.DANGER, sp)
		_stamina_label.modulate.a = 0.62 + 0.38 * sp
		_stamina_pct.modulate.a = 0.62 + 0.38 * sp
	elif _stamina_label.modulate.a != 1.0:
		_stamina_label.modulate.a = 1.0
		_stamina_pct.modulate.a = 1.0
	if _guard_strip.visible and _guard_chasing:
		_guard_arrow.modulate.a = 0.70 + 0.30 * (0.5 + 0.5 * sin(_time * 8.0))
	elif _guard_arrow.modulate.a != 1.0:
		_guard_arrow.modulate.a = 1.0
	# Interior do esconderijo: entra/sai em 0,2 s; tensão acompanha o vigia perto.
	var hide_amt_new := move_toward(_hide_amt, _hide_target, delta / 0.2)
	var hide_near_new := move_toward(_hide_near, _hide_near_target, delta / 0.25)
	if hide_amt_new != _hide_amt or hide_near_new != _hide_near:
		_hide_amt = hide_amt_new
		_hide_near = hide_near_new
		if _hide_mat != null:
			_hide_mat.set_shader_parameter("amount", _hide_amt)
			_hide_mat.set_shader_parameter("near", _hide_near)
		if _hide_amt > 0.0 and not _hide_overlay.visible:
			_hide_overlay.visible = true
		elif _hide_amt <= 0.0 and _hide_target <= 0.0 and _hide_overlay.visible:
			_hide_overlay.visible = false
	# Toasts
	for i in range(_toasts.size() - 1, -1, -1):
		var t: Dictionary = _toasts[i]
		if bool(t["closing"]):
			continue
		t["time"] = float(t["time"]) - delta
		if float(t["time"]) <= 0.0:
			_close_toast(t)
	# Feed de eventos
	for i in range(_feed_items.size() - 1, -1, -1):
		var f: Dictionary = _feed_items[i]
		if bool(f["closing"]):
			continue
		f["time"] = float(f["time"]) - delta
		if float(f["time"]) <= 0.0:
			_close_feed(f)
	# Destaque temporário das rotas após alarme
	for did in _route_flash.keys():
		var ft: float = float(_route_flash[did]) - delta
		if ft <= 0.0:
			_route_flash.erase(did)
		else:
			_route_flash[did] = ft
	# Linha de objetivo: encostada embaixo do painel de rotas.
	if _obj_line.visible and _routes_panel != null:
		var line_y: float = _routes_panel.position.y + _routes_panel.size.y + 6.0
		if absf(_obj_line.position.y - line_y) > 0.5:
			_obj_line.position.y = line_y
	# Armário do vigia: logo abaixo da linha de objetivo (ou do painel de rotas).
	if _cabinet_on and _cabinet_panel != null:
		var cab_y: float = 120.0
		if _obj_line.visible:
			cab_y = _obj_line.position.y + _obj_line.size.y + 5.0
		elif _routes_panel != null:
			cab_y = _routes_panel.position.y + _routes_panel.size.y + 6.0
		if absf(_cabinet_panel.position.y - cab_y) > 0.5:
			_cabinet_panel.position.y = cab_y
	# Flash de dano
	if _flash_alpha > 0.0:
		_flash_alpha = maxf(0.0, _flash_alpha - delta * 0.9)
		_flash.color = Color(_flash_color.r, _flash_color.g, _flash_color.b, _flash_alpha)
	elif _flash.color.a != 0.0:
		_flash.color = Color(_flash_color.r, _flash_color.g, _flash_color.b, 0.0)

func _close_toast(t: Dictionary) -> void:
	t["closing"] = true
	var panel: Control = t["panel"]
	if not is_instance_valid(panel):
		_toasts.erase(t)
		return
	var tw := create_tween()
	tw.tween_property(panel, "modulate:a", 0.0, D.T_BASE - 0.02).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func():
		_toasts.erase(t)
		if is_instance_valid(panel):
			panel.queue_free()
	)

func _close_feed(f: Dictionary) -> void:
	f["closing"] = true
	var row: Control = f["panel"]
	if not is_instance_valid(row):
		_feed_items.erase(f)
		return
	var tw := create_tween()
	tw.tween_property(row, "modulate:a", 0.0, D.T_BASE).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func():
		_feed_items.erase(f)
		if is_instance_valid(row):
			row.queue_free()
	)
