shader_type spatial;
render_mode cull_disabled;
void vertex(){
	float tail=1.-smoothstep(-.49,.02,VERTEX.x);
	VERTEX.z+=.116*tail*sin(11.*TIME+VERTEX.x*8.+MODEL_MATRIX[3].x);
}
void fragment(){
	ALBEDO=COLOR.rgb;
	ROUGHNESS=.34;
	EMISSION=COLOR.rgb*vec3(.46,1.65,1.79)*(.66+.72*COLOR.g);
}
