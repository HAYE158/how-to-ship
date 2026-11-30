shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, shadows_disabled;

uniform float variation = 0.0;
uniform float strength : hint_range(0.0, 1.0) = 1.0;

float hash_cell(vec2 p) {
	return fract(sin(dot(p, vec2(42.58, 78.23))) * 37813.7);
}

float noise_field(vec2 p) {
	vec2 i = floor(p);
	vec2 u = fract(p);
	u = u * u * (3.0 - 2.0 * u);
	return mix(mix(hash_cell(i), hash_cell(i + vec2(1, 0)), u.x),
		mix(hash_cell(i + vec2(0, 1)), hash_cell(i + vec2(1, 1)), u.x), u.y);
}

void fragment() {
	float h = 1.0 - UV.y;
	float t = TIME * 2.9 + variation;
	float flow = noise_field(vec2(UV.x * 7.0 + variation, h * 4.4 - t));
	float tongues = noise_field(vec2(UV.x * 10.0 - variation, h * 2.5 - t * 1.31));
	float sway = (noise_field(vec2(variation + h * 2.6, t * 0.83 - h * 1.7)) - 0.5) * h * 0.84;
	float width = mix(0.42, 0.023, pow(h, 0.80)) * (0.85 + 0.36 * flow);
	float x = abs(UV.x - 0.5 - sway);
	float edge = width - x + (flow - 0.50) * 0.37 * h;
	float lick = 0.64 + 0.34 * tongues - 0.09 * cos(UV.x * 24.0 + t);
	float mask = smoothstep(-0.027, 0.045, edge) * (1.0 - smoothstep(lick, lick + 0.09, h));
	float core = smoothstep(0.04, 0.23, edge) * (1.0 - smoothstep(0.13, 0.70, h));
	float heat = smoothstep(0.02, 0.13, edge) * (0.72 + 0.28 * flow);
	vec3 color = mix(vec3(0.99, 0.13, 0.019), vec3(1.0, 0.57, 0.063), heat);
	color = mix(color, vec3(1.0, 0.89, 0.49), core);
	ALBEDO = color * (1.0 + core * 0.28);
	ALPHA = mask * strength * smoothstep(0.0, 0.055, h);
}
