shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

#include "res://scripts/world/shaders/common.gdshaderinc"

uniform vec3 paint_color : source_color = vec3(0.38, 0.52, 0.66);
uniform vec3 wood_color : source_color = vec3(0.29, 0.20, 0.12);
uniform float plank_width = 0.24;
uniform float plank_gap : hint_range(0.0, 0.5) = 0.06;
uniform float grain_scale = 2.6;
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

	float p = uv.x / plank_width;
	float id = floor(p);
	float f = fract(p);
	float gap = smoothstep(0.0, plank_gap, f) * smoothstep(1.0, 1.0 - plank_gap, f);
	float rnd = fuga_hash11(id * 1.37 + 0.5);

	// Veios esticados ao longo da tábua (vertical).
	float grain = fuga_fbm(vec2(uv.x * 7.0 + id * 13.7, uv.y * grain_scale));
	float fine = fuga_noise(vec2(uv.x * 26.0 + id * 5.3, uv.y * 1.2 + grain * 2.0));

	vec3 bare = wood_color * (0.68 + 0.52 * grain) * (0.84 + 0.26 * rnd);
	vec3 paint = paint_color * (0.76 + 0.38 * grain) * (0.86 + 0.22 * rnd);

	// Tinta descascando em manchas, revelando a madeira.
	float peel = smoothstep(0.54, 0.76, fuga_fbm(uv * 3.4 + 31.0 + id * 0.7)) * wear;
	vec3 col = mix(paint, bare, peel);

	// Base da porta mais castigada.
	float bottom = 1.0 - smoothstep(0.0, 0.55, wpos.y);
	col = mix(col, bare * 0.75, bottom * 0.35 * wear);

	// Frisos entre as tábuas.
	col *= mix(0.35, 1.0, gap);
	col *= 0.88 + 0.24 * fine;

	ALBEDO = col;
	ROUGHNESS = mix(0.6, 0.88, peel);
	METALLIC = 0.0;
	AO = mix(0.5, 1.0, gap);
	AO_LIGHT_AFFECT = 0.35;
	EMISSION = col * emission_boost;
}
