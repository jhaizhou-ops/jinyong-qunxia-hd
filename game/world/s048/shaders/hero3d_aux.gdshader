shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, ambient_light_disabled, fog_disabled;
// 自动生成：hero3d（aux），源自场景线 three.js 着色器，勿手改
uniform mat4 viewMatrixU;
uniform vec3 cameraPosition;
uniform float camNear;
uniform float camFar;
uniform bool cutaway;
uniform sampler2D fade : filter_linear, repeat_disable;
uniform sampler2D skin3d : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nrm3d : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform sampler2D contacts : filter_linear_mipmap, repeat_disable;
uniform sampler2D meadowMap : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D atlas0 : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D atlas1 : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D atlas2 : filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 player;
uniform vec3 sole0;
uniform vec3 sole1;
uniform vec3 sole2;
uniform vec3 sole3;
uniform float dew;
uniform int mode;
uniform float heroExposure;
uniform float nrmFlipY;
uniform float alphaCut;
uniform bool useNrm;
uniform bool useMats;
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

varying vec2 vMats;
void vertex(){bool _cull=false;
 // When the main depth test found no obstruction, avoid shading the second
 // layer entirely. The one-texel test stays on the GPU, without readback.
 _cull=(cutaway && texture(fade,_fy(vec2(.5))).r==0.);
 vec3 objectNormal=NORMAL;


 vec3 transformed=VERTEX;vec3 objectNormal_=NORMAL;

 vP=(MODEL_MATRIX*vec4(transformed,1.)).xyz;vN=normalize(mat3(MODEL_MATRIX)*objectNormal);vColor=vec3(0.);vInfo=vec3(12.,0.,1.);vTex=UV;vMats=COLOR.rg;
 POSITION=PROJECTION_MATRIX*VIEW_MATRIX*vec4(vP,1.);
 vec4 _vv=INV_PROJECTION_MATRIX*POSITION;_pz=-_vv.z/_vv.w; if(_cull)POSITION=vec4(2.,2.,2.,1.);
}

vec4 oldBoard(vec2 t){return texture(meadowMap,t*vec2(1.,2048./2304.));}
vec3 finishMap(float id,vec2 t){
 return texture(meadowMap,(vec2((id-3.)*340.+3.,2051.)+vec2(334.,250.)*clamp(t,0.,1.))/vec2(2048.,2304.)).rgb;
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

float sat(float x){return clamp(x,0.,1.);}
float value(vec3 v){return dot(v,vec3(.28,.59,.13));}
vec4 _frag(bool _ff,vec4 _fc){
 vec3 p=vP;
 vec3 flatN=vec3(0.,1.,0.),viewN=vec3(0.,0.,1.);
 vec4 alb=texture(skin3d,vTex);
 if(alb.a<alphaCut)discard;                 // 镂空：本体 0.5；头发外壳内层 0.42、外层 0.58
 vec3 col=alb.rgb,n=normalize(vN);
 if(!_ff)n=-n;
 if(useNrm){
  // 切线空间法线贴图：用屏幕导数现算切线框架（不需要切线属性）
  vec3 m=texture(nrm3d,vTex).xyz*2.-1.;m.y*=nrmFlipY;
  vec3 dp1=dFdx(vP),dp2=(-dFdy(vP));vec2 du1=dFdx(vTex),du2=(-dFdy(vTex));
  vec3 a1=cross(dp2,n),a2=cross(n,dp1);
  vec3 Tg=a1*du1.x+a2*du2.x,Bg=a1*du1.y+a2*du2.y;
  float s=inversesqrt(max(1e-12,max(dot(Tg,Tg),dot(Bg,Bg))));
  n=normalize(mat3(Tg*s,Bg*s,n)*m);
 }
 flatN=n;viewN=normalize(mat3(viewMatrixU)*n);
 float k=12.,ao=1.;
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
   col=oldBoard(surfaceUV/56.).rgb;
   rough=.94;
   vec2 scale=vec2(1./2688.,0.);
   float dh=value(oldBoard(surfaceUV/56.+scale.xy).rgb)-value(col);
   float dv=value(oldBoard(surfaceUV/56.+scale.yx).rgb)-value(col);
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
   // 与场景同一套光：天光环境 + 太阳（逐像素朝向 + 场景阴影）。
   // 布料略带包裹的漫反射，正对镜头的受光像素曝光与旧版一致。
   vec3 F=normalize(transpose(mat3(viewMatrixU))*vec3(0.,0.,1.));
   sun=pcf(p+n*.03,n);           // 模型自己投影，按法线稍微外推防自身条纹
   float h=max(0.,p.y-player.y);
   // 4. 脚下压暗：与场景贴地物件同样随高度恢复
   float foot=mix(.5,1.,smoothstep(.0,.75,h));
   // 布料按半包裹漫反射：背光而来的晨光也能绕到正面，进阴影时才有明显落差
   // 粗布：漫反射包裹更宽（明暗过渡宽而软），不出任何高光
   float wrapN=sat((NL+.6)/1.6),wrapF=sat((dot(F,lightDir)+.6)/1.6);
   vec3 ambN=mix(morningbounce,morningsky,hemi)*foot;
   vec3 lightN=ambN+sunLight*sun*wrapN;
   // 主角补光：从镜头方向打一点暖光（游戏常用的人物补光），背光时脸不被青色天光染绿；只照朝镜头的面，不产生高光
   lightN+=sunLight*.10*sat(viewN.z)*vec3(1.,.93,.82);
   // 4. 地面反光：脚下石板受光时，从下往上给小腿、衣摆一点暖光
   float floorSun=sampleVisibility(vec3(player.x,player.y+.02,player.z),.0006);
   lightN+=vec3(.136,.081,.034)*2.4*floorSun*(1.-smoothstep(.15,1.5,h))*(1.-.55*hemi);
   vec3 lightRef=mix(morningbounce,morningsky,sat(F.y*.5+.5))+sunLight*wrapF;
   radiance=diffuseColor*lightN*(heroExposure/dot(lightRef,vec3(.2126,.7152,.0722)));
   // 轮廓光：朝太阳一侧、侧向镜头的边缘
   vec3 Lh=normalize(vec3(lightDir.x,0.,lightDir.z));
   // 去掉边缘亮线（那是缎面、塑料的光感）；粗布在掠射处发绒、偏暗
   radiance*=1.-.28*pow(1.-sat(viewN.z),2.);
   if(useMats){
    // 皮肤：明暗交界处透出暖红（次表面散射的近似），暗部不死灰
    float skin=sat(vMats.r),hair=sat(vMats.g);
    float sss=smoothstep(-.35,.2,NL)*(1.-smoothstep(.2,.7,NL));
    radiance+=diffuseColor*sunLight*sun*vec3(.55,.2,.12)*sss*.55*skin*(heroExposure/dot(lightRef,vec3(.2126,.7152,.0722)));
    radiance+=diffuseColor*vec3(.06,.025,.015)*skin;
    // 头发：顺着发丝方向的暗淡光泽（各向异性），发丝方向近似取"沿表面向下"
    vec3 Tg=normalize(vec3(0.,1.,0.)-n*n.y+1e-4),Hh=normalize(lightDir+V);float th=dot(Tg,Hh);
    float sh=pow(sqrt(max(0.,1.-th*th)),48.)*sun*sat(NL+.2);
    radiance+=sunLight*vec3(.85,.8,.75)*sh*.07*hair;
   }
   if(col.r>.39&&col.g<.35*col.r&&col.b<.36*col.r)radiance*=vec3(1.04,.75,.84);
 }
 radiance*=1.-.78*contact;
 vec3 result=toPrint(radiance);
 if(mode==1)result=.52+.47*n;
 if(mode==2)result=mix(vec3(.068,.117,.18),vec3(1.,.83,.46),sh*sat(.12+diffuse));
 return vec4(result,.4);            // 透明通道 0.4 标记人物像素（遮挡检测用来排除人物自身）
}

void fragment(){vec4 _o=_frag(FRONT_FACING,vec4(FRAGCOORD.x,VIEWPORT_SIZE.y-FRAGCOORD.y,FRAGCOORD.zw));{float _d=clamp((_pz-camNear)/(camFar-camNear),0.,1.);ALBEDO=vec3(floor(_d*256.)/256.,fract(_d*256.),_o.a);}}
