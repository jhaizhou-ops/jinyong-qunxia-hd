shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D zones:filter_linear_mipmap,repeat_disable;
uniform sampler2D paper:filter_linear_mipmap,repeat_enable;
uniform vec2 actor;
uniform vec2 course;
uniform sampler2D voyage_field:filter_linear_mipmap,repeat_disable;
uniform float phase;
uniform sampler2D exposure_map:filter_linear_mipmap,repeat_disable;
uniform float moving;
uniform float near_water;
uniform bool dragon_finish=false;
uniform sampler2D foreshore:filter_linear_mipmap,repeat_disable;
uniform sampler2DArray pigment:filter_linear_mipmap,repeat_enable;
#include "res://play/travel/relief/mist.gdshaderinc"
varying vec2 world;
void vertex(){
	world=(MODEL_MATRIX*vec4(VERTEX,1.)).xz;
}
void fragment(){
	vec2 g=world;
	vec2 st=((world+.5)*4.+.5)/1921.;
	float depth=clamp((.5-texture(zones,st).a)*10.5,0.,6.);
	float a=texture(paper,g*vec2(.019,.108)+vec2(phase*.016,phase*.029)).r;
	float b=texture(paper,g*vec2(.045,.175)-vec2(-.004,phase*.035)).r;
	float c=texture(paper,g/43.+vec2(.0,phase*.009)).r;
	float ridge=smoothstep(.741,.95,.49*a+.51*b);
	// Break up the bright chart contour with the same moving wind field
	// as the close view. The depth field and the wet footprint stay fixed.
	float strand_light=smoothstep(.374,.703,.62*a+.28*b+.21*c);
	vec3 bank=mix(vec3(.24,.479,.46),vec3(.322,.675,.612),strand_light);
	vec3 tint=mix(bank,vec3(.025,.251,.34),1.-exp(-depth*.54));
	tint+=.087*(a+b-1.)+.13*(c-.5)+ridge*vec3(.36,.36,.31);
	float shore=depth+.16*(a+b-1.)+.15*sin(phase*1.9+8.*c);
	tint+=vec3(.288,.284,.231)*exp(-pow(abs(shore-.34)*5.6,2.))*(.084+.84*strand_light);
	tint+=vec3(.118,.144,.126)*exp(-pow(abs(shore-.89)*5.3,2.))*(.21+.47*b);
	if(near_water>.001){
		float wind=texture(paper,g*vec2(.161,.73)+vec2(.012,-.059)*phase).g;
		float edge=depth+.16*(wind-.5)+.073*sin(phase*1.8+9.*a);
		float low=1.-smoothstep(.08,1.07,edge);
		float froth=(1.-smoothstep(.014,.151,abs(edge-.218)))*smoothstep(.28,.66,wind+.15*a);
		vec3 lake=mix(vec3(.106,.316,.377),vec3(.343,.619,.544),exp(-.608*depth));
		lake=mix(lake,vec3(.616,.61,.412),low*.52);
		lake+=.08*(wind+a-1.)+.13*(c-.51)+vec3(.364,.353,.301)*froth;
		lake+=vec3(.35,.351,.283)*smoothstep(.682,.862,.56*wind+.44*b);
				// Offshore currents, shallows, wind streaks. Use continuous chart space.
		vec4 swell=texture(voyage_field,(world+.5)/480.);
		float reach=smoothstep(.144,.84,swell.b+.044*(b-.5));
		float plume=smoothstep(.241,.775,swell.r+.134*(a-.5)+.137*(wind-.5));
		vec2 fetch=vec2(.924*world.x+.388*world.y,-.388*world.x+.924*world.y);
		float chop=texture(paper,vec2(fetch.x*.232+.027*phase,fetch.y*1.12+.112*phase)+.23*vec2(b,c)).r;
		float shimmer=texture(paper,vec2(fetch.x*.538-.031*phase,fetch.y*2.429-.15*phase)+.36*vec2(c,a)).g;
		vec2 front=vec2(fetch.x*.121,fetch.y*.67+phase*.104+.26*a);
		float lip=texture(paper,front+vec2(.013*phase,0.)).g;
		float white=smoothstep(.673,.806,lip*.43+.36*chop+.21*shimmer);
		vec3 current=mix(vec3(.116,.494,.483),vec3(.035,.208,.329),reach);
		current+=vec3(.038,.079,.063)*(plume-.48)*1.51;
		current+=.051*(chop+wind-1.)+.036*(a+b-1.);
		float stripe=smoothstep(.671,.874,.58*chop+.42*shimmer);
		float glint=smoothstep(.755,.898,.69*shimmer+.31*wind);
		current+=vec3(.367,.462,.445)*(stripe+glint)*(.17+.67*plume);
		current+=vec3(.172,.222,.217)*white;
		current+=vec3(.072,.086,.084)*(lip-.51);
		float strand=1.-smoothstep(.029,.117,abs(edge-.615-.129*chop));
		lake=mix(lake,current,smoothstep(.452,1.64,edge)*.824);
		lake+=vec3(.229,.286,.231)*strand*max(0.,shimmer-.271);

		tint=mix(tint,lake,near_water*.826);
	}
		// Woven current traces slide past one another. Strong paint pigment only
	// in sparse streaks. Shared shore material is visible under shoal water.
	if(near_water>.001){
		vec2 stream=vec2(.982*g.x+.190*g.y,.982*g.y-.190*g.x);
		vec2 eddy=vec2(a-.5,b-.5);
		vec3 flow1=texture(pigment,vec3(stream*vec2(.093,.079)+eddy*.032+phase*vec2(.009,-.018),6.)).rgb;
		vec3 flow2=texture(pigment,vec3(g*vec2(.133,.18)-eddy*.046+phase*vec2(-.021,.008),6.)).rgb;
		float salinity=smoothstep(.25,2.53,depth);
		vec3 current_paint=mix(flow1,flow2,smoothstep(.21,.827,a*.53+c*.47));
		float pattern=(current_paint.g-.635)*.463+.263*(flow2.r-.13);
		vec3 inks=mix(vec3(.337,.573,.486),vec3(.108,.341,.41),salinity);
		inks+=vec3(.749,.984,1.039)*pattern;
		inks+=vec3(.036,.104,.089)*(c-.5);
		float flicker=smoothstep(.709,.946,flow2.g*.64+flow1.g*.28 + b*.11);
		float lit=smoothstep(.54,.786,flow1.g+.164*(b-.52));
		inks+=vec3(.416,.437,.393)*flicker*lit;
		float shelf=1.-smoothstep(.017,.865,depth);
		if(shelf>.001){
			vec3 pebbles=texture(pigment,vec3(g*.302+eddy*.036+vec2(.012*(flow1.g-.4)),5.)).rgb;
			inks=mix(inks,pebbles*vec3(.715,.961,1.12),shelf*.764);
		}
		float backwash=depth+.135*(b-.5)+.059*sin(phase*1.21+flow1.g*6.+a*3.);
		float surf=(1.-smoothstep(.014,.145,abs(backwash-.221)))*smoothstep(.274,.768,a+flow1.r*1.4);
		inks+=vec3(.284,.317,.254)*surf;
		float foam_pattern=texture(pigment,vec3(stream*.145+eddy*.027+vec2(.008,-.014)*phase,9.)).g;
		float gauze=smoothstep(.031,.205,depth)*(1.-smoothstep(.251,.913,depth));
		inks+=vec3(.383,.407,.362)*gauze*smoothstep(.18,.78,foam_pattern)*(.34+.68*strand_light);
		inks+=vec3(.113,.147,.144)*(1.-gauze)*smoothstep(.74,.976,foam_pattern)*lit;
		tint=mix(tint,inks,near_water*.727);
		vec2 drift=vec2((flow1.g-.635)*.76+.29*(a-.5),(flow2.r-.13)*1.06+.23*(b-.51));
		vec2 reflection_uv=(world+.5+drift)/480.;
		vec2 shadow=texture(exposure_map,reflection_uv).rg;
		float e=smoothstep(.16,.53,depth)*(1.-smoothstep(1.02,2.311,depth));
		float silhouette=smoothstep(.142,.834,shadow.g+.164*(flow2.g-.635))*e;
		float shade_strength=clamp(.328*silhouette+.221*shadow.r,0.,.433);
		// Keep the calm gaps between the crests in a quieter jade.
		float ebb=(1.-smoothstep(.02,.872,depth))*(1.-smoothstep(.25,.717,foam_pattern+.21*(b-.5)));
		tint=mix(tint,vec3(.241,.489,.427)+vec3(.128,.177,.153)*(flow1.g-.5),ebb*.386);
		vec3 lee=tint*vec3(.48,.58,.683)+vec3(.012,.023,.013);
		tint=mix(tint,lee,near_water*shade_strength);
		float sunset=smoothstep(.801,.992,flow2.g+.194*(flow1.g-.635))*smoothstep(.516,.922,c+.127*b);
		tint+=near_water*vec3(.182,.124,.063)*(1.-shade_strength)*sunset;
	}

	// Broken water at the approaches to the outlying shoals. No concentric
	// rectilinear wavefront; gaps and white water follow the local bathymetry.
	float rim=max(abs(g.x-239.5),abs(g.y-239.5))-240.;
	if(rim>-2.74){
		vec4 f=texture(headlands,(g-239.5)/544.+.5);
		float d=length(max(abs(g-239.5)-240.,vec2(0.)));
		float current=texture(paper,g*vec2(.48,.793)+vec2(.016,-.089)*phase).g;
		vec2 surf_uv=g*vec2(.173,.315)+vec2(0.,phase*.023)+.09*vec2(b,current);
		vec3 chop=texture(pigment,vec3(surf_uv,6.)).rgb;
		float edge=smoothstep(-1.88,1.39,rim+.92*(a-.51)+.72*(b-.47)+.84*(f.g-.41));
		float surge=clamp(.56*f.g+.326*chop.g+.22*current,0.,1.);
		float flecks=smoothstep(.078,.67,chop.r);
		vec3 deep=mix(tint,vec3(.045,.202,.293),.52);
		vec3 jade=mix(deep,vec3(.157,.433,.457),.66*smoothstep(.21,.98,surge));
		jade+=.096*(current-.47)+.16*(chop.g-.635);
		vec2 q=vec2(g.x*.159-.061*g.y,g.y*.28+.17*g.x);
		float lace=texture(pigment,vec3(q+.124*vec2(a,current)+vec2(.017,-.021)*phase,9.)).g;
		float breakage=smoothstep(.19,.84,f.g+.28*(b-.51));
		float white=.547*flecks+.39*smoothstep(.18,.793,lace);
		jade+=vec3(.611,.679,.657)*(.23+.9*breakage)*white;
		tint=mix(tint,jade,edge);
		tint=mix(tint,mists(g,d),f.a);
	}
	// Hand-finished island shores follow the real coastal depth. Keep the
	// ship, the contact shadow and the wake on top of the shoals.
	if(dragon_finish && depth<1.54 && near_water>.001){
		float beach=max(0.,1.-2.*texture(foreshore,st).a);
		if(beach>.001){
			vec3 chips=texture(pigment,vec3(g*.34+vec2(a,b)*.055,5.)).rgb;
			float tide=depth+.084*(a+b-1.)+.026*sin(phase*1.35+g.x*3.23+g.y*1.66+chips.g*3.);
			float pool=(1.-smoothstep(.3,1.33,tide))*beach*near_water;
			vec3 jade=mix(vec3(.228,.513,.426),vec3(.085,.433,.437),smoothstep(.12,.86,depth));
			float lace=(1.-smoothstep(.009,.079,abs(tide-.151)))*smoothstep(.266,.674,chips.g+.133*b);
			tint=mix(tint,jade*(.764+.48*chips.g),.45*pool);
			tint+=vec3(.332,.35,.292)*lace*pool;
		}
	}
	vec2 rel=g-actor;
	float wake=-dot(rel,course);
	float side=abs(dot(rel,vec2(course.y,-course.x)));
	// The squared stern and flared prow have different waterlines.
	float stern=clamp(wake/1.23,-1.,1.);
	float beam=.402*(1.-.37*pow(max(stern,0.),3.)-.975*pow(max(-stern,0.),2.22));
	float length_mask=1.-smoothstep(1.14,1.38,abs(wake));
	float ripple=.033*(b-a)+.012*sin(phase*2.81+wake*13.);
	float kiss=abs(side-beam+ripple);
	tint*=1.-.68*length_mask*(1.-smoothstep(beam*.68,beam+.213,side));
	tint+=length_mask*(1.-smoothstep(.0,.097,kiss))*vec3(.23,.313,.32)*(.46+.52*b);
	vec2 shadow_uv=vec2(dot(rel,course),dot(rel,vec2(-course.y,course.x)));
	float cast=length((shadow_uv-vec2(-.22,.129))*vec2(.76,1.933));
	tint*=1.-.294*(1.-smoothstep(.579,1.29,cast));
	float drive=moving*smoothstep(-1.22,-.63,wake)*(1.-smoothstep(1.22,3.74,wake));
	vec2 foam_uv=vec2(wake*.39-phase*.247,(side+.107*a)*1.62);
	float foam=texture(paper,foam_uv).r;
	float ripple_line=side-.297-.248*(wake+.52)+.108*(b-.5)+.064*(foam-.5);
	float trace=1.-smoothstep(.008,.177,abs(ripple_line));
	float aeration=smoothstep(.108,.829,foam+.22*a);
	float churn=smoothstep(.95,1.34,wake)*(1.-smoothstep(.034,.51,side))*aeration;
	tint+=drive*vec3(.409,.502,.44)*(trace*aeration+.63*churn);
	ALBEDO=pow(max(tint,vec3(.005)),vec3(2.2));
}
