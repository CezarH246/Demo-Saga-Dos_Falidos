// Card de vegetacao em pixel art: fica de pe virado para a camera (billboard so no eixo Y),
// balanca no vento pelo topo com a base presa, e rajadas atravessam o campo em ondas.
shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha;

uniform sampler2D textura : source_color, filter_nearest, repeat_disable;
uniform float forca_vento = 0.05;
uniform float velocidade_vento = 1.6;
uniform float forca_rajada = 0.09;
uniform vec2 direcao_rajada = vec2(0.11, 0.04);
uniform float velocidade_rajada = 1.1;
uniform float brilho_rajada = 0.12;
// brilho proprio (algas e cogumelos da caverna): acende so os pixels claros
uniform float brilho_emissao = 0.0;
uniform vec4 cor_emissao : source_color = vec4(0.4, 1.0, 0.95, 1.0);

varying float rajada;

void vertex() {
	vec2 base = MODEL_MATRIX[3].xz;
	float fase = base.x * 0.7 + base.y * 1.3;
	float peso = 1.0 - UV.y; // 0 na base, 1 no topo
	float onda = sin(dot(base, direcao_rajada) * 6.2832 * 0.25 - TIME * velocidade_rajada);
	rajada = smoothstep(0.35, 1.0, onda);
	float balanco = sin(TIME * velocidade_vento + fase) * forca_vento + rajada * forca_rajada;
	VERTEX.x += balanco * peso * peso / max(length(MODEL_MATRIX[0].xyz), 0.001);

	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		vec4(normalize(cross(vec3(0.0, 1.0, 0.0), INV_VIEW_MATRIX[2].xyz)), 0.0),
		vec4(0.0, 1.0, 0.0, 0.0),
		vec4(normalize(cross(INV_VIEW_MATRIX[0].xyz, vec3(0.0, 1.0, 0.0))), 0.0),
		MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(
		vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
		vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0),
		vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0),
		vec4(0.0, 0.0, 0.0, 1.0));
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}

void fragment() {
	vec4 c = texture(textura, UV);
	ALBEDO = c.rgb * (1.0 + rajada * brilho_rajada * (1.0 - UV.y));
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	if (brilho_emissao > 0.0) {
		float claro = smoothstep(0.45, 0.8, max(c.r, max(c.g, c.b)));
		EMISSION = c.rgb * cor_emissao.rgb * brilho_emissao * (0.25 + claro);
	}
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
