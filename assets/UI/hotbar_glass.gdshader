shader_type canvas_item;
render_mode unshaded;

uniform sampler2D backdrop : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform vec2 slot_size = vec2(88.0, 84.0);
uniform float selected = 0.0;

float rounded_rect(vec2 p, vec2 half_size, float radius) {
	vec2 d = abs(p) - half_size + radius;
	return length(max(d, vec2(0.0))) + min(max(d.x, d.y), 0.0) - radius;
}

vec3 glass_sample(vec2 uv, float lod) {
	return textureLod(backdrop, clamp(uv, vec2(0.001), vec2(0.999)), lod).rgb;
}

void fragment() {
	vec2 p = (UV - 0.5) * slot_size;
	vec2 half_size = slot_size * 0.5 - vec2(2.0);
	float radius = 17.0;
	float distance_to_edge = rounded_rect(p, half_size, radius);
	float coverage = 1.0 - smoothstep(-0.75, 0.65, distance_to_edge);
	float depth = max(-distance_to_edge, 0.0);
	vec2 normal = normalize(vec2(
		rounded_rect(p + vec2(0.5, 0.0), half_size, radius)
			- rounded_rect(p - vec2(0.5, 0.0), half_size, radius),
		rounded_rect(p + vec2(0.0, 0.5), half_size, radius)
			- rounded_rect(p - vec2(0.0, 0.5), half_size, radius)
	) + vec2(0.0001));
	float bevel = 1.0 - smoothstep(0.0, 12.0, depth);
	vec2 focus = SCREEN_UV - normal * SCREEN_PIXEL_SIZE * (0.8 + 9.0 * bevel * bevel);
	float blur = mix(2.55, 0.75, bevel);
	vec3 refracted = glass_sample(focus, blur);
	vec2 dispersion = normal * SCREEN_PIXEL_SIZE * bevel * 0.9;
	refracted.r = glass_sample(focus + dispersion, blur).r;
	refracted.b = glass_sample(focus - dispersion, blur).b;

	vec3 neutral = vec3(0.067, 0.122, 0.155);
	vec3 active = vec3(0.055, 0.235, 0.232);
	vec3 glass = mix(refracted, mix(neutral, active, selected), 0.53 - bevel * 0.21);
	float rim = 1.0 - smoothstep(0.45, 1.45, depth);
	float upper_light = pow(max(dot(normal, normalize(vec2(-0.46, -0.89))), 0.0), 2.0);
	float top_glint = (1.0 - smoothstep(0.01, 0.53, UV.y)) * (0.25 + 0.75 * upper_light);
	float lower_glint = pow(max(normal.y, 0.0), 3.0);
	glass = mix(glass, vec3(0.91, 0.98, 1.0), rim * (0.22 + 0.56 * upper_light));
	glass += vec3(0.51, 0.78, 0.90) * top_glint * exp(-depth * 0.27) * 0.20;
	glass += mix(vec3(0.45, 0.58, 0.73), vec3(0.34, 1.0, 0.82), selected)
			* lower_glint * exp(-depth * 0.24) * (0.16 + selected * 0.29);
	float active_rim = selected * rim * (0.27 + 0.15 * sin(TIME * 2.2 - UV.x * 2.6));
	glass = mix(glass, vec3(0.56, 1.0, 0.88), active_rim);
	float shadow = (1.0 - coverage) * (1.0 - smoothstep(0.0, 2.8, distance_to_edge)) * 0.37;
	float opacity = clamp(coverage + shadow, 0.0, 1.0);
	COLOR = vec4(glass * coverage / max(opacity, 0.001), opacity);
}
