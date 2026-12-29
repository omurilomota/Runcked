shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
// Poça de luz radial no chão (aditiva) usada sob postes e lâmpadas de parede.

uniform vec4 tint : source_color = vec4(1.0, 0.76, 0.48, 1.0);
uniform float strength : hint_range(0.0, 1.0) = 0.32;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = clamp(length(p), 0.0, 1.0);
	float a = pow(1.0 - r, 2.2);
	ALBEDO = tint.rgb;
	ALPHA = clamp(a * strength * tint.a, 0.0, 1.0);
}
