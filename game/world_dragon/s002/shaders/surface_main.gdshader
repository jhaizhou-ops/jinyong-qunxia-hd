shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, ambient_light_disabled, fog_disabled;
// 自动生成：surface（main），源自场景线 three.js 着色器，勿手改
uniform mat4 viewMatrixU;
uniform vec3 cameraPosition;
uniform float camNear;
uniform float camFar;
uniform vec3 player;
uniform bool cutaway;
uniform sampler2D fade : filter_linear, repeat_disable;
uniform float pitch;
uniform vec2 towardsEye;
uniform float tick;
uniform float breeze;
uniform sampler2D inlay : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D rugPaint : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D muralPaint : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D joineryPaint : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D brocadePaint : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D bandsPaint : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D iconPaint : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D slatePaint : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform sampler2D contacts : filter_linear_mipmap, repeat_disable;
uniform sampler2D meadowMap : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D atlas0 : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D atlas1 : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D atlas2 : filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 sole0;
uniform vec3 sole1;
uniform vec3 sole2;
uniform vec3 sole3;
uniform float dew;
uniform vec4 hallBox;
uniform vec4 yardX;
uniform vec4 foothill;
uniform vec4 fogEdge;
uniform vec4 accentField;
uniform int mode;
uniform bool reflectPass;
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
 if(abs(CUSTOM1.xyz.x-226.)<.5){
   float phase=dot(p.xz,vec2(.51,.39))-2.67*tick+7.3*UV.x;
   p.y+=breeze*UV.x*(.111*sin(phase)+.045*sin(1.66*phase));
   p.xz+=breeze*UV.x*vec2(.067,.074)*cos(phase);
 }

 if(abs(CUSTOM1.xyz.x-129.)<.5){
   float phase=dot(p.xz,vec2(.63,.41))-1.83*tick+5.26*UV.y;
   float w=breeze*UV.y*UV.y*(.17+.83*smoothstep(.74,1.,UV.y));
   p.xz+=w*vec2(.076,.083)*sin(phase+.84*UV.x);
   p.y+=w*.032*cos(phase+1.86*UV.x);
 }

 if(k>0.&&CUSTOM1.xyz.x<129.5){
  float w=dot(p.xz,vec2(.78,.37))-tick*1.59;
  float breeze_l=.56+.27*sin(w*.38+tick*.23);
  p.x+=k*breeze_l*(sin(w)+.49*sin(1.9*p.y-tick*2.7+p.z));
  p.z+=k*breeze_l*(.44*cos(w*1.34)+.31*sin(p.x*3.-tick*1.26));
  p.y+=k*.18*sin(4.2*p.x+2.*p.z-tick*2.6);
 }
 if(abs(CUSTOM1.xyz.x-42.)<.5){
   float tip=smoothstep(1.54,1.865,p.y);
   p.x+=.019*tip*sin(6.7*tick+p.z+.9*p.x);
   p.y+=.019*tip*(.74*sin(tick*5.2+p.x)+.36*cos(11.5*tick+p.z));
 }
 if(abs(CUSTOM1.xyz.x-59.)<.5){
   float flutter=.048*sin(tick*1.92+p.x*.89+p.z*.39-4.*UV.y);
   float cloth=flutter*sin(UV.y*3.141593)*sin(UV.x*3.141593);
   p.xz+=vec2(.69,.73)*cloth;
 }
 if(abs(CUSTOM1.xyz.x-66.)<.5){
   float phase=2.42*tick+.48*p.x+.23*p.z-6.25*UV.x;
   float v=UV.x*UV.x*breeze;
   p.y+=v*(.134*sin(phase)+.034*sin(phase*1.71));
   p.xz+=vec2(.084,.067)*v*cos(phase);
 }
 // CUSTOM2.xyz.xyz is a local displacement only on the two crown materials.
 vec3 lightingNormal=CUSTOM2.xyz;
 if(abs(CUSTOM1.xyz.x-31.)<.5){
  vec2 toward=towardsEye;
  p.xz+=CUSTOM2.xyz.x*vec2(toward.y,-toward.x);
  p.y+=CUSTOM2.xyz.y;
  p.xz+=CUSTOM2.xyz.z*toward;
  lightingNormal=normalize(vec3(toward.x,.27,toward.y));
 }

 if(CUSTOM1.xyz.x>129.5&&CUSTOM1.xyz.x<139.5){
  // The camera sees the petal CUSTOM1.xyz, the sun sees the light-facing profile.
  // Translation is applied only to the upper part, never the base.
   vec3 ray=normalize(vec3(towardsEye.x,pitch,towardsEye.y));
  vec3 side=normalize(vec3(ray.z,0.,-ray.x));
  vec3 above=cross(ray,side);
  vec3 radius=side*CUSTOM2.xyz.x+above*CUSTOM2.xyz.y+ray*CUSTOM2.xyz.z;
  float height=1.-UV.y;
  float phase=dot(p.xz,vec2(.517,.263))-1.86*tick;
  float gust=.5+.5*cos(.52*phase+.381*tick);
  p+=radius;
  p.x+=k*(.817+gust)*(sin(phase)+.43*sin(1.41*phase-1.818*tick+.58*p.z));
  p.z+=k*(.711+.22*gust)*sin(phase*.962+tick*.28);
  lightingNormal=normalize(radius*.671+vec3(.0,.65,.14)+ray*.186);
 }
 if(CUSTOM1.xyz.x>86.5&&CUSTOM1.xyz.x<89.5){
   vec3 toward=normalize(vec3(towardsEye.x,pitch,towardsEye.y));
  vec3 crossAxis=normalize(vec3(toward.z,0.,-toward.x));
  vec3 vertical=cross(toward,crossAxis);
  vec3 offset=crossAxis*CUSTOM2.xyz.x+vertical*CUSTOM2.xyz.y+toward*CUSTOM2.xyz.z;
  p+=offset;
  lightingNormal=normalize(normalize(offset)*.72+vec3(.0,.733,.0)+.12*toward);
 }
 vN=normalize(mat3(MODEL_MATRIX)*lightingNormal);vColor=CUSTOM0.xyz;vInfo=CUSTOM1.xyz;

 vTex=UV;
 vP=p;POSITION=PROJECTION_MATRIX*VIEW_MATRIX*vec4(p,1.);
 vec4 _vv=INV_PROJECTION_MATRIX*POSITION;_pz=-_vv.z/_vv.w; if(_cull)POSITION=vec4(2.,2.,2.,1.);
}

vec3 handwork(float id,vec2 t){
 vec2 base=.25*vec2(mod(id,4.),floor(id/4.));
 vec2 size=id==0.?vec2(.5,.25):id==8.?vec2(.5):vec2(.25);
 return texture(inlay,base+size*(.006+.988*clamp(t,0.,1.))).rgb;
}
vec4 oldBoard(vec2 t){return texture(meadowMap,t*vec2(1.,2048./2560.));}
vec3 finishMap(float id,vec2 t){
 return texture(meadowMap,(vec2((id-0.)*340.+3.,2051.)+vec2(334.,506.)*clamp(t,0.,1.))/vec2(2048.,2560.)).rgb;
}

vec2 cell(vec2 ij,vec2 uv){return .5*ij+.008+.484*clamp(uv,vec2(0.),vec2(1.));}
vec2 mirrorUV(vec2 u){return 1.-abs(mod(u,2.)-1.);}
// One 4 x 4 material sheet, shared across the normal and solar depth pass.
vec3 detailPaint(float id,vec2 uv){
 vec2 uv0=vec2(mod(id,3.),floor(id/3.))+.008+.984*clamp(uv,0.,1.);
 return texture(rugPaint,uv0/vec2(3.,2.)).rgb;
}
vec3 paint9(float id,vec2 t){
 vec2 cellXY=vec2(mod(id,4.),floor(id/4.));
 return texture(atlas1,(cellXY+.006+.988*clamp(t,0.,1.))/4.).rgb;
}
vec3 hedge(float k){
 vec3 c=texture(inlay,(vec2(mod(k-130.,4.),floor((k-130.)*.25))+.006+.988*vTex)*.25).rgb;
 if(k>=138.){
  float j=k-138.;
  c=texture(inlay,(vec2(3.)+.5*(vec2(mod(j,2.),floor(j*.5))+.012+.976*vTex))*.25).rgb;
 }
 float alpha=max(c.r,max(c.g,c.b));
 if(alpha<.097)discard;
 // Compensate only for coverage at feathered silhouette edges.
 return c*mix(1.24,1.,smoothstep(.096,.399,alpha));
}
vec3 blossoms(float k){
  vec3 winter=k==89.?paint9(3.,vTex):k==87.?paint9(4.,vTex):texture(inlay,(vec2(0.)+.008+.984*vTex)*.25).rgb;
  if(max(winter.r,winter.g)<.141)discard;
  return winter;
  vec3 c=k==89.?paint9(3.,vTex):k==87.?paint9(4.,vTex):texture(atlas0,cell(vec2(0.),vTex)).rgb;
  if(max(c.r,c.g)<.168)discard;
  
  return c;
 }
vec3 cutLeaf(float kind){
 vec3 c=paint9(kind-43.,vTex);
 float a=max(max(c.r,c.g),c.b);
   // Suppress hairline slivers at grazing angles. Evaluate with the real
   // geometric normal rather than the smoothed lighting normal.
   if(kind!=48.){
    vec3 g=cross(dFdx(vP),(-dFdy(vP)));float inc=abs(dot(g,normalize(cameraPosition-vP)))/max(.00000001,length(g));
    float side=1.-smoothstep(.025,.261,inc);
    a*=1.-.921*side;
   }
 if(a<(kind==46.?.101:.183))discard;
 return c*mix(1.0,1.27,1.-smoothstep(.102,.37,a));
}

vec3 vine(){
 vec3 c=paint9(6.,vTex);
 if(max(c.r,max(c.g,c.b))<.123)discard;
 return c;
}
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
vec3 ornament(vec2 start,vec2 size,vec2 uv){
 return oldBoard((start+vec2(3.)+(size-6.)*clamp(uv,0.,1.))/2048.).rgb;
}
vec3 blossom(){vec3 sampleArt=ornament(vec2(1280.,1536.),vec2(512.),vTex);
 if(max(sampleArt.r,max(sampleArt.g,sampleArt.b))<.112)discard;return sampleArt;}
// Reuses a texture unit that was idle in this scene. Surface IDs 200..205.
// Surface coordinates stay attached to the artwork. Reflections are evaluated
// from view and normal, never from time, frame number or screen position.
vec3 caseSample(float id,vec2 coord){
 vec2 u=vec2(mod(id,3.),floor(id/3.))+.009+.982*mirrorUV(coord);
 return texture(muralPaint,u/vec2(3.,2.)).rgb;
}
vec3 caseColor(float id,vec2 uv,vec3 p,vec3 n,vec3 tint){
 vec2 sideUV=abs(n.y)>.65?p.xz:vec2(abs(n.z)>.72?p.x:p.z,-p.y);
 if(id==4.)return caseSample(4.,sideUV*vec2(1.03,1.83))*vec3(.962,.856,.812);
 if(id==5.)return caseSample(5.,uv*.97+.01)*vec3(.779,.672,.611);
 if(id==2.)return mix(caseSample(2.,uv*vec2(.573,.766)+.095*sideUV),tint,.173);
 if(id==3.)return caseSample(3.,sideUV*vec2(2.,1.19))*1.16;
 vec3 polished=caseSample(0.,uv*vec2(.51,1.08)+.18*p.xz);
 vec3 dark=caseSample(1.,uv*vec2(.326,1.31)+.182*p.zx);
 return mix(polished,dark,id==1.?.62:.22);
}
float caseLobe(float delta,float width){
 return exp(-min(22.,delta*delta/(width*width)));
}
vec3 caseLight(float id,vec3 p,vec3 n,vec3 eye,vec2 uv,vec3 albedo,vec3 lit,float sun,float ao){
 vec3 R=reflect(-eye,n);
 float facing=clamp(abs(dot(n,eye)),0.,1.);
 float edge=pow(1.-facing,3.);
 float y=R.y+.165*R.x-.115*R.z;
 float patina=dot(albedo,vec3(.23,.64,.13));
 float overcast=smoothstep(-.294,.74,y);
 float key=caseLobe(y-.317,.119)+caseLobe(y-.702,.041)*.84;
 float edgeGlow=caseLobe(y+.421,.109);
 // Cool skylight and warm reflected wood, separated by the eave shadow.
 vec3 ambient=mix(vec3(.103,.046,.027),vec3(.322,.476,.691),overcast);
 vec3 window=vec3(.827,.942,1.)*key+vec3(.676,.371,.123)*edgeGlow;
 if(id>=4.&&id<6.)return lit*.656+albedo*albedo*.164+vec3(.081,.058,.036)*edge;
 if(id==2.){
  vec3 bronze=vec3(.771,.453,.162);
  float raised=smoothstep(.34,.554,patina);
  return (lit*.269+albedo*albedo*(.113+.22*sun))*mix(.672,1.07,raised)+bronze*(.029+.548*key+.236*edge)*(.113+.903*patina)+vec3(.124,.062,.018)*raised;
 }
 if(id==3.)return lit*.421+vec3(.032,.046,.061)*(.371+patina)+.217*window*(.328+patina)+edge*.093;
 // A room-space strip reflection. It crosses the curved forms with camera
 // movement, leaving the dark face visible instead of raising all the values.
 float u=clamp(uv.x,0.,1.);
 float h=uv.y;
 float plane=smoothstep(-.1,.1,R.x*.467+R.z*.892);
 float brush=smoothstep(.136,.719,patina);
 float phase=h+.21*R.x-.234*R.z+.161*p.z+.137*p.x+.26*u;
 float streak=caseLobe(sin(phase*4.43),.216);
 float band=.5+.5*cos(phase*6.331+1.37);
 float ridge=1.-smoothstep(.0,.037,abs(u-.5));
 float trim=smoothstep(.413,.491,abs(u-.5));
 // A soft cool bounce, crossed by one amber patch from the clerestory.
 float transom=caseLobe(sin(phase*3.14 + .33*p.y),.145);
 vec3 pane=vec3(.952,.458,.152)*transom*mix(.114,.319,1.-plane);
 float a=clamp(.02+.665*brush+.222*band,.034,.88);
 vec3 silver=mix(vec3(.06,.104,.16),vec3(.704,.926,1.093),a);
 float softShadow=mix(.82,1.,sun)*mix(.72,1.,ao);
 vec3 body=ambient*(.046+.187*a)+silver*(.048+.768*plane)*(.328+.891*brush);
 body+=vec3(.831,.909,1.034)*(.283+.478*plane)*streak;
 body+=window*(.062+.342*brush)+edge*.093+pane;
 body+=vec3(.796,.924,.993)*(.582*trim+.573*ridge)*(.492+.508*band);
 return max(vec3(.004),body*softShadow+lit*.054);
}

vec3 finishArt(float k,vec2 st){
 float f=mod(k-150.,16.);
 vec2 cell_l=vec2(mod(f,4.),floor(f*.25));
 vec2 t=(cell_l+.008+.984*clamp(st,0.,1.))*.25;
 vec3 c=k<166.?texture(bandsPaint,t).rgb:texture(slatePaint,t).rgb;
 if(((k>=158.&&k<=161.)||k==174.||k==180.)&&max(c.r,max(c.g,c.b))<.105)discard;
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
 if(reflectPass && p.y<-.43144)discard;
 vec3 col=vColor,n=normalize(vN);
 float k=floor(vInfo.x+.5),ao=vInfo.z,craft=k;if(_npcHole(vP,k,_fc.xy))discard; if(craft>=220.)k=11.;
 // Keep the ground and everything behind the actor. This affects only
 // the reveal camera, never the normal view, sunlight or collision.
 if(cutaway&&p.y>player.y+.032&&dot(p.xz-player.xz,towardsEye)>-.003)discard;
 float exhibit=(k>=200.&&k<=206.)?k-200.:-1.;
 if(exhibit>=0.)k=11.;
 float leaf=float((k>=130.&&k<139.5)||k==87.||k==88.||k==89.||(k>=46.&&k<=48.)||k==27.||k==26.||k==5.||k==6.||k==19.);
 vec3 V=normalize(cameraPosition-p);
 vec2 uv=vTex;
 float bump=0.;
 float rough=.82;
 float tone=value(col);
 if(k==105.||k==106.||k==107.||k==108.||k==109.){
   vec2 plane=abs(n.y)>.68?p.xz:vec2(abs(n.x)>.7?p.z:p.x,-p.y);
   if(k==105.)col=handwork(5.,mirrorUV(vTex));
   if(k==106.)col=paint9(11.,vTex)*vec3(.696,.71,.732);
   if(k==107.)col=handwork(11.,mirrorUV(plane*vec2(.384,.726)))*.872;
   if(k==108.)col=handwork(14.,vTex)*vec3(.739,.643,.562);
   if(k==109.)col=vec3(.204,.198,.178)*(.81+.294*texture(grain,plane*.26).r);
   rough=k==109.?.33:.63;bump=value(col)*.042;
 }else if((k>=130.&&k<139.5)){
   vec3 petal=hedge(k);
   col=petal*vColor;
   col*=mix(vec3(.936,.97,.882),vec3(1.055,1.02,1.06),smoothstep(.0,.85,1.-vTex.y));
   rough=.777;
 }else if(k==111.){col=texture(inlay,(vec2(3.,1.)+.006+.988*vTex)*.25).rgb*vec3(.97,.943,.839);rough=.72;
 }else if(k==103.){
   col=handwork(14.,vTex)*vec3(.671,.642,.552);rough=.971;bump=value(col)*.029;
 }else if(k==104.){
  vec2 uv=abs(n.y)>.65?p.xz:vec2(abs(n.z)>.6?p.x:p.z,-p.y);
  col=paint9(8.,mirrorUV(uv*vec2(.283,.291)))*vec3(.844,.794,.752);
  rough=.619;bump=.048*value(col);
 }else
 if(k==97.){col=vine()*vColor;rough=.75;}else if(k==92.){
   vec2 q=vec2(abs(n.x)>.7?p.z:p.x,-p.y);
   col=ornament(vec2(1420.,1032.),vec2(624.,488.),mirrorUV(q*vec2(.24,.46)));
   col*=mix(vec3(.32,.56,.52),vec3(.99,.979,.90),smoothstep(-.82,.03,p.y));
   vec2 patina=texture(grain,p.xz*.164+p.y*.055).ra;
   float wet=1.-smoothstep(-.817,-.38,p.y+.221*(patina.y-.5));
   float moss=smoothstep(.435,.637,.58*patina.x+.42*patina.y)*smoothstep(-.88,-.47,p.y)*(1.-smoothstep(-.29,-.13,p.y));
   col=mix(col,vec3(.263,.357,.149)*(.614+.89*patina.y),moss*.84);
   col+=vec3(.092,.108,.097)*wet;
   col*=1.-.161*wet;
   bump=.103*value(col);rough=.7-.412*wet;
 }else if(k==93.){
   col=ornament(vec2(810.,1032.),vec2(606.,488.),vTex)*1.098;
   bump=.045*value(col);
 }else if(k==94.){
   col=ornament(vec2(1280.,0.),vec2(768.,256.),vTex);
   rough=.45;
 }else if(k==95.){
   vec2 q=vTex-.5;
   float r=length(q),a=atan(q.y,q.x);
   float spoke=pow(.5+.5*cos(13.*a+r*.54),10.)*smoothstep(.01,.17,r);
   float rim=smoothstep(.381,.497,r);
   col*=.865+.21*r-.138*rim+.082*spoke;
   col+=vec3(.147,.127,.034)*(1.-smoothstep(.002,.17,r));
   rough=.385;
 }else if(k==96.){
   vec2 t=mirrorUV(vec2(p.x*.55,p.z*.37));
   vec3 plank=texture(atlas0,cell(vec2(1.,0.),t)).rgb;
   col*=.68+.89*value(plank);bump=.062*value(plank);rough=.34;
 }else if(k==87.||k==88.||k==89.){
   vec3 sprig=blossoms(k);
   col*=sprig*vec3(1.042,1.04,1.073);
   col*=.926+.21*texture(grain,p.xz*.168+p.y*.06).r;
   rough=.792;
 }else if(k>=81.){
   vec2 coords=clamp(vTex,vec2(0.),vec2(1.)),start=vec2(0.),dim=vec2(1.);
   if(k==81.||k==82.){start=vec2(1024.,(k-81.)*336.);dim=vec2(1024.,336.);}
   if(k==83.){start=vec2(1024.,672.);dim=vec2(312.,864.);}
   if(k==84.){start=vec2(1336.,672.);dim=vec2(144.,864.);}
   if(k==85.||k==86.){start=vec2(1480.,672.+432.*(k-85.));dim=vec2(568.,432.);}
   vec3 art=texture(iconPaint,(start+vec2(4.)+(dim-8.)*coords)/vec2(2048.,1536.)).rgb;
   col=art;
   if(k==81.||k==82.)col*=vec3(.88,.97,1.066);
   if(k==83.)col*=.948;
   if(k==86.)col*=.84;
   rough=k==83.?.69:k==85.?.47:.36;
   bump=(k==83.?.024:.061)*value(art);
 }else if(k>=67.){
  vec2 tc=clamp(vTex,0.,1.);
  vec2 planar=abs(n.y)>.63?p.xz:vec2(abs(n.x)>.63?p.z:p.x,p.y);
  vec4 pat=texture(grain,planar*.104);
  if(k==67.){
   vec3 wash=paint9(9.,mirrorUV(planar*vec2(.372,.41)+.061*pat.ra));
   float wet=(1.-smoothstep(.25,1.34,p.y))*(.37+.65*pat.a);
   float wear=mix(.84,1.03,texture(grain,planar*.043).a);
   col=mix(wash*vec3(1.083,1.108,1.124),vec3(.409,.342,.245),wet*.54)*wear;
   rough=.89;bump=.149*value(wash);
  }else if(k==68.){
   vec3 tile=paint9(10.,tc);
   col=tile*vec3(.55,.61,.65)+vec3(.016,.018,.022);
   col*=.85+.27*pat.a;rough=.43+.16*pat.r;bump=.077*value(tile);
  }else if(k==69.){
   vec3 stone=paint9(11.,tc);
   col=mix(stone,vec3(value(stone)),.51)*vec3(.878,.891,.893);
   rough=.88;bump=value(stone)*.052;
  }else if(k==70.||k==71.||k==72.){
   vec2 t=tc;
   if(k==71.)t=mirrorUV(planar*vec2(1.55,2.4));
   vec3 detail=paint9(12.,vec2(t.x,(k-70.+.044+t.y*.91)/3.));
   col=k==70.?detail*.81:k==71.?detail*.853:detail*vec3(.78,.81,.789);
   rough=k==70.?.83:.456;bump=.071*value(detail);
  }else if(k==73.||k==78.){
   vec2 t=k==73.?tc:mirrorUV(planar*vec2(.763,.962));
   col=paint9(13.,vec2(t.x,.01+t.y*.48+(k==78.?.5:0.)))*.884;
   if(k==78.)col*=vec3(.48,.577,.616);rough=.395;bump=value(col)*.061;
  }else if(k==74.||k==75.){
   col=paint9(14.,vec2(tc.x,.009+tc.y*.481+(k==75.?.50:0.)))*.955;
   rough=.363;bump=value(col)*.052;
  }else if(k==76.||k==77.){
   // Object UVs only: grain follows the moving lid.
   vec2 t=k==76.?tc:mirrorUV(vTex*2.43);
   col=paint9(15.,vec2(t.x,.013+t.y*.47+(k==77.?.503:0.)));
   if(k==77.)col*=.47+.56*vColor;
   rough=k==76.?.82:.338;bump=value(col)*.033;
  }else if(k==80.){
   vec3 inlay_l=paint9(12.,vec2(mirrorUV(vTex).x,.358+.28*mirrorUV(vTex).y));
   col=vColor*(.57+.85*value(inlay_l))+.074*inlay_l;
   rough=.374;bump=.035*value(inlay_l);
  }else if(k==79.){
   vec3 stone=paint9(2.,mirrorUV(planar*.848));
   col=stone*vec3(.883,.861,.802)*(.81+.22*pat.r);
   rough=.83;bump=value(stone)*.087;
  }
 }else if(k==66.){

   float hem=smoothstep(.23,.45,abs(vTex.y-.5));
   col=mix(vColor,vec3(.72,.49,.173),.61*hem);
   rough=.67;
 }else if(k>=60.){
   if(k==60.||k==64.||k==65.){
    float row=k==60.?0.:k==64.?1.:2.;
    vec2 t=clamp(vTex,0.,1.);
    if(k==64.)t=mirrorUV(vec2(abs(n.y)>.63?p.x+p.z*.25:p.x+p.z,abs(n.y)>.63?p.z:p.y)*vec2(.43,1.));
    col=texture(atlas0,vec2(.505+.49*t.x,.504+row*.165+.156*t.y)).rgb;
    rough=.48;bump=value(col)*(k==64.?.025:.065);
   }else{
    vec2 a=k==61.?vec2(0.,.5):k==62.?vec2(.25,.5):vec2(0.,.75);
    col=texture(atlas2,a+.003+.244*clamp(vTex,0.,1.)).rgb;
    col*=k==62.?vec3(.682,.69,.671):k==63.?vec3(.755,.793,.797):vec3(1.043);
    rough=k==63.?.275:.821;bump=value(col)*(k==63.?.014:.031);
   }
 }else if(k>=54.){
   if(k==54.){
    vec3 silk=ornament(vec2(0.,1536.),vec2(512.),vTex);
    float density=smoothstep(.33,.696,value(silk));
    col=vColor*mix(.41,1.13,density)*vec3(1.,.91,.83);
    col*=mix(.53,1.03,smoothstep(.26,.89,silk.r));
    col+=vec3(.28,.21,.079)*smoothstep(.32,.64,silk.g);
    rough=.87;bump=.036*value(silk);
   }else if(k==55.||k==56.){
    col=ornament(vec2(0.,k==55.?512.:0.),vec2(1024.,512.),vTex);
    col*=k==55.?.834:1.18;
    rough=k==55.?.92:.438;bump=.014*value(col);
   }else if(k==57.){
    col=ornament(vec2(512.,1536.),vec2(768.,512.),vTex)*vec3(.93,.949,.941);
    rough=.18;bump=.004*value(col);
   }else if(k==58.){col=blossom()*.91;rough=.64;
   }else if(k==59.){
    vec2 coord=vTex;
    if(!_ff)coord.x=1.-coord.x;
    col=ornament(vec2(1024.,0.),vec2(256.,1024.),coord)*vec3(.955,.909,.869);
    rough=.72;bump=.018*value(col);
   }
 }else if(k>=46.){
  if(k<=48.){
   vec3 sprig=cutLeaf(k);
   col*=sprig;rough=.73;
   if(k==47.)col=mix(col,vec3(.42,.63,.52)*value(sprig),.39);
   if(k==46.||k==47.)col*=vec3(.908,.938,.937)+vec3(.138,.121,.111)*texture(grain,p.xz*.098+p.y*.06).r;
   if(k==48.)col*=vec3(.82,.91,.86);
   if(k==46.)col*=vec3(.948,1.018,1.093);
  }else if(k==49.){
   col=paint9(7.,vTex)*vec3(.846,.869,.898);rough=.84;bump=value(col)*.104;
  }else if(k==50.){
   col=paint9(6.,vTex)*vec3(.97,1.07,1.118);rough=.36;bump=value(col)*.103;
  }else if(k==51.){
   col=paint9(8.,vTex);rough=.72;bump=value(col)*.031;
  }else if(k==52.){
   vec2 q=abs(n.y)>.63?p.xz:vec2(p.x+p.z,p.y);
   vec3 worn=paint9(2.,mirrorUV(q*.548));
   col*=worn*1.66;rough=.73;bump=value(worn)*.091;
  }else if(k==53.){
   col=paint9(8.,mirrorUV(vTex*vec2(1.4,1.)))*vec3(1.45,1.12,1.08);
   rough=.91;bump=.021*value(col);
  }
 }else if(k>=32.){

   vec2 fine=p.xz+vec2(.13,.86)*p.y;
   vec4 dust=texture(grain,.25*fine);
   vec2 tc=clamp(vTex,vec2(.002),vec2(.998));
   if(k==32.){
    col=texture(rugPaint,tc).rgb*vec3(.848,.90,.91);
    col*=.952+.096*dust.g;
    rough=.98;bump=.024*value(col);
   }else if(k==33.){
    col=paint9(9.,tc)*.872;
    rough=.82;bump=value(col)*.012;
   }else if(k==34.){
    col=texture(joineryPaint,tc).rgb*vec3(.74,.75,.8);
    rough=.58;bump=value(col)*.071;
   }else if(k==35.){
    col=texture(brocadePaint,tc).rgb*vec3(.713,.654,.621);
    rough=.77;bump=value(col)*.023;
   }else if(k<40.){
    vec2 coords=tc;
    if(k==37.)coords=vec2(mirrorUV(vec2(p.y*.23,0.)).x,mirrorUV(vec2((p.x+p.z)*1.19,0.)).x);
    if(k==39.)coords=mirrorUV(vec2((p.x+p.z)*.42,p.y*1.9));
    coords.y=(k-36.)*.25+.014+coords.y*.219;
    col=texture(bandsPaint,coords).rgb;
    if(k==37.)col*=.92;
    if(k==38.)col*=.79;
    rough=.47+dust.a*.18;bump=value(col)*(k==36.||k==38.?.079:.033);
   }else if(k==40.){
    vec3 paint=texture(iconPaint,tc*vec2(.5,1.)).rgb;
    col=paint*vec3(.87,.894,.899);
    rough=.57;bump=.021*value(col);
   }else if(k==41.){
    vec3 motif=texture(bandsPaint,vec2(tc.x,.519+.194*tc.y)).rgb;
    float fold=.5+.5*cos(71.*tc.x+sin(7.*tc.y));
    col=mix(motif,mix(vec3(.604,.421,.229),motif,.33)*(.84+.19*fold),smoothstep(.143,.19,tc.y)*(1.-smoothstep(.69,.76,tc.y)));
    rough=.56;bump=.043*value(col);
   }else if(k==43.){
    col=ornament(vec2(1280.,256.),vec2(768.),vec2(mirrorUV(vec2(vTex.x*2.,0.)).x,1.-vTex.y));rough=.49;
   }else if(k==44.){
    col*=.74+.48*dust.r;
    col=mix(col,vec3(.14,.29,.233),smoothstep(.72,.96,dust.a)*.45);
    rough=.23+.22*dust.a;bump=.014*dust.r;
   }else if(k==45.){
    vec3 slate=texture(slatePaint,mirrorUV((p.xz+p.y)*.76)).rgb;
    col=slate*vec3(.815,.88,.91);bump=value(slate)*.06;rough=.38;
   }
 }else if(k==1.||k==2.||k==18.){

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
   col*=1.-rim*.078;
   vec3 tile=paint9(2.,mirrorUV(p.xz*.447+jitter*.321));
   col=mix(col,tile*vec3(1.034,1.066,1.091),.59);
   col*=p.z>28.?vec3(.784,.819,.883):vec3(.96,.915,.856);
   col*=.871+.187*fract(dot(seed,vec2(.643,.217)));col*=1.-.105*rim;
   col*=.86+.249*texture(grain,p.xz*.036).r;
   float aged=texture(grain,p.xz*.023).r;
   float spot=texture(grain,p.xz*.166).a;
   col*=.779+.319*aged+.083*spot;
   col*=1.-.116*rim*smoothstep(.31,.656,spot);
   rough=.511+.201*spots.a;bump=.067*value(tile);
 }else if(k==4.){rough=.912;
 }else if(k==21.){
   // Triplanar rock: coherent dip and relief across the whole mountain.
   vec3 q=p*vec3(.134,.092,.134);
   q.y+=.018*p.x-.012*p.z;
   vec3 axis=pow(abs(n),vec3(3.));axis/=max(.001,dot(axis,vec3(1.)));
   vec2 salt=texture(grain,p.xz*.029+p.y*.013).ra;
   q+=vec3(salt.x,salt.y,salt.y)*.118;
   vec3 cliffs=paint9(0.,mirrorUV(q.zy))*axis.x+paint9(0.,mirrorUV(q.xy+.247))*axis.z+paint9(0.,mirrorUV(q.xz+.131))*axis.y;
   // Second, finer formation follows a different fault. Its distribution
   // is continuous between the height field and foreground shelves.
   vec2 lap=vec2(q.x+.83*q.z,-q.y+.25*q.z)+.095*salt;
   vec3 secondary=texture(atlas2,vec2(.255,.755)+.24*mirrorUV(lap*1.43)).rgb;
   float joint=smoothstep(.32,.68,.73*salt.r+.27*salt.g);
   cliffs=mix(cliffs,secondary,.275+.285*joint);
   float grass=smoothstep(.61,.95,n.y)*smoothstep(.35,.79,.6*salt.x+.4*salt.y);
   vec3 cover=paint9(1.,mirrorUV(p.xz*.175));
   col=mix(cliffs*mix(vec3(.63,.75,.8),vec3(1.06,1.01,.89),salt.y),cover*vec3(.57,.71,.61),.72*grass);
   float stratum=(p.x+p.z)*.78-p.y*.087+.633*salt.y;
   float split=1.-smoothstep(.025,.162,abs(fract(stratum)-.5));
   float steep=1.-smoothstep(.31,.86,n.y);
   float runnel=texture(grain,vec2(p.x+p.z*.844,p.y*.21)*.125).r;
   col*=.87+.26*value(vColor)-.142*split*steep;
   col*=1.-steep*.221*smoothstep(.482,.77,runnel);
   float patina=smoothstep(.51,.83,.63*salt.g+.37*runnel)*smoothstep(.14,.8,n.y+.07);
   col=mix(col,col*vec3(.738,.881,.64),patina);
   col=mix(col,col*vec3(.55,.704,.744),smoothstep(.08,.83,salt.x)*.38);
   rough=.95;bump=.14*value(cliffs)+.022*(1.-split)*steep;
 }else if(k==22.||k==23.||k==24.||k==25.){
   vec2 q=abs(n.y)>.68?p.xz:vec2(p.x+p.z,p.y);
   vec4 f=texture(grain,q*.16);
   float gr=value(paint9(2.,mirrorUV(q*.53)));
   col*=.61+.54*gr+.22*f.r;
   if(k==22.){rough=.36;col*=.82+.29*f.a;}
   if(k==23.){rough=.39;col*=.88+.13*sin(6.*q.y+f.a*2.);}
   if(k==24.){rough=.37;col=mix(col,paint9(6.,mirrorUV(q*.82))*.85,.55);}
   if(k==25.){col*=.83+.24*texture(grain,q*.042).r;rough=.8;}
   bump=.076*gr;
 }else if(k==27.){
   vec3 sprig=sampleSpray();
   col*=.46+sprig.g*1.12;rough=.78;
 }else if(k==26.){
   rough=.69;col*=.77+.39*texture(grain,p.xz*.23).r;
 }else if(k==30.){
   vec2 artUV=vTex;
   if(vTex.x>.5&&vTex.x<.625&&vTex.y<.5&&!_ff)artUV.x=1.125-vTex.x;
   vec4 tex=oldBoard(artUV);if(tex.a<.41)discard;
   col=tex.rgb*(.922+.144*texture(grain,p.xz*.47).g);
   if(n.y>.95&&p.y>.015&&p.y<.04)col*=vec3(.73,.79,.84);
   rough=.89;
 }else if(k==31.){
   vec4 tex=oldBoard(vTex);if(tex.a<.45)discard;
   
   col=tex.rgb;
 }else if(k==11.)col*=.87+.26*texture(grain,vTex*vec2(.12,1.)).b;
 else if(k==17.){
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
 if(k==98.){
  vec3 silken=detailPaint(0.,vTex);
  col=silken*vec3(1.115,.994,.88);
  rough=.71;bump=.026*value(silken);
 }
 if(k==99.){
  col=detailPaint(1.,vTex)*vec3(.99,.92,.715);rough=.32;bump=.073*value(col);
 }
 if(k==100.||k==110.){
  vec2 st=abs(n.y)>.65?p.xz:vec2(abs(n.z)>.65?p.x:p.z,-p.y);
  vec3 lacquer=detailPaint(k==110.?5.:2.,mirrorUV(st*vec2(.641,.992)));
  col=k==110.?lacquer*vec3(.827,.754,.592):vec3(.045,.035,.03)+lacquer*1.331;
  rough=.28;bump=.017*value(col);
 }
 if(k==101.||k==102.){
  col=detailPaint(k==101.?3.:4.,vTex)*(k==101.?1.06:.768);
  rough=.76;bump=.046*value(col);
 }
 if(k==112.||k==113.||k==114.){
  col=vColor;
  float wear=texture(grain,p.xz*.29+p.y*.13).r;
  col*=.87+.182*wear;rough=k==112.?.211:.295;bump=.014*wear;
 }
 if(k>=115.&&k<=126.){
   vec2 t=abs(n.y)>.61?p.xz:vec2(abs(n.z)>.65?p.x:p.z,-p.y);
   if(k==115.)col=mix(handwork(3.,mirrorUV(t*vec2(.372,.467)))*.949,paint9(5.,mirrorUV(t*.384))*.742,smoothstep(.19,.93,p.y));
   if(k==116.)col=paint9(8.,vTex)*vec3(.838,.876,.91);
   if(k==117.)col=handwork(10.,mirrorUV(t*.347))*vec3(.641,.679,.711);
   if(k==118.)col=paint9(6.,mirrorUV(t*vec2(.314,.67)))*.73;
   if(k==119.)col=handwork(11.,vTex)*vec3(.913,.726,.538);
   if(k==120.)col=handwork(14.,vTex)*vec3(.89,.76,.683);
   if(k==121.)col=handwork(5.,mirrorUV(t*.64))*.831;
   if(k==122.||k==79.){
    vec2 cellp=t+.5,dist=abs(fract(cellp)-.5);
    float joint=smoothstep(.468,.5,max(dist.x,dist.y));
    float wear=texture(grain,(floor(cellp)+.5)/128.).x;
    col=mix(paint9(2.,mirrorUV(t*.226)),vec3(.615,.604,.585),.35)*vec3(.791,.831,.91)*(.951+.101*wear-.251*joint);
    bump=.021*value(col)-.023*joint;
   }
   if(k==123.){
    vec2 crag=abs(n.y)>.57?p.xz:vec2(p.x+p.z,-p.y);
    vec2 wash=texture(grain,crag*.027).ra;
    col=paint9(0.,mirrorUV(crag*vec2(.102,.101)+.081*wash))*.673;
    col*=vec3(.837,.906,.956)*(.61+.42*wash.x+.12*wash.y);
   }
   if(k==124.)col=paint9(13.,mirrorUV(t*vec2(.816,.431)))*vec3(.682,.639,.517);
   if(k==125.)col=vColor;
   if(k==126.)col=mix(handwork(8.,vTex),handwork(8.,vColor.xy),vColor.z)*vec3(.88,.95,1.046);
   bump=value(col)*.042;rough=k==121.?.31:.71;
 }
 if(k==105.){col=paint9(14.,vTex)*.736;bump=.016*value(col);rough=.32;}
 if(k==109.){col=paint9(15.,vTex)*.86;bump=.014*value(col);rough=.417;}
 if(k==103.||k==104.||k==107.||k==108.){
    float objectSlot=k==103.?0.:k==104.?1.:k==107.?2.:3.;
    col=ornament(vec2(256.*objectSlot,512.),vec2(256.,512.),vTex)*.926;
    rough=.694;bump=.029*value(col);
 }
 if(k==128.||k==129.){
   vec2 start=vec2(4.,k==129.?4.:260.);
   col=ornament(start,vec2(1016.,504.),vec2(vTex.y,_ff?1.-vTex.x:vTex.x));
   float gilded=smoothstep(.32,.738,col.g)*smoothstep(.07,.31,col.r-col.b);
   rough=mix(.649,.292,gilded);
   bump=.019*value(col)+.026*gilded;
 }
 if(k==127.){col=handwork(15.,mirrorUV(vec2(vTex.x,-p.y*.654)))*1.193;rough=.612;}

 if(k==4.||k==140.){
   vec2 t=p.xz;
   vec2 flow=texture(grain,t*.054).rg;
   vec2 micro=texture(grain,t*.341).ra;
   float streak=texture(grain,(t+vec2(.7*t.y,0.))*vec2(.048,.204)).g;
   vec3 powder=paint9(1.,mirrorUV(t*.135+.078*flow));
   vec3 drift=paint9(7.,mirrorUV(t*.162+.037*flow));
   float wind=smoothstep(.214,.805,.394*flow.x+.606*streak);
   col=mix(powder,drift,wind*.67)*vec3(.791,.824,.876);
   col*=.864+.114*flow.y+.049*streak;
   if(k==4.){
    vec2 m=texture(contacts,(t+.292*(flow-.5)+.186*(micro-.5))/64.).gb;
    float edge=m.x+.254*m.y+.088*(micro.x-.5);
    vec3 soil=paint9(12.,mirrorUV(t*.262+.03*flow));
    vec3 frost=paint9(15.,mirrorUV(t*.184+.071*micro));
    col=mix(col,mix(frost*.868,soil*.821,smoothstep(.301,.501,edge)),smoothstep(.202,.435,edge));
   }
   float worn=smoothstep(.12,.44,1.-n.y+(.08*micro.y-.04));
   col=mix(col,paint9(0.,mirrorUV(t*.23))*vec3(.49,.537,.616),worn*.66);
   bump=.021*value(col)+.011*streak;rough=.735;
 }
 if(k==142.){
   vec2 q=abs(n.y)>.63?p.xz:vec2(p.x+p.z,-p.y);
   col=paint9(0.,mirrorUV(q*.641))*vec3(.75,.738,.677);rough=.797;bump=.071*value(col);
 }
 if(k==143.){col=paint9(11.,vTex)*.812;rough=.631;}
 if(k>=150.&&k<182.){
   vec2 q=abs(n.y)>.62?p.xz:vec2(abs(n.z)>.7?p.x:p.z,-p.y);
   vec2 uv0=vTex;
   if(k==150.||k==151.||k==155.||k==157.||k==173.||k==175.||k>=177.&&k!=179.&&k!=180.)uv0=mirrorUV(q*vec2(.612,.396));
   col=finishArt(k,uv0)*vColor;
   if(k==150.||k==166.||k==167.||k==171.)col*=vec3(.731,.753,.757);
   if(k==153.||k==156.)col*=vec3(.817,.773,.759);
   if(k==169.)col*=vec3(.631,.682,.706);
   if(k==154.)col*=vec3(.87,.823,.776);
   if(k==178.)col*=.827;
   bump=value(col)*(k==155.?.021:.032);
   rough=k==155.?.25:k==165.||k==169.?.34:.693;
 }
 if(exhibit>=0.){
  col=caseColor(exhibit,vTex,p,n,vColor);
  bump=exhibit==2.?.017:exhibit>=4.?.012:.002;
  rough=exhibit==4.?.73:.381;
 }
 // Shade the original calligraphy in place; no font substitution or projection changes.
 if(k==129.){
   vec2 st=vTex;
   float x=min(st.x,1.-st.x),y=min(st.y,1.-st.y);
   float edge=min(x,y*2.62);
   vec3 jac=finishMap(3.,1.-abs(mod(st*vec2(1.15,2.85),2.)-1.));
   float fold=cos(16.6*st.x+1.56*st.y+.33*sin(10.*st.y))+.36*cos(37.*st.x+2.*st.y);
   col*=clamp(vec3(1.)+(jac-vec3(.917,.836,.723))*1.35,.69,1.22)*(.958+.056*fold);
   if(edge<.085){
     float along=x<y*2.62?st.y*2.62:st.x;
     vec3 stitch=finishMap(4.,vec2(fract(along*6.8),.218+.56*clamp(edge/.079,0.,1.)));
     float yarn=smoothstep(.18,.57,stitch.r);
     vec3 trim=mix(vec3(.066,.134,.286)*(.8+.36*stitch.b),stitch*vec3(1.17,1.11,1.02),yarn);
     trim=mix(trim,vec3(.95,.746,.357),1.-smoothstep(.002,.008,abs(edge-.074)));
     col=mix(trim,col,smoothstep(.073,.085,edge));
   }
   rough=.6; bump=.009*value(col)+.007*fold;
 }
 if(craft==226.){
   float r=min(vTex.y,1.-vTex.y);
   vec3 silk=finishMap(4.,vec2(fract(vTex.x*8.),.222+.554*vTex.y));
   col=mix(vColor*(.89+.32*silk.b),silk,.55*smoothstep(.23,.71,silk.r));
   col=mix(col,vec3(.96,.711,.344),1.-smoothstep(.023,.069,abs(r-.089)));
   rough=.52;bump=.005*value(col);
 }
 if(craft==223.){col=vColor;rough=.244;bump=.001;}
 if(craft==220.){col=finishMap(0.,vTex);rough=.83;bump=.0012*value(col);}
 if(craft==221.||craft==222.){
   col=finishMap(craft-220.,vTex)*(craft==221.?vec3(.91,1.12,1.17):vec3(1.21,1.14,1.08));
   rough=.377;bump=.013*value(col);
 }
 if(craft==224.){
   vec2 st=abs(n.y)>.6?p.xz:vec2(vTex.x,p.y);
   col=finishMap(5.,mirrorUV(st*1.7))*vec3(.974,.976,.943);
   rough=.92;bump=.017*value(col);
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
 float oc=texture(contacts,p.xz/64.).r;
 oc=mix(oc,1.,smoothstep(.025,1.452,p.y));
 if(k==31.||k==12.){oc=1.;diffuse=.70;}
 if(k==4.){
  vec2 a=p.xz;
  
 }
 float contact=0.;
 if(k==117.||k==122.||k==120.||k==96.||k==52.||k==32.||k==30.||k==25.||k==4.||k==3.||k==6.||k==19.){
  vec2 f=p.xz-player.xz;
  if(dot(f,f)<2.6&&p.y<player.y+.25){
    contact=max(bootAO(p.xz,sole0,sole1),bootAO(p.xz,sole2,sole3));
    oc*=1.-.39*exp(-dot(f,f)*5.);
  }
 }
 float localAO=mix(.11,1.,sat(ao*oc));
 // Warm window-facing planes and cool skylight. Fade into broad jade shadow away from the clearing.
 
 vec3 lightAmbient=mix(morningbounce,morningsky,hemi);
 // Late sunlight broken by the ridge. Same world field for scenery and actor.
 vec2 footprint=p.xz-lightDir.xz*(p.y/max(.23,lightDir.y));
 float cloud=texture(grain,footprint*.0059+vec2(.413,.036)).r;
 float skyAccess=.968;
 float sunBreak=mix(.64,1.084,smoothstep(.19,.684,cloud));
 // Light path across the courtyard is tied to the horizontal ground plane;
 // let the base and horizon read cooler and quieter than the hall.
 float yard=smoothstep(yardX.x,yardX.y,p.x)*(1.-smoothstep(yardX.z,yardX.w,p.x));
 float direct=sun*diffuse*sunBreak*(.906+.176*yard);
 if(k==2.)direct*=mix(.35,1.,smoothstep(.16,1.,p.y));
 if(k==3.)direct*=1.05;
 if(k==6.||k==19.)direct*=.59;
 if(k==4.)direct*=.615+.136*smoothstep(.28,.76,texture(grain,p.xz*.023).r);
 if(k==27.)direct*=.49;
 if((k>=130.&&k<139.5)||k==46.||k==47.||k==48.||k==87.||k==88.||k==89.){
    direct*=.54;
    lightAmbient*=vec3(.91,1.008,1.039)*mix(.8,1.06,smoothstep(.3,5.9,p.y));
 }
 if(k==49.)direct*=.83;
 if(k==50.)direct*=.81;
 if(k==21.)localAO*=.75+.25*smoothstep(-2.,4.,p.y);
 if(k==30.)direct*=.66;
 if(k==3.)direct*=.827;
 if(k==21.)direct*=.72;
 if(k==5.)direct*=.389;
 if(k==1.||k==2.||k==18.)localAO*=mix(.56,1.,smoothstep(.1,.56,p.y));
 // Indirect light under the eaves. Side lamps interpolate along the original paired rows.
 vec2 edges=smoothstep(vec2(-1.),vec2(1.),min(p.xz-hallBox.xy,hallBox.zw-p.xz));
 float hall=edges.x*edges.y;
 lightAmbient=mix(lightAmbient,vec3(.427,.338,.281)+.211*lightAmbient,hall);
 direct*=1.-.246*hall;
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
 if(leaf>.5){
   float transmit=pow(max(0.,dot(-lightDir,V)*.5+.5),3.);
   radiance+=sunLight*(.013+.108*max(-NL,0.)+.094*transmit)*sun*vec3(.79,.81,.251)*hemi;
 }
 if(k==50.)radiance+=diffuseColor*vec3(.25,.21,.11)+vec3(.032,.025,.014)*fres;
 if(k==54.){
   float glow=.96+.04*sin(3.47*tick+p.x*3.+p.z);
   float core=(1.-smoothstep(.08,.53,abs(vTex.y-.46)))*(.82+.18*sin(vTex.x*3.14159));
   radiance=.38*radiance+glow*(.386+core*.721)*toLight(col)*vec3(1.4,1.12,.92)+.047*core*vColor;
 }
 if(k==69.||k==70.||k==79.)radiance=diffuseColor*vec3(.295,.322,.34)+.817*radiance;
 if(k==71.||k==72.||k==77.)radiance+=diffuseColor*vec3(.205,.16,.09)+vec3(.082,.058,.02)*fres;
 if(k==68.)radiance+=vec3(.026,.039,.048)*fres;
 if(k==80.)radiance+=.305*diffuseColor;
 if(k==73.||k==74.||k==75.)radiance+=vec3(.117,.087,.062)*diffuseColor;
 if(k==81.||k==82.)radiance+=diffuseColor*.34+vec3(.049,.046,.043)*fres;
 if(k==84.||k==86.)radiance+=diffuseColor*.223;
 if(k==83.)radiance+=diffuseColor*.158;
 if(k==30.&&vTex.x>.625&&vTex.y<.125)radiance+=diffuseColor*.325;
 if(k==85.)radiance=diffuseColor*(.384+.185*vTex.y)+vec3(.076,.025,.008)+.185*radiance;
 if(k==63.)radiance+=vec3(.077,.079,.084)*fres;
 if(k==57.)radiance+=vec3(.132,.162,.191)*pow(max(0.,dot(n,normalize(V+vec3(-.6,.82,.22)))),41.);
 if(k==61.)radiance+=.245*diffuseColor;
 if(k==60.||k==64.)radiance+=vec3(.018,.011,.004)*pow(1.-nv,2.);
 if(k==57.)radiance+=vec3(.049,.071,.098)*fres+.115*diffuseColor;
 if(k==58.)radiance+=.18*diffuseColor;
 if(k==59.)radiance=mix(radiance,diffuseColor,.56);
 if(k==16.||k==10.)radiance+=vec3(.09,.12,.15)*fres;
 // Lanterns are unlit in daylight: red paper and reflected skylight, no emissive wash.
 if(k==7.)radiance=diffuseColor*(.79*lightAmbient+sunLight*(direct+.12*sun)+vec3(.29,.19,.096));
 if(leaf>.5&&dew>.0)radiance+=vec3(.74,.84,.69)*sun*dew*(k==5.?.16:1.)*pow(max(dot(H,n),0.),133.);
 if(k==31.||k==12.){
   radiance=mix(radiance,diffuseColor*vec3(.99,.98,.98),.71);
   if(col.r>.39&&col.g<.35*col.r&&col.b<.36*col.r)radiance*=vec3(1.04,.75,.84);
 }
 if(k==105.||k==106.||k==107.||k==108.||k==109.){
   vec2 plane=abs(n.y)>.68?p.xz:vec2(abs(n.x)>.7?p.z:p.x,-p.y);
   if(k==105.)col=handwork(5.,mirrorUV(vTex));
   if(k==106.)col=paint9(11.,vTex)*vec3(.696,.71,.732);
   if(k==107.)col=handwork(11.,mirrorUV(plane*vec2(.384,.726)))*.872;
   if(k==108.)col=handwork(14.,vTex)*vec3(.739,.643,.562);
   if(k==109.)col=vec3(.204,.198,.178)*(.81+.294*texture(grain,plane*.26).r);
   rough=k==109.?.33:.63;bump=value(col)*.042;
 }else if((k>=130.&&k<139.5)){
  float pigment=smoothstep(.014,.134,max(col.r-col.g,col.b-col.g)+.091*col.g);
  float milk=smoothstep(.342,.648,min(col.r,col.b));
  float petal=max(milk,pigment);
  float back=.64+.36*max(0.,dot(-lightDir,V));
  vec3 body=diffuseColor*(.421+.231*(1.-vTex.y)+.356*petal*back);
  float dapple=texture(grain,p.xz*.029+p.y*.017).r;
  radiance=(.757*radiance+body)*(.719+.376*dapple);
  float red=smoothstep(.09,.516,col.r-col.g);
  if(k>=134.&&k<=137.)radiance*=vec3(.942,.791,.686);
  radiance.g+=.034*red*radiance.r;
  radiance.b+=.036*red*radiance.r;
  radiance+=vec3(.126,.078,.018)*petal*sun*pow(1.-nv,2.4);
 }
 if(k==43.)radiance+=vec3(.292,.051,.009)*(1.-.52*abs(n.y));
 if(k==97.||k==87.||k==88.){
   float translucency=.211+.26*max(0.,dot(-lightDir,V));
   radiance+=diffuseColor*vec3(1.086,.871,.951)*translucency;
 }
 if(k==94.)radiance+=.66*diffuseColor;
 if(k==42.)radiance=vec3(2.3,1.473,.38)*(.982+.042*sin(tick*7.+p.x));
 if(k==33.)radiance+=.238*diffuseColor;
 if(k==34.)radiance+=vec3(.29,.112,.04)*pow(col,vec3(2.5));
 if(k==32.)radiance+=.212*diffuseColor;
 if(k==40.)radiance=mix(radiance,.716*diffuseColor,.82);
 radiance*=1.-.86*contact;
 if(k==105.||k==109.)radiance+=vec3(.069,.087,.114)*fres+vec3(.117,.083,.043)*pow(max(.0,dot(n,normalize(V+lightDir))),21.);
 // Separate transmitted light, woven pattern and reflected highlights.
 if(k==98.){
   vec3 cloth=detailPaint(0.,vTex);
   float weave=smoothstep(.555,.926,cloth.r);
   float subtle=texture(grain,p.zy*vec2(4.71,2.33)).a;
   float folds=.5+.5*cos(37.699*vTex.x);
   float middle=pow(max(0.,sin(vTex.y*3.141593)),1.83);
   float core=middle*(.279+.721*nv*nv);
   float transmission=(.226+.79*core)*(.478+.514*weave+.052*subtle)*(1.-.361*pow(folds,3.));
   radiance=radiance*.217+vec3(.892,.077,.009)*transmission+diffuseColor*.167;
   radiance+=vec3(.392,.09,.003)*pow(weave,2.)*core;
 }
 if(k==99.||k==113.||k==114.||k==100.||k==110.||k==112.){
   float gloss=pow(max(0.,dot(n,normalize(V+lightDir))),24.);
   float edge=pow(1.-nv,2.8);
   float band=pow(max(0.,dot(n,normalize(V+vec3(-.25,.63,.71)))),13.);
   vec3 glint=k==113.||k==99.?vec3(1.,.713,.274):vec3(.811,.893,1.);
   float strength=k==100.||k==110.?.152:k==112.?.261:.552;
   radiance*=k==113.?.474:k==114.?.327:.73;
   radiance+=diffuseColor*(k==112.?.277:.110)+glint*strength*(.124*edge+.318*gloss+.172*band);
   if(k==114.){
    vec3 sky=vec3(.462,.634,.761);
    float angle=dot(n,normalize(vec3(.81,.17,.52)));
    float stroke=pow(sat(1.-abs(angle-.774)*3.1),3.);
    float weight=.433+.444*angle+.096*value(texture(grain,p.yx*vec2(.174,.631)).rgb);
    float shine=.5+.5*cos(7.17*p.y+1.43*p.x+1.61*p.z+2.12*dot(n,V));
    vec3 bounce=mix(vec3(.691,.783,.948),vec3(.989,.812,.551),.46+.44*n.z);
    radiance=radiance*weight+bounce*(.09+.085*shine+.287*pow(shine,9.)+.037*sun)+sky*(.146*edge+.272*stroke);
   }
 }
 if(k==101.)radiance+=.387*diffuseColor;
 if(k==102.)radiance=radiance*.738+diffuseColor*.244;
 if(k==111.)radiance=radiance*.311+diffuseColor*.896+vec3(.247,.074,.011)*(1.-abs(vTex.y-.5));
 if(k==126.)radiance=radiance*.647+diffuseColor*.357;
 if(k==124.||k==125.)radiance=radiance*.62+diffuseColor*(.421+.143*sun);
 if(k==121.)radiance=radiance*.62+diffuseColor*.163+.057*vec3(1.,.79,.34)*fres;
 if(k==123.){
   float haze=1.-smoothstep(-8.,.41,min(p.x-foothill.x,p.z-foothill.y));
   float fissure=texture(grain,p.xz*.091-.017*p.y).r;
   radiance*=.663+.32*fissure;
   radiance=mix(radiance,vec3(.348,.442,.531),.057+.139*smoothstep(4.,13.,p.y)+foothill.w*haze);
 }
 if(k==128.||k==129.){
   float gilt=smoothstep(.263,.745,col.g)*smoothstep(.055,.224,col.r-col.b);
   radiance=.66*radiance+diffuseColor*(.393+.366*gilt);
   radiance+=vec3(.22,.145,.051)*gilt*pow(1.-nv,2.);
 }
 if(k==127.)radiance+=diffuseColor*.121;
 if(k==120.)radiance+=diffuseColor*.135;
 if(k==105.)radiance+=diffuseColor*.25+vec3(.21,.133,.064)*pow(max(dot(n,H),0.),38.);
 if(k==117.||k==106.)radiance*=vec3(.818,.884,.932);
 if(k==64.||k==118.)radiance*=vec3(.754,.77,.828);
 if(k==4.||k==122.||k==115.||k==123.){
  float slope=1.-smoothstep(8.,16.,min(p.z-foothill.y,p.x-foothill.x));
  float canopy=texture(grain,p.xz*.027).g;
  radiance*=mix(vec3(1.),vec3(.533,.629,.783),slope*(.64+.36*canopy));
 }
 vec2 fAccent=p.xz-accentField.xy;
 radiance+=diffuseColor*vec3(.349,.159,.062)*exp(-accentField.z*dot(fAccent,fAccent))*accentField.w;
 if(exhibit>=0.)radiance=caseLight(exhibit,p,n,V,vTex,col,radiance,sun,localAO);
 if(k==4.||k==140.||k==88.){
  float sparkle=smoothstep(.848,.975,texture(grain,p.xz*2.87).r);
  radiance*=mix(vec3(.682,.791,1.021),vec3(.953,.962,.983),sun);
  radiance+=vec3(.118,.156,.187)*sparkle*sun*max(0.,n.y);
 }
 if(k==4.||k==140.){
  float m=texture(grain,p.xz*.123).g;
  float edge=smoothstep(fogEdge.z,fogEdge.w,max(abs(p.x-fogEdge.x),abs(p.z-fogEdge.y)));
  radiance*=mix(vec3(1.),vec3(.691,.741,.941),edge*.616)*(.943+.098*m);
 }
 if(craft==223.||craft==221.||craft==222.){
   float flash=pow(max(dot(n,normalize(V+lightDir)),0.),48.);
   float rim=pow(1.-clamp(dot(n,V),0.,1.),3.);
   vec3 ref=reflect(-V,n);
   float band=pow(max(0.,1.-abs(ref.y-.22)),8.);
   float grainMetal=texture(grain,p.xy*vec2(.67,.31)+p.z*.83).r;
   float metal=(.46+.33*grainMetal)*(.49+.49*band+.21*rim);
   radiance=radiance*metal+diffuseColor*(.048+.41*rim+.26*band)+vec3(.56,.398,.201)*flash*sun;
 }
 if(k>=150.&&k<182.){
   radiance=radiance*.863+diffuseColor*vec3(.21,.172,.113);
   if(k==155.||k==165.||k==169.)radiance+=vec3(.448,.352,.232)*(.129*fres+pow(max(0.,dot(n,H)),32.));
   if(k==168.)radiance+=diffuseColor*vec3(1.29,.793,.41);
 }
 if(craft==226.)radiance=radiance*.64+.368*diffuseColor;
 if(craft==220.){
   vec2 f=vTex-.5;
   float core=1.-smoothstep(.08,.681,length(f*vec2(.95,1.12)));
   radiance=toLight(col)*vec3(1.27,1.031,.77)*(.684+.632*core+.017*sin(tick*4.21+p.x))+.052*radiance;
 }
 if(k==213.){
   vec2 a=p.xz-vec2(23.,20.);
   float r=length(a);
   float wave=sin(54.*r-2.3*tick+3.*a.x);
   float glint=pow(max(0.,sin(a.x*17.+a.y*13.+.22*wave+.17*sin(tick))),12.);
   radiance=mix(vec3(.062,.206,.242),vec3(.139,.314,.389),smoothstep(-.27,.22,a.x+a.y+.025*wave));
   radiance*=1.-.49*smoothstep(.309,.382,r);
   radiance+=vec3(.122,.149,.176)*glint*smoothstep(-.2,.1,a.y);
  }
 vec3 result=toPrint(radiance);
 if(k==123.){
   float depth=max(foothill.x-p.x,foothill.y-p.z);
   float stria=texture(grain,p.xz*.071+p.y*.018).r;
   float banks=smoothstep(.6,12.,depth+2.76*(stria-.47)-.22*p.y);
   result=mix(result,vec3(.591,.668,.721)+.102*stria,foothill.z*banks);
 }
 float fringe=smoothstep(fogEdge.z,fogEdge.w,max(abs(p.x-fogEdge.x),abs(p.z-fogEdge.y)));
 result=mix(result,vec3(.563,.684,.717),fringe*fringe*.335);
 if(mode==1)result=.52+.47*n;
 if(mode==2)result=mix(vec3(.068,.117,.18),vec3(1.,.83,.46),sh*sat(.12+diffuse));
 return vec4(result,1.);
}

void fragment(){vec4 _o=_frag(FRONT_FACING,vec4(FRAGCOORD.x,VIEWPORT_SIZE.y-FRAGCOORD.y,FRAGCOORD.zw));ALBEDO=_o.rgb;}
