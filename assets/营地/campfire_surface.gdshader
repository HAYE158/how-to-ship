shader_type spatial;

uniform int surface_type = 0; // 0：石头，1：树皮与端面，2：燃烧中的炭床
uniform vec4 base_color : source_color = vec4(0.32, 0.28, 0.25, 1.0);
varying vec3 local_position;
varying vec3 local_normal;

float cell_hash(vec3 p) {
	return fract(sin(dot(p, vec3(47.31, 71.65, 19.52))) * 43758.31);
}

float grain(vec3 p) {
	vec3 i = floor(p);
	vec3 u = fract(p);
	u = u * u * (3.0 - 2.0 * u);
	return mix(
		mix(mix(cell_hash(i), cell_hash(i + vec3(1, 0, 0)), u.x),
			mix(cell_hash(i + vec3(0, 1, 0)), cell_hash(i + vec3(1, 1, 0)), u.x), u.y),
		mix(mix(cell_hash(i + vec3(0, 0, 1)), cell_hash(i + vec3(1, 0, 1)), u.x),
			mix(cell_hash(i + vec3(0, 1, 1)), cell_hash(i + vec3(1, 1, 1)), u.x), u.y), u.z
	);
}

void vertex() {
	local_position = VERTEX;
	local_normal = NORMAL;
}

void fragment() {
	vec3 p = local_position;
	float fine = grain(p * 87.0);
	float broad = grain(p * 24.0);
	ROUGHNESS = 0.92;
	if (surface_type == 1) {
		float bark = grain(p * vec3(81.0, 4.8, 81.0));
		float cracks = smoothstep(0.24, 0.40, bark);
		vec3 wood = base_color.rgb * (0.51 + bark * 0.38 + cracks * 0.25);
		float radius = length(p.xz + vec2(0.012, -0.01));
		float rings = smoothstep(-0.4, 0.55, sin(radius * 318.0 + fine * 0.72));
		vec3 end_grain = mix(vec3(0.22, 0.109, 0.047), vec3(0.52, 0.30, 0.15), rings);
		end_grain *= 1.0 - 0.64 * smoothstep(0.064, 0.093, radius);
		float charring = (1.0 - smoothstep(0.105, 0.36, abs(p.y))) * (0.52 + bark * 0.32);
		ALBEDO = mix(mix(wood, vec3(0.029, 0.020, 0.017), charring),
			end_grain, smoothstep(0.72, 0.94, abs(local_normal.y)));
	} else if (surface_type == 2) {
		float embers = smoothstep(0.57, 0.77, 0.58 * fine + 0.42 * broad);
		float pulse = 0.65 + 0.35 * sin(TIME * 4.2 + broad * 13.7);
		ALBEDO = mix(vec3(0.023, 0.015, 0.012), vec3(0.16, 0.044, 0.012), embers);
		EMISSION = vec3(1.95, 0.25, 0.019) * embers * pulse;
	} else {
		float grit = fine * 0.31 + broad * 0.69;
		float vein = smoothstep(0.50, 0.57, sin(p.y * 97.0 + broad * 7.0));
		ALBEDO = base_color.rgb * (0.67 + grit * 0.47 + vein * 0.1);
	}
}
