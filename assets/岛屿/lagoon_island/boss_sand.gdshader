shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_disabled;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform float raised = 0.0;
varying vec3 site;
varying float ridge;
void vertex() {
	ridge = UV.x;
	VERTEX.y += UV.y * raised - 0.045;
	site = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
}
void fragment() {
	if (UV.y * (1. + raised) < .035) discard;
	vec2 uv = site.xz + site.y*.19;
	vec3 drift = texture(grain, uv * .36).rgb;
	float grit = texture(grain, uv * 4.7).b;
	float ripple = sin(56. * ridge + drift.g * 7. + site.y * 6.);
	float fine = (grit-.5)*.53 + (drift.b-.5)*.23 + ripple*.024;
	float dry = smoothstep(.07,.74,site.y + drift.g*.14);
	vec3 ochre = mix(vec3(.34,.207,.101),vec3(.73,.516,.287),dry);
	ALBEDO = ochre * (1. + fine + .1*drift.r) * (.76+.24*smoothstep(.12,.5,ridge));
	ROUGHNESS = .95;
}
