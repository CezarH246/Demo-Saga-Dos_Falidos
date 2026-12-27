// HUD: retrato pintado recortado em circulo, borda de aquarela borrada; cinza e desbotado quando caido.
shader_type canvas_item;

uniform float caido : hint_range(0.0, 1.0) = 0.0;
uniform float raio = 0.47;
uniform vec4 tom : source_color = vec4(1.0);

varying vec4 mod_cor;
void vertex() { mod_cor = COLOR; }   // modulate do no, sem a textura

void fragment() {
	vec4 c = texture(TEXTURE, UV) * mod_cor;   // respeita o modulate (transparencia do card)
	float d = distance(UV, vec2(0.5));
	float a = 1.0 - smoothstep(raio - 0.03, raio, d);
	float cinza = dot(c.rgb, vec3(0.3, 0.59, 0.11));
	c.rgb = mix(c.rgb, vec3(cinza) * vec3(1.0, 0.95, 0.85), caido);
	c.rgb = mix(c.rgb, vec3(0.92, 0.88, 0.8), caido * 0.35);
	COLOR = vec4(c.rgb * tom.rgb, c.a * a * tom.a);
}
