// Godot Plush material by Tibo (gtibo), MIT license (see ../LICENSE.md).
// Lighthouse Night adds "body_tint": recolors the blue fabric for each player.
shader_type spatial;

uniform sampler2D albedo_texture : source_color, repeat_disable;
uniform sampler2D normal_texture : hint_normal, repeat_disable;
uniform vec2 uv_offset = vec2(0.0);
uniform vec3 body_tint : source_color = vec3(0.094, 0.6, 1.0);
uniform float tint_amount : hint_range(0.0, 1.0) = 0.0;

float fresnel(float amount, vec3 normal, vec3 view)
{
	return pow((1.0 - clamp(dot(normalize(normal), normalize(view)), 0.0, 1.0 )), amount);
}

void fragment() {
	vec3 base = texture(albedo_texture, UV + uv_offset).rgb;
	// How "fabric blue" this pixel is (white eyes, black pupils and the dark mouth stay as they are).
	float blueness = clamp((base.b - max(base.r, base.g * 0.75)) * 2.0, 0.0, 1.0);
	// Keep the shading of the texture: the plush blue has a luminance of about 0.30 (linear).
	float shade = dot(base, vec3(0.2126, 0.7152, 0.0722)) / 0.30;
	ALBEDO = mix(base, body_tint * shade, blueness * tint_amount);
	NORMAL_MAP = texture(normal_texture, UV + uv_offset).xyz;
	EMISSION = mix(vec3(1.0), ALBEDO, 0.75) * clamp(smoothstep(0.6, 0.7, fresnel(1.0, NORMAL, VIEW)) * NORMAL.y, 0.0, 1.0) * 2.0;
	ROUGHNESS = 0.7;
	SPECULAR = 0.8;
}
