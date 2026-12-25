shader_type spatial;
// Chao de teste da exploracao: grama com uma estrada de terra em curva suave.
uniform sampler2D tex_grama : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_terra : source_color, filter_linear_mipmap, repeat_enable;
uniform float escala = 0.25;
uniform float largura_estrada = 2.2;

varying vec3 p_mundo;
void vertex() { p_mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

float ruido(vec2 p) { return fract(sin(dot(floor(p), vec2(12.9898, 78.233))) * 43758.5453); }
float suave(vec2 p) {
	vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(ruido(i), ruido(i + vec2(1, 0)), f.x), mix(ruido(i + vec2(0, 1)), ruido(i + vec2(1, 1)), f.x), f.y);
}
void fragment() {
	vec2 p = p_mundo.xz;
	vec3 g = texture(tex_grama, p * escala).rgb;
	g *= mix(0.85, 1.1, suave(p * 0.15));
	vec3 t = texture(tex_terra, p * escala * 0.8).rgb;
	float centro = sin(p.y * 0.12) * 3.0 + 1.5;
	float d = abs(p.x - centro) + (suave(p * 0.8) - 0.5) * 0.9;
	float e = 1.0 - smoothstep(largura_estrada - 0.5, largura_estrada + 0.4, d);
	ALBEDO = mix(g, t, e);
	ROUGHNESS = 0.95;
}
