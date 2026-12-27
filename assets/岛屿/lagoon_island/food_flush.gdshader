shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled;

uniform float strength : hint_range(0.0, 1.0) = 0.0;
uniform bool skin_atlas = false;

// The head wraps around the first tile of Dockhand's paint atlas.
// Use skin UVs so the ink follows the animated face, including its back seam.
float streaks(vec2 uv) {
	float u = (uv.x - 0.013672) / 0.30599;
	float column = u * 28.0 + 0.5;
	float index = floor(column);
	float variation = cos(index * 2.243995); // ten waves around the seam
	float end = 0.26 + 0.059 * variation + 0.012 * sin(TIME * 3.0 + index * 1.570796);
	float taper = 1.0 - smoothstep(0.14, end, uv.y);
	float width = 0.15 * taper + 0.045;
	float distance_x = abs(fract(column) - 0.5);
	float edge = clamp(fwidth(column) * 0.5, 0.01, 0.18);
	float line = 1.0 - smoothstep(width - edge, width + edge, distance_x);
	// Leave the eyes and mouth clear.
	float temples = smoothstep(0.066, 0.096, abs(u - 0.5));
	return line * temples * smoothstep(0.07, 0.12, uv.y) * (1.0 - smoothstep(end - 0.025, end, uv.y));
}

void fragment() {
	bool head = skin_atlas && UV.x < 0.33333 && UV.y < 0.5;
	float ink = head ? streaks(UV) : 0.0;
	float flush = head ? 1.0 - smoothstep(0.19, 0.48, UV.y) : 0.0;
	ALBEDO = mix(vec3(0.235, 0.035, 0.43), vec3(0.006, 0.002, 0.012), ink);
	ALPHA = strength * mix((skin_atlas ? 0.43 : 0.32) + 0.29 * flush, 0.98, ink);
}
