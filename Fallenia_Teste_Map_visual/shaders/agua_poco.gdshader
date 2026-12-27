shader_type spatial;
// Agua do poco: azul-esverdeado escuro com ondinhas animadas na superficie,
// reflexo suave do ceu na borda (fresnel) e brilho do sol se mexendo.
render_mode shadows_disabled;

uniform vec3 cor_fundo : source_color = vec3(0.07, 0.2, 0.24);
uniform vec3 cor_raso : source_color = vec3(0.2, 0.42, 0.46);
uniform float escala_onda = 14.0;
uniform float velocidade = 0.35;
uniform float forca_normal = 0.35;

float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float n(vec2 p) {
	vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y);
}
float ondas(vec2 p) {
	float t = TIME * velocidade;
	return n(p + vec2(t, t * 0.6)) * 0.6 + n(p * 1.9 - vec2(t * 0.8, -t)) * 0.4;
}

void fragment() {
	vec2 p = UV * escala_onda;
	float e = 0.05;
	float a = ondas(p);
	vec2 grad = vec2(ondas(p + vec2(e, 0.0)) - a, ondas(p + vec2(0.0, e)) - a) / e;
	NORMAL_MAP = normalize(vec3(-grad * forca_normal, 1.0)) * 0.5 + 0.5;
	float borda = smoothstep(0.2, 0.5, length(UV - 0.5));
	ALBEDO = mix(cor_raso, cor_fundo, 0.55 + borda * 0.45) * (0.9 + a * 0.2);
	// dentro do poco fica na sombra: um pouco de luz propria para a agua continuar legivel
	EMISSION = ALBEDO * 0.45 + vec3(0.25, 0.35, 0.35) * pow(a, 6.0) * 0.6;
	ROUGHNESS = 0.08;
	METALLIC = 0.0;
	SPECULAR = 0.6;
	RIM = 0.2;
}
