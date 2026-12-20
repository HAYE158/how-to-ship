shader_type canvas_item;
uniform sampler2D world : hint_screen_texture, filter_linear, repeat_disable;
void fragment(){
	vec2 uv = SCREEN_UV;
	uv.x += sin(uv.y*19.+TIME*3.)*.005;
	vec3 rgb = texture(world,uv).rgb;
	float luma = dot(rgb,vec3(.2126,.7152,.0722));
	COLOR = vec4(mix(rgb,vec3(luma),.77),1.);
}
