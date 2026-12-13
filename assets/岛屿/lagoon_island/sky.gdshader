shader_type sky;
render_mode use_half_res_pass;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;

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
	} else {
		COLOR = HALF_RES_COLOR.rgb;
	}
}
