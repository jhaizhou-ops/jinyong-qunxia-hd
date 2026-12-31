shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, ambient_light_disabled, fog_disabled;
// 自动生成：surface（aux），源自场景线 three.js 着色器，勿手改
uniform mat4 viewMatrixU;
uniform vec3 cameraPosition;
uniform float camNear;
uniform float camFar;
uniform vec2 towardsEye;
uniform float pitch;
uniform float span;
uniform bool cutaway;
uniform sampler2D fade : filter_linear, repeat_disable;
uniform sampler2D inscriptions : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D castSheet : filter_nearest, repeat_disable;
uniform float scenePulse;
uniform sampler2D atlas0 : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D atlas1 : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform sampler2D contacts : filter_linear, repeat_disable;
uniform vec3 actorSole;
uniform vec3 player;
uniform vec3 sole0;
uniform vec3 sole1;
uniform vec3 sole2;
uniform vec3 sole3;
uniform int mode;
uniform float tick;
uniform mat4 shadowMatrix;
uniform sampler2D sunMap : filter_nearest, repeat_disable;
uniform vec3 lightDir;
uniform float shadowRes;

vec2 _fy(vec2 uv){return vec2(uv.x,1.-uv.y);}
vec4 _unpack(vec4 t){return vec4(t.r+t.g*(1./256.));}

varying float _pz;


varying vec3 vP;
varying vec3 vN;
varying vec3 vColor;
varying vec3 vInfo;
varying vec2 vTex;
void vertex(){bool _cull=false;
 _cull=(cutaway && texture(fade,_fy(vec2(.5))).r==0.);
 vec3 p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
 vInfo=CUSTOM1.xyz;vTex=UV;vN=normalize(mat3(MODEL_MATRIX)*CUSTOM2.xyz);vColor=CUSTOM0.xyz;
 if(CUSTOM1.xyz.x==21.||CUSTOM1.xyz.x==22.||CUSTOM1.xyz.x==23.||CUSTOM1.xyz.x==49.){
   vec2 inward=CUSTOM1.xyz.x==49.?vN.xz:UV;
   float side=dot(towardsEye,inward);
   float cut=smoothstep(-.22,.751,-side);
   float height=mix(.35,.19,smoothstep(15.,51.,span))+.115*smoothstep(.8,2.,pitch);
   p.y=-.18144+(p.y+.18144)*mix(1.,height,cut);
 }
 vP=p;POSITION=PROJECTION_MATRIX*VIEW_MATRIX*vec4(p,1.);
 vec4 _vv=INV_PROJECTION_MATRIX*POSITION;_pz=-_vv.z/_vv.w; if(_cull)POSITION=vec4(2.,2.,2.,1.);
}

vec2 mirrorUV(vec2 v){return 1.-abs(mod(v,2.)-1.);}
vec3 rock(float slot,vec2 st){
 vec2 cell=vec2(mod(slot,4.),floor(slot*.25));
 return texture(atlas0,(cell+.007+.986*mirrorUV(st))*.25).rgb;
}
vec3 craft(float slot,vec2 st){
 vec2 cell=vec2(mod(slot,4.),floor(slot*.25));
 return texture(atlas1,(cell+.007+.986*mirrorUV(st))*.25).rgb;
}
vec3 leaf(float k){
 vec3 c=craft(k==46.?4.:k==47.?6.:5.,vTex);
 if(max(c.r,max(c.g,c.b))<.137)discard;
 return c;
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

// Keep brush marks in the texture value channel. Repaint through three-point artist ramps.
vec3 ramp(mat3 colors,float x) {
 x=clamp(x,0.,1.);
 return mix(mix(colors[0],colors[1],min(x*2.,1.)),colors[2],max(x*2.-1.,0.));
}
vec3 toLight(vec3 rgb){return pow(max(rgb,vec3(.0)),vec3(2.2));}
vec3 toPrint(vec3 linear){
 // soft knee: retain separation between gilding and sunlit paper.
 float peak=max(max(linear.r,linear.g),linear.b);
 float excess=max(peak-.47,0.);
 float k=min(peak,.47)+.56*(1.-exp(-excess*1.85));
 vec3 c=linear*(k/max(.0001,peak));
 return pow(max(c,vec3(.0)),vec3(.45455));
}

float sat(float a){return clamp(a,0.,1.);}
float value(vec3 c){return dot(c,vec3(.28,.59,.13));}
float bootAO(vec2 p,vec3 a,vec3 b){
 vec2 dir=b.xy-a.xy;
 float t=clamp(dot(p-a.xy,dir)/max(.00001,dot(dir,dir)),0.,1.);
 vec2 d=p-mix(a.xy,b.xy,t);
 float z=max(0.,mix(a.z,b.z,t));
 float width=.118+.51*z;
 return exp(-dot(d,d)/(width*width)-z*10.);
}
// npc_reveal
uniform int npcN;
uniform vec4 npcQ[8];
uniform vec4 npcS[8];
bool _npcHole(vec3 nr_p,float nr_k,vec2 nr_fc){
 if(npcN<=0||!((nr_k>45.5&&nr_k<48.5)||(nr_k>86.5&&nr_k<91.5)))return false;
 vec3 nr_E=normalize(vec3(viewMatrixU[0][2],viewMatrixU[1][2],viewMatrixU[2][2]));   // 正交镜头：朝眼方向处处相同，取视图矩阵第三行
 vec3 nr_R=normalize(cross(nr_E,vec3(0.,1.,0.)));vec3 nr_U=cross(nr_R,nr_E);
 float nr_hole=0.;
 for(int nr_i=0;nr_i<8;nr_i++){
  if(nr_i>=npcN)break;
  float nr_w=npcS[nr_i].x;
  if(nr_w<=0.)continue;
  vec3 nr_q=npcQ[nr_i].xyz;float nr_h=npcQ[nr_i].w;
  vec3 nr_c=nr_q+vec3(0.,.5*nr_h,0.);
  vec3 nr_d=nr_p-nr_c;
  float nr_front=smoothstep(.15,.6,dot(nr_d,nr_E));   // 只动人物前方的叶子，深度上也羽化
  float nr_rx=.8*npcS[nr_i].y,nr_ry=.575*nr_h*nr_U.y+.2;
  float nr_e=length(vec2(dot(nr_d,nr_R)/nr_rx,dot(nr_d,nr_U)/nr_ry));
  nr_hole=max(nr_hole,nr_w*nr_front*(1.-smoothstep(.5,1.,nr_e)));
 }
 // 叶子留下的不透明度：洞心 30%，洞外 100%；交错梯度噪声决定剔除哪些像素（无规则点阵）
 float nr_keep=1.-.7*nr_hole;
 float nr_n=fract(52.9829189*fract(dot(nr_fc,vec2(.06711056,.00583715))));
 return nr_n>=nr_keep;
}
vec4 _frag(bool _ff,vec4 _fc){
 vec3 p=vP,n=normalize(vN),V=normalize(cameraPosition-p);
 float k=floor(vInfo.x+.5);if(_npcHole(vP,k,_fc.xy))discard;
 if(cutaway&&p.y>player.y+.032&&dot(p.xz-player.xz,towardsEye)>-.003)discard;
 vec4 field=texture(contacts,p.xz/64.);
 vec2 wide=texture(grain,p.xz*.061+p.y*.027).ra;
 vec2 local=texture(grain,p.xz*.333-vec2(.081,.186)*p.y).ra;
 float grainy=texture(grain,p.xz*.759+vec2(-p.y,p.y)*.493).g;
 float ao=vInfo.z,gloss=.083,relief=.041;
 vec3 col=vColor;
 bool wall=k==21.||k==22.||k==23.;
 bool floorRock=k==4.;
 float warm=field.b,cold=field.g;
 vec2 side=abs(n.y)>.56?p.xz:vec2(abs(n.x)>.69?p.z:p.x,-p.y);
 if(k==56.){
   float h=vTex.y,x=vTex.x*2.-1.,t=tick*2.17+vInfo.y;
   vec2 f=texture(grain,vec2(.185*x,.289*h-.46*t)+vInfo.y).rg;
   x+=h*(.338*sin(t*3.14-h*5.1)+1.2*(f.x-.5))+.134*sin(14.*h+t*6.);
   float core=max(.043,.064+.39*pow(max(0.,1.-h),1.6)+.127*sin(3.82*h));
   float a=1.-abs(x)/core-.66*h*h+.76*(f.y-.5)+.064*sin(t*3.+x*13.);
   if(a<.079+.75*smoothstep(.72,1.,h))discard;
   return vec4(mix(vec3(1.,.24,.031),vec3(1.,.96,.61),smoothstep(.071,.894,a)),1.);
 }
 if(k==57.){
   vec3 coal=craft(9.,.012+.466*fract(side*1.6));
   return vec4(coal*vec3(1.644,.931,.646)+vec3(.23,.025,.009)*(.78+.22*sin(tick*4.33+p.z*22.)),1.);
 }
 warm*=1.+.067*sin(tick*6.7+p.x*.79)+.042*sin(tick*12.52-p.z*.53+p.x*3.7);
 if(k==12.){
   vec3 ink=rock(12.,p.xz*.113+.047*wide);
   return vec4(vec3(.025,.028,.047)+ink*(.089+.038*wide.x),1.);
 }
 if(k>=50.&&k<=55.){
   vec2 face=abs(n.y)>.65?p.xz:vec2(abs(n.x)>.65?p.z:p.x,-p.y);
   vec2 st=face*vec2(.235,.232);
   vec3 brick=rock(0.,st),clay=rock(1.,st);
   float damp=smoothstep(.41,.93,.6*wide.x+.52*local.y+.29*(1.-smoothstep(.06,1.21,p.y)));
   col=mix(brick,clay,.29*wide.y);
   col=mix(col,rock(2.,face*.317),.14+.16*damp);
   col*=mix(vec3(1.,.955,.943),vec3(.69,.776,.826),damp);
   col=mix(col,rock(4.,face*.213)*.697,.19*smoothstep(.56,.88,local.x));
   if(k==51.||k==54.)col=rock(14.,side*.241)*(.77+.22*wide.x);
   if(k==52.)col=rock(6.,side*.53)*vec3(.69,.699,.73);
   if(k==53.)col=mix(rock(5.,p.xz*.364),rock(12.,p.xz*.163),.46)*.42;
   if(k==55.)col=rock(15.,side*.71)*vec3(.92,.81,.65);
   col*=vColor;
   ao*=.69+.31*smoothstep(-.12,.53,p.y);gloss=.054+.125*damp;relief=.074;
 }else if(floorRock){
   float wet=smoothstep(.422,.727,wide.y*.64+local.x*.36+.09*local.y);
   vec2 q=p.xz;
   col=mix(rock(10.,q*.212),rock(15.,q*.20)*vec3(1.04,.963,.899),.673);
   col=mix(col,rock(9.,q*.25),.162*local.y+.198*(1.-field.r));
   col=mix(col,rock(7.,q*.272),.19*wide.x);
   col=mix(col,rock(8.,q*.385),.165*(1.-field.r));
   col*=mix(vec3(.984,.929,.908),vec3(.633,.726,.799),wet);
   ao*=.338+.662*field.r;gloss=.052+.241*wet;relief=.027;col*=.799;
 }else
 if(floorRock){
   vec2 u=p.xz+.449*(wide-.5)+.132*(local-.5);
   vec3 broken=rock(10.,u*.113),soil=rock(9.,u*.167);
   col=mix(rock(7.,u*.264),broken,smoothstep(.172,.799,wide.x));
   col=mix(col,soil,smoothstep(.462,.848,wide.y)*.81);
   float edge=1.-smoothstep(.193,.966,field.a);
   col=mix(col,rock(8.,u*.346),.132+edge*.471+.16*local.x);
   float wet=smoothstep(.398,.728,.63*wide.y+.31*local.x+.194*local.y);
   col=mix(col,rock(11.,u*.235)*vec3(.78,.96,1.),wet*.717);
   col*=vec3(1.092,1.063,1.073)*(.844+.261*local.y);
   ao*=.19+.81*field.r;gloss=.061+.384*wet;relief=.041;
 }else if(wall){
   float top=k==21.?smoothstep(.836,1.23,vColor.b):0.;
   vec2 st=vec2(p.x+p.z+.127*p.y,-p.y);
   vec2 q=st+wide*.42+.044*local;
   float band=.32*wide.x+.24*local.x+.39*wide.y;
   vec3 a=rock(0.,q*vec2(.28,.238));
   vec3 b=rock(1.,q*vec2(.24,.163));
   col=mix(a,b,smoothstep(.242,.648,band));
   col=mix(col,rock(5.,q*vec2(.255,.341)),.279*(1.-wide.y));
   float wet=smoothstep(.402,.682,wide.y*.684+local.x*.369+.064*sin(1.6*st.x));
   float drapery=k==21.?smoothstep(.519,.691,wide.x*.6+local.y*.49)*.638:.816;
   col=mix(col,rock(2.,q*vec2(.474,.216)),min(1.,drapery*1.218));
   col=mix(col,rock(4.,q*.32),wet*.359);
   col=mix(col,rock(13.,q*.319),.441*(1.-smoothstep(.0,.57,p.y))*wet);
   if(k!=21.)col=mix(col,rock(6.,q*.359),.31);
   col*=vec3(.963,.952,.943)*(.759+.36*vColor.g+.18*local.y);
   col=mix(col,rock(12.,p.xz*.234)*.51,top);
   ao*=1.-.836*top;gloss=.061+.393*wet;relief=.087;
 }else if(k==24.)col=mix(rock(3.,p.xz*.781),col,.491);
 else if(k==30.){col=rock(15.,side*1.43)*vec3(.774,.736,.648);gloss=.115;relief=.012;}
 else if(k==32.){col=vec3(.079,.051,.046);gloss=.0;}
 else if(k==33.){col=rock(14.,side*1.243)*vec3(.961,1.126,1.237);gloss=.634;relief=.035;}
 else if(k==34.){col=rock(6.,side*.591)*vec3(.677,.893,1.154);gloss=.798;relief=.015;}
 else if(k==38.)col=craft(1.,side*.991)*.872;
 else if(k==39.)col=craft(3.,side*.913);
 else if(k==40.){col=craft(0.,side*1.675);gloss=.976;relief=.014;}
 else if(k==41.){col=craft(2.,side*.887);gloss=.376;}
 else if(k>=42.&&k<=44.){col=craft(k-35.,vTex);gloss=.366;relief=.014;}
 else if(k==46.||k==47.||k==49.){col=leaf(k);gloss=.063;}
 if(k==40.){
  vec3 c=craft(0.,side*1.675);
  col=c*vec3(.735,.762,.81)*(.69+.36*local.x);
  gloss=.86;
 }
 if(k==60.){
  col=texture(inscriptions,vTex).rgb;
  gloss=.09+.48*smoothstep(.15,.61,col.r);relief=.029;
 }
 if(k==64.){
  col=craft(8.,vec2(.012)+.471*vTex)*vec3(.834,.772,.683);
  float line=step(.47,fract(vTex.y*11.))*step(.29,fract(17.*vTex.x+vTex.y));
  col*=1.-line*.42*smoothstep(.04,.14,min(vTex.x,1.-vTex.x))*smoothstep(.06,.16,min(vTex.y,1.-vTex.y));
  gloss=.06;relief=.006;
 }
 if(k==61.){
  vec4 c=texture(castSheet,vTex);if(c.a<.5)discard;
  if(vColor.z<.5){
   vec4 ref=texture(castSheet,vTex+vColor.xy);
   if(distance(c,ref)<.002||(c.b>1.5*c.r&&c.b>1.35*c.g))discard;
  }
  col=c.rgb;gloss=.016;relief=0.;
 }
 if(k==62.){
  vec2 t=vTex*2.-1.;
  float r=length(t),phi=atan(t.y,t.x+.00001);
  float g=texture(grain,vec2(.13*t.x,.21*t.y)+tick*.019).g;
  float ripples=pow(.5+.5*sin(phi*3.+r*22.+tick*3.+2.6*g),4.);
  vec3 jewel=craft(8.,.516+.469*vTex);
  vec3 indigo=vec3(.021,.086,.314)+jewel*vec3(.114,.26,.68);
  col=indigo+vec3(.04,.331,.58)*ripples*.65;
  col+=vec3(.09,.19,.27)*pow(1.-abs(sin(r*10.-phi*1.5+tick*1.5)),7.)*smoothstep(.11,.42,r);
  col+=vec3(.31,.61,.76)*exp(-r*r*5.)*(.413+.15*sin(2.1*tick)+scenePulse);
  col+=vec3(.13,.345,.671)*smoothstep(.76,1.,max(abs(t.x),abs(t.y)));
  return vec4(col,1.);
 }
 if(!_ff&&!wall&&!floorRock)n=-n;
 float bump=relief*(value(col)+.031*grainy);
 vec3 dx=dFdx(vP),dy=(-dFdy(vP)),A=cross(dy,n),B=cross(n,dx);
 float det=dot(dx,A);
 vec3 slope=sign(det)*(A*dFdx(bump)+B*(-dFdy(bump)))/max(.000001,abs(det));
 n=normalize(n-slope*min(1.,.84/max(.0001,length(slope))));
 vec3 hv=normalize(V+lightDir);
 float sh=pcf(p,n),diff=.147+.853*sat(dot(n,lightDir));
 float glass=pow(sat(dot(n,hv)),mix(21.,64.,gloss)),rim=pow(1.-sat(dot(n,V)),3.);
 float shaft=.728+.29*wide.x+.249*local.y;
 vec3 blue=vec3(.39,.758,1.098),gold=vec3(1.309,.651,.225);
 vec3 key=(blue*cold+gold*warm)*shaft;
 vec3 bounce=mix(vec3(.148,.126,.133),vec3(.201,.253,.345),sat(.5+.5*n.y));
 vec3 light=bounce+key*(.312+sh*diff*1.683);
 if(wall){
   float rake=sat(dot(n,normalize(vec3(-.721,.47,.942))));
   light+=key*(.125+.263*rake);
 }
 float carried=exp(-.169*dot(player.xz-p.xz,player.xz-p.xz));
 light+=vec3(.458,.258,.123)*carried*(.32+.68*sat(dot(n,normalize(player+vec3(.0,1.4,.0)-p))));
 if(k==33.||k==34.)light+=vec3(.198,.462,.687);
 if(k>=38.&&k<=44.)light+=vec3(.456,.239,.119);
 if(k==31.)light+=vec3(.19,.15,.09);
 if(k==41.)col*=vec3(.682,.639,.568);
 if(k==54.)col*=.784;
 if(k==42.)col*=.897;
 if(floorRock)light*=vec3(.855,.793,.756);
 if(k==50.||k==51.||k==52.||k==55.)light+=key*vec3(.61,.47,.398);
 if(k==41.)light+=vec3(.12,.131,.196);
 vec3 lit=toLight(max(col,.0))*light*ao;
 lit+=gloss*(.641*glass*sh+.048*rim)*key*ao;
 if(k==34.)lit+=vec3(.098,.263,.331)*(.294+.238*grainy+rim*.261);
 if(k==40.||k==44.)lit+=vec3(.329,.219,.081)*(.062+glass+.341*rim);
 if(floorRock){
  vec2 f=p.xz-player.xz;
  vec2 a=p.xz-actorSole.xy;lit*=1.-actorSole.z*.79*exp(-dot(a,a)*6.64);
  float foot=max(bootAO(p.xz,sole0,sole1),bootAO(p.xz,sole2,sole3));
  lit*=(1.-.46*exp(-dot(f,f)*4.7))*(1.-.908*foot);
 }
 if(k!=53.)lit+=vec3(1.09,.362,.049)*warm*warm*exp(-abs(p.y-2.597)*1.61)*(.159+gloss*rim*.523);
 if(k==60.)lit+=toLight(col)*vec3(.724,.621,.421);
 if(k==64.)lit+=.51*toLight(col);
 if(k==61.){
   lit+=toLight(col)*vec3(.659,.641,.679);
   lit+=vec3(.061,.12,.22)*scenePulse;
  }
 vec3 result=toPrint(lit);
 if(floorRock)result*=mix(.24,1.,smoothstep(.034,.78,field.a));
 if(mode==1)result=.52+.47*n;
 if(mode==2)result=mix(vec3(.068,.117,.18),vec3(1.,.83,.46),sh*diff);
 if(k==61.&&vColor.z<.5){return vec4(result,.4);}
 return vec4(result,1.);
}

void fragment(){vec4 _o=_frag(FRONT_FACING,vec4(FRAGCOORD.x,VIEWPORT_SIZE.y-FRAGCOORD.y,FRAGCOORD.zw));{float _d=clamp((_pz-camNear)/(camFar-camNear),0.,1.);ALBEDO=vec3(floor(_d*256.)/256.,fract(_d*256.),_o.a);}}
