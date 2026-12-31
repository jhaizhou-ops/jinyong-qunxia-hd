shader_type canvas_item;
render_mode unshaded;
// A local patch in the same diamond projection as Arena. Never sample the framebuffer.
uniform sampler2D materials : filter_nearest, repeat_disable;
uniform vec2 tile;
uniform vec2 flow;
uniform float radius;
uniform float clock;
uniform float amount;
uniform float salt;
uniform int floor_id;
uniform int mode;
float hash(vec2 p){
 vec3 h=fract(p.xyx*vec3(.113,.117,.101));
 h+=dot(h,h.zxy+27.81);
 return fract((h.x+h.y)*h.z);
}
float noise(vec2 p){
 vec2 i=floor(p),u=fract(p);
 u=u*u*(3.-2.*u);
 return mix(mix(hash(i),hash(i+vec2(1,0)),u.x),mix(hash(i+vec2(0,1)),hash(i+1.),u.x),u.y);
}
float field(vec2 p){
 return noise(p)*.53+noise(p*2.18+5.)*.29+noise(p*5.2-3.)*.18;
}
float band(float d,float w){return 1.-smoothstep(w*.08,w,abs(d));}
void fragment(){
 vec2 uv=UV*2.-1.;
 vec2 grid=tile+vec2(uv.y-uv.x,uv.y+uv.x)*(.5*radius);
 vec2 cell=texture(materials,(grid+.5)/64.).rg;
 int kind=int(round(cell.r*255.));
 if(dot(uv,uv)>1.||cell.g>.5||(kind==6)!=(floor_id==6))discard;
 float t=max(clock,0.);
 float fade=1.-smoothstep(40.,91.,t);
 float spread=1.-exp(-t*.069);
 vec2 p=vec2(dot(uv,flow),dot(uv,vec2(-flow.y,flow.x)));
 float d=length(p);
 float granule=noise(uv*154.+salt);
 float n=field(uv*5.+salt);
 float broken=.29*(n-.5)+.095*(granule-.5);
 float reach=1.-smoothstep(.82,1.,d);
 vec3 rgb=vec3(.105,.075,.057);
 float a=0.;
 if(floor_id==6){
  // Leading lip, recessed trough, and a delayed second train.
  float w=d+.02*(n-.5)+.007*sin(32.*uv.x+6.*n);
  float f=w-.87*(1.-exp(-.055*t));
  float back=w-.68*(1.-exp(-.051*max(0.,t-6.)));
  float glint=band(f,.024)+.64*band(back,.017);
  float shadow=band(f+.031,.031)+.45*band(back+.023,.023);
  rgb=mix(vec3(.019,.095,.145),vec3(.79,.974,1.),min(1.,glint*1.7));
  a=(glint+.74*shadow)*(.48+.78*n)*(1.-smoothstep(13.,49.,t));
 }else{
  float along=mode==3?1.72:mode==4?2.7:1.03;
  float stain=length(vec2(p.x-.14,p.y*along))+broken;
  float trace=stain+.22*(field(uv*3.+salt)-.5);
  float s=(1.-smoothstep(.17,.46,trace))*smoothstep(0.,7.,t);
  a=s*(floor_id==1?.43:.25);
  if(floor_id==1){
   rgb=mix(vec3(.10,.17,.25),vec3(.44,.56,.62),n*granule);
   float bank=band(trace-.45,.12)*smoothstep(3.,14.,t)*(.49+.51*n);
   rgb=mix(rgb,vec3(.96,.99,1.),bank);
   a+=bank*.63;
  }
  if(mode==1){
   float front=.53*(1.-exp(-.093*t));
   float theta=atan(p.y,p.x+.00001);
   stain+=.46*(field(uv*3.+salt)-.49)+.079*cos(7.*theta+5.*n)+.04*sin(19.*theta);
   stain+=.18*abs(p.y)-.12*p.x;
   float frost=(1.-smoothstep(front-.12,front+.025,stain))*smoothstep(0.,7.,t);
   float rim=band(stain-front+.04,.095);
   float crystal=field(uv*vec2(14.,24.)+1.04*n);
   vec3 glaze=mix(vec3(.086,.32,.48),vec3(.78,.964,1.),smoothstep(.29,.75,n*.48+crystal*.36+granule*.19));
   rgb=glaze+vec3(.46,.74,.88)*rim*(.4+.6*granule);
   a=frost*(.28+.29*crystal+.37*rim);
  }else if(mode==2){
   float burn=length(vec2(p.x-.1,p.y*1.64))+.44*(n-.5)+.17*(granule-.5)+.115*sin(17.*p.x+3.*n);
   float seam=band(burn-.39,.086)*smoothstep(.33,.79,n+.3*granule);
   rgb=vec3(.092,.069,.054)*(.77+granule)+vec3(2.2,.69,.058)*seam*(.91+.36*sin(.57*t+22.*n))*(1.-smoothstep(20.,64.,t));
   a=(1.-smoothstep(.34,.54,burn))*.81*smoothstep(.0,6.,t);
  }
  a*=fade;
  // Broken, rolling banks of powder lofted along the projected line of force.
  vec2 q=p-vec2(.14*spread,0.);
  float wave=length(q*vec2(.91,1.06))+.18*(n-.5);
  float billow=field(q*6.4/(.64+.59*spread)+salt+vec2(-.034,.014)*t);
  float rim=band(wave+.26*(billow-.52)-spread*.59,.09+.16*spread);
  float air=rim*smoothstep(.25,.73,billow+.11*(granule-.48))*(1.-smoothstep(18.,48.,t))*smoothstep(0.,5.,t);
  vec3 dust=mix(vec3(.52,.361,.23),vec3(1.,.87,.63),billow);
  if(floor_id==1 || mode==1)dust=mix(vec3(.49,.68,.83),vec3(1.22,1.3,1.4),billow);
  if(floor_id==3)dust=mix(vec3(.46,.21,.15),vec3(.98,.73,.47),billow);
  if(floor_id==2 || floor_id==4 || floor_id==5)dust=mix(vec3(.39,.35,.32),vec3(1.16,1.1,.93),billow);
  if(floor_id==0)dust=mix(vec3(.33,.31,.096),vec3(.94,.79,.39),billow);
  if(mode==2)dust=mix(vec3(.18,.126,.11),vec3(.72,.51,.38),billow);
  float speed=length(p*vec2(.87,1.28));
  float streak=field(vec2(speed*4.,p.y*11.)+salt+vec2(-t*.048,0.));
  air*=.43+.63*smoothstep(-.17,.33,p.x)+.21*streak;
  if(mode==4)air*=.18;
  if(mode==3)air*=.48;
  float opacity=min(.87,air*(floor_id==1?1.88:1.33));
  rgb=mix(rgb,dust,opacity/max(.001,opacity+a*(1.-opacity)));
  a=opacity+a*(1.-opacity);
 }
 COLOR=vec4(rgb,clamp(a*amount*reach,0.,1.));
}
