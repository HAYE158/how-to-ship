shader_type canvas_item;
render_mode unshaded, blend_add;
uniform float phase;
uniform float after;

void fragment(){
	vec2 p = UV*2.-1.;
	float edge = smoothstep(.12,1.28,length(p));
	float flow = sin(p.x*8.+p.y*3.+phase*7.)+.64*sin(p.y*9.-phase*6.);
	float beam = .5+.5*cos(p.x*11.-p.y*4.+flow*1.8+phase*3.);
	float caustic = pow(beam,7.)*(.5+.5*sin(9.*p.y+flow+phase*6.));
	float charge = smoothstep(.02,.84,phase)*(1.-smoothstep(0.,1.,after));
	float radiance = .065+edge*(.11+.07*beam+.18*caustic);
	COLOR = vec4(.025,.72,1.,radiance*charge);
}
