shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform float progress : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	float radius = length(UV - vec2(0.5)) * 2.0;
	float outer = 1.0 - smoothstep(0.014, 0.053, abs(radius - mix(0.10, 0.95, progress)));
	float inner = 1.0 - smoothstep(0.01, 0.035, abs(radius - mix(0.04, 0.63, progress)));
	ALBEDO = vec3(0.78, 0.99, 0.95);
	ALPHA = (outer * 0.66 + inner * 0.40) * (1.0 - progress);
}
