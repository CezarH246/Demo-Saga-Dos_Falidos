shader_type spatial;
// Chão da arena: grama com ruído e uma trilha de terra que serpenteia.
render_mode diffuse_lambert, specular_disabled;

uniform vec3 grama_escura : source_color = vec3(0.10, 0.27, 0.07);
uniform vec3 grama_clara : source_color = vec3(0.26, 0.44, 0.11);
uniform vec3 terra_escura : source_color = vec3(0.33, 0.23, 0.12);
uniform vec3 terra_clara : source_color = vec3(0.47, 0.35, 0.20);

varying vec3 wpos;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
			   mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	vec2 p = wpos.xz;
	float n = vnoise(p * 0.8) * 0.55 + vnoise(p * 3.5) * 0.3 + vnoise(p * 14.0) * 0.15;
	vec3 grama = mix(grama_escura, grama_clara, n);
	grama *= 0.88 + 0.22 * step(0.82, hash(floor(p * 26.0)));
	float caminho = 0.9 + sin(p.x * 0.33) * 0.8 + vnoise(p * 0.6) * 0.6;
	float d = abs(p.y - caminho) + vnoise(p * 3.0) * 0.45;
	float t = smoothstep(2.3, 1.5, d);
	vec3 terra = mix(terra_escura, terra_clara, vnoise(p * 9.0));
	terra *= 0.9 + 0.2 * step(0.85, hash(floor(p * 22.0)));
	ALBEDO = mix(grama, terra, t);
	ROUGHNESS = 1.0;
}
