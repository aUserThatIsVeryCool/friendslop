shader_type spatial;
// Classic red and white lighthouse stripes, based on height in the world.

uniform vec4 color_a : source_color = vec4(0.93, 0.92, 0.88, 1.0);
uniform vec4 color_b : source_color = vec4(0.72, 0.12, 0.1, 1.0);
uniform float stripe_height = 2.2;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float band = mod(floor(world_pos.y / stripe_height), 2.0);
	ALBEDO = mix(color_a.rgb, color_b.rgb, band);
	ROUGHNESS = 0.7;
}
