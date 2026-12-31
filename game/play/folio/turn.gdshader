shader_type canvas_item;
render_mode unshaded;
// Only present for the first fraction of a second. Keep the frame and all
// touch positions stable while a fibrous line catches light across the leaf.
uniform float phase=1.;
uniform float direction=1.;
uniform float lift=0.;
varying vec2 local;
void vertex(){
	local=VERTEX;
	VERTEX.y+=lift;
}
void fragment(){
	vec2 p=SCREEN_UV;
	float along=direction>0.?p.x:1.-p.x;
	float grain=fract(sin(dot(floor(local*.16),vec2(3.13,2.47)))*127.91);
	float d=along+.04*(p.y-.5)+sin(local.y*.044)*.007+(grain-.5)*.012-mix(-.09,1.1,phase);
	float before=smoothstep(-.04,.12,d);
	float edge=1.-smoothstep(.0,.048,abs(d));
	COLOR.rgb*=1.-.19*before;
	COLOR.rgb+=vec3(.09,.064,.03)*edge*(.65+grain*.35);
	COLOR.a*=1.-.24*before;
}
