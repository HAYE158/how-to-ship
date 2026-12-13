shader_type spatial;
render_mode cull_disabled, depth_draw_never, specular_schlick_ggx;

uniform sampler2D grain : repeat_enable, filter_linear_mipmap_anisotropic;
uniform bool fall = false;
uniform bool impact = false;
varying vec3 p;
varying float phase;

void vertex() {
	p = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	phase = max(0., (9.622-p.y)*.0998);
	if (fall) {
		VERTEX.z += .092*phase*sin(4.3*p.x+TIME*6.1+1.5*p.y);
		VERTEX.x += .073*phase*cos(p.y*1.24+TIME*7.);
	} else {
		VERTEX.y += .012*sin(p.x*4.+p.z*2.7-TIME*4.4);
	}
}

void fragment() {
	float t = TIME;
	float down = sqrt(phase);
	float v = fall ? 8.*down : p.z;
	vec2 uv = vec2(p.x, v);
	float rate = fall ? 5.94 : 1.49;
	vec2 current = uv - vec2(0.,t*rate);
	float fine = texture(grain,current*vec2(.48,.085)).g;
	float wash = texture(grain,current*vec2(.189,.044)+vec2(.1,-t*.105)).r;
	float dash = texture(grain,current*vec2(.17,.02)).b;
	float crest = smoothstep(.61,.77,.5*wash+.32*fine+.18*dash);
	float curl = texture(grain,uv*.24+vec2(-.082,.037)*t).g;
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
	NORMAL = normalize(NORMAL+vec3(fine-.5,0.,curl-.5)*.24);
	ROUGHNESS = .22+.22*fine;
	SPECULAR = .28;
	vec3 milky = vec3(.7,.919,.925);
	vec3 water = mix(vec3(.012,.16,.212),vec3(.059,.584,.537),wash*.7+curl*.3);
	float foam = crest*.75;
	float opacity = .69;
	if (fall) {
		float strands = smoothstep(.41,.71,.64*fine+.3*wash+.14*dash);
		foam = clamp(.19+.74*strands+phase*.18+crest*.13,.0,.98);
		opacity = .59+.39*foam;
	} else if (impact) {
		float radius = length((p.xz-vec2(-30.4,3.36))*vec2(.72,1.));
		float r = radius+.51*(curl-.5);
		float wave = sin(11.*r-6.*TIME);
		foam = clamp(1.18-.34*r+.68*(fine-.5)+.28*wave,.0,1.);
		opacity = (1.-smoothstep(1.,3.59,r))*foam;
	} else {
		float y = -p.z;
		float w = (1.43+.18*sin(.55*y))*(1.-smoothstep(35.,36.7,y))+4.58*smoothstep(15.,25.,y)*(1.-smoothstep(31.,37.,y));
		float edge = abs(p.x+30.4-.44*sin((y-2.)*.24));
		float fringe = smoothstep(-.31,.05,edge-w+.24*(fine-.5));
		foam = max(foam*mix(.13,.68,smoothstep(-25.,-16.,v)),fringe*.8+smoothstep(-3.3,-2.,v)*.37);
		water *= .67+.33*curl;
		opacity += foam*.24;
	}
	ALBEDO = mix(water,milky,foam);
	EMISSION = .24*ALBEDO+vec3(.009,.072,.089)*(.52+curl);
	ALPHA = opacity;
}
