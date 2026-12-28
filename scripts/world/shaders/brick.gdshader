shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

#include "res://scripts/world/shaders/common.gdshaderinc"

uniform vec3 brick_color : source_color = vec3(0.36, 0.31, 0.32);
uniform vec3 mortar_color : source_color = vec3(0.11, 0.11, 0.135);
uniform vec2 brick_size = vec2(0.62, 0.21);
uniform float wear : hint_range(0.0, 1.0) = 0.55;
uniform float emission_boost = 0.0;

varying vec3 wpos;
varying vec3 wnrm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec2 uv = fuga_face_uv(wpos, wnrm);
	vec2 p = uv / brick_size;
	float row = floor(p.y);
	p.x += 0.5 * mod(row, 2.0);
	vec2 cell = floor(p);
	vec2 f = fract(p);

	float mx = smoothstep(0.0, 0.05, f.x) * smoothstep(1.0, 0.95, f.x);
	float my = smoothstep(0.0, 0.11, f.y) * smoothstep(1.0, 0.89, f.y);
	float brick = mx * my;

	float rnd = fuga_hash21(cell + vec2(3.7, 1.9));
	float rnd2 = fuga_hash21(cell + 17.1);
	vec3 bc = brick_color * (0.66 + 0.58 * rnd);
	bc = mix(bc, bc * vec3(1.18, 0.9, 0.82), step(0.78, rnd2) * 0.5);
	bc *= 0.84 + 0.30 * fuga_noise(uv * 36.0);

	vec3 col = mix(mortar_color, bc, brick);

	// Sujeira e manchas gerais.
	float grime = fuga_fbm(uv * 1.25 + 2.0);
	col *= 0.76 + 0.44 * grime;

	// Escorridos verticais de chuva.
	float streak = fuga_fbm3(vec2(uv.x * 4.5, uv.y * 0.32) + 9.0);
	col *= 0.8 + 0.36 * streak;

	// Umidade/musgo na base da parede.
	float base_damp = 1.0 - smoothstep(0.0, 1.0, wpos.y);
	col = mix(col, col * vec3(0.55, 0.62, 0.6), base_damp * 0.45 * wear);
	float moss = smoothstep(0.62, 0.8, fuga_fbm(uv * 0.9 + 40.0)) * (1.0 - smoothstep(0.15, 1.5, wpos.y));
	col = mix(col, vec3(0.13, 0.18, 0.11), moss * 0.4 * wear);

	ALBEDO = col;
	ROUGHNESS = 0.92;
	METALLIC = 0.0;
	AO = mix(0.6, 1.0, brick);
	AO_LIGHT_AFFECT = 0.35;
	EMISSION = col * emission_boost;
}
