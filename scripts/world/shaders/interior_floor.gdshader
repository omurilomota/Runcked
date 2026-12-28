shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

#include "res://scripts/world/shaders/common.gdshaderinc"

uniform vec3 base_color : source_color = vec3(0.23, 0.24, 0.26);
uniform vec2 tile_size = vec2(1.15, 1.15);
uniform float wear : hint_range(0.0, 1.0) = 0.6;
uniform float emission_boost = 0.0;

varying vec3 wpos;
varying vec3 wnrm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec2 uv = fuga_face_uv(wpos, wnrm);
	vec2 g = uv / tile_size;
	vec2 f = fract(g);
	float gx = smoothstep(0.0, 0.03, min(f.x, 1.0 - f.x));
	float gy = smoothstep(0.0, 0.03, min(f.y, 1.0 - f.y));
	float grout = gx * gy;
	float id = fuga_hash21(floor(g) + 5.5);

	vec3 col = base_color * (0.82 + 0.3 * id);
	float blotch = fuga_fbm(uv * 0.55 + 7.0);
	col *= 0.72 + 0.5 * blotch;

	// Manchas de óleo / pneu.
	float stain = smoothstep(0.58, 0.74, fuga_fbm(uv * 0.9 + 23.0));
	col = mix(col, col * vec3(0.46, 0.46, 0.52), stain * wear * 0.6);

	float fine = fuga_noise(uv * 30.0);
	col *= 0.9 + 0.2 * fine;
	col = mix(col * 0.4, col, grout);

	ALBEDO = col;
	ROUGHNESS = mix(0.6, 0.92, stain * wear);
	METALLIC = 0.0;
	AO = mix(0.6, 1.0, grout);
	AO_LIGHT_AFFECT = 0.35;
	EMISSION = col * emission_boost;
}
