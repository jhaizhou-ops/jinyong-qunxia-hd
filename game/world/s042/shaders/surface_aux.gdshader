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
uniform sampler2D lightField : filter_linear, repeat_disable;
uniform vec3 centre;
uniform float span;
uniform float pitch;
uniform float tick;
uniform float breeze;
uniform vec2 towardsEye;
uniform sampler2D cliff : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D soil : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D drip : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D fern : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D statue : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D rush : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D quilt : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D moss : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform sampler2D contacts : filter_linear_mipmap, repeat_disable;
uniform sampler2D bedrock : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D details : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D geology : filter_linear, repeat_disable;
uniform vec3 sole0;
uniform vec3 sole1;
uniform vec3 sole2;
uniform vec3 sole3;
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


varying vec3 rockP;
varying vec3 vP;
varying vec3 vN;
varying vec3 vColor;
varying vec3 vInfo;
varying vec2 vTex;
void vertex(){bool _cull=false;
 _cull=(cutaway && texture(fade,_fy(vec2(.5))).r==0.);
 vec3 p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
 rockP=p;
 if(CUSTOM1.xyz.y>0.)p.xz+=vec2(.72,.55)*CUSTOM1.xyz.y*breeze*sin(tick*1.3+p.x+.58*p.z);
 if(CUSTOM1.xyz.x==45.)p.x+=.021*sin(tick*6.42+.76*p.z+p.x)*smoothstep(.32,.62,p.y);
 // Near-wall cutaway is purely visual. Preserve the occluding wall in the light pass.
 if((CUSTOM1.xyz.x>=21.&&CUSTOM1.xyz.x<=23.)||CUSTOM1.xyz.x==49.){
   vec2 pivot=CUSTOM1.xyz.x==49.?p.xz:CUSTOM0.xyz.rg;
   float d=dot(towardsEye,UV);
   float cut=smoothstep(-.48,.375,d);
   float back=0.;
   // Do not let a narrow partition swallow the room behind it.
   for(int j=0;j<5;j++){
    float behind=.91+.72*float(j);
    float openRoom=texture(lightField,(pivot-towardsEye*behind)/64.).a;
    back=max(back,openRoom*(1.-smoothstep(.24,2.58,behind*pitch)));
   }
   float reveal=1.-smoothstep(6.9,14.,span);
   float rear=1.-smoothstep(-.45,.1,dot(pivot-centre.xz,towardsEye));
   cut*=1.-.894*back*(1.-reveal*rear);
   cut=mix(cut,1.,reveal*rear*smoothstep(-.03,.52,d));
   vec2 fromCentre=pivot-centre.xz;
   float nearSide=smoothstep(-.15,.5,dot(fromCentre,towardsEye));
   float nearby=1.-smoothstep(.75,2.58,abs(dot(fromCentre,vec2(towardsEye.y,-towardsEye.x))));
   float detail=1.-smoothstep(7.,15.,span);
   float occluder=1.-smoothstep(.59,1.83,abs(dot(fromCentre,vec2(towardsEye.y,-towardsEye.x))));
   cut*=1.-nearSide*nearby*detail*max(occluder,1.-smoothstep(-.12,.27,d));


   float tall=max(0.,p.y+.18144);
   float toe=min(.24,tall);
   p.y+=toe+tall*(-1.)+(.061+.939*cut)*(tall-toe)-.115*toe*(1.-cut);
 }
 vN=normalize(mat3(MODEL_MATRIX)*CUSTOM2.xyz);vColor=CUSTOM0.xyz;vInfo=CUSTOM1.xyz;
 vTex=UV;vP=p;POSITION=PROJECTION_MATRIX*VIEW_MATRIX*vec4(p,1.);
 vec4 _vv=INV_PROJECTION_MATRIX*POSITION;_pz=-_vv.z/_vv.w; if(_cull)POSITION=vec4(2.,2.,2.,1.);
}

vec3 tendrils(){
 vec3 a=texture(details,vec2(.003+.994*vColor.r,.503+.494*vColor.g)).rgb;
 if(max(a.r,a.g)<.175)discard;
 return a;
}
vec3 border(float row,vec2 t){
 return texture(details,vec2(.002+.996*fract(t.x),.004+.125*row+.117*(1.-t.y))).rgb;
}
vec3 leaf(){
 vec3 a=texture(fern,vTex).rgb;
 if(max(a.g,a.r)<.158)discard;
 return a;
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
vec2 tile(vec2 t){return .004+.992*(1.-abs(mod(t,2.)-1.));}
vec3 sampleLayer(vec2 cell,vec2 uv){
 return texture(soil,.5*(cell+.003+.994*tile(uv))).rgb;
}
float bootAO(vec2 p,vec3 a,vec3 b){
 vec2 dir=b.xy-a.xy;
 float t=sat(dot(p-a.xy,dir)/max(.00001,dot(dir,dir)));
 vec2 d=p-mix(a.xy,b.xy,t);
 float z=max(0.,mix(a.z,b.z,t));
 float width=.118+.51*z;
 return exp(-dot(d,d)/(width*width)-z*10.);
}
// The painting carries all features. Side and reverse use their own
// fixed UV charts. A feathered transition to the profile at grazing angles
// avoids wrapping a frontal portrait around the ear. Geometry stays fixed.
vec3 jadeTone(vec2 coord){
 vec3 art=texture(statue,coord).rgb;
 // Bleed local neighbouring jade into the thin cutout gaps in the
 // master. Keep the original image and unaffected lit surfaces intact.
 if(art.r<.42){
   vec2 d=vec2(12./2048.,0.);
   vec3 aa=textureLod(statue,coord+d.xy,2.).rgb;
   vec3 bb=textureLod(statue,coord-d.xy,2.).rgb;
   vec3 cc=textureLod(statue,coord+d.yx,2.).rgb;
   vec3 dd=textureLod(statue,coord-d.yx,2.).rgb;
   vec4 w=smoothstep(vec4(.37),vec4(.698),vec4(aa.r,bb.r,cc.r,dd.r));
   art=(vec3(.681,.656,.563)*.65+aa*w.x+bb*w.y+cc*w.z+dd*w.w)/(.65+dot(w,vec4(1.)));
 }
 float lum=value(art);
 vec3 jade=mix(art,vec3(lum)*vec3(.973,1.015,1.027),.794);
 float weight=smoothstep(.34,.779,lum);
 return mix(vec3(.682,.691,.655),jade,weight);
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
 vec3 n=normalize(vN),col=vColor;
 float k=floor(vInfo.x+.5),ao=vInfo.z;if(_npcHole(vP,k,_fc.xy))discard;
 if(cutaway&&p.y>player.y+.038&&dot(p.xz-player.xz,towardsEye)>-.02)discard;
 vec2 at=k==12.?player.xz:p.xz;
 vec4 area=texture(lightField,at/64.);
 vec4 broad=texture(grain,p.xz*.028+p.y*.005);
 vec4 stone=texture(grain,p.xz*.167+p.y*.079);
 vec3 V=normalize(cameraPosition-p);
 float relief=0.,spec=.04,contact=0.;
 bool wall=k>=21.&&k<=23.;
 bool jade=k==71.||k==72.||k==73.;
 // The rest position stays constant as the foreground is cut away.
 bool natural=wall||k==4.||k==24.;
 vec3 P=rockP;
 vec3 rawN=cross(dFdx(rockP),(-dFdy(rockP)));
 rawN=rawN*inversesqrt(max(1.e-16,dot(rawN,rawN)));
 rawN*=dot(rawN,n)<0.?-1.:1.;
 vec3 drawn=cross(dFdx(vP),(-dFdy(vP)));
 drawn=drawn*inversesqrt(max(1.e-16,dot(drawn,drawn)));
 drawn*=dot(drawn,n)<0.?-1.:1.;
 if(wall)n=normalize(n*.609+rawN*.253+drawn*.138);
 vec4 field=texture(geology,P.xz/64.);
 float edge=1.88*field.r;
 float dip=(field.g-.5)/.798;
 float grade=field.b;
 float basal=1.-smoothstep(.033,1.193,edge);
 float bankNoise=dot(stone.ra,vec2(.38,.62));
 float moisture=smoothstep(.43,.77,.55*broad.a+.31*stone.r+.17*grade+.094*basal);
 float cavity=1.;
 float sheen=0.;
 vec2 uvStone=P.xz;
 // Broken, sloping common strata. At the contact lip the same pattern
 // travels from a near-vertical slab across a shallow shelf onto the floor.
 float level=P.y+.18144;
 vec2 fold=texture(grain,P.xz*.053+vec2(.247,.04)).ra-.5;
 vec2 broken=vec2(.719*P.x-.646*P.z,.647*P.x+.724*P.z)+fold*.327;
 float scarp=dip-.46*level+fold.y*.039;
 vec2 baseCoord=P.xz+vec2(.36,-.94)*level+.188*fold;
 vec3 pavement=sampleLayer(vec2(0.,1.),baseCoord*vec2(.189,.171)+.083*fold.yx);
 vec3 mineral=sampleLayer(vec2(1.,1.),vec2(.173*broken.x+.091*level,.154*broken.y-.179*level)+vec2(.1,.19)*scarp);
 float vein=smoothstep(.402,.742,value(mineral)) * smoothstep(.308,.678,broad.r);
 float joint=1.-smoothstep(.003,.027,abs(scarp+.048*(stone.r-.5)));
 if(k==4.){
  if(area.r<.54||p.x>63.54){
   vec3 crust=texture(bedrock,tile(p.xz*.137+.077*broad.ra)).rgb;
   float fog=area.r*area.r*4.*(1.-smoothstep(61.,63.53,p.x));
   vec3 voidTone=vec3(.009,.019,.032)+fog*(crust*vec3(.153,.21,.241)+vec3(.014,.026,.037));
   return vec4(voidTone,1.);
  }
  vec2 q=broken+.19*stone.ar;
  vec3 earth=sampleLayer(vec2(0.),q*.205);
  vec3 scree=sampleLayer(vec2(1.,0.),q*.272+.208);
  float rockTone=value(pavement);
  float outcrop=smoothstep(.321,.651,.28*broad.r+.46*grade+.29*stone.a+.34*(rockTone-.46)+.22*basal);
  float dust=smoothstep(.278,.593,stone.a*.56+broad.r*.39);
  float silt=(1.-outcrop)*(.623-.339*moisture);
  float rubble=smoothstep(.379,.773,bankNoise*.41+basal*.51+.3*broad.a-.027);
  rubble=max(rubble,.84*(1.-smoothstep(.15,.375,value(pavement))));
  vec3 slab=pavement*vec3(.819,.936,1.034);
  col=mix(slab,earth*vec3(.762,.981,1.178),silt);
  col=mix(col,scree*vec3(1.065,1.122,1.183),rubble*.86);
  col=mix(col,mineral*vec3(.91,1.023,1.061),.237*smoothstep(.41,.762,grade));
  col+=vec3(.198,.169,.084)*vein*outcrop;
  col*=.92+.184*dust-.21*moisture;
  cavity=1.-.307*joint*grade;
  cavity*=.72+.28*smoothstep(.14,.41,rockTone);
  sheen=moisture*outcrop;
  relief=.083*mix(rockTone,value(earth)*.62,silt)+.043*value(scree)*rubble-.012*joint*grade+.006*vein;
  ao*=mix(.359,1.,smoothstep(.016,.749,edge))*(.448+.552*field.a);
  ao*=texture(contacts,at/64.).r;
  vec2 g=p.xz-player.xz;
  if(dot(g,g)<2.5){
    contact=max(bootAO(p.xz,sole0,sole1),bootAO(p.xz,sole2,sole3));
    ao*=1.-.54*exp(-dot(g,g)*5.3);
  }
 }else if(wall||k==24.){
  vec3 axis=pow(abs(mix(n,rawN,.81)),vec3(2.63));axis/=max(.001,axis.x+axis.y+axis.z);
  float altar=(1.-smoothstep(21.4,25.3,P.x))*(1.-smoothstep(19.5,22.35,P.z));
  float vertical=-(level-.315*dip)*.284+.028*fold.x;

  vec2 u=vec2(P.z*.223+fold.x*.052+level*.021+.391,vertical+.861);
  vec2 v=vec2(P.x*.212+fold.y*.051-level*.031+.105,vertical+.895);
  vec3 layer=texture(bedrock,tile(u)).rgb*axis.x+texture(bedrock,tile(v)).rgb*axis.z+pavement*axis.y;
  // Secondary rock joint at a different angle, strongest in thin and oblique strata.
  vec3 fractured=texture(cliff,tile(vec2(.226*P.x+.204*P.z+.062*level,-.291*level+.041*P.z)+.044*fold)).rgb;
  layer=mix(layer,fractured,.21+.141*stone.a+.148*altar);
  layer=mix(layer,pavement,.05*altar);
  vec3 travertine=texture(drip,tile(vec2(.183*(P.x+P.z)+.079*fold.r,-level*.185))).rgb;
  float flow=k==23.?.648:smoothstep(.438,.703,broad.a*.663+stone.r*.289+grade*.143)*.69;
  flow=mix(flow,.19+.31*broad.a,altar);
  vec3 rock=mix(layer*vec3(.836,.962,1.05),travertine*vec3(.946,.902,.834),flow);
  // Mineral threads follow the dip but cross the fractures. A secondary
  // planar split keeps the same direction on the adjoining floor slab.
  float dark=smoothstep(.331,.724,.486*grade+.524*broad.r);
  rock=mix(rock,mineral*vec3(.88,.922,.897),dark*.286);
  float foot=1.-smoothstep(.054,.486,level+.095*fold.y);
  col=mix(rock,pavement*vec3(.823,.924,1.022),foot*.78);
  vec3 slip=sampleLayer(vec2(1.,0.),(broken+.19*stone.ar)*.272+.208);
  col=mix(col,slip*vec3(.963,1.092,1.124),foot*.48);
  float weather=smoothstep(.392,.656,.45*broad.r+.337*grade+.22*bankNoise);
  float slant=level-.617*dip-.21*broken.x;
  float fault=texture(grain,vec2(.051*broken.x,.261*slant)+.041*fold).a;
  float grainLine=1.-smoothstep(.022,.093,abs(fault-.551));
  float fissure=smoothstep(.43,.74,bankNoise+.18*dark)*grainLine;
  col*=.886+.244*fault-.244*fissure;
  float green=smoothstep(.012,.27,level)*weather*(1.-smoothstep(.062,1.16,level))*(.64+.27*moisture);
  vec3 growth=texture(moss,tile(P.xz*.423+level*.286)).rgb;
  if(k==24.)col=mix(col,vColor*.899,.54);
  else col=mix(col,growth*vec3(.881,.956,.81),green*.942)*(.917+.158*grade);
  col+=vec3(.188,.185,.148)*vein;
  col*=1.-.146*moisture;
  cavity=1.-.36*joint*grade;
  cavity*=.68+.32*smoothstep(.137,.41,value(layer));
  sheen=moisture*(1.-.812*green)*(1.-.63*altar);
  relief=(.078-.031*altar)*value(rock)+.007*vein-.015*grade*joint-.007*fissure;
  if(k==24.)relief*=.27;
 }else if(k==25.){
  vec3 a=pow(abs(n),vec3(3.3));a/=max(.001,a.x+a.y+a.z);
  vec3 q=p*vec3(.28,.29,.28)+.069*broad.rag;
  vec3 tex=texture(cliff,tile(q.zy)).rgb*a.x+texture(cliff,tile(q.xz)).rgb*a.y+texture(cliff,tile(q.xy+.3)).rgb*a.z;
  vec2 q25=vec2(.178*p.x+.163*p.z,-p.y*.212)+.035*broad.ra;
  col=mix(mix(tex*vec3(.859,.942,1.049),texture(drip,tile(q25)).rgb*vec3(.857,.842,.883),.14),vColor,.24)*1.14;
  relief=.111*value(col);spec=.073+.248*smoothstep(.581,.781,stone.r);
 }else if(k==49.){col=tendrils()*vec3(.784,.946,.667);spec=.18;}
 else if(k>=51.&&k<=54.){col=border(k-51.,vTex);spec=.148;relief=.031*value(col);}
 else if(k==46.){col=leaf()*vColor;spec=.32;}
 else if(k==41.)col=texture(rush,vTex).rgb;
 else if(k==42.){col=texture(quilt,vTex).rgb;relief=.067*value(col);spec=.125;}
 else if(k==26.)col*=.76+.34*stone.a;
 else if(k==43.)spec=.56;
 else if(k==71.||k==73.){
  float front=abs(dot(towardsEye,vec2(.55887,.82926)));
  float sideView=1.-smoothstep(.125,.62,front);
  float sideBlend=vColor.b;
  if(vColor.x>.49){
   float head=smoothstep(2.42,2.74,p.y);
   sideBlend=mix(sideBlend,1.,sideView*mix(.899,1.,head));
  }
  col=mix(jadeTone(vTex),jadeTone(vColor.rg),sideBlend);
 }
 else if(k==72.){col=vec3(.84,.83,.752);spec=.32;}
 // Both tiers share gradient lighting. LITE uses smaller albedo maps.
 if(relief>.0){
   vec3 dx=dFdx(vP),dy=(-dFdy(vP)),T=cross(dy,n),B=cross(n,dx);
   float det=dot(dx,T);
   vec3 d=(T*dFdx(relief)+B*(-dFdy(relief)))*sign(det)/max(.00001,abs(det));
   vec3 hill=d*inversesqrt(1.+dot(d,d)*3.45);
   n=normalize(n-(natural?hill:clamp(d,vec3(-.31),vec3(.31))));
 }
 float y=p.y+.18144;
 vec2 path=at-lightDir.xz*y/lightDir.y;
 float sun=texture(lightField,path/64.).g;
 float mottled=.76+.73*texture(grain,path*.087).r;
 float warm=area.b*(.937+.039*sin(tick*3.2+p.x)+.021*sin(tick*7.54+p.z));
 float falloff=1./(1.+.75*(y-.63)*(y-.63));
 float shade=pcf(p,n);
 float hemi=sat(n.y*.5+.5);
 float direct=max(dot(n,lightDir),0.);
 vec3 H=normalize(lightDir+V);
 float spark=spec*pow(sat(dot(H,n)),25.);
 float reach=exp(-dot(at-player.xz,at-player.xz)*.26);
 vec3 amb=mix(morningbounce,morningsky,hemi)*(.568+.61*broad.r);
 vec3 rain=mix(morningkey,vec3(.684,1.863,1.776),smoothstep(32.,45.,at.y));
 vec3 sky=rain*sun*mottled*(.362+.757*shade)*(.206+.857*direct);
 vec3 candle=vec3(4.66,1.496,.289)*warm*falloff*(.541+.475*hemi);
 if(natural){
  // Horizontal gradient of the baked lamp field points to the actual
  // bronze light source. Use it to reveal projecting slabs and sheltered faces.
  vec2 ds=vec2(.0026,0.);
  vec2 az=vec2(texture(lightField,at/64.+ds.xy).b-texture(lightField,at/64.-ds.xy).b,
               texture(lightField,at/64.+ds.yx).b-texture(lightField,at/64.-ds.yx).b);
  vec3 L=normalize(vec3(az.x+.00004,.062*(.69-y)+.013,az.y));
  float NL=dot(n,L);
  candle*=.61+1.116*max(0.,NL);
  float f=.041+.381*pow(1.-sat(dot(n,V)),3.);
  float micro=pow(sat(dot(n,normalize(L+V))),mix(15.,39.,sheen));
  spark=(.043+.462*sheen)*pow(sat(dot(n,H)),mix(13.,49.,sheen));
  amb+=sheen*f*vec3(.064,.26,.416);
  candle+=vec3(2.42,1.73,.77)*warm*micro*(.103+.659*sheen);
  ao*=cavity;
 }
 vec3 radiance=toLight(col)*(amb+sky+candle+vec3(.277,.178,.082)*reach)*(.127+.873*ao);
 radiance+=spark*shade*sun*vec3(.47,.78,.98)+vec3(.07,.165,.233)*pow(1.-sat(dot(n,V)),3.)*(.17+.52*sun)*ao;
 if(wall){
   float fade_l=k==21.?1.-smoothstep(.778,1.172,vColor.b):1.;
   float facing=smoothstep(-.69,.44,dot(vTex,towardsEye));
   float cutShade=mix(1.,.205+.798*facing,smoothstep(.054,.331,level));
  radiance*=fade_l*cutShade*(.686+.521*smoothstep(-.16,.612,p.y));
  radiance*=mix(1.,field.a,1.-smoothstep(.05,.29,level));
 }
 if(k==4.){
   radiance*=1.-.942*contact;
   radiance+=vec3(.045,.124,.155)*sun*shade*sheen*ao*(1.-contact);
 }
 if(k==12.)radiance=toLight(col)*(.684*amb+sky*.485+.387*candle+vec3(.55,.462,.39));
 if(k==46.)radiance+=toLight(col)*.181;
 // Local bounce under the ivory. Keep the painted tonal hierarchy,
 // but share cave daylight, shadow and the neighbouring bronze flame.
 float baseDistance=length(p.xz-vec2(18.05,20.044));
 if(jade){
   vec3 pigment=clamp((col-.77)*1.425+.686,.0,1.);
   float face=smoothstep(2.39,2.79,y);
   float lift=smoothstep(.22,1.63,y);
   float wraps=.5+.5*dot(n,lightDir);
   float unlit=1.-shade;
   vec3 key=vec3(.29,.341,.365)+vec3(.104,.134,.149)*wraps;
   key+=.17*amb+sky*mix(.112,.059,face);
   key*=mix(.724,1.,lift)*(1.-.14*unlit);
   vec3 towardLamp=normalize(vec3(17.63,.66,23.5)-vec3(at.x,y,at.y));
   float amber=(.27+.73*sat(dot(n,towardLamp)))*(.88-.43*face)*(.82+.18*falloff);
   vec3 spill=vec3(.231,.084,.014)*amber*(.92+warm);
   key+=spill;
   vec3 soft=vec3(.51,.566,.571)+.125*sat(dot(n,normalize(vec3(-.48,.81,.61))));
   key=mix(key,soft,.59*face);
   float rim=pow(1.-abs(dot(n,V)),3.);
   radiance=toLight(pigment)*key+.062*radiance+vec3(.009,.023,.025)*rim*wraps*lift;
 }
 if(k==40.||k==41.||k==42.)radiance+=.167*toLight(col);
 if(k==25.||k==26.||k==43.||k==52.||k==53.)radiance+=.238*toLight(col);
 if(k==51.||k==54.)radiance+=.416*toLight(col);
 if(k==48.)radiance=toLight(col)*(.81+.613*warm)+vec3(.032,.012,.004)+spark*.36;
 if(k==44.||k==45.)radiance=vec3(4.5,2.28,.538)*(k==44.?.42:1.);
 if(k==47.)radiance+=vec3(.214,.358,.417);
 if(k==24.)radiance*=.637;
 if(k==49.)radiance+=toLight(col)*.267;
 if(k==23.)radiance*=.87;
 if(k==25.||k==26.)radiance*=.832;
 if(k==41.)radiance*=.657;
 if(baseDistance<1.18&&y<.36){
    float footprint=1.-smoothstep(.53,1.06,baseDistance);
    if(k==4.)radiance*=1.-.75*footprint;
    if(k==54.)radiance*=.52;
    if(baseDistance<.614&&k!=4.)radiance*=.35+.474*smoothstep(.015,.345,y);
 }
 vec3 result=toPrint(radiance);
 if(k==4.||wall||k==24.||k==46.)result=mix(result,vec3(.009,.019,.032),smoothstep(60.5,63.5,p.x));
 if((k==24.||k==22.||k==23.||k==46.)&&area.a<.241)discard;
 if(k==21.)result=mix(result,vec3(.009,.02,.036),smoothstep(1.033,1.177,vColor.b));
 if(mode==1)result=.5+.5*n;
 if(mode==2)result=vec3(.128+.857*shade);
 return vec4(result,k==12.?.4:1.);
}

void fragment(){vec4 _o=_frag(FRONT_FACING,vec4(FRAGCOORD.x,VIEWPORT_SIZE.y-FRAGCOORD.y,FRAGCOORD.zw));{float _d=clamp((_pz-camNear)/(camFar-camNear),0.,1.);ALBEDO=vec3(floor(_d*256.)/256.,fract(_d*256.),_o.a);}}
