shader_type canvas_item;
render_mode unshaded;
// Only the two tip corners travel along the segment. The four vertices
// share their segment's birth time. No CPU triangulation on zero-area cracks.
uniform float tick;
varying vec4 tint;
void vertex(){
	float start=COLOR.r*12.;
	float grow=smoothstep(start,start+2.,tick);
	// Do not rasterize before birth or past the end of the fade.
	if (grow<=0. || tick>=85.) {
		VERTEX=vec2(0.);
	} else {
		VERTEX-=UV*(1.-grow);
	}
	bool ice=COLOR.g>.5;
	bool rim=COLOR.b>.5;
	vec3 base=ice?vec3(.137,.412,.573):vec3(.161,.118,.106);
	vec3 lip=ice?vec3(.906,1.,1.):vec3(.925,.843,.694);
	tint=vec4(rim?lip:base,(rim?(ice?.98:.63):.72)*(1.-smoothstep(35.,85.,tick)));
}
void fragment(){COLOR=tint;}
