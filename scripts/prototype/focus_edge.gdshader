shader_type spatial;
render_mode cull_front, unshaded, shadows_disabled, fog_disabled, depth_draw_never;

uniform vec2 shift;
void vertex() {
	vec4 clip = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX,1.);
	clip.xy += shift*2.*clip.w/VIEWPORT_SIZE;
	POSITION = clip;
}
void fragment() {
	ALBEDO = vec3(1.0);
	EMISSION = vec3(1.15);
}
