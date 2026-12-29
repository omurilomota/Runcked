shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;
// Portas de rota da escola (A/B/C/D). `paint_color` é trocado pelo jogo
// quando a rota é reivindicada (mesma convenção do mapa do bairro).
// kind 0: portão de entrada em ferro com barras (A)
// kind 1: portão de serviço em chapa ondulada (B)
// kind 2: janela gradeada da cantina (C)
// kind 3: porta dupla de saída de incêndio com barra antipânico (D)

#include "res://scripts/world/shaders/common.gdshaderinc"

uniform vec3 paint_color : source_color = vec3(0.20, 0.34, 0.28);
uniform vec3 metal_color : source_color = vec3(0.34, 0.36, 0.38);
uniform vec2 door_size = vec2(2.94, 2.76);
uniform int kind = 0;
uniform float wear : hint_range(0.0, 1.0) = 0.5;
uniform float emission_boost = 0.12;

varying vec3 lpos;
varying vec3 lnrm;

void vertex() {
	lpos = VERTEX;
	lnrm = NORMAL;
}

void fragment() {
	vec2 p = lpos.xy;
	vec2 hs = door_size * 0.5;
	vec3 face = abs(lnrm);
	bool front = face.z > 0.5;
	float rnd = fuga_fbm(p * 2.1 + 7.0 + float(kind) * 13.0);
	float fine = fuga_noise(p * 26.0);
	vec3 paint = paint_color * (0.82 + 0.34 * rnd) * (0.94 + 0.12 * fine);
	vec3 steel = metal_color * (0.74 + 0.48 * rnd) * (0.92 + 0.14 * fine);
	float peel = smoothstep(0.56, 0.8, fuga_fbm(p * 3.2 + 3.0 + float(kind) * 5.0)) * wear;
	vec3 col = mix(paint, steel, peel * 0.55);
	float rough = mix(0.52, 0.82, peel);
	float metal = 0.45;
	float alpha = 1.0;

	bool frame = abs(p.x) > hs.x - 0.065 || abs(p.y) > hs.y - 0.065 || abs(p.y + hs.y) < 0.11;

	if (kind == 0) {
		// Portão de ferro: chapa baixa nos primeiros 1,0 m e barras verticais acima.
		float low_h = -hs.y + 1.02;
		bool panel = p.y < low_h;
		float bar_p = abs(fract(p.x / 0.15 + 0.5) - 0.5) * 0.15;
		bool bars = bar_p < 0.018 && p.y < hs.y - 0.12;
		bool rails = (abs(p.y - low_h) < 0.035 || abs(p.y - (hs.y - 0.34)) < 0.028 || abs(p.y - 0.18) < 0.032) && abs(p.x) < hs.x - 0.05;
		bool cpost = abs(p.x) < 0.045;
		bool solid = panel || frame || bars || rails || cpost;
		alpha = solid ? 1.0 : 0.0;
		vec3 panel_col = mix(col, steel, 0.25) * (0.86 + 0.22 * fuga_fbm(p * vec2(5.0, 1.2) + 2.0));
		panel_col *= 1.0 + 0.16 * smoothstep(0.03, 0.0, abs(p.x)) * step(p.y, low_h);
		col = panel ? panel_col : col * 0.94;
		rough = panel ? 0.62 : 0.5;
		ALPHA_SCISSOR_THRESHOLD = 0.5;
	} else if (kind == 1) {
		// Portão de serviço: chapa com nervuras horizontais, bordas e rebites.
		float rib = sin(p.y * 46.0) * 0.5 + 0.5;
		col *= 0.88 + 0.16 * rib;
		float seam = smoothstep(0.03, 0.008, abs(fract(p.x / 0.98 + 0.5) - 0.5) * 0.98);
		col *= 1.0 - 0.3 * seam;
		float rv_x = abs(fract(p.x / 0.98 + 0.5) - 0.5) * 0.98;
		float rv_y = abs(fract(p.y / 0.34 + 0.5) - 0.5) * 0.34;
		float rivet = smoothstep(0.03, 0.012, length(vec2(rv_x - 0.07, rv_y)));
		col = mix(col, steel * 1.35, clamp(rivet * 0.95, 0.0, 1.0));
		col = mix(col, steel * 0.72, frame ? 0.7 : 0.0);
		// Barra de fechamento central e puxador.
		float brace = smoothstep(0.04, 0.02, abs(p.y)) + smoothstep(0.05, 0.03, abs(p.x - 0.22)) * step(0.0, p.y) * step(p.y, 0.75);
		col = mix(col, steel * 0.8, clamp(brace, 0.0, 1.0) * 0.8);
		rough = 0.58;
	} else if (kind == 2) {
		// Janela gradeada: moldura, montantes e travessas; vãos vazados.
		float mv = abs(fract(p.x / 0.5 + 0.5) - 0.5) * 0.5;
		float mh = abs(fract((p.y + hs.y) / 0.72) - 0.5) * 0.72;
		bool bars = (mv < 0.024) || (mh < 0.026);
		bool cpost = abs(p.x) < 0.04;
		bool solid = frame || bars || cpost;
		alpha = solid ? 1.0 : 0.0;
		col = mix(col, steel * 0.9, 0.15);
		col = mix(col, steel * 1.2, clamp(smoothstep(0.03, 0.008, abs(p.x)) * 0.4, 0.0, 1.0));
		rough = 0.5;
		metal = 0.55;
		ALPHA_SCISSOR_THRESHOLD = 0.5;
	} else {
		// Porta dupla de emergência: duas folhas, barra antipânico e chapa de pontapé.
		float gap = smoothstep(0.014, 0.004, abs(p.x));
		col *= 1.0 - 0.75 * gap;
		float leaf_in = smoothstep(0.075, 0.06, hs.x - abs(p.x) - 0.03);
		col *= 0.9 + 0.1 * leaf_in;
		// Moldura rebaixada de cada folha.
		float bx = abs(p.x) - hs.x * 0.5;
		float inset = step(abs(bx), hs.x * 0.42) * step(abs(p.y + 0.12), hs.y - 0.24);
		col *= 1.0 - 0.05 * inset;
		// Barra antipânico (horizontal, ~0,9–1,05 m do piso).
		float bar_y = -hs.y + 1.02;
		float push = smoothstep(0.05, 0.032, abs(p.y - bar_y)) * step(abs(p.x), hs.x - 0.16);
		col = mix(col, steel * 1.45, clamp(push, 0.0, 1.0));
		rough = mix(rough, 0.32, push);
		// Chapa de pontapé.
		float kick = smoothstep(0.02, 0.0, abs(p.y + hs.y - 0.27)) + step(p.y, -hs.y + 0.27);
		col = mix(col, steel * 0.85, clamp(kick, 0.0, 1.0) * 0.55);
		// Dobradiças.
		float hinge_m = smoothstep(0.035, 0.015, abs(abs(p.x) - (hs.x - 0.02))) * step(abs(p.y - 0.75), 0.14) + smoothstep(0.035, 0.015, abs(abs(p.x) - (hs.x - 0.02))) * step(abs(p.y + 0.25), 0.14);
		col = mix(col, steel * 0.7, clamp(hinge_m, 0.0, 1.0));
		metal = 0.4;
	}

	if (!front) {
		col *= 0.72;
		rough = mix(rough, 0.8, 0.3);
	}
	ALBEDO = col;
	ROUGHNESS = rough;
	METALLIC = metal;
	ALPHA = alpha;
	EMISSION = col * emission_boost;
}
