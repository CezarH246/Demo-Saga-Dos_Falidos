// Chao do porao escavado (textura exclusiva). Duas amostras da mesma textura,
// em escalas e giros diferentes, misturadas por ruido: some a repeticao.
shader_type spatial;
render_mode diffuse_burley;

uniform sampler2D tex_chao : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D ruido : filter_linear, repeat_enable;
uniform sampler2D tex_parede : source_color, filter_linear_mipmap, repeat_enable; // barrancos (rampas fortes)
uniform float usar_barranco = 0.0;
uniform vec3 tom = vec3(1.3, 1.22, 1.15);
uniform float escala = 0.2;          // 1 repeticao a cada 5 m
uniform float z_parede = -9.5;       // escurece perto da parede do fundo
uniform float usar_bordas = 1.0;     // 0 no labirinto (as paredes ja escurecem)
uniform vec3 cor_roxa : source_color = vec3(0.62, 0.42, 0.85);
uniform vec2 faixa_roxa = vec2(9000.0, 9001.0); // x do roxo (padrao: sem roxo)
uniform float roxo_max = 0.5;
// causticas (caverna maritima, igual a batalha): linhas de luz da agua desenhadas no chao perto das pocas
uniform sampler2D mascara_agua : filter_linear, repeat_disable;   // 1 = chao na beira/fundo da agua
uniform float energia_caustica = 0.0;      // 0 = desligado
uniform vec4 cor_caustica : source_color = vec4(0.45, 0.78, 1.0, 1.0);
uniform vec2 agua_origem = vec2(0.0);
uniform vec2 agua_tamanho = vec2(1.0);


// --- recorte em volta do heroi: o que fica entre a camera e o heroi vira "vidro" pontilhado ---
global uniform vec3 posicao_jogador;
uniform float usar_recorte = 0.0;
uniform float raio_recorte = 4.2;
float bayer4(vec2 f) {
	ivec2 p = ivec2(mod(f, 4.0));
	int m[16] = int[](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
	return (float(m[p.y * 4 + p.x]) + 0.5) / 16.0;
}
void recorte_heroi(vec3 p, vec3 cam, vec2 frag) {
	if (usar_recorte < 0.5) return;
	vec3 h = posicao_jogador + vec3(0.0, 1.0, 0.0);
	vec3 ab = h - cam;
	float t = dot(p - cam, ab) / dot(ab, ab);
	if (t <= 0.0 || t >= 0.96) return;
	float d = length(p - (cam + ab * t));
	float k = 1.0 - smoothstep(raio_recorte * 0.6, raio_recorte, d);
	k *= smoothstep(0.96, 0.85, t);
	if (k * 0.9 > bayer4(frag)) discard;
}

// --- salas visiveis (exploracao 04B): some o que nao esta na sala do heroi ---
uniform sampler2D mascara : filter_nearest;
uniform float usar_salas = 0.0;
uniform vec2 salas_origem = vec2(0.0);
uniform float salas_celula = 7.8;
uniform vec2 salas_qtd = vec2(9.0, 5.0);
uniform float salas_folga = 0.0;   // paredes: olha um pouco para os lados (parede da divisa)
float sala_vis(vec2 p) {
	vec2 c = clamp(floor((p - salas_origem) / salas_celula), vec2(0.0), salas_qtd - 1.0);
	return texture(mascara, (c + 0.5) / salas_qtd).r;
}
void sala_recorte(vec2 p, vec2 frag) {
	if (usar_salas < 0.5) return;
	float o = salas_folga;
	float v = max(max(sala_vis(p), sala_vis(p + vec2(o, 0.0))), max(sala_vis(p - vec2(o, 0.0)), max(sala_vis(p + vec2(0.0, o)), sala_vis(p - vec2(0.0, o)))));
	float d = bayer4(frag);
	if (v < 0.999 && v < d) discard;
}


varying vec3 pw;
varying vec3 nw;
void vertex() { pw = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; nw = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz); }

void fragment() {
	sala_recorte(pw.xz, FRAGCOORD.xy);
	recorte_heroi(pw, CAMERA_POSITION_WORLD, FRAGCOORD.xy);
	vec2 p = pw.xz;
	vec2 q = mat2(vec2(0.0, 1.0), vec2(-1.0, 0.0)) * p;   // giro de 90 graus
	vec3 a = texture(tex_chao, p * escala).rgb;
	vec3 b = texture(tex_chao, q * escala * 0.71 + vec2(0.37, 0.61)).rgb;
	float n = texture(ruido, p * 0.045).r;
	float m = smoothstep(0.38, 0.62, n);
	vec3 c = mix(a, b, m) * tom;
	// variacao larga de tom (manchas de terra mais clara/escura)
	float n2 = texture(ruido, p * 0.012 + 0.5).r;
	c *= mix(0.88, 1.1, n2);
	float borda = smoothstep(z_parede + 5.0, z_parede, p.y) * 0.4 + smoothstep(13.0, 22.0, abs(p.x)) * 0.35;
	c *= 1.0 - borda * usar_bordas;
	float r = smoothstep(faixa_roxa.x, faixa_roxa.y, p.x) * roxo_max;
	c = mix(c, c * cor_roxa * 1.6, r);
	if (usar_barranco > 0.5) {
		float ingreme = smoothstep(0.75, 0.45, nw.y);
		vec3 bp = abs(nw.x) > abs(nw.z) ? texture(tex_parede, pw.zy * 0.26).rgb : texture(tex_parede, pw.xy * 0.26).rgb;
		c = mix(c, bp * vec3(1.0, 0.92, 0.85), ingreme);
	}
	ALBEDO = c;
	ROUGHNESS = 0.92;
	if (energia_caustica > 0.0) {
		float perto = texture(mascara_agua, (pw.xz - agua_origem) / agua_tamanho).r;
		if (perto > 0.01) {
			vec2 uc = pw.xz * 0.22;
			float c1 = texture(ruido, uc + TIME * vec2(0.018, 0.011)).r;
			float c2 = texture(ruido, uc * 1.3 - TIME * vec2(0.013, 0.02) + vec2(0.4)).r;
			float caus = 1.0 - smoothstep(0.0, 0.045, abs(c1 - c2));
			EMISSION += cor_caustica.rgb * caus * perto * energia_caustica;
		}
	}
}
