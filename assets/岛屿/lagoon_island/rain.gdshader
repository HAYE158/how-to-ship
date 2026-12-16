shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform float strength;
varying vec3 world;
float rand1(float i) { return fract(sin(i)*4721.57); }
void vertex(){
	float i=float(INSTANCE_ID)+1.;
	vec3 seed=vec3(rand1(i*.97),rand1(i*3.13),rand1(i*6.1));
	vec3 span=vec3(29.,16.,29.);
	vec3 drift=vec3(2.3,-17.,.64)*TIME;
	vec3 off=mod(span*seed+drift-CAMERA_POSITION_WORLD,span)-span*.5;
	world=CAMERA_POSITION_WORLD+off+vec3(-.128,1.,-.037)*VERTEX.y+INV_VIEW_MATRIX[0].xyz*VERTEX.x;
	POSITION=PROJECTION_MATRIX*VIEW_MATRIX*vec4(world,1.);
}
void fragment(){
	if (abs(world.x-20.45)<2.19 && abs(world.z+17.23)<2.33 && world.y<4.84) discard;
	if (abs(world.x+30.)<11. && world.z<-9. && world.z>-53. && world.y<18.) discard;
	float d=distance(world,CAMERA_POSITION_WORLD);
	ALBEDO=vec3(.69,.89,1.);
	ALPHA=strength*.43*(1.-abs(UV.x*2.-1.))*UV.y*smoothstep(.61,2.6,d)*(1.-smoothstep(9.,14.,d));
}
