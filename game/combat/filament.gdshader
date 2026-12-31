shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;
// A luminous core and its weaker, coloured penumbra share one strip. The
// cross-stream coordinate follows the tangent, including at the hooked tip.
varying vec4 ink;
void vertex(){ ink=COLOR; }
void fragment(){
	float x=abs(UV.y);
	float u=UV.x;
	float core=1.0-smoothstep(0.0,.105,x);
	float body=exp(-x*6.2)*(1.0-smoothstep(.58,1.,x));
	float haze=(1.0-x)*(1.0-x);
	float silk=.87+.13*sin(43.*UV.y+sin(u*17.)*1.6-u*4.);
	float stria=1.-smoothstep(.006,.027,abs(UV.y-.195-.048*sin(u*13.4)));
	float strength=ink.a;
	vec3 light=ink.rgb*(1.24*body+.36*haze*silk+.17*stria)+vec3(.76,.86,.94)*core;
	COLOR=vec4(light*strength,strength*(.78*body+.31*haze));
}
