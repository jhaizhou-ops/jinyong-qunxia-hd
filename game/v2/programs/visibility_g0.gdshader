shader_type canvas_item;
render_mode blend_mix;
uniform float _vh;
uniform sampler2D heroMask:filter_linear,repeat_disable;
uniform sampler2D depthMap:filter_nearest,repeat_disable;
uniform vec2 playerUV;
uniform vec2 cardSpan;
uniform float playerDepth;
uniform float span;
uniform float viewAspect;
uniform float pitch;
uniform float range;
uniform float dt;
uniform sampler2D skin:filter_linear_mipmap,repeat_disable;
uniform int _gb[16];
uniform sampler2D _kmap : filter_nearest, repeat_disable;
bool _g(int i){return ((_gb[i>>5]>>(i&31))&1)!=0;}
uniform sampler2D _kc : filter_nearest, repeat_disable;
float _K(int i){return texelFetch(_kc,ivec2(i&1023,i>>10),0).r;}
vec2 _fy(vec2 uv){return vec2(uv.x,1.-uv.y);}
vec4 _unpack(vec4 t){return vec4(t.r+t.g*(1./256.));}
// The render target retains the prior value. Never blend a non-finite
// sample into it, even for the very first frame after a resume.
vec4 history_sample(float hits,float possible){
 float occluded=hits/max(possible,1.);
 if(floatBitsToUint(occluded)>floatBitsToUint(1.) || floatBitsToUint(dt)>floatBitsToUint(1.)){
  return vec4(0.,0.,0.,1.);
 }
 float target=smoothstep(.005,.105,occluded);
 float k=target>.5?22.:12.;
 return vec4(target,occluded,0.,1.-exp(-k*dt));
}
vec4 _main(vec2 v,vec4 _fc){
 float hits=0.,possible=0.;
 for(int j=0;j<19;j++)for(int i=0;i<11;i++){
  vec2 st=vec2((float(i)+.5)/11.,(float(j)+.5)/19.);
  
  vec2 uv=vec2(73.6/384.,96./576.)+st*vec2(236.8/384.,394./576.);
  float a=step(.55,texture(heroMask,_fy(uv)).a);
  vec2 offset=(uv-.5)*cardSpan;
  vec2 p=playerUV+offset*vec2(1.,viewAspect)/span;
  float gap=(playerDepth-_unpack(texture(depthMap,_fy(p))).r)*range-offset.y*pitch;
  possible+=a;
  
  float own=step(.7,texture(depthMap,_fy(p)).b);
  hits+=a*own*smoothstep(.045,.13,gap);
 }
 return history_sample(hits,possible);
}
vec4 _main__1(vec2 v,vec4 _fc){
 float hits=0.,possible=0.;
 for(int j=0;j<19;j++)for(int i=0;i<11;i++){
  vec2 st=vec2((float(i)+.5)/11.,(float(j)+.5)/19.);
  vec2 uv=vec2(.13,.125)+st*vec2(.74,.77);
  float a=step(.55,texture(skin,uv).a);
  vec2 offset=(uv-.5)*cardSpan;
  vec2 p=playerUV+offset*vec2(1.,viewAspect)/span;
  float gap=(playerDepth-_unpack(texture(depthMap,_fy(p))).r)*range-offset.y*pitch;
  possible+=a;
  hits+=a*smoothstep(.045,.13,gap);
 }
 return history_sample(hits,possible);
}
void fragment(){
 if(_g(0)){
  COLOR=_main__1(vec2(SCREEN_UV.x,1.-SCREEN_UV.y),vec4(FRAGCOORD.x,_vh-FRAGCOORD.y,FRAGCOORD.zw));
 }
 if(_g(1)){
  COLOR=_main(vec2(SCREEN_UV.x,1.-SCREEN_UV.y),vec4(FRAGCOORD.x,_vh-FRAGCOORD.y,FRAGCOORD.zw));
 }
}
