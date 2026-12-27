// Chao da batalha: grama com manchas + estrada de terra em curva + sombra de nuvem passando.
// A estrada segue um caminho de pontos (caminho[]) e a borda usa ruido para nao ficar reta.
shader_type spatial;

uniform sampler2D tex_grama : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_terra : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_agulhas : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ruido : repeat_enable;

uniform float metros_grama = 4.0;
uniform float metros_terra = 6.0;
uniform float metros_agulhas = 5.0;
uniform float meia_largura_estrada = 3.0;
uniform float largura_longe = 0.65;    // a estrada afina para o fundo (fator no fim do caminho)
uniform float suavidade_estrada = 1.4;
uniform vec2 caminho[10];
uniform int pontos = 10;
uniform vec3 tom_grama : source_color = vec3(0.85, 0.9, 0.78);
uniform vec3 tom_grama_clara : source_color = vec3(0.95, 0.92, 0.7);
uniform vec3 tom_terra : source_color = vec3(0.82, 0.8, 0.76);
uniform float manchas = 0.35;          // manchas de grama mais clara/amarelada
uniform float sombra_nuvem = 0.28;     // 0 desliga
uniform float escala_nuvem = 0.006;
uniform vec2 vento_nuvem = vec2(0.004, 0.0015);

uniform vec4 morros[16];               // (x, z, raio, altura) de cada morro
uniform int n_morros = 0;
uniform vec2 arena_centro = vec2(0.5, -0.5);
uniform vec2 arena_meia = vec2(11.0, 5.5);
uniform float arena_borda = 6.0;
uniform float peso_estrada = 0.35;     // a estrada acompanha so um pouco do relevo

varying vec3 wpos;

float dist_caminho(vec2 p, out float t_rel) {
	float best = 1e6; float acc = 0.0; float best_acc = 0.0; float total = 0.0;
	for (int i = 0; i < pontos - 1; i++) total += distance(caminho[i], caminho[i + 1]);
	for (int i = 0; i < pontos - 1; i++) {
		vec2 a = caminho[i]; vec2 b = caminho[i + 1];
		vec2 ab = b - a; float L = length(ab);
		float h = clamp(dot(p - a, ab) / (L * L), 0.0, 1.0);
		float d = length(p - (a + ab * h));
		if (d < best) { best = d; best_acc = acc + h * L; }
		acc += L;
	}
	t_rel = best_acc / max(total, 0.001);
	return best;
}

float altura(vec2 p) {
	float h = 0.0;
	for (int i = 0; i < n_morros; i++) {
		vec2 d = p - morros[i].xy;
		h += morros[i].w * exp(-dot(d, d) / (morros[i].z * morros[i].z));
	}
	h += 0.5 * sin(p.x * 0.11 + 0.7) * sin(p.y * 0.13 + 1.9) + 0.3 * sin(p.x * 0.23 + p.y * 0.17);
	vec2 q = max(abs(p - arena_centro) - arena_meia, vec2(0.0));
	float wa = smoothstep(0.0, arena_borda, length(q));
	float t;
	float dr = dist_caminho(p, t);
	float wr = mix(peso_estrada, 1.0, smoothstep(meia_largura_estrada, meia_largura_estrada + 5.0, dr));
	return h * wa * wr;
}

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float h = altura(w.xz);
	VERTEX.y += h;
	float e = 0.6;
	float dx = altura(w.xz + vec2(e, 0.0)) - altura(w.xz - vec2(e, 0.0));
	float dz = altura(w.xz + vec2(0.0, e)) - altura(w.xz - vec2(0.0, e));
	NORMAL = normalize(vec3(-dx / (2.0 * e), 1.0, -dz / (2.0 * e)));
	wpos = vec3(w.x, w.y + h, w.z);
}

void fragment() {
	vec2 p = wpos.xz;
	float n1 = texture(ruido, p * 0.035).r;
	float n2 = texture(ruido, p * 0.17 + vec2(0.37, 0.71)).r;
	float n3 = texture(ruido, p * 0.012 + vec2(0.11, 0.53)).r;

	vec3 grama = texture(tex_grama, p / metros_grama).rgb;
	grama *= mix(tom_grama, tom_grama_clara, smoothstep(0.5, 0.8, n3) * manchas * 2.0);
	vec3 terra = texture(tex_terra, p / metros_terra).rgb * tom_terra;

	float t_rel;
	float d = dist_caminho(p + (vec2(n1, n2) - 0.5) * vec2(2.4, 2.4), t_rel) + (n2 - 0.5) * 1.1;
	float meia = meia_largura_estrada * mix(1.0, largura_longe, t_rel);
	float estrada = 1.0 - smoothstep(meia - suavidade_estrada, meia + suavidade_estrada, d);

	vec3 cor = mix(grama, terra, estrada);

	if (sombra_nuvem > 0.0) {
		float nv = texture(ruido, p * escala_nuvem + TIME * vento_nuvem).r;
		cor *= 1.0 - sombra_nuvem * smoothstep(0.48, 0.66, nv);
	}
	ALBEDO = cor;
	ROUGHNESS = 0.95;
	SPECULAR = 0.1;
}
