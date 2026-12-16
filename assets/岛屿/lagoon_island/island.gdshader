shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D grain : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float wetness;
uniform bool is_hedge = false;
uniform vec3 walker_center = vec3(0.,-500.,0.);
varying vec3 point;
varying vec3 local;
varying vec3 w_norm;
varying float seed;

float line_distance(vec2 p, vec2 a, vec2 b) {
	vec2 d = b-a;
	return length(p-a-d*clamp(dot(p-a,d)/dot(d,d),0.0,1.0));
}

void vertex() {
	local = VERTEX;
	point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	w_norm = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	seed = fract(dot(MODEL_MATRIX[3].xz,vec2(.3127,.1411)));
	float kind = UV.x;
	if (kind>1.8 && kind<2.4 && distance(MODEL_MATRIX[3].xz,vec2(30.3,-15.5))<2.95) {
		VERTEX *= 0.;
	}
	float wind = sin(point.x*.36+point.z*.44+TIME*1.92)+.38*sin(point.z*1.1-TIME*2.68);
	if (abs(kind-2.0)<.2 || (kind>6.5 && kind<8.5)) {
		float gust = .59 + .41*sin(TIME*1.1-point.x*.29-point.z*.148);
		float flutter = .26*sin(TIME*5.9+point.z*4.5+point.x*1.92);
		float bend = UV.y*UV.y*(wind+flutter)*gust;
		vec3 sway = vec3(.17, -.021,.055)*bend;
		if (kind>6.5) {
			sway = vec3(.116,.054,.04)*bend;
			if (kind>7.5) {sway.y += .14*wind*gust*(1.0-UV.y);}
		}
		VERTEX += transpose(mat3(MODEL_MATRIX))*sway;
		if (abs(kind-2.125)<.01) {
			float range_to_eye = distance(CAMERA_POSITION_WORLD,MODEL_MATRIX[3].xyz);
			VERTEX *= 1.-smoothstep(36.,50.,range_to_eye);
		}
	}
	if (abs(kind-5.0)<.2) {
		VERTEX.y += .22 * UV.y * sin(TIME*3.7+point.x*1.83);
		VERTEX.z += .09 * UV.y * sin(TIME*4.1+point.x*1.36);
	}
	if (abs(kind-4.0)<.2) {
		VERTEX.y += (.10*sin(TIME*6.5+local.x*8.0)+.09*sin(TIME*10.2+local.z*12.0))*local.y;
		VERTEX.x += .076*sin(TIME*5.4+local.y*1.75)*local.y;
	}
}

void fragment() {
	if (is_hedge) {
		vec3 rel = point - walker_center;
		float range = length(rel * vec3(1.,.58,1.));
		float coverage = mix(.125, 1., smoothstep(.84,1.68,range));
		float dither = fract(52.982 * fract(dot(floor(FRAGCOORD.xy),vec2(.06711,.005837))));
		if (dither > coverage) discard;
	}
	vec2 uv = point.xz+vec2(.31,.72)*point.y;
	vec3 field = texture(grain, uv*.047).rgb;
	vec3 fleck = texture(grain, uv*.46).rgb;
	vec3 col = COLOR.rgb;
	float kind = UV.x;
	float rough = .86;
	float spec = .20;
	vec3 wn = normalize(w_norm);
	vec3 sun = normalize(vec3(-.55,.66,.52));
	vec3 eye = normalize(CAMERA_POSITION_WORLD-point);
	float light_wrap = clamp(dot(wn,sun)*.5+.5,.0,1.);
	float silver = pow(max(dot(-eye,sun),0.0),3.0);
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
	if (abs(kind-1.0)<.2) {
		// Blend vertical projections into the same continuous hillside texture.
		vec3 weight = wn*wn;
		vec3 wall = texture(grain,point.yz*.039).rgb*weight.x
			+ texture(grain,point.xy*.039).rgb*weight.z + field*weight.y;
		field = mix(field,wall,1.-smoothstep(.44,.91,wn.y));
		float grass = smoothstep(-.021,.168,col.g-col.r*.82)*smoothstep(1.15,2.56,point.y+.35*(field.r-.5));
		float beach = 1.0-smoothstep(.07,.42,point.y+field.g*.15);
		vec3 sand = mix(vec3(.61,.39,.183),vec3(.94,.743,.439),field.r);
		vec3 meadow = mix(vec3(.117,.317,.068),vec3(.423,.558,.106),field.r);
		col = mix(col,mix(sand,meadow,grass),.47*smoothstep(-.8,.1,point.y));
		col *= 1.0+(field.g-.5)*.21+(fleck.b-.5)*.28;
		col = mix(col,col*vec3(.67,.62,.60),beach*.72);
		rough = mix(.91,.42,beach);
		float track = min(line_distance(point.xz, vec2(30.0,-12.3),vec2(39.0,-8.7)),
			line_distance(point.xz,vec2(41.0,-5.45),vec2(52.25,7.1))) + (field.g-.5)*1.48;
		col = mix(col,vec3(.66,.421,.211)*(.85+fleck.g*.3),.39*(1.0-smoothstep(.3,1.4,track)));
		float ash = distance(point.xz,vec2(40.5,-7.0))+(field.g-.5)*.61;
		col *= .69+.31*smoothstep(.93,2.66,ash);
		float path = smoothstep(.49,.79,UV.y+(field.g-.5)*.19);
		float hill = distance(point.xz,vec2(-30.4,-30.4));
		float arena = 1.0-smoothstep(9.1,12.4,hill+(field.r-.5)*2.8);
		vec3 turf = mix(vec3(.206,.353,.072),vec3(.522,.632,.144),field.r*.84+fleck.r*.16);
		float wear = 1.0-smoothstep(3.5,9.4,hill+(field.r-.5)*6.1);
		float scuff = smoothstep(.33,.68,field.g*.60+fleck.r*.24+field.r*.16);
		float trail = max(path,(.29+.63*scuff)*wear);
		vec3 earth = mix(vec3(.395,.201,.082),vec3(.793,.538,.252),field.g*.69+fleck.g*.31);
		col = mix(col,turf*(.72+.44*field.g+.17*fleck.g),arena);
		col = mix(col,earth*(.83+.27*fleck.b),trail*.98);
		rough = mix(rough,.79,trail);
		float sweep = sin(TIME*1.1-point.x*.29-point.z*.148);
		col *= 1.+(.11*(field.g-.5)+.042*sweep)*grass*(1.-trail);
		// A continuous bank from wet sand through sandstone to the grassy lip.
		float grade = wn.y+.087*(field.r-.5)+.032*(field.g-.5);
		float bluff = 1.-smoothstep(.49,.89,grade);
		float dry = smoothstep(.06,1.24,point.y+.21*(field.r-.5));
		float strata = sin(point.y*1.74+2.9*field.r+.16*point.z+.067*point.x);
		vec3 rock = mix(vec3(.237,.184,.137),vec3(.522,.432,.304),.25+.55*field.r+.133*strata);
		rock *= .893+.174*field.g+.043*wall.b;
		float moss = smoothstep(.39,.88,grade+.15*(field.r-.45))*smoothstep(1.26,3.72,point.y);
		rock = mix(rock,mix(vec3(.145,.213,.073),vec3(.338,.395,.131),field.r),moss*.9);
		vec3 bank = mix(sand*.82,rock,dry);
		col = mix(col,bank,bluff*smoothstep(-.41,.31,point.y)*(1.-arena));
		col *= .976 + .05*fleck.g;
	} else if (abs(kind-3.0)<.2) {
		vec2 timber_uv = vec2(local.x+local.y*.26, local.z+local.y*.57);
		float stripe = texture(grain,timber_uv*vec2(.116,.83)).g;
		col *= (.84+stripe*.32)*(.9+.19*field.g);
		rough = .76;
	} else if (kind>8.5) {
		// Project by surface orientation so long vertical faces do not stretch.
		vec3 w = wn*wn;
		vec2 stone = texture(grain,point.yz*.036).rg*w.x
			+ texture(grain,point.xz*.036).rg*w.y + texture(grain,point.xy*.036).rg*w.z;
		float dry = smoothstep(9.86,11.38,point.y+.09*stone.r);
		float level = 2.64*point.y+.29*point.x+.19*point.z+2.43*stone.r+.44*stone.g;
		float bed = sin(level)+.24*sin(2.3*level+.8*stone.g);
		float seam = smoothstep(.71,1.26,bed)*smoothstep(.22,.64,stone.r);
		float lichen = smoothstep(.48,.93,wn.y)*smoothstep(.41,.78,stone.g);
		col = mix(vec3(.082,.127,.154),vec3(.327,.303,.248),.095+.64*stone.r+.19*dry+.074*bed);
		col = mix(col,vec3(.136,.224,.127),lichen*.56);
		col *= (.87+.175*stone.g+.064*fleck.r+.13*seam)*mix(vec3(.46,.68,.71),vec3(1.),dry);
		float shore = 1.-smoothstep(10.32,10.89,point.y);
		col *= 1.-.22*shore;
		if (dot(local-point,local-point)>.01) {
			col *= vec3(.66,.78,.83)+.25*lichen;
		}
		rough = mix(.68,.94,dry);
		spec = .095;
		float bounce = 1.-smoothstep(10.13,12.35,point.y);
		float shimmer = .92+.08*sin(.76*point.x+.38*point.z+1.8*stone.r+TIME*.68);
		EMISSION = vec3(.006,.034,.036)*bounce*shimmer+vec3(.008,.011,.014);
	} else if (abs(kind-2.0)<.2 || (kind>6.5 && kind<8.5)) {
		bool crown = kind>6.5;
		float tip = smoothstep(.12,.99,UV.y);
		vec3 cool = vec3(.56,.91,1.22);
		vec3 warm = vec3(1.28,1.18,.89);
		col *= mix(cool,warm,tip*.52+.36*light_wrap+.12*seed);
		col *= (.74+.39*tip+.18*fleck.g)*(.90+.21*seed);
		if (crown) {
			col *= .81+.32*field.g+.15*fleck.r;
			vec3 soft_n = normalize(mix(wn,vec3(.0,1.,.0),.38));
			NORMAL = normalize(mat3(VIEW_MATRIX)*soft_n);
		} else {
			col *= .46+.68*tip;
		}
		// Warm transmitted light and cooler bounced light under the canopy.
		float through = (.19+.65*silver)*(.45+.55*tip);
		EMISSION = col*vec3(1.21,1.0,.51)*through + vec3(.008,.029,.022)*(1.0-light_wrap);
		BACKLIGHT = col*vec3(.63,.51,.23);
		rough = .67+.19*fleck.g;
		spec = .12;
	} else if (abs(kind-6.0)<.2) {
		float seam = sin(point.y*4.3+point.x*.57+field.r*2.2+fleck.g*.19);
		float veins = smoothstep(.84,.99,seam)*smoothstep(.27,.58,field.g);
		float moss = smoothstep(.55,1.13,wn.y*.77+field.g*.37+fleck.r*.098-.11*light_wrap);
		moss *= smoothstep(.04,1.35,point.y+field.r*.4);
		float wet = 1.0-smoothstep(.12,.53,point.y+field.g*.23);
		vec3 stone = mix(col*vec3(.62,.74,.87),col*vec3(1.17,1.02,.91),field.r);
		stone *= (.9+.12*fleck.b+.08*field.g)*(1.0-.11*veins);
		col = mix(stone,mix(vec3(.122,.201,.062),vec3(.33,.424,.099),field.r*.69+fleck.g*.31),moss);
		col *= mix(vec3(1.),vec3(.42,.52,.64),wet);
		rough = mix(.77+.16*moss+.052*fleck.g,.32+.15*fleck.r,wet);
		spec = .24+.28*wet;
		NORMAL = normalize(NORMAL+vec3(fleck.gb-.5,.0)*.097);
	} else if (abs(kind-4.0)<.2) {
		EMISSION = col*vec3(2.3,1.55,.86);
	} else {
		col *= .86+field.g*.16+.12*fleck.r;
	}
	float cloud = texture(grain, point.xz*.0025+TIME*vec2(.0013,.00049)).r;
	col *= .91+.16*smoothstep(.13,.84,cloud);
	float submerged = (1.0-smoothstep(-.5,.18,point.y));
	col = mix(col,col*vec3(.40,.66,.75),submerged);
	ALBEDO = col;
	ROUGHNESS = mix(rough,.34,wetness*.76*(1.-step(8.5,kind)));
	SPECULAR = spec;
}
