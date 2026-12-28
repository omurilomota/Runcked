extends CanvasLayer
## HUD da partida: tempo, placar, inventário, prompt de interação,
## mensagens, menu de pausa e tela de resultado.

signal resume_requested
signal exit_requested
signal restart_requested
signal start_requested

const Ui = preload("res://scripts/ui/ui_theme.gd")
const CFG = preload("res://scripts/autoload/game_config.gd")

var _root: Control
var _timer_label: Label
var _net_label: Label
var _board_names: Array = []
var _board_status: Array = []
var _escaped_label: Label
var _fps_label: Label
var _crosshair: ColorRect
var _prompt_label: Label
var _status_label: Label
var _progress: ProgressBar
var _progress_label: Label
var _alert_label: Label
var _alert_time := 0.0
var _toasts_box: VBoxContainer
var _toasts: Array = []
var _inv_slots: Array = []
var _inv_names: Array = []
var _inv_icons: Array = []
var _icon_cache: Dictionary = {}
var _stamina_bar: ProgressBar
var _stamina_label: Label
var _stamina_fill: StyleBoxFlat
var _stamina_fill_low: StyleBoxFlat
var _stamina_low := false
var _hints_label: Label
var _flash: ColorRect
var _dark: ColorRect
var _flash_alpha := 0.0
var _flash_color := Color(0.9, 0.15, 0.15)

var _pause_panel: Control
var _pause_title: Label
var _pause_hint: Label
var _pause_btn_resume: Button
var _sens_slider: HSlider
var _sens_value: Label
var _fullscreen_check: Button
var _pause_btn_exit: Button

var _result_panel: Control
var _result_title: Label
var _result_sub: Label
var _result_score: Label
var _result_btn_again: Button
var _result_btn_menu: Button

var _connect_panel: Control
var _connect_label: Label
var _connect_btn: Button

var _top_bar: HBoxContainer
var _inv_bar: HBoxContainer
var _lobby_panel: Control
var _lobby_hint: Label
var _lobby_slots_box: VBoxContainer
var _lobby_status: Label
var _lobby_btn_start: Button
var _lobby_btn_leave: Button

var _slot_style_normal: StyleBoxFlat
var _slot_style_selected: StyleBoxFlat
var _show_fps := false

func _ready() -> void:
	layer = 10
	_show_fps = bool(Settings.show_fps)
	_build()

func _build() -> void:
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = Ui.make_theme()
	add_child(_root)

	# Overlays de tela cheia (atrás dos textos)
	_dark = ColorRect.new()
	_dark.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dark.color = Color(0.0, 0.0, 0.0, 0.0)
	_dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_dark)
	_flash = ColorRect.new()
	_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_flash.color = Color(0.9, 0.15, 0.15, 0.0)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_flash)

	# ---------------- Topo: placar ----------------
	_top_bar = HBoxContainer.new()
	_top_bar.anchor_left = 0.5
	_top_bar.anchor_right = 0.5
	_top_bar.offset_left = -460
	_top_bar.offset_right = 460
	_top_bar.offset_top = 10
	_top_bar.offset_bottom = 64
	_top_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	_top_bar.add_theme_constant_override("separation", 12)
	_top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_top_bar)

	var card_board := PanelContainer.new()
	card_board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var board_v := VBoxContainer.new()
	board_v.add_theme_constant_override("separation", 2)
	card_board.add_child(board_v)
	for i in CFG.PLAYER_COUNT:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var dot := ColorRect.new()
		dot.color = CFG.PLAYER_COLORS[i % CFG.PLAYER_COLORS.size()]
		dot.custom_minimum_size = Vector2(10, 10)
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(dot)
		var nm_lbl := Ui.label("Fugitivo %d" % (i + 1), 15, Ui.COL_TEXT)
		nm_lbl.custom_minimum_size = Vector2(120, 0)
		nm_lbl.clip_text = true
		row.add_child(nm_lbl)
		var st_lbl := Ui.label("", 12, Ui.COL_MUTED)
		st_lbl.custom_minimum_size = Vector2(66, 0)
		st_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(st_lbl)
		board_v.add_child(row)
		_board_names.append(nm_lbl)
		_board_status.append(st_lbl)
	_top_bar.add_child(card_board)

	var card_t := PanelContainer.new()
	card_t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 0)
	var tl := Ui.label("TEMPO", 11, Ui.COL_MUTED)
	tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tv.add_child(tl)
	_timer_label = Ui.label("08:00", 30, Ui.COL_TEXT)
	_timer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_timer_label.custom_minimum_size = Vector2(120, 0)
	tv.add_child(_timer_label)
	card_t.add_child(tv)
	_top_bar.add_child(card_t)

	var card_r := PanelContainer.new()
	card_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 0)
	var rl := Ui.label("MODO", 11, Ui.COL_MUTED)
	rl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rv.add_child(rl)
	var rv2 := Ui.label("CADA UM POR SI", 13, Ui.COL_ACCENT)
	rv2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rv.add_child(rv2)
	_escaped_label = Ui.label("0 já escaparam", 12, Ui.COL_MUTED)
	_escaped_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rv.add_child(_escaped_label)
	card_r.add_child(rv)
	_top_bar.add_child(card_r)

	_net_label = Ui.label("OFFLINE · BOTS", 13, Ui.COL_MUTED)
	_net_label.position = Vector2(16, 14)
	_root.add_child(_net_label)

	_fps_label = Ui.label("", 13, Ui.COL_MUTED)
	_fps_label.anchor_left = 1.0
	_fps_label.anchor_right = 1.0
	_fps_label.offset_left = -140
	_fps_label.offset_right = -14
	_fps_label.offset_top = 14
	_fps_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_root.add_child(_fps_label)

	# ---------------- Mira ----------------
	_crosshair = ColorRect.new()
	_crosshair.color = Color(1, 1, 1, 0.8)
	_crosshair.anchor_left = 0.5
	_crosshair.anchor_right = 0.5
	_crosshair.anchor_top = 0.5
	_crosshair.anchor_bottom = 0.5
	_crosshair.offset_left = -2
	_crosshair.offset_right = 2
	_crosshair.offset_top = -2
	_crosshair.offset_bottom = 2
	_crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_crosshair)

	# ---------------- Alertas e toasts ----------------
	_alert_label = Ui.label("", 30, Ui.COL_ACCENT)
	_alert_label.anchor_left = 0.5
	_alert_label.anchor_right = 0.5
	_alert_label.offset_left = -500
	_alert_label.offset_right = 500
	_alert_label.offset_top = 84
	_alert_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_alert_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_alert_label.add_theme_constant_override("outline_size", 8)
	_alert_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_alert_label)

	_toasts_box = VBoxContainer.new()
	_toasts_box.anchor_left = 0.5
	_toasts_box.anchor_right = 0.5
	_toasts_box.offset_left = -360
	_toasts_box.offset_right = 360
	_toasts_box.offset_top = 132
	_toasts_box.add_theme_constant_override("separation", 4)
	_toasts_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_toasts_box)

	# ---------------- Centro: status, prompt, progresso ----------------
	_status_label = Ui.label("", 22, Ui.COL_ACCENT)
	_status_label.anchor_left = 0.5
	_status_label.anchor_right = 0.5
	_status_label.anchor_top = 0.5
	_status_label.anchor_bottom = 0.5
	_status_label.offset_left = -420
	_status_label.offset_right = 420
	_status_label.offset_top = 26
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_status_label.add_theme_constant_override("outline_size", 8)
	_status_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_status_label)

	_prompt_label = Ui.label("", 22, Ui.COL_TEXT)
	_prompt_label.anchor_left = 0.5
	_prompt_label.anchor_right = 0.5
	_prompt_label.anchor_top = 0.5
	_prompt_label.anchor_bottom = 0.5
	_prompt_label.offset_left = -440
	_prompt_label.offset_right = 440
	_prompt_label.offset_top = 62
	_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_prompt_label.add_theme_constant_override("outline_size", 8)
	_prompt_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_prompt_label)

	_progress = ProgressBar.new()
	_progress.anchor_left = 0.5
	_progress.anchor_right = 0.5
	_progress.anchor_top = 1.0
	_progress.anchor_bottom = 1.0
	_progress.offset_left = -170
	_progress.offset_right = 170
	_progress.offset_top = -156
	_progress.offset_bottom = -134
	_progress.min_value = 0.0
	_progress.max_value = 1.0
	_progress.show_percentage = false
	_progress.visible = false
	_progress.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_progress)

	_progress_label = Ui.label("", 15, Ui.COL_TEXT)
	_progress_label.anchor_left = 0.5
	_progress_label.anchor_right = 0.5
	_progress_label.anchor_top = 1.0
	_progress_label.anchor_bottom = 1.0
	_progress_label.offset_left = -220
	_progress_label.offset_right = 220
	_progress_label.offset_top = -182
	_progress_label.offset_bottom = -158
	_progress_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_progress_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_progress_label.add_theme_constant_override("outline_size", 6)
	_progress_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_progress_label)

	# ---------------- Inventário ----------------
	_slot_style_normal = StyleBoxFlat.new()
	_slot_style_normal.bg_color = Color(0.06, 0.075, 0.11, 0.86)
	_slot_style_normal.border_color = Color(0.22, 0.26, 0.34)
	_slot_style_normal.set_border_width_all(1)
	_slot_style_normal.set_corner_radius_all(6)
	_slot_style_normal.content_margin_left = 10
	_slot_style_normal.content_margin_right = 10
	_slot_style_normal.content_margin_top = 5
	_slot_style_normal.content_margin_bottom = 5
	_slot_style_selected = _slot_style_normal.duplicate()
	_slot_style_selected.border_color = Ui.COL_ACCENT
	_slot_style_selected.set_border_width_all(2)
	_slot_style_selected.bg_color = Color(0.14, 0.11, 0.07, 0.9)

	_stamina_fill = StyleBoxFlat.new()
	_stamina_fill.bg_color = Ui.COL_ACCENT
	_stamina_fill.set_corner_radius_all(4)
	_stamina_fill_low = StyleBoxFlat.new()
	_stamina_fill_low.bg_color = Ui.COL_DANGER
	_stamina_fill_low.set_corner_radius_all(4)

	_stamina_label = Ui.label("FÔLEGO", 11, Ui.COL_MUTED)
	_stamina_label.anchor_left = 0.0
	_stamina_label.anchor_top = 1.0
	_stamina_label.anchor_bottom = 1.0
	_stamina_label.offset_left = 16
	_stamina_label.offset_top = -122
	_stamina_label.offset_bottom = -104
	_stamina_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_stamina_label)

	_stamina_bar = ProgressBar.new()
	_stamina_bar.anchor_left = 0.0
	_stamina_bar.anchor_top = 1.0
	_stamina_bar.anchor_bottom = 1.0
	_stamina_bar.offset_left = 16
	_stamina_bar.offset_right = 246
	_stamina_bar.offset_top = -102
	_stamina_bar.offset_bottom = -94
	_stamina_bar.min_value = 0.0
	_stamina_bar.max_value = 1.0
	_stamina_bar.step = 0.001
	_stamina_bar.value = 1.0
	_stamina_bar.show_percentage = false
	_stamina_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stamina_bar.add_theme_stylebox_override("fill", _stamina_fill)
	_root.add_child(_stamina_bar)

	_inv_bar = HBoxContainer.new()
	_inv_bar.anchor_left = 0.0
	_inv_bar.anchor_right = 0.0
	_inv_bar.anchor_top = 1.0
	_inv_bar.anchor_bottom = 1.0
	_inv_bar.offset_left = 16
	_inv_bar.offset_right = 520
	_inv_bar.offset_top = -92
	_inv_bar.offset_bottom = -18
	_inv_bar.add_theme_constant_override("separation", 8)
	_inv_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_inv_bar)
	for i in CFG.INVENTORY_SIZE:
		var slot := PanelContainer.new()
		slot.custom_minimum_size = Vector2(124, 62)
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.add_theme_stylebox_override("panel", _slot_style_normal)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var icon := TextureRect.new()
		icon.custom_minimum_size = Vector2(26, 26)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.modulate = Color(1, 1, 1, 0)
		row.add_child(icon)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 0)
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var num := Ui.label(str(i + 1), 11, Ui.COL_MUTED)
		v.add_child(num)
		var nm := Ui.label("—", 15, Ui.COL_TEXT)
		nm.clip_text = true
		nm.custom_minimum_size = Vector2(78, 0)
		v.add_child(nm)
		row.add_child(v)
		slot.add_child(row)
		_inv_bar.add_child(slot)
		_inv_slots.append(slot)
		_inv_names.append(nm)
		_inv_icons.append(icon)

	_hints_label = Ui.label("WASD mover · Shift correr · Espaço pular · C agachar · E interagir · Clique usar · Q trocar · G descartar · Esc menu", 12, Ui.COL_MUTED)
	_hints_label.anchor_left = 0.0
	_hints_label.anchor_right = 1.0
	_hints_label.anchor_top = 1.0
	_hints_label.anchor_bottom = 1.0
	_hints_label.offset_left = 160
	_hints_label.offset_right = -16
	_hints_label.offset_top = -26
	_hints_label.offset_bottom = -8
	_hints_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hints_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	_hints_label.add_theme_constant_override("outline_size", 4)
	_hints_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_hints_label)

	_build_pause()
	_build_result()
	_build_connect()
	_build_lobby()
	_update_inventory([], 0)

# ---------------------------------------------------------------------------
# Construção dos painéis
# ---------------------------------------------------------------------------

func _fullscreen_dim() -> ColorRect:
	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.025, 0.04, 0.82)
	return dim

func _build_pause() -> void:
	_pause_panel = Control.new()
	_pause_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pause_panel.visible = false
	_root.add_child(_pause_panel)
	_pause_panel.add_child(_fullscreen_dim())
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pause_panel.add_child(cc)
	var panel := PanelContainer.new()
	cc.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	v.custom_minimum_size = Vector2(460, 0)
	panel.add_child(v)
	_pause_title = Ui.title_label("PAUSA", 40, Ui.COL_ACCENT)
	v.add_child(_pause_title)
	_pause_hint = Ui.label("", 14, Ui.COL_MUTED)
	_pause_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pause_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_pause_hint)
	var sep := Control.new()
	sep.custom_minimum_size = Vector2(0, 6)
	v.add_child(sep)
	_pause_btn_resume = Ui.button("Continuar", 420, 46)
	_pause_btn_resume.pressed.connect(func(): resume_requested.emit())
	v.add_child(_pause_btn_resume)
	var srow := HBoxContainer.new()
	srow.add_theme_constant_override("separation", 10)
	var sl := Ui.label("Sensibilidade do mouse", 15, Ui.COL_TEXT)
	sl.custom_minimum_size = Vector2(190, 0)
	srow.add_child(sl)
	_sens_slider = HSlider.new()
	_sens_slider.min_value = 0.0004
	_sens_slider.max_value = 0.008
	_sens_slider.step = 0.0001
	_sens_slider.value = Settings.mouse_sensitivity
	_sens_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sens_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_sens_slider.value_changed.connect(_on_sens_changed)
	srow.add_child(_sens_slider)
	_sens_value = Ui.label("%.1f" % (Settings.mouse_sensitivity * 1000.0), 14, Ui.COL_MUTED)
	_sens_value.custom_minimum_size = Vector2(44, 0)
	srow.add_child(_sens_value)
	v.add_child(srow)
	_fullscreen_check = Ui.toggle("Tela cheia", Settings.fullscreen, 420.0)
	_fullscreen_check.toggled.connect(_on_fullscreen_toggled)
	v.add_child(_fullscreen_check)
	_pause_btn_exit = Ui.button("Sair para o menu", 420, 46)
	_pause_btn_exit.pressed.connect(func(): exit_requested.emit())
	v.add_child(_pause_btn_exit)

func _build_result() -> void:
	_result_panel = Control.new()
	_result_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_result_panel.visible = false
	_root.add_child(_result_panel)
	_result_panel.add_child(_fullscreen_dim())
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_result_panel.add_child(cc)
	var panel := PanelContainer.new()
	cc.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	v.custom_minimum_size = Vector2(560, 0)
	panel.add_child(v)
	_result_title = Ui.title_label("VITÓRIA", 56, Ui.COL_OK)
	v.add_child(_result_title)
	_result_sub = Ui.label("", 20, Ui.COL_TEXT)
	_result_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_result_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_result_sub)
	_result_score = Ui.label("", 18, Ui.COL_MUTED)
	_result_score.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_result_score)
	var sep := Control.new()
	sep.custom_minimum_size = Vector2(0, 6)
	v.add_child(sep)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	v.add_child(row)
	_result_btn_again = Ui.button("Jogar novamente", 230, 48)
	_result_btn_again.pressed.connect(func(): restart_requested.emit())
	row.add_child(_result_btn_again)
	_result_btn_menu = Ui.button("Menu principal", 230, 48)
	_result_btn_menu.pressed.connect(func(): exit_requested.emit())
	row.add_child(_result_btn_menu)

func _build_connect() -> void:
	_connect_panel = Control.new()
	_connect_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_connect_panel.visible = false
	_root.add_child(_connect_panel)
	_connect_panel.add_child(_fullscreen_dim())
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_connect_panel.add_child(cc)
	var panel := PanelContainer.new()
	cc.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 16)
	v.custom_minimum_size = Vector2(480, 0)
	panel.add_child(v)
	_connect_label = Ui.label("Conectando...", 20, Ui.COL_TEXT)
	_connect_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_connect_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_connect_label)
	_connect_btn = Ui.button("Voltar", 300, 46)
	_connect_btn.pressed.connect(func(): exit_requested.emit())
	v.add_child(_connect_btn)

func _build_lobby() -> void:
	_lobby_panel = Control.new()
	_lobby_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_lobby_panel.visible = false
	_root.add_child(_lobby_panel)
	_lobby_panel.add_child(_fullscreen_dim())
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_lobby_panel.add_child(cc)
	var panel := PanelContainer.new()
	cc.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	v.custom_minimum_size = Vector2(560, 0)
	panel.add_child(v)
	v.add_child(Ui.title_label("SALA DE ESPERA", 40, Ui.COL_ACCENT))
	_lobby_hint = Ui.label("", 14, Ui.COL_MUTED)
	_lobby_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lobby_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_lobby_hint)
	var sep := Control.new()
	sep.custom_minimum_size = Vector2(0, 4)
	v.add_child(sep)
	_lobby_slots_box = VBoxContainer.new()
	_lobby_slots_box.add_theme_constant_override("separation", 6)
	v.add_child(_lobby_slots_box)
	_lobby_status = Ui.label("", 16, Ui.COL_TEXT)
	_lobby_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lobby_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_lobby_status)
	_lobby_btn_start = Ui.button("Iniciar partida", 420, 48)
	_lobby_btn_start.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_lobby_btn_start.pressed.connect(func(): start_requested.emit())
	v.add_child(_lobby_btn_start)
	_lobby_btn_leave = Ui.button("Sair da sala", 420, 42)
	_lobby_btn_leave.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_lobby_btn_leave.pressed.connect(func(): exit_requested.emit())
	v.add_child(_lobby_btn_leave)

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

# ---------------------------------------------------------------------------
# API chamada pelo GameView
# ---------------------------------------------------------------------------

func show_pause(on: bool, online: bool = false, title: String = "PAUSA") -> void:
	_pause_panel.visible = on
	_pause_title.text = title
	if online:
		_pause_hint.text = "Partida online em andamento — o jogo continua enquanto este menu está aberto."
		_pause_btn_resume.text = "Fechar menu"
		_pause_btn_exit.text = "Sair da partida"
	else:
		_pause_hint.text = "A partida está pausada."
		_pause_btn_resume.text = "Continuar"
		_pause_btn_exit.text = "Sair para o menu"
	if on:
		_sens_slider.value = Settings.mouse_sensitivity
		_fullscreen_check.button_pressed = Settings.fullscreen

func show_result(data: Dictionary) -> void:
	_result_panel.visible = true
	_result_title.text = str(data.get("title", ""))
	_result_title.add_theme_color_override("font_color", data.get("color", Ui.COL_TEXT))
	_result_sub.text = str(data.get("subtitle", ""))
	_result_score.text = str(data.get("score", ""))
	_result_btn_again.visible = bool(data.get("can_restart", false))
	_result_btn_menu.text = str(data.get("menu_text", "Menu principal"))

func hide_result() -> void:
	_result_panel.visible = false

func show_connection(text: String, button_text: String = "Voltar") -> void:
	_connect_panel.visible = true
	_connect_label.text = text
	_connect_btn.text = button_text

func hide_connection() -> void:
	_connect_panel.visible = false

func show_lobby(info: Dictionary, is_host: bool, local_pid: int) -> void:
	_lobby_panel.visible = true
	_top_bar.visible = false
	_inv_bar.visible = false
	_stamina_bar.visible = false
	_stamina_label.visible = false
	_crosshair.visible = false
	_hints_label.visible = false
	_prompt_label.visible = false
	_status_label.visible = false
	_progress.visible = false
	_progress_label.visible = false
	_alert_label.visible = false
	_toasts_box.visible = false
	_net_label.text = "ONLINE · SALA PRIVADA · HOST" if is_host else "ONLINE · SALA PRIVADA"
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
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 10)
		row.add_child(hb)
		var dot := ColorRect.new()
		dot.color = CFG.PLAYER_COLORS[i % CFG.PLAYER_COLORS.size()]
		dot.custom_minimum_size = Vector2(12, 12)
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		hb.add_child(dot)
		var pos_lbl := Ui.label("Fugitivo %d" % (i + 1), 15, Ui.COL_MUTED)
		pos_lbl.custom_minimum_size = Vector2(96, 0)
		hb.add_child(pos_lbl)
		var name_text := str(s.get("name", "")) if human else "Bot (vaga livre)"
		var name_lbl := Ui.label(name_text, 16, Ui.COL_TEXT if human else Ui.COL_MUTED)
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hb.add_child(name_lbl)
		if human and i == host_pid:
			hb.add_child(Ui.label("ANFITRIÃO", 12, Ui.COL_ACCENT))
		if human and i == local_pid:
			hb.add_child(Ui.label("VOCÊ", 12, Ui.COL_OK))
		row.add_child(hb)
		_lobby_slots_box.add_child(row)
	_lobby_hint.text = "Compartilhe o endereço e a senha com seus amigos. Vagas vazias são preenchidas por bots. (%d/%d humanos)" % [humans, CFG.NET_MAX_PLAYERS]
	if is_host:
		_lobby_status.text = "Você é o anfitrião. Inicie a partida quando estiver pronto."
		_lobby_btn_start.visible = true
		_lobby_btn_start.disabled = false
		_lobby_btn_start.grab_focus.call_deferred()
	else:
		_lobby_status.text = "Aguardando o anfitrião iniciar a partida..."
		_lobby_btn_start.visible = false

func hide_lobby() -> void:
	_lobby_panel.visible = false
	_top_bar.visible = true
	_inv_bar.visible = true
	_stamina_bar.visible = true
	_stamina_label.visible = true
	_hints_label.visible = true
	_prompt_label.visible = true
	_status_label.visible = true
	_alert_label.visible = true
	_toasts_box.visible = true

func set_menu_visible(any: bool) -> void:
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE

func add_toast(text: String, color: Color = Ui.COL_TEXT) -> void:
	# Evita repetir o mesmo texto empilhado.
	for t in _toasts:
		if t["text"] == text and float(t["time"]) > 0.6:
			t["time"] = 3.4
			return
	var l := Ui.label(text, 17, color)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	l.add_theme_constant_override("outline_size", 6)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toasts_box.add_child(l)
	_toasts.append({"label": l, "text": text, "time": 3.4})
	while _toasts.size() > 5:
		var old = _toasts.pop_front()
		old["label"].queue_free()

func show_alert(text: String, color: Color = Ui.COL_ACCENT, duration: float = 3.0) -> void:
	_alert_label.text = text
	_alert_label.add_theme_color_override("font_color", color)
	_alert_time = duration

func flash(color: Color = Color(0.9, 0.15, 0.15), alpha: float = 0.35) -> void:
	_flash_color = color
	_flash_alpha = alpha

func update_view(info: Dictionary) -> void:
	var snap: Dictionary = info.get("snap", {})
	if snap.is_empty():
		return
	var pid: int = int(info.get("pid", 0))
	var ps: Array = snap.get("players", [])
	var me: Dictionary = {}
	for p in ps:
		if int(p["id"]) == pid:
			me = p
			break
	# Placar e tempo
	var left: float = float(snap.get("left", 0.0))
	var secs := int(ceil(left))
	_timer_label.text = "%02d:%02d" % [secs / 60, secs % 60]
	if secs <= 30:
		_timer_label.add_theme_color_override("font_color", Ui.COL_DANGER)
	else:
		_timer_label.add_theme_color_override("font_color", Ui.COL_TEXT)
	var escaped_n := 0
	for p in ps:
		var i := int(p["id"])
		if i < 0 or i >= _board_names.size():
			continue
		if p["mode"] == "escaped":
			escaped_n += 1
		var nm: String = str(p["name"])
		if i == pid:
			nm = nm + " (você)"
		_board_names[i].text = nm
		_board_names[i].add_theme_color_override("font_color", CFG.PLAYER_COLORS[i % CFG.PLAYER_COLORS.size()] if i == pid else Ui.COL_TEXT)
		var st := ""
		var st_col: Color = Ui.COL_MUTED
		if p["mode"] == "escaped":
			st = "ESCAPOU"
			st_col = Ui.COL_OK
		elif p["mode"] == "detained":
			st = "DETIDO"
			st_col = Ui.COL_DANGER
		elif bool(p.get("stun", false)):
			st = "ATORDADO"
			st_col = Ui.COL_ACCENT
		_board_status[i].text = st
		_board_status[i].add_theme_color_override("font_color", st_col)
	_escaped_label.text = "%d já escaparam" % escaped_n
	var online: bool = bool(info.get("online", false))
	_net_label.text = str(info.get("net_label", "ONLINE" if online else "OFFLINE · BOTS"))
	if _show_fps:
		_fps_label.text = "%d FPS" % Engine.get_frames_per_second()
	else:
		_fps_label.text = ""
	# Inventário e fôlego
	if not me.is_empty():
		_update_inventory(me.get("inv", []), int(me.get("sel", 0)))
		var stam := clampf(float(me.get("stam", 1.0)), 0.0, 1.0)
		_stamina_bar.value = stam
		var low := stam < 0.25
		if low != _stamina_low:
			_stamina_low = low
			_stamina_bar.add_theme_stylebox_override("fill", _stamina_fill_low if low else _stamina_fill)
		_stamina_label.add_theme_color_override("font_color", Ui.COL_DANGER if low else Ui.COL_MUTED)
	# Prompt e progresso
	var prompt: String = str(info.get("prompt", ""))
	_prompt_label.text = prompt
	_prompt_label.add_theme_color_override("font_color", Ui.COL_ACCENT if prompt != "" else Ui.COL_TEXT)
	var has_prompt := prompt != ""
	var ch_half := 4.0 if has_prompt else 2.0
	_crosshair.offset_left = -ch_half
	_crosshair.offset_right = ch_half
	_crosshair.offset_top = -ch_half
	_crosshair.offset_bottom = ch_half
	_crosshair.color = Ui.COL_ACCENT if has_prompt else Color(1, 1, 1, 0.8)
	_status_label.text = str(info.get("status", ""))
	var prog: float = float(info.get("progress", -1.0))
	if prog >= 0.0:
		_progress.visible = true
		_progress.value = clampf(prog, 0.0, 1.0)
		_progress_label.text = str(info.get("progress_text", ""))
	else:
		_progress.visible = false
		_progress_label.text = ""
	# Overlays
	var hide_amt: float = 0.62 if bool(info.get("hidden", false)) else 0.0
	_dark.color = Color(0.01, 0.015, 0.03, hide_amt)
	_crosshair.visible = not bool(info.get("spectator", false)) and not bool(info.get("hidden", false))
	var paused: bool = bool(info.get("paused", false))
	_hints_label.visible = not paused

func _item_icon(type: String) -> Texture2D:
	if _icon_cache.has(type):
		return _icon_cache[type]
	var path := "res://assets/icons/%s.svg" % type
	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		tex = load(path) as Texture2D
	_icon_cache[type] = tex
	return tex

func _update_inventory(inv: Array, sel: int) -> void:
	for i in _inv_slots.size():
		var name_text := "—"
		var icon: TextureRect = _inv_icons[i]
		if i < inv.size():
			var type := str(inv[i])
			name_text = str(CFG.ITEM_NAMES.get(type, type))
			if type == "bottle":
				var n := 0
				for t in inv:
					if t == "bottle":
						n += 1
				name_text = "Garrafa x%d" % n
			var tex := _item_icon(type)
			icon.texture = tex
			icon.modulate = Color(1, 1, 1, 1) if tex != null else Color(1, 1, 1, 0)
		else:
			icon.texture = null
			icon.modulate = Color(1, 1, 1, 0)
		_inv_names[i].text = name_text
		_inv_slots[i].add_theme_stylebox_override("panel", _slot_style_selected if (i == sel and i < inv.size()) else _slot_style_normal)
		_inv_names[i].add_theme_color_override("font_color", Ui.COL_ACCENT if (i == sel and i < inv.size()) else (Ui.COL_TEXT if i < inv.size() else Ui.COL_MUTED))
		var num_lbl := _inv_slots[i].get_child(0).get_child(1).get_child(0) as Label
		if num_lbl != null:
			num_lbl.text = "▶ %d" % (i + 1) if (i == sel and i < inv.size()) else str(i + 1)

func _process(delta: float) -> void:
	if _alert_time > 0.0:
		_alert_time -= delta
		if _alert_time <= 0.0:
			_alert_label.text = ""
	for i in range(_toasts.size() - 1, -1, -1):
		var t: Dictionary = _toasts[i]
		t["time"] = float(t["time"]) - delta
		if float(t["time"]) <= 0.0:
			t["label"].queue_free()
			_toasts.remove_at(i)
	if _flash_alpha > 0.0:
		_flash_alpha = maxf(0.0, _flash_alpha - delta * 0.9)
		_flash.color = Color(_flash_color.r, _flash_color.g, _flash_color.b, _flash_alpha)
	elif _flash.color.a != 0.0:
		_flash.color = Color(_flash_color.r, _flash_color.g, _flash_color.b, 0.0)
