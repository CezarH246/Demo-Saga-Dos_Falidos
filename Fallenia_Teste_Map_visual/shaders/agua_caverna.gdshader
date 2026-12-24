// Agua rasa da caverna: um plano so, no nivel da agua, que aparece onde o chao afunda
// (canal da frente e pocas). Ondulacao com dois ruidos andando, reflexo forte nas bordas
// e um brilho ciano suave, como luz das algas passando pela agua.
shader_type spatial;
render_mode blend_mix, cull_back, depth_draw_opaque;

uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
uniform vec4 cor_raso : source_color = vec4(0.16, 0.48, 0.52, 1.0);
uniform vec4 cor_fundo : source_color = vec4(0.02, 0.09, 0.13, 1.0);
uniform float energia = 0.45;
uniform float velocidade = 1.0;
uniform float alpha_base = 0.72; // menor = agua mais transparente (lamina rasa sobre as lajes)

void fragment() {
	vec3 w = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float t = TIME * velocidade;
	float n1 = texture(ruido, w.xz * 0.08 + t * vec2(0.02, 0.012)).r;
	float n2 = texture(ruido, w.xz * 0.13 - t * vec2(0.014, 0.024)).r;
	float n = (n1 + n2) * 0.5;
	vec3 nrm = normalize(vec3((n1 - 0.5) * 0.5, 1.0, (n2 - 0.5) * 0.5));
	NORMAL = normalize((VIEW_MATRIX * vec4(nrm, 0.0)).xyz);
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = mix(cor_fundo.rgb, cor_raso.rgb, n);
	ROUGHNESS = 0.04;
	SPECULAR = 0.8;
	float caustica = smoothstep(0.56, 0.68, n) * (1.0 - smoothstep(0.68, 0.8, n));
	EMISSION = cor_raso.rgb * energia * (0.35 + 1.2 * caustica);
	ALPHA = mix(alpha_base, 0.95, fres);
}
