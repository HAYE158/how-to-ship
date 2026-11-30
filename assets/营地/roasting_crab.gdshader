shader_type spatial;

uniform sampler2D shell_texture : source_color, filter_linear_mipmap;
uniform float browning : hint_range(0.0, 1.0) = 0.0;
uniform float char_amount : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec3 shell = texture(shell_texture, UV).rgb;
	float mottling = sin(UV.x * 168.0 + sin(UV.y * 62.0) * 1.7) * cos(UV.y * 112.0);
	vec3 roasted = shell * vec3(0.83, 0.53, 0.27) + vec3(0.15, 0.042, 0.012);
	roasted *= 0.88 + 0.12 * smoothstep(-0.55, 0.32, mottling);
	vec3 cooked = mix(shell, roasted, browning);
	ALBEDO = mix(cooked, cooked * vec3(0.52, 0.43, 0.40), char_amount * (0.70 + 0.30 * mottling));
	ROUGHNESS = mix(0.73, 0.93, char_amount);
}
