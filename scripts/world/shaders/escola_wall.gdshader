shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Parede da escola: reboco claro na parte superior, faixa de lambri
// verde-acinzentada institucional até `band_height`, filete e rodapé.
// Tudo em coordenadas de mundo para funcionar em MultiMesh sem UVs.

#include "res://scripts/world/shaders/common.gdshaderinc"

uniform vec3 upper_color : source_color = vec3(0.72, 0.71, 0.66);
uniform vec3 lower_color : source_color = vec3(0.29, 0.35, 0.31);
uniform vec3 trim_color : source_color = vec3(0.17, 0.22, 0.19);
uniform vec3 base_color : source_color = vec3(0.09, 0.10, 0.10);
uniform float band_height = 1.10;
uniform float base_height = 0.12;
uniform float wear : hint_range(0.0, 1.0) = 0.45;
uniform float emission_boost = 0.0;

varying vec3 wpos;
varying vec3 wnrm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float y = wpos.y;
	vec3 seed = abs(wnrm);
	// Coordenada "horizontal" estável na parede (x quando a face olha em Z).
	vec2 wuv = (seed.z > seed.x) ? wpos.xy : wpos.zy;
	float mott = fuga_fbm(wuv * 0.55 + 11.0);
	float fine = fuga_noise(wuv * 9.0);

	vec3 col = upper_color * (0.92 + 0.13 * mott) * (0.96 + 0.07 * fine);
	if (y < band_height) {
		float band_n = fuga_fbm(wuv * 1.4 + 3.0);
		col = lower_color * (0.86 + 0.24 * band_n) * (0.95 + 0.08 * fine);
		// Desgaste e marcas de esmalte no lambri.
		float scuff = smoothstep(0.62, 0.85, fuga_fbm(wuv * 2.6 + 37.0));
		col = mix(col, col * 1.22, scuff * wear * 0.55);
	}
	if (y > band_height - 0.07 && y < band_height) {
		col = trim_color * (0.9 + 0.18 * fine);
	}
	if (y < base_height) {
		col = base_color * (0.85 + 0.3 * fine);
	}
	// Sujeira baixa junto ao rodapé e manchas de umidade no topo.
	float grime_low = (1.0 - smoothstep(0.12, 0.65, y)) * smoothstep(0.35, 0.75, fuga_fbm(wuv * 1.9 + 5.0));
	col = mix(col, col * vec3(0.62, 0.60, 0.56), grime_low * 0.55 * wear);
	float damp = smoothstep(2.75, 3.15, y) * smoothstep(0.42, 0.72, fuga_fbm(wuv * 1.1 + 19.0));
	col = mix(col, col * vec3(0.80, 0.80, 0.76), damp * 0.45 * wear);

	ALBEDO = col;
	ROUGHNESS = mix(0.82, 0.94, mott);
	METALLIC = 0.0;
	EMISSION = col * emission_boost;
}
