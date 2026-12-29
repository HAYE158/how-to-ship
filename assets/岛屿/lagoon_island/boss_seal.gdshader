shader_type spatial;
render_mode cull_disabled, unshaded;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform float base_y;
uniform float phase;
uniform bool offshore = false;
uniform float level;
uniform float after;

void vertex(){
	float a = TAU*UV.x;
	float wave = .13*sin(8.*a-16.*phase)+.069*cos(13.*a+21.*phase);
	float arc = sin(PI*UV.y);
	float swell = smoothstep(.16,.66,phase);
	float airborne = smoothstep(.0,1.3,level);
	float crest = .45+.11*sin(17.*a+phase*8.);
	float burst = pow(max(0.,sin(23.*a)+.48*cos(39.*a)),2.);
	float surge = sin(PI*pow(after,.69))*(.48+.46*burst);
	VERTEX.y = mix(VERTEX.y,base_y,airborne)+level
		+ airborne*(wave+arc*crest*swell)
		+ (1.-airborne)*max(0.,arc)*(.055+surge);
}

void fragment(){
	float u = 1.-abs(UV.y-1.);
	vec2 st = vec2(UV.x*8.,u);
	vec3 n = texture(grain,st*vec2(.5,.62)-phase*vec2(.67,.38)).rgb;
	float edge = abs(u*2.-1.);
	float ridges = sin(22.*u+6.*n.g+phase*16.);
	float foam = smoothstep(.72,.96,edge+.38*(n.r-.5)+.09*ridges);
	float glint = smoothstep(.59,.74,n.b+.085*ridges);
	vec3 col = mix(vec3(.008,.103,.38),vec3(.01,.75,.93),clamp(n.g+.15*ridges,0.,1.));
	col += glint*vec3(.14,.33,.31);
	float join = pow(max(0.,cos(18.*TAU*UV.x+2.7*n.r-25.*phase)),6.);
	col += vec3(.23,.48,.51)*join*smoothstep(.54,.68,phase)*(1.-smoothstep(.78,.87,phase));
	float spray = step(1.,phase)*smoothstep(.26,.63,n.r+.2*ridges);
	ALBEDO = mix(col,vec3(.81,1.12,1.23),max(foam,spray));
	ALPHA = (.83+.15*foam)*(offshore ? smoothstep(.35,1.15,level) : smoothstep(.26,.44,phase))*(1.-smoothstep(.2,1.,after))
		*smoothstep(.35,1.3,length(VERTEX));
}
