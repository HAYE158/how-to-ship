shader_type spatial;
render_mode blend_mix, cull_back, world_vertex_coords, specular_schlick_ggx;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform bool use_water_zone_mask = false;
uniform sampler2D water_zone_mask : repeat_disable, filter_linear_mipmap;
uniform vec4 water_zone_bounds;
uniform sampler2D depth_map : hint_depth_texture, repeat_disable, filter_nearest;
varying vec3 p;

void vertex() {
	// Only the outermost quads span the distant horizon. Keep a single water surface.
	VERTEX.xz *= vec2(1.0) + 5.0*step(vec2(349.5),abs(VERTEX.xz));
	VERTEX.y += .056*sin(dot(VERTEX.xz,vec2(.68,.28))-TIME*1.3)
		+ .034*sin(dot(VERTEX.xz,vec2(.24,-.89))+TIME*1.6);
	p = VERTEX;
}

void fragment() {
	float d = texture(depth_map,SCREEN_UV).r;
	vec4 eye = INV_PROJECTION_MATRIX * vec4(2.0*SCREEN_UV-1.0,d,1.0);
	vec3 floor_pos = (INV_VIEW_MATRIX*vec4(eye.xyz/max(eye.w,.00001),1.0)).xyz;
	float depth = (d<=.000001) ? 25.0 : max(.0,p.y-floor_pos.y);
	vec2 st = p.xz;
	vec3 swell = texture(grain, st*.022+vec2(-.012,.004)*TIME).rgb;
	vec3 a = texture(grain,st*vec2(.066,.12)+TIME*vec2(.009,-.017)+.033*swell.rg).rgb;
	vec3 b = texture(grain,st*vec2(.085,.089)-TIME*vec2(.023,-.008)-.024*swell.gr).rgb;
	float lagoon = 0.0;
	if (use_water_zone_mask) {
		vec2 q = (st-water_zone_bounds.xy)/water_zone_bounds.zw;
		lagoon = textureLod(water_zone_mask,q,0.0).r;
	}
	vec2 slope = (a.rg+b.gr-1.0)*.16+(swell.rg-.5)*.12;
	NORMAL = normalize(mat3(VIEW_MATRIX)*vec3(slope.x,1.0,slope.y));
	float edge = pow(1.0-clamp(dot(NORMAL,VIEW),.0,1.0),3.8);
	float deep = smoothstep(1.05,10.2,depth+swell.r*.64);
	vec3 tint = mix(vec3(.031,.613,.504), vec3(.005,.234,.362),smoothstep(.0,4.3,depth));
	tint = mix(tint, vec3(.009,.08,.19), deep);
	tint = mix(tint, mix(vec3(.041,.626,.493),vec3(.016,.457,.432),
		smoothstep(.61,1.68,depth+.58*(swell.r-.5))),lagoon*.89);
	tint *= .83+.23*swell.r+.13*a.g;
	float angle = dot(slope,vec2(.75,-.94));
	float sparkle = smoothstep(.121,.165,angle) * smoothstep(.31,.87,b.b);
	float ridge = smoothstep(.755,.86,(a.g+b.r)*.5)*.31;
	float pulse = .19*sin(TIME*1.9+swell.r*4.0+st.x*.46);
	float shoal = depth + pulse + .24*(a.r-.5);
	float wash = 1.0-smoothstep(.01,.28,shoal);
	float lace = 1.0-smoothstep(.026,.082,abs(shoal-.34+.19*b.g));
	float foam = max(wash*(.52+.48*b.g),lace*smoothstep(.22,.65,a.g));
	vec3 reflected = mix(vec3(.23,.66,.82),vec3(.58,.846,.9),edge);
	tint = mix(tint,reflected,edge*.72+ridge);
	vec3 glow = vec3(.075,.47,.35)*(1.0-deep)*smoothstep(.72,.97,1.0-abs(b.r-a.r)*3.5)*.28;
	ALBEDO = mix(tint,vec3(.76,.97,.93),foam);
	EMISSION = glow + tint*.11 + sparkle*vec3(.95,.93,.72) + vec3(.22,.33,.32)*foam;
	ROUGHNESS = .37+.46*foam;
	SPECULAR = .18;
	ALPHA = min(1.0,max(foam, mix(.42,1.0,smoothstep(.0,3.4,depth))+.31*edge));
}
