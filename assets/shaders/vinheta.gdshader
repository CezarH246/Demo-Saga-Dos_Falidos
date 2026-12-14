shader_type canvas_item;
// Escurece as bordas da tela (vinheta). Fica entre o mundo 3D e o HUD.

uniform float forca : hint_range(0.0, 1.0) = 0.6;
uniform vec3 cor : source_color = vec3(0.02, 0.03, 0.08);

void fragment() {
	vec2 uv = UV - vec2(0.5);
	float d = dot(uv, uv);
	COLOR = vec4(cor, smoothstep(0.16, 0.6, d) * forca);
}
