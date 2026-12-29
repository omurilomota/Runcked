shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Piso da escola em coordenadas de mundo: placas de vinil em xadrez (ou
// concreto/quadra de quadra com `checker = 0`), juntas finas, riscos e
// sujeira acumulada nas bordas de cada ambiente.

#include "res://scripts/world/shaders/common.gdshaderinc"

uniform vec3 color_a : source_color = vec3(0.34, 0.38, 0.34);
uniform vec3 color_b : source_color = vec3(0.56, 0.54, 0.47);
uniform float tile = 0.45;
uniform float checker : hint_range(0.0, 1.0) = 1.0;
uniform float joint : hint_range(0.0, 1.0) = 0.55;
uniform float wear : hint_range(0.0, 1.0) = 0.4;
uniform float speckle : hint_range(0.0, 1.0) = 0.12;
uniform float gloss = 0.45;
uniform vec2 rect_center = vec2(0.0, 0.0);
uniform vec2 rect_half = vec2(10.0, 10.0);
uniform float emission_boost = 0.0;

varying vec3 wpos;
varying vec3 wnrm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec2 uv = wpos.xz;
	vec2 g = uv / tile;
	vec2 f = fract(g);
	vec2 id = floor(g);
	float chk = mod(id.x + id.y, 2.0);
	vec3 col = mix(color_a, color_b, chk * checker);
	float cloud = fuga_fbm(uv * 0.35 + 4.0);
	col *= 0.86 + 0.26 * cloud;
	col *= 0.94 + 0.12 * fuga_noise(uv * 17.0);
	// Pintas do vinil / agregado do concreto.
	float sp = smoothstep(0.72, 0.92, fuga_noise(uv * 31.0 + 2.0));
	col = mix(col, col * 1.16 + 0.015, sp * speckle);
	// Juntas das placas.
	float jx = smoothstep(0.0, 0.03, min(f.x, 1.0 - f.x));
	float jy = smoothstep(0.0, 0.03, min(f.y, 1.0 - f.y));
	float seam = mix(1.0, jx * jy, joint);
	col *= 0.62 + 0.38 * seam;
	// Riscos de arrasto e marcas de sapato.
	float scuff = smoothstep(0.58, 0.82, fuga_fbm(vec2(uv.x * 0.6 + uv.y * 2.2, uv.y * 0.8) + 21.0));
	col = mix(col, col * 0.78, scuff * wear * 0.6);
	float bright = smoothstep(0.68, 0.9, fuga_fbm(vec2(uv.x * 2.1, uv.y * 0.5) + 9.0));
	col = mix(col, col * 1.10, bright * wear * 0.35);
	// Encosto sujo nas bordas do ambiente.
	vec2 d = rect_half - abs(uv - rect_center);
	float e = min(d.x, d.y) + (fuga_noise(uv * 2.3) - 0.5) * 0.5;
	float edge = 1.0 - smoothstep(0.0, 1.4, e);
	col *= mix(1.0, 0.66, edge * (0.5 + 0.4 * wear));

	ALBEDO = col;
	ROUGHNESS = mix(gloss, 0.86, edge * 0.6 + (1.0 - cloud) * 0.35);
	METALLIC = 0.0;
	AO = mix(0.72, 1.0, seam);
	AO_LIGHT_AFFECT = 0.3;
	EMISSION = col * emission_boost;
}
