shader_type canvas_item;
render_mode blend_disabled;
// 自动生成：air，源自场景线 three.js 后处理，勿手改
uniform float _vh;
uniform sampler2D depthMap : filter_nearest, repeat_disable;
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform sampler2D contacts : filter_linear, repeat_disable;
uniform float tick;
uniform mat4 invPV;
uniform mat4 shadowMatrix;
uniform sampler2D sunMap : filter_nearest, repeat_disable;
uniform vec3 lightDir;
uniform float shadowRes;

vec2 _fy(vec2 uv){return vec2(uv.x,1.-uv.y);}
vec4 _unpack(vec4 t){return vec4(t.r+t.g*(1./256.));}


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

vec4 _main(vec2 v,vec4 _fc){
 vec4 back=invPV*vec4(v*2.-1.,_unpack(texture(depthMap,_fy(v))).r*2.-1.,1.);
 vec3 p=back.xyz/back.w;
 vec3 eye=normalize((invPV*vec4(0.,0.,-1.,0.)).xyz);
 vec2 color=vec2(0.);
 for(int i=0;i<6;i++){
  vec3 q=p+eye*(.241+.571*float(i));
  vec4 f=texture(contacts,q.xz/64.);
  float lane=texture(grain,(q.xz-q.y*lightDir.xz)*.101+tick*.001).r;
  color+=f.gb*f.a*smoothstep(.325,.826,lane)*(.021+.137*sampleVisibility(q,.00042));
 }
 return vec4(color,0.,1.);
}

void fragment(){COLOR=_main(vec2(SCREEN_UV.x,1.-SCREEN_UV.y),vec4(FRAGCOORD.x,_vh-FRAGCOORD.y,FRAGCOORD.zw));}
