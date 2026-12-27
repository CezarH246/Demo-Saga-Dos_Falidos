// Camada de fundo pintada (ceu, montanhas, colinas, nevoa, nuvens).
// Sem luz e sem a neblina da cena: a perspectiva atmosferica e controlada aqui (nevoa_mistura).
// rolar_uv move a textura (ceu); deriva_x move o quad inteiro e da a volta (nuvens soltas).
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;

uniform sampler2D textura : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 tom : source_color = vec4(1.0);
uniform vec3 nevoa_cor : source_color = vec3(0.78, 0.84, 0.88);
uniform float nevoa_mistura = 0.0;
uniform vec2 repetir = vec2(1.0, 1.0);
uniform vec2 rolar_uv = vec2(0.0);
uniform float deriva_x = 0.0;
uniform float faixa_x = 600.0;
uniform float opacidade = 1.0;
uniform float fade_base = 0.0; // some suavemente na base (0 = sem fade)

void vertex() {
	if (deriva_x != 0.0) {
		float d = mod(TIME * deriva_x + MODEL_MATRIX[3].x + faixa_x * 0.5, faixa_x) - faixa_x * 0.5;
		VERTEX.x += (d - MODEL_MATRIX[3].x) / max(length(MODEL_MATRIX[0].xyz), 0.001);
	}
}

void fragment() {
	vec4 c = texture(textura, UV * repetir + TIME * rolar_uv) * tom;
	c.rgb = mix(c.rgb, nevoa_cor, nevoa_mistura);
	float a = c.a * opacidade;
	if (fade_base > 0.0) a *= smoothstep(1.0, 1.0 - fade_base, UV.y);
	ALBEDO = c.rgb;
	ALPHA = a;
}
