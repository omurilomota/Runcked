// Ruído procedural compartilhado pelos shaders do FUGA.
// As BoxMesh do graybox não possuem UVs úteis, então tudo é derivado da
// posição e da normal em coordenadas de mundo.

float fuga_hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float fuga_hash11(float n) {
	return fract(sin(n * 127.1) * 43758.5453);
}

float fuga_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = fuga_hash21(i);
	float b = fuga_hash21(i + vec2(1.0, 0.0));
	float c = fuga_hash21(i + vec2(0.0, 1.0));
	float d = fuga_hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fuga_fbm(vec2 p) {
	float s = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		s += a * fuga_noise(p);
		p = p * 2.03 + vec2(17.3, 9.1);
		a *= 0.5;
	}
	return s;
}

float fuga_fbm3(vec2 p) {
	float s = 0.0;
	float a = 0.5;
	for (int i = 0; i < 3; i++) {
		s += a * fuga_noise(p);
		p = p * 2.03 + vec2(17.3, 9.1);
		a *= 0.5;
	}
	return s;
}

// UV de face derivada da posição/normal de mundo: funciona em qualquer caixa
// alinhada aos eixos, sem precisar pintar UVs.
vec2 fuga_face_uv(vec3 wpos, vec3 wnrm) {
	vec3 n = abs(wnrm);
	if (n.y > 0.5) {
		return wpos.xz;
	} else if (n.x > 0.5) {
		return vec2(wpos.z, wpos.y);
	}
	return vec2(wpos.x, wpos.y);
}
