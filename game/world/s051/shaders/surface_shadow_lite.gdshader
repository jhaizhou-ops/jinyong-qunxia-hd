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
  vec2 toward=normalize(lightDir.xz);
  p.xz+=CUSTOM2.xyz.x*vec2(toward.y,-toward.x);
  p.y+=CUSTOM2.xyz.y;
  p.xz+=CUSTOM2.xyz.z*toward;
  lightingNormal=normalize(vec3(toward.x,.27,toward.y));
 }

 if(CUSTOM1.xyz.x>129.5&&CUSTOM1.xyz.x<137.5){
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
 if(CUSTOM1.xyz.x>86.5&&CUSTOM1.xyz.x<92.5){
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
 if(k==31.)figure();else if(isLeaf(k))leaf(k);
 return vec4(1.);
}

void fragment(){vec4 _o=_frag(FRONT_FACING,vec4(FRAGCOORD.x,VIEWPORT_SIZE.y-FRAGCOORD.y,FRAGCOORD.zw));{float _d=clamp((_pz-camNear)/(camFar-camNear),0.,1.);ALBEDO=vec3(floor(_d*256.)/256.,fract(_d*256.),1.);}}
