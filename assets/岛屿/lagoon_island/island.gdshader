shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D grain : repeat_enable, filter_linear_mipmap_anisotropic;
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
		float grass = smoothstep(.025,.112,col.g-col.r*.72)*smoothstep(1.41,2.38,point.y);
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
		if (point.y>1.9 && wn.y>.72) {
			float sweep = sin(TIME*1.1-point.x*.29-point.z*.148);
			col = mix(col,col*vec3(.91,1.,1.08)*(.93+.18*field.g+.07*sweep),.78*(1.0-trail));
		}
		// Exposed cliff faces share the bedding and lichen of the shore boulders.
		if (wn.y<.69 && point.y>.17) {
			float strata = sin(point.y*3.4+field.r*3.9+field.g*.89);
			col = mix(vec3(.245,.161,.109),vec3(.543,.401,.264),field.r+.126*strata);
			col = mix(col,vec3(.158,.296,.086),smoothstep(.57,.90,wn.y+field.g*.51));
		}
		col *= .97 + .075*smoothstep(.47,.54,fleck.g);
	} else if (abs(kind-3.0)<.2) {
		vec2 timber_uv = vec2(local.x+local.y*.26, local.z+local.y*.57);
		float stripe = texture(grain,timber_uv*vec2(.116,.83)).g;
		col *= (.84+stripe*.32)*(.9+.19*field.g);
		rough = .76;
	} else if (kind>8.5) {
		float layer = sin(point.y*3.75+field.g*4.9+fleck.r*.58+point.z*.43);
		float dry = smoothstep(9.96,10.68,point.y+.24*field.g);
		float crust = smoothstep(.64,.98,layer)*smoothstep(.21,.65,field.g);
		col = mix(vec3(.063,.088,.137),vec3(.39,.318,.273),field.r+.103*layer);
		col = mix(col,vec3(.099,.225,.127),smoothstep(.54,.87,wn.y*field.g+.15)*dry);
		col *= (.68+.36*fleck.g+.21*crust+.1*field.g)*mix(vec3(.46,.75,.84),vec3(1.),dry);
		rough = mix(.28,.83,dry);
		NORMAL = normalize(NORMAL+vec3(fleck.gb-.5,.0)*.18);
		float refraction = texture(grain,uv*.15+TIME*vec2(.037,-.064)).g;
		EMISSION = vec3(.02,.124,.145)*(.31+smoothstep(.54,.72,refraction+field.g*.16))*(1.-smoothstep(10.,14.,point.y));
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
		float seam = sin(point.y*9.4+point.x*.84+field.r*3.2+fleck.g*.52);
		float veins = smoothstep(.84,.99,seam)*smoothstep(.27,.58,field.g);
		float moss = smoothstep(.62,1.0,wn.y*.77+field.g*.5+fleck.r*.28-.15*light_wrap);
		moss *= smoothstep(.04,1.35,point.y+field.r*.4);
		float wet = 1.0-smoothstep(.12,.53,point.y+field.g*.23);
		vec3 stone = mix(col*vec3(.62,.74,.87),col*vec3(1.17,1.02,.91),field.r);
		stone *= (.85+.24*fleck.b+.08*field.g)*(1.0-.26*veins);
		col = mix(stone,mix(vec3(.077,.172,.046),vec3(.33,.424,.084),fleck.g),moss);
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
	ROUGHNESS = rough;
	SPECULAR = spec;
}
