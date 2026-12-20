shader_type spatial;
render_mode specular_disabled;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform float height = 0.;
uniform float deposit = 0.;
varying vec3 local_grit;
varying float local_height;
varying float slope;
void vertex(){
	// Bind flecks to the shell. World projection makes them slide when the claws move.
	local_grit = VERTEX * vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	local_height = (MODEL_MATRIX * vec4(VERTEX,1.)).y-height;
	slope = normalize(MODEL_NORMAL_MATRIX * NORMAL).y;
	VERTEX += NORMAL * .007;
}
void fragment(){
	vec2 st = local_grit.xz + vec2(local_grit.y*.59,local_grit.y);
	vec3 field = texture(grain,st*.61).rgb;
	float sand = texture(grain,st*5.3).b;
	vec3 seed = fract(floor(local_grit * 150.) * vec3(.1031,.1030,.0973));
	seed += dot(seed,seed.yzx+33.33);
	float speck = fract((seed.x+seed.y)*seed.z);
	float clump = field.g*.28 + .37*sand + .35*speck;
	float coverage = .145+.34*(1.-smoothstep(.92,1.86,local_height))+.12*slope;
	if (deposit < .01 || slope < -.21 || local_height>1.88 || clump < .94 - deposit*coverage) discard;
	ALBEDO = mix(vec3(.38,.215,.083),vec3(.92,.73,.428),.46*sand+.54*speck);
	ROUGHNESS = .99;
}
