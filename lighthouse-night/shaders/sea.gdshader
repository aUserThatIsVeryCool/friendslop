shader_type spatial;
// Stormy sea. The wave formula matches scripts/ocean.gd, so floating props line up.

uniform vec4 deep_color : source_color = vec4(0.015, 0.05, 0.09, 1.0);
uniform vec4 crest_color : source_color = vec4(0.06, 0.17, 0.24, 1.0);
uniform vec4 foam_color : source_color = vec4(0.75, 0.82, 0.88, 1.0);
uniform float storm = 0.0;
// Set every frame by weather.gd from Ocean.time(), so all players see the same waves.
uniform float sea_time = 0.0;

varying float wave_h;

float wave(vec2 p, float t) {
	return sin(p.x * 0.35 + t * 1.3) * 0.5 + sin(p.y * 0.27 - t * 1.1) * 0.35 + sin((p.x + p.y) * 0.6 + t * 2.1) * 0.15;
}

void vertex() {
	vec2 p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	float t = sea_time;
	float amp = 0.35 + storm * 0.65;
	wave_h = wave(p, t);
	VERTEX.y += wave_h * amp;
	float e = 0.4;
	float dx = (wave(p + vec2(e, 0.0), t) - wave(p - vec2(e, 0.0), t)) * amp / (2.0 * e);
	float dz = (wave(p + vec2(0.0, e), t) - wave(p - vec2(0.0, e), t)) * amp / (2.0 * e);
	NORMAL = normalize(vec3(-dx, 1.0, -dz));
}

void fragment() {
	float f = clamp(wave_h * 0.5 + 0.5, 0.0, 1.0);
	vec3 col = mix(deep_color.rgb, crest_color.rgb, f);
	float foam = smoothstep(0.82, 1.0, f) * (0.25 + storm * 0.5);
	ALBEDO = mix(col, foam_color.rgb, foam);
	ROUGHNESS = 0.12;
	SPECULAR = 0.7;
}
