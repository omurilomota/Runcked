shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

#include "res://scripts/world/shaders/common.gdshaderinc"

uniform vec3 base_color : source_color = vec3(0.20, 0.22, 0.27);
uniform vec2 panel_size = vec2(2.6, 2.5);
uniform float emission_boost = 0.0;

varying vec3 wpos;
varying vec3 wnrm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec2 uv = fuga_face_uv(wpos, wnrm);
	vec2 gp = uv / panel_size;
	vec2 f = fract(gp);
	float seam_x = smoothstep(0.0, 0.028, min(f.x, 1.0 - f.x));
	float seam_y = smoothstep(0.0, 0.028, min(f.y, 1.0 - f.y));
	float seam = seam_x * seam_y;

	float block_id = fuga_hash21(floor(gp) + vec2(3.1, 7.7));
	vec3 col = base_color * (0.84 + 0.26 * block_id);

	// Manchas amplas e textura fina do concreto.
	float blotch = fuga_fbm(uv * 0.42 + 1.5);
	col *= 0.76 + 0.46 * blotch;
	float fine = fuga_noise(uv * 26.0);
	col *= 0.9 + 0.2 * fine;

	// Escorridos escuros de chuva, alongados na vertical.
	float streak = fuga_fbm3(vec2(uv.x * 3.0, uv.y * 0.22) + 21.0);
	col *= 0.68 + 0.58 * streak;

	// Painéis mais escuros (umidade).
	float dark = smoothstep(0.6, 0.78, fuga_fbm(uv * 0.6 + 70.0));
	col = mix(col, col * vec3(0.6, 0.65, 0.74), dark * 0.42);

	// Rejunte entre painéis.
	col = mix(col * 0.42, col, seam);

	// Cornija clara perto do topo dos blocos.
	float trim = smoothstep(4.5, 4.6, wpos.y) * (1.0 - smoothstep(4.86, 4.96, wpos.y));
	col = mix(col, col * 1.5 + vec3(0.012, 0.018, 0.028), trim * 0.85);

	// Janelas por painel nas faces verticais: a maioria apagada, algumas
	// acesas com luz quente para dar vida ao bairro à noite.
	float vertical = 1.0 - step(0.5, abs(wnrm.y));
	float win = smoothstep(0.30, 0.27, abs(f.x - 0.5)) * smoothstep(0.29, 0.26, abs(f.y - 0.46));
	win *= vertical * step(2.6, wpos.y);
	float mull = max(1.0 - smoothstep(0.012, 0.028, abs(f.x - 0.5)), 1.0 - smoothstep(0.012, 0.028, abs(f.y - 0.46)));
	float lit = step(0.66, fuga_hash21(floor(gp) + vec2(9.7, 2.3)));
	vec3 glass = mix(vec3(0.018, 0.03, 0.065), vec3(0.98, 0.66, 0.30), lit);
	glass = mix(glass, vec3(0.05, 0.06, 0.11), mull * 0.85);
	col = mix(col, glass, win);
	float glow = win * (1.0 - mull) * lit;

	ALBEDO = col;
	ROUGHNESS = mix(0.9, 0.28, win);
	METALLIC = 0.0;
	AO = mix(0.62, 1.0, seam);
	AO_LIGHT_AFFECT = 0.3;
	EMISSION = col * emission_boost + vec3(1.0, 0.62, 0.26) * glow * 0.55;
}
