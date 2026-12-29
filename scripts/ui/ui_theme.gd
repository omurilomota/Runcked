extends RefCounted
## Tema "Perímetro Noturno" — construído em código sobre os tokens de design.gd.
## As constantes COL_* e os builders abaixo são a API pública consumida por
## main.gd, hud.gd e game_view.gd; os valores espelham design.gd.

const D = preload("res://scripts/ui/design.gd")

const COL_BG := D.INK_DEEP
const COL_PANEL := D.PANEL
const COL_PANEL_LIGHT := D.PANEL_HI
const COL_BORDER := D.LINE
const COL_TEXT := D.TEXT
const COL_MUTED := D.MUTED
const COL_ACCENT := D.AMBER
const COL_ACCENT_DARK := D.AMBER_DIM
const COL_DANGER := D.DANGER
const COL_OK := D.OK

# ---------------------------------------------------------------------------
# Styleboxes
# ---------------------------------------------------------------------------

static func _sb(bg: Color, border: Color, border_w: int = 1, radius: int = 4, pad_h: int = 14, pad_v: int = 9) -> StyleBoxFlat:
	var sb := D.style_panel(bg, border, radius, border_w, 0)
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	return sb

static func _empty() -> StyleBoxEmpty:
	return StyleBoxEmpty.new()

static func _glow(sb: StyleBoxFlat, color: Color, size: int, offset: Vector2 = Vector2.ZERO) -> StyleBoxFlat:
	sb.shadow_color = color
	sb.shadow_size = size
	sb.shadow_offset = offset
	return sb

# ---------------------------------------------------------------------------
# Ícones gerados (sem assets externos)
# ---------------------------------------------------------------------------

static func _dot_tex(color: Color, size: int = 14, ring: Color = Color(0, 0, 0, 0), ring_w: float = 0.0) -> ImageTexture:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var c := (size - 1) * 0.5
	var r := c - 0.5
	for y in size:
		for x in size:
			var d := Vector2(x - c, y - c).length()
			var a := clampf(r - d + 0.5, 0.0, 1.0)
			var col := color
			if ring_w > 0.0 and d > r - ring_w:
				col = ring
			img.set_pixel(x, y, Color(col.r, col.g, col.b, col.a * a))
	return ImageTexture.create_from_image(img)

static func _check_tex(checked: bool) -> ImageTexture:
	var s := 18
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	var c := (s - 1) * 0.5
	var half := 7.0
	var rad := 3.0
	var border_w := 1.25
	for y in s:
		for x in s:
			var p := Vector2(x - c, y - c)
			var q := Vector2(absf(p.x) - (half - rad), absf(p.y) - (half - rad))
			var d := Vector2(maxf(q.x, 0.0), maxf(q.y, 0.0)).length() + minf(maxf(q.x, q.y), 0.0) - rad
			var inside := clampf(0.5 - d, 0.0, 1.0)
			var col := Color(0, 0, 0, 0)
			if checked:
				var edge := clampf(0.5 - absf(d + 0.5), 0.0, 1.0)
				col = D.AMBER.lerp(D.AMBER_GLOW, edge)
				col.a = inside
				# marca de verificação em INK
				var a1 := Vector2(-4.2, 0.2)
				var b1 := Vector2(-1.2, 3.2)
				var a2 := Vector2(-1.2, 3.2)
				var b2 := Vector2(4.4, -3.4)
				var cd := minf(_seg_dist(p, a1, b1), _seg_dist(p, a2, b2))
				var mark := clampf(1.5 - cd + 0.5, 0.0, 1.0)
				if mark > 0.0:
					col = col.lerp(D.INK_DEEP, mark)
			else:
				var border := clampf(0.5 - d, 0.0, 1.0) - clampf(0.5 - (d + border_w), 0.0, 1.0)
				var ring_col := D.LINE_HI
				col = Color(ring_col.r, ring_col.g, ring_col.b, border)
			img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)

static func _seg_dist(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
	return (p - (a + ab * t)).length()

# ---------------------------------------------------------------------------
# Tema global
# ---------------------------------------------------------------------------

static func make_theme() -> Theme:
	var t := Theme.new()
	t.default_font_size = D.FS_BODY
	var reg := D.font_regular()
	if reg != null:
		t.default_font = reg
	var semi := D.font_semibold()
	var bold := D.font_bold()

	# --- Botões ---
	var b_normal := _sb(D.PANEL_HI, D.LINE, 1, 4, 16, 9)
	b_normal.border_width_bottom = 2
	b_normal.border_color = D.LINE_HI
	var b_hover := _glow(_sb(D.PANEL_HI.lerp(D.AMBER, 0.12), D.AMBER, 1, 4, 16, 9), Color(D.AMBER, 0.22), 9, Vector2(0, -1))
	var b_pressed := _sb(D.PANEL_HI.lerp(D.AMBER, 0.22), D.AMBER_GLOW, 1, 4, 16, 9)
	b_pressed.border_width_bottom = 1
	var b_focus := _sb(Color(0, 0, 0, 0), D.AMBER_GLOW, 2, 4, 16, 9)
	var b_disabled := _sb(D.PANEL_LO, D.LINE, 1, 4, 16, 9)
	t.set_stylebox("normal", "Button", b_normal)
	t.set_stylebox("hover", "Button", b_hover)
	t.set_stylebox("pressed", "Button", b_pressed)
	t.set_stylebox("hover_pressed", "Button", b_pressed)
	t.set_stylebox("focus", "Button", b_focus)
	t.set_stylebox("disabled", "Button", b_disabled)
	if semi != null:
		t.set_font("font", "Button", semi)
	t.set_font_size("font_size", "Button", D.FS_BODY)
	t.set_color("font_color", "Button", D.TEXT)
	t.set_color("font_hover_color", "Button", D.AMBER_GLOW)
	t.set_color("font_pressed_color", "Button", D.AMBER_GLOW)
	t.set_color("font_hover_pressed_color", "Button", D.AMBER_GLOW)
	t.set_color("font_focus_color", "Button", D.AMBER_GLOW)
	t.set_color("font_disabled_color", "Button", D.FAINT)
	t.set_color("icon_normal_color", "Button", D.TEXT)
	t.set_color("icon_hover_color", "Button", D.AMBER_GLOW)
	t.set_color("icon_focus_color", "Button", D.AMBER_GLOW)
	t.set_color("icon_pressed_color", "Button", D.AMBER_GLOW)

	# --- Painéis ---
	var panel_sb := _sb(Color(D.PANEL.r, D.PANEL.g, D.PANEL.b, 0.96), D.LINE, 1, 6, 16, 14)
	panel_sb.border_width_top = 1
	t.set_stylebox("panel", "PanelContainer", panel_sb)
	t.set_stylebox("panel", "Panel", panel_sb)

	# --- Labels ---
	t.set_color("font_color", "Label", D.TEXT)

	# --- Campos de texto ---
	var le_normal := _sb(D.INK_DEEP, D.LINE, 1, 4, 12, 9)
	var le_focus := _glow(_sb(D.INK_DEEP, D.AMBER, 2, 4, 12, 9), Color(D.AMBER, 0.20), 8)
	var le_readonly := _sb(D.PANEL_LO, D.LINE, 1, 4, 12, 9)
	t.set_stylebox("normal", "LineEdit", le_normal)
	t.set_stylebox("focus", "LineEdit", le_focus)
	t.set_stylebox("read_only", "LineEdit", le_readonly)
	t.set_font_size("font_size", "LineEdit", D.FS_BODY)
	t.set_color("font_color", "LineEdit", D.TEXT)
	t.set_color("font_selected_color", "LineEdit", D.INK_DEEP)
	t.set_color("font_placeholder_color", "LineEdit", D.FAINT)
	t.set_color("font_uneditable_color", "LineEdit", D.MUTED)
	t.set_color("caret_color", "LineEdit", D.AMBER_GLOW)
	t.set_color("selection_color", "LineEdit", D.AMBER)

	# --- Barras de progresso ---
	t.set_stylebox("background", "ProgressBar", _sb(Color(D.INK_DEEP.r, D.INK_DEEP.g, D.INK_DEEP.b, 0.72), D.LINE, 1, 4, 2, 2))
	t.set_stylebox("fill", "ProgressBar", _sb(D.AMBER, D.AMBER, 0, 4, 2, 2))
	t.set_color("font_color", "ProgressBar", D.TEXT)

	# --- Sliders ---
	var track := _sb(D.PANEL_LO, D.LINE, 1, 4, 0, 2)
	var fill := _sb(D.AMBER, D.AMBER, 0, 4, 0, 2)
	var fill_hi := _glow(_sb(D.AMBER_GLOW, D.AMBER_GLOW, 0, 4, 0, 2), Color(D.AMBER, 0.25), 6)
	t.set_stylebox("slider", "HSlider", track)
	t.set_stylebox("grabber_area", "HSlider", fill)
	t.set_stylebox("grabber_area_highlight", "HSlider", fill_hi)
	if bold != null:
		t.set_font("font", "HSlider", bold)
	t.set_icon("grabber", "HSlider", _dot_tex(D.AMBER, 14, D.INK_DEEP, 2.0))
	t.set_icon("grabber_highlight", "HSlider", _dot_tex(D.AMBER_GLOW, 16, D.INK_DEEP, 2.0))
	t.set_icon("grabber_disabled", "HSlider", _dot_tex(D.FAINT, 14))
	t.set_constant("center_grabber", "HSlider", 1)

	# --- CheckBox (toggles) ---
	var cb_clear := _sb(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, 4, 6, 6)
	var cb_hover := _sb(Color(D.AMBER, 0.06), Color(D.AMBER, 0.35), 1, 4, 6, 6)
	var cb_focus := _sb(Color(0, 0, 0, 0), D.AMBER, 2, 4, 6, 6)
	t.set_stylebox("normal", "CheckBox", cb_clear)
	t.set_stylebox("hover", "CheckBox", cb_hover)
	t.set_stylebox("pressed", "CheckBox", cb_clear)
	t.set_stylebox("hover_pressed", "CheckBox", cb_hover)
	t.set_stylebox("focus", "CheckBox", cb_focus)
	if semi != null:
		t.set_font("font", "CheckBox", semi)
	t.set_font_size("font_size", "CheckBox", D.FS_BODY)
	t.set_color("font_color", "CheckBox", D.TEXT)
	t.set_color("font_hover_color", "CheckBox", D.AMBER_GLOW)
	t.set_color("font_pressed_color", "CheckBox", D.AMBER_GLOW)
	t.set_color("font_hover_pressed_color", "CheckBox", D.AMBER_GLOW)
	t.set_color("font_focus_color", "CheckBox", D.AMBER_GLOW)
	t.set_color("font_disabled_color", "CheckBox", D.FAINT)
	t.set_constant("h_separation", "CheckBox", 10)
	t.set_icon("checked", "CheckBox", _check_tex(true))
	t.set_icon("unchecked", "CheckBox", _check_tex(false))
	t.set_icon("checked_disabled", "CheckBox", _check_tex(true))
	t.set_icon("unchecked_disabled", "CheckBox", _check_tex(false))

	# --- Scroll ---
	t.set_stylebox("panel", "ScrollContainer", _empty())
	var bar_bg := _sb(Color(D.INK_DEEP.r, D.INK_DEEP.g, D.INK_DEEP.b, 0.55), Color(0, 0, 0, 0), 0, 3, 3, 3)
	var bar_grab := _sb(D.LINE_HI, Color(0, 0, 0, 0), 0, 3, 3, 3)
	var bar_grab_hi := _sb(D.AMBER, Color(0, 0, 0, 0), 0, 3, 3, 3)
	var bar_grab_pr := _sb(D.AMBER_GLOW, Color(0, 0, 0, 0), 0, 3, 3, 3)
	for bar_type in ["VScrollBar", "HScrollBar"]:
		t.set_stylebox("scroll", bar_type, bar_bg)
		t.set_stylebox("scroll_focus", bar_type, bar_bg)
		t.set_stylebox("grabber", bar_type, bar_grab)
		t.set_stylebox("grabber_highlight", bar_type, bar_grab_hi)
		t.set_stylebox("grabber_pressed", bar_type, bar_grab_pr)

	# --- Tooltip ---
	t.set_stylebox("panel", "TooltipPanel", _sb(D.INK_DEEP, D.AMBER_DIM, 1, 4, 10, 6))
	t.set_font_size("font_size", "TooltipLabel", D.FS_SMALL)
	t.set_color("font_color", "TooltipLabel", D.TEXT)
	return t

# ---------------------------------------------------------------------------
# Variantes de botão
# ---------------------------------------------------------------------------

## Aplica uma variante visual ao botão:
## "primary" (ação principal em âmbar), "row" (linha de menu),
## "ghost" (discreto, para ações destrutivas/neutras).
static func apply_button_variant(b: Button, variant: String) -> void:
	match variant:
		"primary":
			var n := _glow(_sb(D.AMBER, D.AMBER_GLOW, 1, 4, 20, 11), Color(D.AMBER, 0.20), 10, Vector2(0, 2))
			var h := _glow(_sb(D.AMBER_GLOW, Color("#f6d8a6"), 1, 4, 20, 11), Color(D.AMBER, 0.36), 12, Vector2(0, 2))
			var p := _sb(D.AMBER_DIM.lerp(D.AMBER, 0.45), D.AMBER, 1, 4, 20, 11)
			var f := _sb(Color(0, 0, 0, 0), D.TEXT, 2, 4, 20, 11)
			b.add_theme_stylebox_override("normal", n)
			b.add_theme_stylebox_override("hover", h)
			b.add_theme_stylebox_override("pressed", p)
			b.add_theme_stylebox_override("hover_pressed", p)
			b.add_theme_stylebox_override("focus", f)
			for c in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color",
					"icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color"]:
				b.add_theme_color_override(c, D.INK_DEEP)
		"row":
			var n := _sb(Color(D.PANEL_HI, 0.0), Color(0, 0, 0, 0), 1, 4, 14, 8)
			var h := _sb(Color(D.AMBER, 0.09), Color(D.AMBER, 0.65), 1, 4, 14, 8)
			var p := _sb(Color(D.AMBER, 0.18), D.AMBER_GLOW, 1, 4, 14, 8)
			var f := _sb(Color(D.AMBER, 0.06), D.AMBER_GLOW, 2, 4, 14, 8)
			b.add_theme_stylebox_override("normal", n)
			b.add_theme_stylebox_override("hover", h)
			b.add_theme_stylebox_override("pressed", p)
			b.add_theme_stylebox_override("hover_pressed", p)
			b.add_theme_stylebox_override("focus", f)
			b.add_theme_color_override("font_color", D.TEXT)
			b.add_theme_color_override("font_hover_color", D.AMBER_GLOW)
			b.add_theme_color_override("font_focus_color", D.AMBER_GLOW)
			b.add_theme_color_override("font_pressed_color", D.AMBER_GLOW)
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		"ghost":
			var n := _sb(Color(0, 0, 0, 0), Color(D.LINE, 0.55), 1, 4, 14, 8)
			var h := _sb(Color(D.DANGER, 0.10), D.DANGER, 1, 4, 14, 8)
			var p := _sb(Color(D.DANGER, 0.20), D.DANGER, 1, 4, 14, 8)
			var f := _sb(Color(0, 0, 0, 0), D.DANGER, 2, 4, 14, 8)
			b.add_theme_stylebox_override("normal", n)
			b.add_theme_stylebox_override("hover", h)
			b.add_theme_stylebox_override("pressed", p)
			b.add_theme_stylebox_override("hover_pressed", p)
			b.add_theme_stylebox_override("focus", f)
			b.add_theme_color_override("font_color", D.MUTED)
			b.add_theme_color_override("font_hover_color", D.DANGER)
			b.add_theme_color_override("font_focus_color", D.DANGER)
			b.add_theme_color_override("font_pressed_color", D.DANGER)
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT

# ---------------------------------------------------------------------------
# Builders públicos
# ---------------------------------------------------------------------------

## Título estilizado (bold, centralizado, com sombra curta).
static func title_label(text: String, size: int = 64, color: Color = COL_ACCENT) -> Label:
	var l := D.title(text, size, color)
	l.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.55))
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.add_theme_constant_override("shadow_offset_y", maxi(2, int(size / 20.0)))
	return l

static func label(text: String, size: int = 18, color: Color = COL_TEXT) -> Label:
	return D.label(text, size, color)

static func button(text: String, min_width: float = 260.0, min_height: float = 48.0, variant: String = "default", font_size: int = 0) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(min_width, min_height)
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	if variant != "default":
		apply_button_variant(b, variant)
	if font_size > 0:
		b.add_theme_font_size_override("font_size", font_size)
	return b

## Botão de alternância (liga/desliga) com estado visível no próprio ícone.
static func toggle(text: String, pressed: bool, min_width: float = 0.0, min_height: float = 40.0) -> Button:
	var b := CheckBox.new()
	b.text = text
	b.button_pressed = pressed
	b.custom_minimum_size = Vector2(min_width, min_height)
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_size_override("font_size", D.FS_BODY)
	return b
