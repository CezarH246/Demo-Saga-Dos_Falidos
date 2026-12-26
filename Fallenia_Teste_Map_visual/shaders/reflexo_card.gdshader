// Reflexo de um card (alga, cristal, coral) na lamina d'agua: deitado sobre a agua, invertido,
// tremendo com a ondulacao e sumindo com a distancia da base.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled;

uniform sampler2D textura : source_color, filter_nearest, repeat_disable;
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
uniform float forca = 0.55;
uniform vec4 tom : source_color = vec4(0.55, 0.85, 1.0, 1.0);

void fragment() {
	vec3 w = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float n = texture(ruido, w.xz * 0.35 + TIME * vec2(0.03, 0.05)).r - 0.5;
	float d = UV.y;                                // 0 na base do card (beira), 1 no topo refletido
	vec2 uv = vec2(UV.x + n * 0.09 * (0.3 + d) + sin(TIME * 2.0 + d * 18.0) * 0.012, 1.0 - UV.y);
	vec4 c = texture(textura, clamp(uv, vec2(0.001), vec2(0.999)));
	float some = (1.0 - smoothstep(0.15, 1.0, d)) * (0.75 + 0.25 * sin(d * 40.0 - TIME * 3.0));
	ALBEDO = c.rgb * tom.rgb * c.a * forca * some;
}
