shader_type canvas_item;
render_mode unshaded,blend_mix;
uniform sampler2D plate:filter_linear,repeat_disable;
uniform sampler2D zmap:filter_nearest,repeat_disable;
uniform vec3 zrange;
uniform vec4 eye;
uniform vec4 plate_view;
uniform vec2 window_size;
uniform bool cellblock;
uniform bool grotto;
varying vec2 foot;

void vertex(){
	foot=INSTANCE_CUSTOM.xy;
}

void fragment(){
	// Stay in the same projected units as BattlePlayer.project_cell.
	// QuadMesh V grows upward, screen and combat Y downward.
	vec2 rel=vec2(UV.x-.5,.5-UV.y)*window_size;
	vec2 at=foot+rel-vec2(0.,.99);
	vec2 duv=(at-eye.xy)*eye.z/vec2(1280.,720.)+.5;
	vec2 z=texture(zmap,duv).rg;
	float seen=zrange.x+(z.x+z.y/256.)*zrange.y;
	float actor_z=zrange.z-(foot.y-eye.y)*1.22474487+min(0.,rel.y-.99)*.40824829-max(0.,rel.y-.99)*1.22474487;
	float veil=smoothstep(.17,.76,actor_z-seen);
	float len=length(rel*vec2(.48,.42));
	float weight=(1.-smoothstep(.26,1.,len))*veil;
	vec2 st=(at-plate_view.xy)*plate_view.zw+.5;
	vec4 ground=texture(plate,st);
	vec3 under=ground.rgb;
	// No cutaway paint outside the court. Keep the original stone at voids.
	weight*=smoothstep(.45,.98,ground.a);
	if (grotto) {
		// Sanctum has a black subfloor directly beneath the perimeter rock.
		// Feather the recess instead of exposing the rectangular cave void.
		vec2 dx=plate_view.zw*vec2(.32,0.);
		vec2 dy=plate_view.zw*vec2(0.,.28);
		vec3 nearby=(texture(plate,st+dx).rgb+texture(plate,st-dx).rgb+
		             texture(plate,st+dy).rgb+texture(plate,st-dy).rgb)*.25;
		under=mix(under,nearby,.58);
		weight*=.49+.27*smoothstep(.08,.44,under.g);
	}
	if(cellblock)under=pow(max(under,vec3(0.)),vec3(.88));
	COLOR=vec4(under*(1.-.29*eye.w),weight*.78);
}
