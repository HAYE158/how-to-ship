shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never;

uniform float age = 0.0;
void fragment() {
	vec2 delta = UV * 2.0 - 1.0;
	float r = length(delta) + .016*sin(17.*delta.y+TIME*4.)*sin(8.*delta.x);
	float outward = 1.-pow(1.-age,1.65);
	float edge = abs(r-outward);
	float crest = 1.-smoothstep(.003,.048,edge);
	float tail = 1.-smoothstep(.003,.033,abs(r-outward*.66));
	float core = exp(-14.*r-10.*age);
	ALBEDO = vec3(.74,1.2,1.13)+vec3(.48,.19,.04)*tail;
	ALPHA = clamp(crest+.61*tail+core,0.,1.)*(1.-smoothstep(.39,1.,age));
}
