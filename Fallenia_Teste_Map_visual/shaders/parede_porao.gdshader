// Paredes do labirinto do porao: terra escavada nas laterais (textura emendavel,
// projecao triplanar em coordenadas de mundo), topo escuro, pe mais escuro e
// tom roxo crescendo para o lado da brecha (eixo x).
shader_type spatial;
render_mode diffuse_burley;

uniform sampler2D tex_parede : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 tom = vec3(1.05, 0.95, 0.88);
uniform float escala = 0.33;              // 1 repeticao a cada 3 m
uniform vec3 cor_topo : source_color = vec3(0.24, 0.16, 0.11);
uniform vec3 cor_roxa : source_color = vec3(0.62, 0.42, 0.85);
uniform vec2 faixa_roxa = vec2(-4.0, 22.0); // x onde o roxo comeca e onde chega ao maximo
uniform float roxo_max = 0.55;
// veios bioluminescentes (caverna maritima, igual a batalha): linhas ciano finas na rocha, pulsando
uniform sampler2D ruido_veio : filter_linear_mipmap, repeat_enable;
uniform float energia_veio = 0.0;          // 0 = desligado (porao, geoda)
uniform vec4 cor_veio : source_color = vec4(0.45, 0.8, 1.0, 1.0);
uniform float escala_veio = 0.09;
uniform float espessura_veio = 0.012;
uniform float cobertura_veio = 0.5;        // maior = menos parede com veios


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
void vertex() {
	pw = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	nw = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	sala_recorte(pw.xz, FRAGCOORD.xy);
	recorte_heroi(pw, CAMERA_POSITION_WORLD, FRAGCOORD.xy);
	vec3 n = abs(nw);
	vec3 cx = texture(tex_parede, pw.zy * escala).rgb;
	vec3 cz = texture(tex_parede, pw.xy * escala).rgb;
	vec3 c = (n.x > n.z ? cx : cz) * tom;
	// pe da parede mais escuro (terra acumulada) e topo quase preto
	c *= mix(0.55, 1.0, smoothstep(0.0, 0.9, pw.y));
	float topo = smoothstep(0.6, 0.9, nw.y);
	c = mix(c, cor_topo, topo);
	float r = smoothstep(faixa_roxa.x, faixa_roxa.y, pw.x) * roxo_max;
	c = mix(c, c * cor_roxa * 1.7, r * (1.0 - topo));
	ALBEDO = c;
	ROUGHNESS = 0.95;
	if (energia_veio > 0.0) {
		float wx = n.x * n.x, wz = n.z * n.z, wy = n.y * n.y; float ws = wx + wy + wz;
		float nv = (texture(ruido_veio, pw.zy * escala_veio).r * wx + texture(ruido_veio, pw.xz * escala_veio).r * wy
				+ texture(ruido_veio, pw.xy * escala_veio).r * wz) / ws;
		float linha = 1.0 - smoothstep(0.0, espessura_veio, abs(nv - 0.5));
		float area = smoothstep(cobertura_veio, cobertura_veio + 0.12, texture(ruido_veio, pw.xz * 0.025 + vec2(0.61, 0.13) + pw.y * 0.01).r);
		float pulso = 0.7 + 0.3 * sin(TIME * 1.3 + pw.x * 0.2 + pw.y * 0.3);
		EMISSION = cor_veio.rgb * linha * area * energia_veio * pulso * (1.0 - topo);
		ROUGHNESS = 0.55;   // rocha molhada
	}
}
