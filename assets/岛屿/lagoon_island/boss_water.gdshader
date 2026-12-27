shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform float progress = 0.;
uniform bool blade = false;
varying float crest;
void vertex(){
	float a = UV.x * 6.283185;
	float wave = sin(4.*a - 8.*progress) + .62*sin(7.*a + 11.*progress);
	VERTEX.y += wave*(blade ? .045 : .17);
	crest = wave;
}
void fragment(){
	vec2 drift = vec2(progress*.53,progress*.26);
	vec3 noise = texture(grain,UV*vec2(2.8,.8)-drift).rgb;
	float band = sin(27.*UV.y + noise.g*5.+progress*18.+crest);
	float white = smoothstep(.68,1.,UV.y+noise.g*.23)
		+ 1.-smoothstep(.0,.12,UV.y + (noise.r-.5)*.14);
	vec3 deep = vec3(.018,.136,.37);
	vec3 bright = vec3(.036,.735,.78);
	float alpha = clamp(.62+white*.3+band*.1,.42,.98);
	if (blade) {
		// A ground-hugging wall: darker core, foam only on the crest and the foot.
		white = clamp(smoothstep(.80,.98,UV.y+noise.g*.14)
			+ 1.-smoothstep(.0,.07,UV.y + (noise.r-.5)*.08),0.,1.);
		deep = vec3(.010,.070,.27);
		bright = vec3(.020,.360,.66);
		alpha = clamp(.88+white*.12,.88,1.);
	}
	vec3 body = mix(deep,bright,clamp(noise.r + .17*band,0.,1.));
	ALBEDO = mix(body,vec3(.74,1.,.98),clamp(white,0.,1.));
	EMISSION = ALBEDO*.39;
	ALPHA = alpha;
	ROUGHNESS = .29;
}
