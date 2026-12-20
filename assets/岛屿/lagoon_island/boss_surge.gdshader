shader_type spatial;
render_mode cull_disabled, blend_mix, depth_draw_never, specular_disabled;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform int layer = 0; // pressure dome, rising core, broken crown, spreading whitewater
uniform float phase = 0.;
uniform float lift = 0.;
uniform bool returning = false;
varying float wave;
varying float fringe;
varying float fade;
varying vec3 local_pos;

void vertex() {
	float a = UV.x * 6.283185;
	float u = UV.y;
	float t = phase;
	vec2 dir = vec2(cos(a),sin(a));
	float s = sin(3.*a+t*3.1)*.29 + cos(7.*a-t*4.)*.18 + sin(15.*a+1.7)*.073;
	float ribs = .5+.5*cos(11.*a+.92*sin(6.*a)+t*1.5);
	float split = pow(ribs, 2.7);
	float froth = sin(33.*a+u*3.+t*7.)*.046 + sin(51.*a-u*6.)*.039;
	float r;
	float y;
	wave = s;
	fringe = ribs;
	fade = 1.;
	if(layer==0){
		// A slight surface heave accelerates into a rounded crest under the shell.
		float swell = smoothstep(.49,1.,t);
		r = (.94+1.23*swell+.19*s)*u;
		y = (.11+.68*swell + .064*sin(t*38.+u*8.))*(1.-u*u) + .09*s*u-.068;
		fade = smoothstep(.06,.47,t);
	} else if(layer==1){
		float widen = smoothstep(.43,.84,t);
		float base = 1.54 + s*.47 + sin(a*18.+u*9.+t*6.)*.075;
		float waist = .53*sin(3.14159*u);
		r = base - waist - .35*u + .55*widen + .15*sin(6.*a+u*3.) + .3*u*u;
		y = u*(lift+.16 + (.16*s + .34*split+froth)*u)*(1.-smoothstep(.38,.74,t)) - .12;
		fade = smoothstep(.012,.08,t)*(1.-smoothstep(.52,.78,t));
	} else if(layer==2){
		// The outer wall rises behind the leading drops, curls and tears from its rim.
		float age = clamp((t-.023-.033*s)*(returning?1.23:1.64),0.,1.);
		float height = 4.*age*(1.-age)*(returning?1.52:2.74);
		float arc = .7*u+.3*u*u;
		r = 1.23 + age*(returning?2.24:1.42)+s*.35 + arc*age*(1.44+ribs*.84) + froth;
		y = height*u*(.62+.37*s+.34*split+.075*cos(23.*a+t)+froth)-.09;
		fade = smoothstep(0.,.09,age)*(1.-smoothstep(.57,1.,age));
	} else {
		float age = clamp(t*1.18,0.,1.);
		float spread = (1.-pow(1.-age,2.4))*(returning?4.76:3.85);
		r = .74 + spread + (1.29+.21*s)*(u-.45) + .4*s + froth;
		y = .014+.16*sin(3.14159*u)*(1.-age)+s*.037;
		fade = smoothstep(0.,.05,age)*(1.-smoothstep(.3,1.,age));
	}
	VERTEX = vec3(r*dir.x,y,r*dir.y);
	local_pos = VERTEX;
}

void fragment(){
	float u = UV.y;
	float t = phase;
	vec2 polar = vec2(UV.x*4.,u*.91);
	float n = texture(grain,polar-vec2(.04,t*1.74)).g;
	float n2 = texture(grain,polar*vec2(2.,1.36)+vec2(.1,-t*.84)).r;
	float speck = texture(grain,polar*vec2(6.,4.)-vec2(.0,t*2.35)).b;
	float threads = n*.56+n2*.34+speck*.1;
	float foam = smoothstep(.63,.87,threads+.14*fringe);
	float density = .78;
	float edge = 0.;
	if(layer==0){
		density = .63*(1.-smoothstep(.65,1.,u));
		foam = smoothstep(.58,.72,threads)*.56;
	} else if(layer==3){
		float mist = texture(grain,local_pos.xz*.47+t*.06).g;
		density = smoothstep(.23,.64,mist*.66+.33*n)*(sin(3.14159*u)*.55+.44*pow(abs(sin(3.14159*u*2.)),2.));
		foam = smoothstep(.28,.64,mist)+.08;
		edge = .32;
	} else {
		float lip = u+.16*(n-.5)+.065*(speck-.5);
		edge = smoothstep(.78,.96,lip);
		foam = max(foam,edge);
		float torn = smoothstep(.025,.23,threads+.18*fringe - pow(u,2.)*(.36+t*.33));
		density = (.52+threads*.36+edge*.3)*torn;
		if(layer==1){
			density *= 1.-smoothstep(.53,.74,t+u*.034);
			foam = max(.71*smoothstep(.59,.84,n2+.15*fringe),foam);
		}
		density *= smoothstep(-.09,.13,local_pos.y);
	}
	vec3 deep = vec3(.006,.18,.32);
	vec3 aqua = vec3(.025,.65,.76);
	vec3 base = mix(deep,aqua,clamp(.15+threads*.8+.18*wave,0.,1.));
	vec3 color = mix(base,vec3(.76,.985,1.),clamp(foam,0.,1.));
	ALBEDO = color;
	EMISSION = color*(.29+edge*.38+foam*.15);
	ROUGHNESS = .28;
	ALPHA = clamp(density*fade,0.,.98)*smoothstep(.28,1.55,-VERTEX.z);
}
