shader_type spatial;
// The lighthouse beam: a glowing cone that fades with distance and at its edges.

render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 beam_color : source_color = vec4(1.0, 0.86, 0.55, 1.0);
uniform float intensity = 0.4;
uniform float beam_length = 45.0;

varying float along;

void vertex() {
	// 1 at the lamp, 0 at the far end.
	along = clamp(VERTEX.y / beam_length + 0.5, 0.0, 1.0);
}

void fragment() {
	float edge = pow(abs(dot(normalize(NORMAL), normalize(VIEW))), 1.5);
	ALBEDO = beam_color.rgb;
	// Fade in over the first few meters, so the beam starts outside the glass
	// (and doesn't blind the keepers in the lamp room).
	float distance_from_lamp = (1.0 - along) * beam_length;
	ALPHA = clamp(intensity * along * along * edge * smoothstep(1.5, 4.5, distance_from_lamp), 0.0, 1.0);
}
