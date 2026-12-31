uniform mat4 viewMatrixU;
uniform vec3 cameraPosition;
uniform float camNear;
uniform float camFar;
uniform bool cutaway;
uniform sampler2D fade:filter_linear,repeat_disable;
uniform sampler2D skin3d:filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D nrm3d:filter_linear_mipmap_anisotropic,repeat_enable;
uniform vec3 player;
uniform int mode;
uniform float heroExposure;
uniform float nrmFlipY;
uniform float alphaCut;
uniform bool useNrm;
uniform bool useMats;
uniform mat4 shadowMatrix;
uniform sampler2D sunMap:filter_nearest,repeat_disable;
uniform vec3 lightDir;
uniform float shadowRes;
uniform vec3 morningsky;
uniform vec3 morningbounce;
uniform vec3 morningkey;
uniform int _gb[16];
bool _g(int i){return ((_gb[i>>5]>>(i&31))&1)!=0;}
varying float _pz;
varying vec3 vP;
varying vec3 vN;
varying vec2 vTex;
varying vec2 vMats;
vec2 _fy(vec2 uv){return vec2(uv.x,1.-uv.y);}
vec4 _unpack(vec4 t){return vec4(t.r+t.g*(1./256.));}
float sat(float x){return clamp(x,0.,1.);}
vec3 toLight(vec3 rgb){return pow(max(rgb,vec3(.0)),vec3(2.2));}
vec3 toPrint(vec3 linear){

 float peak=max(max(linear.r,linear.g),linear.b);
 float excess=max(peak-.47,0.);
 float k=min(peak,.47)+.56*(1.-exp(-excess*1.85));
 vec3 c=linear*(k/max(.0001,peak));
 return pow(max(c,vec3(.0)),vec3(.45455));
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
#ifdef MOBILE_ACTOR
float pcf__1(vec3 p,vec3 n){
 vec3 s=(shadowMatrix*vec4(p+n*.018,1.)).xyz*.5+.5;
 if(max(abs(s.x-.5),abs(s.y-.5))>.497)return 1.;
 float z=s.z-.00036-(1.-abs(dot(lightDir,n)))*.00036;
 vec2 dx=vec2(1./shadowRes,0.);
 vec2 q=vec2(.59)/shadowRes;
 return .25*(step(z,_unpack(texture(sunMap,_fy(s.xy+q))).r)+step(z,_unpack(texture(sunMap,_fy(s.xy-q))).r)+step(z,_unpack(texture(sunMap,_fy(s.xy+vec2(-q.x,q.y)))).r)+step(z,_unpack(texture(sunMap,_fy(s.xy+vec2(q.x,-q.y)))).r));
}
#else
float pcf__1(vec3 p,vec3 n){
 vec3 s=(shadowMatrix*vec4(p+n*.018,1.)).xyz*.5+.5;
 if(max(abs(s.x-.5),abs(s.y-.5))>.497)return 1.;
 float z=s.z-.00036-(1.-abs(dot(lightDir,n)))*.00036;
 vec2 dx=vec2(1./shadowRes,0.);
 float L=0.;
 for(int i=-1;i<=1;i++)for(int j=-1;j<=1;j++){
  vec2 v=s.xy+(dx*float(i)+dx.yx*float(j))*.97;
  L+=step(z,_unpack(texture(sunMap,_fy(v))).r);
 }
 return L/9.;
}
#endif

void vertex(){
 vP=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
 vN=normalize(mat3(MODEL_MATRIX)*NORMAL);
 vTex=UV;
 vMats=COLOR.rg;
 POSITION=PROJECTION_MATRIX*VIEW_MATRIX*vec4(vP,1.);
 vec4 eye=INV_PROJECTION_MATRIX*POSITION;
 _pz=-eye.z/eye.w;
 if(cutaway && textureLod(fade,vec2(.5),0.).r==0.)POSITION=vec4(2.,2.,2.,1.);
}

// Actor vertices always carry material 12. Terrain, foliage and building
// branches are unreachable. Keep the two original shadow filters per tier.
vec3 actor_light(bool front,vec3 col){
 vec3 p=vP;
 vec3 n=normalize(vN);
 if(!front)n=-n;
 if(useNrm){

  vec3 m=texture(nrm3d,vTex).xyz*2.-1.;m.y*=nrmFlipY;
  vec3 dp1=dFdx(vP),dp2=(-dFdy(vP));vec2 du1=dFdx(vTex),du2=(-dFdy(vTex));
  vec3 a1=cross(dp2,n),a2=cross(n,dp1);
  vec3 Tg=a1*du1.x+a2*du2.x,Bg=a1*du1.y+a2*du2.y;
  float s=inversesqrt(max(1e-12,max(dot(Tg,Tg),dot(Bg,Bg))));
  n=normalize(mat3(Tg*s,Bg*s,n)*m);
 }

 vec3 viewN=normalize(mat3(viewMatrixU)*n);
 vec3 V=normalize(cameraPosition-p);
 float NL=dot(n,lightDir);
 float hemi=sat(n.y*.5+.5);
#ifdef MOBILE_ACTOR
 bool compact=_g(10);
#else
 bool compact=_g(6);
#endif
 if(mode==1)return .52+.47*n;
 if(mode==2){
  float sh=compact?pcf__1(p,n):pcf(p,n);
  return mix(vec3(.068,.117,.18),vec3(1.,.83,.46),sh*sat(.12+.70));
 }
 vec3 diffuseColor=toLight(col);
 vec3 sunLight=morningkey;
 vec3 radiance;
 vec3 F=normalize(transpose(mat3(viewMatrixU))*vec3(0.,0.,1.));
 float sun=compact?pcf__1(p+n*.03,n):pcf(p+n*.03,n);
 float h=max(0.,p.y-player.y);
 float foot=mix(.5,1.,smoothstep(.0,.75,h));
 float wrapN=sat((NL+.6)/1.6),wrapF=sat((dot(F,lightDir)+.6)/1.6);
 vec3 ambN=mix(morningbounce,morningsky,hemi)*foot;
 vec3 lightN=ambN+sunLight*sun*wrapN;
 lightN+=sunLight*.10*sat(viewN.z)*vec3(1.,.93,.82);
 float floorSun=sampleVisibility(vec3(player.x,player.y+.02,player.z),.0006);
 lightN+=vec3(.136,.081,.034)*2.4*floorSun*(1.-smoothstep(.15,1.5,h))*(1.-.55*hemi);
 vec3 lightRef=mix(morningbounce,morningsky,sat(F.y*.5+.5))+sunLight*wrapF;
 radiance=diffuseColor*lightN*(heroExposure/dot(lightRef,vec3(.2126,.7152,.0722)));
 radiance*=1.-.28*pow(1.-sat(viewN.z),2.);
 if(useMats){
  float skin=sat(vMats.r),hair=sat(vMats.g);
  float sss=smoothstep(-.35,.2,NL)*(1.-smoothstep(.2,.7,NL));
  radiance+=diffuseColor*sunLight*sun*vec3(.55,.2,.12)*sss*.55*skin*(heroExposure/dot(lightRef,vec3(.2126,.7152,.0722)));
  radiance+=diffuseColor*vec3(.06,.025,.015)*skin;
  vec3 Tg=normalize(vec3(0.,1.,0.)-n*n.y+1e-4),Hh=normalize(lightDir+V);float th=dot(Tg,Hh);
  float sh__l=pow(sqrt(max(0.,1.-th*th)),48.)*sun*sat(NL+.2);
  radiance+=sunLight*vec3(.85,.8,.75)*sh__l*.07*hair;
 }
 if(col.r>.39&&col.g<.35*col.r&&col.b<.36*col.r)radiance*=vec3(1.04,.75,.84);

 return toPrint(radiance);
}

void fragment(){
 vec4 albedo=texture(skin3d,vTex);
 if(albedo.a<alphaCut)discard;
#ifdef MOBILE_ACTOR
 bool depth_only=_g(13);
#else
 bool depth_only=_g(10);
#endif
 if(depth_only){
  float d=clamp((_pz-camNear)/(camFar-camNear),0.,1.);
  ALBEDO=vec3(floor(d*256.)/256.,fract(d*256.),.4);
 }else{
  ALBEDO=actor_light(FRONT_FACING,albedo.rgb);
 }
}
