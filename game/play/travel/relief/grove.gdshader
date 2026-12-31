shader_type spatial;
render_mode cull_disabled,diffuse_lambert,specular_disabled;
uniform sampler2DArray trees:filter_linear_mipmap,repeat_disable;
uniform sampler2D exposure_map:filter_linear,repeat_disable;
uniform float family;
uniform vec3 walker;
uniform float reach;
uniform float phase;
varying float leaf;
varying vec2 delta;
varying vec2 anchor;
varying float tint;
void vertex(){
	vec3 root=MODEL_MATRIX[3].xyz;
	anchor=root.xz;
	vec2 seed=fract(sin(vec2(dot(root.xz,vec2(12.989,78.23)),dot(root.zx,vec2(3.761,7.32))))*1572.474);
	float variant=floor(seed.x*4.);
	leaf=family+variant;
	tint=seed.y;
	float sy=clamp(length(MODEL_MATRIX[1].xyz),.55,2.4);
	float sx=clamp(length(MODEL_MATRIX[0].xyz),.55,2.);
	float height=sy*(family==8.?1.43:(family==16.?.994:1.26));
	float breadth=family==0.?1.08:(family==4.?1.014:(family==8.?.71:(family==12.?.79:(family==16.?1.18:.96))));
	float width=height*breadth*clamp(sx/sy,.86,1.139);
	float h=.968-UV.y;
	float lean=family==0.?(.46+.15*float(variant==1.)-.14*float(variant==2.)):family==12.?.625:family==4.?.566:.516;
	float side=(UV.x-lean)*width;
	if(seed.y>.52)side=-side;
	vec3 offset=vec3(side,h*height*.944,-.382*h*height);
	offset.x+=.009*h*h*sin(phase*1.43+root.z+root.x*.471);
	vec3 point=root+offset;
	// Keep the same plane for colour and shadows. Instance rotation never turns a crown edge-on.
	VERTEX=transpose(mat3(MODEL_MATRIX))*offset/vec3(dot(MODEL_MATRIX[0].xyz,MODEL_MATRIX[0].xyz),dot(MODEL_MATRIX[1].xyz,MODEL_MATRIX[1].xyz),dot(MODEL_MATRIX[2].xyz,MODEL_MATRIX[2].xyz));
	delta=(VIEW_MATRIX*vec4(point-walker,0.)).xy;
}
void fragment(){
	vec4 tree=texture(trees,vec3(UV,leaf));
	if(tree.a<.388)discard;
	float gap=length(vec2(delta.x,delta.y-clamp(delta.y,.0,reach)));
	if(gap<.76 && fract(52.982*fract(dot(FRAGCOORD.xy,vec2(.06711056,.00583715))))>smoothstep(.375,.74,gap))discard;
	float shadow=texture(exposure_map,(anchor+.5)/480.).r;
	float tip=smoothstep(.15,.89,1.-UV.y);
	vec3 surface=tree.rgb*mix(vec3(.776,.827,.879),vec3(.977,.997,.935),tip);
	float luma=dot(surface,vec3(.26,.65,.09));
	surface=mix(surface,vec3(luma),.183)+vec3(.006,.022,.021);
	// Match the cool bounced light of ground scatter. Keep silhouette,
	// dither and depth exactly the same for the walker and the shadow.
	float veil=1.-smoothstep(.39,.902,tree.a);
	float shade=1.-smoothstep(.13,.42,luma);
	surface*=.945+.115*tint-.117*shadow;
	surface+=vec3(.025,.045,.049)*shade+vec3(.037,.051,.046)*veil;
	vec3 body=pow(surface,vec3(2.2));
	EMISSION=body*.44;
	ALBEDO=body*.578;
	NORMAL=normalize((VIEW_MATRIX*vec4(.0,1.,.0,0.)).xyz);
}
