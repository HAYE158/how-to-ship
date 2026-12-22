shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
uniform float progress = 0.0;
void fragment() {
	vec2 p = UV*2.-1.;
	float r = length(p);
	float close = smoothstep(.60,1.,progress);
	float ring = 1.-smoothstep(.012,.035,abs(r-.91));
	float shade = 1.-smoothstep(.02,.92,r*(1.3-.35*close));
	float tip = .24+.70*close;
	ALBEDO = mix(vec3(.018,.011,.009),vec3(1.,.50,.12),ring);
	ALPHA = smoothstep(0.,.13,progress)*max(ring*tip,shade*(.32+.4*close));
}
