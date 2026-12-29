shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Piso interno gasto (concreto/linóleo): juntas em escala natural (~1,1–1,5 m),
// manchas de óleo/pneu, riscos e sujeira acumulada nas bordas junto às paredes.

#include "res://scripts/world/shaders/common.gdshaderinc"

uniform vec3 base_color : source_color = vec3(0.25, 0.245, 0.235);
uniform float slab_size = 1.25;
uniform float wear : hint_range(0.0, 1.0) = 0.65;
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
	vec2 uv = fuga_face_uv(wpos, wnrm);
	// Juntas de dilatação do concreto.
	vec2 g = uv / slab_size;
	vec2 f = fract(g);
	float jx = smoothstep(0.0, 0.016, min(f.x, 1.0 - f.x));
	float jy = smoothstep(0.0, 0.016, min(f.y, 1.0 - f.y));
	float seam = jx * jy;
	float id = fuga_hash21(floor(g) + vec2(5.3, 2.1));
	vec3 col = base_color * (0.84 + 0.26 * id);
	float big = fuga_fbm(uv * 0.33 + 3.0);
	col *= 0.78 + 0.42 * big;
	col *= 0.9 + 0.2 * fuga_noise(uv * 23.0);
	// Manchas de óleo/pneu.
	float stain = smoothstep(0.58, 0.76, fuga_fbm(uv * 0.55 + 23.0));
	col = mix(col, col * vec3(0.52, 0.50, 0.48), stain * wear * 0.65);
	// Riscos e marcas de arrasto.
	float scuff = smoothstep(0.66, 0.8, fuga_fbm3(vec2(uv.x * 0.7 + uv.y * 2.6, uv.y * 0.9) + 41.0));
	col = mix(col, col * 1.16, scuff * 0.3);
	// Sujeira acumulada nas bordas (encosto das paredes).
	vec2 d = rect_half - abs(uv - rect_center);
	float e = min(d.x, d.y) + (fuga_noise(uv * 2.7) - 0.5) * 0.35;
	float edge = 1.0 - smoothstep(0.0, 1.7, e);
	col *= mix(1.0, 0.6, edge * 0.8);
	col = mix(col, vec3(0.055, 0.048, 0.04), edge * 0.32 * wear);
	// Rejunte escuro.
	col = mix(col * 0.45, col, seam);

	ALBEDO = col;
	ROUGHNESS = mix(0.62, 0.93, stain * wear + edge * 0.4);
	METALLIC = 0.0;
	AO = mix(0.65, 1.0, seam);
	AO_LIGHT_AFFECT = 0.35;
	EMISSION = col * emission_boost;
}
