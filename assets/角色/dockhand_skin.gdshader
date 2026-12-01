shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec4 skin_color : source_color = vec4(0.97, 0.97, 0.97, 1.0);
uniform sampler2D skin_paint : source_color, hint_default_transparent, filter_linear, repeat_disable;

float smile_ink(vec2 uv) {
	// The head's forward (-Z) patch is centered at U = 1/6 in the skin atlas.
	vec2 face = (uv - vec2(0.166667, 0.206)) * vec2(4.4, 0.98);
	vec2 eye = vec2(abs(face.x) - 0.061, face.y + 0.046);
	float eyes = (length(eye / vec2(0.017, 0.023)) - 1.0) * 0.017;
	float smile_x = clamp(face.x, -0.073, 0.073);
	float curve = smile_x / 0.073;
	float mouth_y = 0.045 - 0.040 * curve * curve;
	float mouth = length(face - vec2(smile_x, mouth_y)) - 0.009;
	float stroke = min(eyes, mouth);
	float edge = max(fwidth(stroke) * 0.75, 0.001);
	return 1.0 - smoothstep(-edge, edge, stroke);
}

void fragment() {
	vec4 paint = texture(skin_paint, UV);
	vec3 face = mix(skin_color.rgb, vec3(0.025, 0.032, 0.045), smile_ink(UV));
	ALBEDO = mix(face, paint.rgb, paint.a);
	ROUGHNESS = 0.83;
	SPECULAR = 0.26;
}
