shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, ambient_light_disabled, fog_disabled;

uniform bool depth_pass;
uniform vec2 clip_range;
varying float eye_z;
varying vec3 tint;

void vertex() {
	vec4 seed=INSTANCE_CUSTOM;
	float clock=TIME*(.081+.076*seed.z)+seed.x;
	float phase=fract(clock);
	float t=clock*TAU;
	float a=TAU*seed.y;
	// Perch, lift off, forage, drift and return to the landing board.
	float fly=smoothstep(.09,.25,phase)*(1.-smoothstep(.82,.99,phase));
	float reach=.52+seed.w*.95;
	vec3 perch=vec3((seed.y-.5)*.60,.408,.53);
	vec3 p=vec3(reach*sin(t+a)+.235*sin(3.*t+a),.91+seed.z*.63+.29*sin(t*2.+a),1.12+.39*cos(t+a));
	float high=smoothstep(.32,.47,phase)*(1.-smoothstep(.64,.8,phase))*smoothstep(.48,.8,seed.w);
	p.y+=high*.82;
	p.z-=high*1.4;
	p+=vec3(.092*sin(5.*t),.058*cos(8.*t+a),.13*sin(4.*t+a));
	p.z=max(p.z,.705-1.64*smoothstep(1.39,1.7,p.y));
	float turn=atan(reach*cos(t+a)+.70*cos(3.*t+a),-.39*sin(t+a)+.51*cos(4.*t+a));
	vec3 body=VERTEX;
	float flap=.49+.83*sin(TIME*(67.+seed.w*16.)+a);
	if(abs(UV.x)>.5){
		float angle=mix(.22,flap,fly);
		body.y+=abs(body.x)*sin(angle);
		body.z-=abs(body.x)*(.76-.52*fly);
		body.x*=cos(angle)*(.39+.61*fly);
	}
	vec2 dir=mix(vec2(0.,-1.),vec2(sin(turn),cos(turn)),smoothstep(.1,.34,phase)*(1.-smoothstep(.76,.96,phase)));
	float yaw=atan(dir.x,dir.y);
	body.xz=mat2(vec2(cos(yaw),-sin(yaw)),vec2(sin(yaw),cos(yaw)))*body.xz;
	vec3 flight=mix(perch,p,fly);
	flight.z=max(flight.z,mix(.53,.705,smoothstep(0.,.10,fly))-1.64*smoothstep(1.39,1.7,flight.y));
	VERTEX=flight+body*(.88+.27*seed.w);
	eye_z=-(MODELVIEW_MATRIX*vec4(VERTEX,1.)).z;
	tint=COLOR.rgb*(abs(UV.x)>.5 ? .85+.12*sin(flap*2.) : 1.);
}
void fragment() {
	float d=clamp((eye_z-clip_range.x)/clip_range.y,0.,1.);
	ALBEDO=depth_pass ? vec3(floor(d*256.)/256.,fract(d*256.),.4) : tint;
}
