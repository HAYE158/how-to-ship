shader_type spatial;
render_mode blend_mix, cull_back, diffuse_burley, specular_disabled;

// Non-particle volumetric-looking rolling dust lobe shader (Work Order 07 §03).
// Uses seamless 3D object-space harmonics so spheres never tear at UV seams.
uniform sampler2D grain : repeat_enable, filter_linear;
uniform vec3 warm_top : source_color = vec3(0.95, 0.85, 0.68);
uniform vec3 dust_belly : source_color = vec3(0.68, 0.56, 0.43);

float lobe_noise(vec3 p, float seed, float t) {
	float a = sin(p.x * 4.3 + seed + t * 1.1) * cos(p.z * 3.9 - seed * 0.7 - t * 0.8);
	float b = sin(p.y * 5.1 - seed * 1.3 + t * 0.9) * cos((p.x + p.z) * 3.2 + seed);
	float c = sin((p.x - p.z) * 6.4 + p.y * 4.7 + t * 1.4);
	return a * 0.45 + b * 0.35 + c * 0.20;
}

void vertex() {
	vec3 dir = normalize(VERTEX);
	vec3 world_origin = MODEL_MATRIX[3].xyz;
	float seed = world_origin.x * 1.7 + world_origin.z * 2.3;
	float n = lobe_noise(dir, seed, TIME);
	float rim = 0.45 + 0.55 * clamp(dir.y * 0.5 + 0.5, 0.0, 1.0);
	VERTEX += dir * (n * 0.085 * rim);
}

void fragment() {
	vec3 world_n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float up_light = clamp(world_n.y * 0.5 + 0.5, 0.0, 1.0);
	float n = texture(grain, UV * 1.6 + MODEL_MATRIX[3].xz * 0.23 + TIME * vec2(0.04, 0.03)).r;
	ALBEDO = mix(dust_belly, warm_top, clamp(up_light * 0.80 + n * 0.22, 0.0, 1.0));
	ROUGHNESS = 0.97;
	SPECULAR = 0.0;
	float fresnel = pow(1.0 - abs(dot(NORMAL, VIEW)), 1.45);
	ALPHA = clamp(0.95 + (n - 0.5) * 0.24 - fresnel * 0.30, 0.0, 1.0);
}
