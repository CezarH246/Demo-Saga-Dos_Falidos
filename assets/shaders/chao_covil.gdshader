shader_type spatial;
// Chão do Covil do Rei Tritão: lajes de pedra molhadas, limo e um anel de
// runas aceso no centro (a mesma linguagem visual da arte do covil).
// Usado só pelo mapa de exploração; a arena de batalha continua com a grama.
render_mode diffuse_lambert;

uniform vec3 pedra_escura : source_color = vec3(0.09, 0.12, 0.15);
uniform vec3 pedra_clara : source_color = vec3(0.26, 0.31, 0.35);
uniform vec3 junta_escura : source_color = vec3(0.04, 0.06, 0.08);
uniform vec3 limo : source_color = vec3(0.11, 0.25, 0.21);
uniform vec3 runa : source_color = vec3(0.36, 0.95, 0.92);
uniform float tamanho_laje = 3.1;
uniform float raio_runa = 5.6;

varying vec3 wpos;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
			   mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	vec2 p = wpos.xz;

	// ---- lajes de pedra ----
	vec2 celula = p / tamanho_laje;
	vec2 id = floor(celula);
	vec2 g = fract(celula);
	vec2 id2 = floor((p + vec2(13.0, 7.0) * hash(id)) / tamanho_laje);
	float tons = vnoise(p * 1.6) * 0.5 + vnoise(p * 5.5) * 0.3 + hash(id2) * 0.2;
	vec3 cor = mix(pedra_escura, pedra_clara, tons);

	// rejunte escuro entre as lajes
	float borda = min(min(g.x, 1.0 - g.x), min(g.y, 1.0 - g.y));
	cor = mix(cor, junta_escura, 1.0 - smoothstep(0.0, 0.06, borda));

	// ---- limo e algas acumulados ----
	float algas = smoothstep(0.5, 0.86, vnoise(p * 0.45));
	cor = mix(cor, limo, algas * 0.4);

	// ---- anel de runas aceso no centro ----
	float d = length(p);
	float anel_externo = smoothstep(0.20, 0.0, abs(d - raio_runa));
	float anel_interno = smoothstep(0.12, 0.0, abs(d - raio_runa * 0.66));
	float angulo = atan(p.y, p.x) / 6.2831853 + 0.5;
	float marca = step(0.45, hash(vec2(floor(angulo * 20.0), 3.0)));
	float brilho = anel_externo * 0.5 + anel_interno * 0.32;
	brilho *= 0.35 + 0.65 * marca;
	brilho += smoothstep(raio_runa * 0.66, raio_runa * 0.62, d) * 0.04;

	ALBEDO = mix(cor, runa * 0.3, clamp(brilho, 0.0, 0.35));
	EMISSION = runa * clamp(brilho, 0.0, 1.0) * 0.35;
	/* perto do anel a pedra fica molhada e reflete mais */
	ROUGHNESS = mix(0.88, 0.35, smoothstep(raio_runa * 1.5, raio_runa * 0.55, d));
	METALLIC = 0.0;
}
