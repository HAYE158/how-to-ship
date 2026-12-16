shader_type spatial;
render_mode cull_disabled, depth_draw_never, specular_schlick_ggx;

uniform sampler2D grain : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D field : repeat_disable, filter_linear;
uniform float darkness;
uniform bool fall = false;
uniform bool impact = false;
varying vec3 p;
varying float phase;

void vertex() {
	p = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	phase = max(0., (9.622-p.y)*.0998);
	if (fall) {
		VERTEX.z += .092*phase*sin(4.3*p.x+TIME*6.1+1.5*p.y);
		VERTEX.x += .102*phase*cos(p.y*1.24+TIME*7.+p.x*2.3);
		VERTEX.x += UV.x*.046*sin(p.y*2.6+TIME*8.+p.x*6.)*UV.y;
	} else if (impact) {
		vec2 q = (p.xz-vec2(-30.4,3.36))/vec2(10.8,9.36)+vec2(.51667,.51923);
		VERTEX.y += textureLod(field,q,0.).r+.044*sin(10.*length(p.xz-vec2(-30.4,3.36))-TIME*5.);
	} else {
		VERTEX.y += .012*sin(p.x*4.+p.z*2.7-TIME*4.4);
	}
}

void fragment() {
	float t = TIME;

	float v = fall ? 8.*UV.y : p.z;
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
		float ribbons = texture(grain,vec2(p.x*.39,p.y*.085+TIME*.51)).r;
		float strands = smoothstep(.43,.72,.53*fine+.22*wash+.25*ribbons);
		float lace = texture(grain,vec2(p.x*.88+.035*wash,UV.y*.86-t*.61)).g;
		float jet = smoothstep(.47,.76,lace*.62+fine*.38);
		float rim = pow(1.-abs(dot(NORMAL,VIEW)),2.);
		float drop = smoothstep(.22,1.,phase);
		foam = clamp(.043+.63*strands+.1*rim+.22*drop+.46*jet+.21*(1.-smoothstep(.0,.18,UV.y)),.0,1.);
		opacity = (.54+.41*foam+.06*rim)*(1.-smoothstep(.69,1.12,abs(UV.x))*smoothstep(.12,.47,UV.y)*.72);
		water = mix(vec3(.009,.227,.28),vec3(.076,.68,.65),.33*wash+.48*ribbons);
		if (phase>.28 && fine+.12*ribbons<.21*phase) { discard; }
	} else if (impact) {
		float radius = length((p.xz-vec2(-30.4,3.36))*vec2(.72,1.));
		float r = radius+.51*(curl-.5);
		float wave = sin(11.*r-6.*TIME);
		vec4 cell = texture(field,(p.xz-vec2(-30.4,3.36))/vec2(10.8,9.36)+vec2(.51667,.51923));
		foam = clamp(1.19-.32*r+.7*(fine-.5)+.21*wave+cell.w*.6,.0,1.);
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
	if (!fall && !impact) {
		float calm = 1.-smoothstep(-24.,-14.,p.z);
		vec3 quiet = mix(vec3(.022,.203,.238),vec3(.054,.355,.349),wash);
		ALBEDO = mix(ALBEDO,mix(quiet,milky,foam*.64),calm);
		EMISSION = mix(EMISSION,.16*ALBEDO+vec3(.006,.047,.056),calm);
		NORMAL = normalize(mix(NORMAL,mat3(VIEW_MATRIX)*vec3(.03*(fine-.5),1.,.04*(curl-.5)),calm));
		ROUGHNESS = mix(ROUGHNESS,.43,calm);
		SPECULAR = mix(SPECULAR,.14,calm);
	}
	EMISSION *= 1.-(fall?.49:.76)*darkness;
	ALPHA = opacity;
}
