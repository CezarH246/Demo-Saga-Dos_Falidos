// Chao do porao escavado (textura exclusiva). Duas amostras da mesma textura,
// em escalas e giros diferentes, misturadas por ruido: some a repeticao.
shader_type spatial;
render_mode diffuse_burley;

uniform sampler2D tex_chao : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D ruido : filter_linear, repeat_enable;
uniform vec3 tom = vec3(1.3, 1.22, 1.15);
uniform float escala = 0.2;          // 1 repeticao a cada 5 m
uniform float z_parede = -9.5;       // escurece perto da parede do fundo

varying vec3 pw;
void vertex() { pw = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	vec2 p = pw.xz;
	vec2 q = mat2(vec2(0.0, 1.0), vec2(-1.0, 0.0)) * p;   // giro de 90 graus
	vec3 a = texture(tex_chao, p * escala).rgb;
	vec3 b = texture(tex_chao, q * escala * 0.71 + vec2(0.37, 0.61)).rgb;
	float n = texture(ruido, p * 0.045).r;
	float m = smoothstep(0.38, 0.62, n);
	vec3 c = mix(a, b, m) * tom;
	// variacao larga de tom (manchas de terra mais clara/escura)
	float n2 = texture(ruido, p * 0.012 + 0.5).r;
	c *= mix(0.88, 1.1, n2);
	float borda = smoothstep(z_parede + 5.0, z_parede, p.y) * 0.4 + smoothstep(13.0, 22.0, abs(p.x)) * 0.35;
	c *= 1.0 - borda;
	ALBEDO = c;
	ROUGHNESS = 0.92;
}
