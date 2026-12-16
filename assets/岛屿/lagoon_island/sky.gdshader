shader_type sky;
render_mode use_half_res_pass;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform float night;
uniform float storm;
uniform float dusk;

void sky() {
	if (AT_HALF_RES_PASS) {
		float h = max(0.0,EYEDIR.y);
		vec2 plane = EYEDIR.xz / (h+.071);
		vec2 uv = plane * vec2(.091,.114) + vec2(.0013,.00055)*TIME;
		vec3 overcast = texture(grain,uv).rgb;
		vec2 wisp = texture(grain,uv*2.7+overcast.r*.044).rg;
		float c = overcast.r*.63+.19*overcast.g+.12*wisp.x+.06*wisp.y;
		float crest = texture(grain,uv+vec2(.009,-.013)).r;
		float clouds = smoothstep(.517,.54,c)*smoothstep(.013,.116,h);
		float rim = smoothstep(.16,.48,overcast.r-crest+.19*wisp.r);
		vec3 fluff = mix(vec3(.49,.698,.86),vec3(1.28,1.21,1.067),smoothstep(.51,.711,c+rim*.17));
		fluff += vec3(.21,.13,.051)*rim;
		vec3 sky = mix(vec3(.62,.898,.982),vec3(.023,.28,.675),pow(smoothstep(.0,.43,h),.47));
		float sun = max(.0,dot(EYEDIR,normalize(vec3(-.55,.66,.52))));
		COLOR = mix(sky,fluff,clouds*.93) + vec3(.57,.385,.16)*pow(sun,16.0);
		vec3 sunset = mix(vec3(1.45,.52,.22),vec3(.22,.16,.46),smoothstep(.0,.51,h));
		COLOR = mix(COLOR,sunset+clouds*vec3(.25,.16,.13),dusk*.9);
		COLOR = mix(COLOR,mix(vec3(.195,.289,.34),vec3(.48,.59,.64),c),storm);
		vec3 moonlight = mix(vec3(.081,.161,.252),vec3(.008,.016,.072),smoothstep(.0,.38,h));
		float moon = max(dot(EYEDIR,normalize(vec3(.23,.35,1.))),0.);
		vec2 cell = uv*125.;
		float stars = step(.978,fract(sin(dot(floor(cell),vec2(35.81,71.7)))*725.34));
		stars *= (1.-smoothstep(.01,.105,length(fract(cell)-.5)))*smoothstep(.05,.35,h);
		moonlight += vec3(.45,.72,1.)*(stars+1.8*smoothstep(.9984,.9989,moon)+.19*pow(moon,98.));
		COLOR = mix(COLOR,moonlight+clouds*vec3(.027,.041,.052),night);
	} else {
		COLOR = HALF_RES_COLOR.rgb;
	}
}
