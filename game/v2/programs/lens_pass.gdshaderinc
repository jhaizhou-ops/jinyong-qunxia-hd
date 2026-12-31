uniform float _vh;
uniform sampler2D pic0:filter_linear,repeat_disable;
uniform sampler2D pic1:filter_linear,repeat_disable;
uniform sampler2D pic2:filter_linear,repeat_disable;
uniform sampler2D pic3:filter_linear,repeat_disable;
uniform sampler2D pic4:filter_linear,repeat_disable;
uniform sampler2D pic5:filter_linear,repeat_disable;
uniform sampler2D pic6:filter_linear,repeat_disable;
uniform sampler2D pic7:filter_linear,repeat_disable;
uniform float picLevels;
uniform sampler2D depthMap:filter_nearest,repeat_disable;
uniform sampler2D air:filter_linear,repeat_disable;
uniform sampler2D grain:filter_linear_mipmap,repeat_enable;
uniform float previewLook;
uniform float focus;
uniform float range;
uniform float span;
uniform float viewAspect;
uniform float scatter;
uniform vec2 px;
uniform vec2 playerUV;
uniform vec4 patchUV;
uniform sampler2D throughColor:filter_linear,repeat_disable;
uniform sampler2D throughDepth:filter_nearest,repeat_disable;
uniform sampler2D fade:filter_linear,repeat_disable;
uniform int mode;
uniform vec3 morningmist;
uniform float valley;
uniform float transition;
uniform int _gb[16];

vec2 _fy(vec2 uv){return vec2(uv.x,1.-uv.y);}
vec4 _unpack(vec4 t){return vec4(t.r+t.g*(1./256.));}
#include "res://v2/programs/lens_reveal.gdshaderinc"

float lightness(vec3 c){return dot(c,vec3(.266,.631,.103));}

// The largest blur radius is 3.86 and its maximum LOD is 3.86 * .81.
// At focus a single tap of pic0 suffices. No search through all eight levels.
vec3 focus_color(vec2 q,float lod){
 if(lod<=0.)return texture(pic0,q).rgb;
 if(lod<1.)return mix(texture(pic0,q).rgb,texture(pic1,q).rgb,lod);
 if(lod<2.)return mix(texture(pic1,q).rgb,texture(pic2,q).rgb,lod-1.);
 if(lod<3.)return mix(texture(pic2,q).rgb,texture(pic3,q).rgb,lod-2.);
 return mix(texture(pic3,q).rgb,texture(pic4,q).rgb,lod-3.);
}

// Each phase uses the same pixel in adjacent blur levels. Share its two
// neighbours with sharpening and the next phase instead of sampling twice.
vec3 halo(vec3 s,float i,bool night,vec2 gain){
 if(night)return max(vec3(0.),s-vec3(.63,.553,.41)*(.99-.10*i))*.152;
 float peak=max(max(s.r,s.g),s.b);
 float energy=smoothstep(.495,.897,peak+.027*i)*smoothstep(.275,.848,lightness(s)+i*.033);
 return s*energy*(gain.x-gain.y*i);
}

vec3 resolve(vec2 v,vec2 pixel) {
 // Existing one-hot material keys. Keep the original tap count and grade
 // per scene without inlining a separate fullscreen kernel for each key.
 int bits=_gb[0];
 bool night=(bits&1)!=0;
 bool dim=(bits&2)!=0;
 bool amber=(bits&4)!=0;
#ifdef MOBILE_LENS
 bool gorge=(bits&(32|64))!=0;
 bool snow=(bits&(512|1024))!=0;
 bool valley_light=(bits&2048)!=0;
 bool preview=(bits&(2|128|512|1024|4096))!=0;
 int taps=(bits&(16|32|1024|2048|4096))!=0?8:4;
#else
 bool gorge=(bits&16)!=0;
 bool snow=(bits&64)!=0;
 bool valley_light=(bits&128)!=0;
 bool preview=(bits&(2|64|256))!=0;
 const int taps=8;
#endif
 bool torch_light=(bits&8)!=0;
 vec2 q0=_fy(v);
 vec4 encoded=texture(depthMap,q0);
 float depth=_unpack(encoded).r;
 float z=(depth-focus)*range;
 vec3 raw=texture(pic0,q0).rgb;
 if(mode>0)return mode==3?vec3(1.-smoothstep(-15.,15.,z)):raw;
 float dst=abs(z)*mix(.87,1.,smoothstep(-.1,.24,z/span));
 float farFocus=smoothstep(0.,.16,z/span);
 float blur=smoothstep(.209+.033*farFocus,.593,dst/span)*2.09+smoothstep(.41,.705,dst/span)*1.49;
 if(night)blur=smoothstep(.224,.592,dst/span)*2.01+smoothstep(.415,.67,dst/span)*1.53;
 float rad=clamp(night?blur:blur*mix(1.,.82,smoothstep(35.,65.,span)),0.,3.86);
 vec3 color=rad==0.?raw:focus_color(q0,rad*.81);
 float occ=0.;
 float lod=max(0.,rad*.76-.26);
 for(int i=0;i<taps;i++){
  float a=2.39996*float(i);vec2 dir=vec2(cos(a),sin(a));
  vec2 q=v+px*dir*(.33+rad*rad*.387);
  color+=focus_color(_fy(q),lod);
  float dz=(depth-_unpack(texture(depthMap,_fy(v+px*dir*(2.5+float(i)*.71)))).r)*range;
  occ+=smoothstep(.018,.18,dz)*(1.-smoothstep(.29,1.32,dz));
 }
 color/=float(taps+1);
 float spriteMask=1.-smoothstep(.41,.97,encoded.b);
 vec3 m2=texture(pic2,q0).rgb;
 vec3 local=mix(texture(pic1,q0).rgb,m2,.48);
 color+=clamp(color-local,vec3(-.18),vec3(.18))*.24*(1.-smoothstep(.13,1.3,rad));
 color*=1.-.45*occ/float(taps);
 color=mix(color,raw,spriteMask);
 if(!preview || previewLook<.5)apply_reveal(v,depth,color,z);

 vec2 gain=dim?vec2(.047,.004):(amber?vec2(.054,.006):vec2(.063,.006));
 vec3 m3=texture(pic3,q0).rgb;
 vec3 m4=texture(pic4,q0).rgb;
 vec3 m5=texture(pic5,q0).rgb;
 vec3 m6=texture(pic6,q0).rgb;
 vec3 m7=texture(pic7,q0).rgb;
 vec3 glow=halo(mix(m2,m3,.35),0.,night,gain);
 glow+=halo(mix(m3,m4,.35),1.,night,gain);
 glow+=halo(mix(m4,m5,.35),2.,night,gain);
 glow+=halo(mix(m5,m6,.35),3.,night,gain);
 glow+=halo(mix(m6,m7,.35),4.,night,gain);
 vec3 mist=texture(air,q0).rgb;
 if(night){
  float haze=clamp((z-3.)*.039,0.,.51);
  color=mix(color,morningmist,haze*.78);
  color+=glow*vec3(1.04,.94,.71)*(1.-color*.7);
  color+=mist.r*scatter*vec3(1.,.884,.64);
  float y=lightness(color);
  float curved=y*(1.0+(1.0-y)*(y-.43)*.69);
  color*=curved/max(y,.001);
  color=mix(vec3(curved),color,1.058);
  color+=vec3(.0,.012,.034)*(1.-smoothstep(.0,.45,curved));
  color*=1.-.48*smoothstep(.33,.721,length((v-.5)*vec2(.99,1.073)));
 }else{
  float haze=clamp((z-3.)*mix(.034,.011,smoothstep(21.,54.,span)),0.,.486);
  color=mix(color,morningmist,haze*(snow?.31:((torch_light||amber)?.48:.66)));
  color+=glow*vec3(1.04,.933,.799)*(1.-color*.814);
  vec3 bounce=vec3(.141,.094,.044);
  if(valley_light || gorge){
   color+=mist.r*scatter*(valley_light?mix(vec3(.371,.781,1.21),vec3(1.,.931,.72),valley):vec3(.722,.854,1.2));
   color+=mist.b*vec3(.529,.165,.025)*(1.-color*.62);
   bounce=vec3(.087,.118,.163);
  }else if(amber){
   color+=mist.r*scatter*vec3(.518,.798,.916)*(1.-.74*spriteMask);
   bounce=vec3(.901,.321,.124);
  }else if(torch_light){
   color+=mist.r*scatter*vec3(.565,.932,1.043);
   bounce=vec3(1.37,.529,.157);
  }else{
   color+=mist.r*scatter*(snow?vec3(.62,.86,1.):vec3(1.,.905,.73));
  }
  color+=mist.g*bounce*(1.-color)*(1.-.8*spriteMask);
  color-=.032*smoothstep(vec3(.71),vec3(1.08),color);
  float y=lightness(color);
  float curved=y*(1.0+(1.0-y)*(y-.419)*.695);
  color*=curved/max(y,.001);
  color=mix(vec3(curved),color,mix(.964,1.025,smoothstep(.15,.6,curved)));
  float toe=1.-smoothstep(.10,.5,curved);
  color+=(snow?vec3(.004,.011,.02):vec3(.004,.025,.043))*toe;
  color+=(snow?vec3(.006,.002,-.004):vec3(.016,.004,-.012))*smoothstep(.53,.9,curved)*(1.-curved);
  color=mix(color,raw,.14*spriteMask);
  color*=1.-.409*smoothstep(.362,.742,length((v-.5)*vec2(.99,1.073)));
 }
 color+=(texture(grain,pixel/512.).g-.5)*.016;
 if(valley_light)color=mix(color,mix(vec3(.022,.036,.052),vec3(1.,.952,.781),valley),smoothstep(.0,1.,transition)*.864);
 return color;
}
void fragment(){
 COLOR=vec4(resolve(_fy(SCREEN_UV),vec2(FRAGCOORD.x,_vh-FRAGCOORD.y)),1.);
}
