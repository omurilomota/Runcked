shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
// Cone de luz falsa sob os postes: aditivo, some perto da câmera e nas bordas.
// barato para o renderizador Compatibility (web).

uniform vec4 tint : source_color = vec4(0.56, 0.76, 1.0, 1.0);
uniform float strength : hint_range(0.0, 1.0) = 0.34;
uniform float cone_h = 4.6;

varying float v_t;

void vertex() {
	v_t = clamp(VERTEX.y / cone_h + 0.5, 0.0, 1.0);
}

void fragment() {
	float t = pow(v_t, 1.6);
	float facing = smoothstep(0.02, 0.42, abs(dot(normalize(NORMAL), normalize(VIEW))));
	float near_fade = smoothstep(0.5, 3.5, length(VERTEX));
	ALBEDO = tint.rgb;
	ALPHA = clamp(t * (0.22 + 0.78 * facing) * near_fade * strength * tint.a, 0.0, 1.0);
}
