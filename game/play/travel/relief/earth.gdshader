shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;
uniform sampler2D grass:filter_linear_mipmap,repeat_enable;
uniform sampler2D earth:filter_linear_mipmap,repeat_enable;
uniform sampler2D cliff:filter_linear_mipmap,repeat_enable;
uniform sampler2D granite:filter_linear_mipmap,repeat_enable;
uniform sampler2D headlands:filter_linear,repeat_disable;
uniform sampler2D terrain: filter_linear, repeat_disable;
uniform sampler2D zones: filter_linear_mipmap,repeat_disable;
uniform sampler2D land: filter_linear,repeat_disable;
uniform sampler2D paper: filter_linear_mipmap,repeat_enable;
uniform sampler2D paths: filter_linear_mipmap,repeat_disable;
uniform vec2 actor;
uniform sampler2D voyage_field:filter_linear_mipmap,repeat_disable;
uniform float phase;
uniform float regional;
uniform bool dragon_finish=false;
uniform float trail_mix;
uniform sampler2D district_ground:filter_linear_mipmap,repeat_disable;
uniform sampler2D valley:filter_linear_mipmap,repeat_disable;
varying vec3 wp;
varying vec2 st;
float height_at(vec2 p){
	return textureLod(terrain,p,0.).r;
}
void vertex(){
	vec2 g=(MODEL_MATRIX*vec4(VERTEX,1.)).xz;
	st=(g+.5)/480.;
	vec2 t=(st*1920.+.5)/1921.;
	vec2 off=vec2(1./1921.,0.);
	VERTEX.y=height_at(t);
	wp=vec3(g.x,VERTEX.y,g.y);
	NORMAL=normalize(vec3(height_at(t-off)-height_at(t+off),.50,height_at(t-off.yx)-height_at(t+off.yx)));
}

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

uniform sampler2DArray pigment:filter_linear_mipmap,repeat_enable;
uniform sampler2D exposure_map:filter_linear_mipmap,repeat_disable;
uniform sampler2D inkfield:filter_linear_mipmap,repeat_disable;
vec3 pigment_at(vec2 uv,float id){
	return texture(pigment,vec3(uv,id)).rgb;
}
#include "res://play/travel/relief/stone.gdshaderinc"
vec3 paint_ground(vec2 g,vec3 n,vec2 uv){
	// Chart coordinates throughout. No UV restart at mesh, LOD or biome boundaries.
	vec3 broad=texture(paper,g*.031).rgb-.5;
	vec3 pool=texture(paper,g*.146+vec2(.076,-.145)).rgb-.5;
	vec3 dust=texture(paper,g*.691+pool.gb*.129).rgb-.5;
	vec2 drift=.238*pool.rg+.089*dust.rg+.14*broad.gb;
	vec2 data_uv=uv+drift/480.;
	vec2 shade=texture(exposure_map,uv).rg;
	vec4 climate=texture(land,data_uv);
	vec4 district=texture(voyage_field,data_uv);
	vec4 survey=texture(zones,(uv*1920.+.5)/1921.);
	vec2 local=texture(inkfield,uv+(.13*pool.rg+.055*dust.gb)/480.).rg;
	vec4 yard=texture(district_ground,(uv*1920.+.5+dust.rg*.33)/1921.);
	vec2 q=(g-vec2(152.,204.))/64.;
	float valley_weight=regional*smoothstep(.0,.096,min(min(q.x,q.y),min(1.-q.x,1.-q.y)));
	vec4 valley_map=texture(valley,q+.002*pool.rg);
	float arid=smoothstep(.013,.969,climate.g);
	float snow=smoothstep(.027,.987,climate.b);
	float sweep=dot(g,vec2(.736,-.574))+1.65*district.g+.536*broad.g;
	float cliff_face=1.-smoothstep(.47,.878,abs(n.y));
	float cliff_age=smoothstep(.185,.9,survey.r+.146*pool.g+.085*dust.r);
	float exposed=max(cliff_face,cliff_age*.82);
	float south=smoothstep(119.,314.,g.y+36.*broad.r+19.*pool.g);
	float moisture=smoothstep(.206,.834,district.r+.131*pool.g+.28*broad.r);
	float glade=smoothstep(.163,.808,district.g+.156*pool.b);
	float season=clamp(.38*survey.b+.41*(1.-moisture)+.24*glade-.116*south+.165*pool.r,.025,.94);
	float windfall=smoothstep(.298,.78,season+.083*dust.r);
	// Two non-commensurate rotations: short blades over broad, quiet value masses.
	vec2 p=g+drift*.57;
	vec3 turf=pigment_at(p*.189,0.);
	vec3 bank_grass=pigment_at(vec2(.264*p.x+.174*p.y,.174*p.x-.264*p.y),0.);
	vec3 leaf=mix(turf,bank_grass,.159+.59*smoothstep(-.234,.243,pool.r+.36*broad.g));
	float value=dot(leaf,vec3(.29,.57,.14))-.506;
	vec3 olive=mix(vec3(.194,.348,.238),vec3(.633,.559,.282),season);
	olive+=vec3(-.062,.019,.026)*south;
	vec3 meadow=olive*(1.+value*1.03)+.212*(leaf-vec3(.478,.607,.19));
	meadow=mix(meadow,meadow*.45+leaf*vec3(.46,.436,.452),.405*(1.-season));
	meadow=mix(meadow,vec3(.227,.355,.196)*(1.+value),valley_weight*valley_map.g*.71);
	meadow+=.124*vec3(.327,.208,.061)*windfall;
	vec2 soil_uv=vec2(.225*p.x-.076*p.y,.076*p.x+.225*p.y);
	vec3 gravel=pigment_at(soil_uv,1.);
	vec3 soil=(vec3(.516,.399,.242)+(gravel-vec3(.878,.691,.385))*.806)*(.929+.114*glade);
	float erosion=smoothstep(.207,.91,climate.a+.26*pool.r+.32*value);
	meadow=mix(meadow,soil,.405*erosion);
	vec3 dry=meadow;
	if(arid>.0){
		vec3 sand=pigment_at(g*.094+pool.rg*.024,3.);
		float edge=sin(sweep*1.61+pool.g*.59);
		dry=mix(dry,sand*vec3(.838,.811,.929)*(.975+.024*edge+.127*broad.g+.057*pool.g),arid);
	}
	if(snow>.0){
		vec3 frost=pigment_at(vec2(.126*g.x+.037*g.y,.126*g.y-.037*g.x)+.033*pool.gb,2.);
		vec3 chalk=(frost-vec3(.906,.905,.912))*1.085+vec3(.721,.779,.843);
		dry=mix(dry,chalk*(.965+.084*glade+.068*broad.r),snow);
	}
	vec3 c=dry;
	float waterline=1.-smoothstep(.014,.259,wp.y+.094*pool.r+.037*dust.g);
	if(waterline>.0){
		vec3 gravel_bank=pigment_at(g*.302+drift*.172,5.);
		vec3 silt=mix(gravel_bank*vec3(.612,.739,.881),gravel_bank*vec3(.953,.916,1.03),smoothstep(.021,.163,wp.y));
		c=mix(c,mix(silt,dry,.68*snow),.898*waterline);
	}
	if(exposed>.0){
		vec3 base=ridge_paint(wp,n,arid,snow,pool.rg,broad.rg);
		float lip=smoothstep(.64,.971,n.y+.159*pool.g+.092*dust.r);
		float vegetation=smoothstep(.27,.788,moisture+.34*pool.r+.123*broad.g);
		vec3 cover=mix(meadow*.864,dry,clamp(snow+arid,0.,1.));
		float cap=lip*mix(.29,.655,vegetation)*(1.-arid);
		// A low band of wild growth breaks the wall-to-field junction.
		float toe=(1.-smoothstep(.82,1.61,wp.y+.204*pool.g))*(1.-snow)*(1.-arid);
		cap=max(cap,toe*smoothstep(.14,.65,n.y+.277*dust.g)*.378);
		base=mix(base,cover,max(cap,.657*lip*snow));
		exposed=smoothstep(.02,.883,exposed+.106*dust.r);
		c=mix(c,base,exposed);
	}
	// The red field is distance from a rounded centreline. Wear, gravel and tufts
	// share its coordinates; the green field comes from actual plant/stone roots.
	float paint=local.r+.093*dust.g+.385*(gravel.r-.878)-.149*value;
	float road=smoothstep(.553,.863,paint);
	float shoulder=smoothstep(.287,.744,paint);
	float trace=smoothstep(.026,.384,valley_map.b+.057*dust.g+.051*pool.r);
	road=mix(road,trace,valley_weight);
	road=max(road,yard.g*.97);
	float wear=smoothstep(.78,.98,local.r+.046*dust.r);
	vec3 lane=mix(soil*.862,soil*1.162,wear);
	lane=mix(lane,lane*vec3(1.263,1.123,.967),arid);
	lane=mix(lane,dry*.848,snow*.773);
	c=mix(c,soil*(.815+.29*leaf.g),.417*shoulder*(1.-snow)*(1.-cliff_face));
	c=mix(c,lane,.949*road*(1.-cliff_face)*(1.-.79*waterline));
	// The local ramp uses the spare blue channel of the existing ground
	// page. Its coordinates are world-locked even during zoom.
	if(dragon_finish){
		if(snow>.15 && yard.b>.044 && yard.a<.998){
			vec3 flake=pigment_at(vec2(.318*g.x+.063*g.y,.191*g.y-.163*wp.y)+.03*pool.rg,14.);
			float edge=smoothstep(.22,.457,yard.b)*snow*(1.-cliff_face);
			c=mix(c,flake*vec3(.918,.996,1.055),.39*edge);
		}
		float stones=smoothstep(.475,.88,yard.b);
		if(stones>.001){
			vec2 steps=vec2(2.43,3.96)*(g+.022*pool.gr);
			steps.x+=.5*mod(floor(steps.y),2.);
			vec2 face=fract(steps);
			vec2 edge=min(face,1.-face);
			float e=min(edge.x,edge.y);
			float joint=smoothstep(.023,.098+min(.23,fwidth(e)*.43),e);
			float sky=1.-smoothstep(.05,.16,face.y);
			vec3 slab=vec3(.56,.491,.372)+.21*(gravel-vec3(.85,.66,.345))+.066*pool.g;
			c=mix(c,slab*(.734+.252*joint+.116*sky),stones*.83);
		}
		float beach=max(0.,1.-2.*yard.a);
		if(beach>.001){
			vec3 shingle=texture(pigment,vec3(g*.312+drift*.089,5.)).rgb;
			float wet=1.-smoothstep(.054,.278,wp.y+.091*pool.g+.045*dust.g);
			vec3 shore=mix(vec3(.641,.497,.262),vec3(.246,.292,.219),wet);
			c=mix(c,shore*(.677+.624*shingle.g+.131*dust.g),.44*beach*(1.-cliff_face));
		}
	}
	// Contact pooling and a broad, slowly shifting veil of light.
	float veil=texture(paper,g/156.+vec2(.0017*phase,.0)).r;
	float root_cover=dragon_finish?smoothstep(.54,1.,yard.a):1.;
	float contact=1.-min(.53,.402*local.g*root_cover+.419*yard.r+.183*district.b*root_cover+.31*valley_weight*valley_map.r*root_cover);
	c*=contact*mix(.742,1.087,survey.g)*(.858+.234*veil+.123*glade+.083*pool.r);
		// Penumbra follows the actual horizon, then opens at the top of the ridge.
	// A narrow warm side of the contour meets blue-green reflected light in shade.
	float cover=shade.r*mix(.37,1.,root_cover);
	float crest=clamp((shade.g-.5)*2.,-1.,1.);
	float shadow=smoothstep(.088,.954,cover+.081*pool.r);
	float sunward=clamp(dot(n,vec3(-.55,.647,.52)),0.,1.);
	float mossy=smoothstep(.282,.764,moisture+.247*pool.g);
	vec3 bounce=vec3(.779,.834,.954)+vec3(.0,.047,.008)*mossy;
	vec3 honey=vec3(1.024,1.008,.96)+vec3(.016,.021,.04)*snow;
	float cloud_light=smoothstep(.252,.796,.48*veil+.321*district.g+.199*glade);
	float gate=1.-.246*valley_weight;
	float openness=(1.-.31*shadow)*(.8+.2*sunward);
	c*=mix(vec3(1.),mix(honey,bounce,shadow),gate);
	c*=1.+gate*(.163*crest+.108*(cloud_light-.42)+.146*(openness-.83));
	c+=gate*shadow*vec3(.014,.032,.046)*(.52+.48*moisture);

	// Blend scree into the last texels without moving the physical surface.
	float margin=240.-max(abs(g.x-239.5),abs(g.y-239.5));
	if(margin<4.){
		vec4 f=texture(headlands,(g-239.5)/544.+.5);
		float reach=.27+2.516*f.g+1.22*pool.g+.82*dust.g;
		float bed=1.-smoothstep(.04,max(.25,reach),margin+.19*dust.b);
		vec3 stone=pigment_at(g*.216+pool.gr*.031,13.)*vec3(.74,.722,.797);
		vec3 ice=pigment_at(vec2(.193*g.x+.014*g.y,.131*g.y-.139*wp.y),14.);
		stone=mix(stone,ice*vec3(1.,1.03,1.06)+.095*dust.r,snow);
		c=mix(c,stone,bed*mix(.551,1.,f.g))*(1.-bed*(.087+.129*f.g));
	}
	vec2 foot=(g-actor)*vec2(2.12,3.);
	c*=1.-.49*exp(-dot(foot,foot)*2.);
	c*=1.-.048*snow;
	c=mix(c,c*vec3(.965,.99,1.052),.483*(1.-arid));
	// Preserve ochre transitions across the bright shoulders, rather than
	// saturating the red channel of an entire dune.
	vec3 excess=max(c-vec3(.592,.546,.493),vec3(0.));
	c-=arid*excess*excess/(excess+vec3(.273,.455,.615))*vec3(.656,.808,.521);
	return max(c,vec3(.008));
}

#include "res://play/travel/relief/talus.gdshaderinc"
void fragment(){
	float ink=smoothstep(.006,.152,trail_mix);
	vec3 n=normalize((INV_VIEW_MATRIX*vec4(NORMAL,0.)).xyz);
	vec3 painted=vec3(0.);
	if(ink>.0)painted=paint_ground(wp.xz,n,st);
	if(ink>=1.){
		vec3 micro=texture(paper,wp.xz*.62).rgb-.5;
		NORMAL=normalize(NORMAL+vec3(micro.r,micro.g,.0)*.175);
		ALBEDO=pow(max(painted*.976,vec3(.005)),vec3(2.2));
	}else{

	vec2 g=wp.xz;
	vec3 macro=texture(paper,g/37.).rgb-.5;
	vec3 wash=texture(paper,g/8.).rgb-.5;
	vec3 grain=texture(paper,g/2.1).rgb-.5;
	vec4 zone=texture(zones,(st*1920.+.5)/1921.);
	vec4 m=texture(land,st+(wash.rg*.18+macro.rg*.38)/480.);
	float flor=clamp(zone.b+.33*macro.r+wash.r*.17,0.,1.);
	float steep=smoothstep(.11,.83,zone.r+.21*wash.r+.18*macro.g);
	float path=texture(paths,st+(wash.rg*.13+grain.rg*.07)/480.).r;
	// Filter the real track, not the logical grid. Wide footprint softens staircase bends.
	if(trail_mix>.01 && regional<.999){
		vec2 lane_uv=st+(wash.rg*.256+grain.rg*.111+macro.rg*.148)/480.;
		float lane_bias=textureLod(paths,lane_uv,2.65).r;
		float core=textureLod(paths,lane_uv,1.16).r;
		float width_shift=clamp(.774+wash.g*.156+.151*grain.r,.55,.971);
		float earth_path=mix(lane_bias*1.097,core,.31)*width_shift;
		path=mix(path,earth_path,trail_mix*(1.-regional)*.851);
	}
	float loam=smoothstep(.16,.97,m.a+macro.r*.60+wash.r*.32);
	vec3 herb=texture(grass,g*.34+macro.rg*.025).rgb;
	vec3 dirt=texture(earth,g*.21+macro.rg*.025).rgb;
	vec3 soil=texture(granite,g*.23).rgb;
	vec3 green=mix(vec3(.154,.29,.195),vec3(.697,.665,.34),flor);
	green*=.69+vec3(.69,.44,.83)*herb;
	green=mix(green,mix(vec3(.68,.573,.367),dirt*.77,.62)+macro.r*.11,loam*.54);
	float dune=sin((g.y*.84+g.x*.47)*3.1+macro.r*1.75+wash.r*.23);
	vec3 sand=mix(vec3(.75,.46,.23),vec3(.98,.821,.52),dune*.27+.56);
	if(trail_mix>.01 && m.g>.05){
		float arc=dot(g,vec2(.403,.741))+macro.r*4.5+wash.r*.87;
		float streak=sin(arc*2.29+wash.g*.628);
		float ridge=sin(arc*6.12+1.08*streak);
		vec3 warm=mix(vec3(.735,.511,.293),vec3(.952,.789,.531),.52+.183*streak+.069*ridge+.238*macro.g);
		sand=mix(sand,warm*(.811+.343*dirt.r),trail_mix);
	}
	green=mix(green,sand,m.g);
	float stripes=texture(paper,vec2((g.x+g.y)*.068,wp.y*.14+g.x*.057)).r;
	vec3 face=texture(cliff,vec2(g.x+g.y*.51,wp.y+g.y*.61)*.37).rgb;
	vec3 rock=mix(vec3(.22,.28,.27),vec3(.73,.678,.54),clamp(stripes+macro.r*.53+wash.r*.29,0.,1.));
	rock=mix(rock,vec3(.69,.42,.235)+macro.r*.32,m.g);
	rock=mix(rock*.74,face*vec3(.76,.77,.74),.5);
	green=mix(green,rock,steep);
	float cap=clamp(m.b+smoothstep(3.6,5.7,wp.y+macro.r),0.,1.);
	green=mix(green,vec3(.835,.911,.95)+macro.r*.12,cap*(1.-steep*.62));
	green=mix(green,vec3(.88,.772,.55),1.-smoothstep(.03,.21,wp.y));
	green=mix(green,vec3(.47,.35,.19)+wash.r*.18,smoothstep(.018,.20,path)*.77);
	green=mix(green,vec3(.33,.265,.168)+wash.r*.14+dirt*.34+soil*.17,smoothstep(.18,.42,path));
	float detail=macro.g*.12+wash.g*.135+grain.g*.083+grain.b*.042+macro.r*.045;
	float cloud=texture(paper,g/216.+vec2(.0025*phase,.0)).r;
	vec3 c=(green+detail*.72)*mix(.65,1.07,zone.g)*(.92+cloud*.15);
	vec2 st2=(g-vec2(152.,204.))/64.;
	float border=regional*smoothstep(.0,.09,min(min(st2.x,st2.y),min(1.-st2.x,1.-st2.y)));
	if(border>.001){
		vec4 map=texture(valley,st2+vec2(wash.g,grain.g)*.002);
		vec3 meadow=mix(vec3(.157,.286,.225),vec3(.545,.572,.292),smoothstep(.13,.79,flor));
		meadow*=.73+herb*vec3(.56,.42,.61);
		meadow=mix(meadow,vec3(.181,.257,.152),map.g*.87);
		meadow=mix(meadow,vec3(.478,.389,.254)*(.64+dirt*.78),map.a*.61);
		vec3 facet=abs((INV_VIEW_MATRIX*vec4(NORMAL,0.)).xyz);
		vec3 contour=texture(cliff,vec2(g.y*.29+g.x*.07,wp.y*.54+g.y*.047)).rgb;
		vec3 crossface=texture(granite,vec2(g.x*.41-g.y*.18,wp.y*.37+g.x*.087)).rgb;
		vec3 strata=mix(contour,crossface,facet.z);
		strata=mix(strata,face*.85,facet.y*.83);
		vec3 ledge=mix(vec3(.164,.238,.193),strata*.69,.55);
		ledge*=.68+.37*smoothstep(.29,.64,macro.r+.5);
		ledge=mix(ledge,vec3(.14,.25,.18),smoothstep(.16,.4,grain.r+wash.r)*.72);
		meadow=mix(meadow,ledge,steep*(1.-.22*map.g));
		float way=smoothstep(.055,.44,map.b+grain.b*.082+wash.r*.093+macro.r*.035);
		vec3 track=vec3(.186,.135,.094)+dirt*.405+soil*.173+wash.r*.13;
		meadow=mix(meadow,track,way);
		meadow=(meadow+detail*.88)*(.76+.33*zone.g)*(.82+.34*cloud)*(1.-map.r*.65);
		c=mix(c,meadow,border);
	}
	if(trail_mix>.001 && m.b>.05){
		vec3 ice=mix(vec3(.541,.656,.694),vec3(.964,.953,.914),.71+macro.r*.392+grain.r*.083);
		c=mix(c,ice*(.72+.33*zone.g),.37*m.b*trail_mix*(1.-steep)*(1.-path));
	}
	// The colour mask follows DOS mountain cells, not the actual face.
	// Include steep cut banks outside the mask and reject stretched top-down sand.
	vec3 world_n=normalize((INV_VIEW_MATRIX*vec4(NORMAL,0.)).xyz);
	float wall=1.-smoothstep(.39,.808,abs(world_n.y));
	float cliff_weight=max(wall,smoothstep(.18,.85,steep)*.62);
	if(trail_mix>.001 && cliff_weight>.005){
		vec3 stone=ledge_stone(wp,world_n,mix(c,vec3(.343,.372,.371),wall));
		float crag=trail_mix*cliff_weight*(1.-smoothstep(.05,.36,path)*(1.-wall));
		crag*=1.-.84*clamp(max(m.g,m.b),0.,1.)*(1.-.35*wall);
		vec3 strike=texture(schist,vec2(wp.z*.48+wp.x*.593,-wp.y*.485+wp.z*.102)+.073*macro.rg).rgb;
		float dark=smoothstep(.17,.59,strike.g);
		c=mix(c,stone*(.784+.294*dark+.18*zone.g),crag);
	}
	// Local slopes carry wind scouring, sediment and damp margins without UV islands.
	float bias=trail_mix*(1.-border);
	if(bias>.002){
		float crust=smoothstep(.37,.89,world_n.y+grain.g*.11+wash.g*.21);
		vec3 foundation=texture(district_ground,(st*1920.+.5+grain.rg*.54)/1921.).rgb;
		float arid=m.g;
		float snow=m.b;
		if(snow>0.){
			float vein=sin(dot(g,vec2(.96,1.71))+macro.r*7.+wash.r*.98);
			vec3 winters=mix(vec3(.412,.521,.623),vec3(.948,.952,.923),clamp(.72*crust+.22*zone.g+macro.g*.41+.054*vein+grain.g*.12,0.,1.));
			c=mix(c,winters,snow*.58*bias*(1.-smoothstep(.1,.62,path)));
		}
		if(arid>0.){
			vec3 oxide=vec3(.216,.127,.053)+vec3(.88,.685,.436)*dot(c,vec3(.29,.61,.1));
			c=mix(c,oxide,bias*arid*cliff_weight*.61);
		}
		float bank=1.-smoothstep(.021,.245,wp.y+wash.r*.088+grain.r*.052);
		vec3 wet=vec3(.156,.154,.105)+dirt*vec3(.68,.615,.49)+grain.g*.053;
		c=mix(c,wet,bias*bank*.84*(1.-snow));
		float lane=smoothstep(.057,.365,path+.118*grain.g+.078*wash.g);
		vec3 lane_tint=mix(vec3(.414,.311,.182),vec3(.654,.702,.727),snow);
		float wheel=smoothstep(.28,.37,path)*(1.-smoothstep(.39,.48,path));
		c=mix(c,lane_tint*(.58+.29*zone.g+.51*dirt.g+grain.b*.14-.105*wheel),bias*lane*.62);
		float ramp=foundation.g*(.79+.19*wash.r+.13*grain.g);
		c=mix(c,mix(vec3(.318,.254,.176),vec3(.53,.583,.612),snow)*(.86+.51*dirt.r+.11*grain.g),bias*ramp);
		c*=1.-.415*foundation.r*bias;
		c*=1.+bias*vec3(-.043,.007,.032)*(1.-arid)*(1.-snow);
	}
		// Wet hollows, grazed ridgelines, lee-side drifts. All masks are in chart space.
	if(bias>.001){
		vec4 district=texture(voyage_field,st+(.39*wash.rg+.111*grain.gr)/480.);
		float k=bias*district.a;
		float season=smoothstep(98.,328.,g.y+36.*(district.g-.5)+12.*macro.g);
		float wet=smoothstep(.274,.735,district.r+.14*wash.r+.137*macro.r);
		float lowland=1.-smoothstep(.14,1.01,wp.y+.178*grain.g);
		float exposure=smoothstep(.302,.736,district.g+.08*wash.g);
		float lane_fill=smoothstep(.09,.349,path);
		float shield=(1.-wall)*(1.-lane_fill);
		vec3 light_grass=mix(vec3(.715,.579,.289),vec3(.545,.624,.282),season);
		vec3 deep_grass=mix(vec3(.289,.415,.233),vec3(.148,.378,.259),season);
		vec3 middle=mix(light_grass,deep_grass,.135+.679*wet+.121*lowland);
		vec3 sward=texture(grass,vec2(g.x*.49+g.y*.655,g.x*.655-g.y*.49)+wash.gr*.076).rgb;
		middle*=.628+.57*sward+.31*herb.g+.114*grain.g;
		middle=mix(middle,vec3(.387,.326,.196)*(.64+.67*dirt.r),exposure*.275);
		float mead=(1.-m.b)*(1.-m.g)*smoothstep(.067,.34,wp.y);
		c=mix(c,middle*(.727+.3*zone.g),k*mead*shield*.521);
		vec2 bearing=vec2(.675,-.45);
		float gust=dot(g,bearing)+district.g*1.71+.47*macro.g+.236*wash.r;
		vec2 wind_tex=vec2(dot(g,vec2(.45,.675))*.183,gust*1.36);
		float drift=texture(paper,wind_tex).g;
		float line=texture(paper,vec2(wind_tex.x*2.13,gust*3.63)).r;
		float swept=smoothstep(.35,.79,drift+.133*wash.g);
		vec3 snow_ice=mix(vec3(.474,.609,.731),vec3(.971,.95,.885),clamp(.37+.53*exposure+.192*wet+.167*swept,0.,1.));
		snow_ice*=.952+.041*line+.059*drift+.061*grain.r;
		c=mix(c,snow_ice,k*m.b*shield*.589);
		if(m.g>0.){
			vec3 sand_drift=mix(vec3(.627,.369,.186),vec3(.942,.77,.472),.27+.21*wet+.29*exposure+.155*swept);
			sand_drift*=.805+.225*dirt.r+.163*line+.088*grain.g;
			c=mix(c,sand_drift,k*m.g*shield*.606);
		}


		// Irregular road shoulders and fine compacted gravel, not a second road graph.
		if(path>0. || .068*grain.r+.084*wash.g>.03){
			float erosion=smoothstep(.03,.152,path+.068*grain.r+.084*wash.g)*(1.-smoothstep(.136,.366,path));
			float worn=smoothstep(.25,.63,path+grain.r*.067);
			vec3 rut=mix(vec3(.435,.31,.179),vec3(.593,.458,.311),exposure)*(.688+.61*dirt.g+grain.r*.214);
			rut=mix(rut,snow_ice*.748,m.b);
			c=mix(c,rut,k*(1.-wall)*(.365*worn+.319*erosion));
		}
		c*=1.-k*district.b*(.71-.24*wall);
		c*=1.+k*(.165*(wet-.5)+.189*(exposure-.5)+.049*(drift-.5));
		NORMAL=normalize(NORMAL+k*vec3(.058*(line-.5),.078*(drift-.5),0.)*(1.-wall));
	}

	vec2 contact=(g-actor)*vec2(2.12,3.);
	c*=1.-.52*exp(-dot(contact,contact)*2.);
	NORMAL=normalize(NORMAL+vec3(wash.g,grain.g,.0)*.25);
	ALBEDO=pow(max(vec3(.005),mix(c*.96,painted*.976,ink)),vec3(2.2));
	}

	float inner=240.-max(abs(wp.x-239.5),abs(wp.z-239.5));
	if(inner<1.32){
		float wear=texture(paper,wp.xz*.473).r;
		float k=1.-smoothstep(.087,.37+.879*wear,inner);
		ALBEDO*=1.-k;
		EMISSION=pow(max(apron_ink(wp.xz,wp.y),vec3(.001)),vec3(2.2))*k;
	}
}
