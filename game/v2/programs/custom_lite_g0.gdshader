shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, ambient_light_disabled, fog_disabled;
uniform float camNear;
uniform float camFar;
uniform sampler2D atlas1:filter_linear_mipmap_anisotropic,repeat_disable;
uniform sampler2D grain:filter_linear_mipmap,repeat_enable;
uniform sampler2D shore:filter_linear,repeat_disable;
uniform sampler2D mirrorTex:filter_linear,repeat_disable;
uniform sampler2D waveTex:filter_linear_mipmap,repeat_enable;
uniform mat4 reflection;
uniform float tick;
uniform float span;
uniform float swellRate;
uniform vec2 waterFocus;
uniform vec3 eyeRay;
uniform int mode;
uniform mat4 shadowMatrix;
uniform sampler2D sunMap:filter_nearest,repeat_disable;
uniform vec3 lightDir;
uniform float shadowRes;
uniform sampler2D duck:filter_linear_mipmap,repeat_enable;
uniform float secret;
uniform vec3 player;
#include "res://world/pond.gdshaderinc"
uniform sampler2D inlay:filter_linear_mipmap_anisotropic,repeat_disable;
uniform sampler2D slatePaint:filter_linear_mipmap_anisotropic,repeat_disable;
uniform int _gb[16];
bool _g(int i){return ((_gb[i>>5]>>(i&31))&1)!=0;}
uniform sampler2D _kc : filter_nearest, repeat_disable;
float _K(int i){return texelFetch(_kc,ivec2(i&1023,i>>10),0).r;}
varying float _pz;
varying float openSea;
varying vec3 lakePos;
vec2 _fy(vec2 uv){return vec2(uv.x,1.-uv.y);}
vec4 _unpack(vec4 t){return vec4(t.r+t.g*(1./256.));}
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
 return result*shelter;
}
vec2 tilt__1(vec2 x,float t,float shelter){
 vec2 bend=texture(grain,x*.017+vec2(.0017,.0007)*t).ra-.5;
 mat2 a=mat2(vec2(.86,.510),vec2(-.510,.86));
 mat2 b=mat2(vec2(.526,-.850),vec2(.850,.526));
 vec2 swell=texture(waveTex,(a*x+vec2(.05,-.74)*t)*.052+.065*bend).rg-.502;
 vec2 crossSwell=texture(waveTex,(b*x+vec2(.067,.42)*t)*.078+.089*bend.yx).ba-.502;
 vec2 fine=texture(waveTex,(a*x+vec2(-.055,-.34)*t)*.233+.16*bend+.032*swell).ba-.502;
 vec2 result=(swell*.209+fine*.178)*a+crossSwell*.144*b;
 vec2 hair=texture(waveTex,(b*x+vec2(.035,.19)*t)*.485+.041*crossSwell+.121*bend).rg-.502;
 result+=hair*b*.095;
 return result*shelter*.697;
}
float pcf__1(vec3 p,vec3 n){
 vec3 s=(shadowMatrix*vec4(p+n*.018,1.)).xyz*.5+.5;
 if(max(abs(s.x-.5),abs(s.y-.5))>.497)return 1.;
 float z=s.z-.00036-(1.-abs(dot(lightDir,n)))*.00036;
 vec2 dx=vec2(1./shadowRes,0.);
 vec2 q=vec2(.59)/shadowRes;
 return .25*(step(z,_unpack(texture(sunMap,_fy(s.xy+q))).r)+step(z,_unpack(texture(sunMap,_fy(s.xy-q))).r)+step(z,_unpack(texture(sunMap,_fy(s.xy+vec2(-q.x,q.y)))).r)+step(z,_unpack(texture(sunMap,_fy(s.xy+vec2(q.x,-q.y)))).r));
}
vec2 tilt__2(vec2 x,float t,float shelter){
 vec2 bend=texture(grain,x*.017+vec2(.0017,.0007)*t).ra-.5;
 mat2 a=mat2(vec2(.86,.510),vec2(-.510,.86));
 mat2 b=mat2(vec2(.526,-.850),vec2(.850,.526));
 vec2 swell=texture(waveTex,(a*x+vec2(.05,-.74)*t)*.052+.065*bend).rg-.502;
 vec2 crossSwell=texture(waveTex,(b*x+vec2(.067,.42)*t)*.078+.089*bend.yx).ba-.502;
 vec2 fine=texture(waveTex,(a*x+vec2(-.055,-.34)*t)*.233+.16*bend+.032*swell).ba-.502;
 vec2 result=(swell*.209+fine*.178)*a+crossSwell*.144*b;
 return result*shelter;
}
vec2 tilt__3(vec2 x,float t,float shelter){
 vec2 bend=texture(grain,x*.017+vec2(.0017,.0007)*t).ra-.5;
 mat2 a=mat2(vec2(.86,.510),vec2(-.510,.86));
 mat2 b=mat2(vec2(.526,-.850),vec2(.850,.526));
 vec2 swell=texture(waveTex,(a*x+vec2(.05,-.74)*t)*.052+.065*bend).rg-.502;
 vec2 crossSwell=texture(waveTex,(b*x+vec2(.067,.42)*t)*.078+.089*bend.yx).ba-.502;
 vec2 fine=texture(waveTex,(a*x+vec2(-.055,-.34)*t)*.233+.16*bend+.032*swell).ba-.502;
 vec2 result=(swell*.209+fine*.178)*a+crossSwell*.144*b;
 return result*shelter*.963;
}
vec2 tilt__4(vec2 x,float t,float shelter){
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
// All group-zero materials use the unmodified water plane.
void vertex(){
 openSea = _g(1) ? CUSTOM0.x : 0.;
 lakePos = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
 POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(lakePos,1.);
 vec4 eye = INV_PROJECTION_MATRIX * POSITION;
 _pz = -eye.z / eye.w;
}
vec4 _frag(bool _ff,vec4 _fc){
 vec3 p;
 vec2 x;
 float t;
 vec4 coast;
 vec2 distances;
 float bank;
 float foot;
 float d;
 vec2 drift;
 vec2 bed;
 float shelter;
 vec2 slope;
 vec3 n;
 vec3 refl;
 float fres;
 vec2 view;
 vec2 right;
 vec2 ref;
 vec2 shake;
 float edgeFade;
 vec2 uv;
 vec4 m;
 vec2 smear;
 float mask;
 vec3 reflected;
 float lit;
 vec3 base;
 vec2 under;
 vec2 gravel;
 float depth;
 float shallow;
 vec3 silt;
 float relief;
 float shoal;
 vec2 uvBed;
 vec3 rock;
 vec3 jade;
 vec3 shoalTide;
 float clouds;
 float skyLobe;
 vec3 sky;
 float horizon;
 vec3 color;
 float stroke;
 float ao;
 float lip;
 vec3 H;
 float solar;
 vec2 opening;
 float gap;
 float slopeFacing;
 float crest;
 float width;
 float facet;
 float crestBreak;
 float sparkle;
 float silver;
 float fleck;
 float pulse;
 float ebb;
 float foam;
 float farHaze;
 float border;
 float scum;
 float flecks;
 float mark;
 vec2 pos;
 float leaf;
 float small;
 float mass;
 vec3 floating;
 float tuft;
 float radius;
 float siltLine;
 float distanceFog;
 if(_g(2)){
  p=lakePos;
  x=p.xz;
 }
 if(_g(17)){
  t=tick*.676;
 }
 if(_g(18)){
  t=tick;
 }
 if(_g(19)){
  t=tick*swellRate;
 }
 if(_g(2)){
  coast=texture(shore,clamp(x/64.,vec2(.001),vec2(.999)));
 }
 if(_g(20)){
  coast=mix(vec4(1.,1.,.5,1.),coast,smoothstep(-.15,.96,min(x.x,x.y)));
 }
 if(_g(21)){
  border=smoothstep(.1,1.84,min(min(x.x,x.y),min(64.-x.x,64.-x.y)));
  coast=mix(vec4(1.,0.,.42,1.),coast,border);
  d=coast.r*5.25;
 }
 if(_g(22)){
  distances=coast.rg*vec2(5.25,1.22);
 }
 if(_g(23)){
  if(x.x>62.4){
  vec2 support=max(abs(vec2(mod(x.x+1.5,3.)-1.5,abs(x.y-28.)-1.203))-vec2(.1915,.21),vec2(.0));
  distances.y=min(1.22,length(support));
 }
 }
 if(_g(22)){
  bank=distances.x;
  foot=distances.y;
 }
 if(_g(24)){
  d=mix(bank,5.25,smoothstep(.1,1.4,max(max(-p.x,-p.z),max(p.x-64.,p.z-64.))));
 }
 if(_g(25)){
  d=min(bank,foot+smoothstep(.45,1.18,foot)*5.);
 }
 if(_g(26)){
  d=mix(bank,5.25,smoothstep(.1,1.4,max(max(-p.x,-p.z),p.x-64.)));
 }
 if(_g(2)){
  drift=texture(grain,x*.012+vec2(-.001,.0015)*t).ra;
  bed=texture(grain,x*.043).ra;
  shelter=(.55+.49*smoothstep(.0,2.4,d))*(.74+.49*drift.y);
 }
 if(_g(27)){
  slope=tilt__4(x,t,shelter*mix(.656,.789,openSea));
 }
 if(_g(28)){
  slope=tilt__3(x,t,shelter*mix(.656,.789,openSea));
 }
 if(_g(23)){
  slope=tilt__2(x,t,shelter);
 }
 if(_g(29)){
  slope=tilt__2(x,t,shelter*mix(.656,_K(0),openSea));
 }
 if(_g(30)){
  slope+=openSea*vec2(.012,.036)*cos(dot(x,vec2(.31,1.77))-t*1.38+2.*drift.x);
 }
 if(_g(31)){
  slope=tilt__2(x,t,shelter*1.076);
 }
 if(_g(32)){
  slope+=.039*(texture(grain,x*.345+vec2(.061,-.087)*t).ra-.5);
 }
 if(_g(21)){
  slope=tilt__1(x,t,shelter*.856);
  if(_g(47)) slope+=pondSteps(x,player.xz,t,d,drift);
 }
 if(_g(33)){
  slope=tilt(x,t,shelter*1.076);
 }
 if(_g(34)){
  slope=tilt(x,t,shelter*mix(.656,.942,openSea));
  slope+=openSea*vec2(.012,.036)*cos(dot(x,vec2(.31,1.77))-t*1.38+2.*drift.x);
 }
 if(_g(2)){
  n=normalize(vec3(-slope.x,1.,-slope.y));
  refl=reflect(-eyeRay,n);
  fres=pow(1.-sat(dot(eyeRay,n)),4.);
  view=normalize(eyeRay.xz);
  right=vec2(view.y,-view.x);
  ref=(reflection*vec4(p,1.)).xy*.5+.5;
  shake=vec2(dot(slope,right),dot(slope,view));
  edgeFade=smoothstep(.0,.021,min(min(ref.x,ref.y),min(1.-ref.x,1.-ref.y)));
  uv=ref+vec2(_K(1),_K(2))*shake/span*(.09+.91*smoothstep(.0,1.65,d));
  m=texture(mirrorTex,_fy(uv));
 }
 if(_g(35)){
  smear=vec2(_K(3),_K(4))*smoothstep(.0,1.5,d)/span;
  m=m*.62+.19*(texture(mirrorTex,_fy(uv+smear))+texture(mirrorTex,_fy(uv-smear)));
 }
 if(_g(2)){
  mask=sat(m.a*1.4)*edgeFade;
  reflected=m.rgb/max(.36,m.a);
 }
 if(_g(27)){
  lit=pcf(p,vec3(0.,1.,0.));
 }
 if(_g(28)){
  lit=pcf__1(p,vec3(0.,1.,0.));
 }
 if(_g(36)){
  lit=sampleVisibility(p,.00055);
 }
 if(_g(2)){
  base=mix(vec3(_K(5),_K(6),_K(7)),vec3(_K(8),_K(9),_K(10)),smoothstep(.09,.86,.64*bed.x+.36*drift.x));
  under=x+slope*.71+vec2(.05*bed.y);
  gravel=texture(grain,under*.294).ra;
  depth=(.35+.65*smoothstep(.0,_K(11),d+.84*(bed.y-.5)+.35*(bed.x-.5)));
  shallow=(1.-smoothstep(.27,.98,depth))*smoothstep(.0,.46,d);
  silt=mix(vec3(_K(12),_K(13),_K(14)),vec3(_K(15),_K(16),_K(17)),smoothstep(.11,.82,gravel.x*.42+bed.y*.46+gravel.y*.12));
 }
 if(_g(21)){
  relief=mix(.42,texture(shore,under/64.).b,border);
 }
 if(_g(22)){
  relief=texture(shore,under/64.).b;
 }
 if(_g(2)){
  shoal=(1.-smoothstep(.58,2.69,d+.85*(bed.y-.51)))*smoothstep(.03,.31,d);
  silt=mix(silt,vec3(.235,.332,.209)+vec3(.47,.43,.28)*relief,shoal*.65);
  base=mix(base,silt,shallow*_K(18));
  base*=1.+shoal*.36*(relief-.461);
 }
 if(_g(1)){
  uvBed=(vec2(_K(19),_K(20))+.005+.99*abs(fract(under*.083)*2.-1.))/4.;
 }
 if(_g(17)){
  rock=texture(slatePaint,abs(fract(under*.213)*2.-1.)).rgb;
 }
 if(_g(37)){
  rock=texture(inlay,uvBed).rgb;
 }
 if(_g(38)){
  rock=texture(atlas1,uvBed).rgb;
 }
 if(_g(1)){
  jade=mix(vec3(_K(21),_K(22),_K(23)),vec3(_K(24),_K(25),_K(26)),drift.x);
  shoalTide=mix(rock*vec3(.823,.96,.938),vec3(_K(27),_K(28),_K(29)),smoothstep(.0,1.48,d+.257*(relief-.4)));
  jade=mix(shoalTide,jade,smoothstep(1.15,5.19,d+drift.x));
 }
 if(_g(17)){
  base=mix(base*vec3(.81,.864,.831),jade,.424+.39*openSea);
 }
 if(_g(39)){
  base=mix(base*vec3(.86,.89,.823),jade,openSea);
 }
 if(_g(2)){
  clouds=texture(grain,x*.006+refl.xz*.214+t*.00068).r;
  skyLobe=smoothstep(.342,.846,clouds)*(.64+.36*drift.x);
  sky=mix(vec3(_K(30),_K(31),_K(32)),vec3(_K(33),_K(34),_K(35)),skyLobe);
  horizon=pow(1.-sat(refl.y),2.);
  color=mix(base,sky,sat(_K(36)+_K(37)*horizon+.81*fres));
  color+=vec3(.098,.113,.111)*(.55-refl.y);
  color*=mix(vec3(_K(38),_K(39),_K(40)),vec3(1.),lit);
  stroke=clamp(.676+.242*horizon+.24*fres-.047*d-.348*shoal,.34,.89);
 }
 if(_g(17)){
  color=mix(color,reflected*vec3(.744,.838,.856)+vec3(.018,.085,.094),stroke*mask*.646);
 }
 if(_g(36)){
  color=mix(color,reflected*vec3(.744,.838,.856)+vec3(.018,.085,.094),stroke*mask);
 }
 if(_g(2)){
  ao=exp(-d*4.35);
  color*=1.-ao*vec3(.43,.337,.288);
  lip=1.-smoothstep(.008,.072,abs(d-.089-.422*slope.y-.16*(gravel.y-.5)));
  color+=lip*vec3(_K(41),_K(42),_K(43))*smoothstep(.31,.64,gravel.x)*(.24+.76*lit);
  H=normalize(eyeRay+lightDir);
  solar=pow(max(0.,dot(H,n)),360.);
  opening=texture(grain,x*.009+vec2(.177,.686)+refl.xz*.061).ra;
  gap=smoothstep(.24,.762,.63*opening.x+.37*drift.x);
  slopeFacing=dot(slope,view);
  crest=dot(slope,right);
  width=clamp(.012+.09*fwidth(slopeFacing),.012,.033);
  facet=smoothstep(.043-width,.088+width,-slopeFacing)*exp(-sq((crest-.012)/(.028+width)));
  facet*=.72+.28*smoothstep(.064,.108,-slopeFacing);
  crestBreak=smoothstep(.21,.69,texture(grain,x*.126+vec2(-.019,.027)*t+.418*slope).a);
  sparkle=(.016+1.22*gap*gap)*facet*(.289+1.055*crestBreak);
  silver=smoothstep(.59,.88,.51*opening.y+.49*clouds)*(.51+.49*horizon);
  color+=vec3(_K(44),_K(45),_K(46))*silver*_K(47)*(1.-mask);
 }
 if(_g(40)){
  color+=vec3(1.,.932,.729)*(solar*(.102+.321*facet)+sparkle*.574+.031*gap)*lit*(1.-mask*.872)*smoothstep(.08,.79,d);
 }
 if(_g(41)){
  color+=vec3(1.,.932,.729)*(solar*.74+sparkle+.084*gap)*lit*(1.-mask*.872)*smoothstep(.08,.79,d);
 }
 if(_g(42)){
  color+=vec3(1.,.932,.729)*(solar*.618+sparkle*.753+.05*gap)*lit*(1.-mask*.872)*smoothstep(.08,.79,d);
 }
 if(_g(43)){
  color+=vec3(_K(48),_K(49),_K(50))*dot(slope,view)*_K(51);
  fleck=smoothstep(.002,.079,dot(slope,normalize(vec2(.46,.93))));
  color+=vec3(.092,.143,.139)*fleck*smoothstep(.045,.62,d);
 }
 if(_g(2)){
  color*=mix(vec3(.48,.641,.57),vec3(1.),coast.a);
 }
 if(_g(41)){
  farHaze=smoothstep(15.,37.,length(x-vec2(30.,29.)))*(.2+.48*skyLobe);
 }
 if(_g(1)){
  pulse=d+.158*drift.y+.142*sin(dot(x,vec2(.873,.671))+.91*t);
  ebb=.146+.37*(.5+.5*sin(t*1.304+.391*x.x+1.71*drift.x));
  foam=exp(-sq((pulse-ebb)/.143))*(.147+.517*smoothstep(.26,.74,gravel.x));
  foam+=.172*exp(-sq((pulse-ebb-1.319)/.148))*smoothstep(.3,.75,bed.x);
 }
 if(_g(24)){
  color=mix(color,vec3(.856,.943,.886),foam*openSea*_K(52));
 }
 if(_g(26)){
  color=mix(color,vec3(.856,.943,.886),foam*openSea);
 }
 if(_g(44)){
  farHaze=smoothstep(15.,37.,length(x-vec2(_K(53),_K(54))))*(.2+_K(55)*skyLobe);
 }
 if(_g(19)){
  farHaze=smoothstep(15.,37.,length(x-waterFocus))*(.2+.48*skyLobe);
 }
 if(_g(2)){
  color=mix(color,vec3(_K(56),_K(57),_K(58)),farHaze*_K(59));
 }
 if(_g(45)){
  siltLine=texture(grain,x*vec2(.016,.116)-vec2(.001*t,0.)).r;
  color=mix(color,mix(color*vec3(.877,.863,.796)+vec3(.116,.047,.031),vec3(.412,.407,.323)+color*.231,.26+.19*siltLine),openSea);
 }
 if(_g(37)){
  distanceFog=smoothstep(45.,59.,max(x.x,abs(x.y-32.)+17.)+4.*(bed.x-.51));
 }
 if(_g(46)){
  distanceFog=smoothstep(_K(60),_K(61),max(x.x,x.y)+3.*(bed.x-.51));
 }
 if(_g(24)){
  color=mix(color,vec3(.579,.719,.727),distanceFog*distanceFog*.945);
 }
 if(_g(21)){
  foam=texture(grain,x*.108+.048*drift+.062*slope).r;
  scum=smoothstep(.556,.779,.66*foam+.34*bed.y+.184*exp(-d*.52));
  flecks=texture(grain,x*.837+vec2(.0015,-.0007)*t).a;
  color=mix(color,vec3(.389,.421,.176)*(.6+.4*lit),scum*smoothstep(.35,.73,flecks)*.83);
  mark=smoothstep(.229,.519,coast.g+.11*(gravel.y-.5))*secret;
  pos=x+.055*slope+.032*vec2(sin(.4*t+x.y),cos(.47*t-x.x));
  leaf=texture(duck,pos*.135+.032*bed).r;
  small=texture(duck,pos.yx*.209+.036*drift).r;
  leaf=max(leaf,.77*small);
  mass=smoothstep(.176,.81,.49*foam+.31*gravel.x+.2*gravel.y);
  floating=mix(vec3(.123,.169,.106),vec3(.519,.543,.269),mass);
  floating+=vec3(.333,.292,.093)*(leaf-.285)+vec3(.199,.154,.062)*smoothstep(.69,.847,flecks);
  tuft=smoothstep(.16,.64,.41*flecks+.51*leaf+.25*mass);
  color=mix(color,floating*(.72+.35*lit),mark*(.291+.688*tuft));
  radius=length(x-player.xz);
  color*=1.-.52*exp(-radius*radius*5.);
 }
 if(_g(2)){
  if(mode==1)color=.5+.5*n;
  if(mode==2)color=vec3(.14+.86*lit);
  return vec4(color,1.);
 }
 return vec4(0.);
}
void fragment(){
 // Auxiliary targets store depth and the surface tag only. Avoid shading
 // reflections, ripples and lighting when those outputs cannot be consumed.
 if(_g(48)){
  float d=clamp((_pz-camNear)/(camFar-camNear),0.,1.);
  ALBEDO=vec3(floor(d*256.)/256.,fract(d*256.),1.);
 }else{
  ALBEDO=_frag(FRONT_FACING,vec4(FRAGCOORD.x,VIEWPORT_SIZE.y-FRAGCOORD.y,FRAGCOORD.zw)).rgb;
 }
}
