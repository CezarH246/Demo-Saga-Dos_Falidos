shader_type spatial;
// Chao de base do mundo inteiro, por baixo das regioes: grama com manchas de
// chao de floresta. Aparece so onde a regiao ainda nao foi montada.
uniform sampler2D tex_grama : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_agulhas : source_color, filter_linear_mipmap, repeat_enable;
uniform float escala = 0.25;
varying vec3 p_mundo;
void vertex() { p_mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
float h(vec2 p) { return fract(sin(dot(floor(p), vec2(12.9898, 78.233))) * 43758.5453); }
float n(vec2 p) {
	vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y);
}
void fragment() {
	vec2 p = p_mundo.xz;
	vec3 g = texture(tex_grama, p * escala).rgb * mix(0.85, 1.05, n(p * 0.12));
	vec3 a = mix(texture(tex_agulhas, p * escala).rgb, g * 0.7, 0.35) * 0.85;
	ALBEDO = mix(g, a, smoothstep(0.45, 0.65, n(p * 0.05)));
	ROUGHNESS = 0.95;
}
