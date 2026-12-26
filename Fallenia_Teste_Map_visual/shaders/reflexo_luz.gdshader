// Reflexo de uma luz (algas, gaiola, portao) na agua: faixa vertical tremida, quebrada em linhas.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled;

uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
uniform vec4 cor : source_color = vec4(0.3, 1.0, 0.92, 1.0);
uniform float forca = 0.6;
uniform float fase = 0.0;

void fragment() {
	vec2 p = UV - vec2(0.5, 0.0);
	float n = texture(ruido, vec2(UV.y * 2.0 + fase, TIME * 0.06)).r - 0.5;
	float largura = mix(0.42, 0.12, UV.y);
	float faixa = 1.0 - smoothstep(0.0, largura, abs(p.x + n * 0.25));
	float linhas = 0.55 + 0.45 * sin(UV.y * 70.0 - TIME * 4.0 + n * 6.0);
	float some = (1.0 - smoothstep(0.0, 1.0, UV.y)) * smoothstep(0.0, 0.06, UV.y);
	ALBEDO = cor.rgb * forca * faixa * linhas * some * (0.85 + 0.15 * sin(TIME * 1.7 + fase));
}
