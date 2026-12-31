shader_type canvas_item;
render_mode unshaded;
uniform sampler2D field : hint_screen_texture, filter_linear, repeat_disable;
uniform vec2 sample_at;
uniform vec2 field_size;
uniform float magnification=2.;
void fragment(){
	vec2 q=UV*2.-1.;
	float r=length(q);
	if(r>1.)discard;
	vec3 c=texture(field,sample_at+q*82./field_size/magnification).rgb;
	vec3 gold=vec3(.99,.827,.517);
	if(r>.90)c=vec3(.036,.095,.121);
	if((r>.916 && r<.949)||(r>.966 && r<.979))c=gold;
	float crosshair=min(abs(q.x),abs(q.y));
	if(crosshair<.023 && r>.10 && r<.27)c=vec3(.12,.08,.04);
	if(crosshair<.011 && r>.10 && r<.27)c=gold;
	COLOR=vec4(c,1.-smoothstep(.97,1.,r));
}
