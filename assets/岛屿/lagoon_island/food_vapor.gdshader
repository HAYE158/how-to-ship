shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec3 dark_tint = vec3(.16,.033,.29);
uniform vec3 light_tint = vec3(.72,.26,.98);
void fragment() {
	vec2 p = UV*2.-1.;
	float t = TIME*2.2;
	float r = length(p)+.07*sin(9.*p.x+t)*cos(7.*p.y-t)+.045*sin(11.*p.y-2.*t);
	vec3 dark = dark_tint;
	vec3 light = light_tint;
	ALBEDO = mix(dark,light,clamp(.72-.54*r-.5*p.y,0.,1.));
	ALPHA = .82*(1.-smoothstep(.29,.98,r));
}
