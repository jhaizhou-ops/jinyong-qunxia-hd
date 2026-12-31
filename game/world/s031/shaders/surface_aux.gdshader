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
uniform int mode;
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
 if(abs(CUSTOM1.xyz.x-226.)<.5){
   float phase=dot(p.xz,vec2(.51,.39))-2.67*tick+7.3*UV.x;
   p.y+=breeze*UV.x*(.111*sin(phase)+.045*sin(1.66*phase));
   p.xz+=breeze*UV.x*vec2(.067,.074)*cos(phase);
 }

 if(k>0.){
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
 if(CUSTOM1.xyz.x>86.5&&CUSTOM1.xyz.x<88.5){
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

vec4 oldBoard(vec2 t){return texture(meadowMap,t*vec2(1.,2048./2304.));}
vec3 finishMap(float id,vec2 t){
 return texture(meadowMap,(vec2((id-3.)*340.+3.,2051.)+vec2(334.,250.)*clamp(t,0.,1.))/vec2(2048.,2304.)).rgb;
}

vec2 cell(vec2 ij,vec2 uv){return .5*ij+.008+.484*clamp(uv,vec2(0.),vec2(1.));}
vec2 mirrorUV(vec2 u){return 1.-abs(mod(u,2.)-1.);}
// One 4 x 4 material sheet, shared across the normal and solar depth pass.
vec3 paint9(float id,vec2 t){
 vec2 cellXY=vec2(mod(id,4.),floor(id/4.));
 return texture(atlas1,(cellXY+.006+.988*clamp(t,0.,1.))/4.).rgb;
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
 vec3 col=vColor,n=normalize(vN);
 float k=floor(vInfo.x+.5),ao=vInfo.z,craft=k;if(_npcHole(vP,k,_fc.xy))discard; if(craft>=220.)k=11.;
 // Keep the ground and everything behind the actor. This affects only
 // the reveal camera, never the normal view, sunlight or collision.
 if(cutaway&&p.y>player.y+.032&&dot(p.xz-player.xz,towardsEye)>-.003)discard;
 float leaf=float(k==87.||k==88.||(k>=46.&&k<=48.)||k==27.||k==26.||k==5.||k==6.||k==19.);
 vec3 V=normalize(cameraPosition-p);
 vec2 uv=vTex;
 float bump=0.;
 float rough=.82;
 float tone=value(col);
 if(k==87.||k==88.){
   vec3 sprig=cutLeaf(k-41.);
   if(k==88.)sprig=mix(sprig,vec3(.75,.567,.331)*value(sprig),.15);
   col*=sprig*vec3(.913,.927,.966);
   col*=.91+.17*texture(grain,p.xz*.146+p.y*.037).r;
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
   col=mix(wash*vec3(.817,.795,.76),vec3(.409,.342,.245),wet*.54)*wear;
   rough=.89;bump=.149*value(wash);
  }else if(k==68.){
   vec3 tile=paint9(10.,tc);
   col=tile*vec3(.98,1.105,1.063)+vec3(.018,.047,.034);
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
   vec3 inlay=paint9(12.,vec2(mirrorUV(vTex).x,.358+.28*mirrorUV(vTex).y));
   col=vColor*(.57+.85*value(inlay))+.074*inlay;
   rough=.374;bump=.035*value(inlay);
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
    col=ornament(vec2(1024.,0.),vec2(256.,1024.),coord)*1.14;
    rough=.72;bump=.018*value(col);
   }
 }else if(k>=46.){
  if(k<=48.){
   vec3 sprig=cutLeaf(k);
   col*=sprig;rough=.73;
   if(k==47.)col=mix(col,vec3(.68,.45,.159)*value(sprig),.23);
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
    col=texture(muralPaint,tc).rgb*.88;
    rough=.82;bump=value(col)*.012;
   }else if(k==34.){
    col=texture(joineryPaint,tc).rgb*vec3(.74,.75,.8);
    rough=.58;bump=value(col)*.071;
   }else if(k==35.){
    col=texture(brocadePaint,tc).rgb;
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
    col=mix(vec3(.54,.367,.189),paint,smoothstep(.028,.102,value(paint)));
    rough=.57;bump=.021*value(col);
   }else if(k==41.){
    vec3 motif=texture(bandsPaint,vec2(tc.x,.519+.194*tc.y)).rgb;
    float fold=.5+.5*cos(71.*tc.x+sin(7.*tc.y));
    col=mix(motif,mix(vec3(.604,.421,.229),motif,.33)*(.84+.19*fold),smoothstep(.143,.19,tc.y)*(1.-smoothstep(.69,.76,tc.y)));
    rough=.56;bump=.043*value(col);
   }else if(k==43.){
    col=vec3(.82,.355,.113)*(.78+.39*dust.a);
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
   if(p.z>27.49||p.x<22.5||p.x>37.5||p.z<12.5){
    vec3 tile=paint9(2.,mirrorUV(u*.488+jitter*.461));
    float r=texture(grain,u*.033).r;
    col=mix(col,tile*mix(vec3(.649,.703,.729),vec3(.973,.911,.776),r),.74);
    col*=.85+.116*fract(dot(seed,vec2(.232,.648)))+.163*r;
    col*=1.-.092*rim;
    rough=.67;bump=.092*value(tile);
    float margin=min(46.94-p.x,p.x-12.04);
    if(p.z>27.49&&p.z<43.1){
     float inset=abs(abs(p.x-29.5)-1.94);
     float band=abs(abs(p.z-33.5)-2.);
     if(max(abs(p.x-29.5),abs(p.z-33.5))<2.18&&min(inset,band)<.052)col*=vec3(.74,.75,.69);
     float central=abs(p.x-29.5); float stepEdge=abs(central-2.51);
     float boundary=abs(min(margin,43.-p.z)-1.46);
     if(stepEdge<.115||boundary<.154)col*=vec3(.64,.674,.66);
     if((abs(stepEdge-.17)<.026||abs(boundary-.21)<.031))col*=vec3(.78,.695,.528);
     float chips=texture(grain,p.xz*.29).r;
     float wear=smoothstep(.30,.76,texture(grain,p.xz*.027).r);
     col*=.881+.076*chips+.144*wear;
     float clump=texture(grain,p.xz*.113).a;
     float outskirt=1.-smoothstep(0.,3.15,min(min(p.z-27.,43.-p.z),margin));
     col=mix(col,col*vec3(.59,.731,.56),(.34*rim+.27*outskirt)*smoothstep(.34,.86,wear*.41+clump*.59)*smoothstep(3.,9.,central));
     rough=mix(rough,.43,smoothstep(.43,.84,wear)*(1.-rim));
     if(central<1.92)col*=vec3(1.06,1.054,1.028);
     if(margin<1.0||p.z>41.95)col*=.879;
    }
    if(p.z>47.&&abs(p.x-30.)>1.54)col*=.756;
   }
   float walkLine=smoothstep(.7,4.,abs(p.x-29.5));
   float aged=texture(grain,p.xz*.035).r;
   col*=.87+.20*aged;
   col=mix(col,col*vec3(.62,.73,.55),walkLine*smoothstep(.49,.84,aged+.16*rim)*.66);
   if(p.z>27.&&p.z<43.5){
    float border=min(abs(abs(p.x-29.5)-2.),abs(abs(p.z-33.5)-2.));
    if(abs(p.x-29.5)<2.08&&abs(p.z-33.5)<2.08&&border<.05)col*=.65;
   }
   bump+=value(stone)*.032;
   if(p.z>=12.5&&p.z<27.5&&p.x>=22.5&&p.x<=37.5){
    vec3 slate=texture(slatePaint,mirrorUV(p.xz*.341+jitter*.127)).rgb;
    col=mix(col,slate*vec3(.97,.934,.884),.64);
    col*=1.-.125*rim;
    bump+=value(slate)*.051;rough=.54+.256*spots.a;
   }
 }else if(k==4.){
   vec2 u=p.xz;
   vec4 speck=texture(grain,u*.043);
   vec2 bend=vec2(speck.r,speck.a)*.13;
   vec3 moss=paint9(1.,mirrorUV(u*.221+bend));
   vec3 weeds=paint9(1.,mirrorUV(mat2(vec2(.18,.29),vec2(-.29,.18))*u-bend));
   vec3 earth=mix(moss,weeds,smoothstep(.25,.71,speck.r));
   float lean=smoothstep(.31,.77,texture(grain,u*.019).a);
   col=mix(earth*vec3(.63,.68,.65),earth*vec3(.88,.92,.78),lean);
   col=mix(col,vec3(.1,.19,.162)*(.48+value(earth)),.44*smoothstep(.46,.87,speck.r));
   col*=.82+.28*speck.r+.14*speck.a;bump=.056*value(earth);rough=.98;
 }else if(k==21.){
   // Triplanar rock: coherent dip and relief across the whole mountain.
   vec3 q=p*vec3(.138,.126,.138);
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
   cliffs=mix(cliffs,secondary,.194+.52*joint);
   float grass=smoothstep(.61,.95,n.y)*smoothstep(.35,.79,.6*salt.x+.4*salt.y);
   vec3 cover=paint9(1.,mirrorUV(p.xz*.175));
   col=mix(cliffs*mix(vec3(.63,.75,.8),vec3(1.06,1.01,.89),salt.y),cover*vec3(.57,.71,.61),.72*grass);
   float stratum=p.y*.805-p.x*.087+p.z*.196+.533*salt.y;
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
   if(vTex.x<.585&&vTex.y>.703&&value(tex.rgb)<.13)discard;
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
 // Shade the original calligraphy in place; no font substitution or projection changes.
 if(k==59.){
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
     vec3 trim=mix(vec3(.413,.11,.073)*(.8+.36*stitch.b),stitch*vec3(1.17,1.11,1.02),yarn);
     trim=mix(trim,vec3(.95,.746,.357),1.-smoothstep(.002,.008,abs(edge-.074)));
     col=mix(trim,col,smoothstep(.073,.085,edge));
   }
   rough=.6; bump=.009*value(col)+.007*fold;
 }
 if(craft==66.){
   float r=min(vTex.y,1.-vTex.y);
   vec3 silk=finishMap(4.,vec2(fract(vTex.x*8.),.222+.554*vTex.y));
   col=mix(vColor*(.89+.32*silk.b),silk,.55*smoothstep(.23,.71,silk.r));
   col=mix(col,vec3(.96,.711,.344),1.-smoothstep(.023,.069,abs(r-.089)));
   rough=.52;bump=.005*value(col);
 }
 if(craft==223.){col=vColor;rough=.244;bump=.001;}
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
 oc=mix(oc,1.,smoothstep(.07,1.52,p.y));
 if(k==31.||k==12.){oc=1.;diffuse=.70;}
 float contact=0.;
 if(k==52.||k==32.||k==30.||k==25.||k==4.||k==3.||k==6.||k==19.){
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
 float yard=smoothstep(26.5,30.,p.z)*(1.-smoothstep(43.,46.,p.z));
 float exposed=1.-smoothstep(4.5,17.,abs(footprint.x-29.5));
 float direct=sun*diffuse*sunBreak*mix(1.,.81+.284*exposed,yard);
 if(k==2.)direct*=mix(.35,1.,smoothstep(.16,1.,p.y));
 if(k==3.)direct*=1.05;
 if(k==6.||k==19.)direct*=.59;
 if(k==4.)direct*=.68;
 if(k==27.)direct*=.49;
 if(k==46.||k==47.||k==48.||k==87.||k==88.){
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
 float hall=(1.-smoothstep(6.76,7.42,abs(p.x-30.)))*(1.-smoothstep(6.74,7.4,abs(p.z-20.)));
 
 
 if(hall>.0){
   float edge=clamp((7.-abs(p.x-30.))*.37,0.,1.);
   float sky=mix(.53,1.12,edge);
   float opening=smoothstep(14.,24.,p.z);
   vec3 shade=vec3(.162,.181,.24)+vec3(.073,.038,.014)*opening;
   lightAmbient=mix(lightAmbient,shade+lightAmbient*.28,hall);
   direct*=mix(1.,sky*(.35+.72*opening),hall);
   if(k==40.||k==41.)direct*=.43;
 }
 float flank=(1.-smoothstep(26.4,27.8,p.z))*smoothstep(12.7,13.5,p.x)*(1.-smoothstep(45.8,46.5,p.x))*(1.-hall);
 direct*=mix(1.,.61,flank);lightAmbient*=mix(1.,.84,flank);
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
 // Low diffuse bounce from the two side rooms' lamps, in world coordinates.
 if(flank>.0){
  vec3 l0=p.x<22.?vec3(14.,1.52,7.):vec3(38.,1.52,p.z>19.?22.:16.);
  vec3 ray=l0-p;
  float w=.27+.73*max(0.,dot(n,normalize(ray)));
  radiance+=flank*diffuseColor*vec3(1.29,.53,.175)*w/(.53+dot(ray,ray));
 }
 if(k==57.)radiance+=vec3(.049,.071,.098)*fres+.115*diffuseColor;
 if(k==58.)radiance+=.18*diffuseColor;
 if(k==59.)radiance=mix(radiance,diffuseColor,.42);
 if(k==16.||k==10.)radiance+=vec3(.09,.12,.15)*fres;
 // Lanterns are unlit in daylight: red paper and reflected skylight, no emissive wash.
 if(k==7.)radiance=diffuseColor*(.79*lightAmbient+sunLight*(direct+.12*sun)+vec3(.29,.19,.096));
 if(k==54.&&p.z>48.)radiance+=vec3(.16,.023,.004)*(.49+.51*cos(9.*(p.y-.937)));
 if(p.z>47.9&&p.z<51.&&abs(p.x-30.)<3.2){
   vec3 ld=vec3(p.x<30.?28.59:31.41,.937,49.49)-p;
   radiance+=diffuseColor*vec3(.97,.38,.098)*(.21+.79*sat(dot(n,normalize(ld))))/(.42+dot(ld,ld));
 }
 if(leaf>.5&&dew>.0)radiance+=vec3(.74,.84,.69)*sun*dew*(k==5.?.16:1.)*pow(max(dot(H,n),0.),133.);
 if(k==31.||k==12.){
   radiance=mix(radiance,diffuseColor*vec3(.99,.98,.98),.71);
   if(col.r>.39&&col.g<.35*col.r&&col.b<.36*col.r)radiance*=vec3(1.04,.75,.84);
 }
 if(hall>0.){
   vec3 lampP=vec3(p.x<30.?24.:36.,1.86,p.z<17.?14.5:p.z<21.?19.:p.z<23.5?22.:24.5);
   vec3 lampD=lampP-p,offering=vec3(p.x<30.?28.69:31.31,1.9,16.)-p;
   float lantern=(.24+.76*sat(dot(n,normalize(lampD))))/(.6+dot(lampD,lampD));
   float candle=(.29+.71*sat(dot(n,normalize(offering))))/(.47+dot(offering,offering));
   radiance+=diffuseColor*vec3(1.,.466,.132)*(lantern*1.82+candle*1.64)*hall;
   vec3 votive=vec3(p.x<30.?27.:33.,1.66,15.)-p;
  float tintLight=1.+.032*sin(4.3*tick+.67*p.x);
  radiance+=tintLight*diffuseColor*vec3(1.31,.57,.186)*(.29+.71*sat(dot(n,normalize(votive))))/(.57+dot(votive,votive));
  if(k==40.||k==41.)radiance=diffuseColor*(vec3(.425,.393,.337)+.54*sat(dot(n,normalize(vec3(-.48,.8,.61))))+vec3(.34,.229,.095)*sat(n.z))+.18*radiance;
   if(k==33.)radiance+=diffuseColor*vec3(.29,.245,.16);
   if(k==34.)radiance+=pow(col,vec3(3.))*vec3(.55,.294,.083);
   if(k==43.){
    float flutter=1.+.027*sin(tick*2.6+p.x*4.)+.012*sin(tick*7.11+p.z);
    float gauze=.96+.06*texture(grain,p.xy*.84).g;
    radiance+=vec3(1.38,.487,.092)*(.21+.87*exp(-18.*(p.y-1.88)*(p.y-1.88)))*flutter*gauze;
   }
   if(k==42.)radiance=mix(vec3(1.89,.655,.099),vec3(2.23,1.43,.493),sat(.75+.51*n.y))*(1.+.073*sin(tick*8.1+p.x)+.025*cos(tick*11.34+p.z));
   if(k==44.)radiance+=vec3(.046,.028,.008)*(.22+.78*abs(n.y))*(.76+lantern);
   if(k==32.)radiance+=.068*diffuseColor;
 }

 radiance*=1.-.86*contact;
 if(craft==223.||craft==221.||craft==222.){
   float flash=pow(max(dot(n,normalize(V+lightDir)),0.),48.);
   float rim=pow(1.-clamp(dot(n,V),0.,1.),3.);
   vec3 ref=reflect(-V,n);
   float band=pow(max(0.,1.-abs(ref.y-.22)),8.);
   float grainMetal=texture(grain,p.xy*vec2(.67,.31)+p.z*.83).r;
   float metal=(.46+.33*grainMetal)*(.49+.49*band+.21*rim);
   radiance=radiance*metal+diffuseColor*(.048+.41*rim+.26*band)+vec3(.56,.398,.201)*flash*sun;
 }
 if(craft==226.)radiance=radiance*.64+.368*diffuseColor;
 vec3 result=toPrint(radiance);
 if(k==21.||k==4.||k==87.||k==88.||k==46.||k==47.||k==48.){
   float rim=smoothstep(1.,16.,max(max(7.-p.x,p.x-52.),-p.z));
   float valley=smoothstep(49.,70.,p.z)*smoothstep(4.,13.,abs(p.x-30.));
   // Analytic low mist in the material pass, *before* optical filtering.
   // The occluding leaf or ridge gets its own fog depth, never its neighbour's.
   float farRidge=smoothstep(1.,32.,-p.x);
   float basin=(1.-smoothstep(-8.,6.,p.x))*(1.-smoothstep(36.,48.,p.z));
   vec2 wind=tick*vec2(.00037,-.000122);
   vec2 cloudUV=p.xz*vec2(.0063,.0077);
   float w1=texture(grain,cloudUV+wind).r;
   float w2=texture(grain,cloudUV*2.03-wind*.87).a;
   float altitude=-3.79+1.15*sin(p.x*.265+p.z*.141)+4.*(w1-.53)+1.81*(w2-.48);
   float strata=1.-smoothstep(altitude-3.63,altitude+4.62,p.y);
   float depth=clamp(basin*strata+.48*valley*(1.-smoothstep(-6.9,-1.9,p.y)),0.,1.);
   vec3 cool=vec3(.448,.606,.684),cream=vec3(.785,.796,.753);
   vec3 veil=mix(cool,cream,.31+.26*w1+.13*w2);
   result=mix(result,morningmist,.257*rim+.126*valley);
   result=mix(result,cool,farRidge*.57);
   result=mix(result,veil,depth*.862);
 }
 if(mode==1)result=.52+.47*n;
 if(mode==2)result=mix(vec3(.068,.117,.18),vec3(1.,.83,.46),sh*sat(.12+diffuse));
 return vec4(result,1.);
}

void fragment(){vec4 _o=_frag(FRONT_FACING,vec4(FRAGCOORD.x,VIEWPORT_SIZE.y-FRAGCOORD.y,FRAGCOORD.zw));{float _d=clamp((_pz-camNear)/(camFar-camNear),0.,1.);ALBEDO=vec3(floor(_d*256.)/256.,fract(_d*256.),_o.a);}}
