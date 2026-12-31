shader_type canvas_item;
render_mode unshaded;
uniform vec2 lamp;
uniform vec3 hue;
uniform float power;
uniform float dim;
uniform float hit;
uniform bool lawn;
uniform vec2 center;
uniform float flash;
varying vec2 world;
void vertex(){
 world=vec2(540.,441.)+VERTEX*1.84;
}
void fragment(){
 vec4 src=texture(TEXTURE,UV);
 vec2 q=world-lamp;
 float d=length(q);
 vec3 hot=hue;
 vec3 ice=vec3(.36,.68,.91);
 vec3 c=src.rgb;
 float l=dot(c,vec3(.27,.62,.11));
 if(lawn){
  float depth=1.-smoothstep(40.,230.,world.y)+smoothstep(730.,940.,world.y);
  vec2 s=TEXTURE_PIXEL_SIZE*(.65+depth*1.4);
  vec3 blur=(texture(TEXTURE,UV+s).rgb+texture(TEXTURE,UV-s).rgb+
   texture(TEXTURE,UV+vec2(s.x,-s.y)).rgb+texture(TEXTURE,UV-vec2(s.x,-s.y)).rgb)*.25;
  c=mix(c,blur,.45+.50*depth);
  l=dot(c,vec3(.27,.62,.11));
  vec2 g=(world-center)*vec2(1.,1.45);
  float spot=exp(-dot(g,g)*.000004);
  vec3 ambient=mix(vec3(.19,.40,.48),vec3(.44,.63,.64),spot);
  vec3 grade=mix(vec3(l),c,.55)*ambient+vec3(.005,.035,.066);
  grade+=max(c.r-c.g,0.)*vec3(.78,.21,.01);
  vec2 dist=(world-(lamp+vec2(0.,165.)))*vec2(.76,1.34);
  float pool=exp(-length(dist)*.0058);
  c=grade*(1.-.47*dim)+power*(.5+c*1.4)*hot*pool*.44;
  c*=1.-.23*depth;
 }else{
  vec2 tx=TEXTURE_PIXEL_SIZE*2.5;
  float a=texture(TEXTURE,UV+vec2(tx.x,0.)).a;
  float b=texture(TEXTURE,UV-vec2(tx.x,0.)).a;
  float e=texture(TEXTURE,UV+vec2(0.,tx.y)).a;
  float f=texture(TEXTURE,UV-vec2(0.,tx.y)).a;
  vec2 normal=vec2(b-a,f-e);
  float rim=clamp(dot(normal,-q/(d+.01)),0.,1.);
  float lit=power*exp(-d*.0074);
  c=c*vec3(.89,.96,1.05)*(1.-.25*dim)+ice*(.025+.22*max(0.,dot(normal,vec2(-.7,-.7))));
  c+=lit*(hot*(.084+.72*l)+vec3(1.,.72,.32)*rim*1.8);
  c=mix(c,vec3(1.,.89,.65),hit*.46);
  if(src.a<.45 && hit>.01){
   c=vec3(.10,.033,.02);
   src.a=max(src.a,max(max(a,b),max(e,f))*hit*.95);
  }
 }
 COLOR=vec4(c+flash*vec3(1.,.79,.49),src.a);
}
