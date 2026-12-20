shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform sampler2D depth_map : hint_depth_texture, filter_nearest, repeat_disable;
uniform float elapsed = 0.;
varying vec4 sample_data;
varying float opacity;

void vertex(){
	// Three bands: a fast ground skirt, a rolling wall and late suspended fines.
	vec4 k = INSTANCE_CUSTOM;
	float a = k.x * 6.283185;
	float seed = k.y;
	float high = k.z;
	float foam = k.w;
	float delay = .02*seed + high*high*.13;
	float duration = (.68+1.07*high)*(.78+.41*seed);
	float t = clamp((elapsed-delay)/duration,0.,1.);
	float expansion = 1.-pow(1.-t,3.1);
	float travel = (.97+1.32*seed)*expansion;
	vec2 facing = normalize(CAMERA_POSITION_WORLD.xz - MODEL_MATRIX[3].xz);
	float front = smoothstep(.61,.99,dot(vec2(cos(a),sin(a)),facing));
	float rise = (.33+1.69*high)*(.6+.76*seed)*sin(2.52*t)*(1.-front*.47);
	float width = (.57+1.22*expansion+.39*seed)*(1.27-.39*high);
	float height = (.45+high*1.28)*(.41+expansion*1.4)*(.74+seed*.48);
	vec3 center = MODEL_MATRIX[3].xyz + vec3(cos(a)*travel,rise+height*.15,sin(a)*travel);
	float turn = (.5-seed)*t*1.52;
	vec2 v = VERTEX.xy*vec2(width,height);
	v = mat2(vec2(cos(turn),sin(turn)),vec2(-sin(turn),cos(turn)))*v;
	vec3 world = center+INV_VIEW_MATRIX[0].xyz*v.x+vec3(0.,v.y,0.);
	VERTEX = world - MODEL_MATRIX[3].xyz;
	float near_camera = smoothstep(.63,2.95,distance(CAMERA_POSITION_WORLD,center));
	float ground_fade = 1.-front*high*.85;
	opacity = smoothstep(.0,.121,t)*(1.-smoothstep(.18,1.,t))*near_camera*ground_fade;
	sample_data = vec4(seed,high,foam,t);
}
void fragment(){
	float seed = sample_data.x;
	float high = sample_data.y;
	float t = sample_data.w;
	vec2 p = UV*2.-1.;
	vec2 drift = vec2(seed*4.13+t*.09,seed*1.74+t*.25);
	float billow = texture(grain,UV*.47+drift).r;
	float swirl = texture(grain,UV*.75-drift*.8).g;
	float grit = texture(grain,UV*2.27+drift).b;
	float plume = length(p)+.58*(billow-.5)+.36*(swirl-.5)+.079*(grit-.5);
	float depth = textureLod(depth_map,SCREEN_UV,0.).r;
	vec4 ground = INV_PROJECTION_MATRIX * vec4(SCREEN_UV*2.-1.,depth,1.);
	float soften = smoothstep(.0,.36,VERTEX.z-ground.z/ground.w);
	float mass = (1.-smoothstep(.19,.97,plume))*soften;
	float luma = clamp(.62*(1.-UV.y)+.5*billow+.15*swirl-.13,0.,1.);
	vec3 sand = mix(vec3(.43,.216,.089),vec3(1.,.848,.55),luma);
	vec3 mist = mix(vec3(.09,.49,.56),vec3(.87,.99,1.),luma);
	ALBEDO = mix(sand,mist,sample_data.z);
	ALPHA = opacity*mass*(.99-.43*high)*(.65+.46*swirl);
}
