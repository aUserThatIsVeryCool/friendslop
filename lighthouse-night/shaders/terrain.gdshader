shader_type spatial;
// The island: grass on flat ground, rock on the slopes, darker and wet near the water.
// Textures are projected from the world (no UVs needed), so it works on CSG shapes.
// Textures: Poly Haven (CC0), see CREDITS.md.

uniform sampler2D rock_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_arm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_arm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float rock_scale = 0.33;   // texture repeats per meter
uniform float grass_scale = 0.22;
uniform vec3 rock_tint : source_color = vec3(1.0);
uniform vec3 grass_tint : source_color = vec3(0.85, 0.9, 0.8);
uniform float grass_height = 2.0;  // no grass below this height
uniform float water_level = 0.6;   // the rock looks wet below this height

varying vec3 world_pos;
varying vec3 world_normal;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

vec3 triplanar(sampler2D tex, vec3 p, vec3 w) {
	return texture(tex, p.zy).rgb * w.x + texture(tex, p.xz).rgb * w.y + texture(tex, p.xy).rgb * w.z;
}

void fragment() {
	vec3 w = pow(abs(world_normal), vec3(4.0));
	w /= (w.x + w.y + w.z);
	vec3 rp = world_pos * rock_scale;
	vec3 rock = triplanar(rock_albedo, rp, w) * rock_tint;
	vec3 rock_orm = triplanar(rock_arm, rp, w);
	vec2 gp = world_pos.xz * grass_scale;
	vec3 grass = texture(grass_albedo, gp).rgb * grass_tint;
	vec3 grass_orm = texture(grass_arm, gp).rgb;

	// Grass grows on flat ground up top, with a ragged edge.
	float edge_noise = texture(rock_arm, world_pos.xz * 0.08).g;
	float top = smoothstep(0.7, 0.92, world_normal.y) * smoothstep(grass_height - 0.4, grass_height + 0.2, world_pos.y + edge_noise * 0.6);
	vec3 albedo = mix(rock, grass, top);
	float roughness = mix(rock_orm.g, grass_orm.g, top);
	float ao = mix(rock_orm.r, grass_orm.r, top);

	// Spray from the waves keeps the low rocks dark and shiny.
	float wet = 1.0 - smoothstep(water_level - 0.4, water_level + 1.6, world_pos.y);
	albedo *= mix(1.0, 0.55, wet);
	roughness = mix(roughness, 0.18, wet);

	ALBEDO = albedo;
	ROUGHNESS = roughness;
	AO = ao;
	AO_LIGHT_AFFECT = 0.6;
}
