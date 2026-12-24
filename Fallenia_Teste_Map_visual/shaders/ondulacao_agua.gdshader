// Anel de onda se abrindo na agua: um quad deitado, o anel cresce e some em loop.
// fase desencontra cada onda; periodo controla a frequencia.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

uniform vec4 cor : source_color = vec4(0.55, 0.85, 1.0, 1.0);
uniform float intensidade = 0.5;
uniform float periodo = 3.0;
uniform float fase = 0.0;
uniform float aneis = 2.0;
uniform float progresso = -1.0; // >= 0: onda unica controlada por script (0 a 1)

void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float t = progresso >= 0.0 ? progresso : fract(TIME / periodo + fase);
	float a = 0.0;
	for (float i = 0.0; i < aneis; i += 1.0) {
		float ti = t - i * 0.18;
		if (ti <= 0.0) continue;
		float raio = ti;
		float anel = 1.0 - smoothstep(0.0, 0.05, abs(r - raio));
		a += anel * (1.0 - ti) * (1.0 - i * 0.35);
	}
	a *= 1.0 - smoothstep(0.92, 1.0, r);
	ALBEDO = cor.rgb * a * intensidade;
	ALPHA = 1.0;
}
