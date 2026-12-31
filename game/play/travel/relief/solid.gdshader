shader_type spatial;
render_mode cull_disabled,diffuse_lambert,specular_disabled;
uniform sampler2D paper:filter_linear_mipmap,repeat_enable;
uniform vec2 actor;
uniform vec2 vessel_axis=vec2(0.);
uniform vec2 line_of_sight;
uniform float subject_height;
uniform float phase;
uniform float inspect;
uniform float regional;
uniform float trail_mix;
uniform sampler2D cliff:filter_linear_mipmap,repeat_enable;
uniform sampler2D chan_canopy:filter_linear_mipmap,repeat_disable;
uniform sampler2D chan_cypress:filter_linear_mipmap,repeat_disable;
uniform sampler2D chan_roof:filter_linear_mipmap,repeat_enable;
uniform sampler2D chan_wall:filter_linear_mipmap,repeat_enable;
uniform sampler2DArray sprays:filter_linear_mipmap,repeat_disable;
uniform sampler2DArray pigment:filter_linear_mipmap,repeat_enable;
uniform bool use_paint=false;
uniform sampler2D chart_biome:filter_linear,repeat_disable;
uniform sampler2D roof:filter_linear_mipmap,repeat_enable;
uniform sampler2D granite:filter_linear_mipmap,repeat_enable;
uniform sampler2D name28:filter_linear_mipmap,repeat_disable;
uniform sampler2D wine:filter_linear_mipmap,repeat_disable;
uniform sampler2D name40:filter_linear_mipmap,repeat_disable;
varying vec3 wp;
varying float mode;
varying float fallback_cut;


// Rock takes its scale from metres on the face, not projected screen width.
// Three planes share a warped layer coordinate and the same contact shadow.
uniform sampler2D schist:filter_linear_mipmap,repeat_enable;
vec3 ledge_stone(vec3 p,vec3 normal,vec3 under) {
	vec3 weight=pow(abs(normal),vec3(3.4));
	weight/=max(.001,dot(weight,vec3(1.)));
	vec3 bed=texture(paper,p.xz*.151+vec2(p.y*.027,-p.y*.067)).rgb-.5;
	float level=p.y+dot(p.xz,vec2(.21,-.093))+.24*bed.r;
	vec3 u=vec3(p.x,level,p.z)+.094*bed.gbr;
	vec3 slate=texture(cliff,vec2(u.z,-u.y)*vec2(.61,.56)).rgb*weight.x
		+texture(cliff,vec2(u.x,-u.y)*vec2(.61,.56)+.23).rgb*weight.z
		+texture(granite,u.xz*.62).rgb*weight.y;
	vec3 grain2=texture(granite,vec2(p.x*.793-p.z*.89,-level)*1.687+.019*bed.xy).rgb;
	vec3 layer=texture(schist,vec2(u.x*.51+u.z*.38,-u.y*.44+u.z*.118)+bed.xy*.063).rgb;
	float seam=abs(fract(level*1.31+bed.x*.24)-.5);
	float line=smoothstep(.009,.043,seam);
	float cap=smoothstep(.39,.91,normal.y+.18*bed.y);
	vec3 body=under*.38+slate*.497+vec3(.036,.052,.065);
	body=mix(body,vec3(.127,.183,.197)+layer*.64,.49);
	body*=.64+.34*grain2.r+.188*bed.b+.321*smoothstep(.23,.62,layer.g);
	body*=mix(.79,1.,line)+.051*(1.-smoothstep(.02,.089,seam));
	vec3 moss=mix(vec3(.162,.219,.133),vec3(.302,.362,.184),smoothstep(-.32,.32,bed.r+.28*bed.b));
	return mix(body,moss,.46*cap)*(.805+.188*smoothstep(.6,2.6,p.y));
}

#include "res://play/travel/relief/stone.gdshaderinc"
void vertex(){
	COLOR=CUSTOM0;
	mode=COLOR.a*255.;
	// Orient only the broad inner fans, never trunks or outside sprays.
	// World locked: the same orientation casts the shadow, even in an orbit.
	if(use_paint && ((mode>115.5 && mode<117.5) || ((mode>120.5 && mode<122.5 || abs(mode-119.)<.25)))){
		vec2 offset_uv=UV;
		UV=vec2(step(0.,UV.x),1.-step(0.,UV.y));
		vec3 center=VERTEX-vec3(offset_uv,0.);
		vec2 a=normalize(MODEL_MATRIX[0].xz);
		float slant=dot(center.xz,a)+.19*a.y;
		float skew=clamp(.916*slant+.322*center.y-.214,-.437,.457);
		vec2 target=vec2(offset_uv.x,skew*offset_uv.x-.488*offset_uv.y);
		vec2 plane=vec2(dot(target,a),dot(target,vec2(-a.y,a.x)));
		float roll=clamp(.624*slant+.122*a.x,-.321,.381);
		VERTEX=center+vec3(plane.x,1.114*offset_uv.y+roll*offset_uv.x,plane.y);
		NORMAL=vec3(-a.y,-.38,-a.x);
	}
	if(mode>174.5 && mode<177.5){
		vec3 source=MODEL_MATRIX[3].xyz;
		float n=floor(mode+.5)-175.;
		float t=phase*.501+dot(source.xz,vec2(.367,.752))+.043*n;
		float center_x=n<.5?0.:(n<1.5?-.62:.76);
		float flap=sin(phase*7.41+n*1.13+source.x)*smoothstep(-.46,.64,sin(phase*1.2+source.z));
		VERTEX.y+=.068*sin(t*2.+n)+.083*flap*smoothstep(.058,.314,abs(VERTEX.x-center_x));
		vec2 local=VERTEX.xz+vec2(2.13+.185*n,0.);
		VERTEX.xz=mat2(vec2(cos(t),-sin(t)),vec2(sin(t),cos(t)))*local;
	}

	wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	vec2 offset=wp.xz-actor;
	fallback_cut=(1.-inspect)*smoothstep(-.05,.17,wp.y-line_of_sight.x-offset.y*line_of_sight.y)*smoothstep(.07,.54,offset.y)*(1.-smoothstep(.43,1.03,abs(offset.x)))*(1.-smoothstep(1.,2.85,offset.y));
	if(mode>90. && mode<145.){
		float old=.018*sin(phase*1.83+wp.x*2.36+wp.z*1.33)*max(0.,VERTEX.y);
		float tip=(mode>114.)?pow(1.-clamp(UV.y,0.,1.),1.45):.0;
		float breeze=sin(phase*1.49+wp.x*1.85+wp.z*.83);
		VERTEX.x+=mix(old,(.005*breeze+.003*sin(phase*2.51+wp.z*5.47))*tip,trail_mix);
	}
}

void fragment(){
	// Ray to the whole projected body, not just the feet. Several superimposed
	// branches must leave the same opening instead of compounding their opacity.
	vec2 delta=wp.xz-actor;
	if(regional<=.001 && trail_mix<=.001 && fallback_cut>.02 && fract(52.982*fract(dot(FRAGCOORD.xy,vec2(.06711056,.00583715))))<fallback_cut*.75)discard;
	if(inspect<.5 && max(regional,trail_mix)>.001 && delta.y>-.43 && abs(delta.x)<1.1+abs(vessel_axis.x)){
		float rise=wp.y-line_of_sight.x;
		float y=(rise-delta.y*line_of_sight.y)*inversesqrt(1.+line_of_sight.y*line_of_sight.y);
		float top=subject_height*inversesqrt(1.+line_of_sight.y*line_of_sight.y);
		float border=length(vec2(delta.x,y-clamp(y,.0,top)));
		if(dot(vessel_axis,vessel_axis)>.01){
			float c=inversesqrt(1.+line_of_sight.y*line_of_sight.y);
			vec2 axis=vec2(vessel_axis.x,-vessel_axis.y*line_of_sight.y*c);
			vec2 hull=vec2(delta.x,y-.212*c);
			float t=clamp(dot(hull,axis)/max(.02,dot(axis,axis)),-1.,1.);
			border=min(border,length(hull-t*axis)+.103*t*t);
		}
		float edge=smoothstep(.397,.69,border);
		float stipple=fract(52.982*fract(dot(FRAGCOORD.xy,vec2(.06711056,.00583715))));
		if(rise>-.12 && (edge<=.001 || stipple>edge))discard;
	}
	vec2 uv=vec2(wp.x+wp.z*.53,wp.y+wp.z*.61);
	vec3 raw=texture(paper,uv*.32).rgb-.5;
	vec3 base=COLOR.rgb;
	if(mode>9.5 && mode<12.5){
		if(trail_mix>.001){
			vec3 world_n=normalize((INV_VIEW_MATRIX*vec4(NORMAL,0.)).xyz);
			vec2 climate=texture(chart_biome,(wp.xz+.5)/480.).gb;
			float dry=max(step(11.5,mode),smoothstep(.013,.969,climate.r));
			float snow=max(step(10.5,mode)-step(11.5,mode),smoothstep(.027,.987,climate.g));
			vec2 broad=texture(paper,wp.xz*.031).rg-.5;
			vec2 pool=texture(paper,wp.xz*.146+vec2(.076,-.145)).rg-.5;
			vec3 stone=ridge_paint(wp,world_n,dry,snow,pool,broad);
			float cap=smoothstep(.68,.968,world_n.y+.14*pool.g);
			stone=mix(stone,vec3(.804,.846,.887)+.132*raw.r,cap*snow*.76);
			stone*=.802+.267*smoothstep(.12,2.61,wp.y);
			// Hand-sized rubble should read as one plane, not a bright slice of cliff.
			float small=1.-smoothstep(.51,1.43,wp.y);
			vec3 pebble=texture(pigment,vec3(wp.xz*.512+vec2(.13*wp.y),13.)).rgb;
			vec3 patina=mix(pebble*vec3(.573,.635,.748),vec3(.658,.693,.723),snow);
			stone=mix(stone,patina,small*.474);
			base=mix(base,stone,trail_mix);
		}else{
		vec2 s=vec2(wp.x*.45+wp.z*.31+.055*wp.y,wp.y*.22+wp.x*.053);
		vec3 veins=texture(paper,s*vec2(.87,.21)).rgb;
		vec3 grit=texture(cliff,s*.86+veins.rg*.026).rgb;
		vec3 g2=texture(granite,vec2(wp.x-wp.z*.63,wp.y+.19*wp.x)*.62).rgb;
		grit=mix(grit,g2,.33);
		float cracks=texture(paper,s*vec2(1.62,.049)).r;
		float crosscut=texture(paper,vec2(wp.x*.041+wp.z*.022,wp.y*.62+wp.x*.081)).r;
		float folds=.66+.44*smoothstep(.29,.80,cracks)+.12*(crosscut-.5);
		float split=texture(paper,s*vec2(.135,1.1)).g;
		folds*=.91+.16*smoothstep(.08,.91,split);
		float moss=smoothstep(.12,.9,abs((INV_VIEW_MATRIX*vec4(NORMAL,0.)).y));
		base=base*.43+grit*.46+vec3(-.018,.041,.058);
		vec3 mossy=mix(vec3(.13,.18,.146),vec3(.265,.38,.231),smoothstep(.14,.90,veins.r));
		base=mix(base,mossy,moss*.68)*folds;
		float feldspar=texture(granite,vec2(wp.x*.44-wp.z*.28,.81*wp.y+.15*wp.x)).r;
		base*=.74+.34*smoothstep(.14,.76,feldspar)+.19*smoothstep(.32,.69,grit.r);
		base*=.65+.55*smoothstep(.42,6.,wp.y);
		base*=1.-.23*smoothstep(248.,250.,wp.z);
		base=mix(base,vec3(.17,.245,.196),smoothstep(.72,.91,veins.r)*.67);
		base*=.875+.17*veins.g;
		float fissure=smoothstep(.70,.795,texture(paper,vec2(wp.z*.37-wp.x*.43,wp.y*.12)+.04*veins.rg).r);
		base*=1.-.20*fissure;
		NORMAL=normalize(NORMAL+vec3(veins.g-.5,grit.r-.5,0.)*.32);
		}
	}else if(mode>133. && mode<144.){
		vec3 foliage=mode<137.?texture(chan_cypress,UV).rgb:texture(chan_canopy,UV).rgb;
		if(use_paint && mode<137.)foliage=texture(sprays,vec3(UV,1.)).rgb;
		float alpha=max(foliage.g,max(foliage.r,foliage.b));
		if(alpha<mix(.139,.162,trail_mix))discard;
		base=(base*(.45+foliage.g*.94)+foliage*.108)*(1.-.19*smoothstep(248.,250.,wp.z));
		float rim=smoothstep(.03,.67,1.-UV.y);
		float shade=texture(paper,wp.xz*.387+vec2(.11*wp.y)).g;
		base=mix(base,base*vec3(.97,1.029,.95)*(.72+rim*.284+.263*shade)+vec3(.011,.013,.003),trail_mix);
		NORMAL=normalize(mix(NORMAL,(VIEW_MATRIX*vec4(0.,1.,0.,0.)).xyz,.74-.12*trail_mix));
	}else
	if(mode>=114. && mode<145.){
		vec4 sample_leaf;
		float sample_id=mode<118.?0.:(mode<123.?1.:(mode<128.?2.:3.));
		bool snow_bough=base.b>base.r*.86 && base.b>base.g*.782 && base.r>.312;
		bool petals=base.r>base.g*1.213 && base.b>base.g*.81 && base.b>.261;
		if(use_paint && mode<123.){
			if(abs(mode-119.)<.25)sample_id=4.;
			else if(abs(mode-116.)<.25)sample_id=9.;
			else if(abs(mode-117.)<.25)sample_id=10.;
			else if(abs(mode-121.)<.25)sample_id=7.;
			else if(abs(mode-122.)<.25)sample_id=1.;
			else if(petals)sample_id=5.;
			else if(snow_bough)sample_id=4.;
			else if(mode<118. && base.g>base.r*1.16 && base.g>base.b*1.32 && wp.z>248.)sample_id=6.;
		}
		sample_leaf=texture(sprays,vec3(UV,sample_id));
		float mask=max(max(sample_leaf.r,sample_leaf.g),sample_leaf.b);
		if(mask<mix((mode>=124.?.285:.205),(mode>=124.?.206:.141),trail_mix))discard;
		// RGB cutouts have no independent opacity. Filtered black backing
		// darkens the last surviving texels, especially on small fan tips.
		// Restore their pigment only after the original coverage test.
		sample_leaf.rgb*=mix(1.24,1.,smoothstep(.11,.38,mask));
		if(use_paint && mode<123.){
			float fringe=1.-smoothstep(.145,.425,mask);
			vec3 fiber=sample_leaf.rgb*(1.+.547*fringe);
			sample_leaf.rgb=mix(fiber,base*vec3(.821,.896,.974),.177*fringe);
		}
		float v=dot(sample_leaf.rgb,vec3(.25,.57,.18));
		base=mode<123. ? mix(base*(.41+1.04*v),sample_leaf.rgb,.20) : mix(sample_leaf.rgb,base,.22);
		float hue=dot(base,vec3(.27,.6,.13));
		float tip_light=.797+.273*smoothstep(.08,.91,1.-UV.y)+.146*raw.g;
		vec3 tint=sample_leaf.rgb*(.37+1.09*hue)+base*(.24+.207*sample_leaf.g);
		if(sample_id==4.)tint=sample_leaf.rgb*1.013;
		if(sample_id>6.5){
			vec3 paint=sample_leaf.rgb;
			float penumbra=smoothstep(.05,.928,1.-UV.y);
			vec3 volume=mix(vec3(.668,.766,.868),vec3(1.135,1.076,.965),penumbra);
			if(sample_id==9.)paint=mix(paint*vec3(.747,.782,.802),base,.476);
			if(sample_id==10.)paint=mix(paint*vec3(.864,.86,.833),base,.557);
			if(sample_id==7. || sample_id==11.)paint*=vec3(.961,.986,1.);
			if(sample_id==8.)paint=paint*vec3(1.074,1.139,1.107)+vec3(.018,.031,.022);
			if(sample_id==11.)paint+=vec3(.029,.044,.063);
			tint=mix(paint*volume,base,.249);
		}
		if(sample_id==5.)tint=sample_leaf.rgb*vec3(.883,.883,.851);
		if(sample_id<2.5){
			vec3 body=sample_leaf.rgb*vec3(.92,.872,.916);
			float autumn=smoothstep(.95,1.41,base.r/max(.019,base.g));
			body=mix(body,base*(.669+.704*v),autumn);
			tint=mix(tint,body,.577);
		}
		base=mix(base,tint*tip_light,trail_mix*(sample_id>=4.?.78:(mode<123.?.665:.52)));
		NORMAL=normalize(mix(NORMAL,(VIEW_MATRIX*vec4(0.,1.,0.,0.)).xyz,.76));
	}else if(mode>90. && mode<110.){
		base+=raw.rrr*.20+raw.ggg*.11; if(mode>100.5 && mode<101.5)base*=vec3(.67,.79,.658);
		base=mix(base,vec3(.98,.84,.28),smoothstep(.24,.52,raw.r)*.21);
	}else{
		base+=raw.rrr*.058+raw.ggg*.052;
		if(mode>55. && mode<65.){
			base*=.61+texture(roof,uv*1.3).rgb*.92;
			if(use_paint){
				vec3 wn=normalize((INV_VIEW_MATRIX*vec4(NORMAL,0.)).xyz);
				vec2 tile_uv=abs(wn.x)>abs(wn.z)?wp.zx:wp.xz;
				vec3 glaze=texture(pigment,vec3(tile_uv*vec2(1.16,1.04),11.)).rgb;
				base*=vec3(.738)+.734*glaze;
			}
			vec3 tile=texture(chan_roof,uv*vec2(1.8,2.8)).rgb;
			base*=mix(vec3(1.),vec3(.78+.38*tile.g),max(regional,trail_mix*.88));
			base*=.91+.16*smoothstep(.14,.76,raw.r+.5);
			base=mix(base,vec3(.122,.228,.218),.21*regional*(1.-smoothstep(.3,.62,base.r)));
		}
		else base*=.72+texture(granite,uv*2.1).rgb*.58;
	}
	if(regional>0. && mode<2. && base.r>base.g && base.g>base.b && base.r-base.b<.27){
		vec2 tile=wp.xz*vec2(17.,10.);
		tile.y+=mod(floor(tile.x),2.)*.5;
		vec2 f=abs(fract(tile)-.5);
		float edge=smoothstep(.448,.49,max(f.x,f.y));
		base*=mix(1.,(.84+.19*texture(paper,floor(tile)*.109).r)*(1.-edge*.26),regional);
	}
	if(max(regional,trail_mix)>0. && mode<2. && base.r>base.g*1.17){
		base*=mix(vec3(1.),vec3(.68+texture(chan_wall,uv*2.).r*.6),max(regional,.81*trail_mix));
	}
	if(mode>190. && mode<205.){EMISSION=vec3(.65,.10,.004);}
	if(regional>.01 && mode<2. && wp.x>193.8 && wp.x<195.65 && wp.z>219.46 && wp.z<221.53){
		float window=smoothstep(.49,.80,base.r)*smoothstep(.37,.57,base.g);
		EMISSION+=vec3(.37,.117,.016)*window;
	}
	if(mode<2. && base.r>base.g*1.5){
		vec2 wood_uv=vec2((wp.x+wp.z)*.4,wp.y*.14);
		if(use_paint){
			float cedar=texture(pigment,vec3(wp.y*.719,(wp.x+wp.z)*.933,10.)).r;
			base*=.793+.617*cedar;
		}
		base*=mix(1.,.86+.27*texture(paper,wood_uv).r,regional);
	}
	if(mode>209.){
		base=mode<210.5?texture(name40,UV).rgb:(mode<212.?texture(name28,UV).rgb:texture(wine,UV).rgb);
		EMISSION=pow(base,vec3(2.2))*.22;
	}
	if(use_paint && mode>=114. && mode<145.){
		float edge=smoothstep(.184,.942,1.-UV.y);
		float light=smoothstep(.24,.87,edge+.19*raw.r+.12*raw.g);
		vec3 rim=mix(vec3(.014,.025,.034),vec3(.156,.121,.042),light);
		base=base*mix(vec3(.833,.893,.934),vec3(1.045,1.027,.967),light)+rim*.149;
		if(mode<123.)base+=vec3(.036,.059,.071)*(1.-smoothstep(.131,.443,max(base.r,base.g)));
		EMISSION+=rim*(.052+.044*edge);
	}
	if(mode>174.5 && mode<177.5)EMISSION=base*.49;
	ALBEDO=pow(max(base,vec3(.006)),vec3(2.2));
}
