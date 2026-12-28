shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

#include "res://scripts/world/shaders/common.gdshaderinc"

uniform vec3 base_color : source_color = vec3(0.26, 0.235, 0.18);
uniform vec3 pebble_color : source_color = vec3(0.46, 0.43, 0.37);
uniform vec3 moss_color : source_color = vec3(0.13, 0.19, 0.11);
uniform float moss_amount : hint_range(0.0, 1.0) = 0.4;
uniform float emission_boost = 0.0;

varying vec3 wpos;
varying vec3 wnrm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec2 uv = fuga_face_uv(wpos, wnrm);

	float big = fuga_fbm(uv * 0.22 + 3.0);
	float mid = fuga_fbm(uv * 0.85 + 11.0);
	vec3 col = base_color * (0.66 + 0.58 * big);
	col = mix(col, base_color * vec3(1.25, 1.16, 0.94), smoothstep(0.45, 0.78, mid) * 0.45);

	// Pedrinhas espalhadas.
	float peb = smoothstep(0.74, 0.86, fuga_noise(uv * 13.0)) * smoothstep(0.4, 0.7, fuga_noise(uv * 3.1 + 8.0));
	col = mix(col, pebble_color * (0.7 + 0.5 * fuga_noise(uv * 40.0)), peb * 0.5);

	// Manchas de mato/musgo.
	float moss = smoothstep(0.56, 0.74, fuga_fbm(uv * 0.32 + 51.0)) * moss_amount;
	col = mix(col, moss_color * (0.75 + 0.5 * mid), moss);

	float grain = fuga_noise(uv * 42.0);
	col *= 0.86 + 0.28 * grain;

	ALBEDO = col;
	ROUGHNESS = 0.96;
	METALLIC = 0.0;
	SPECULAR = 0.3;
	EMISSION = col * emission_boost;
}
