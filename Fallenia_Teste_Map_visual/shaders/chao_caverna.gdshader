// Chao da caverna maritima: arena plana no centro, pocas rasas e um canal na frente,
// paredes de rocha que sobem nas laterais e no fundo (deixando um corredor no meio).
// Mistura chao de tunel / rocha molhada / rocha com algas e acende veios ciano nas paredes.
// A funcao altura() e igual a do gerador em Python (gen_caverna.py).
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D tex_tunel : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_rocha : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_algas : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
uniform float escala_tex = 0.34;
uniform vec2 arena_centro = vec2(0.5, -0.5);
uniform vec2 arena_meia = vec2(11.0, 5.5);
uniform float arena_borda = 4.0;
uniform vec4 pocas[8];
uniform int n_pocas = 0;
uniform vec4 tom : source_color = vec4(0.88, 0.9, 0.93, 1.0);
uniform float dessaturar = 0.55;
uniform vec4 cor_veio : source_color = vec4(0.45, 0.8, 1.0, 1.0);
uniform float energia_veio = 1.8;
// reflexos da agua (causticas) no chao perto das pocas e do canal
uniform float nivel_agua = -0.3;
uniform vec4 cor_caustica : source_color = vec4(0.45, 0.78, 1.0, 1.0);
uniform float energia_caustica = 0.6;
uniform float parede_fundo = 1.0; // 0 = sem parede no fundo (o painel fecha a cena)

varying vec3 wp;
varying vec3 wn;

float s01(float a, float b, float x) { return smoothstep(a, b, x); }

float altura(vec2 p) {
	float b = 0.22 * sin(p.x * 0.31 + 1.3) * sin(p.y * 0.27 + 0.4) + 0.18 * sin(p.x * 0.11 - p.y * 0.09 + 0.5);
	vec2 q = max(abs(p - arena_centro) - arena_meia, vec2(0.0));
	float wa = s01(0.0, arena_borda, length(q));
	float h = (0.12 + b) * wa;
	h -= 0.9 * exp(-pow((p.y - 5.7) / 0.8, 2.0));
	for (int i = 0; i < n_pocas; i++) {
		vec4 c = pocas[i];
		h -= c.w * exp(-dot(p - c.xy, p - c.xy) / (c.z * c.z)) * wa;
	}
	float sx = s01(15.0, 26.0, abs(p.x - 0.5));
	float corr = s01(6.0, 12.0, abs(p.x - 1.0));
	float sz = (1.0 - s01(-30.0, -16.0, p.y)) * corr * parede_fundo;
	float w = max(sx, sz);
	float rug = 0.6 * sin(p.x * 0.7 + p.y * 0.4) + 0.5 * sin(p.y * 0.9 - p.x * 0.3) + 0.4 * sin(p.x * 1.7 + p.y * 1.3);
	h += w * w * (16.0 + rug * 3.0);
	// blocos e saliencias nas paredes (so onde ja e parede)
	float bloco = textureLod(ruido, p * 0.06, 0.0).r - 0.5;
	h += w * (bloco * 9.0 + abs(sin(p.x * 0.45 + p.y * 0.8)) * 1.6);
	return h;
}

void vertex() {
	vec2 p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	float h = altura(p);
	VERTEX.y += h;
	float e = 0.3;
	vec3 n = normalize(vec3(altura(p - vec2(e, 0.0)) - altura(p + vec2(e, 0.0)), 2.0 * e,
			altura(p - vec2(0.0, e)) - altura(p + vec2(0.0, e))));
	NORMAL = n;
	wn = n;
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 an = abs(normalize(wn));
	vec3 tw = pow(an, vec3(4.0));
	tw /= (tw.x + tw.y + tw.z);
	float s = escala_tex;

	float sp = s * 0.5; // paredes com rochas maiores
	vec3 rx = texture(tex_rocha, wp.zy * sp).rgb;
	vec3 ry = texture(tex_rocha, wp.xz * s).rgb;
	vec3 rz = texture(tex_rocha, wp.xy * sp).rgb;
	vec3 parede_c = rx * tw.x + ry * tw.y + rz * tw.z;
	float parede = 1.0 - s01(0.55, 0.85, normalize(wn).y);

	float nA = texture(ruido, wp.xz * 0.035).r;
	float nB = texture(ruido, wp.xz * 0.06 + vec2(0.37)).r;
	vec2 q = max(abs(wp.xz - arena_centro) - arena_meia, vec2(0.0));
	float da = length(q);
	vec3 tun = texture(tex_tunel, wp.xz * s).rgb;
	vec3 alg = texture(tex_algas, wp.xz * s * 0.9).rgb;
	float m_roc = clamp((da - 0.6 + (nA - 0.5) * 8.0) / 3.0, 0.0, 1.0);
	vec3 chao = mix(tun, ry, s01(0.0, 1.0, m_roc));
	float m_alg = s01(0.55, 0.7, nB) * s01(0.5, 3.0, da);
	m_alg = max(m_alg, 1.0 - s01(-0.45, -0.1, wp.y));
	chao = mix(chao, alg, m_alg);

	vec3 col = mix(chao, parede_c, parede);
	float l = dot(col, vec3(0.299, 0.587, 0.114));
	col = mix(col, l * vec3(0.9, 0.95, 1.02), dessaturar) * tom.rgb;
	col *= mix(1.0, 0.4, s01(2.0, 14.0, wp.y)) * mix(1.0, 0.42, parede);

	// manchas molhadas que refletem as luzes, e o chao escurece longe da arena
	float molhado = s01(0.56, 0.66, texture(ruido, wp.xz * 0.05 + vec2(0.2, 0.7)).r) * (1.0 - parede);
	col *= mix(1.0, 0.72, molhado);
	col *= mix(1.0, 0.7, s01(2.0, 10.0, da) * (1.0 - parede));
	ALBEDO = col;
	ROUGHNESS = mix(mix(0.42, 0.1, molhado), 0.62, parede);
	SPECULAR = 0.6;

	// veios bioluminescentes nas paredes
	float vx = texture(ruido, wp.zy * 0.045).r;
	float vy = texture(ruido, wp.xz * 0.045).r;
	float vz = texture(ruido, wp.xy * 0.045).r;
	float nv = vx * tw.x + vy * tw.y + vz * tw.z;
	float linha = (1.0 - s01(0.0, 0.009, abs(nv - 0.5))) * s01(0.55, 0.7, texture(ruido, wp.xz * 0.02 + vec2(0.61, 0.13)).r + wp.y * 0.01);
	float pulso = 0.7 + 0.3 * sin(TIME * 1.3 + wp.x * 0.2 + wp.y * 0.3);
	EMISSION = cor_veio.rgb * linha * energia_veio * parede * s01(0.4, 3.0, wp.y) * pulso;
	float perto_agua = (1.0 - s01(nivel_agua + 0.02, nivel_agua + 0.3, wp.y)) * (1.0 - parede);
	if (perto_agua > 0.001) {
		vec2 uc = wp.xz * 0.22;
		float c1 = texture(ruido, uc + TIME * vec2(0.018, 0.011)).r;
		float c2 = texture(ruido, uc * 1.3 - TIME * vec2(0.013, 0.02) + vec2(0.4)).r;
		float caus = 1.0 - s01(0.0, 0.045, abs(c1 - c2));
		EMISSION += cor_caustica.rgb * caus * perto_agua * energia_caustica;
	}
}
