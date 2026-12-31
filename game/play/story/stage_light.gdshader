shader_type canvas_item;
render_mode unshaded;
uniform sampler2D scene_plate:filter_linear,repeat_disable;
uniform vec2 at;
uniform float unit;
uniform int mode;
uniform float phase;
uniform float beat;
uniform float power;
uniform float impact;
float hash(vec2 x){return fract(sin(dot(x,vec2(73.9,591.4)))*43568.17);}
float mist(vec2 x){
 vec2 c=floor(x),f=fract(x);
 f=f*f*(3.-2.*f);
 return mix(mix(hash(c),hash(c+vec2(1,0)),f.x),mix(hash(c+vec2(0,1)),hash(c+1.),f.x),f.y);
}
void fragment(){
 vec2 px=SCREEN_PIXEL_SIZE*max(unit,1.);
 vec2 q=(UV-at)/px;
 float r=length(q);
 float t=phase;
 vec2 uv=UV;
 vec3 glow=vec3(0.);
 float veil=0.;
 if(mode==1){
  // An unbroken current from the master's hands to the student's spine.
  float breath=sin(t*9.42);
  float sweep=smoothstep(.08,.82,t);
  vec2 core=q-vec2(.32-.77*sweep,-.16+.36*sweep);
  float halo=exp(-dot(core,core)*2.8);
  float s=0.;
  for(int i=0;i<3;i++){
   float j=float(i);
   float x=q.x+.14;
   float path=.06-.25*x+(.12+.18*j)*sin(x*3.9+7.*t+j*1.7);
   float e=(q.y-path)*17.;
   s+=exp(-e*e)*exp(-1.44*x*x)*(.54+.44*cos(x*7.+t*15.+j));
  }
  float smoke=mist(q*3.+vec2(4.*t,2.*t));
  vec3 tone=mix(vec3(.24,.82,.83),vec3(1.,.68,.24),sweep);
  glow=tone*(halo*(.24+impact*.52)+s*.51+exp(-r*r)*smoke*.22)*power;
  uv+=px*core*halo*.047*impact*breath;
  veil=.30*power;
 }else if(mode==4){
  vec2 w=q*vec2(1.,1.75);
  float d=length(w);
  float crest=(d-.18-1.46*t+.105*mist(8.*w+t))/.12;
  float swell=crest*exp(-crest*crest)*impact;
  uv+=px*(w/(.03+d))*.18*swell;
  glow=vec3(.46,.79,.86)*max(0.,swell)*mist(w*9.+t)*1.8;
 }else if(mode==8 || mode==9 || mode==10 || mode==11){
  bool dust=mode==11;
  float y=-q.y;
  float range=mode==10?2.2:(dust?.42:1.04);
  float width=dust?.8:(mode==8?.39:.27);
  float w=(q.x+.13*sin(y*5.-9.*t)*y)/(width+.23*max(y,0.));
  float v=mist(vec2(q.x*5.,y*3.-t*7.));
  float smoke=exp(-w*w)*smoothstep(-.18,.1,y)*(1.-smoothstep(.12,range,y));
  smoke*=v*.8+.44*mist(q*10.+t*6.);
  vec3 tone=dust?vec3(.76,.49,.25):(mode==8?vec3(.94,.89,.78):vec3(.33,.84,.91));
  uv.x+=px.x*smoke*.052*(v-.4)*power;
  glow=tone*smoke*(dust?.47*impact:.51*power);
  if(!dust)glow+=vec3(1.,.57,.18)*exp(-dot(q,q)*4.)*impact*.35;
 }else if(mode==6 || mode==5 || mode==3 || mode==2){
  float line=q.y+q.x*(mode==6?.46:-.51);
  float edge=exp(-line*line*660.-q.x*q.x*(mode==5?18.:1.6));
  float ray=exp(-dot(q,q)*6.);
  vec3 tone=mode==6?vec3(.68,.84,.96):vec3(1.,.68,.23);
  if(mode==2 || mode==3){
   uv+=px*q*exp(-r*r)*impact*.077;
   glow=tone*ray*impact*(mode==3?.93:.41);
  }else{
   glow=tone*(ray*.78+edge*1.55)*impact;
  }
  if(mode==6)veil=power*.47;
 }
 vec3 c=texture(scene_plate,uv).rgb;
 vec2 screen=(UV-.5)*vec2(1.19,1.);
 float rim=smoothstep(.24,.78,length(screen));
 c*=1.-rim*(veil+.28*power);
 if(mode==6)c=mix(c,vec3(dot(c,vec3(.27,.64,.09)))*vec3(.8,.9,.99),.53*power);
 c+=glow*(1.-c*.67);
 COLOR=vec4(c,1.);
}
