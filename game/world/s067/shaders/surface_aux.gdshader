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
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform sampler2D contacts : filter_linear, repeat_disable;
uniform sampler2D atlas1 : filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 sole0;
uniform vec3 sole1;
uniform vec3 sole2;
uniform vec3 sole3;
uniform float valley;
uniform vec2 harvest;
uniform int mode;
uniform bool reflectPass;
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
   vec3 toward=normalize(vec3(towardsEye.x,pitch,towardsEye.y));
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

float feet(vec2 p,vec3 a,vec3 b){
 vec2 d=b.xy-a.xy;
 float q=sat(dot(p-a.xy,d)/max(.00001,dot(d,d)));
 vec2 h=p-mix(a.xy,b.xy,q);
 float z=max(.0,mix(a.z,b.z,q)),w=.127+.53*z;
 return exp(-dot(h,h)/(w*w)-10.2*z);
}
vec3 mineral(float k,vec3 p,vec3 n){
 vec3 a=pow(abs(n),vec3(3.));a/=max(.001,a.x+a.y+a.z);
 return a.x*art(k,fold(p.zy)).rgb+a.y*art(k,fold(p.xz)).rgb+a.z*art(k,fold(p.xy)).rgb;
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
 if(reflectPass&&p.y<-.195)discard;
 float k=floor(vInfo.x+.5),ao=vInfo.z;if(_npcHole(vP,k,_fc.xy))discard;
 vec3 col=vColor,n=normalize(vN);
 if(cutaway&&p.y>player.y+.033&&dot(p.xz-player.xz,towardsEye)>-.003)discard;
 vec3 V=normalize(cameraPosition-p);
 vec4 field=texture(contacts,p.xz/64.);
 vec2 m=texture(grain,p.xz*.046+p.y*.021).ra;
 float bump=0.;
 if(k==1.){
  vec3 c=art(2.,fold(p.xz*.098+.097*m)).rgb;
  col=c*vec3(1.11,1.21,1.23)*(.75+.421*m.y);
  bump=.073*lum(c);
 }else if(k==2.||k==3.){
  vec3 q=p*vec3(.159,.205,.159)+.087*m.xyx;
  vec3 c=mineral(0.,q,n),f=mineral(1.,q*.752,n);
  col=mix(c,f,k==3.?.59:.22)*vec3(1.233,1.34,1.424);
  col*=.877+.241*m.x;
  bump=.109*lum(col);
 }else if(k==4.){
  col=art(3.,fold(vTex*.54+p.xz*.258)).rgb*vec3(.91,1.19,1.204);
  bump=.032*lum(col);
 }else if(k==5.){
  vec2 t=p.xz+.372*m;
  vec3 meadow=art(6.,fold(t*.14)).rgb;
  meadow=mix(meadow,vec3(lum(meadow))*.88,.211)*vec3(.932,.814,1.139);
  vec3 sand=art(7.,fold(t*.113+.089*m)).rgb;
  float trail=smoothstep(.183,.811,field.b+.343*(m.y-.5)+.218*(m.x-.5));
  col=mix(meadow,sand*.974,trail)*(.741+.414*m.x+.101*m.y);
  vec3 rock=art(8.,fold(t*.51)).rgb;
  float edge=1.-smoothstep(-.207,.082,p.y+.154*(m.x-.6));
  col=mix(col,rock*vec3(.746,.812,.891),edge);
  bump=.049*lum(col);
 }else if(k==6.||k==7.){
  vec3 q=p*vec3(.094,.107,.094);q.y+=p.x*.023-p.z*.029;
  vec3 c=mineral(4.,q+m.y*.072,n);
  float ledge=smoothstep(.164,.839,n.y+.221*(m.x-.531));
  float snow=smoothstep(6.68,14.36,p.y+2.112*m.x)*(.121+.92*ledge);
  vec3 frost=mineral(5.,q*1.16,n);
  vec3 moss=art(6.,fold(p.xz*.26)).rgb*.667;
  col=mix(c*vec3(.691,.739,.89),moss,ledge*(1.-smoothstep(1.2,6.,p.y))*.697);
  col=mix(col,frost,snow);
  col*=(.723+.431*m.x);bump=.12*lum(c);
 }else if(k==18.){
  col=art(9.,fold(vec2(vTex.x,vTex.y*.236))).rgb*vec3(.824,.764,.736);bump=.091*lum(col);
 }else if(k==31.){
  vec4 c=art(15.,vTex);if(c.a<.48)discard;col=c.rgb;
 }else if(k>=46.){
  col*=leaf(k)*(k==89.||k==46.?1.179:1.045);
  col*=.87+.279*m.y;
 }
 vec3 D=dFdx(vP),_E=(-dFdy(vP)),T=cross(_E,n),B=cross(n,D);
 float det=dot(D,T);vec3 slope=(T*dFdx(bump)+B*(-dFdy(bump)))*sign(det)/max(abs(det),.00001);
 if(bump>0.)n=normalize(n-clamp(slope,vec3(-.226),vec3(.226)));
 float sh=pcf(p,n),nd=max(0.,dot(n,lightDir)),hemi=sat(n.y*.5+.5);
 vec2 shadowFoot=p.xz-lightDir.xz*p.y/lightDir.y;
 float sky=texture(contacts,shadowFoot/64.).g;
 float oc=valley>.5?1.-field.a:.28+.72*field.r;
 oc=mix(oc,1.,smoothstep(.03,1.42,p.y));
 float contact=0.;
 if(k==1.||k==5.){
  vec2 f=p.xz-player.xz;
  if(dot(f,f)<2.45){
   contact=max(feet(p.xz,sole0,sole1),feet(p.xz,sole2,sole3));oc*=1.-.398*exp(-dot(f,f)*4.82);
  }
 }
 vec3 fill=mix(morningbounce,morningsky,hemi);
 float direct=sh*(.104+.896*nd);
 if(k>=46.)direct=sh*.67;
 if(k==5.)direct*=.674;
 vec3 ambient=valley>.5?fill:mix(vec3(.163,.218,.284),vec3(.313,.422,.577),hemi);
 vec3 sun=valley>.5?morningkey:mix(vec3(1.264,2.609,3.176),vec3(4.246,2.979,1.429),smoothstep(35.,44.,p.x)+.58*smoothstep(35.,43.,p.z));
 if(valley<.5)direct*=.044+sky*1.497;
 vec3 base=toLight(col);
 vec3 rad=base*(ambient+direct*sun)*mix(.139,1.,sat(oc*ao));
 float spec=pow(sat(dot(n,normalize(V+lightDir))),24.);
 if(valley<.5){
  rad+=sky*spec*sh*vec3(.11,.193,.237);
  vec2 pool=vec2(length(p.xz-vec2(28.2,41.6)),length(p.xz-vec2(28.,26.)));
  float gold=max(exp(-.186*pool.x*pool.x),exp(-.295*pool.y*pool.y));
  rad+=gold*(vec3(.058,.029,.007)+base*vec3(1.4,.766,.232));
  rad+=vec3(.048,.124,.165)*pow(1.-abs(dot(n,V)),3.)*(.151+.6*sky);
  float glow=exp(-.087*dot(p.xz-vec2(48.,20.),p.xz-vec2(48.,20.)));
  rad+=glow*vec3(1.,.763,.472)*(.148+base);
 }
 if(k==4.)rad+=base*vec3(.242,.611,.732)+vec3(.048,.111,.131)+spec*.359;
 if(k==12.||k==31.)rad=base*(.588+.464*ambient+.333*sun*direct);
 if(k>=46.&&k<90.)rad+=base*vec3(.321,.334,.144);
 if(k==90.||k==91.){
  float fruit=smoothstep(.02,.24,col.r-col.g);
  rad=base*(vec3(.473,.608,.46)+sun*sh*.253)*mix(.965,1.217,fruit);
 }
 vec3 outCol=toPrint(rad*(1.-.89*contact));
 if(k==1.)outCol=mix(vec3(.014,.019,.029),outCol,smoothstep(.001,.451,field.r));
 if(k==6.)outCol=mix(outCol,vec3(.583,.702,.851),smoothstep(3.,16.,p.y)*.719);
 if(valley<.5&&k!=12.){
  float margin=max(p.x-47.,p.z-45.);
  float hide=smoothstep(1.,6.,margin)*smoothstep(3.,9.,length(p.xz-player.xz));
  outCol=mix(outCol,vec3(.012,.016,.023),hide);
 }
 if(mode==1)outCol=.5+.5*n;
 if(mode==2)outCol=vec3(.079+.921*sh);
 return vec4(outCol,k==12.?.4:1.);
}

void fragment(){vec4 _o=_frag(FRONT_FACING,vec4(FRAGCOORD.x,VIEWPORT_SIZE.y-FRAGCOORD.y,FRAGCOORD.zw));{float _d=clamp((_pz-camNear)/(camFar-camNear),0.,1.);ALBEDO=vec3(floor(_d*256.)/256.,fract(_d*256.),_o.a);}}
