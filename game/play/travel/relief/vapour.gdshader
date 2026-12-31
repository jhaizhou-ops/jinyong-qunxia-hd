shader_type spatial;
render_mode unshaded, fog_disabled, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled;
uniform sampler2D depth_buffer : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D paper:filter_linear_mipmap,repeat_enable;
uniform vec3 centre;
uniform float phase;
uniform float vista;
uniform float intensity;
uniform float width;
uniform bool ground_fills_view=false;
void vertex(){
	POSITION=vec4(VERTEX.xy,1.,1.);
}
void fragment(){
	float d=textureLod(depth_buffer,SCREEN_UV,0.).r;
	vec4 p=INV_PROJECTION_MATRIX*vec4(SCREEN_UV*2.-1.,d,1.);
	vec3 pos=(INV_VIEW_MATRIX*vec4(p.xyz/p.w,1.)).xyz;
	vec3 ray=normalize(INV_VIEW_MATRIX[2].xyz);
	float dist=dot(centre-pos,ray);
	float far=max(0.,dist)/(width*.89);
	float fog=1.-exp(-far*(.46+.64*vista));
	fog*=1.-.51*smoothstep(2.5,7.7,pos.y)*vista;
	float n1=texture(paper,pos.xz*vec2(.023,.082)+vec2(phase*.004,.0)).r;
	float n2=texture(paper,pos.xz*vec2(.054,.16)+vec2(-phase*.008,phase*.002)).r;
	float n3=texture(paper,pos.xz*vec2(.008,.038)+vec2(phase*.001,.06)).r;
	float direction=sin(pos.z*1.03+pos.x*.31+phase*.14+1.9*n3);
	float height=pos.y-(1.24+.69*direction+2.4*(n3-.5));
	float pool=(1.-smoothstep(.0,1.94,abs(height)))*smoothstep(.26,.74,.52*n1+.26*n2+.22*n3);
	float shelter=smoothstep(.025,.4,abs(dist)/width);
	float hill=smoothstep(226.,234.,pos.z)*(1.-smoothstep(252.,260.,pos.z));
	float band=pool*shelter*(.12+.26*hill+.15*vista);
	float ridge=smoothstep(1.,2.7,pos.y)*(1.-smoothstep(2.5,6.7,pos.y));
	band+=ridge*(.34+.29*vista)*smoothstep(.22,.89,n1*.62+n2*.38);
	vec3 pale=mix(vec3(.24,.409,.448),vec3(.84,.766,.651),smoothstep(.29,1.55,far));
	vec3 mist=mix(pale,vec3(.82,.86,.808),.44*pool);
	float f=clamp(fog+band*(1.-fog),0.,.97);
	f*=1.-.85*vista*smoothstep(.0,.32,-dist/width);
	if(vista>0.){
		float curtain=sin(pos.x*.36+pos.z*.91+phase*.17+3.1*n3);
		float ribbon=exp(-pow(abs(pos.y-2.96+curtain*.33+n2*.61)*2.42,2.));
		f+=vista*ribbon*.36*smoothstep(.0,.48,far)*(1.-f);
	}
	float gauze=exp(-pow(abs(pos.y-2.05+direction*.47+.81*(n3-.5))*.89,2.));
	f+=vista*(1.-f)*.62*gauze*smoothstep(.1,.55,far);
	mist+=.084*gauze*vec3(1.,.935,.811);
	// Uniform across the whole draw. In a vista all four samples of
	// a derivative quad must run sky sampling, even under a mountain.
	if(!ground_fills_view){
		vec3 sky_ray=normalize(pos-CAMERA_POSITION_WORLD);
		float haze=1.-smoothstep(-.023,.252,sky_ray.y);
		vec3 skyline=mix(vec3(.251,.418,.512),vec3(.98,.83,.614),haze);
		vec2 skyuv=vec2(sky_ray.x+.32*sky_ray.z,sky_ray.y*5.);
		skyline+=(.24*texture(paper,skyuv*.34+vec2(phase*.004,.0)).rrr-.048);
		skyline+=.095*texture(paper,skyuv+vec2(phase*.009,.0)).rrr;
		float sun=length(sky_ray-normalize(vec3(.896,.072,-.44)));
		skyline+=vec3(.32,.24,.134)*exp(-sun*7.)+.24*(1.-smoothstep(.023,.026,sun));
		if(d<.000001){
			mist=skyline;
			f=1.;
		}
	}
	ALBEDO=mist;
	ALPHA=f*intensity;
}
