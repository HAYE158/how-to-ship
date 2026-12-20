shader_type spatial;
render_mode unshaded, cull_back, blend_mix, depth_draw_never;
uniform float phase = 0.;
uniform bool returning = false;
uniform bool sand = false;
varying vec4 tint;

void vertex(){
	// One ballistic trajectory per drop. Stretch along its velocity, not world Y.
	vec4 k = INSTANCE_CUSTOM;
	float a = k.x*6.283185;
	float life = (returning?.65:.72)*sqrt(.29+.71*k.z);
	float age = clamp((phase-k.y*(sand?.066:.14))/life,0.,1.);
	vec3 dir = vec3(cos(a),0.,sin(a));
	float peak = (sand?2.16:(returning?2.54:4.9))*(.21+.79*k.z);
	float span = (sand?3.41:(returning?4.65:3.82))*(.23+.77*k.w);
	float h = 4.*age*(1.-age)*peak;
	vec3 pos = dir*((sand?1.35:.96)+.57*k.y+span*age) + vec3(0.,h,0.);
	vec3 tangent = normalize(dir*span+vec3(0.,4.*peak*(1.-2.*age),0.));
	float r = (.011+.033*pow(k.y,3.)+.014*k.w)*(1.-.64*age)*(sand?.62:1.);
	vec3 p = VERTEX*r;
	p += tangent*dot(p,tangent)*(1.5+2.6*abs(1.-2.*age));
	VERTEX = pos+p;
	vec3 hue = sand ? mix(vec3(.33,.143,.036),vec3(1.,.89,.51),k.w) : mix(vec3(.08,.69,.85),vec3(.97,1.,1.),k.w);
	tint = vec4(hue,
		smoothstep(0.,.08,age)*(1.-smoothstep(.78,1.,age)));
}
void fragment(){
	ALBEDO = tint.rgb;
	ALPHA = tint.a*.93;
}
