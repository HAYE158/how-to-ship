shader_type canvas_item;
render_mode unshaded;
uniform float phase;
uniform float after;
uniform bool reduced;
void fragment(){
	vec2 p = UV*2.-1.;
	float edge = smoothstep(.18,1.32,length(p));
	float charge = smoothstep(.0,.82,phase)*(1.-smoothstep(.0,1.,after));
	float flash = step(1.,phase)*(1.-smoothstep(0.,.68,after))*(reduced ? .08 : .53);
	vec3 blue = mix(vec3(.015,.48,.95),vec3(.008,.285,.86),edge);
	COLOR = vec4(mix(blue,vec3(.67,.97,1.),flash),charge*(.145+edge*.225+.17*flash));
}
