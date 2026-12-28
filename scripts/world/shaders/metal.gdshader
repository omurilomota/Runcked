shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

#include "res://scripts/world/shaders/common.gdshaderinc"

uniform vec3 base_color : source_color = vec3(0.30, 0.36, 0.43);
uniform float rib_density = 20.0;
uniform float rib_depth : hint_range(0.0, 1.0) = 0.4;
uniform float rust : hint_range(0.0, 1.0) = 0.4;
uniform float brightness = 1.0;
uniform float emission_boost = 0.0;

varying vec3 wpos;
varying vec3 wnrm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec2 uv = fuga_face_uv(wpos, wnrm);

	// Ondulações (chapa corrugada) acompanhando a horizontal da face.
	float coord = (abs(wnrm.y) > 0.5) ? (wpos.x + wpos.z * 0.7) : uv.x;
	float rib = 0.5 + 0.5 * sin(coord * rib_density);
	rib = smoothstep(0.05, 0.95, rib);

	vec3 col = base_color * brightness;
	col *= 1.0 - rib_depth * 0.5 + rib_depth * 0.5 * rib;

	float blotch = fuga_fbm(uv * 2.1 + 5.0);
	col *= 0.82 + 0.36 * blotch;

	// Ferrugem e desgaste.
	float rmask = smoothstep(0.6, 0.78, fuga_fbm(uv * 4.2 + 17.0)) * rust;
	col = mix(col, vec3(0.36, 0.18, 0.09) * (0.8 + 0.4 * blotch), rmask);

	float fine = fuga_noise(uv * 55.0);
	col *= 0.92 + 0.16 * fine;

	ALBEDO = col;
	METALLIC = mix(0.72, 0.25, rmask);
	ROUGHNESS = mix(0.42, 0.88, rmask);
	AO = mix(0.82, 1.0, rib);
	AO_LIGHT_AFFECT = 0.25;
	EMISSION = col * emission_boost;
}
