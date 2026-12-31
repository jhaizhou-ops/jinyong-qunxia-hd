shader_type canvas_item;
render_mode blend_disabled;
// 自动生成：lens，源自场景线 three.js 后处理，勿手改
uniform float _vh;
uniform float viewAspect;
uniform sampler2D pic0 : filter_linear, repeat_disable;
uniform sampler2D pic1 : filter_linear, repeat_disable;
uniform sampler2D pic2 : filter_linear, repeat_disable;
uniform sampler2D pic3 : filter_linear, repeat_disable;
uniform sampler2D pic4 : filter_linear, repeat_disable;
uniform sampler2D pic5 : filter_linear, repeat_disable;
uniform sampler2D pic6 : filter_linear, repeat_disable;
uniform sampler2D pic7 : filter_linear, repeat_disable;
uniform float picLevels;
uniform sampler2D depthMap : filter_nearest, repeat_disable;
uniform sampler2D air : filter_linear, repeat_disable;
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform float focus;
uniform float range;
uniform float span;
uniform float scatter;
uniform vec2 px;
uniform vec2 playerUV;
uniform vec4 patchUV;
uniform sampler2D throughColor : filter_linear, repeat_disable;
uniform sampler2D throughDepth : filter_nearest, repeat_disable;
uniform sampler2D fade : filter_linear, repeat_disable;
uniform int mode;
uniform vec3 morningmist;

vec2 _fy(vec2 uv){return vec2(uv.x,1.-uv.y);}
vec4 _unpack(vec4 t){return vec4(t.r+t.g*(1./256.));}


vec3 _lev(int i,vec2 q){if(i<=0)return texture(pic0,q).rgb;if(i==1)return texture(pic1,q).rgb;if(i==2)return texture(pic2,q).rgb;if(i==3)return texture(pic3,q).rgb;if(i==4)return texture(pic4,q).rgb;if(i==5)return texture(pic5,q).rgb;if(i==6)return texture(pic6,q).rgb;return texture(pic7,q).rgb;}
vec4 _pic(vec2 uv,float l){vec2 q=vec2(uv.x,1.-uv.y);l=clamp(l,0.,picLevels);int a=int(floor(l));return vec4(mix(_lev(a,q),_lev(a+1,q),l-float(a)),1.);}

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

vec3 soft(vec2 p,float lod){return _pic(p,lod).rgb;}
float lightness(vec3 c){return dot(c,vec3(.266,.631,.103));}
vec4 _main(vec2 v,vec4 _fc){
 float depth=_unpack(texture(depthMap,_fy(v))).r;
 float z=(depth-focus)*range;
 if(mode>0){
  return mode==3?vec4(vec3(1.-smoothstep(-15.,15.,z)),1.):vec4(soft(v,0.),1.);
 }
 float dst=abs(z)*mix(.87,1.,smoothstep(-.1,.24,z/span));
 float blur=smoothstep(.224,.592,dst/span)*2.01+smoothstep(.415,.67,dst/span)*1.53;
 float rad=clamp(blur,0.,3.86);
 vec3 color=soft(v,rad*.81);
 float occ=0.,bias=.018;
 const int taps=4;
 for(int i=0;i<taps;i++){
  float a=2.39996*float(i);vec2 dir=vec2(cos(a),sin(a));
  vec2 q=v+px*dir*(.33+rad*rad*.387);
  color+=soft(q,max(0.,rad*.76-.26));
  float dz=(depth-_unpack(texture(depthMap,_fy(v+px*dir*(2.5+float(i)*.71)))).r)*range;
  occ+=smoothstep(bias,.18,dz)*(1.-smoothstep(.29,1.32,dz));
 }
 color/=float(taps+1);
 vec4 raw=vec4(_pic(v,0.).rgb,texture(depthMap,_fy(v)).b);
 float spriteMask=1.-smoothstep(.41,.97,raw.a);
 // Restrained etched edges in the focus band only.
 vec3 local=soft(v,1.48);
 color+=clamp(color-local,vec3(-.18),vec3(.18))*.24*(1.-smoothstep(.13,1.3,rad));
 color*=1.-.45*occ/float(taps);
 color=mix(color,raw.rgb,spriteMask);
 // Only the front layer becomes translucent, never the player. A generous
 // feathered capsule reveals real floor, feet and cast shadow behind the wall.
 vec2 delta=(v-playerUV)*vec2(span,span/viewAspect);
 float radius=length(vec2(delta.x,max(0.,abs(delta.y)-.61)));
 if(radius<1.22){
  vec2 uv=(v-patchUV.xy)*patchUV.zw;
  float separation=(_unpack(texture(throughDepth,_fy(uv))).r-depth)*range;
  float opacity=texture(fade,_fy(vec2(.5))).r*(1.-smoothstep(.57,1.22,radius));
  float weight=opacity*smoothstep(.003,.04,separation);
  color=mix(color,texture(throughColor,_fy(uv)).rgb,.86*weight);
  z=mix(z,0.,weight);
 }
 vec3 glow=vec3(0.);
 for(int j=0;j<=4;j++){
   float l=float(j);vec3 s=soft(v,2.35+l);
   glow+=max(vec3(0.),s-vec3(.63,.553,.41)*(.99-.10*l))*.152;
 }
 float illuminatedMist=texture(air,_fy(v)).r;
 float haze=clamp((z-3.)*.039,0.,.51);
 color=mix(color,morningmist,haze*.78);
 color+=glow*vec3(1.04,.94,.71)*(1.-color*.7);
 color+=illuminatedMist*scatter*vec3(1.,.884,.64);
 // Painter's contrast curve: keep cooler ink in low values and the honey tint in highlights.
 float y=lightness(color);
 float curved=y*(1.0+(1.0-y)*(y-.43)*.69);
 color*=curved/max(y,.001);
 color=mix(vec3(curved),color,1.058);
 color+=vec3(.0,.012,.034)*(1.-smoothstep(.0,.45,curved));
 color*=1.-.48*smoothstep(.33,.721,length((v-.5)*vec2(.99,1.073)));
 color+=(texture(grain,_fc.xy/512.).g-.5)*.016;
 return vec4(color,1.);
}

void fragment(){COLOR=_main(vec2(SCREEN_UV.x,1.-SCREEN_UV.y),vec4(FRAGCOORD.x,_vh-FRAGCOORD.y,FRAGCOORD.zw));}
