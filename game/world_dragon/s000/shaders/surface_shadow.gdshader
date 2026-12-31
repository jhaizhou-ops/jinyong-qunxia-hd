shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, ambient_light_disabled, fog_disabled;
// 自动生成：surface（shadow），源自场景线 three.js 着色器，勿手改
uniform mat4 viewMatrixU;
uniform vec3 cameraPosition;
uniform float camNear;
uniform float camFar;
uniform vec3 lightDir;
uniform float tick;
uniform float breeze;
uniform sampler2D inlay : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D rugPaint : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D muralPaint : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D bandsPaint : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D slatePaint : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D meadowMap : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D atlas0 : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D atlas1 : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D atlas2 : filter_linear_mipmap_anisotropic, repeat_disable;

vec2 _fy(vec2 uv){return vec2(uv.x,1.-uv.y);}
vec4 _unpack(vec4 t){return vec4(t.r+t.g*(1./256.));}

varying float _pz;


varying vec3 vP;
varying vec3 vN;
varying vec3 vColor;
varying vec3 vInfo;
varying vec2 vTex;
void vertex(){bool _cull=false;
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
  vec2 toward=normalize(lightDir.xz);
  p.xz+=CUSTOM2.xyz.x*vec2(toward.y,-toward.x);
  p.y+=CUSTOM2.xyz.y;
  p.xz+=CUSTOM2.xyz.z*toward;
  lightingNormal=normalize(vec3(toward.x,.27,toward.y));
 }

 if(CUSTOM1.xyz.x>129.5&&CUSTOM1.xyz.x<139.5){
  // The camera sees the petal CUSTOM1.xyz, the sun sees the light-facing profile.
  // Translation is applied only to the upper part, never the base.
   vec3 ray=normalize(lightDir);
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
   vec3 toward=normalize(lightDir);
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
vec4 _frag(bool _ff,vec4 _fc){
 if(vInfo.x>=150.&&vInfo.x<182.)finishArt(floor(vInfo.x+.5),vTex);
 if(vInfo.x>129.5&&vInfo.x<139.5)hedge(floor(vInfo.x+.5));
 if(abs(vInfo.x-58.)<.5)blossom();
 if(abs(vInfo.x-97.)<.5)vine();
 if(vInfo.x>86.5&&vInfo.x<89.5)blossoms(floor(vInfo.x+.5));
 if(vInfo.x>45.5&&vInfo.x<48.5)cutLeaf(floor(vInfo.x+.5));
 if(abs(vInfo.x-31.)<.5&&oldBoard(vTex).a<.45)discard;
 if(abs(vInfo.x-19.)<.5||abs(vInfo.x-27.)<.5)sampleSpray();
 return vec4(1.);
}

void fragment(){vec4 _o=_frag(FRONT_FACING,vec4(FRAGCOORD.x,VIEWPORT_SIZE.y-FRAGCOORD.y,FRAGCOORD.zw));{float _d=clamp((_pz-camNear)/(camFar-camNear),0.,1.);ALBEDO=vec3(floor(_d*256.)/256.,fract(_d*256.),1.);}}
