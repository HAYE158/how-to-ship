shader_type spatial;
render_mode cull_disabled;
uniform float phase;
uniform float level;
uniform vec3 centre;
varying float tip;
varying float merge;

// Each instance starts at a ground sample. Its custom vector reaches the rim at rest.
void vertex() {
	float seed = INSTANCE_CUSTOM.w;
	float u = clamp((phase-.13-.16*seed)/.53,0.,1.);
	float wobble = sin(18.*u+seed*TAU);
	// Measure above each bead's own ground sample, including the curved part of its flight.
	vec3 path = INSTANCE_CUSTOM.xyz+vec3(0.,level-.16,0.);
	float altitude = path.y*u*u+.26*sin(PI*u);
	float pull = smoothstep(1.85,2.25,altitude)*(1.-smoothstep(.80,.93,u));
	float rebound = sin(PI*smoothstep(.8,.98,u));
	merge = smoothstep(.90,1.,u);
	float diameter = (.103+.038*sin(float(INSTANCE_ID)*1.9))*smoothstep(0.,.12,u)*(1.-merge);
	float stretch = .54+.46*smoothstep(.0,.22,u)+pull*(2.48+.36*wobble)-.48*rebound;
	float spread = inversesqrt(stretch)+.26*pull+.72*merge;
	tip = clamp(VERTEX.y+.5,0.,1.);
	// The leading end rounds up while the trailing end necks down and bends.
	float width = mix(1.,.14+1.06*smoothstep(.03,.75,tip),pull);
	vec3 axis = normalize(vec3(MODEL_MATRIX[3].x-centre.x,0.,MODEL_MATRIX[3].z-centre.z));
	vec3 sideways = cross(axis,vec3(0.,1.,0.));
	VERTEX.xz *= spread*width;
	VERTEX.y *= stretch;
	VERTEX += sideways*(1.-tip)*(1.-tip)*pull*wobble*.5;
	VERTEX *= diameter;
	VERTEX.xz += path.xz*u*u+sin(PI*u)*sideways.xz*(.21+.23*seed);
	VERTEX.y += altitude;
	NORMAL = normalize(NORMAL/vec3(spread,stretch,spread));
}

void fragment() {
	float rim = pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),2.);
	float shine = pow(max(0.,dot(NORMAL,normalize(vec3(-.42,.6,.67)))),14.);
	vec3 aqua = mix(vec3(.012,.29,.63),vec3(.085,.81,.98),tip);
	ALBEDO = mix(aqua,vec3(.79,1.,1.),clamp(rim+.62*shine+merge,0.,1.));
	EMISSION = ALBEDO*(.32+.52*rim)+vec3(.52,.91,1.)*(shine+merge);
	ROUGHNESS = .16;
}
