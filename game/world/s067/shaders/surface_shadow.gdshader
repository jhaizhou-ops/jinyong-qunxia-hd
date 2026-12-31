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
uniform sampler2D atlas1 : filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec2 harvest;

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
 if(k>0.){
  float w=dot(p.xz,vec2(.78,.37))-tick*1.59;
  float breeze_l=.56+.27*sin(w*.38+tick*.23);
  p.x+=k*breeze_l*(sin(w)+.49*sin(1.9*p.y-tick*2.7+p.z));
  p.z+=k*breeze_l*(.44*cos(w*1.34)+.31*sin(p.x*3.-tick*1.26));
  p.y+=k*.18*sin(4.2*p.x+2.*p.z-tick*2.6);
 }
  vec3 lightingNormal=CUSTOM2.xyz;
 if(CUSTOM1.xyz.x>86.5&&CUSTOM1.xyz.x<89.5){
   vec3 toward=normalize(lightDir);
  vec3 crossAxis=normalize(vec3(toward.z,0.,-toward.x));
  vec3 vertical=cross(toward,crossAxis);
  vec3 offset=crossAxis*CUSTOM2.xyz.x+vertical*CUSTOM2.xyz.y+toward*CUSTOM2.xyz.z;
  p+=offset;
  lightingNormal=normalize(normalize(offset)*.72+vec3(.0,.733,.0)+.12*toward);
 }
 vN=normalize(mat3(MODEL_MATRIX)*lightingNormal);vColor=CUSTOM0.xyz;vInfo=CUSTOM1.xyz;

 vTex=UV;vP=p;POSITION=PROJECTION_MATRIX*VIEW_MATRIX*vec4(p,1.);
 vec4 _vv=INV_PROJECTION_MATRIX*POSITION;_pz=-_vv.z/_vv.w; if(_cull)POSITION=vec4(2.,2.,2.,1.);
}

float sat(float x){return clamp(x,0.,1.);}
float lum(vec3 v){return dot(v,vec3(.28,.59,.13));}
vec2 fold(vec2 u){return 1.-abs(mod(u,2.)-1.);}
vec4 art(float k,vec2 t){return texture(atlas1,(vec2(mod(k,4.),floor(k/4.))+.005+.99*clamp(t,0.,1.))*.25);}
float windowAt(vec2 p,vec2 ctr,vec2 radii){
 return 1.-smoothstep(.9,1.1,length((p-ctr)/radii));
}
vec3 bough(float k){
 float row=step(.25,vTex.y);
 vec2 uv=vec2(vTex.x,vTex.y*4.-row);
 vec2 st=vec2(.005+.99*uv.x,(row+.021+.958*uv.y)*.25);
 vec3 c=texture(atlas1,(vec2(2.)+st)*.25).rgb;
 float picked=k==90.?harvest.x:harvest.y;
 if(picked>.5){
  // Only the painted fruit windows change. Neither a new branch silhouette
  // nor a displaced leaf edge is allowed outside the harvested patches.
  float f=max(windowAt(uv,vec2(.303,.381),vec2(.031,.093)),max(windowAt(uv,vec2(.344,.636),vec2(.037,.109)),windowAt(uv,vec2(.465,.413),vec2(.038,.107))));
  if(row>.5)f=max(windowAt(uv,vec2(.269,.59),vec2(.036,.103)), max(windowAt(uv,vec2(.51,.383),vec2(.038,.102)),windowAt(uv,vec2(.678,.667),vec2(.032,.092))));
  vec3 after=texture(atlas1,(vec2(2.,2.5)+st)*.25).rgb;
  c=mix(c,after,f);
 }
 if(max(c.r,c.g)<.085)discard;
 return c;
}
vec3 leaf(float k){
 if(k==90.||k==91.)return bough(k);
 float slot=k==89.||k==46.?11.:k==88.?12.:k==47.?13.:14.;
 vec3 c=art(slot,vTex).rgb;
 if(max(c.r,c.g)<(k==89.||k==46.?.097:.172))discard;
 return c;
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
 float k=floor(vInfo.x+.5);if(_npcHole(vP,k,_fc.xy))discard;
 if(k>=46.)leaf(k);
 if(k==31.&&art(15.,vTex).a<.48)discard;
 return vec4(1.);
}

void fragment(){vec4 _o=_frag(FRONT_FACING,vec4(FRAGCOORD.x,VIEWPORT_SIZE.y-FRAGCOORD.y,FRAGCOORD.zw));{float _d=clamp((_pz-camNear)/(camFar-camNear),0.,1.);ALBEDO=vec3(floor(_d*256.)/256.,fract(_d*256.),1.);}}
