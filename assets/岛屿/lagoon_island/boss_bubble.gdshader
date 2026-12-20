shader_type spatial;
render_mode unshaded, cull_back, blend_mix, depth_draw_never;
void fragment(){
	vec3 n = normalize(NORMAL);
	float rim = pow(1.-max(0.,dot(n,VIEW)),1.36);
	float spark = smoothstep(.91,.987,dot(n,normalize(vec3(-.42,.53,.74))));
	float gleam = smoothstep(.95,.995,dot(n,normalize(vec3(.47,-.51,.71))));
	float light = clamp(.19+rim*1.7+spark+.52*gleam+.19*n.y,0.,1.);
	ALBEDO = mix(vec3(.016,.36,.57),vec3(.82,1.,.95),light);
	ALPHA = clamp(.27+rim*1.7+.86*spark+.35*gleam,.0,.99);
}

