// Card de vegetacao em pixel art: fica de pe virado para a camera (billboard so no eixo Y),
// balanca no vento pelo topo com a base presa, e cada copia tem um ritmo diferente.
shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha;

uniform sampler2D textura : source_color, filter_nearest, repeat_disable;
uniform float forca_vento = 0.05;
uniform float velocidade_vento = 1.6;

void vertex() {
	float fase = MODEL_MATRIX[3].x * 0.7 + MODEL_MATRIX[3].z * 1.3;
	float peso = 1.0 - UV.y; // 0 na base, 1 no topo
	VERTEX.x += sin(TIME * velocidade_vento + fase) * forca_vento * peso * peso;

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
	ALBEDO = c.rgb;
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
