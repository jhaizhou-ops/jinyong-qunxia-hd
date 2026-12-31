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
uniform float pitch;
uniform vec2 towardsEye;
uniform float tick;
uniform float breeze;
uniform sampler2D atlas0 : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D atlas1 : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D atlas2 : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform sampler2D contacts : filter_linear_mipmap, repeat_disable;
uniform vec3 sole0;
uniform vec3 sole1;
uniform vec3 sole2;
uniform vec3 sole3;
uniform vec4 section;
uniform float grouped;
uniform int mode;
uniform mat4 shadowMatrix;
uniform sampler2D sunMap : filter_nearest, repeat_disable;
uniform vec3 lightDir;
uniform float shadowRes;
uniform vec3 morningsky;
uniform vec3 morningbounce;
uniform vec3 morningkey;
uniform vec3 morningmist;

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
 if(k>0.&&CUSTOM1.xyz.x<129.5){
  float w=dot(p.xz,vec2(.78,.37))-tick*1.59;
  float breeze_l=.56+.27*sin(w*.38+tick*.23);
  p.x+=k*breeze_l*(sin(w)+.49*sin(1.9*p.y-tick*2.7+p.z));
  p.z+=k*breeze_l*(.44*cos(w*1.34)+.31*sin(p.x*3.-tick*1.26));
  p.y+=k*.18*sin(4.2*p.x+2.*p.z-tick*2.6);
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

 if(CUSTOM1.xyz.x>129.5&&CUSTOM1.xyz.x<137.5){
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
 if(CUSTOM1.xyz.x>86.5&&CUSTOM1.xyz.x<92.5){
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

vec2 mirrorUV(vec2 q){return 1.-abs(mod(q,2.)-1.);}
vec2 cell(float k,vec2 t){
 return (vec2(mod(k,4.),floor(k*.25))+.008+.984*clamp(t,0.,1.))*.25;
}
vec3 material(float k,vec2 t){return texture(atlas0,cell(k,mirrorUV(t))).rgb;}
vec3 leaf(float k){
 float t=k==138.?13.:k>129.5?6.+(k-130.):k==90.?3.:k==91.?5.:k==89.?0.:k==88.?2.:k==48.?4.:k==47.?1.:0.;
 vec3 c=texture(atlas1,cell(t,vTex)).rgb;
 float a=max(c.r,max(c.g,c.b));
 if(a<(k>129.5?.093:.123))discard;
 return c*mix(1.289,1.,smoothstep(.095,.33,a));
}
bool isLeaf(float k){return k>=130.&&k<=138.||k>=87.&&k<=91.||k>=46.&&k<=48.;}
vec3 figure(){vec4 a=texture(atlas2,vTex);if(a.a<.452)discard;return a.rgb;}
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
float luma(vec3 c){return dot(c,vec3(.268,.623,.109));}
float sole(vec2 p,vec3 a,vec3 b){
 vec2 d=b.xy-a.xy;
 float u=sat(dot(p-a.xy,d)/max(.00001,dot(d,d)));
 vec2 q=p-mix(a.xy,b.xy,u);
 float h=max(0.,mix(a.z,b.z,u)),w=.118+.51*h;
 return exp(-dot(q,q)/(w*w)-10.*h);
}
float spot(vec2 v){return exp(-dot(v,v)*7.4);}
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
 float k=floor(vInfo.x+.5);if(_npcHole(vP,k,_fc.xy))discard;
 vec3 p=vP,n=normalize(vN),color=vColor;
 bool plant=isLeaf(k);
 bool wood=k==17.||k==18.;
 bool crown=plant&&k<100.;
 if(cutaway&&p.y>player.y+.032&&dot(p.xz-player.xz,towardsEye)>-.003)discard;
 if((wood||crown)&&section.w>.5&&section.z<26.){
  vec2 s=p.xz-section.xy;
  if(dot(s,towardsEye)>1.731&&abs(dot(s,vec2(towardsEye.y,-towardsEye.x)))<section.z*.48)discard;
 }
 vec3 V=normalize(cameraPosition-p);
 vec4 wide=texture(grain,p.xz*.028+p.y*.009);
 // Blue holds directional wood grain in the shared noise texture. Never feed it to terrain masks.
 vec2 land=mat2(vec2(.724,.69),vec2(-.69,.724))*p.xz;
 wide.b=texture(grain,land*.023+.123).r;
 float ao=vInfo.z,bump=0.,contact=0.,rough=.86;
 if(k==31.)color=figure();
 else if(plant){
  color=leaf(k)*vColor;
  color*=.874+.232*wide.g+.103*texture(grain,p.xz*.224+p.y*.073).r;
  if(crown)color*=vec3(1.063,1.,.937);
  if(k==138.)bump=.011*luma(color);
  rough=.681;
 }else if(k==4.){
  vec4 fleck=texture(grain,p.xz*.17);
  fleck.b=texture(grain,land*.117+.563).r;
  vec2 q=p.xz+.641*(wide.ar-.5)+.181*(fleck.rb-.5);
  vec3 map=texture(contacts,q/64.).rgb;
  float clearing=smoothstep(.155,.819,map.g+.275*(fleck.r-.5)+.26*(wide.a-.5));
  float mulch=smoothstep(.149,.783,2.9*map.b+.43*(wide.g-.45)+.18*(fleck.b-.49));
  float green=smoothstep(.17,.784,wide.r*.67+fleck.a*.33);
  vec3 lawn=mix(material(0.,mat2(vec2(.928,.371),vec2(-.371,.928))*q*.129),material(1.,q.yx*.181+wide.ra*.09),green);
  lawn=mix(lawn,vec3(luma(lawn)),.192)*vec3(.633,.734,.721);
  vec3 trail=mix(material(2.,mat2(vec2(.856,-.517),vec2(.517,.856))*q*.117),material(4.,vec2(q.x*.167,q.y*.149)+.072*fleck.ba),green*.514)*vec3(.805,.806,.852);
  vec3 loam=mix(material(3.,q*.171),material(5.,q*.251),.742*fleck.r)*.819;
  vec4 streak=texture(grain,(q+vec2(2.24,4.71))*vec2(.081,.164));streak.b=texture(grain,land*.063+.278).r;
  float wear=smoothstep(.361,.729,.49*wide.a+.342*fleck.r+.223*streak.b);
  float margins=1.-abs(2.*clearing-1.);
  trail=mix(trail,loam*1.18,.111*wear+.163*margins);
  vec3 meadow=mix(lawn,loam,.82*mulch);
  float warmth=smoothstep(.22,.881,.548*streak.a+.452*wide.b);
  color=mix(meadow,trail,clearing)*(.736+.225*wide.b+.146*fleck.g+.116*streak.a);
  color*=mix(vec3(.817,.933,1.016),vec3(1.074,1.011,.899),warmth);
  bump=luma(color)*.061;
  ao*=texture(contacts,p.xz/64.).r;
  if(grouped<.5)ao*=1.-.702*max(spot(p.xz-vec2(40.,30.)),max(spot(p.xz-vec2(41.,29.)),spot(p.xz-vec2(41.,31.))));
  vec2 delta=p.xz-player.xz;
  if(dot(delta,delta)<2.5){
   contact=max(sole(p.xz,sole0,sole1),sole(p.xz,sole2,sole3));
   ao*=1.-.54*exp(-dot(delta,delta)*5.3);
  }
 }else if(wood){
  vec3 bark=material(k==17.?11.:10.,vTex*vec2(.721,.329));
  color=mix(bark,material(12.,vTex*vec2(.641,.451)),.13)*vec3(.731,.694,.637);
  float base=1.-smoothstep(-.3,1.1,p.y+.18*(wide.b-.5));
  color=mix(color,material(9.,(p.xz-p.y)*.643)*.61,.631*base);bump=.096*luma(color);
  ao*=.696+.304*smoothstep(-.223,.916,p.y);
 }else{
  vec2 t=abs(n.y)>.64?p.xz:vec2(abs(n.z)>.641?p.x:p.z,-p.y);
  color=material(k==141.?8.:k==142.?7.:6.,t*.681);
  if(k==141.)color=mix(color*vec3(.772,.774,.76),material(6.,t*.72),.368);
  color=mix(color,material(9.,t*.481),.381*(1.-smoothstep(-.18,.248,p.y)))*.774;
  bump=luma(color)*.116;rough=.792;
 }
 if(bump>0.){
  vec3 dx=dFdx(vP),dy=(-dFdy(vP)),a=cross(dy,n),b=cross(n,dx);
  float d=dot(dx,a);vec3 g=(a*dFdx(bump)+b*(-dFdy(bump)))*sign(d)/max(.00001,abs(d));
  n=normalize(n-clamp(g,vec3(-.222),vec3(.222)));
 }
 float shade=pcf(p,n),hemi=sat(.5+.5*n.y),NL=dot(n,lightDir);
 float glaze=pow(1.-sat(dot(n,V)),3.);
 float canopyShade=.68+.365*smoothstep(.121,.841,wide.r);
 vec3 amb=mix(morningbounce,morningsky,hemi)*canopyShade;
 vec2 world=p.xz-p.y*lightDir.xz/lightDir.y;
 vec4 cloud=texture(grain,world*.026+tick*vec2(.00016,.000082));
 float flecks=smoothstep(.297,.744,cloud.r*.41+cloud.a*.349+.247*texture(grain,world*.129).g);
 vec3 sun=morningkey*(.548+.512*flecks+.127*wide.a);
 float dir=sat(NL);
 if(plant){
  amb+=vec3(.123,.169,.077);
  dir=.313+.68*sat(.257+.77*NL);
  sun+=vec3(.549,.377,.116)*max(-NL,0.);
 }
 vec3 c=toLight(color);
 vec3 light=c*(amb+sun*shade*dir)*(.161+.839*ao);
 if(k==31.)light=c*(.752+.217*shade+.109*hemi)*(.851+.161*smoothstep(-.19,.19,p.y));
 if(plant)light+=c*(.084+.22*shade+.123*glaze)*ao;
 if(k==4.)light*=1.-.951*contact;
 if(crown)light+=c*vec3(.178,.126,.046)*smoothstep(.14,.92,n.y)*shade;
 float spec=pow(sat(dot(n,normalize(lightDir+V))),24.);
 light+=sun*shade*(1.-rough)*(.149*spec+.031*glaze);
 vec3 outColor=toPrint(light);
 float dist=length((p.xz-vec2(25.,30.))*vec2(.864,1.));
 float mist=smoothstep(20.,34.,dist+5.42*(wide.b-.5)+.216*p.y);
 if(k!=31.)outColor=mix(outColor,morningmist,mist*.631);
 if(mode==1)outColor=n*.5+.5;
 if(mode==2)outColor=vec3(.072+.921*shade);
 return vec4(outColor,1.);
}

void fragment(){vec4 _o=_frag(FRONT_FACING,vec4(FRAGCOORD.x,VIEWPORT_SIZE.y-FRAGCOORD.y,FRAGCOORD.zw));{float _d=clamp((_pz-camNear)/(camFar-camNear),0.,1.);ALBEDO=vec3(floor(_d*256.)/256.,fract(_d*256.),_o.a);}}
