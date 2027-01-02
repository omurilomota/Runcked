extends Node
## Cena principal: menu (Jogar agora, Jogar com amigos, Como jogar, Como
## hospedar, Configurações) e modo servidor dedicado (`--server` ou feature
## `dedicated_server`).

const CFG = preload("res://scripts/autoload/game_config.gd")
const Ui = preload("res://scripts/ui/ui_theme.gd")
const D = preload("res://scripts/ui/design.gd")
const MenuBg = preload("res://scripts/ui/menu_bg.gd")
const OfflineSession = preload("res://scripts/net/offline_session.gd")
const TutorialSession = preload("res://scripts/net/tutorial_session.gd")
const OnlineSession = preload("res://scripts/net/online_session.gd")
const DedicatedServer = preload("res://scripts/net/dedicated_server.gd")
const GameViewScript = preload("res://scripts/ui/game_view.gd")

const APP_VERSION := "v1.0.0"
const LOGO_PATH := "res://assets/icons/logo.svg"

var ui_layer: CanvasLayer
var screen_root: Control
var _bg: ColorRect
var _game_view: Node = null
var _screen_tween: Tween
var _main_buttons: Array = []
var _current_screen := "main"
var _coins_label: Label = null
var _pack_rows: Array = []
var _duration_chips: Array = []

func _ready() -> void:
	if _is_server_mode():
		_start_dedicated_server()
		return
	_build_menu_ui()
	var prof: Variant = _profile()
	if prof != null and prof.has_signal("changed"):
		prof.changed.connect(_on_profile_changed)
	_show_main()

## Autoload Profile (moedas/mochilas). Pode faltar em cenas de teste isoladas.
func _profile() -> Variant:
	return get_node_or_null("/root/Profile")

func _coin_label_text(n: int) -> String:
	return "%d %s" % [n, "MOEDA" if n == 1 else "MOEDAS"]

func _profile_coins() -> int:
	var prof: Variant = _profile()
	if prof == null:
		return 0
	return int(prof.coins)

func _profile_match_minutes() -> int:
	var prof: Variant = _profile()
	if prof == null:
		return 8
	return int(prof.match_minutes)

func _on_profile_changed() -> void:
	if _coins_label != null and is_instance_valid(_coins_label):
		_coins_label.text = _coin_label_text(_profile_coins())
	_refresh_duration_chips()
	_refresh_pack_rows()

func _unhandled_input(event: InputEvent) -> void:
	if _game_view != null or ui_layer == null or not ui_layer.visible:
		return
	if event.is_action_pressed("ui_cancel") and _current_screen != "main":
		get_viewport().set_input_as_handled()
		if _current_screen == "settings":
			Settings.save_settings()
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
	_bg = MenuBg.new()
	_bg.name = "MenuBg"
	ui_layer.add_child(_bg)
	screen_root = Control.new()
	screen_root.name = "Screens"
	screen_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen_root.theme = Ui.make_theme()
	ui_layer.add_child(screen_root)

func _clear_screen() -> void:
	if _screen_tween != null and _screen_tween.is_valid():
		_screen_tween.kill()
	_coins_label = null
	_pack_rows.clear()
	_duration_chips.clear()
	if screen_root == null:
		return
	for c in screen_root.get_children():
		screen_root.remove_child(c)
		c.queue_free()

func _capture_mouse_off() -> void:
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

# ---------------------------------------------------------------------------
# Blocos visuais reutilizáveis
# ---------------------------------------------------------------------------

func _with_margins(sb: StyleBoxFlat, pad_h: int, pad_v: int) -> StyleBoxFlat:
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	return sb

func _frame_style(pad_h: int = 22, pad_v: int = 18) -> StyleBoxFlat:
	return _with_margins(D.style_panel(Color(D.PANEL.r, D.PANEL.g, D.PANEL.b, 0.94), D.LINE, 6, 1, 0), pad_h, pad_v)

func _card(parent: Control, bg: Color = D.PANEL_LO, border: Color = D.LINE, pad_h: int = 16, pad_v: int = 12) -> VBoxContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _with_margins(D.style_panel(bg, border, 4, 1, 0), pad_h, pad_v))
	if parent is HBoxContainer:
		p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	p.add_child(v)
	return v

func _text(text_value: String, size: int = 16, color: Color = Ui.COL_TEXT, wrap_w: float = 0.0) -> Label:
	var l := Ui.label(text_value, size, color)
	if wrap_w > 0.0:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(wrap_w, 0)
	return l

func _spacer(h: float = 4.0) -> Control:
	return D.spacer(h)

func _hint_group(keys: Array, caption: String) -> HBoxContainer:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 4)
	for k in keys:
		var kc := D.keycap(str(k), D.FS_TINY)
		kc.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		hb.add_child(kc)
	var cap := Ui.label(caption, D.FS_TINY, D.FAINT)
	cap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(cap)
	return hb

func _build_top_bar(kicker_text: String) -> HBoxContainer:
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 10)
	var brand := HBoxContainer.new()
	brand.add_theme_constant_override("separation", 8)
	if ResourceLoader.exists(LOGO_PATH):
		var logo := TextureRect.new()
		logo.texture = load(LOGO_PATH)
		logo.custom_minimum_size = Vector2(28, 28)
		logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
		brand.add_child(logo)
	var brand_lbl := D.kicker("FUGA", D.AMBER, 3)
	brand_lbl.add_theme_font_size_override("font_size", 16)
	brand_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	brand.add_child(brand_lbl)
	var vline := D.vline(16)
	brand.add_child(vline)
	var k := D.kicker(kicker_text, D.MUTED, 2)
	k.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	brand.add_child(k)
	bar.add_child(brand)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(sp)
	var coins := D.tag(_coin_label_text(_profile_coins()), D.AMBER)
	coins.name = "CoinsChip"
	coins.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.add_child(coins)
	if coins.get_child_count() > 0 and coins.get_child(0) is Label:
		_coins_label = coins.get_child(0) as Label
	var ver := D.tag(APP_VERSION, D.AMBER)
	ver.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.add_child(ver)
	return bar

func _build_footer(show_back_hint: bool) -> HBoxContainer:
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 14)
	var left := Ui.label("Protótipo %s · Furtividade competitiva — cada um por si" % APP_VERSION, D.FS_SMALL, D.MUTED)
	left.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.add_child(left)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(sp)
	bar.add_child(_hint_group(["↑", "↓"], "navegar"))
	bar.add_child(_hint_group(["Enter"], "selecionar"))
	if show_back_hint:
		bar.add_child(_hint_group(["Esc"], "voltar"))
	return bar

## Cria o esqueleto padrão de tela (barra superior, slot central, rodapé) e
## devolve o slot central, que expande para preencher o quadro.
func _new_frame(kicker_text: String, show_back_hint: bool = true) -> CenterContainer:
	_clear_screen()
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 32)
	margin.add_theme_constant_override("margin_right", 32)
	margin.add_theme_constant_override("margin_top", 16)
	margin.add_theme_constant_override("margin_bottom", 12)
	screen_root.add_child(margin)
	var frame := VBoxContainer.new()
	frame.add_theme_constant_override("separation", 10)
	margin.add_child(frame)
	frame.add_child(_build_top_bar(kicker_text))
	var slot := CenterContainer.new()
	slot.size_flags_vertical = Control.SIZE_EXPAND_FILL
	slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	frame.add_child(slot)
	frame.add_child(_build_footer(show_back_hint))
	# Entrada: fade + slide curto (ease-out, ~200 ms).
	margin.modulate.a = 0.0
	margin.position = Vector2(0, 10)
	if _screen_tween != null and _screen_tween.is_valid():
		_screen_tween.kill()
	_screen_tween = create_tween().set_parallel(true).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	_screen_tween.tween_property(margin, "modulate:a", 1.0, 0.2)
	_screen_tween.tween_property(margin, "position", Vector2.ZERO, 0.2)
	return slot

func _stagger(nodes: Array, step: float = 0.04, dur: float = 0.16) -> void:
	for i in nodes.size():
		var n: Control = nodes[i]
		n.modulate.a = 0.0
		var tw := create_tween()
		tw.tween_interval(step * i)
		tw.tween_property(n, "modulate:a", 1.0, dur).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		n.set_meta("reveal_tween", tw)

func _wire_lift(b: Control, amount: float = 1.025) -> void:
	b.resized.connect(func(): b.pivot_offset = b.size * 0.5)
	b.focus_entered.connect(func(): _lift_to(b, amount))
	b.focus_exited.connect(func(): _lift_to(b, 1.0))
	b.mouse_entered.connect(func():
		if not b.has_focus():
			b.grab_focus()
	)

func _lift_to(b: Control, target: float) -> void:
	if b.pivot_offset == Vector2.ZERO:
		b.pivot_offset = b.size * 0.5
	if b.has_meta("lift_tween"):
		var prev = b.get_meta("lift_tween")
		if prev is Tween and prev.is_valid():
			prev.kill()
	var tw := b.create_tween()
	tw.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(b, "scale", Vector2(target, target), D.T_FAST)
	b.set_meta("lift_tween", tw)

func _chain_focus(buttons: Array, wrap: bool = true) -> void:
	var n := buttons.size()
	for i in n:
		var b: Control = buttons[i]
		if wrap or i > 0:
			var prev: Control = buttons[(i - 1 + n) % n]
			b.focus_neighbor_top = b.get_path_to(prev)
		if wrap or i < n - 1:
			var next: Control = buttons[(i + 1) % n]
			b.focus_neighbor_bottom = b.get_path_to(next)

func _screen_header(kicker_text: String, title_text: String, desc_text: String = "", wrap_w: float = 0.0) -> VBoxContainer:
	var h := VBoxContainer.new()
	h.add_theme_constant_override("separation", 5)
	var tag_row := HBoxContainer.new()
	var tag := D.tag(kicker_text, D.AMBER)
	tag.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	tag_row.add_child(tag)
	h.add_child(tag_row)
	var t := Ui.title_label(title_text, D.FS_H1, D.TEXT)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	h.add_child(t)
	if desc_text != "":
		h.add_child(_text(desc_text, D.FS_BODY, D.MUTED, wrap_w))
	return h

func _field_row(parent: Control, label_text: String, label_w: float = 150.0, placeholder: String = "", value: String = "", max_len: int = 0, secret: bool = false) -> LineEdit:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var l := Ui.label(label_text, D.FS_BODY, D.MUTED)
	l.custom_minimum_size = Vector2(label_w, 40)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(l)
	var e := LineEdit.new()
	e.text = value
	e.max_length = max_len
	e.placeholder_text = placeholder
	e.secret = secret
	e.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	e.custom_minimum_size = Vector2(0, 40)
	row.add_child(e)
	parent.add_child(row)
	return e

func _slider_row(parent: Control, label_text: String, slider: HSlider, value_text: String, label_w: float = 100.0) -> Label:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var l := Ui.label(label_text, D.FS_BODY - 1, D.MUTED)
	l.custom_minimum_size = Vector2(label_w, 34)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(l)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.custom_minimum_size = Vector2(110, 28)
	row.add_child(slider)
	var val := D.value_chip(value_text, 46.0)
	val.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(val)
	parent.add_child(row)
	return val

func _section_card(parent: Control, title_text: String, color: Color = D.AMBER, pad_h: int = 16, pad_v: int = 12) -> VBoxContainer:
	var v := _card(parent, D.PANEL_LO, D.LINE, pad_h, pad_v)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var dot := D.dot(color, 8.0)
	row.add_child(dot)
	var h := D.heading(title_text, D.FS_H2 - 4, color)
	row.add_child(h)
	v.add_child(row)
	return v

func _control_row(parent: Control, keys: Array, desc: String, wrap_w: float = 620.0) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	var key_box := HBoxContainer.new()
	key_box.add_theme_constant_override("separation", 4)
	key_box.custom_minimum_size = Vector2(178, 0)
	key_box.alignment = BoxContainer.ALIGNMENT_END
	key_box.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	for k in keys:
		var kc := D.keycap(str(k), D.FS_TINY + 1)
		key_box.add_child(kc)
	row.add_child(key_box)
	var l := _text(desc, D.FS_BODY - 1, D.TEXT, wrap_w)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	parent.add_child(row)

func _bullet_row(parent: Control, desc: String, wrap_w: float = 840.0) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var bullet := Ui.label("›", D.FS_BODY, D.AMBER)
	var f := D.font_bold()
	if f != null:
		bullet.add_theme_font_override("font", f)
	bullet.custom_minimum_size = Vector2(12, 0)
	row.add_child(bullet)
	var l := _text(desc, D.FS_BODY - 1, D.TEXT, wrap_w)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	parent.add_child(row)

func _tagged_row(parent: Control, tag_text: String, color: Color, desc: String, wrap_w: float = 690.0, tag_w: float = 160.0) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var holder := HBoxContainer.new()
	holder.custom_minimum_size = Vector2(tag_w, 0)
	holder.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var tg := D.tag(tag_text, color)
	tg.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	holder.add_child(tg)
	row.add_child(holder)
	var l := _text(desc, D.FS_BODY - 1, D.TEXT, wrap_w)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	parent.add_child(row)

func _code_block(parent: Control, code_text: String) -> void:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _with_margins(D.style_panel(D.INK_DEEP, D.LINE, 4, 1, 0), 12, 9))
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(p)
	var l := Ui.label(code_text, D.FS_SMALL + 1, D.AMBER_GLOW)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	l.add_theme_constant_override("line_spacing", 3)
	p.add_child(l)

func _step_card(parent: Control, num_text: String, title_text: String) -> VBoxContainer:
	var v := _card(parent, D.PANEL_LO, D.LINE, 16, 12)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var num := D.tag(num_text, D.AMBER)
	num.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(num)
	row.add_child(D.heading(title_text, D.FS_H2 - 4, D.TEXT))
	v.add_child(row)
	return v

# ---------------------------------------------------------------------------
# Seletor de mapa (chips segmentados)
# ---------------------------------------------------------------------------

func _map_blurb(id: String) -> String:
	for m in Settings.maps():
		if str(m["id"]) == id:
			return str(m.get("blurb", ""))
	return ""

## Pinta um chip segmentado: escolhido em âmbar, demais neutros.
func _paint_chip(btn: Button, on: bool) -> void:
	var pad_h := 8
	var pad_v := 5
	var n := _with_margins(D.style_panel(Color(D.AMBER, 0.16) if on else Color(D.PANEL_LO, 0.92), Color(D.AMBER, 0.65) if on else Color(D.LINE, 0.9), 4, 1, 0), pad_h, pad_v)
	var h := _with_margins(D.style_panel(Color(D.AMBER, 0.10), Color(D.AMBER, 0.65), 4, 1, 0), pad_h, pad_v)
	var p := _with_margins(D.style_panel(Color(D.AMBER, 0.22), D.AMBER_GLOW, 4, 1, 0), pad_h, pad_v)
	var f := _with_margins(D.style_panel(Color(0, 0, 0, 0), D.AMBER_GLOW, 4, 2, 0), pad_h, pad_v - 1)
	btn.add_theme_stylebox_override("normal", n)
	btn.add_theme_stylebox_override("hover", h)
	btn.add_theme_stylebox_override("pressed", p)
	btn.add_theme_stylebox_override("hover_pressed", p)
	btn.add_theme_stylebox_override("focus", f)
	for cname in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		btn.add_theme_color_override(cname, D.AMBER_GLOW if on else D.MUTED)

## Pinta os chips: o mapa escolhido fica em âmbar; os demais, neutros.
func _refresh_map_chips(chips: Array) -> void:
	for c in chips:
		_paint_chip(c["btn"], str(c["id"]) == str(Settings.map_id))

## Chips dos mapas do registro; clicar grava Settings.map_id. `on_change` recebe o id.
func _map_selector(on_change: Callable = Callable()) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	var chips: Array = []
	for m in Settings.maps():
		var mid := str(m.get("id", ""))
		var chip := Button.new()
		chip.name = "MapChip_" + mid
		chip.text = str(m.get("short", m.get("name", mid))).to_upper()
		chip.tooltip_text = str(m.get("blurb", ""))
		chip.custom_minimum_size = Vector2(0, 30)
		chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		chip.focus_mode = Control.FOCUS_ALL
		chip.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		chip.add_theme_font_size_override("font_size", D.FS_TINY)
		chip.pressed.connect(func():
			if str(Settings.map_id) != mid:
				Settings.map_id = mid
				Settings.save_settings()
				_refresh_map_chips(chips)
				if on_change.is_valid():
					on_change.call(mid)
			chip.grab_focus()
		)
		row.add_child(chip)
		chips.append({"id": mid, "btn": chip})
	_refresh_map_chips(chips)
	return row

## Bloco do seletor: chips (com kicker opcional) e a descrição do mapa escolhido.
func _map_picker(prefix_tag: String = "") -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	var blurb := Ui.label("", D.FS_TINY, D.FAINT)
	blurb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	if prefix_tag != "":
		var k := D.kicker(prefix_tag, D.FAINT, 2)
		k.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(k)
	var sel := _map_selector(func(mid: String): blurb.text = _map_blurb(mid))
	sel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(sel)
	v.add_child(row)
	v.add_child(blurb)
	blurb.text = _map_blurb(str(Settings.map_id))
	return v

# ---------------------------------------------------------------------------
# Duração da partida (chips 6/8/10 min) e mochilas (loja de cosméticos)
# ---------------------------------------------------------------------------

func _refresh_duration_chips() -> void:
	var cur := _profile_match_minutes()
	for c in _duration_chips:
		var btn: Button = c["btn"]
		if is_instance_valid(btn):
			_paint_chip(btn, int(c["minutes"]) == cur)

func _apply_match_minutes(m: int) -> void:
	var prof: Variant = _profile()
	if prof != null and prof.has_method("set_match_minutes"):
		prof.set_match_minutes(m)
	_refresh_duration_chips()

func _duration_selector() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	for m in [6, 8, 10]:
		var chip := Button.new()
		chip.name = "DurationChip_%d" % m
		chip.text = "%d MIN" % m
		chip.tooltip_text = "Duração da partida offline: %d minutos" % m
		chip.custom_minimum_size = Vector2(0, 30)
		chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		chip.focus_mode = Control.FOCUS_ALL
		chip.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		chip.add_theme_font_size_override("font_size", D.FS_TINY)
		var minutes: int = m
		chip.pressed.connect(func():
			_apply_match_minutes(minutes)
			chip.grab_focus()
		)
		row.add_child(chip)
		_duration_chips.append({"minutes": minutes, "btn": chip})
	_refresh_duration_chips()
	return row

func _duration_picker() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var k := D.kicker("DURAÇÃO", D.FAINT, 2)
	k.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(k)
	var sel := _duration_selector()
	sel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(sel)
	return row

func _packs_list() -> Array:
	var prof: Variant = _profile()
	if prof == null:
		return []
	var v: Variant = prof.PACKS
	if v is Array:
		return v
	return []

func _refresh_pack_rows() -> void:
	if _pack_rows.is_empty():
		return
	var prof: Variant = _profile()
	if prof == null:
		return
	var equipped := str(prof.equipped)
	for r in _pack_rows:
		var btn: Button = r["btn"]
		if not is_instance_valid(btn):
			continue
		var id := str(r["id"])
		var price := int(r["price"])
		if equipped == id:
			btn.text = "EQUIPADA"
			btn.disabled = true
			btn.tooltip_text = "Mochila equipada"
		elif bool(prof.is_owned(id)):
			btn.text = "EQUIPAR"
			btn.disabled = false
			btn.tooltip_text = "Equipar esta mochila"
		else:
			btn.text = "COMPRAR · %d" % price
			var can := bool(prof.can_afford(id))
			btn.disabled = not can
			btn.tooltip_text = "Comprar por %d moedas" % price if can else "Faltam %d moedas" % maxi(price - int(prof.coins), 0)
		(r["name"] as Label).add_theme_color_override("font_color", D.AMBER_GLOW if equipped == id else D.TEXT)

func _on_pack_pressed(id: String) -> void:
	var prof: Variant = _profile()
	if prof != null:
		if bool(prof.is_owned(id)):
			prof.equip(id)
		else:
			prof.buy(id)
	_refresh_pack_rows()

func _build_packs_section(parent: Control) -> void:
	var packs := _packs_list()
	var title_row := _menu_section("Mochilas")
	parent.add_child(title_row)
	if packs.is_empty():
		parent.add_child(_text("Loja de mochilas indisponível.", D.FS_TINY, D.FAINT))
		return
	_pack_rows.clear()
	for p in packs:
		var id := str(p.get("id", ""))
		var price := int(p.get("price", 0))
		var col: Color = p.get("color", D.AMBER)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var dot := D.dot(col, 10.0)
		dot.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		row.add_child(dot)
		var info := VBoxContainer.new()
		info.add_theme_constant_override("separation", 1)
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var nm := D.heading(str(p.get("name", id)), D.FS_SMALL, D.TEXT)
		nm.clip_text = true
		nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		info.add_child(nm)
		var blurb := _text("%s · %d moedas" % [str(p.get("blurb", "")), price], D.FS_TINY, D.MUTED, 190.0)
		info.add_child(blurb)
		row.add_child(info)
		var btn := Ui.button("COMPRAR · %d" % price, 104.0, 32, "default", D.FS_TINY)
		btn.name = "Pack_" + id
		btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		btn.pressed.connect(func():
			_on_pack_pressed(id)
			if is_instance_valid(btn) and not btn.disabled:
				btn.grab_focus()
		)
		row.add_child(btn)
		parent.add_child(row)
		_pack_rows.append({"id": id, "price": price, "btn": btn, "name": nm})
	_refresh_pack_rows()

# ---------------------------------------------------------------------------
# Menu principal
# ---------------------------------------------------------------------------

func _menu_section(title_text: String, top_gap: float = 10.0) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	if top_gap > 0.0:
		v.add_child(D.spacer(top_gap))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.add_child(D.kicker(title_text, D.MUTED, 2))
	var line := D.divider(D.LINE)
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(line)
	v.add_child(row)
	return v

func _row_button(text_value: String, callback: Callable, variant: String = "row") -> Button:
	var b := Ui.button(text_value, 0, 40, variant, D.FS_BODY + 1)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(callback)
	_wire_lift(b)
	return b

func _build_hero() -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	v.custom_minimum_size = Vector2(600, 0)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 14)
	if ResourceLoader.exists(LOGO_PATH):
		var logo := TextureRect.new()
		logo.texture = load(LOGO_PATH)
		logo.custom_minimum_size = Vector2(92, 92)
		logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		logo.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
		head.add_child(logo)
	var hv := VBoxContainer.new()
	hv.add_theme_constant_override("separation", -4)
	hv.alignment = BoxContainer.ALIGNMENT_CENTER
	hv.add_child(D.kicker("Perímetro noturno", D.AMBER_GLOW, 3))
	var title := Ui.title_label("FUGA", D.FS_DISPLAY, D.AMBER)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	D.tracked(title, 3)
	hv.add_child(title)
	head.add_child(hv)
	v.add_child(head)
	var sub := D.kicker("Furtividade · sabotagem · fuga competitiva", D.TEXT, 2)
	sub.add_theme_font_size_override("font_size", D.FS_SMALL)
	v.add_child(sub)
	v.add_child(D.divider(Color(D.AMBER, 0.45)))
	var desc := _text("Quatro fugitivos. Uma cidade vazia à noite. Um vigia que não é de ninguém.\nEncontre ferramentas, desligue o quadro, abra uma rota e escape quando quiser — a partida segue até o último ou o tempo acabar.", D.FS_BODY, D.TEXT, 560.0)
	desc.add_theme_constant_override("line_spacing", 4)
	v.add_child(desc)
	var tags := HFlowContainer.new()
	tags.add_theme_constant_override("h_separation", 6)
	tags.add_theme_constant_override("v_separation", 6)
	tags.add_child(D.tag("CADA UM POR SI", D.AMBER))
	tags.add_child(D.tag("4 FUGITIVOS", D.PLAYER_COLORS[0]))
	tags.add_child(D.tag("1 VIGIA", D.DANGER))
	tags.add_child(D.tag("ESCAPE QUANDO QUISER", D.OK))
	v.add_child(tags)
	return v

func _build_main_menu() -> PanelContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(396, 0)
	panel.add_theme_stylebox_override("panel", _frame_style(18, 16))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	panel.add_child(v)
	_main_buttons.clear()

	v.add_child(_menu_section("Jogar", 0.0))
	var b_play := Ui.button("▶   Jogar agora", 0, 54, "primary", 20)
	b_play.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_play.pressed.connect(_on_play_now)
	_wire_lift(b_play)
	v.add_child(b_play)
	_main_buttons.append(b_play)
	var play_cap := Ui.label("Partida individual: você + 3 bots rivais + vigia", D.FS_TINY, D.MUTED)
	play_cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(play_cap)
	v.add_child(_map_picker("MAPA"))
	v.add_child(_duration_picker())
	if not bool(Settings.tutorial_done):
		# Primeira vez: convite discreto ao treino, sem bloquear o jogo normal.
		var tut_card := PanelContainer.new()
		tut_card.add_theme_stylebox_override("panel", _with_margins(D.style_panel(Color(D.PANEL_LO.r, D.PANEL_LO.g, D.PANEL_LO.b, 0.92), Color(D.AMBER.r, D.AMBER.g, D.AMBER.b, 0.32), 4, 1, 0), 10, 8))
		var tv := VBoxContainer.new()
		tv.add_theme_constant_override("separation", 6)
		tut_card.add_child(tv)
		tv.add_child(D.kicker("Primeira vez?", D.AMBER_GLOW, 1))
		var tdesc := Ui.label("Comece pelo treino de 2 min: mover, pegar a chave, desligar o quadro, reivindicar a rota e extrair.", D.FS_TINY, D.MUTED)
		tdesc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tv.add_child(tdesc)
		var trow := HBoxContainer.new()
		trow.add_theme_constant_override("separation", 8)
		var b_tut := Ui.button("Jogar treino", 0, 36, "primary", D.FS_SMALL)
		b_tut.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b_tut.pressed.connect(_on_play_tutorial)
		_wire_lift(b_tut)
		trow.add_child(b_tut)
		var b_now2 := Ui.button("Jogar agora", 0, 36, "default", D.FS_SMALL)
		b_now2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b_now2.pressed.connect(_on_play_now)
		_wire_lift(b_now2)
		trow.add_child(b_now2)
		tv.add_child(trow)
		v.add_child(tut_card)
		_main_buttons.insert(1, b_tut)
		_main_buttons.insert(2, b_now2)
	_build_packs_section(v)
	for pr in _pack_rows:
		_main_buttons.append(pr["btn"])
	var b_friends := _row_button("Jogar com amigos", _show_join)
	v.add_child(b_friends)
	_main_buttons.append(b_friends)

	v.add_child(_menu_section("Aprender"))
	var b_how := _row_button("Como jogar", _show_how)
	v.add_child(b_how)
	_main_buttons.append(b_how)
	var b_training := _row_button("Treino guiado (2 min)", _on_play_tutorial)
	v.add_child(b_training)
	_main_buttons.append(b_training)
	var b_host := _row_button("Como hospedar uma partida", _show_hosting)
	v.add_child(b_host)
	_main_buttons.append(b_host)

	v.add_child(_menu_section("Ajustes"))
	var b_cfg := _row_button("Configurações", _show_settings)
	v.add_child(b_cfg)
	_main_buttons.append(b_cfg)
	if not OS.has_feature("web"):
		var b_quit := _row_button("Sair", func(): get_tree().quit(), "ghost")
		v.add_child(b_quit)
		_main_buttons.append(b_quit)
	return panel

func _show_main() -> void:
	_current_screen = "main"
	_capture_mouse_off()
	if _bg != null:
		_bg.set_glow(Vector2(0.30, 0.44), 1.0, 0.3)
	var slot := _new_frame("Menu principal", false)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 36)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	slot.add_child(row)
	var hero := _build_hero()
	row.add_child(hero)
	var panel := _build_main_menu()
	# O menu cresceu (mochilas): rola dentro de uma altura fixa em telas baixas.
	var sc := ScrollContainer.new()
	sc.name = "MainMenuScroll"
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	sc.follow_focus = true
	sc.custom_minimum_size = Vector2(420, 560)
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(panel)
	row.add_child(sc)
	row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_chain_focus(_main_buttons, true)
	_stagger([hero, panel], 0.04, 0.15)
	if _main_buttons.size() > 0:
		var first: Button = _main_buttons[0]
		first.grab_focus.call_deferred()

# ---------------------------------------------------------------------------
# Jogar agora (offline)
# ---------------------------------------------------------------------------

func _local_profile_name() -> String:
	var pname: String = str(Settings.player_name).strip_edges()
	if pname == "":
		pname = "Você"
	return pname

func _on_play_now() -> void:
	var seed_v := (int(Time.get_ticks_usec()) % 1000000) + 1
	var mid := str(Settings.sanitize_map_id(Settings.map_id))
	var opts := {"map_id": mid, "match_time": float(_profile_match_minutes()) * 60.0}
	# OfflineSession.new(seed, nome, map_id|opções) — chamada dinâmica para o menu
	# continuar parseável em branches sem o registro de mapas (aí vai o padrão).
	var ctor: Variant = OfflineSession
	var session = ctor.new(seed_v, _local_profile_name(), opts) if ResourceLoader.exists(Settings.MAP_REGISTRY_PATH) else ctor.new(seed_v, _local_profile_name())
	_start_game(session, false, mid)

func _on_play_tutorial() -> void:
	var seed_v := (int(Time.get_ticks_usec()) % 1000000) + 1
	var session = TutorialSession.new(seed_v, _local_profile_name())
	_start_game(session, false, str(Settings.DEFAULT_MAP_ID))

func _make_loading_veil(place_title: String = "") -> CanvasLayer:
	var layer := CanvasLayer.new()
	layer.name = "LoadingVeil"
	layer.layer = 40
	var bg := ColorRect.new()
	bg.color = D.INK_DEEP
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(bg)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(center)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(v)
	var sec := D.heading("CARREGANDO", D.FS_TINY, D.MUTED)
	sec.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(sec)
	var ttl := D.title(place_title if place_title != "" else "PREPARANDO O MAPA", 26, D.TEXT)
	ttl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(ttl)
	var line := D.divider(Color(D.AMBER.r, D.AMBER.g, D.AMBER.b, 0.85))
	line.custom_minimum_size = Vector2(220, 2)
	line.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(line)
	return layer

func _start_game(session, online: bool, map_id: String = "") -> void:
	if ui_layer != null:
		ui_layer.visible = false
	_capture_mouse_off()
	# Véu de carregamento: o mapa leva alguns quadros para ser construído e
	# os primeiros draws compilam shaders; mostramos o aviso em vez do menu congelado.
	var veil_title := "PREPARANDO A PARTIDA"
	if not online:
		var mid := map_id if map_id != "" else str(Settings.map_id)
		veil_title = "CARREGANDO %s" % Settings.map_name(mid).to_upper()
	var veil := _make_loading_veil(veil_title)
	add_child(veil)
	await get_tree().process_frame
	await get_tree().process_frame
	var gv := GameViewScript.new()
	gv.name = "GameView"
	gv.session = session
	gv.is_online = online
	gv.local_name = str(Settings.player_name)
	gv.exit_to_menu.connect(_on_game_exit.bind(gv))
	add_child(gv)
	_game_view = gv
	for _i in 3:
		await get_tree().process_frame
	if is_instance_valid(veil):
		veil.queue_free()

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
	_current_screen = "join"
	_capture_mouse_off()
	if _bg != null:
		_bg.set_glow(Vector2(0.5, 0.30), 0.9, 0.3)
	var slot := _new_frame("Jogar com amigos")
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(800, 0)
	panel.add_theme_stylebox_override("panel", _frame_style())
	slot.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	panel.add_child(v)
	v.add_child(_screen_header("Sala privada · online", "Jogar com amigos",
		"Um amigo (ou você) precisa hospedar o servidor em uma VPS simples. Quem hospeda compartilha o endereço e a senha; todos entram por aqui, direto no navegador — ninguém precisa instalar o jogo. As vagas que sobrarem são completadas por bots.", 716.0))
	v.add_child(D.divider())

	var card := _card(v, D.PANEL_LO, D.LINE, 16, 14)
	var e_name := _field_row(card, "Seu nome", 132.0, "Fugitivo", str(Settings.player_name), 16)
	var e_url := _field_row(card, "Endereço", 132.0, "wss://jogo.seudominio.com  ou  localhost:9000")
	var e_pw := _field_row(card, "Senha da sala", 132.0, "senha combinada com o anfitrião", "", 0, true)

	var hint_row := HBoxContainer.new()
	hint_row.add_theme_constant_override("separation", 8)
	var hint_tag := D.tag("DICA", D.INFO)
	hint_tag.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	hint_row.add_child(hint_tag)
	hint_row.add_child(_text("Em páginas HTTPS (o jogo no navegador) use wss://. Em teste local use localhost:9000 com o servidor em ws://.", D.FS_SMALL, D.MUTED, 660.0))
	v.add_child(hint_row)

	var err := Ui.label("", D.FS_SMALL + 1, D.DANGER)
	err.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	err.custom_minimum_size = Vector2(716, 0)
	v.add_child(err)

	var b_join := Ui.button("Entrar na partida", 340, 50, "primary", 19)
	b_join.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_wire_lift(b_join)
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

	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	actions.add_theme_constant_override("separation", 10)
	var b_tut := Ui.button("Ver tutorial completo para hospedar (VPS)", 360, 42)
	b_tut.pressed.connect(_show_hosting)
	actions.add_child(b_tut)
	var b_back := Ui.button("Voltar", 150, 42)
	b_back.pressed.connect(_show_main)
	actions.add_child(b_back)
	v.add_child(actions)
	_chain_focus([b_join, b_tut, b_back], true)
	b_join.grab_focus.call_deferred()
	e_url.text_submitted.connect(func(_t): b_join.grab_focus())

# ---------------------------------------------------------------------------
# Como jogar
# ---------------------------------------------------------------------------

func _how_step(parent: Control, num_text: String, title_text: String, desc: String, foot: String) -> void:
	var p := PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.add_theme_stylebox_override("panel", _with_margins(D.style_panel(D.PANEL_LO, D.LINE, 5, 1, 0), 14, 12))
	parent.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 5)
	p.add_child(v)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	var num := D.kicker(num_text, D.AMBER, 2)
	num.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(num)
	head.add_child(D.heading(title_text, D.FS_H2 - 6, D.TEXT))
	v.add_child(head)
	v.add_child(_text(desc, D.FS_SMALL, D.TEXT, 250.0))
	v.add_child(_text(foot, D.FS_TINY, D.MUTED, 250.0))

func _route_cell(grid: GridContainer, route_name: String, tool_name: String) -> void:
	var cell := HBoxContainer.new()
	cell.add_theme_constant_override("separation", 8)
	cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var bullet := Ui.label("›", D.FS_SMALL, D.AMBER)
	bullet.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cell.add_child(bullet)
	var name_l := Ui.label(route_name, D.FS_SMALL, D.TEXT)
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cell.add_child(name_l)
	var tool_l := Ui.label(tool_name, D.FS_SMALL, D.AMBER_GLOW)
	tool_l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cell.add_child(tool_l)
	grid.add_child(cell)

func _ctl_cell(grid: GridContainer, keys: Array, desc: String) -> void:
	var cell := HBoxContainer.new()
	cell.add_theme_constant_override("separation", 6)
	cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var kb := HBoxContainer.new()
	kb.add_theme_constant_override("separation", 4)
	kb.custom_minimum_size = Vector2(112, 0)
	kb.alignment = BoxContainer.ALIGNMENT_BEGIN
	for k in keys:
		kb.add_child(D.keycap(str(k), D.FS_TINY))
	cell.add_child(kb)
	var l := Ui.label(desc, D.FS_SMALL, D.TEXT)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cell.add_child(l)
	grid.add_child(cell)

func _show_how() -> void:
	_current_screen = "how"
	_capture_mouse_off()
	if _bg != null:
		_bg.set_glow(Vector2(0.5, 0.26), 0.85, 0.3)
	var slot := _new_frame("Como jogar")
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(960, 0)
	panel.add_theme_stylebox_override("panel", _frame_style())
	slot.add_child(panel)
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 10)
	panel.add_child(outer)
	outer.add_child(_screen_header("Guia rápido", "Como jogar", "Quatro passos para escapar. O resto é jogada.", 880.0))

	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(0, 440)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	outer.add_child(sc)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 6)
	sc.add_child(v)

	# --- Quatro passos visuais: Ferramenta -> Quadro -> Rota sua -> Extração ---
	var steps := GridContainer.new()
	steps.columns = 2
	steps.add_theme_constant_override("h_separation", 10)
	steps.add_theme_constant_override("v_separation", 10)
	v.add_child(steps)
	_how_step(steps, "01", "Ferramenta", "Encontre a ferramenta certa pelo mapa e selecione com 1, 2 ou 3.", "E pega · segure E junto à rota com o blecaute ativo (Chave 4,5 s · Alicate 6,0 s · Pé de Cabra 7,0 s · Cartão 2,5 s · Pá 5,5 s)")
	_how_step(steps, "02", "Quadro de energia", "O disjuntor fica no corredor: segure E por 3,5 s para desligar a luz por ~40 s.", "Com energia ligada a trava resiste e o alarme toca · no blecaute o canal roda em silêncio e a visão do vigia cai")
	_how_step(steps, "03", "Rota sua", "Junto ao portão, com a ferramenta certa e o blecaute ativo, segure E para reivindicar a rota.", "Abre por %d s e dispara o alarme · rivais podem segurar E no seu portão para puxar o alarme e fechá-lo · se você for preso, sua rota é liberada" % int(CFG.GATE_WINDOW))
	_how_step(steps, "04", "Extração", "Fique na área marcada até o anel completar.", "6 s dentro da zona · cada um escapa quando quiser; a partida segue até o último ou o tempo acabar")

	# --- Rotas por mapa: qual ferramenta abre cada saída ---
	var c_routes := _section_card(v, "ROTAS POR MAPA", D.AMBER, 16, 10)
	var rgrid := GridContainer.new()
	rgrid.columns = 2
	rgrid.add_theme_constant_override("h_separation", 24)
	rgrid.add_theme_constant_override("v_separation", 4)
	c_routes.add_child(rgrid)
	for pair in [
		["Escola · Portão da Portaria", "Chave do Portão"],
		["Escola · Portão da Quadra", "Pé de cabra"],
		["Escola · Janela do Refeitório", "Alicate de Corte"],
		["Escola · Saída de Incêndio", "Chave do Portão"],
		["Mercado · Portão da Doca", "Alicate de Corte"],
		["Mercado · Portão de Serviço", "Pé de cabra"],
		["Mercado · Saída da Câmara Fria", "Chave do Portão"],
		["Mercado · Portão do Estacionamento", "Chave do Portão"],
		["Estação · Portão da Plataforma", "Pé de Cabra"],
		["Estação · Saída das Cancelas", "Chave do Portão"],
		["Estação · Cerca do Pátio de Cargas", "Alicate de Corte"],
		["Estação · Boca do Túnel", "Chave do Portão"],
		["Hospital · Porta da Recepção", "Cartão de Acesso"],
		["Hospital · Portão da Ambulância", "Pé de Cabra"],
		["Hospital · Janela da Farmácia", "Alicate de Corte"],
		["Hospital · Porta do Expurgo", "Chave do Portão"],
		["Fazenda · Vala da Horta", "Pá"],
		["Fazenda · Cerca Elétrica do Curral", "Só no blecaute"],
		["Fazenda · Porteira do Pátio", "Chave do Portão"],
		["Fazenda · Tela da Estufa", "Alicate de Corte"],
		["Bairro · Portão Principal", "Chave do Portão"],
		["Bairro · Portão de Serviço", "Pé de Cabra"],
		["Bairro · Cerca do Pátio", "Alicate de Corte"],
		["Bairro · Bueiro da Viela Sul", "Pé de Cabra"],
	]:
		_route_cell(rgrid, str(pair[0]), str(pair[1]))
	c_routes.add_child(_text("O mapa pode ser trocado em Jogar: Escola Municipal, Mercado Municipal, Estação Linha Morta, Hospital São Camilo, Fazenda Santa Helena ou Bairro Abandonado. No hospital as macas escondem; na fazenda o cão late para quem corre perto, as galinhas cacarejam e a cerca elétrica só abre durante o blecaute (o quadro de energia fica na casa).", D.FS_TINY, D.MUTED, 840.0))

	# --- O vigia e os quatro princípios ---
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 10)
	v.add_child(cols)
	var c_guard := _card(cols, D.PANEL_LO, D.LINE, 16, 12)
	c_guard.add_child(D.kicker("O VIGIA", D.DANGER, 2))
	c_guard.add_child(_text("Ele patrulha, vê e ouve. Barulho alto (correr, forçar portas, alarme) leva o vigia até o local. Se ele encostar em você, você é detido, perde os itens e volta depois de alguns segundos.", D.FS_SMALL, D.TEXT, 420.0))
	c_guard.add_child(_text("Agache com C, quebre a linha de visão e esconda-se com E.", D.FS_TINY, D.MUTED, 420.0))
	var c_prin := _card(cols, D.PANEL_LO, D.LINE, 16, 12)
	c_prin.add_child(D.kicker("OS QUATRO PRINCÍPIOS", D.AMBER, 2))
	_bullet_row(c_prin, "Cada um por si: os outros fugitivos também querem escapar.", 420.0)
	_bullet_row(c_prin, "Barulho importa: correr e forçar portas atraem o vigia.", 420.0)
	_bullet_row(c_prin, "Rota reivindicada: só o dono passa pelo portão aberto.", 420.0)
	_bullet_row(c_prin, "Saída livre: cada um escapa quando quiser; a partida segue até o último ou o tempo acabar.", 420.0)

	# --- Controles ---
	var c_ctl := _section_card(v, "Controles", D.MUTED, 16, 10)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 24)
	grid.add_theme_constant_override("v_separation", 4)
	c_ctl.add_child(grid)
	_ctl_cell(grid, ["W", "A", "S", "D"], "Mover")
	_ctl_cell(grid, ["Mouse"], "Olhar")
	_ctl_cell(grid, ["Shift"], "Correr — faz barulho, gasta fôlego")
	_ctl_cell(grid, ["Espaço"], "Pular")
	_ctl_cell(grid, ["C"], "Agachar — silencioso")
	_ctl_cell(grid, ["E"], "Interagir / segurar E (rotas, quadro de energia, armário) / esconder")
	_ctl_cell(grid, ["1", "2", "3"], "Selecionar item")
	_ctl_cell(grid, ["Clique"], "Usar o item selecionado")
	_ctl_cell(grid, ["Q"], "Trocar de item")
	_ctl_cell(grid, ["G"], "Descartar item")
	_ctl_cell(grid, ["Esc"], "Pausa / soltar o mouse")

	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	foot.add_theme_constant_override("separation", 10)
	var b_tut := Ui.button("Jogar treino", 240, 42, "primary")
	b_tut.pressed.connect(_on_play_tutorial)
	_wire_lift(b_tut)
	foot.add_child(b_tut)
	var b_back := Ui.button("Voltar", 200, 42)
	b_back.pressed.connect(_show_main)
	foot.add_child(b_back)
	outer.add_child(foot)
	_chain_focus([b_tut, b_back], true)
	b_tut.grab_focus.call_deferred()

# ---------------------------------------------------------------------------
# Como hospedar uma partida (tutorial VPS)
# ---------------------------------------------------------------------------

func _show_hosting() -> void:
	_current_screen = "hosting"
	_capture_mouse_off()
	if _bg != null:
		_bg.set_glow(Vector2(0.5, 0.26), 0.85, 0.3)
	var slot := _new_frame("Como hospedar uma partida")
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(960, 0)
	panel.add_theme_stylebox_override("panel", _frame_style())
	slot.add_child(panel)
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 10)
	panel.add_child(outer)
	outer.add_child(_screen_header("Servidor dedicado · VPS", "Hospedar uma partida"))

	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(0, 434)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	outer.add_child(sc)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 10)
	sc.add_child(v)
	var w := 850.0

	var c_intro := _section_card(v, "Visão geral")
	c_intro.add_child(_text("Uma instância do servidor dedicado = uma sala privada. Você aluga uma VPS Linux barata (1 vCPU e 512 MB–1 GB já bastam), roda o servidor em modo headless e compartilha o endereço e a senha com os amigos. O servidor é a autoridade: ele valida movimentos, itens, portas, capturas, o vigia e a vitória.", D.FS_BODY, D.TEXT, w))

	var s1 := _step_card(v, "01", "Envie o servidor para a VPS")
	s1.add_child(_text("Gere o binário Linux no seu computador (ou baixe o artefato da release):", D.FS_BODY - 1, D.TEXT, w))
	_code_block(s1, "godot --headless --path . --export-release \"Linux Server\" build/fuga-server-linux/fuga-server.x86_64")
	s1.add_child(_text("Copie para a VPS:", D.FS_BODY - 1, D.TEXT, w))
	_code_block(s1, "scp -r build/fuga-server-linux/* usuario@IP_DA_VPS:/opt/fuga/")
	s1.add_child(_text("Instale a pasta deploy/ junto (deploy/fuga.env.example, deploy/fuga-server.service, deploy/Caddyfile.example, deploy/start-server.sh).", D.FS_BODY - 1, D.TEXT, w))

	var s2 := _step_card(v, "02", "Configure porta, bind e senha")
	s2.add_child(_text("Crie /opt/fuga/fuga.env (baseado em deploy/fuga.env.example):", D.FS_BODY - 1, D.TEXT, w))
	_code_block(s2, "FUGA_PORT=9000\nFUGA_BIND=127.0.0.1\nFUGA_PASSWORD=troque-por-uma-senha-forte\nFUGA_AUTOSTART=0")
	s2.add_child(_text("FUGA_PASSWORD_FILE também é aceito (arquivo com chmod 600) — nunca coloque a senha no Git. FUGA_BIND=127.0.0.1 deixa o Godot acessível só localmente, atrás do Caddy; use 0.0.0.0 apenas se não houver proxy (ex.: testes na rede local). FUGA_AUTOSTART=1 inicia uma partida só-bots imediatamente e reinicia partidas sozinho.", D.FS_BODY - 1, D.TEXT, w))

	var s3 := _step_card(v, "03", "Inicie o servidor em modo headless")
	s3.add_child(_text("Manual (para testar):", D.FS_BODY - 1, D.TEXT, w))
	_code_block(s3, "set -a; . /opt/fuga/fuga.env; set +a\n/opt/fuga/fuga-server.x86_64 --headless -- --server")
	s3.add_child(_text("Ou use o script: ./start-server.sh (lê fuga.env e executa com --headless --server).\nO servidor escreve logs no stdout/stderr sem nunca imprimir a senha.", D.FS_BODY - 1, D.TEXT, w))

	var s4 := _step_card(v, "04", "Mantenha rodando e veja os logs")
	_code_block(s4, "sudo cp /opt/fuga/fuga-server.service /etc/systemd/system/\nsudo systemctl daemon-reload\nsudo systemctl enable --now fuga-server")
	s4.add_child(_kv_row("Logs", "sudo journalctl -u fuga-server -f", w - 110.0))
	s4.add_child(_kv_row("Reiniciar", "sudo systemctl restart fuga-server", w - 110.0))
	s4.add_child(_kv_row("Atualizar", "substitua o binário e rode sudo systemctl restart fuga-server", w - 110.0))

	var s5 := _step_card(v, "05", "Firewall e WSS com Caddy (para navegadores)")
	s5.add_child(_text("Páginas HTTPS só podem abrir conexões wss://. Aponte um subdomínio para o IP da VPS (registro A/AAAA), libere as portas 80 e 443 (TCP e UDP) no firewall e rode o Caddy com deploy/Caddyfile.example:", D.FS_BODY - 1, D.TEXT, w))
	_code_block(s5, "jogo.seudominio.com {\n    reverse_proxy 127.0.0.1:9000\n}")
	s5.add_child(_text("O Caddy emite e renova o certificado sozinho e encaminha o WebSocket para o servidor Godot. Não exponha a porta 9000 na internet quando usar o proxy. Não desative a validação de certificados.", D.FS_BODY - 1, D.TEXT, w))

	var s6 := _step_card(v, "06", "Conecte os amigos pelo navegador")
	s6.add_child(_text("Cada amigo abre o jogo no navegador, entra em \"Jogar com amigos\", informa wss://jogo.seudominio.com, a senha e o nome, e clica em \"Entrar na partida\". O primeiro a entrar vira anfitrião e pode iniciar a partida (\"Iniciar partida\" aparece quando ele está na sala); vagas vazias são preenchidas por bots. Quem cair durante a partida é substituído por um bot.", D.FS_BODY - 1, D.TEXT, w))

	var docs_row := HBoxContainer.new()
	docs_row.add_theme_constant_override("separation", 8)
	var docs_tag := D.tag("DOCS", D.AMBER)
	docs_tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	docs_row.add_child(docs_tag)
	docs_row.add_child(_text("Tutorial completo e detalhado no repositório: docs/hosting-vps.md", D.FS_SMALL + 1, D.AMBER_GLOW, w - 60.0))
	v.add_child(docs_row)

	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	var b_back := Ui.button("Voltar", 300, 42)
	b_back.pressed.connect(_show_main_from_hosting)
	foot.add_child(b_back)
	outer.add_child(foot)
	b_back.grab_focus.call_deferred()

func _show_main_from_hosting() -> void:
	_show_main()

func _kv_row(key_text: String, value_text: String, wrap_w: float) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var k := D.kicker(key_text, D.MUTED, 1)
	k.custom_minimum_size = Vector2(82, 0)
	k.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(k)
	var val := _text(value_text, D.FS_SMALL + 1, D.AMBER_GLOW, wrap_w)
	val.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(val)
	return row

# ---------------------------------------------------------------------------
# Configurações
# ---------------------------------------------------------------------------

func _show_settings() -> void:
	_current_screen = "settings"
	_capture_mouse_off()
	if _bg != null:
		_bg.set_glow(Vector2(0.5, 0.32), 0.9, 0.3)
	var slot := _new_frame("Configurações")
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(840, 0)
	panel.add_theme_stylebox_override("panel", _frame_style())
	slot.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	panel.add_child(v)
	v.add_child(_screen_header("Preferências", "Configurações"))
	v.add_child(D.divider())

	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 12)
	v.add_child(cols)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 12)
	cols.add_child(left)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 12)
	cols.add_child(right)

	var c_id := _section_card(left, "Jogador", D.AMBER, 14, 10)
	var e_name := _field_row(c_id, "Seu nome", 92.0, "Fugitivo", str(Settings.player_name), 16)

	var c_map := _section_card(left, "Mapa padrão", D.AMBER, 14, 10)
	c_map.add_child(_map_picker())
	c_map.add_child(_text("Vale para \"Jogar agora\". O treino sempre acontece na Escola Municipal.", D.FS_TINY, D.MUTED, 320.0))

	var c_ctl := _section_card(right, "Controles e áudio", D.AMBER, 14, 10)
	var s_slider := HSlider.new()
	s_slider.min_value = 0.0004
	s_slider.max_value = 0.008
	s_slider.step = 0.0001
	s_slider.value = float(Settings.mouse_sensitivity)
	var s_val := _slider_row(c_ctl, "Sensibilidade", s_slider, "%.1f" % (float(Settings.mouse_sensitivity) * 1000.0), 92.0)
	s_slider.value_changed.connect(func(val: float):
		Settings.mouse_sensitivity = val
		s_val.text = "%.1f" % (val * 1000.0)
		Settings.save_settings()
	)
	var v_slider := HSlider.new()
	v_slider.min_value = 0.0
	v_slider.max_value = 1.0
	v_slider.step = 0.01
	v_slider.value = float(Settings.master_volume)
	var v_val := _slider_row(c_ctl, "Volume geral", v_slider, "%d%%" % int(float(Settings.master_volume) * 100.0), 92.0)
	v_slider.value_changed.connect(func(val: float):
		Settings.master_volume = val
		v_val.text = "%d%%" % int(val * 100.0)
		Settings.apply_audio()
		Settings.save_settings()
	)

	var c_screen := _section_card(left, "Tela", D.AMBER, 14, 10)
	var c_full := Ui.toggle("Tela cheia", bool(Settings.fullscreen))
	c_full.toggled.connect(func(on: bool):
		Settings.fullscreen = on
		Settings.save_settings()
		Settings.apply_fullscreen()
	)
	c_screen.add_child(c_full)
	var c_fps := Ui.toggle("Mostrar FPS", bool(Settings.show_fps))
	c_fps.toggled.connect(func(on: bool):
		Settings.show_fps = on
		Settings.save_settings()
	)
	c_screen.add_child(c_fps)
	if OS.has_feature("web"):
		c_screen.add_child(_text("No navegador, a tela cheia e o som só são ativados após um clique na página. O mouse é preso à janela durante a partida (Esc solta).", D.FS_TINY, D.MUTED, 320.0))

	var row_b := HBoxContainer.new()
	row_b.alignment = BoxContainer.ALIGNMENT_CENTER
	row_b.add_theme_constant_override("separation", 12)
	var b_save := Ui.button("Salvar", 220, 46, "primary")
	b_save.pressed.connect(func():
		var n := e_name.text.strip_edges()
		if n != "":
			Settings.player_name = n.substr(0, 16)
		Settings.save_settings()
		_show_main()
	)
	_wire_lift(b_save)
	row_b.add_child(b_save)
	var b_back := Ui.button("Voltar", 220, 46)
	b_back.pressed.connect(func():
		Settings.save_settings()
		_show_main()
	)
	row_b.add_child(b_back)
	v.add_child(row_b)
	_chain_focus([b_save, b_back], true)
	b_save.grab_focus.call_deferred()
