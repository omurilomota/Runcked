extends RefCounted
## "Perímetro Noturno" — tokens e primitivas visuais do FUGA.
## Todos os componentes de UI (menus, HUD, overlays) devem consumir estas
## constantes e helpers para manter a mesma direção de arte.

# --- Paleta (v0.4.1: contida — âmbar só para ação/atenção, vermelho só para perigo) ---
const INK := Color("#0e1116")
const INK_DEEP := Color("#090c10")
const PANEL := Color("#161a21")
const PANEL_HI := Color("#1e242d")
const PANEL_LO := Color("#11151b")
const LINE := Color("#2a3038")
const LINE_HI := Color("#3a424d")

const AMBER := Color("#d9a04a")
const AMBER_GLOW := Color("#f0c070")
const AMBER_DIM := Color("#7a5c2c")
const DANGER := Color("#c4554d")
const DANGER_DIM := Color("#4a2926")
const OK := Color("#9aa68f")
const INFO := Color("#8c9aa8")

const TEXT := Color("#e6e8eb")
const MUTED := Color("#8b929c")
const FAINT := Color("#5c6570")

# Cores de jogador: tons naturais e dessaturados (aparecem só em pontos/nomes).
const PLAYER_COLORS: Array = [
	Color(0.42, 0.66, 0.72),
	Color(0.72, 0.42, 0.44),
	Color(0.62, 0.68, 0.40),
	Color(0.82, 0.68, 0.38),
]
const PLAYER_SYMBOLS: Array = ["◆", "●", "▲", "■"]

# --- Escala tipográfica ---
const FS_DISPLAY := 72
const FS_TITLE := 48
const FS_H1 := 34
const FS_H2 := 22
const FS_BODY := 16
const FS_SMALL := 13
const FS_TINY := 11

# --- Motion ---
const T_FAST := 0.12
const T_BASE := 0.18
const T_SLOW := 0.28

static func _load_font(paths: Array) -> Font:
	for p in paths:
		if ResourceLoader.exists(p):
			var f = load(p)
			if f is Font:
				return f
	return null

static func font_regular() -> Font:
	return _load_font(["res://assets/fonts/ChakraPetch-Regular.ttf"])

static func font_semibold() -> Font:
	return _load_font(["res://assets/fonts/ChakraPetch-SemiBold.ttf", "res://assets/fonts/ChakraPetch-Regular.ttf"])

static func font_bold() -> Font:
	return _load_font(["res://assets/fonts/ChakraPetch-Bold.ttf", "res://assets/fonts/ChakraPetch-SemiBold.ttf", "res://assets/fonts/ChakraPetch-Regular.ttf"])

# --- Estilos ---
static func style_panel(bg: Color = PANEL, border: Color = LINE, radius: int = 4, border_w: int = 1, pad: int = 12) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad
	sb.content_margin_right = pad
	sb.content_margin_top = pad
	sb.content_margin_bottom = pad
	return sb

static func style_glow(bg: Color, border: Color, radius: int = 4, border_w: int = 1, pad: int = 12, glow: Color = Color(0, 0, 0, 0), glow_size: int = 0) -> StyleBoxFlat:
	var sb := style_panel(bg, border, radius, border_w, pad)
	if glow_size > 0:
		sb.shadow_color = glow
		sb.shadow_size = glow_size
	return sb

# --- Labels ---
static func label(text: String, size: int = FS_BODY, color: Color = TEXT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	var f := font_regular()
	if f != null:
		l.add_theme_font_override("font", f)
	return l

static func title(text: String, size: int = FS_TITLE, color: Color = AMBER) -> Label:
	var l := label(text, size, color)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var f := font_bold()
	if f != null:
		l.add_theme_font_override("font", f)
	return l

static func heading(text: String, size: int = FS_H2, color: Color = AMBER) -> Label:
	var l := label(text, size, color)
	var f := font_semibold()
	if f != null:
		l.add_theme_font_override("font", f)
	return l

static func with_outline(l: Label, color: Color = Color(0, 0, 0, 0.85), size: int = 6) -> Label:
	l.add_theme_color_override("font_outline_color", color)
	l.add_theme_constant_override("outline_size", size)
	return l

# --- Componentes ---
static func keycap(text: String, size: int = FS_SMALL) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := style_panel(PANEL_HI, AMBER, 4, 1, 2)
	sb.content_margin_left = 7
	sb.content_margin_right = 7
	sb.content_margin_top = 1
	sb.content_margin_bottom = 2
	p.add_theme_stylebox_override("panel", sb)
	var l := label(text, size, AMBER_GLOW)
	var f := font_bold()
	if f != null:
		l.add_theme_font_override("font", f)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p.add_child(l)
	return p

static func tag(text: String, color: Color = AMBER, size: int = FS_TINY) -> PanelContainer:
	var p := PanelContainer.new()
	var bg := Color(color.r, color.g, color.b, 0.14)
	var sb := style_panel(bg, Color(color.r, color.g, color.b, 0.55), 3, 1, 2)
	sb.content_margin_left = 6
	sb.content_margin_right = 6
	sb.content_margin_top = 1
	sb.content_margin_bottom = 2
	p.add_theme_stylebox_override("panel", sb)
	var l := label(text, size, color)
	var f := font_semibold()
	if f != null:
		l.add_theme_font_override("font", f)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p.add_child(l)
	return p

static func dot(color: Color, size: float = 10.0) -> ColorRect:
	var d := ColorRect.new()
	d.color = color
	d.custom_minimum_size = Vector2(size, size)
	d.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	d.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return d

static func divider(color: Color = LINE) -> ColorRect:
	var d := ColorRect.new()
	d.color = color
	d.custom_minimum_size = Vector2(0, 1)
	d.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return d

static func vline(h: float = 18.0, color: Color = LINE) -> ColorRect:
	var r := ColorRect.new()
	r.color = color
	r.custom_minimum_size = Vector2(1, h)
	r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r

static func spacer(h: float = 8.0) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c

# --- Tipografia ---
## Aplica espaçamento entre glifos (tracking) ao label, preservando a fonte atual.
static func tracked(l: Label, spacing: int = 2) -> Label:
	var base := l.get_theme_font("font")
	if base == null:
		return l
	var fv := FontVariation.new()
	fv.base_font = base
	fv.spacing_glyph = spacing
	l.add_theme_font_override("font", fv)
	return l

## Rótulo de seção/eyebrow: caixa alta, semibold, pequeno e espaçado.
static func kicker(text: String, color: Color = MUTED, spacing: int = 2) -> Label:
	var l := label(text.to_upper(), FS_TINY, color)
	var f := font_semibold()
	if f != null:
		l.add_theme_font_override("font", f)
	tracked(l, spacing)
	return l

## Chip de valor (ex.: leitura de slider) com largura mínima estável.
static func value_chip(text: String, min_width: float = 52.0) -> Label:
	var l := label(text, FS_SMALL, AMBER_GLOW)
	var f := font_semibold()
	if f != null:
		l.add_theme_font_override("font", f)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	l.custom_minimum_size = Vector2(min_width, 0)
	return l
