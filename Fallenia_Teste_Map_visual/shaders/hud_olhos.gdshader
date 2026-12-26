// HUD (estilo Metaphor): faixa inclinada so com os olhos do heroi.
// Recorte em paralelogramo, pontas escurecidas; cinza quando caido. Ferido nao muda a cor dos olhos (o HP vermelho ja avisa).
shader_type canvas_item;

uniform float inclinacao = 0.07;   // deslocamento do topo, em fracao da largura
uniform float caido : hint_range(0.0, 1.0) = 0.0;
uniform float ferido : hint_range(0.0, 1.0) = 0.0;
uniform vec4 tom : source_color = vec4(1.0);

varying vec4 mod_cor;
void vertex() { mod_cor = COLOR; }

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float esq = inclinacao * (1.0 - UV.y);
	float dir = 1.0 - inclinacao * UV.y;
	float px = fwidth(UV.x) * 1.5;
	float a = smoothstep(esq, esq + px, UV.x) * (1.0 - smoothstep(dir - px, dir, UV.x));
	// pontas escurecidas
	float t = clamp(min(UV.x - esq, dir - UV.x) / 0.06, 0.0, 1.0);
	c.rgb = mix(c.rgb * 0.55, c.rgb, t);
	float cinza = dot(c.rgb, vec3(0.3, 0.59, 0.11));
	c.rgb = mix(c.rgb, vec3(cinza) * vec3(1.0, 0.95, 0.85), caido);
	COLOR = vec4(c.rgb * tom.rgb * mod_cor.rgb, a * tom.a * mod_cor.a);
}
