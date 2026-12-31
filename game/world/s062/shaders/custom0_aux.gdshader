shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, ambient_light_disabled, fog_disabled;
// 自动生成：custom0（aux），源自场景线 three.js 着色器，勿手改
uniform mat4 viewMatrixU;
uniform vec3 cameraPosition;
uniform float camNear;
uniform float camFar;
uniform sampler2D slatePaint : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform sampler2D shore : filter_linear, repeat_disable;
uniform sampler2D mirrorTex : filter_linear, repeat_disable;
uniform sampler2D waveTex : filter_linear_mipmap, repeat_enable;
uniform mat4 reflection;
uniform float tick;
uniform float span;
uniform vec3 eyeRay;
uniform int mode;
uniform mat4 shadowMatrix;
uniform sampler2D sunMap : filter_nearest, repeat_disable;
uniform vec3 lightDir;
uniform float shadowRes;

vec2 _fy(vec2 uv){return vec2(uv.x,1.-uv.y);}
vec4 _unpack(vec4 t){return vec4(t.r+t.g*(1./256.));}

varying float _pz;

varying float openSea;
varying vec3 lakePos;
void vertex(){bool _cull=false;openSea=CUSTOM0.x;lakePos=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;POSITION=PROJECTION_MATRIX*VIEW_MATRIX*vec4(lakePos,1.); vec4 _vv=INV_PROJECTION_MATRIX*POSITION;_pz=-_vv.z/_vv.w; if(_cull)POSITION=vec4(2.,2.,2.,1.);
}
float sampleVisibility(vec3 p,float bias){
 vec3 s=(shadowMatrix*vec4(p,1.)).xyz*.5+.5;
 if(max(abs(s.x-.5),abs(s.y-.5))>.497)return 1.;
 return step(s.z-bias,_unpack(texture(sunMap,_fy(s.xy))).r);
}
float pcf(vec3 p,vec3 n){
 vec3 s=(shadowMatrix*vec4(p+n*.018,1.)).xyz*.5+.5;
 if(max(abs(s.x-.5),abs(s.y-.5))>.497)return 1.;
 float z=s.z-.00036-(1.-abs(dot(lightDir,n)))*.00036;
 vec2 dx=vec2(1./shadowRes,0.);
 // Estimate the penumbra from local occluder depths; the shade grows softer
 // with the distance from the caster instead of blurring all contact alike.
 float weight=0.,blocker=0.;
 for(int i=0;i<4;i++){
  float a=1.5707963*float(i)+.416;
  float d=z-_unpack(texture(sunMap,_fy(s.xy+dx*vec2(cos(a),sin(a))*1.25))).r;
  float hit=step(.00004,d);
  blocker+=max(0.,d)*hit;weight+=hit;
 }
 float gap=144.*blocker/max(1.,weight);
 float radius=1.07+1.89*smoothstep(.0,6.,gap);
 float valuePCF=0.;
 for(int i=0;i<10;i++){
  float a=2.39996*float(i)+.337;
  vec2 disk=vec2(cos(a),sin(a))*sqrt((float(i)+.5)*.1);
  float dep=_unpack(texture(sunMap,_fy(s.xy+disk*dx*radius))).r;
  valuePCF+=smoothstep(-.00014,.00014,dep-z);
 }
 return .1*valuePCF;

}

float sq(float v){return v*v;}
float sat(float x){return clamp(x,0.,1.);}
vec2 tilt(vec2 x,float t,float shelter){
 vec2 bend=texture(grain,x*.017+vec2(.0017,.0007)*t).ra-.5;
 mat2 a=mat2(vec2(.86,.510),vec2(-.510,.86));
 mat2 b=mat2(vec2(.526,-.850),vec2(.850,.526));
 vec2 swell=texture(waveTex,(a*x+vec2(.05,-.74)*t)*.052+.065*bend).rg-.502;
 vec2 crossSwell=texture(waveTex,(b*x+vec2(.067,.42)*t)*.078+.089*bend.yx).ba-.502;
 vec2 fine=texture(waveTex,(a*x+vec2(-.055,-.34)*t)*.233+.16*bend+.032*swell).ba-.502;
 vec2 result=(swell*.209+fine*.178)*a+crossSwell*.144*b;
 vec2 hair=texture(waveTex,(b*x+vec2(.035,.19)*t)*.485+.041*crossSwell+.121*bend).rg-.502;
 result+=hair*b*.095;
 return result*shelter*.963;
}
vec4 _frag(bool _ff,vec4 _fc){
 vec3 p=lakePos;
 vec2 x=p.xz;float t=tick*.676;
 vec4 coast=texture(shore,clamp(x/64.,vec2(.001),vec2(.999)));
 vec2 distances=coast.rg*vec2(5.25,1.22);
 float bank=distances.x,foot=distances.y;
 float d=mix(bank,5.25,smoothstep(.1,1.4,max(max(-p.x,-p.z),max(p.x-64.,p.z-64.))));
 vec2 drift=texture(grain,x*.012+vec2(-.001,.0015)*t).ra;
 vec2 bed=texture(grain,x*.043).ra;
 float shelter=(.55+.49*smoothstep(.0,2.4,d))*(.74+.49*drift.y);
 vec2 slope=tilt(x,t,shelter*mix(.656,.789,openSea));
 slope+=openSea*vec2(.012,.036)*cos(dot(x,vec2(.31,1.77))-t*1.38+2.*drift.x);
 vec3 n=normalize(vec3(-slope.x,1.,-slope.y));
 vec3 refl=reflect(-eyeRay,n);
 float fres=pow(1.-sat(dot(eyeRay,n)),4.);
 vec2 view=normalize(eyeRay.xz),right=vec2(view.y,-view.x);
 vec2 ref=(reflection*vec4(p,1.)).xy*.5+.5;
 vec2 shake=vec2(dot(slope,right),dot(slope,view));
 float edgeFade=smoothstep(.0,.021,min(min(ref.x,ref.y),min(1.-ref.x,1.-ref.y)));
 vec2 uv=ref+vec2(1.75,5.83)*shake/span*(.09+.91*smoothstep(.0,1.65,d));
 vec4 m=texture(mirrorTex,_fy(uv));
 vec2 smear=vec2(.031,.078)*smoothstep(.0,1.5,d)/span;
 m=m*.62+.19*(texture(mirrorTex,_fy(uv+smear))+texture(mirrorTex,_fy(uv-smear)));
 float mask=sat(m.a*1.4)*edgeFade;
 vec3 reflected=m.rgb/max(.36,m.a);
 float lit=pcf(p,vec3(0.,1.,0.));
 vec3 base=mix(vec3(.035,.212,.245),vec3(.123,.482,.447),smoothstep(.09,.86,.64*bed.x+.36*drift.x));
 // Mineral shallows: rock shelf behind a translucent glaze. More absorption in the lee of a pier.
 vec2 under=x+slope*.71+vec2(.05*bed.y);
 vec2 gravel=texture(grain,under*.294).ra;
 float depth=(.35+.65*smoothstep(.0,2.04,d+.84*(bed.y-.5)+.35*(bed.x-.5)));
 float shallow=(1.-smoothstep(.27,.98,depth))*smoothstep(.0,.46,d);
 vec3 silt=mix(vec3(.131,.356,.291),vec3(.564,.683,.501),smoothstep(.11,.82,gravel.x*.42+bed.y*.46+gravel.y*.12));
 float relief=texture(shore,under/64.).b;
 float shoal=(1.-smoothstep(.58,2.69,d+.85*(bed.y-.51)))*smoothstep(.03,.31,d);
 silt=mix(silt,vec3(.235,.332,.209)+vec3(.47,.43,.28)*relief,shoal*.65);
 base=mix(base,silt,shallow*.486);
 base*=1.+shoal*.36*(relief-.461);
 vec2 uvBed=(vec2(2.,3.)+.005+.99*abs(fract(under*.083)*2.-1.))/4.;
 vec3 rock=texture(slatePaint,abs(fract(under*.213)*2.-1.)).rgb;
 vec3 jade=mix(vec3(.079,.243,.303),vec3(.151,.421,.422),drift.x);
 vec3 shoalTide=mix(rock*vec3(.823,.96,.938),vec3(.233,.441,.408),smoothstep(.0,1.48,d+.257*(relief-.4)));
 jade=mix(shoalTide,jade,smoothstep(1.15,5.19,d+drift.x));
 base=mix(base*vec3(.81,.864,.831),jade,.424+.39*openSea);
 float clouds=texture(grain,x*.006+refl.xz*.214+t*.00068).r;
 float skyLobe=smoothstep(.342,.846,clouds)*(.64+.36*drift.x);
 vec3 sky=mix(vec3(.293,.545,.651),vec3(.871,.908,.836),skyLobe);
 float horizon=pow(1.-sat(refl.y),2.);
 vec3 color=mix(base,sky,sat(.198+.44*horizon+.81*fres));
 color+=vec3(.098,.113,.111)*(.55-refl.y);
 color*=mix(vec3(.669,.776,.806),vec3(1.),lit);
 float stroke=clamp(.676+.242*horizon+.24*fres-.047*d-.348*shoal,.34,.89);
 color=mix(color,reflected*vec3(.744,.838,.856)+vec3(.018,.085,.094),stroke*mask*.646);
 // Contact darkens the water at its real geometry. A fine, discontinuous
 // meniscus catches the sky beyond the wet line, with no continuous white outline.
 float ao=exp(-d*4.35);
 color*=1.-ao*vec3(.43,.337,.288);
 float lip=1.-smoothstep(.008,.072,abs(d-.089-.422*slope.y-.16*(gravel.y-.5)));
 color+=lip*vec3(.052,.069,.059)*smoothstep(.31,.64,gravel.x)*(.24+.76*lit);
 // A broad patch of bright sky broken up into individual moving facets.
 // A minimum width matched to the projected pixel footprint prevents speckle.
 vec3 H=normalize(eyeRay+lightDir);
 float solar=pow(max(0.,dot(H,n)),360.);
 vec2 opening=texture(grain,x*.009+vec2(.177,.686)+refl.xz*.061).ra;
 float gap=smoothstep(.24,.762,.63*opening.x+.37*drift.x);
 float slopeFacing=dot(slope,view);
 float crest=dot(slope,right);
 float width=clamp(.012+.09*fwidth(slopeFacing),.012,.033);
 float facet=smoothstep(.043-width,.088+width,-slopeFacing)*exp(-sq((crest-.012)/(.028+width)));
 facet*=.72+.28*smoothstep(.064,.108,-slopeFacing);
 float crestBreak=smoothstep(.21,.69,texture(grain,x*.126+vec2(-.019,.027)*t+.418*slope).a);
 float sparkle=(.016+1.22*gap*gap)*facet*(.289+1.055*crestBreak);
 float silver=smoothstep(.59,.88,.51*opening.y+.49*clouds)*(.51+.49*horizon);
 color+=vec3(.92,.963,1.)*silver*.151*(1.-mask);
 color+=vec3(1.,.932,.729)*(solar*(.102+.321*facet)+sparkle*.574+.031*gap)*lit*(1.-mask*.872)*smoothstep(.08,.79,d);
 // Flecks of reflected sky on short ripples in the sheltered pool.
 color+=vec3(.051,.093,.108)*dot(slope,view)*4.61;
 float fleck=smoothstep(.002,.079,dot(slope,normalize(vec2(.46,.93))));
 color+=vec3(.092,.143,.139)*fleck*smoothstep(.045,.62,d);
 color*=mix(vec3(.48,.641,.57),vec3(1.),coast.a);
 float pulse=d+.158*drift.y+.142*sin(dot(x,vec2(.873,.671))+.91*t);
 float ebb=.146+.37*(.5+.5*sin(t*1.304+.391*x.x+1.71*drift.x));
 float foam=exp(-sq((pulse-ebb)/.143))*(.147+.517*smoothstep(.26,.74,gravel.x));
 foam+=.172*exp(-sq((pulse-ebb-1.319)/.148))*smoothstep(.3,.75,bed.x);
 color=mix(color,vec3(.856,.943,.886),foam*openSea*.352);
 float farHaze=smoothstep(15.,37.,length(x-vec2(7.,36.)))*(.2+.36*skyLobe);
 color=mix(color,vec3(.661,.821,.826),farHaze*.712);
 float distanceFog=smoothstep(45.,57.,max(x.x,x.y)+3.*(bed.x-.51));
 color=mix(color,vec3(.579,.719,.727),distanceFog*distanceFog*.945);
 if(mode==1)color=.5+.5*n;
 if(mode==2)color=vec3(.14+.86*lit);
 return vec4(color,1.);
}

void fragment(){vec4 _o=_frag(FRONT_FACING,vec4(FRAGCOORD.x,VIEWPORT_SIZE.y-FRAGCOORD.y,FRAGCOORD.zw));{float _d=clamp((_pz-camNear)/(camFar-camNear),0.,1.);ALBEDO=vec3(floor(_d*256.)/256.,fract(_d*256.),_o.a);}}
