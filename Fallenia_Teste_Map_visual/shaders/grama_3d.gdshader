// Grama 3D baixa (folhas do MultiMesh do CampoGrama).
// Cor em poucos tons (fica perto do pixel art), escura na base e clara na ponta,
// luz como se fosse o chao (normal para cima) e o mesmo vento/rajada dos cards.
shader_type spatial;
render_mode cull_disabled, shadows_disabled;

uniform vec3 cor_base : source_color = vec3(0.16, 0.24, 0.09);
uniform vec3 cor_meio : source_color = vec3(0.33, 0.45, 0.16);
uniform vec3 cor_ponta : source_color = vec3(0.62, 0.68, 0.3);
uniform float tons = 4.0;
uniform float forca_vento = 0.05;
uniform float velocidade_vento = 1.6;
uniform float forca_rajada = 0.12;
uniform vec2 direcao_rajada = vec2(0.11, 0.04);
uniform float velocidade_rajada = 1.1;
uniform float brilho_rajada = 0.18;

// interacao: o heroi lider abre a grama ao passar
global uniform vec3 posicao_jogador;
uniform float raio_empurrao = 0.8;
uniform float forca_empurrao = 0.35;

varying float altura_rel;
varying float variacao;
varying float rajada;

void vertex() {
	vec2 base = MODEL_MATRIX[3].xz;
	altura_rel = 1.0 - UV.y;                 // 0 na base, 1 na ponta
	variacao = INSTANCE_CUSTOM.r;
	float fase = base.x * 0.7 + base.y * 1.3;
	float onda = sin(dot(base, direcao_rajada) * 6.2832 * 0.25 - TIME * velocidade_rajada);
	rajada = smoothstep(0.35, 1.0, onda);
	float balanco = sin(TIME * velocidade_vento + fase) * forca_vento + rajada * forca_rajada;
	vec3 vento_mundo = vec3(balanco, -abs(balanco) * 0.3, balanco * 0.3) * altura_rel * altura_rel;
	vec2 dif = base - posicao_jogador.xz;
	float perto = 1.0 - smoothstep(0.0, raio_empurrao, length(dif));
	if (perto > 0.0) {
		vec2 dirp = normalize(dif + vec2(0.0001));
		vento_mundo += vec3(dirp.x, -0.6, dirp.y) * perto * forca_empurrao * altura_rel * altura_rel;
	}
	VERTEX += (inverse(MODEL_MATRIX) * vec4(vento_mundo, 0.0)).xyz;
}

void fragment() {
	float t = clamp(altura_rel + (variacao - 0.5) * 0.35, 0.0, 1.0);
	t = floor(t * tons + 0.5) / tons;           // poucos tons, sem gradiente liso
	vec3 c = t < 0.5 ? mix(cor_base, cor_meio, t * 2.0) : mix(cor_meio, cor_ponta, t * 2.0 - 1.0);
	c *= 0.9 + variacao * 0.2;
	c *= 1.0 + rajada * brilho_rajada * altura_rel;
	ALBEDO = c;
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
