extends RefCounted
## Tema visual do jogo (criado em código, sem assets externos).

const COL_BG := Color(0.055, 0.07, 0.10)
const COL_PANEL := Color(0.075, 0.09, 0.13, 0.94)
const COL_PANEL_LIGHT := Color(0.12, 0.145, 0.20, 0.96)
const COL_BORDER := Color(0.20, 0.24, 0.32)
const COL_TEXT := Color(0.93, 0.95, 0.97)
const COL_MUTED := Color(0.60, 0.65, 0.73)
const COL_ACCENT := Color(1.0, 0.70, 0.28)
const COL_ACCENT_DARK := Color(0.72, 0.45, 0.12)
const COL_DANGER := Color(0.95, 0.32, 0.32)
const COL_OK := Color(0.35, 0.85, 0.55)

static func _sb(bg: Color, border: Color, border_w: int = 1, radius: int = 6, pad: int = 10) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad + 4
	sb.content_margin_right = pad + 4
	sb.content_margin_top = pad
	sb.content_margin_bottom = pad
	return sb

static func _load_ui_font() -> Font:
	var candidates := [
		"res://assets/fonts/ChakraPetch-Medium.ttf",
		"res://assets/fonts/ChakraPetch-Regular.ttf",
	]
	for path in candidates:
		if ResourceLoader.exists(path):
			var f = load(path)
			if f is Font:
				return f
	return null

static func make_theme() -> Theme:
	var t := Theme.new()
	t.default_font_size = 18
	var ui_font := _load_ui_font()
	if ui_font != null:
		t.default_font = ui_font
	# Botões
	t.set_stylebox("normal", "Button", _sb(COL_PANEL_LIGHT, COL_BORDER))
	t.set_stylebox("hover", "Button", _sb(Color(0.17, 0.20, 0.27), COL_ACCENT))
	t.set_stylebox("pressed", "Button", _sb(Color(0.24, 0.19, 0.11), COL_ACCENT))
	t.set_stylebox("focus", "Button", _sb(Color(0, 0, 0, 0), COL_ACCENT, 2))
	t.set_stylebox("disabled", "Button", _sb(Color(0.09, 0.10, 0.13), COL_BORDER))
	t.set_color("font_color", "Button", COL_TEXT)
	t.set_color("font_hover_color", "Button", COL_ACCENT)
	t.set_color("font_pressed_color", "Button", COL_ACCENT)
	t.set_color("font_focus_color", "Button", COL_ACCENT)
	t.set_color("font_disabled_color", "Button", COL_MUTED)
	# Painéis
	t.set_stylebox("panel", "PanelContainer", _sb(COL_PANEL, COL_BORDER))
	t.set_stylebox("panel", "Panel", _sb(COL_PANEL, COL_BORDER))
	# Labels
	t.set_color("font_color", "Label", COL_TEXT)
	# Campos de texto
	t.set_stylebox("normal", "LineEdit", _sb(Color(0.04, 0.05, 0.08), COL_BORDER))
	t.set_stylebox("focus", "LineEdit", _sb(Color(0.04, 0.05, 0.08), COL_ACCENT, 2))
	t.set_color("font_color", "LineEdit", COL_TEXT)
	t.set_color("font_placeholder_color", "LineEdit", Color(0.5, 0.55, 0.63))
	t.set_color("caret_color", "LineEdit", COL_ACCENT)
	# Barras de progresso
	t.set_stylebox("background", "ProgressBar", _sb(Color(0, 0, 0, 0.55), COL_BORDER, 1, 5, 2))
	t.set_stylebox("fill", "ProgressBar", _sb(COL_ACCENT, COL_ACCENT, 0, 5, 2))
	t.set_color("font_color", "ProgressBar", COL_TEXT)
	# Sliders
	t.set_stylebox("slider", "HSlider", _sb(Color(0.15, 0.18, 0.24), COL_BORDER, 1, 4, 3))
	t.set_stylebox("grabber_area", "HSlider", _sb(COL_ACCENT, COL_ACCENT, 0, 4, 3))
	t.set_stylebox("grabber_area_highlight", "HSlider", _sb(COL_ACCENT, COL_ACCENT, 0, 4, 3))
	# CheckBox
	t.set_color("font_color", "CheckBox", COL_TEXT)
	t.set_color("font_hover_color", "CheckBox", COL_ACCENT)
	t.set_color("font_pressed_color", "CheckBox", COL_TEXT)
	t.set_stylebox("normal", "CheckBox", _sb(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, 0, 4))
	t.set_stylebox("hover", "CheckBox", _sb(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, 0, 4))
	t.set_stylebox("pressed", "CheckBox", _sb(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, 0, 4))
	t.set_stylebox("focus", "CheckBox", _sb(Color(0, 0, 0, 0), COL_ACCENT, 1, 4, 4))
	# Scroll
	t.set_stylebox("panel", "ScrollContainer", _sb(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, 0, 0))
	return t

## Título estilizado.
static func title_label(text: String, size: int = 64, color: Color = COL_ACCENT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l

static func label(text: String, size: int = 18, color: Color = COL_TEXT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l

static func button(text: String, min_width: float = 260.0, min_height: float = 48.0) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(min_width, min_height)
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	return b

## Botão de alternância (liga/desliga) com estado visível no próprio texto.
static func toggle(text: String, pressed: bool, min_width: float = 0.0, min_height: float = 46.0) -> Button:
	var b := Button.new()
	b.toggle_mode = true
	b.button_pressed = pressed
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(min_width, min_height)
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_size_override("font_size", 16)
	var refresh := func(on: bool) -> void:
		b.text = ("[X] " if on else "[  ] ") + text
	refresh.call(pressed)
	b.toggled.connect(refresh)
	return b
