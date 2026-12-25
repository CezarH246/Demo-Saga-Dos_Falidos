shader_type canvas_item;
// Escurece de leve a faixa de baixo e os cantos inferiores para fechar o quadro.
uniform vec3 cor : source_color = vec3(0.07, 0.035, 0.025);
uniform float forca_baixo = 0.42;
uniform float forca_lados = 0.28;

void fragment() {
	float b = smoothstep(0.6, 1.0, UV.y) * forca_baixo;
	float l = smoothstep(0.32, 0.0, min(UV.x, 1.0 - UV.x)) * forca_lados * smoothstep(0.15, 1.0, UV.y);
	COLOR = vec4(cor, clamp(b + l, 0.0, 0.85));
}
