// Chao da praca da Vila dos Pinheiros: calcamento no meio, terra batida em volta,
// grama nas bordas e manchas queimadas (cinza e fuligem) espalhadas pelo ataque.
// Relevo bem leve: so ondulacao fora da praca. altura() igual a do gen_vila.py.
shader_type spatial;

uniform sampler2D tex_pedra : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_terra : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_grama : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
uniform float escala_pedra = 0.45;
uniform float escala_terra = 0.12;
uniform float escala_grama = 0.1;
uniform vec2 praca_centro = vec2(0.5, -3.0);
uniform vec2 praca_meia = vec2(13.0, 8.0);
uniform float queimado = 0.55;
uniform vec4 tom : source_color = vec4(1.22, 1.15, 1.1, 1.0);

varying vec3 wp;

float s01(float a, float b, float x) { return smoothstep(a, b, x); }

float altura(vec2 p) {
	vec2 q = max(abs(p - praca_centro) - praca_meia, vec2(0.0));
	float fora = s01(0.0, 6.0, length(q));
	return fora * (0.35 * sin(p.x * 0.21 + 0.7) * sin(p.y * 0.17 + 1.9) + 0.25 * sin(p.x * 0.09 - p.y * 0.07));
}

void vertex() {
	vec2 p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	VERTEX.y += altura(p);
	float e = 0.3;
	NORMAL = normalize(vec3(altura(p - vec2(e, 0.0)) - altura(p + vec2(e, 0.0)), 2.0 * e,
			altura(p - vec2(0.0, e)) - altura(p + vec2(0.0, e))));
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wp.xz;
	float n1 = texture(ruido, p * 0.04).r;
	float n2 = texture(ruido, p * 0.09 + vec2(0.3, 0.8)).r;
	vec2 q = max(abs(p - praca_centro) - praca_meia, vec2(0.0));
	float d = length(q) + (n1 - 0.5) * 5.0;

	vec3 pedra = mix(texture(tex_pedra, p * escala_pedra).rgb, texture(tex_pedra, p * escala_pedra * 0.47 + vec2(0.31, 0.77)).rgb, 0.45);
	vec3 terra = texture(tex_terra, p * escala_terra).rgb;
	vec3 grama = texture(tex_grama, p * escala_grama).rgb;
	vec3 col = mix(pedra, terra, s01(0.0, 2.5, d));
	col = mix(col, grama, s01(3.0, 8.0, d));

	// fuligem e cinzas do ataque
	float q1 = s01(0.52, 0.7, n2) * queimado;
	col = mix(col, col * vec3(0.32, 0.29, 0.27), q1);
	float cinza = s01(0.7, 0.8, texture(ruido, p * 0.22 + vec2(0.6)).r) * queimado;
	col = mix(col, vec3(0.42, 0.4, 0.38), cinza * 0.5);

	float lum = dot(col, vec3(0.299, 0.587, 0.114));
	col = mix(col, vec3(lum) * vec3(1.02, 0.98, 0.95), 0.35);
	ALBEDO = col * tom.rgb;
	ROUGHNESS = 0.85;
	// brasas raras pulsando nas manchas queimadas
	float brasa = s01(0.83, 0.9, texture(ruido, p * 0.35 + vec2(0.17, 0.41)).r) * q1;
	EMISSION = vec3(1.0, 0.35, 0.08) * brasa * (0.6 + 0.4 * sin(TIME * 2.3 + p.x * 3.0)) * 1.6;
}
