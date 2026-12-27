// Raio de sol falso: faixa aditiva que desce da copa da arvore, some nas bordas e na ponta,
// e pulsa devagar como luz passando entre folhas.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;

uniform vec4 cor : source_color = vec4(1.0, 0.9, 0.65, 1.0);
uniform float intensidade = 0.22;
uniform float fase = 0.0;

void fragment() {
	float borda = smoothstep(0.0, 0.35, UV.x) * smoothstep(1.0, 0.65, UV.x);
	float comp = smoothstep(0.0, 0.15, UV.y) * smoothstep(1.0, 0.35, UV.y);
	float pulso = 0.75 + 0.25 * sin(TIME * 0.7 + fase) * sin(TIME * 0.43 + fase * 2.1);
	float a = borda * comp * pulso * intensidade;
	ALBEDO = cor.rgb * a;
	ALPHA = 1.0;
}
