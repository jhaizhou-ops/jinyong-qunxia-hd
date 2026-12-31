shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform sampler2DArray rock_ink:filter_linear_mipmap,repeat_disable;
uniform sampler2D exposure_map:filter_linear,repeat_disable;
uniform vec3 walker;
varying vec3 ground_point;
varying vec2 rel;
varying float layer;
varying vec3 tone;
void vertex(){
	ground_point=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	rel=(VIEW_MATRIX*vec4(ground_point-walker,0.)).xy;
	layer=round(CUSTOM0.a*255.);
	tone=CUSTOM0.rgb;
}
void fragment(){
	vec4 rock=texture(rock_ink,vec3(UV,layer));
	if(rock.a<.018)discard;
	float border=length(vec2(rel.x,rel.y-clamp(rel.y,0.,.91)));
	float fade=smoothstep(.34,.65,border);
	float toe=1.-smoothstep(.69,.956,UV.y+.052*sin(UV.x*18.));
	vec2 horizon=texture(exposure_map,(ground_point.xz+.5)/480.).rg;
	float lee=horizon.r;
	vec3 colour=rock.rgb*tone*mix(vec3(1.024,1.009,.985),vec3(.748,.812,.896),lee);
	colour=mix(colour,vec3(.328,.385,.421),.083+.054*lee);
	if(layer>11.5)colour=mix(colour,vec3(dot(colour,vec3(.29,.6,.11)))*vec3(1.06,.982,.862),.39);
	colour*=1.-.132*smoothstep(.61,.99,UV.y);
	ALPHA=rock.a*fade*toe;
	ALBEDO=pow(max(colour,vec3(.003)),vec3(2.2));
}
