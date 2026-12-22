shader_type canvas_item;
render_mode unshaded;
uniform sampler2D world : hint_screen_texture, filter_linear, repeat_disable;
uniform float gray = 0.;
uniform float pulse = 0.;
void fragment() {
	vec3 rgb = texture(world,SCREEN_UV).rgb;
	float luma = dot(rgb,vec3(.2126,.7152,.0722));
	// Keep strong warning colours readable and retain luminance at all health levels.
	float chroma = max(rgb.r,max(rgb.g,rgb.b))-min(rgb.r,min(rgb.g,rgb.b));
	float vivid = smoothstep(.47,.82,chroma);
	vec3 scene = mix(rgb,vec3(luma),gray*(1.-.48*vivid));
	vec2 p = abs(2.*SCREEN_UV-1.);
	float edge = 1.-(1.-p.x*p.x)*(1.-p.y*p.y);
	float border = smoothstep(.48,1.,edge);
	vec3 red = mix(vec3(.34,.017,.025),vec3(.98,.135,.061),luma);
	COLOR = vec4(mix(scene,red,pulse*border*border),1.);
}
