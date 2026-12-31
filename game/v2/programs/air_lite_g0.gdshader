shader_type canvas_item;
render_mode blend_disabled;
uniform float _vh;
uniform sampler2D depthMap:filter_nearest,repeat_disable;
uniform sampler2D grain:filter_linear_mipmap,repeat_enable;
uniform float tick;
uniform mat4 invPV;
uniform mat4 shadowMatrix;
uniform sampler2D sunMap:filter_nearest,repeat_disable;
uniform vec3 lightDir;
uniform float shadowRes;
uniform sampler2D contacts:filter_linear,repeat_disable;
uniform float valley;
uniform float torch;
uniform sampler2D lightField:filter_linear,repeat_disable;
uniform int _gb[16];
uniform sampler2D _kmap : filter_nearest, repeat_disable;
bool _g(int i){return ((_gb[i>>5]>>(i&31))&1)!=0;}
uniform sampler2D _kc : filter_nearest, repeat_disable;
float _K(int i){return texelFetch(_kc,ivec2(i&1023,i>>10),0).r;}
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
 float scatter=0.,gold=0.;
 const int count=12;
 
 
 float len=clamp((5.4-point.y)/max(.27,eye.y),6.4,31.);
 float stepLength=len/float(count);
 float temple=(1.-smoothstep(14.,19.,abs(point.x-30.)))*(1.-smoothstep(13.,19.,abs(point.z-22.)));
 float grainfield=texture(grain,point.xz*.0119+vec2(.00084,-.00053)*tick).r;
 for(int i=0;i<count;i++){
   vec3 q=point+eye*(float(i)+.19+.62*seed)*stepLength;
   float lit=sampleVisibility(q,.00036);
   float reach=1.-smoothstep(6.,10.,length(q-point));
   scatter+=lit*exp(-.52*max(0.,q.y))*reach;
   
   
   float local=smoothstep(.15,1.52,q.y)*(1.-smoothstep(2.62,4.86,q.y));
   gold+=reach*lit*local*temple*(.58+.58*grainfield);
 }
 return vec4(scatter/float(count),gold/float(count),0.,1.);
}
vec4 _main__1(vec2 v,vec4 _fc){
 float depth=_unpack(texture(depthMap,_fy(v))).r;
 vec4 back=invPV*vec4(v*2.-1.,depth*2.-1.,1.);
 vec3 point=back.xyz/back.w;
 vec3 eye=normalize((invPV*vec4(0.,0.,-1.,0.)).xyz);
 float seed=fract(52.982*fract(dot(floor(_fc.xy),vec2(.06711,.00583))));
 float scatter=0.,gold=0.,fire=0.;
 const int count=12;
 
 
 float len=clamp((5.4-point.y)/max(.27,eye.y),6.4,31.);
 float stepLength=len/float(count);
 float temple=(1.-smoothstep(14.,19.,abs(point.x-30.)))*(1.-smoothstep(13.,19.,abs(point.z-22.)));
 float grainfield=texture(grain,point.xz*.0119+vec2(.00084,-.00053)*tick).r;
 for(int i=0;i<count;i++){
   vec3 q=point+eye*(float(i)+.19+.62*seed)*stepLength;
   vec2 at=q.xz-lightDir.xz*q.y/lightDir.y;
   float lit=sampleVisibility(q,.00036)*mix(texture(contacts,at/64.).g,1.,valley);
   float reach=1.-smoothstep(6.,10.,length(q-point));
   float ember=0.;
   fire+=ember*ember*exp(-5.*abs(q.y-2.1))*reach;
   scatter+=lit*exp(-.52*max(0.,q.y))*reach;
   
   
   float local=smoothstep(.15,1.52,q.y)*(1.-smoothstep(2.62,4.86,q.y));
   gold+=reach*lit*local*(.32+.392*grainfield);
 }
 return vec4(scatter/float(count),gold/float(count),0.,1.);
}
vec4 _main__2(vec2 v,vec4 _fc){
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
float pcf__1(vec3 p,vec3 n){
 vec3 s=(shadowMatrix*vec4(p+n*.018,1.)).xyz*.5+.5;
 if(max(abs(s.x-.5),abs(s.y-.5))>.497)return 1.;
 float z=s.z-.00036-(1.-abs(dot(lightDir,n)))*.00036;
 vec2 dx=vec2(1./shadowRes,0.);
 vec2 q=vec2(.59)/shadowRes;
 return .25*(step(z,_unpack(texture(sunMap,_fy(s.xy+q))).r)+step(z,_unpack(texture(sunMap,_fy(s.xy-q))).r)+step(z,_unpack(texture(sunMap,_fy(s.xy+vec2(-q.x,q.y)))).r)+step(z,_unpack(texture(sunMap,_fy(s.xy+vec2(q.x,-q.y)))).r));
}
vec4 _main__3(vec2 v,vec4 _fc){
 float depth=_unpack(texture(depthMap,_fy(v))).r;
 vec4 back=invPV*vec4(v*2.-1.,depth*2.-1.,1.);
 vec3 point=back.xyz/back.w;
 vec3 eye=normalize((invPV*vec4(0.,0.,-1.,0.)).xyz);
 float seed=fract(52.982*fract(dot(floor(_fc.xy),vec2(.06711,.00583))));
 float scatter=0.,gold=0.;
 const int count=6;
 
 
 float len=clamp((5.4-point.y)/max(.27,eye.y),6.4,31.);
 float stepLength=len/float(count);
 float temple=(1.-smoothstep(14.,19.,abs(point.x-30.)))*(1.-smoothstep(13.,19.,abs(point.z-22.)));
 float grainfield=texture(grain,point.xz*.0119+vec2(.00084,-.00053)*tick).r;
 for(int i=0;i<count;i++){
   vec3 q=point+eye*(float(i)+.19+.62*seed)*stepLength;
   float lit=sampleVisibility(q,.00036);
   float reach=1.-smoothstep(6.,10.,length(q-point));
   scatter+=lit*exp(-.52*max(0.,q.y))*reach;
   
   
   float local=smoothstep(.15,1.52,q.y)*(1.-smoothstep(2.62,4.86,q.y));
   gold+=reach*lit*local*temple*(.58+.58*grainfield);
 }
 return vec4(scatter/float(count),gold/float(count),0.,1.);
}
vec4 _main__4(vec2 v,vec4 _fc){
 float depth=_unpack(texture(depthMap,_fy(v))).r;
 vec4 back=invPV*vec4(v*2.-1.,depth*2.-1.,1.);
 vec3 point=back.xyz/back.w;
 vec3 eye=normalize((invPV*vec4(0.,0.,-1.,0.)).xyz);
 float seed=fract(52.982*fract(dot(floor(_fc.xy),vec2(.06711,.00583))));
 float scatter=0.,gold=0.,fire=0.;
 const int count=6;
 
 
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
   
   
   float local=smoothstep(.15,1.52,q.y)*(1.-smoothstep(2.62,4.86,q.y));
   gold+=reach*lit*local*(.58+.58*grainfield);
 }
 return vec4(scatter/float(count),gold/float(count),torch*fire*4.1/float(count),1.);
}
vec4 _main__5(vec2 v,vec4 _fc){
 float depth=_unpack(texture(depthMap,_fy(v))).r;
 vec4 back=invPV*vec4(v*2.-1.,depth*2.-1.,1.);
 vec3 point=back.xyz/back.w;
 vec3 eye=normalize((invPV*vec4(0.,0.,-1.,0.)).xyz);
 float seed=fract(52.982*fract(dot(floor(_fc.xy),vec2(.06711,.00583))));
 float scatter=0.,gold=0.,fire=0.;
 const int count=12;
 
 
 float len=clamp((5.4-point.y)/max(.27,eye.y),6.4,31.);
 float stepLength=len/float(count);
 float temple=(1.-smoothstep(14.,19.,abs(point.x-30.)))*(1.-smoothstep(13.,19.,abs(point.z-22.)));
 float grainfield=texture(grain,point.xz*.0119+vec2(.00084,-.00053)*tick).r;
 for(int i=0;i<count;i++){
   vec3 q=point+eye*(float(i)+.19+.62*seed)*stepLength;
   float lit=sampleVisibility(q,.00036);
   float reach=1.-smoothstep(6.,10.,length(q-point));
   float ember=0.;
   fire+=ember*ember*exp(-5.*abs(q.y-2.1))*reach;
   scatter+=lit*exp(-.52*max(0.,q.y))*reach;
   
   
   float local=smoothstep(.15,1.52,q.y)*(1.-smoothstep(2.62,4.86,q.y));
   gold+=reach*lit*local*(.32+.392*grainfield);
 }
 return vec4(scatter/float(count),gold/float(count),0.,1.);
}
vec4 _main__6(vec2 v,vec4 _fc){
 float depth=_unpack(texture(depthMap,_fy(v))).r;
 vec3 p=(invPV*vec4(v*2.-1.,depth*2.-1.,1.)).xyz;
 vec3 eye=normalize((invPV*vec4(0.,0.,-1.,0.)).xyz);
 float seed=.46;
 const int N=7;
 float cold=0.,warm=0.;
 for(int i=0;i<N;i++){
  vec3 q=p+eye*((float(i)+seed)*6.75/float(N));
  float h=q.y+.18144;
  vec2 point=q.xz-lightDir.xz*h/lightDir.y;
  float lit=sampleVisibility(q,.00038);
  vec2 a=texture(grain,point*.129+vec2(tick*.00095,.012)).ra;
  float window=texture(lightField,point/64.).g;
  float ray=smoothstep(.08,.88,.59*a.x+.41*a.y);
  float f=1.-smoothstep(2.63,5.56,h);
  float slices=smoothstep(.169,.68,texture(grain,point*.061+.004*vec2(sin(.1*tick),0.)).a);
  float shafts=smoothstep(.46,.75,texture(grain,point*.046+vec2(.151,.831)).r);
  float fissure=smoothstep(.27,.76,texture(grain,point*vec2(.111,.042)+.026*a).a);
  float focus=1.-smoothstep(1.3,4.98,distance(point,vec2(18.82,21.41)));
  cold+=f*(.693+fissure*.566+focus*.194)*(.17+.83*lit)*window*window*(.19+ray*1.28)*(.26+1.29*slices+.29*shafts);
  warm+=pow(texture(lightField,q.xz/64.).b,4.)*exp(-abs(h-.66)*2.1);
 }
 float envelope=smoothstep(.032,.612,texture(lightField,p.xz/64.).a);
 float wall=smoothstep(-.12,1.12,p.y);
 return vec4(cold*(.228+.772*max(wall,envelope)),warm,0.,float(N))/float(N);
}
vec4 _main__7(vec2 v,vec4 _fc){
 float depth=_unpack(texture(depthMap,_fy(v))).r;
 vec3 p=(invPV*vec4(v*2.-1.,depth*2.-1.,1.)).xyz;
 vec3 eye=normalize((invPV*vec4(0.,0.,-1.,0.)).xyz);
 float seed=.46;
 const int N=7;
 float cold=0.,warm=0.;
 for(int i=0;i<N;i++){
  vec3 q=p+eye*((float(i)+seed)*6.75/float(N));
  float h=q.y+.18144;
  vec2 point=q.xz-lightDir.xz*h/lightDir.y;
  float lit=sampleVisibility(q,.00038);
  vec2 a=texture(grain,point*.129+vec2(tick*.00095,.012)).ra;
  float window=texture(lightField,point/64.).g;
  float ray=smoothstep(.08,.88,.59*a.x+.41*a.y);
  float f=1.-smoothstep(2.63,5.56,h);
  float slices=smoothstep(.169,.68,texture(grain,point*.061+.004*vec2(sin(.1*tick),0.)).a);
  float shafts=smoothstep(.46,.75,texture(grain,point*.046+vec2(.151,.831)).r);
  float fissure=smoothstep(.27,.76,texture(grain,point*vec2(.111,.042)+.026*a).a);
  float focus=1.-smoothstep(1.3,4.98,distance(point,vec2(22.46,27.57)));
  cold+=f*(.693+fissure*.566+focus*.194)*(.17+.83*lit)*window*window*(.19+ray*1.28)*(.26+1.29*slices+.29*shafts);
  warm+=pow(texture(lightField,q.xz/64.).b,4.)*exp(-abs(h-.66)*2.1);
 }
 float envelope=smoothstep(.032,.612,texture(lightField,p.xz/64.).a);
 float wall=smoothstep(-.12,1.12,p.y);
 return vec4(cold*(.228+.772*max(wall,envelope)),warm,0.,float(N))/float(N);
}
vec4 _main__8(vec2 v,vec4 _fc){
 float depth=_unpack(texture(depthMap,_fy(v))).r;
 vec4 back=invPV*vec4(v*2.-1.,depth*2.-1.,1.);
 vec3 point=back.xyz/back.w;
 vec3 eye=normalize((invPV*vec4(0.,0.,-1.,0.)).xyz);
 float seed=fract(52.982*fract(dot(floor(_fc.xy),vec2(.06711,.00583))));
 float scatter=0.,gold=0.;
 const int count=6;
 
 
 float len=clamp((5.4-point.y)/max(.27,eye.y),6.4,31.);
 float stepLength=len/float(count);
 float clearing=1.-smoothstep(9.,24.,distance(point.xz,vec2(24.,30.)));
 float grainfield=texture(grain,point.xz*.0119+vec2(.00084,-.00053)*tick).r;
 for(int i=0;i<count;i++){
   vec3 q=point+eye*(float(i)+.19+.62*seed)*stepLength;
   float lit=sampleVisibility(q,.00036);
   float reach=1.-smoothstep(6.,10.,length(q-point));
   scatter+=lit*exp(-.52*max(0.,q.y))*reach;
   
   
   float local=smoothstep(.15,1.52,q.y)*(1.-smoothstep(2.62,4.86,q.y));
   gold+=reach*lit*local*clearing*(.58+.58*grainfield);
 }
 return vec4(scatter/float(count),gold/float(count),0.,1.);
}
vec4 _main__9(vec2 v,vec4 _fc){
 float depth=_unpack(texture(depthMap,_fy(v))).r;
 vec3 point=(invPV*vec4(v*2.-1.,depth*2.-1.,1.)).xyz;
 vec3 eye=normalize((invPV*vec4(0.,0.,-1.,0.)).xyz);
 
 
 float seed=fract(52.982*fract(dot(floor(_fc.xy),vec2(.06711,.00583))));
 float strength=0.;
 const int count=6;
 for(int i=0;i<count;i++){
   vec3 q=point+eye*(float(i)+seed)*(7.5/float(count));
   strength+=sampleVisibility(q,.0004)*exp(-.59*max(q.y,0.));
 }
 return vec4(strength/float(count),0.,0.,1.);
}
void fragment(){
 if(_g(0)){
  COLOR=_main__9(vec2(SCREEN_UV.x,1.-SCREEN_UV.y),vec4(FRAGCOORD.x,_vh-FRAGCOORD.y,FRAGCOORD.zw));
 }
 if(_g(1)){
  COLOR=_main__8(vec2(SCREEN_UV.x,1.-SCREEN_UV.y),vec4(FRAGCOORD.x,_vh-FRAGCOORD.y,FRAGCOORD.zw));
 }
 if(_g(2)){
  COLOR=_main__7(vec2(SCREEN_UV.x,1.-SCREEN_UV.y),vec4(FRAGCOORD.x,_vh-FRAGCOORD.y,FRAGCOORD.zw));
 }
 if(_g(3)){
  COLOR=_main__6(vec2(SCREEN_UV.x,1.-SCREEN_UV.y),vec4(FRAGCOORD.x,_vh-FRAGCOORD.y,FRAGCOORD.zw));
 }
 if(_g(4)){
  COLOR=_main__5(vec2(SCREEN_UV.x,1.-SCREEN_UV.y),vec4(FRAGCOORD.x,_vh-FRAGCOORD.y,FRAGCOORD.zw));
 }
 if(_g(5)){
  COLOR=_main__4(vec2(SCREEN_UV.x,1.-SCREEN_UV.y),vec4(FRAGCOORD.x,_vh-FRAGCOORD.y,FRAGCOORD.zw));
 }
 if(_g(6)){
  COLOR=_main__3(vec2(SCREEN_UV.x,1.-SCREEN_UV.y),vec4(FRAGCOORD.x,_vh-FRAGCOORD.y,FRAGCOORD.zw));
 }
 if(_g(7)){
  COLOR=_main__2(vec2(SCREEN_UV.x,1.-SCREEN_UV.y),vec4(FRAGCOORD.x,_vh-FRAGCOORD.y,FRAGCOORD.zw));
 }
 if(_g(8)){
  COLOR=_main__1(vec2(SCREEN_UV.x,1.-SCREEN_UV.y),vec4(FRAGCOORD.x,_vh-FRAGCOORD.y,FRAGCOORD.zw));
 }
 if(_g(9)){
  COLOR=_main(vec2(SCREEN_UV.x,1.-SCREEN_UV.y),vec4(FRAGCOORD.x,_vh-FRAGCOORD.y,FRAGCOORD.zw));
 }
}
