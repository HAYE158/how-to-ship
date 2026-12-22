shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

// Local coordinates keep the toasted speckles locked to a tossed fruit.
uniform sampler2D skin : source_color, filter_linear_mipmap, hint_default_white;
uniform vec4 base : source_color = vec4(1.0);
uniform bool vertex_tint = false;
uniform float browning : hint_range(0.0,1.0);
uniform float char_amount : hint_range(0.0,1.0);
uniform vec3 center;
uniform float span = 1.0;
varying vec3 local_point;

float hash(vec3 p) {
	p = fract(p*.1031);
	p += dot(p, p.yzx+33.33);
	return fract((p.x+p.y)*p.z);
}

float mottling(vec3 p) {
	vec3 h = floor(p);
	vec3 f = fract(p);
	f = f*f*(3.-2.*f);
	vec3 v = vec3(1.,0.,0.);
	vec3 u = vec3(0.,1.,0.);
	vec3 w = vec3(0.,0.,1.);
	return mix(mix(mix(hash(h),hash(h+v),f.x),mix(hash(h+u),hash(h+u+v),f.x),f.y),
		mix(mix(hash(h+w),hash(h+w+v),f.x),mix(hash(h+w+u),hash(h+w+u+v),f.x),f.y),f.z);
}

void vertex() {
	local_point = (VERTEX-center)/span;
	float ripple = sin(local_point.x*82. + local_point.z*16.) * sin(local_point.y*65.);
	VERTEX = center+(VERTEX-center)*(1.-.075*browning-.057*char_amount);
	VERTEX += NORMAL * span * ripple * (.003*browning+.006*char_amount);
}

void fragment() {
	vec3 color = base.rgb*texture(skin,UV).rgb;
	if (vertex_tint) { color *= COLOR.rgb; }
	float grain = mottling(local_point*42.);
	float heat = mottling(local_point*13.+grain*.67);
	float dot_mask = smoothstep(.59,.71,heat);
	float skin_line = abs(heat-.52);
	float width = min(.045,fwidth(heat)*.42);
	float cracks = (1.-smoothstep(.016,.029+width,skin_line))*smoothstep(.38,.67,grain);
	vec3 golden = mix(color,vec3(.57,.122,.021)+.23*color,browning*.88);
	golden = mix(golden,vec3(1.,.60,.22),dot_mask*(.72-.42*browning));
	float edge = pow(1.-max(0.,dot(normalize(NORMAL),VIEW)),2.);
	float scorch = smoothstep(.40,.78,heat+char_amount*.40+edge*.47);
	vec3 crust = mix(vec3(.072,.018,.005),vec3(.021,.014,.012),char_amount);
	vec3 result = mix(golden,crust,scorch*min(1.,char_amount*1.85));
	result = mix(result,vec3(.028,.023,.025)*(.57+grain),smoothstep(.63,.99,char_amount));
	result = mix(result,mix(vec3(.008,.001,.001),vec3(.65,.58,.47),smoothstep(.64,1.,char_amount)),cracks*min(1.,char_amount*1.9));
	ALBEDO = result;
	ROUGHNESS = .36+browning*.17+char_amount*.41;
	SPECULAR = mix(.48,.16,char_amount);
}
