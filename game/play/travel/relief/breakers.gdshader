shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never;
uniform sampler2DArray rock_ink:filter_linear_mipmap,repeat_disable;
uniform sampler2DArray grove:filter_linear_mipmap,repeat_disable;
uniform vec3 actor;
uniform sampler2D headlands:filter_linear,repeat_disable;
varying float veil;
varying float layer;
varying vec3 tint;
varying vec2 gap;
void vertex(){
	veil=textureLod(headlands,(VERTEX.xz-239.5)/544.+.5,0.).a;
	layer=round(CUSTOM0.a*255.);
	tint=CUSTOM0.rgb;
	gap=(VIEW_MATRIX*vec4(VERTEX-actor,0.)).xy;
}
void fragment(){
	vec4 brush;
	if(layer>=32.)brush=texture(grove,vec3(UV,layer-32.));
	else if(layer>20.)brush=texture(grove,vec3(UV,layer));
	else brush=texture(rock_ink,vec3(UV,layer));
	float clear=length(vec2(gap.x,gap.y-clamp(gap.y,0.,1.68)));
	float toe=1.-smoothstep(.76,.975,UV.y+.021*sin(22.*UV.x));
	float water=step(20.,layer)-step(32.,layer);
	if(layer>=32.)toe=1.-smoothstep(.965,1.,UV.y);
	vec3 c=brush.rgb*tint;
	c=mix(c,vec3(.236,.299,.336),.132+.053*water);
	c=mix(c,vec3(.367,.48,.501),veil*.719);
	c*=1.-.142*smoothstep(.54,.97,UV.y);
	ALBEDO=pow(c,vec3(2.2));
	ALPHA=brush.a*toe*(1.-.93*veil)*smoothstep(.49,1.04,clear);
}
