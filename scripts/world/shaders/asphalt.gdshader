shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

#include "res://scripts/world/shaders/common.gdshaderinc"

uniform vec3 base_color : source_color = vec3(0.12, 0.125, 0.15);
uniform float lane_strength : hint_range(0.0, 1.0) = 0.0;
uniform float wetness : hint_range(0.0, 1.0) = 0.4;
uniform float emission_boost = 0.0;

varying vec3 wpos;
varying vec3 wnrm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec2 uv = fuga_face_uv(wpos, wnrm);
	vec2 top = wpos.xz;

	float big = fuga_fbm(top * 0.16 + 4.0);
	float mid = fuga_noise(top * 1.9);
	float grain = fuga_noise(top * 42.0);

	vec3 col = base_color * (0.74 + 0.52 * big);
	col += (grain - 0.5) * 0.04 * vec3(0.85, 0.9, 1.0);

	// Remendos e manchas de umidade no asfalto.
	float patch = smoothstep(0.56, 0.72, fuga_fbm(top * 0.09 + 30.0));
	col = mix(col, col * vec3(0.60, 0.64, 0.78), patch * 0.55);
	float puddle = smoothstep(0.60, 0.76, fuga_fbm(top * 0.12 + 5.0)) * wetness;
	col *= 1.0 - 0.20 * puddle;

	// Rachaduras finas (cristas do ruído).
	float ridge = abs(fuga_fbm(top * 0.55 + 11.0) - 0.5);
	float crack = 1.0 - smoothstep(0.0, 0.022, ridge);
	col *= 1.0 - 0.5 * crack * smoothstep(0.35, 0.6, fuga_noise(top * 0.8 + 2.0));

	// Brita / pontinhos claros.
	float speck = step(0.9, fuga_noise(top * 58.0));
	col += vec3(0.07, 0.075, 0.08) * speck * (0.4 + 0.6 * mid);

	if (lane_strength > 0.001) {
		// Faixa central amarelada, gasta e interrompida, na Rua Principal.
		float across = abs(top.y);
		float dash_x = fract(top.x / 4.4 + 0.5);
		float dash = smoothstep(0.0, 0.025, dash_x) * (1.0 - smoothstep(0.5, 0.53, dash_x));
		float line = (1.0 - smoothstep(0.085, 0.13, across)) * dash;
		float wear = 0.35 + 0.65 * smoothstep(0.3, 0.72, fuga_noise(top * 6.0 + 1.3));
		col = mix(col, vec3(0.82, 0.63, 0.20), line * wear * lane_strength);

		// Guias laterais encardidas junto às fachadas.
		float gutter = smoothstep(4.35, 4.92, across);
		col = mix(col, col * vec3(0.58, 0.56, 0.52), gutter * lane_strength * 0.65);
	}

	ALBEDO = col;
	ROUGHNESS = mix(0.9, 0.3, puddle);
	METALLIC = 0.0;
	SPECULAR = 0.45;
	EMISSION = col * emission_boost;
}
