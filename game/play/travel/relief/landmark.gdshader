shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;
uniform sampler2D print_tex:filter_linear_mipmap,repeat_disable;
uniform vec3 extent;
uniform vec3 walker;
uniform float shade;
uniform float contact=.54;
uniform bool refined=false;
varying float front;
varying vec2 landing;
varying vec2 foot;
void vertex(){
	// Work in the camera's orthographic plane; leave the foot at the surveyed
	// ground level. The small forward depth allowance protects the near rim.
	vec3 origin=MODELVIEW_MATRIX[3].xyz;
	landing=VERTEX.xy+vec2(0.,extent.y*.5-extent.z);
	foot=(VIEW_MATRIX*vec4(walker,1.)).xy-origin.xy;
	front=refined?smoothstep(.11,.849,walker.z-MODEL_MATRIX[3].z):0.;
	float shift=max(.10,-landing.y*mix(1.36,1.085,front)+.115);
	POSITION=PROJECTION_MATRIX*vec4(origin+vec3(landing,shift),1.);
}
void fragment(){
	vec2 uv=vec2(.5+landing.x/extent.x,1.-(landing.y+extent.z)/extent.y);
	vec4 plate=texture(print_tex,uv);
	vec2 q=(landing-vec2(.032,-.012)*extent.x)/vec2(extent.x*.51,extent.z*1.1);
	float rim=abs(q.x)+abs(q.y)*.85;
	float ao=(1.-smoothstep(.64,1.17,rim))*contact;
	float a=plate.a+(1.-plate.a)*ao;
	vec3 colour=plate.rgb*vec3(.96,.965,.971)+vec3(.002,.012,.025);
	colour=mix(colour,vec3(.34,.389,.435),.055+shade*.095);
	vec3 ink=mix(vec3(.015,.021,.018),pow(colour,vec3(2.2)),plate.a/max(a,.001));
	vec2 p=landing-foot;
	float gap=length(vec2(p.x,p.y-clamp(p.y,0.,.89)));
	ALBEDO=ink;
	ALPHA=a*mix(.19,1.,mix(smoothstep(.28,.77,gap),1.,front));
}
