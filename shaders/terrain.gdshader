shader_type spatial;
// The island, painted in the same soft toy look as everything else (see toy.gdshaderinc):
// grass on flat ground, rock on the slopes, darker and wet near the water.
// The photo textures are only read very blurred, as soft blotches that vary the painted colors.
// Textures are projected from the world (no UVs needed), so it works on CSG shapes.
// Textures: Poly Haven (CC0), see CREDITS.md.

uniform sampler2D rock_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D rock_arm : filter_linear_mipmap, repeat_enable;
uniform sampler2D grass_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D grass_arm : filter_linear_mipmap, repeat_enable;
uniform float rock_scale = 0.33;   // texture repeats per meter
uniform float grass_scale = 0.22;
uniform float detail_texels = 24.0;  // how much of the textures' pattern stays (texels per texture)
uniform vec3 rock_light : source_color = vec3(0.52, 0.49, 0.45);
uniform vec3 rock_dark : source_color = vec3(0.36, 0.34, 0.33);
uniform vec3 grass_light : source_color = vec3(0.38, 0.50, 0.20);
uniform vec3 grass_dark : source_color = vec3(0.25, 0.37, 0.15);
uniform vec3 grass_dry : source_color = vec3(0.44, 0.47, 0.21);
uniform vec3 wet_tint : source_color = vec3(0.45, 0.48, 0.52);
uniform float grass_height = 2.0;  // no grass below this height
uniform float water_level = 0.6;   // the rock looks wet below this height

varying vec3 world_pos;
varying vec3 world_normal;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

float soft_lod(sampler2D tex) {
	return max(log2(float(textureSize(tex, 0).x) / detail_texels), 0.0);
}

float luma(vec3 c) {
	return dot(c, vec3(0.2126, 0.7152, 0.0722));
}

float triplanar_luma(sampler2D tex, vec3 p, vec3 w) {
	float lod = soft_lod(tex);
	return luma(textureLod(tex, p.zy, lod).rgb) * w.x + luma(textureLod(tex, p.xz, lod).rgb) * w.y
		+ luma(textureLod(tex, p.xy, lod).rgb) * w.z;
}

void fragment() {
	vec3 w = pow(abs(world_normal), vec3(4.0));
	w /= (w.x + w.y + w.z);
	// Soft blotches of light and dark, taken from the blurred photos.
	float rock_v = smoothstep(0.18, 0.42, triplanar_luma(rock_albedo, world_pos * rock_scale, w));
	vec3 rock = mix(rock_dark, rock_light, rock_v);
	float grass_v = smoothstep(0.12, 0.32, luma(textureLod(grass_albedo, world_pos.xz * grass_scale, soft_lod(grass_albedo)).rgb));
	vec3 grass = mix(grass_dark, grass_light, grass_v);
	// Big drier patches, so wide lawns aren't one flat color.
	float dry = luma(textureLod(grass_albedo, world_pos.xz * 0.035 + vec2(0.37, 0.61), soft_lod(grass_albedo) + 1.0).rgb);
	grass = mix(grass, grass_dry, smoothstep(0.2, 0.3, dry) * 0.6);

	// Grass grows on flat ground up top, with a soft wavy edge.
	float edge_noise = textureLod(rock_arm, world_pos.xz * 0.08, soft_lod(rock_arm)).g;
	float top = smoothstep(0.7, 0.9, world_normal.y)
		* smoothstep(grass_height - 0.3, grass_height + 0.1, world_pos.y + edge_noise * 0.8);
	vec3 albedo = mix(rock, grass, top);

	// Spray from the waves keeps the low rocks darker and a little shiny.
	float wet = 1.0 - smoothstep(water_level - 0.4, water_level + 1.6, world_pos.y);
	albedo = mix(albedo, albedo * wet_tint * 1.2, wet);

	ALBEDO = albedo;
	ROUGHNESS = mix(0.85, 0.45, wet);
	SPECULAR = 0.4;
	RIM = 0.2;
	RIM_TINT = 0.5;
}
