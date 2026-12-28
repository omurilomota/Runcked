extends ColorRect
## Fundo animado dos menus — "Perímetro Noturno".
## Um único shader de tela cheia (gradiente, brilho âmbar, névoa, poeira,
## varredura e vinheta): custo baixo e adequado ao build Web.

const D = preload("res://scripts/ui/design.gd")

const SHADER_CODE := """
shader_type canvas_item;

uniform vec3 c_deep : source_color = vec3(0.027, 0.043, 0.071);
uniform vec3 c_ink : source_color = vec3(0.055, 0.075, 0.110);
uniform vec3 c_amber : source_color = vec3(1.0, 0.702, 0.278);
uniform vec3 c_cool : source_color = vec3(0.247, 0.780, 0.949);
uniform float aspect = 1.7777778;
uniform vec2 glow_center = vec2(0.36, 0.40);
uniform float glow_strength = 1.0;
uniform float motion = 1.0;
uniform float scan_strength = 1.0;
uniform float dust_strength = 1.0;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void fragment() {
	vec2 uv = UV;
	float t = TIME * motion;

	// Gradiente base: azul-tinta no topo, breu na base.
	vec3 col = mix(c_ink, c_deep, smoothstep(0.0, 1.0, uv.y));

	// Halo frio no canto superior direito.
	vec2 pc = (uv - vec2(0.88, 0.02)) * vec2(aspect, 1.0);
	col += c_cool * 0.06 * exp(-dot(pc, pc) * 2.0);

	// Clarão âmbar do perímetro (respira devagar).
	vec2 pg = (uv - glow_center) * vec2(aspect, 1.0) * vec2(1.0, 1.3);
	float d = length(pg);
	float ang = atan(pg.y, pg.x);
	float breathe = 0.78 + 0.22 * sin(t * 0.24 + ang * 2.0);
	col += c_amber * (0.13 * glow_strength * breathe) * exp(-d * 2.3);

	// Névoa em duas camadas, derivando lentamente.
	float fog_a = noise2(vec2(uv.x * 2.1 + t * 0.022, uv.y * 1.5 - t * 0.010));
	float fog_b = noise2(vec2(uv.x * 4.3 - t * 0.035, uv.y * 2.7 + t * 0.016));
	float fog = smoothstep(0.48, 1.0, fog_a * 0.7 + fog_b * 0.4);
	col += mix(c_ink, c_cool, 0.32) * fog * 0.08;

	// Poeira suspensa: pontos âmbar que cintilam ao subir.
	if (dust_strength > 0.0) {
		vec2 gp = vec2(uv.x * aspect, uv.y) * 9.0;
		gp.y += t * 0.28;
		gp.x += sin(t * 0.22 + gp.y * 0.55) * 0.16;
		vec2 gid = floor(gp);
		vec2 gf = fract(gp) - 0.5;
		float rnd = hash21(gid);
		vec2 off = (vec2(hash21(gid + 7.1), hash21(gid + 3.7)) - 0.5) * 0.62;
		float speck = smoothstep(0.055, 0.0, length(gf - off)) * step(0.84, rnd);
		float twinkle = 0.55 + 0.45 * sin(t * 1.15 + rnd * 41.0);
		col += c_amber * speck * twinkle * 0.5 * dust_strength;
	}

	// Scanlines discretas e uma varredura lenta de cima para baixo.
	float scan = 0.5 + 0.5 * sin(FRAGCOORD.y * 3.14159265);
	col *= 1.0 - 0.05 * scan_strength * scan;
	float sweep_y = fract(t * 0.05) * 1.25 - 0.125;
	float band = exp(-pow((uv.y - sweep_y) * 8.0, 2.0));
	col += c_cool * band * 0.03 * scan_strength;

	// Vinheta.
	vec2 vg = (uv - 0.5) * vec2(1.10, 1.26);
	col *= mix(0.40, 1.0, smoothstep(0.92, 0.24, length(vg)));

	// Dither leve para evitar banding em gradientes escuros.
	col += (hash21(uv * vec2(1920.0, 1080.0) + fract(t)) - 0.5) * 0.012;

	COLOR = vec4(max(col, vec3(0.0)), 1.0);
}
"""

var _mat: ShaderMaterial
var _glow_center := Vector2(0.36, 0.40)
var _glow_strength := 1.0
var _glow_tween: Tween

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	color = D.INK_DEEP
	var sh := Shader.new()
	sh.code = SHADER_CODE
	_mat = ShaderMaterial.new()
	_mat.shader = sh
	material = _mat
	_mat.set_shader_parameter("c_deep", D.INK_DEEP)
	_mat.set_shader_parameter("c_ink", D.INK.lerp(D.PANEL, 0.35))
	_mat.set_shader_parameter("c_amber", D.AMBER)
	_mat.set_shader_parameter("c_cool", D.INFO)
	_mat.set_shader_parameter("glow_center", _glow_center)
	_mat.set_shader_parameter("glow_strength", _glow_strength)
	_push_aspect()
	resized.connect(_push_aspect)

func _push_aspect() -> void:
	if _mat == null:
		return
	var s := size
	if s.y > 1.0:
		_mat.set_shader_parameter("aspect", s.x / s.y)

## Move o clarão âmbar (coordenadas normalizadas 0..1) com transição suave.
func set_glow(center: Vector2, strength: float = 1.0, duration: float = 0.28) -> void:
	if _mat == null:
		return
	if _glow_tween != null and _glow_tween.is_valid():
		_glow_tween.kill()
	var from_c := _glow_center
	var from_s := _glow_strength
	if duration <= 0.0:
		_push_glow_center(center)
		_push_glow_strength(strength)
		return
	_glow_tween = create_tween().set_parallel(true).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	_glow_tween.tween_method(func(v: Vector2): _push_glow_center(v), from_c, center, duration)
	_glow_tween.tween_method(func(v: float): _push_glow_strength(v), from_s, strength, duration)

func _push_glow_center(v: Vector2) -> void:
	_glow_center = v
	if _mat != null:
		_mat.set_shader_parameter("glow_center", v)

func _push_glow_strength(v: float) -> void:
	_glow_strength = v
	if _mat != null:
		_mat.set_shader_parameter("glow_strength", v)
