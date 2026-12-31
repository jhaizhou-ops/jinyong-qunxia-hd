shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, ambient_light_disabled, fog_disabled;
// 自动生成：surface（aux），源自场景线 three.js 着色器，勿手改
uniform mat4 viewMatrixU;
uniform vec3 cameraPosition;
uniform float camNear;
uniform float camFar;
uniform vec3 player;
uniform bool cutaway;
uniform sampler2D fade : filter_linear, repeat_disable;
uniform vec2 towardsEye;
uniform float tick;
uniform float breeze;
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform sampler2D contacts : filter_linear, repeat_disable;
uniform sampler2D atlas1 : filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 sole0;
uniform vec3 sole1;
uniform vec3 sole2;
uniform vec3 sole3;
uniform float shift;
uniform float driftEnabled;
uniform int mode;
uniform mat4 shadowMatrix;
uniform sampler2D sunMap : filter_nearest, repeat_disable;
uniform vec3 lightDir;
uniform float shadowRes;
uniform vec3 morningsky;
uniform vec3 morningbounce;
uniform vec3 morningkey;

vec2 _fy(vec2 uv){return vec2(uv.x,1.-uv.y);}
vec4 _unpack(vec4 t){return vec4(t.r+t.g*(1./256.));}

varying float _pz;


varying vec3 vP;
varying vec3 vN;
varying vec3 vColor;
varying vec3 vInfo;
varying vec2 vTex;
void vertex(){bool _cull=false;
 // When the main depth test found no obstruction, avoid shading the second
 // layer entirely. The one-texel test stays on the GPU, without readback.
 _cull=(cutaway && texture(fade,_fy(vec2(.5))).r==0.);
 vec3 p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
 vec3 lightingNormal=CUSTOM2.xyz;
 if(abs(CUSTOM1.xyz.x-10.)<.5){
   float t=dot(p.xz,vec2(.581,.258))-tick*2.01;
   float k=CUSTOM1.xyz.y*breeze;
   p.x+=k*(1.+sin(t)+.241*sin(1.315*t));
   p.z+=k*.337*cos(1.672*t+p.y);
 }
 vN=normalize(mat3(MODEL_MATRIX)*lightingNormal);vColor=CUSTOM0.xyz;vInfo=CUSTOM1.xyz;

 vTex=UV;vP=p;POSITION=PROJECTION_MATRIX*VIEW_MATRIX*vec4(p,1.);
 vec4 _vv=INV_PROJECTION_MATRIX*POSITION;_pz=-_vv.z/_vv.w; if(_cull)POSITION=vec4(2.,2.,2.,1.);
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

float sat(float v){return clamp(v,0.,1.);}
float value(vec3 c){return dot(c,vec3(.28,.59,.13));}
float bootAO(vec2 p,vec3 a,vec3 b){
 vec2 dir=b.xy-a.xy;
 float t=sat(dot(p-a.xy,dir)/max(.00001,dot(dir,dir)));
 vec2 d=p-mix(a.xy,b.xy,t);
 float z=max(0.,mix(a.z,b.z,t));
 float width=.118+.51*z;
 return exp(-dot(d,d)/(width*width)-z*10.);
}
vec2 fold(vec2 uv){return 1.-abs(mod(uv,2.)-1.);}
vec3 art(float id,vec2 uv){
 return texture(atlas1,(vec2(mod(id,4.),floor(id/4.))+.009+.982*clamp(uv,0.,1.))*.25).rgb;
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
 vec3 p=vP;
 vec3 col=vColor,n=normalize(vN);
 float k=floor(vInfo.x+.5),ao=vInfo.z;if(_npcHole(vP,k,_fc.xy))discard;
 if(cutaway&&p.y>player.y+.032&&dot(p.xz-player.xz,towardsEye)>-.003)discard;
 vec3 V=normalize(cameraPosition-p);
 vec2 uv=vTex;
 vec4 field=texture(contacts,p.xz/64.);
 vec2 wall=abs(n.y)>.698?p.xz:vec2(abs(n.x)>.7?p.z:p.x,-p.y);
 vec2 mot=texture(grain,wall*.047).ra;
 float bump=0.,rough=0.,metal=0.;
 if(k==1.||k==2.){
   vec2 a=vec2(abs(n.x)>.71?p.z:p.x,-p.y);
   vec2 q=fold(a*vec2(.206,.293)+.057*(mot-.5));
   vec3 brick=art(0.,q),lime=art(1.,fold(wall*vec2(.183,.273)+.092*mot));
   float decay=smoothstep(.31,.709,mot.x*.69+.419*mot.y+.079*sin(p.x*1.4+p.z*.81));

   if(k==1.)col=mix(brick,lime,.27+.659*decay);
   else col=mix(art(6.,fold(wall*.361)),brick,.666+.117*mot.y);
   col*=vec3(.832,.893,1.012)*(.863+.263*mot.x);
   col=mix(col,vec3(.42,.311,.231),.311*(1.-smoothstep(.4,1.411,p.y)));
   if(k==1.&&n.x>.92){
    vec2 center=abs(p.x-17.207)<.03?vec2(18.41,1.43):vec2(18.39,1.47);
    if(abs(p.x-17.207)<.03||abs(p.x-25.207)<.03){
     vec2 fuv=vec2(.5-(p.z-center.x)/3.101,.5-(p.y-center.y)/1.89);
     float edge=min(.5-abs(fuv.x-.5),.5-abs(fuv.y-.5));
     float worn=smoothstep(.0,.212,edge+.09*(mot.y-.45))*smoothstep(.17,.5,mot.x+.25*mot.y);
     col=mix(col,art(10.,fuv)*vec3(.931,.887,.811),.906*worn);
    }
   }
   float fracture=art(14.,fold(a*.192+.327*mot.x)).r;
   float cavity=smoothstep(.113,.358,fracture)*smoothstep(.218,.61,mot.y);
   col*=1.-.499*cavity;
   rough=.88;bump=value(col)*.116-.041*cavity;
 }else if(k==3.||k==13.){
   vec2 u=abs(n.y)>.7?p.xz:vec2(p.x+p.z,p.y);
   vec3 grainWood=art(7.,fold(u*vec2(.342,.886)));
   col=k==13.?mix(vec3(.572,.097,.058),grainWood,.26):grainWood*vec3(.908,.781,.66);
   rough=.48;bump=value(col)*.068;
 }else if(k==4.){
   col=art(8.,vec2(uv.x,.011+uv.y*.309))*.884;
   rough=.71;bump=.043*value(col);
 }else if(k==6.){
   vec3 q=p*.474;
   vec3 axis=pow(abs(n),vec3(3.));axis/=max(.001,dot(axis,vec3(1.)));
   vec3 c=art(6.,fold(q.xz))*axis.y+art(6.,fold(q.zy))*axis.x+art(6.,fold(q.xy))*axis.z;
   col=mix(c,vec3(value(c)),.359)*vec3(.82,.862,.938)*(.67+.47*mot.y);
   rough=.909;bump=.119*value(c);
 }else if(k==7.){
   vec2 t=p.xz;
   vec3 tile=art(2.,fold(t*.113+.002*mot));
   vec3 drift=art(3.,fold(t*.143+.217*mot));
   float margin=min(min(t.x-14.52,36.49-t.x),min(t.y-12.5,41.51-t.y));
   float silt=.62*mot.r+.39*mot.y+.342*(1.-field.r)+.422*(1.-smoothstep(.0,1.241,margin));
   col=mix(tile*vec3(.867,.875,.962),drift*.89,smoothstep(.54,.921,silt)*.902)*(.792+.35*mot.g);
   rough=.84;bump=.067*value(tile);
 }else if(k==8.){
   col*=.781+.46*mot.y;rough=.38;metal=.74;
 }else if(k==9.){col=art(9.,uv);rough=.641;bump=value(col)*.041;
 }else if(k==10.){
   vec3 sprig=art(5.,uv);
   if(max(sprig.r,sprig.g)<.118)discard;
   col*=sprig*1.386;
 }else if(k==11.){col=art(11.,uv)*1.216;rough=.451;metal=.318;bump=.02*value(col);
 }else if(k==17.){col=art(8.,vec2(uv.x,.673+.314*uv.y));rough=.7;bump=.047*value(col);
 }else if(k==14.){col=art(12.,uv)*.941;rough=.79;bump=.024*value(col);
 }else if(k==18.){col=art(6.,fold(wall*.634))*vec3(.531,.612,.671);rough=.77;bump=.031*value(col);
 }else if(k==19.){if(length(uv-.5)>.475)discard;col=art(13.,uv)*.932;bump=.084*value(col);rough=.77;
 }else if(k==15.){col=art(7.,fold(wall*vec2(.578,1.21)))*vec3(1.192,1.046,.961);rough=.769;
 }else if(k==16.){
   vec2 t=p.xz;
   vec2 w=t+.698*mot+.734*texture(grain,t*.014).ra;
   vec3 sand=art(3.,fold(w*.069+.099*mot));
   vec3 fine=art(1.,fold(w*.178));
   vec3 scrub=art(4.,fold(w*.18));
   float off=length(t-clamp(t,vec2(0.),vec2(63.)));
   float outside=smoothstep(.0,6.,off);
   float seed=texture(contacts,w/64.).g;
   float blend=smoothstep(.123,.785,seed+.489*(mot.y-.5)+.311*(mot.x-.489))*(1.-outside);
   vec3 dune=mix(sand,fine*vec3(1.046,.967,.814),.411+.174*mot.r);
   col=mix(dune*.917,scrub*vec3(.941,1.074,1.027),blend*.91);
   col*=.78+.271*mot.x+.161*mot.y;
   rough=.958;bump=.091*value(sand)+.014*value(fine);
 }
 vec3 D=dFdx(vP),_E=(-dFdy(vP)),T=cross(_E,n),B=cross(n,D);
 float det=dot(D,T);
 vec3 slope=(T*dFdx(bump)+B*(-dFdy(bump)))*sign(det)/max(abs(det),.00001);
 if(rough>0.)n=normalize(n-clamp(slope,vec3(-.23),vec3(.23)));
 float sh=pcf(p,n),hemi=sat(.5+.5*n.y);
 float oc=mix(field.r,1.,smoothstep(.08,1.36,p.y));
 float contact=0.;
 if(k==7.||k==16.||k==15.){
  vec2 d=p.xz-player.xz;
  if(dot(d,d)<2.6){
   contact=max(bootAO(p.xz,sole0,sole1),bootAO(p.xz,sole2,sole3));
   oc*=1.-.369*exp(-dot(d,d)*5.);
  }
  vec2 c=max(abs(p.xz-vec2(19.-shift,21.))-.4,0.);
  oc*=1.-.81*exp(-dot(c,c)*18.);
 }
 vec3 fill=mix(morningbounce,morningsky,hemi)*(.756+.33*mot.x);
 float nd=max(dot(n,lightDir),0.);
 float sun=sh*(.087+.913*nd);
 if(k==10.)sun=sh*.638;
 if(k==16.)sun*=.673;
 vec3 daylight=morningkey*sun;
 vec3 radiance=toLight(col)*(daylight+fill)*mix(.124,1.,sat(oc*ao));
 if(k==8.||k==11.)radiance+=metal*(vec3(.069,.044,.022)+vec3(.38,.256,.138)*pow(max(.0,dot(n,normalize(lightDir+V))),23.)*sh);
 if(k==15.)radiance=toLight(col)*vec3(1.246,.97,.773)*(.024+1.64*smoothstep(-.719,.028,p.y));
 if(k==10.)radiance+=.081*toLight(col);
 if(k==12.)radiance=toLight(col)*(.519+.658*fill+.633*sh*morningkey);
 // Sparse windblown streaks, in world space, never moving whole ground textures.
 if((k==7.||k==16.)&&driftEnabled>.5){
  vec2 drift=vec2(p.x+p.z*.26,p.z-p.x*.26);
  float wind=texture(grain,drift*vec2(.011,.122)-vec2(tick*.018,.0)).r;
  float dust=texture(grain,drift*vec2(.012,.379)-vec2(tick*.026,.0)).a;
  float sand=smoothstep(.694,.925,wind*.728+.281*dust);
  radiance=mix(radiance,vec3(.901,.562,.297),sand*(k==7.?.091:.191)*sh);
 }
 vec3 result=toPrint(radiance*(1.-.895*contact));
 float haze=smoothstep(20.,43.,max(abs(p.x-26.),abs(p.z-27.)));
 result=mix(result,vec3(.819,.684,.514),haze*.756);
 if(mode==1)result=.52+.47*n;
 if(mode==2)result=vec3(.075+.925*sun);
 return vec4(result,k==12.?.4:1.);
}

void fragment(){vec4 _o=_frag(FRONT_FACING,vec4(FRAGCOORD.x,VIEWPORT_SIZE.y-FRAGCOORD.y,FRAGCOORD.zw));{float _d=clamp((_pz-camNear)/(camFar-camNear),0.,1.);ALBEDO=vec3(floor(_d*256.)/256.,fract(_d*256.),_o.a);}}
