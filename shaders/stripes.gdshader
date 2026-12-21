shader_type spatial;
// Classic red and white lighthouse stripes, based on height in the world, painted over a plaster
// texture (Poly Haven, CC0) that is read very blurred, like the toy look (toy.gdshaderinc).

uniform vec4 color_a : source_color = vec4(0.93, 0.92, 0.88, 1.0);
uniform vec4 color_b : source_color = vec4(0.72, 0.12, 0.1, 1.0);
uniform float stripe_height = 2.2;
uniform float stripe_offset = 0.0;  // height where the first (white) band starts
uniform sampler2D plaster_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D plaster_arm : filter_linear_mipmap, repeat_enable;
uniform float texture_scale = 0.45;  // texture repeats per meter

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// Wrap the texture around the round tower (about 3.2 m radius).
	vec2 uv = vec2(atan(world_pos.z, world_pos.x) * 3.2, world_pos.y) * texture_scale;
	float lod = max(log2(float(textureSize(plaster_albedo, 0).x) / 24.0), 0.0);
	vec3 plaster = textureLod(plaster_albedo, uv, lod).rgb;
	float shade = clamp(0.92 + (dot(plaster, vec3(0.333)) - 0.65) * 0.6, 0.8, 1.05);
	float band = mod(floor((world_pos.y - stripe_offset) / stripe_height), 2.0);
	ALBEDO = mix(color_a.rgb, color_b.rgb, band) * shade;
	ROUGHNESS = 0.8;
	SPECULAR = 0.45;
	RIM = 0.35;
	RIM_TINT = 0.5;
}
