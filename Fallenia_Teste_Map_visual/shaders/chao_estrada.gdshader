// Chao da batalha: grama + estrada de terra + chao de agulhas perto da floresta.
// A borda da estrada e da floresta usa ruido para nao ficar reta.
shader_type spatial;

uniform sampler2D tex_grama : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_terra : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_agulhas : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ruido : repeat_enable;

uniform float metros_grama = 4.0;    // tamanho de uma repeticao da textura, em metros
uniform float metros_terra = 6.0;
uniform float metros_agulhas = 5.0;
uniform float meia_largura_estrada = 3.0;
uniform float suavidade_estrada = 1.4;
uniform float inicio_floresta = 24.0; // distancia para tras (eixo -Z) onde comeca o chao de agulhas
uniform vec3 tom_grama : source_color = vec3(0.85, 0.9, 0.78);
uniform vec3 tom_terra : source_color = vec3(0.82, 0.8, 0.76);

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wpos.xz;
	float n1 = texture(ruido, p * 0.035).r;
	float n2 = texture(ruido, p * 0.17 + vec2(0.37, 0.71)).r;

	vec3 grama = texture(tex_grama, p / metros_grama).rgb * tom_grama;
	vec3 terra = texture(tex_terra, p / metros_terra).rgb * tom_terra;
	vec3 agulhas = texture(tex_agulhas, p / metros_agulhas).rgb;

	float dist_estrada = abs(p.y + (n1 - 0.5) * 2.4) + (n2 - 0.5) * 1.1;
	float estrada = 1.0 - smoothstep(meia_largura_estrada - suavidade_estrada, meia_largura_estrada + suavidade_estrada, dist_estrada);
	float floresta = smoothstep(inicio_floresta, inicio_floresta + 5.0, -p.y + (n1 - 0.5) * 8.0);

	vec3 cor = mix(grama, agulhas, floresta * 0.9);
	cor = mix(cor, terra, estrada);
	ALBEDO = cor;
	ROUGHNESS = 0.95;
	SPECULAR = 0.1;
}
