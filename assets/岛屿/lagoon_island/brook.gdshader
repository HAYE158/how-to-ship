shader_type spatial;
render_mode cull_disabled, depth_draw_never;
uniform float runoff;
uniform float darkness;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform sampler2D field : repeat_disable, filter_linear;
uniform sampler2D depth_map : hint_depth_texture, filter_nearest, repeat_disable;
varying vec3 p;
varying vec4 flow;
varying float lateral;
varying vec2 field_uv;
void vertex(){
	p=VERTEX;
	float s=clamp((-p.z-8.6)/12.3,0.,1.);
	lateral=p.x-14.56-2.33*s-.48*sin(s*6.283185);
	field_uv=(vec2(9.+5.*lateral,5.*(22.4+p.z))+.5)/vec2(18.,80.);
	flow=textureLod(field,field_uv,0.);
	VERTEX.y+=flow.x+.075*runoff+.014*sin(TIME*5.-p.z*3.);
	p=VERTEX;
}
void fragment(){
	float z=texture(depth_map,SCREEN_UV).r;
	vec4 eye=INV_PROJECTION_MATRIX*vec4(2.*SCREEN_UV-1.,z,1.);
	float depth=max(0.,p.y-(INV_VIEW_MATRIX*vec4(eye.xyz/eye.w,1.)).y);
	vec2 q=vec2(lateral,p.z);
	vec2 speed=vec2(flow.y,flow.z)*.2;
	float t=TIME*.61;
	vec2 a=texture(grain,(q-speed*fract(t))*vec2(.41,.23)-vec2(0.,t*.24)).rg;
	vec2 b=texture(grain,(q-speed*fract(t+.5))*vec2(.41,.23)-vec2(0.,t*.24)).rg;
	vec2 noise=mix(a,b,abs(fract(t)*2.-1.));
	vec2 d=vec2(1./18.,1./80.);
	vec2 slope=flow.xx-vec2(texture(field,field_uv+vec2(d.x,0)).r,texture(field,field_uv+vec2(0,d.y)).r);
	NORMAL=normalize(mat3(VIEW_MATRIX)*vec3(slope.x*3.+(noise.x-.5)*.49,1.,.15+slope.y*3.+(noise.y-.5)*.41));
	float edge=pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),3.);
	float deep=smoothstep(.015,.61,depth);
	vec3 teal=mix(vec3(.047,.61,.487),vec3(.009,.29,.35),deep);
	float shore=1.-smoothstep(.015,.123,depth+.043*(noise.y-.5));
	float froth=clamp(shore*.87+flow.w*1.66+smoothstep(20.4,21.6,-p.z)*.45,0.,1.);
	float crest=texture(grain,q*vec2(.77,.232)-vec2(0.,t*.267)+.1*noise).g;
	float foam=smoothstep(.58,.89,noise.x*.46+crest*.35+froth*.47);
	float glitter=smoothstep(.62,.79,.62*crest+.38*noise.x);
	vec3 tint=mix(teal*(.78+.42*noise.x),vec3(.46,.76,.86),edge*.85);
	tint=mix(tint,vec3(.76,.96,.91),clamp(foam+.35*glitter,0.,1.));
	ALBEDO=tint;
	EMISSION=(tint*.114+vec3(.21,.32,.31)*foam+vec3(.19,.24,.25)*glitter)*(1.-.79*darkness);
	ROUGHNESS=.33+.39*foam;
	SPECULAR=.22;
	ALPHA=(.61+.25*deep+.19*edge+.21*foam)*smoothstep(7.39,9.,-p.z)*(1.-smoothstep(1.02,1.36,abs(lateral)));
}
