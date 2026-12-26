// HUD: revela uma textura pintada aos poucos (barras de aquarela, icones que enchem, rolo do limite).
// A borda do preenchimento e irregular, como tinta molhada avancando no papel.
shader_type canvas_item;

uniform float preenchido : hint_range(0.0, 1.0) = 1.0;
uniform bool vertical = false;          // false: da esquerda para a direita; true: de baixo para cima
uniform float irregular = 0.035;
uniform float brilho = 0.0;             // pulso quando cheio
uniform vec4 lavado : source_color = vec4(1.0);

float ruido(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float suave(vec2 p) {
	vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(ruido(i), ruido(i + vec2(1, 0)), f.x), mix(ruido(i + vec2(0, 1)), ruido(i + vec2(1, 1)), f.x), f.y);
}
varying vec4 mod_cor;
void vertex() { mod_cor = COLOR; }   // modulate do no, sem a textura

void fragment() {
	vec4 c = texture(TEXTURE, UV) * mod_cor;   // respeita o modulate (transparencia do card)
	float t = vertical ? 1.0 - UV.y : UV.x;
	float o = vertical ? UV.x : UV.y;
	float borda = preenchido + (suave(vec2(o * 9.0, TIME * 0.6)) - 0.5) * irregular * 2.0;
	float m = 1.0 - smoothstep(borda - 0.012, borda + 0.004, t);
	if (preenchido <= 0.001) m = 0.0;
	if (preenchido >= 0.999) m = 1.0;
	c.rgb += c.rgb * brilho * (0.5 + 0.5 * sin(TIME * 3.0));
	COLOR = vec4(c.rgb, c.a * m) * lavado;
}
