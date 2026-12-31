shader_type canvas_item;
render_mode blend_disabled;
// 自动生成：air，源自场景线 three.js 后处理，勿手改
uniform float _vh;
uniform sampler2D depthMap : filter_nearest, repeat_disable;
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform sampler2D contacts : filter_linear, repeat_disable;
uniform float tick;
uniform float torch;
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
 float depth=_unpack(texture(depthMap,_fy(v))).r;
 vec4 back=invPV*vec4(v*2.-1.,depth*2.-1.,1.);
 vec3 point=back.xyz/back.w;
 vec3 eye=normalize((invPV*vec4(0.,0.,-1.,0.)).xyz);
 float seed=fract(52.982*fract(dot(floor(_fc.xy),vec2(.06711,.00583))));
 float scatter=0.,gold=0.,fire=0.;
 const int count=12;
 // Start at the visible surface. Integrate lit air in world units
 // so that a right-drag rotation preserves the valley's geography.
 float len=clamp((5.4-point.y)/max(.27,eye.y),6.4,31.);
 float stepLength=len/float(count);
 float temple=(1.-smoothstep(14.,19.,abs(point.x-30.)))*(1.-smoothstep(13.,19.,abs(point.z-22.)));
 float grainfield=texture(grain,point.xz*.0119+vec2(.00084,-.00053)*tick).r;
 for(int i=0;i<count;i++){
   vec3 q=point+eye*(float(i)+.19+.62*seed)*stepLength;
   float lit=sampleVisibility(q,.00036)*texture(contacts,(q.xz-lightDir.xz*q.y/lightDir.y)/64.).b;
   float reach=1.-smoothstep(6.,10.,length(q-point));
   float ember=texture(contacts,q.xz/64.).g;
   fire+=ember*ember*exp(-5.*abs(q.y-2.1))*reach;
   scatter+=lit*exp(-.52*max(0.,q.y))*reach;
   // A thin band of warmed air within the timber volume. The same
   // sun depth as the moving shadows breaks it at the eaves.
   float local=smoothstep(.15,1.52,q.y)*(1.-smoothstep(2.62,4.86,q.y));
   gold+=reach*lit*local*(.58+.58*grainfield);
 }
 return vec4(scatter/float(count),gold/float(count),torch*fire*4.1/float(count),1.);
}

void fragment(){COLOR=_main(vec2(SCREEN_UV.x,1.-SCREEN_UV.y),vec4(FRAGCOORD.x,_vh-FRAGCOORD.y,FRAGCOORD.zw));}
