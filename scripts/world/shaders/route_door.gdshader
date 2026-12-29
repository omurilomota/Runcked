shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Portas de rota (A/B/C/D): chapa metálica rebitada, cerca de tela (chain-link)
// e tampa de bueiro em ferro fundido. `paint_color` é trocado pelo jogo quando
// a rota é reivindicada, então a tinta descascada acompanha a cor do time.

#include "res://scripts/world/shaders/common.gdshaderinc"

uniform vec3 paint_color : source_color = vec3(0.42, 0.50, 0.58);
uniform vec3 metal_color : source_color = vec3(0.30, 0.315, 0.335);
uniform vec2 door_size = vec2(2.74, 2.96);
uniform int kind = 0;
uniform float wear : hint_range(0.0, 1.0) = 0.6;
uniform float emission_boost = 0.0;

varying vec3 lpos;
varying vec3 lnrm;

void vertex() {
	lpos = VERTEX;
	lnrm = NORMAL;
}

float dot_mark(vec2 p, vec2 c, float r) {
	return smoothstep(r, r * 0.5, length(p - c));
}

void fragment() {
	vec2 p = lpos.xy;
	vec3 face = abs(lnrm);
	bool front = face.z > 0.5;
	vec3 col;
	float rough = 0.7;
	float metal = 0.5;
	float alpha = 1.0;

	if (kind == 1) {
		// Cerca de tela: malha de losangos com moldura tubular nas bordas.
		float cell = 0.085;
		vec2 q = vec2(p.x + p.y, p.x - p.y) / cell;
		vec2 f = abs(fract(q) - 0.5);
		float wire = 1.0 - smoothstep(0.10, 0.22, min(f.x, f.y));
		float bx = 0.5 * door_size.x - 0.075;
		float by = 0.5 * door_size.y - 0.075;
		float frame = max(step(bx, abs(p.x)), step(by, abs(p.y)));
		float rnd = fuga_fbm(p * 3.1 + 21.0);
		vec3 wire_col = mix(metal_color, paint_color * 0.78, smoothstep(0.35, 0.7, rnd) * 0.75);
		wire_col *= 0.82 + 0.32 * fuga_noise(p * 18.0);
		vec3 frame_col = mix(metal_color * 0.95, paint_color * 0.82, 0.55) * (0.8 + 0.3 * rnd);
		col = mix(wire_col, frame_col, frame);
		alpha = max(wire, frame);
		if (!front) {
			alpha = 1.0;
			col = metal_color;
		}
		rough = 0.55;
		metal = 0.6;
		ALPHA_SCISSOR_THRESHOLD = 0.45;
	} else if (kind == 2) {
		// Tampa de bueiro: ferro fundido escuro com anel, parafusos e frisos.
		float rad = length(p);
		float r_ring = 0.82;
		float ring = smoothstep(0.07, 0.02, abs(rad - r_ring));
		float inner = smoothstep(r_ring - 0.04, r_ring - 0.12, rad);
		float ang = atan(p.y, p.x);
		float spokes = smoothstep(0.06, 0.02, abs(sin(ang * 3.0))) * inner * smoothstep(0.14, 0.24, rad);
		vec2 dq = vec2(p.x + p.y, p.x - p.y) * 10.0;
		float tread = smoothstep(0.34, 0.48, abs(fract(dq.x) - 0.5)) * smoothstep(0.34, 0.48, abs(fract(dq.y) - 0.5));
		float bolts = dot_mark(p, vec2(0.0, 0.72), 0.04) + dot_mark(p, vec2(0.0, -0.72), 0.04);
		bolts += dot_mark(p, vec2(0.72, 0.0), 0.04) + dot_mark(p, vec2(-0.72, 0.0), 0.04);
		float rim = smoothstep(0.07, 0.02, abs(max(abs(p.x) / (0.5 * door_size.x), abs(p.y) / (0.5 * door_size.y)) - 0.94) * 0.5);
		float rnd = fuga_fbm(p * 2.2 + 7.0);
		vec3 iron = vec3(0.19, 0.195, 0.205) * (0.74 + 0.5 * rnd);
		vec3 paint = paint_color * (0.86 + 0.4 * rnd);
		float peeled = smoothstep(0.42, 0.68, fuga_fbm(p * 1.7 + 33.0)) * wear;
		col = mix(paint, iron, peeled * 0.85);
		col *= 1.0 + 0.22 * ring + 0.14 * spokes - 0.2 * tread;
		col = mix(col, iron * 1.9, clamp(max(bolts, rim), 0.0, 1.0));
		rough = 0.62;
		metal = 0.55;
	} else {
		// Portão de chapa: painéis verticais rebitados, cantoneiras e chapa de piso.
		float pw = 0.64;
		float sx = abs(fract(p.x / pw + 0.5) - 0.5) * pw;
		float seam = smoothstep(0.024, 0.008, sx);
		float rmod = abs(fract(p.y / 0.34 + 0.5) - 0.5) * 0.34;
		float rivet = smoothstep(0.03, 0.01, length(vec2(sx - 0.055, rmod)));
		float by = 0.5 * door_size.y;
		float rail = max(smoothstep(0.1, 0.07, abs(abs(p.y) - (by - 0.06))), smoothstep(0.12, 0.09, abs(abs(p.y) - 0.0)));
		float kick = smoothstep(by - 0.42, by - 0.38, -p.y);
		float rnd = fuga_fbm(p * 1.6 + 11.0);
		float peel = smoothstep(0.44, 0.72, fuga_fbm(p * 2.4 + 5.0 + floor(p.x / pw) * 3.1)) * wear;
		vec3 sheet = metal_color * (0.78 + 0.44 * rnd);
		vec3 paint = paint_color * (0.74 + 0.38 * rnd) * (0.93 + 0.12 * sin(p.x / pw * 6.2831));
		col = mix(paint, sheet, peel * 0.8);
		col *= 1.0 - 0.35 * seam;
		col = mix(col, sheet * 0.68, rail * 0.75);
		col = mix(col, sheet * 0.8, kick * 0.45);
		col = mix(col, sheet * 1.5, rivet * 0.9);
		float rustm = smoothstep(0.58, 0.78, fuga_fbm(p * 3.7 + 17.0));
		col = mix(col, vec3(0.33, 0.19, 0.11) * (0.8 + 0.4 * rnd), rustm * 0.5);
		rough = mix(0.55, 0.85, peel);
		metal = 0.45;
	}

	ALBEDO = col;
	ROUGHNESS = rough;
	METALLIC = metal;
	ALPHA = alpha;
	EMISSION = col * emission_boost;
}
