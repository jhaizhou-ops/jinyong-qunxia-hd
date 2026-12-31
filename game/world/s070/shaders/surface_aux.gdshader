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
uniform float tick;
uniform float breeze;
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform sampler2D contacts : filter_linear_mipmap, repeat_disable;
uniform sampler2D meadowMap : filter_linear_mipmap, repeat_disable;
uniform sampler2D atlas0 : filter_linear_mipmap, repeat_disable;
uniform sampler2D atlas1 : filter_linear_mipmap, repeat_disable;
uniform sampler2D atlas2 : filter_linear_mipmap, repeat_disable;
uniform vec3 sole0;
uniform vec3 sole1;
uniform vec3 sole2;
uniform vec3 sole3;
uniform float dew;
uniform int mode;
uniform vec2 towardsEye;
uniform mat4 shadowMatrix;
uniform sampler2D sunMap : filter_nearest, repeat_disable;
uniform vec3 lightDir;
uniform float shadowRes;
uniform mat3 timberRamp;
uniform mat3 caneRamp;
uniform mat3 fieldRamp;
uniform mat3 foliageRamp;
uniform mat3 stoneRamp;
uniform mat3 barkRamp;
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
 // Only leaves or blade tips have a nonzero flexibility. Stalk bases have zero weight.
 float k=CUSTOM1.xyz.y*breeze;
 if(k>0.){
  float w=dot(p.xz,vec2(.78,.37))-tick*1.59;
  float breeze_l=.56+.27*sin(w*.38+tick*.23);
  p.x+=k*breeze_l*(sin(w)+.49*sin(1.9*p.y-tick*2.7+p.z));
  p.z+=k*breeze_l*(.44*cos(w*1.34)+.31*sin(p.x*3.-tick*1.26));
  p.y+=k*.18*sin(4.2*p.x+2.*p.z-tick*2.6);
 }
 vN=normalize(mat3(MODEL_MATRIX)*CUSTOM2.xyz);vColor=CUSTOM0.xyz;vInfo=CUSTOM1.xyz;
 vTex=UV;vP=p;POSITION=PROJECTION_MATRIX*VIEW_MATRIX*vec4(p,1.);
 vec4 _vv=INV_PROJECTION_MATRIX*POSITION;_pz=-_vv.z/_vv.w; if(_cull)POSITION=vec4(2.,2.,2.,1.);
}

vec2 cell(vec2 ij,vec2 uv){return .5*ij+.008+.484*clamp(uv,vec2(0.),vec2(1.));}
vec2 mirrorUV(vec2 u){return 1.-abs(mod(u,2.)-1.);}
vec3 sampleSpray(){
 vec3 leaf=texture(atlas2,cell(vec2(1.,1.),vTex)).rgb;
 if(leaf.b>leaf.g*.75||leaf.g<.19)discard;
 return leaf;
}
float bootAO(vec2 p,vec3 a,vec3 b){
 vec2 dir=b.xy-a.xy;
 float t=clamp(dot(p-a.xy,dir)/max(.00001,dot(dir,dir)),0.,1.);
 vec2 d=p-mix(a.xy,b.xy,t);
 float z=max(0.,mix(a.z,b.z,t));
 float width=.118+.51*z;
 return exp(-dot(d,d)/(width*width)-z*10.);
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
 float L=0.;
 for(int i=-1;i<=1;i++)for(int j=-1;j<=1;j++){
  vec2 v=s.xy+(dx*float(i)+dx.yx*float(j))*.97;
  L+=step(z,_unpack(texture(sunMap,_fy(v))).r);
 }
 return L/9.;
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

float sat(float x){return clamp(x,0.,1.);}
float value(vec3 v){return dot(v,vec3(.28,.59,.13));}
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
 // Keep the ground and everything behind the actor. This affects only
 // the reveal camera, never the normal view, sunlight or collision.
 if(cutaway&&p.y>player.y+.032&&dot(p.xz-player.xz,towardsEye)>-.003)discard;
 float leaf=float(k==5.||k==6.||k==19.);
 vec3 V=normalize(cameraPosition-p);
 vec2 uv=vTex;
 float bump=0.;
 float rough=.82;
 float tone=value(col);
 if(k==1.||k==2.||k==18.){
   vec2 seed=p.xz*.136;
   vec3 art;
   if(k==2.){
     vec2 bands=vec2(abs(n.y)>.75?p.x+p.z:uv.x,uv.y);
     art=texture(atlas0,cell(vec2(0.),mirrorUV(bands*vec2(.71,.38)+seed))).rgb;
     col=ramp(caneRamp,.45+(tone-.54)*1.11+(value(art)-.531)*1.12);
     rough=.52+(art.r-.6)*.31;
   }else if(k==18.){
     art=texture(atlas2,cell(vec2(0.),mirrorUV(uv*vec2(.72,.47)))).rgb;
     col=ramp(barkRamp,.34+(value(art)-.34)*.78+.68*(tone-.24));rough=.92;
   }else{
     vec2 plank=abs(n.y)>.7?vec2(p.x,p.z):(abs(n.x)>.65?vec2(p.z,p.y):vec2(p.x,p.y));
     art=texture(atlas0,cell(vec2(1.,0.),mirrorUV(plank*vec2(.36,.24)))).rgb;
     col=ramp(timberRamp,.27+(tone-.24)*1.42+(value(art)-.24)*1.15);rough=.54+.35*value(art);
   }
   bump=value(art)*.053;
 }else if(k==3.){
   vec2 u=p.xz+vec2(p.y*.45,p.y*.26);
   vec2 seed=floor(u+.5);
   vec2 jitter=vec2(fract(dot(seed,vec2(.237,.462))),fract(dot(seed,vec2(.723,.892))));
   vec3 stone=texture(atlas0,cell(vec2(0.,1.),mirrorUV(.64*u+jitter))).rgb;
   vec4 spots=texture(grain,u*.12);
   float rim=smoothstep(.31,.50,max(abs(fract(u.x+.5)-.5),abs(fract(u.y+.5)-.5)));
   float moss=smoothstep(.59,.88,spots.r*.59+spots.a*.41+.19*rim);
   col=ramp(stoneRamp,.49+(tone-.41)*.82+(value(stone)-.46)*1.21);rough=.67-.28*spots.r-.19*dew*spots.a;
   col=mix(col,ramp(fieldRamp,tone*.67),moss*.365);
   col*=1.-rim*.17;
   bump=value(stone)*.049;
 }else if(k==4.){
   // One non-wrapping surface in world units. No local UVs, per-cell randoms, atlas patches or grid-derived normals.
   vec2 footprint=p.xz;
   vec2 farUV=vec2(56.)-5.*exp(-max(footprint-51.,vec2(0.))*.2);
   vec2 nearUV=5.*exp(min(footprint-5.,vec2(0.))*.2);
   vec2 surfaceUV=mix(footprint,nearUV,lessThan(footprint,vec2(5.)));
   surfaceUV=mix(surfaceUV,farUV,greaterThan(footprint,vec2(51.)));
   col=texture(meadowMap,surfaceUV/56.).rgb;
   rough=.94;
   vec2 scale=vec2(1./2688.,0.);
   float dh=value(texture(meadowMap,surfaceUV/56.+scale.xy).rgb)-value(col);
   float dv=value(texture(meadowMap,surfaceUV/56.+scale.yx).rgb)-value(col);
   n=normalize(n+vec3(-dh,0.,-dv)*.75);
 }else if(k==11.)col*=.87+.26*texture(grain,vTex*vec2(.12,1.)).b;
 else if(k==13.||k==14.||k==15.||k==16.){
   vec2 index=k==13.?vec2(0.):k==14.?vec2(0.,1.):k==15.?vec2(1.):vec2(1.,0.);
   col=texture(atlas1,cell(index,k==16.?fract(vTex):vTex)).rgb;
   if(k==13.)col*=vec3(.94,.94,.91);
   if(k==16.){col*=.98;rough=.22;}else rough=.94;
 }else if(k==17.){
   vec3 trim=texture(atlas2,cell(vec2(1.,0.),vec2(mirrorUV(vTex*.89).x,.203-.93*vTex.y))).rgb;
   col=mix(col,trim,.75);rough=.45;
 }else if(k==19.){
   vec3 spray=sampleSpray();
   col=ramp(foliageRamp,.24+(tone-.19)*1.14+.58*(spray.g-.42));rough=.66;
 }else if(k==5.||k==6.){
   col=ramp(foliageRamp,.11+.9*tone);rough=.66;
 }else if(k==8.){rough=.3;col=mix(col,vec3(.71,.47,.20),.19);
 }else if(k==9.){col=mix(col,vec3(.91,.81,.63),.20);}
 else if(k==10.){rough=.27;}
 else if(k==20.){
   float r=length(uv-.5);
   float ring=sin(62.*r+sin(uv.x*12.)*.8+sin(uv.y*18.)*.6);
   col=ramp(timberRamp,.69+.065*ring-.27*smoothstep(.37,.49,r));rough=.83;
 }
 vec3 dpdx=dFdx(vP),dpdy=(-dFdy(vP)),T=cross(dpdy,n),B=cross(n,dpdx);
 float det=dot(dpdx,T);
 vec3 slope=(T*dFdx(bump)+B*(-dFdy(bump)))*sign(det)/max(abs(det),.00001);
 if(bump>0.)n=normalize(n-clamp(slope,vec3(-.19),vec3(.19)));
 // All families, from foliage to pottery, share the same local illumination.
 float NL=dot(n,lightDir);
 float hemi=sat(n.y*.5+.5);
 float sh=pcf(p,n);
 // Direct light comes only from the fixed sun and the scene's own shadow depth.
 float sun=sh;
 float raw=sat(NL);
 float diffuse=mix(raw,smoothstep(-.18,.66,NL),.37);
 if(leaf>.5)diffuse=mix(.43+.54*abs(NL),diffuse,.22);
 float oc=texture(contacts,(p.xz-vec2(4.))/48.).r;
 oc=mix(oc,1.,smoothstep(.07,1.52,p.y));
 if(k==12.){oc=1.;diffuse=.70;}
 float contact=0.;
 if(k==4.||k==3.||k==6.||k==19.){
  vec2 f=p.xz-player.xz;
  if(dot(f,f)<2.6&&p.y<.37){
    contact=max(bootAO(p.xz,sole0,sole1),bootAO(p.xz,sole2,sole3));
    oc*=1.-.39*exp(-dot(f,f)*5.);
  }
 }
 float localAO=mix(.11,1.,sat(ao*oc));
 // Warm window-facing planes and cool skylight. Fade into broad jade shadow away from the clearing.
 
 vec3 lightAmbient=mix(morningbounce,morningsky,hemi);
 float skyAccess=.967;
 float direct=sun*diffuse;
 if(k==2.)direct*=mix(.35,1.,smoothstep(.16,1.,p.y));
 if(k==3.)direct*=1.05;
 if(k==6.||k==19.)direct*=.59;
 if(k==4.)direct*=.435;
 if(k==5.)direct*=.389;
 if(k==1.||k==2.||k==18.)localAO*=mix(.56,1.,smoothstep(.1,.56,p.y));
 vec3 diffuseColor=toLight(col);
 vec3 sunLight=morningkey;
 vec3 light=lightAmbient*skyAccess*localAO+sunLight*direct*(.7+.3*localAO);
 // Diffuse reflection from the sunlit paving. Warms lower planes without a point light.
 if(k==1.||k==2.)light+=vec3(.136,.081,.034)*(1.-.64*hemi)*localAO;
 vec3 radiance=diffuseColor*light;
 if(k==2.||k==1.){
   float glint=pow(1.-abs(dot(n,V)),3.);
   radiance+=glint*vec3(.05,.029,.009)*sun;
 }
 
 float nv=sat(dot(n,V));
 vec3 H=normalize(lightDir+V);
 float spec=pow(sat(dot(H,n)),mix(72.,6.,rough*rough));
 float fres=pow(1.-nv,4.);
 radiance+=sunLight*(spec*(1.-rough)*(.155+.175*fres)+fres*.028)*sun;
 if(leaf>.5)radiance+=sunLight*(.028+.115*max(-NL,0.))*sun*vec3(.72,.87,.22)*hemi;
 if(k==16.||k==10.)radiance+=vec3(.09,.12,.15)*fres;
 // Lanterns are unlit in daylight: red paper and reflected skylight, no emissive wash.
 if(k==7.)radiance=diffuseColor*(.79*lightAmbient+sunLight*(direct+.12*sun)+vec3(.29,.19,.096));
 if(leaf>.5&&dew>.0)radiance+=vec3(.74,.84,.69)*sun*dew*(k==5.?.16:1.)*pow(max(dot(H,n),0.),133.);
 if(k==12.){
   radiance=mix(radiance,diffuseColor*vec3(.99,.98,.98),.71);
   if(col.r>.39&&col.g<.35*col.r&&col.b<.36*col.r)radiance*=vec3(1.04,.75,.84);
 }
 radiance*=1.-.78*contact;
 vec3 result=toPrint(radiance);
 if(mode==1)result=.52+.47*n;
 if(mode==2)result=mix(vec3(.068,.117,.18),vec3(1.,.83,.46),sh*sat(.12+diffuse));
 return vec4(result,1.);
}

void fragment(){vec4 _o=_frag(FRONT_FACING,vec4(FRAGCOORD.x,VIEWPORT_SIZE.y-FRAGCOORD.y,FRAGCOORD.zw));{float _d=clamp((_pz-camNear)/(camFar-camNear),0.,1.);ALBEDO=vec3(floor(_d*256.)/256.,fract(_d*256.),_o.a);}}
