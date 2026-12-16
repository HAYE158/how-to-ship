shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled;
uniform sampler2D grain : repeat_enable, filter_linear;
uniform vec3 warm : source_color = vec3(0.94,0.79,0.57);
uniform vec3 cool : source_color = vec3(0.62,0.43,0.33);
void vertex(){
	vec3 up = vec3(0.,1.,0.);
	vec3 right = normalize(INV_VIEW_MATRIX[0].xyz);
	vec3 front = normalize(cross(right,up));
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(right*length(MODEL_MATRIX[0].xyz),0.),vec4(up*length(MODEL_MATRIX[1].xyz),0.),vec4(front,0.),MODEL_MATRIX[3]);
}
void fragment(){
	vec2 q = UV*2.-1.;
	vec2 seed = MODEL_MATRIX[3].xz*.187;
	float a = texture(grain,UV*.53+seed+TIME*vec2(.038,.071)).r;
	float b = texture(grain,UV*.81+seed+TIME*vec2(-.045,.09)).g;
	float l = length(q)+.46*(a-.5)+.21*(b-.5);
	float dens = (1.-smoothstep(.42,1.,l))*(.58+.42*b);
	ALBEDO = mix(warm,cool,clamp(.78*UV.y+.23*a,0.,1.));
	ALPHA = dens*smoothstep(.12,1.34,-VERTEX.z);
}
