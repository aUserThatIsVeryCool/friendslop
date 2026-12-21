// The "toy" look that everything in the world shares, so it matches the plush keepers:
// soft painted colors instead of photo detail (the original texture, very blurred: big color areas
// stay, grain, rust and scratches go), a matte finish and a soft rim of light on the edges.
// scripts/toy_style.gd puts this on every photo-textured material when it enters the game.

uniform vec4 albedo : source_color = vec4(1.0);
uniform sampler2D albedo_texture : source_color, filter_linear_mipmap, repeat_enable;
uniform bool use_texture = false;
uniform bool use_vertex_color = false;
uniform vec3 uv_scale = vec3(1.0);
uniform vec3 uv_offset = vec3(0.0);
uniform bool triplanar = false;
uniform bool world_triplanar = false;
uniform float triplanar_sharpness = 1.0;
// The texture is read at two sizes, as if it were only this many texels across: the soft one
// gives the color areas, the detail one adds a faint pattern (planks, tiles) on top.
uniform float soft_texels = 32.0;
uniform float detail_texels = 256.0;
uniform float detail_strength = 0.4;
// How strongly the colors differ from the texture's average (lower = flatter, like paint).
uniform float contrast = 1.0;
uniform float saturation = 1.12;
uniform float roughness : hint_range(0.0, 1.0) = 0.8;
uniform float metallic : hint_range(0.0, 1.0) = 0.0;
uniform vec3 emission : source_color = vec3(0.0);
uniform float emission_energy = 0.0;
uniform float rim = 0.35;
uniform float alpha_scissor = 0.5;

varying vec3 tri_pos;
varying vec3 tri_weights;

void vertex() {
	if (triplanar) {
		vec3 n = NORMAL;
		tri_pos = VERTEX;
		if (world_triplanar) {
			tri_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
			n = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
		}
		tri_pos = tri_pos * uv_scale + uv_offset;
		tri_pos *= vec3(1.0, -1.0, 1.0);
		tri_weights = pow(abs(normalize(n)), vec3(triplanar_sharpness));
		tri_weights /= max(dot(tri_weights, vec3(1.0)), 0.0001);
	} else {
		UV = UV * uv_scale.xy + uv_offset.xy;
	}
}

float lod_for(float texels) {
	float size = float(max(textureSize(albedo_texture, 0).x, 1));
	return max(log2(size / texels), 0.0);
}

vec4 soft_texture(vec2 uv) {
	vec4 soft = textureLod(albedo_texture, uv, lod_for(soft_texels));
	vec4 detail = textureLod(albedo_texture, uv, lod_for(detail_texels));
	vec4 c = soft + (detail - soft) * detail_strength;
#ifdef TOY_CUTOUT
	c.a = texture(albedo_texture, uv).a;  // keep crisp cut-out shapes
#endif
	return c;
}

void fragment() {
	vec4 base = albedo;
	if (use_texture) {
		vec4 tex;
		if (triplanar) {
			tex = soft_texture(tri_pos.xy) * tri_weights.z + soft_texture(tri_pos.xz) * tri_weights.y
				+ soft_texture(tri_pos.zy * vec2(-1.0, 1.0)) * tri_weights.x;
		} else {
			tex = soft_texture(UV);
		}
		vec3 average = textureLod(albedo_texture, vec2(0.5), 20.0).rgb;
		tex.rgb = max(average + (tex.rgb - average) * contrast, vec3(0.0));
		base *= tex;
	}
	if (use_vertex_color) {
		base *= COLOR;
	}
	// Paint: a little more color, and no muddy blacks.
	float luma = dot(base.rgb, vec3(0.2126, 0.7152, 0.0722));
	vec3 painted = max(mix(vec3(luma), base.rgb, saturation), vec3(0.0));
	ALBEDO = painted;
	ROUGHNESS = roughness;
	METALLIC = metallic;
	SPECULAR = 0.45;
	RIM = rim;
	RIM_TINT = 0.5;
	EMISSION = emission * emission_energy;
#ifdef TOY_CUTOUT
	ALPHA = base.a;
	ALPHA_SCISSOR_THRESHOLD = alpha_scissor;
#endif
}
