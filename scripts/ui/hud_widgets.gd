extends RefCounted
## Widgets vetoriais e helpers visuais do HUD — identidade "Perímetro Noturno".
## Consome exclusivamente os tokens de design.gd para manter a coerência.

const D = preload("res://scripts/ui/design.gd")

# ---------------------------------------------------------------------------
# Estilos
# ---------------------------------------------------------------------------

static func _margins(sb: StyleBoxFlat, l: int, t: int, r: int, b: int) -> StyleBoxFlat:
	sb.content_margin_left = l
	sb.content_margin_top = t
	sb.content_margin_right = r
	sb.content_margin_bottom = b
	return sb

static func card_style(bg: Color = D.PANEL, border: Color = D.LINE, radius: int = 6, pad: int = 10, glow: Color = Color(0, 0, 0, 0.35), glow_size: int = 10) -> StyleBoxFlat:
	var sb := D.style_panel(Color(bg.r, bg.g, bg.b, bg.a), border, radius, 1, pad)
	if glow_size > 0:
		sb.shadow_color = glow
		sb.shadow_size = glow_size
		sb.shadow_offset = Vector2(0, 3)
	return sb

static func soft_style(pad: int = 12) -> StyleBoxFlat:
	return D.style_panel(D.PANEL_LO, D.LINE, 6, 1, pad)

static func dim_layer(alpha: float = 0.74) -> ColorRect:
	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(D.INK_DEEP.r, D.INK_DEEP.g, D.INK_DEEP.b, alpha)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	return dim

static func section(text: String, color: Color = D.MUTED) -> Label:
	var l := D.heading(text, D.FS_TINY, color)
	return l

# ---------------------------------------------------------------------------
# Chips e banners
# ---------------------------------------------------------------------------

static func chip_style(color: Color) -> StyleBoxFlat:
	var sb := D.style_panel(Color(color.r, color.g, color.b, 0.10), Color(color.r, color.g, color.b, 0.45), 3, 1, 2)
	return _margins(sb, 7, 2, 7, 3)

## Selo neutro: texto claro sobre linha fina, sem cor de destaque.
static func neutral_badge_style() -> StyleBoxFlat:
	var sb := D.style_panel(Color(D.INK_DEEP.r, D.INK_DEEP.g, D.INK_DEEP.b, 0.45), Color(D.LINE_HI.r, D.LINE_HI.g, D.LINE_HI.b, 0.85), 3, 1, 2)
	return _margins(sb, 7, 2, 7, 3)

## Ícone de estado: caixinha neutra minúscula (sem texto, sem cor forte).
static func icon_badge(kind: String, color: Color = D.MUTED, px: float = 12.0) -> PanelContainer:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var sb := D.style_panel(Color(D.INK_DEEP.r, D.INK_DEEP.g, D.INK_DEEP.b, 0.55), Color(D.LINE.r, D.LINE.g, D.LINE.b, 0.85), 3, 1, 2)
	sb = _margins(sb, 5, 4, 5, 4)
	p.add_theme_stylebox_override("panel", sb)
	p.add_child(Icon.new(kind, color, px))
	return p

static func chip(text: String, color: Color = D.AMBER, font_size: int = D.FS_TINY) -> PanelContainer:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", chip_style(color))
	var l := D.heading(text, font_size, color)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p.add_child(l)
	return p

static func banner_style(color: Color, pad_x: int = 16, pad_y: int = 9) -> StyleBoxFlat:
	var sb := D.style_panel(Color(D.INK_DEEP.r, D.INK_DEEP.g, D.INK_DEEP.b, 0.90), Color(color.r, color.g, color.b, 0.45), 5, 1, 0)
	sb.border_width_left = 3
	sb.border_color = color
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.35)
	sb.shadow_size = 8
	sb.shadow_offset = Vector2(0, 2)
	return _margins(sb, pad_x, pad_y, pad_x, pad_y)

static func toast_style(color: Color = D.LINE_HI) -> StyleBoxFlat:
	var sb := D.style_panel(Color(D.INK_DEEP.r, D.INK_DEEP.g, D.INK_DEEP.b, 0.90), Color(D.LINE.r, D.LINE.g, D.LINE.b, 0.9), 4, 1, 0)
	sb.border_width_left = 2
	sb.border_color = Color(color.r, color.g, color.b, 0.75)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.25)
	sb.shadow_size = 5
	sb.shadow_offset = Vector2(0, 2)
	return _margins(sb, 12, 6, 14, 6)

static func feed_style(color: Color) -> StyleBoxFlat:
	var sb := D.style_panel(Color(D.INK_DEEP.r, D.INK_DEEP.g, D.INK_DEEP.b, 0.62), Color(0, 0, 0, 0), 3, 0, 0)
	sb.border_width_left = 2
	sb.border_color = Color(color.r, color.g, color.b, 0.55)
	return _margins(sb, 9, 3, 10, 3)

static func prompt_style(color: Color, glow: bool = true) -> StyleBoxFlat:
	var sb := D.style_panel(Color(D.PANEL.r, D.PANEL.g, D.PANEL.b, 0.95), Color(color.r, color.g, color.b, 0.80), 5, 1, 0)
	sb.border_width_left = 1
	if glow:
		sb.shadow_color = Color(color.r, color.g, color.b, 0.22)
		sb.shadow_size = 8
	return _margins(sb, 10, 5, 14, 5)

# ---------------------------------------------------------------------------
# Botões
# ---------------------------------------------------------------------------

static func _btn_sb(bg: Color, border: Color, border_w: int = 1, glow: Color = Color(0, 0, 0, 0), glow_size: int = 0) -> StyleBoxFlat:
	var sb := D.style_panel(bg, border, 5, border_w, 10)
	if glow_size > 0:
		sb.shadow_color = glow
		sb.shadow_size = glow_size
	return _margins(sb, 18, 9, 18, 9)

static func _hover_to(b: Button, on: bool) -> void:
	if not is_instance_valid(b):
		return
	var tw := b.create_tween()
	tw.tween_property(b, "modulate", Color(1.07, 1.06, 1.03) if on else Color.WHITE, D.T_FAST).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

static func _wire_button(b: Button) -> void:
	b.mouse_entered.connect(func(): _hover_to(b, true))
	b.mouse_exited.connect(func(): _hover_to(b, false))
	b.focus_entered.connect(func(): _hover_to(b, true))
	b.focus_exited.connect(func(): _hover_to(b, false))

static func style_button(b: Button, variant: String = "secondary") -> void:
	var normal_bg: Color
	var normal_border: Color
	var normal_font: Color
	var hover_font: Color
	var focus_border: Color
	var disabled_border := D.LINE
	match variant:
		"primary":
			normal_bg = D.AMBER
			normal_border = D.AMBER_GLOW
			normal_font = D.INK_DEEP
			hover_font = D.INK_DEEP
			focus_border = D.AMBER_GLOW
			b.add_theme_stylebox_override("normal", _btn_sb(normal_bg, normal_border, 1, Color(D.AMBER, 0.30), 8))
			b.add_theme_stylebox_override("hover", _btn_sb(D.AMBER_GLOW, Color("#f6d8a6"), 1, Color(D.AMBER, 0.42), 10))
			b.add_theme_stylebox_override("pressed", _btn_sb(D.AMBER_DIM, D.AMBER, 1))
			b.add_theme_stylebox_override("focus", _btn_sb(Color(0, 0, 0, 0), D.AMBER_GLOW, 2, Color(D.AMBER, 0.35), 8))
			b.add_theme_stylebox_override("disabled", _btn_sb(D.PANEL_LO, D.LINE, 1))
			b.add_theme_color_override("font_disabled_color", D.FAINT)
		"danger":
			normal_bg = D.PANEL_HI
			normal_border = Color(D.DANGER, 0.45)
			normal_font = D.DANGER
			hover_font = Color(0.86, 0.55, 0.52)
			focus_border = D.DANGER
			b.add_theme_stylebox_override("normal", _btn_sb(normal_bg, normal_border))
			b.add_theme_stylebox_override("hover", _btn_sb(Color(0.20, 0.10, 0.13, 0.96), D.DANGER, 1, Color(D.DANGER, 0.28), 8))
			b.add_theme_stylebox_override("pressed", _btn_sb(Color(D.DANGER, 0.28), D.DANGER))
			b.add_theme_stylebox_override("focus", _btn_sb(Color(0, 0, 0, 0), D.DANGER, 2, Color(D.DANGER, 0.30), 8))
			b.add_theme_stylebox_override("disabled", _btn_sb(D.PANEL_LO, D.LINE, 1))
			b.add_theme_color_override("font_disabled_color", D.FAINT)
		_:
			normal_bg = D.PANEL_HI
			normal_border = D.LINE_HI
			normal_font = D.TEXT
			hover_font = D.AMBER_GLOW
			focus_border = D.AMBER_GLOW
			b.add_theme_stylebox_override("normal", _btn_sb(normal_bg, normal_border))
			b.add_theme_stylebox_override("hover", _btn_sb(D.PANEL_HI.lightened(0.06), D.AMBER, 1, Color(D.AMBER, 0.25), 8))
			b.add_theme_stylebox_override("pressed", _btn_sb(Color(D.AMBER, 0.20), D.AMBER))
			b.add_theme_stylebox_override("focus", _btn_sb(Color(0, 0, 0, 0), D.AMBER_GLOW, 2, Color(D.AMBER, 0.30), 8))
			b.add_theme_stylebox_override("disabled", _btn_sb(D.PANEL_LO, D.LINE, 1))
			b.add_theme_color_override("font_disabled_color", D.FAINT)
	b.add_theme_color_override("font_color", normal_font)
	b.add_theme_color_override("font_hover_color", hover_font)
	b.add_theme_color_override("font_pressed_color", hover_font)
	b.add_theme_color_override("font_focus_color", normal_font)
	b.add_theme_color_override("font_hover_pressed_color", hover_font)
	_wire_button(b)

static func button(text: String, variant: String = "secondary", min_w: float = 0.0, min_h: float = 46.0, font_size: int = D.FS_BODY) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(min_w, min_h)
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_size_override("font_size", font_size)
	var f := D.font_semibold()
	if f != null:
		b.add_theme_font_override("font", f)
	style_button(b, variant)
	return b

static func toggle_button(text: String, min_h: float = 40.0) -> Button:
	var b := button(text, "secondary", 0.0, min_h, D.FS_SMALL)
	b.toggle_mode = true
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_stylebox_override("pressed", _btn_sb(Color(D.AMBER, 0.18), D.AMBER, 1, Color(D.AMBER, 0.20), 6))
	b.add_theme_stylebox_override("hover_pressed", _btn_sb(Color(D.AMBER, 0.24), D.AMBER_GLOW, 1, Color(D.AMBER, 0.30), 8))
	b.add_theme_color_override("font_pressed_color", D.AMBER_GLOW)
	b.add_theme_color_override("font_hover_pressed_color", D.AMBER_GLOW)
	return b

# ---------------------------------------------------------------------------
# Textura de grabber para HSlider
# ---------------------------------------------------------------------------

static func circle_texture(diameter: int, fill: Color, ring: Color) -> ImageTexture:
	var img := Image.create(diameter, diameter, false, Image.FORMAT_RGBA8)
	var c := (float(diameter) - 1.0) * 0.5
	var r_out := float(diameter) * 0.5 - 0.5
	var r_in := r_out - 1.6
	for y in diameter:
		for x in diameter:
			var dist := Vector2(float(x) - c, float(y) - c).length()
			var col := Color(0, 0, 0, 0)
			if dist <= r_out:
				var edge := clampf(r_out - dist, 0.0, 1.0)
				if dist <= r_in:
					col = Color(fill.r, fill.g, fill.b, edge)
				else:
					var m := clampf(r_in - dist + 1.0, 0.0, 1.0)
					col = ring.lerp(fill, m)
					col.a = edge
			img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)

static func style_slider(sl: HSlider) -> void:
	var track := D.style_panel(Color(D.INK_DEEP.r, D.INK_DEEP.g, D.INK_DEEP.b, 0.85), D.LINE, 3, 1, 0)
	_margins(track, 0, 4, 0, 4)
	var fill := D.style_panel(D.AMBER, D.AMBER, 3, 0, 0)
	_margins(fill, 0, 4, 0, 4)
	var fill_hi := D.style_panel(D.AMBER_GLOW, D.AMBER_GLOW, 3, 0, 0)
	_margins(fill_hi, 0, 4, 0, 4)
	sl.add_theme_stylebox_override("slider", track)
	sl.add_theme_stylebox_override("grabber_area", fill)
	sl.add_theme_stylebox_override("grabber_area_highlight", fill_hi)
	var tex := circle_texture(18, D.AMBER_GLOW, D.INK_DEEP)
	sl.add_theme_icon_override("grabber", tex)
	sl.add_theme_icon_override("grabber_highlight", tex)

# ---------------------------------------------------------------------------
# Ícones vetoriais
# ---------------------------------------------------------------------------

class Icon extends Control:
	var kind := "info"
	var color := Color.WHITE
	var angle := 0.0

	func _init(k: String = "info", c: Color = Color.WHITE, px: float = 16.0) -> void:
		kind = k
		color = c
		custom_minimum_size = Vector2(px, px)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		if kind == "spinner":
			set_process(true)

	func set_kind(k: String, c: Color) -> void:
		kind = k
		color = c
		set_process(k == "spinner")
		queue_redraw()

	func _process(delta: float) -> void:
		if kind == "spinner":
			angle = fmod(angle + delta * 4.6, TAU)
			queue_redraw()

	func _draw() -> void:
		var s: float = minf(size.x, size.y)
		if s <= 0.0:
			return
		var ctr: Vector2 = size * 0.5
		var w: float = maxf(1.6, s * 0.11)
		match kind:
			"alert":
				var tri := PackedVector2Array([
					ctr + Vector2(0.0, -s * 0.44),
					ctr + Vector2(s * 0.46, s * 0.38),
					ctr + Vector2(-s * 0.46, s * 0.38),
				])
				draw_colored_polygon(tri, color)
				draw_line(ctr + Vector2(0.0, -s * 0.18), ctr + Vector2(0.0, s * 0.10), D.INK_DEEP, w, true)
				draw_circle(ctr + Vector2(0.0, s * 0.25), w * 0.62, D.INK_DEEP)
			"check":
				var pts := PackedVector2Array([
					ctr + Vector2(-s * 0.34, s * 0.02),
					ctr + Vector2(-s * 0.09, s * 0.27),
					ctr + Vector2(s * 0.36, -s * 0.26),
				])
				draw_polyline(pts, color, w, true)
			"lock":
				draw_rect(Rect2(ctr + Vector2(-s * 0.31, -s * 0.03), Vector2(s * 0.62, s * 0.46)), color)
				draw_arc(ctr + Vector2(0.0, -s * 0.03), s * 0.21, PI, TAU, 16, color, w, true)
				draw_circle(ctr + Vector2(0.0, s * 0.18), w * 0.72, D.INK_DEEP)
			"bolt":
				var b := PackedVector2Array([
					ctr + Vector2(s * 0.12, -s * 0.46),
					ctr + Vector2(-s * 0.32, s * 0.05),
					ctr + Vector2(-s * 0.03, s * 0.05),
					ctr + Vector2(-s * 0.12, s * 0.46),
					ctr + Vector2(s * 0.32, -s * 0.07),
					ctr + Vector2(s * 0.03, -s * 0.07),
				])
				draw_colored_polygon(b, color)
			"arrow":
				var a := PackedVector2Array([
					ctr + Vector2(0.0, -s * 0.46),
					ctr + Vector2(s * 0.42, s * 0.10),
					ctr + Vector2(s * 0.14, s * 0.10),
					ctr + Vector2(s * 0.14, s * 0.42),
					ctr + Vector2(-s * 0.14, s * 0.42),
					ctr + Vector2(-s * 0.14, s * 0.10),
					ctr + Vector2(-s * 0.42, s * 0.10),
				])
				draw_colored_polygon(a, color)
			"crouch":
				draw_line(ctr + Vector2(0.0, -s * 0.36), ctr + Vector2(0.0, s * 0.10), color, w, true)
				draw_polyline(PackedVector2Array([
					ctr + Vector2(-s * 0.26, -s * 0.12), ctr + Vector2(0.0, s * 0.14), ctr + Vector2(s * 0.26, -s * 0.12),
				]), color, w, true)
				draw_line(ctr + Vector2(-s * 0.36, s * 0.38), ctr + Vector2(s * 0.36, s * 0.38), color, w, true)
			"hide":
				draw_arc(ctr + Vector2(0.0, s * 0.26), s * 0.52, -PI * 0.72, -PI * 0.28, 12, color, w, true)
				draw_arc(ctr - Vector2(0.0, s * 0.26), s * 0.52, PI * 0.28, PI * 0.72, 12, color, w, true)
				draw_line(ctr + Vector2(-s * 0.34, s * 0.36), ctr + Vector2(s * 0.34, -s * 0.36), color, w, true)
			"wind":
				draw_line(ctr + Vector2(-s * 0.36, -s * 0.20), ctr + Vector2(s * 0.18, -s * 0.20), color, w, true)
				draw_line(ctr + Vector2(-s * 0.36, 0.0), ctr + Vector2(s * 0.36, 0.0), color, w, true)
				draw_line(ctr + Vector2(-s * 0.18, s * 0.20), ctr + Vector2(s * 0.36, s * 0.20), color, w, true)
			"spinner":
				draw_arc(ctr, s * 0.36, 0.0, TAU, 28, Color(color.r, color.g, color.b, 0.20), w, true)
				draw_arc(ctr, s * 0.36, angle, angle + PI * 1.35, 22, color, w, true)
				var tip: Vector2 = ctr + Vector2(cos(angle + PI * 1.35), sin(angle + PI * 1.35)) * s * 0.36
				draw_circle(tip, w * 0.70, color)
			_:
				draw_arc(ctr, s * 0.40, 0.0, TAU, 26, color, w, true)
				draw_circle(ctr + Vector2(0.0, -s * 0.18), w * 0.62, color)
				draw_line(ctr + Vector2(0.0, -s * 0.02), ctr + Vector2(0.0, s * 0.23), color, w, true)

# ---------------------------------------------------------------------------
# Ícone vetorial de item (nítido em qualquer tamanho: hotbar e rotas)
# ---------------------------------------------------------------------------

class ItemIcon extends Control:
	var item_type := ""

	func _init(t: String = "", p: float = 18.0) -> void:
		item_type = t
		custom_minimum_size = Vector2(p, p)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		size_flags_horizontal = Control.SIZE_SHRINK_CENTER

	func set_item(t: String) -> void:
		if t == item_type:
			return
		item_type = t
		queue_redraw()

	func _draw() -> void:
		if item_type == "":
			return
		var s: float = minf(size.x, size.y)
		if s <= 0.0:
			return
		var ctr := size * 0.5
		var col: Color = D.TEXT
		var acc: Color = D.AMBER_GLOW
		var w: float = maxf(1.8, s * 0.11)
		match item_type:
			"key":
				draw_arc(ctr + Vector2(-s * 0.20, -s * 0.20), s * 0.16, 0.0, TAU, 18, col, w, true)
				draw_line(ctr + Vector2(-s * 0.08, -s * 0.08), ctr + Vector2(s * 0.32, s * 0.32), col, w, true)
				draw_line(ctr + Vector2(s * 0.14, s * 0.14), ctr + Vector2(s * 0.32, -s * 0.04), acc, w, true)
				draw_line(ctr + Vector2(s * 0.24, s * 0.24), ctr + Vector2(s * 0.38, s * 0.10), acc, w, true)
			"crowbar":
				draw_line(ctr + Vector2(-s * 0.30, s * 0.34), ctr + Vector2(s * 0.20, -s * 0.22), col, w * 1.15, true)
				draw_polyline(PackedVector2Array([
					ctr + Vector2(s * 0.20, -s * 0.22), ctr + Vector2(s * 0.38, -s * 0.30), ctr + Vector2(s * 0.34, -s * 0.04),
				]), acc, w, true)
				draw_line(ctr + Vector2(-s * 0.38, s * 0.18), ctr + Vector2(-s * 0.20, s * 0.38), acc, w, true)
			"cutter":
				draw_line(ctr + Vector2(-s * 0.34, -s * 0.34), ctr + Vector2(s * 0.12, s * 0.10), col, w, true)
				draw_line(ctr + Vector2(s * 0.34, -s * 0.34), ctr + Vector2(-s * 0.12, s * 0.10), col, w, true)
				draw_line(ctr + Vector2(-s * 0.12, s * 0.10), ctr + Vector2(-s * 0.32, s * 0.34), acc, w, true)
				draw_line(ctr + Vector2(s * 0.12, s * 0.10), ctr + Vector2(s * 0.32, s * 0.34), acc, w, true)
				draw_circle(ctr + Vector2(0.0, s * 0.08), w * 0.85, col)
			"bottle":
				draw_rect(Rect2(ctr + Vector2(-s * 0.11, -s * 0.38), Vector2(s * 0.22, s * 0.18)), col)
				draw_colored_polygon(PackedVector2Array([
					ctr + Vector2(-s * 0.13, -s * 0.20), ctr + Vector2(s * 0.13, -s * 0.20),
					ctr + Vector2(s * 0.25, s * 0.04), ctr + Vector2(s * 0.25, s * 0.38),
					ctr + Vector2(-s * 0.25, s * 0.38), ctr + Vector2(-s * 0.25, s * 0.04),
				]), col)
				draw_line(ctr + Vector2(-s * 0.25, s * 0.16), ctr + Vector2(s * 0.25, s * 0.16), acc, w * 0.8, true)
			"card":
				draw_rect(Rect2(ctr + Vector2(-s * 0.34, -s * 0.22), Vector2(s * 0.68, s * 0.44)), col, false, w)
				draw_rect(Rect2(ctr + Vector2(-s * 0.34, -s * 0.10), Vector2(s * 0.68, s * 0.10)), acc)
				draw_rect(Rect2(ctr + Vector2(-s * 0.26, s * 0.06), Vector2(s * 0.28, s * 0.06)), col)
			"shovel":
				draw_line(ctr + Vector2(s * 0.30, -s * 0.36), ctr + Vector2(-s * 0.06, s * 0.10), col, w * 1.15, true)
				draw_line(ctr + Vector2(s * 0.22, -s * 0.40), ctr + Vector2(s * 0.38, -s * 0.30), acc, w, true)
				draw_colored_polygon(PackedVector2Array([
					ctr + Vector2(-s * 0.22, s * 0.04), ctr + Vector2(s * 0.04, s * 0.14),
					ctr + Vector2(-s * 0.10, s * 0.40), ctr + Vector2(-s * 0.34, s * 0.30),
				]), col)
			_:
				draw_arc(ctr, s * 0.34, 0.0, TAU, 20, col, w, true)
				draw_circle(ctr, w * 0.7, col)

# ---------------------------------------------------------------------------
# Mira (brackets)
# ---------------------------------------------------------------------------

class Reticle extends Control:
	var active := false
	var _mix := 0.0
	var _open := 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(64, 64)
		size = Vector2(64, 64)

	func _process(delta: float) -> void:
		var k: float = 1.0 - exp(-delta / 0.075)
		_mix = lerpf(_mix, 1.0 if active else 0.0, k)
		_open = lerpf(_open, 1.0 if active else 0.0, k)
		queue_redraw()

	func _draw() -> void:
		var ctr: Vector2 = size * 0.5
		var gap: float = 5.0 + _open * 5.0
		var arm: float = 5.5
		var col: Color = D.TEXT.lerp(D.AMBER_GLOW, _mix)
		col.a = 0.92
		var shadow := Color(D.INK_DEEP.r, D.INK_DEEP.g, D.INK_DEEP.b, 0.55)
		for sx in [-1.0, 1.0]:
			for sy in [-1.0, 1.0]:
				var p1: Vector2 = ctr + Vector2(sx * gap, sy * (gap + arm))
				var p2: Vector2 = ctr + Vector2(sx * gap, sy * gap)
				var p3: Vector2 = ctr + Vector2(sx * (gap + arm), sy * gap)
				var pts := PackedVector2Array([p1, p2, p3])
				draw_polyline(pts, shadow, 4.4, true)
				draw_polyline(pts, col, 1.8, true)
		draw_circle(ctr, 2.7, shadow)
		draw_circle(ctr, 1.5 + _mix * 0.5, col)

# ---------------------------------------------------------------------------
# Barra segmentada com animação
# ---------------------------------------------------------------------------

class SegmentBar extends Control:
	var segments := 14
	var value := 1.0
	var shown := 1.0
	var color := D.AMBER
	var pulse := 0.0
	var _sb_bg: StyleBoxFlat
	var _sb_dim: StyleBoxFlat
	var _sb_seg: StyleBoxFlat

	func _init(segs: int = 14, height: float = 10.0) -> void:
		segments = maxi(1, segs)
		custom_minimum_size = Vector2(0.0, height)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_sb_bg = D.style_panel(Color(D.INK_DEEP.r, D.INK_DEEP.g, D.INK_DEEP.b, 0.78), Color(D.LINE.r, D.LINE.g, D.LINE.b, 0.65), 3, 1, 0)
		_sb_dim = D.style_panel(Color(D.LINE.r, D.LINE.g, D.LINE.b, 0.42), Color(0, 0, 0, 0), 2, 0, 0)
		_sb_seg = D.style_panel(color, color, 2, 0, 0)

	func set_value(v: float, c: Color, pulse_amt: float = 0.0) -> void:
		value = clampf(v, 0.0, 1.0)
		pulse = pulse_amt
		if not c.is_equal_approx(color):
			color = c
			_sb_seg.bg_color = c

	func snap_to(v: float) -> void:
		value = clampf(v, 0.0, 1.0)
		shown = value
		queue_redraw()

	func _process(delta: float) -> void:
		var k: float = 1.0 - exp(-delta * 13.0)
		shown = lerpf(shown, value, k)
		if absf(shown - value) < 0.0006:
			shown = value
		queue_redraw()

	func _draw() -> void:
		var full := Rect2(Vector2.ZERO, size)
		draw_style_box(_sb_bg, full)
		var inset := 3.0
		var inner := full.grow(-inset)
		if inner.size.x <= 0.0 or inner.size.y <= 0.0:
			return
		var gap := 2.0
		var seg_w: float = (inner.size.x - gap * float(segments - 1)) / float(segments)
		for i in segments:
			var x: float = inner.position.x + float(i) * (seg_w + gap)
			var rr := Rect2(x, inner.position.y, seg_w, inner.size.y)
			draw_style_box(_sb_dim, rr)
			var f: float = clampf(shown * float(segments) - float(i), 0.0, 1.0)
			if f > 0.01:
				var col := color
				col.a = clampf(col.a * (0.88 + pulse * 0.12), 0.0, 1.0)
				_sb_seg.bg_color = col
				draw_style_box(_sb_seg, Rect2(x, inner.position.y, maxf(seg_w * f, 2.0), inner.size.y))

# ---------------------------------------------------------------------------
# Anel de extração (ao redor da mira)
# ---------------------------------------------------------------------------

class ExtractRing extends Control:
	var value := 0.0
	var shown := 0.0
	var color := D.AMBER

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(92, 92)
		size = Vector2(92, 92)

	func set_value(v: float, c: Color) -> void:
		value = clampf(v, 0.0, 1.0)
		color = c
		if shown <= 0.001 and value > 0.0:
			shown = value * 0.5

	func _process(delta: float) -> void:
		shown = lerpf(shown, value, 1.0 - exp(-delta * 12.0))
		if absf(shown - value) < 0.001:
			shown = value
		queue_redraw()

	func _draw() -> void:
		var ctr: Vector2 = size * 0.5
		var r := 34.0
		# fundo escuro para leitura sobre o cenário
		draw_arc(ctr, r, 0.0, TAU, 64, Color(D.INK_DEEP.r, D.INK_DEEP.g, D.INK_DEEP.b, 0.72), 8.0, true)
		draw_arc(ctr, r, 0.0, TAU, 64, Color(D.LINE.r, D.LINE.g, D.LINE.b, 0.9), 2.0, true)
		# trilho pontilhado (12 marcas)
		for i in 12:
			var a := TAU * float(i) / 12.0 - PI * 0.5
			var p1: Vector2 = ctr + Vector2(cos(a), sin(a)) * (r + 7.0)
			var p2: Vector2 = ctr + Vector2(cos(a), sin(a)) * (r + 10.5)
			draw_line(p1, p2, Color(D.MUTED.r, D.MUTED.g, D.MUTED.b, 0.55), 1.6, true)
		# arco de progresso (horário, a partir do topo)
		if shown > 0.002:
			var start := -PI * 0.5
			var end := start + TAU * shown
			draw_arc(ctr, r, start, end, 64, Color(color.r, color.g, color.b, 0.24), 7.0, true)
			draw_arc(ctr, r, start, end, 64, color, 3.6, true)
			var tip: Vector2 = ctr + Vector2(cos(end), sin(end)) * r
			draw_circle(tip, 4.0, D.INK_DEEP)
			draw_circle(tip, 2.6, D.AMBER_GLOW)

