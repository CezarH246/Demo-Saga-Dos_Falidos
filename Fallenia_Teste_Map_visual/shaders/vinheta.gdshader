shader_type canvas_item;
// Vinheta suave nas bordas da tela (estilo HD-2D): escurece e esfria os cantos.
uniform float intensidade : hint_range(0.0, 1.0) = 0.42;
uniform float raio : hint_range(0.1, 1.5) = 1.05;
uniform float suavidade : hint_range(0.05, 1.0) = 0.6;
uniform vec3 cor : source_color = vec3(0.05, 0.04, 0.1);

void fragment() {
	vec2 uv = SCREEN_UV - 0.5;
	uv.x *= SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x * 0.6;
	float d = length(uv) * 1.6;
	float v = smoothstep(raio - suavidade, raio, d);
	COLOR = vec4(cor, v * intensidade);
}
