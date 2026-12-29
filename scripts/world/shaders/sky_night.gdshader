shader_type sky;
// Céu noturno "Perímetro Noturno": gradiente tinta/azul, brilho quente de cidade
// no horizonte e estrelas procedurais com cintilação leve.

uniform vec3 zenith : source_color = vec3(0.010, 0.022, 0.075);
uniform vec3 horizon : source_color = vec3(0.20, 0.14, 0.30);
uniform vec3 city_glow : source_color = vec3(0.46, 0.24, 0.28);
uniform vec3 ground : source_color = vec3(0.012, 0.014, 0.028);
uniform float star_density : hint_range(0.0, 1.0) = 0.6;
uniform float star_brightness : hint_range(0.0, 3.0) = 1.1;

float hash31(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

void sky() {
	vec3 d = normalize(EYEDIR);
	float h = d.y;
	float up = clamp(h, 0.0, 1.0);
	vec3 col = mix(horizon, zenith, pow(up, 0.48));
	float glow = pow(1.0 - up, 7.0);
	col += city_glow * glow * 0.55;
	if (h < 0.0) {
		float down = clamp(-h * 2.4, 0.0, 1.0);
		col = mix(horizon * 0.42, ground, pow(down, 0.6));
	}
	vec3 sd = d * 160.0;
	vec3 cell = floor(sd);
	vec3 f = fract(sd) - 0.5;
	float rnd = hash31(cell);
	vec3 off = (vec3(hash31(cell + 11.0), hash31(cell + 23.0), hash31(cell + 37.0)) - 0.5) * 0.62;
	float dist = length(f - off);
	float star = smoothstep(0.075, 0.0, dist) * step(1.0 - star_density * 0.14, rnd);
	float tw = 0.72 + 0.28 * sin(TIME * 1.6 + rnd * 97.0);
	vec3 sc = mix(vec3(0.72, 0.80, 1.0), vec3(1.0, 0.84, 0.62), step(0.985, hash31(cell + 5.0)));
	col += sc * star * tw * star_brightness * smoothstep(0.02, 0.3, h);
	COLOR = col;
}
