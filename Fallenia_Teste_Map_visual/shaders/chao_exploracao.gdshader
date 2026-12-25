shader_type spatial;
// Chao da exploracao pintado pelo layout do tt-rpg.
// tex_splat: R terra, G grama, B calcamento; o que sobra (1 - soma) e chao de floresta. tex_horta: canteiros.
// Fora do mapa o splat repete a borda (as estradas seguem reto para fora).
uniform sampler2D tex_splat : filter_linear, repeat_disable;
uniform sampler2D tex_horta : filter_linear, repeat_disable;
uniform sampler2D tex_terra : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_grama : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_calc : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_agulhas : source_color, filter_linear_mipmap, repeat_enable;
uniform vec2 mapa_tamanho = vec2(68.8, 38.4);
uniform vec2 origem = vec2(0.0); // centro da regiao no mundo (a regiao e um pedaco do mundo continuo)
uniform float escala = 0.25;
uniform float escala_calc = 0.45;

varying vec3 p_mundo;
void vertex() { p_mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

float h(vec2 p) { return fract(sin(dot(floor(p), vec2(12.9898, 78.233))) * 43758.5453); }
float n(vec2 p) {
	vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y);
}
void fragment() {
	vec2 pw = p_mundo.xz;          // mundo: textura continua entre regioes
	vec2 p = pw - origem;           // local: leitura do splat da regiao
	vec2 uv = clamp(p / mapa_tamanho + 0.5, vec2(0.002), vec2(0.998));
	// borda irregular: desloca a leitura do splat com ruido
	vec2 desl = (vec2(n(p * 0.9), n(p * 0.9 + 17.0)) - 0.5) * 0.012;
	vec3 w3 = texture(tex_splat, uv + desl).rgb;
	vec4 w = vec4(w3, max(1.0 - w3.r - w3.g - w3.b, 0.0));
	float hort = texture(tex_horta, uv).r;
	vec3 terra = mix(texture(tex_terra, pw * escala * 0.8).rgb, texture(tex_terra, pw * escala * 0.27 + vec2(0.37, 0.81)).rgb, 0.45);
	terra *= mix(0.9, 1.06, n(pw * 0.11));
	vec3 grama = mix(texture(tex_grama, pw * escala).rgb, texture(tex_grama, pw * escala * 0.31 + vec2(0.5, 0.2)).rgb, 0.4) * mix(0.88, 1.08, n(pw * 0.15));
	vec3 calc = texture(tex_calc, pw * escala_calc).rgb;
	vec3 flo = mix(texture(tex_agulhas, pw * escala).rgb, grama * 0.7, 0.35) * 0.85;
	float soma = max(w.r + w.g + w.b + w.a, 0.001);
	vec3 c = (terra * w.r + grama * w.g + calc * w.b + flo * w.a) / soma;
	// canteiros: fileiras de terra escura com brotos
	float fil = smoothstep(0.35, 0.5, abs(fract(p.y * 1.6) - 0.5));
	vec3 canteiro = mix(terra * 0.62, vec3(0.25, 0.42, 0.14), fil * step(0.55, n(p * 7.0)) * 0.9);
	c = mix(c, canteiro, hort);
	ALBEDO = c;
	ROUGHNESS = 0.95;
}
