shader_type canvas_item;
uniform sampler2D world : hint_screen_texture, filter_linear, repeat_disable;
uniform float strength = 0.0;

void fragment(){
	vec2 p = SCREEN_UV-.5;
	float radius = length(p);
	vec2 swell = vec2(sin(p.y*15.+TIME*2.3),cos(p.x*12.-TIME*1.85));
	vec2 uv = SCREEN_UV+swell*vec2(.008,.005)*smoothstep(.07,.46,radius)*strength;
	COLOR = vec4(texture(world,uv).rgb,1.);
}
