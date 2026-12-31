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
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform sampler2D contacts : filter_linear, repeat_disable;
uniform sampler2D atlas1 : filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 sole0;
uniform vec3 sole1;
uniform vec3 sole2;
uniform vec3 sole3;
uniform float torch;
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
 if(abs(CUSTOM1.xyz.x-42.)<.5){
  float tip=smoothstep(2.06,2.45,p.y);
  p.x+=tip*.06*sin(tick*6.5+p.x*2.156+p.z*.716);
  p.y+=tip*.078*sin(tick*9.2+p.z+p.x*.153);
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
 float rough=0.,metal=0.;
 float inside=field.a;
 if(k==15.){col=vec3(.149,.378,.29);metal=.47;rough=.029;
 }else if(k==18.){col=art(4.,fold(wall*1.4));rough=.02;
 }else if(k==1.){
  vec3 brick=art(0.,fold(wall*vec2(.208,.32)+.019*mot));
  vec3 crust=art(1.,fold(wall*vec2(.197,.278)+mot*.048));
  float plaster=smoothstep(.555,.827,mot.x+.298*(mot.y-.43)+.168*smoothstep(2.31,2.73,p.y));
  col=mix(brick,crust,plaster)*vec3(.839,.95,1.096)*(.824+.261*mot.r);
  rough=.074;
 }else if(k==2.||k==4.||k==16.||k==14.){
  vec3 clay=art(1.,fold(wall*vec2(.261,.411)+.072*mot));
  col=clay*vec3(.854,.964,1.084)*(.77+.293*mot.x);
  if(k==16.)col=mix(col,art(3.,fold(wall*.212)),.55)*.77;
  if(k==14.)col*=.861+.194*mot.y;
  if(k==4.)col*=.68;
  rough=.109;
 }else if(k==3.){
  vec2 t=p.xz+.19*(mot-.5);
  vec3 brick=art(2.,fold(t*.119));
  vec3 sand=art(3.,fold(t*.186+.097*mot));
  float dunes=smoothstep(.42,.744,.67*mot.x+.268*mot.y+.35*(1.-field.r));
  col=mix(brick*vec3(.887,1.046,1.202),sand*vec3(.827,.894,.951),dunes*.72)*(.766+.46*mot.y);
  vec2 outside=p.xz-clamp(p.xz,vec2(0.),vec2(63.));
  inside*=1.-smoothstep(.1,3.,length(outside));
  vec2 a=p.xz-vec2(37.36,42.24);
  vec2 b=p.xz-vec2(15.9,41.8);
  vec2 seal=dot(a,a)<dot(b,b)?a/3.704:b/2.191;
  float dist=length(seal);
  if(dist<1.){
   vec3 pattern=art(5.,.5+seal*.448)*vec3(1.22,1.039,.86);
   float fade_l=(1.-smoothstep(.84,.987,dist))*(1.-smoothstep(.43,.737,mot.y));
   col=mix(col,pattern,.765*fade_l);
  }
  rough=.085;
 }else if(k>=5.&&k<=7.){
  col=mix(art(0.,fold(wall*vec2(.208,.32)+.019*mot)),art(4.,vec2(uv.x,(k-5.+uv.y)/3.)),smoothstep(.183,.53,mot.r+.123*mot.y))*.894;rough=.041;
 }else if(k==8.){vec2 door=vec2(uv.x,clamp(uv.y,.003,.997));
  col=art(5.,door)*1.243;
  if(abs(uv.y-.5)>.498)col=art(6.,fold(vec2(uv.x,.5*uv.y+.5)))*.889;
  rough=.15;metal=.234;
 }else if(k==9.){col=art(6.,fold(uv))*vec3(1.087,.955,.876);rough=.073;
 }else if(k==10.||k==11.){
  vec3 mural=art(k-3.,uv);
  float edge=min(min(uv.x,uv.y),min(1.-uv.x,1.-uv.y));
  float wear=texture(grain,wall*.154).a;
  vec3 fade_l=art(0.,fold(wall*vec2(.208,.32)+.019*mot))*vec3(.799,.91,1.03);
  col=mix(fade_l,mural*.965,smoothstep(.0,.164,edge+.15*(wear-.51)));rough=.038;
 }else if(k==13.||k==77.||k==44.){
  col=art(9.,fold(wall*1.38))*vec3(1.052,1.081,.962);rough=.018;metal=.84;
 }else if(k==74.||k==75.){
  col=art(11.,vec2(uv.x,uv.y*.471+.011+(k==75.?.5:0.)))*1.083;rough=.033;
 }else if(k==76.){col=art(12.,vec2(uv.x,uv.y*.466+.013));rough=.016;
 }else if(k==64.||k==78.){col=art(13.,fold(wall*.87))*.763;rough=.037;}
 vec3 D=dFdx(vP),_E=(-dFdy(vP)),T=cross(_E,n),B=cross(n,D);
 float det=dot(D,T);float bump=rough*value(col);
 vec3 slope=(T*dFdx(bump)+B*(-dFdy(bump)))*sign(det)/max(abs(det),.00001);
 if(rough>0.)n=normalize(n-clamp(slope,vec3(-.23),vec3(.23)));
 float sh=pcf(p,n),hemi=sat(.5+.5*n.y);
 float oc=mix(field.r,1.,smoothstep(.076,1.35,p.y));
 float contact=0.;
 if(k==3.){
  vec2 d=p.xz-player.xz;
  if(dot(d,d)<2.6){
   contact=max(bootAO(p.xz,sole0,sole1),bootAO(p.xz,sole2,sole3));
   oc*=1.-.39*exp(-dot(d,d)*5.);
  }
 }
 vec2 foot=p.xz-lightDir.xz*p.y/lightDir.y;
 vec4 aperture=texture(contacts,foot/64.);
 float cloud=texture(grain,foot*.066).r;
 float sun=sh*min(1.,.052+aperture.b*(.58+.72*cloud));
 float diffuse=sat(dot(n,lightDir));
 float crackle=.953+.049*sin(5.9*tick+.814*p.x)+.037*cos(9.17*tick+p.z*.873);
 crackle*=.817+.162*sin(p.x*.578+p.z*.943);
 float amber=field.g*torch*crackle/(1.+.69*(p.y-2.21)*(p.y-2.21));
 vec3 sunlight=morningkey*vec3(.754,.967,1.263)*sun*(.15+.85*diffuse);
 vec3 fill=mix(morningbounce,morningsky,hemi)*(.767+.191*field.b);
 vec3 warm=vec3(2.632,1.087,.341)*amber;
 if(k==1.||k==2.||k==5.||k==6.||k==7.){
  float soot=smoothstep(2.037,2.794,p.y)*smoothstep(.37,.836,field.g);
  col*=1.-.74*soot;
 }
 float local=mix(.106,1.,sat(oc*ao));
 vec3 radiance=toLight(col)*(sunlight+warm+fill)*local;
 float spec=pow(sat(dot(n,normalize(V+lightDir))),27.);
 radiance+=metal*(vec3(.029,.021,.011)+vec3(.079,.035,.023)*amber+spec*sun);
 if(k==8.||k==9.)radiance+=toLight(col)*vec3(.174,.222,.292);
 if(k==42.&&torch==0.)discard;
 if(k==42.)radiance=mix(vec3(3.32,.392,.04),vec3(4.22,3.28,1.174),(1.-smoothstep(2.078,2.415,p.y)))*(.63+.47*crackle)*torch;
 if(k==13.)radiance*=.674;
 if(k==15.)radiance+=vec3(.006,.033,.019);
 if(k==8.)radiance*=1.25;
 if(k==12.)radiance=toLight(col)*(.511+fill*.543+sunlight*.531+warm*.62);
 if(k>=74.&&k<=78.)radiance+=.359*toLight(col);
 radiance*=1.-.885*contact;
 vec3 result=toPrint(radiance);
 float edge=smoothstep(.0,.941,inside);
 if(k==3.||k==4.)result=mix(vec3(.026,.022,.032)+.068*col,result,edge);
 if(mode==1)result=.52+.47*n;
 if(mode==2)result=vec3(.075+.925*sun);
 return vec4(result,k==12.?.4:1.);
}

void fragment(){vec4 _o=_frag(FRONT_FACING,vec4(FRAGCOORD.x,VIEWPORT_SIZE.y-FRAGCOORD.y,FRAGCOORD.zw));{float _d=clamp((_pz-camNear)/(camFar-camNear),0.,1.);ALBEDO=vec3(floor(_d*256.)/256.,fract(_d*256.),_o.a);}}
