shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;
uniform vec3 ink;
uniform vec3 light_tone;
uniform float intensity;
uniform float age;
uniform float seed;
uniform int mode;
float rnd(vec2 p){
 vec3 q=fract(vec3(p.xyx)*vec3(.1031,.1030,.0973));
 q+=dot(q,q.yzx+33.33);
 return fract((q.x+q.y)*q.z);
}
float n(vec2 p){
 vec2 i=floor(p),f=fract(p);
 f=f*f*(3.-2.*f);
 return mix(mix(rnd(i),rnd(i+vec2(1,0)),f.x),mix(rnd(i+vec2(0,1)),rnd(i+vec2(1,1)),f.x),f.y);
}
float fb(vec2 p){
 mat2 m=mat2(vec2(1.71,1.18),vec2(-1.18,1.71));
 return .51*n(p)+.27*n(m*p)+.14*n(m*m*p)+.08*n(m*m*m*p);
}
float ball(vec2 p,float r){return 1.-smoothstep(r-.011,r+.008,length(p));}
float ellipse(vec2 p,vec2 r){return 1.-smoothstep(.945,1.03,length(p/r));}
void fragment(){
 vec2 p=UV*2.-1.;
 float d=length(p);
 float a=atan(p.y,p.x+.000001);
 float t=age;
 float al=0.;
 vec3 rgb=vec3(0.);
 if(mode==0){
  // Subpixel flare and soft pool.
  rgb=light_tone*(1.21*exp(-d*d*14.)+.34*exp(-d*3.4));
 }else if(mode==1){
  // Pearlescent moving core.
  float turn=a+t*.25-d*1.44;
  float w=fb(vec2(cos(turn),sin(turn))*4.+seed);
  float shell=d-.49+.13*(w-.5);
  float v=exp(-abs(shell)*25.);
  float disc=1.-smoothstep(.24,.53,d+.09*w);
  rgb=light_tone*(disc*.83+v*w*2.2+.52*exp(-3.*d))+vec3(.97,1.,1.)*(disc*disc*1.1+v*max(0.,w-.3));
  al=disc*.32;
 }else if(mode==2){
  // Turbulent flame with entrainment and a taper towards the top.
  vec2 q=vec2(p.x*2.,p.y-.30);
  float w=fb(q*2.+vec2(seed,t*.116));
  float h=fb(q*vec2(4.,2.)+vec2(w*1.9+seed,t*.21));
  float width=.58+.20*p.y;
  float f=1.-length(vec2((p.x+.49*(w-.5))/width,(p.y-.27)*1.27))+.86*(h-.46)+.62*(w-.45);
  al=.88*smoothstep(-.03,.24,f);
  rgb=ink*al+light_tone*(1.3*smoothstep(.05,.66,f)+.32*exp(-3.*d))+vec3(1.,.84,.49)*smoothstep(.58,1.,f);
  rgb+=light_tone*.74*exp(-abs(f)*22.)*smoothstep(.36,.60,w);
 }else if(mode==3){
  // Drifting, opaque-in-parts vapor.
  vec2 q=p*2.+seed+vec2(.014,.042)*t;
  float v=fb(q*1.51);
  float h=fb(q*3.7+vec2(v*3.,t*.03));
  float f=smoothstep(.08,.49,.83-d+.74*(h-.50)+.66*(v-.51));
  al=f*(.36+.61*h);
  rgb=mix(ink,light_tone,smoothstep(.31,.84,.45*v+.55*h-.16*p.y))*al;
 }else if(mode==4){
  // Taiji: complementary fish and eyes revolve around the shared center.
  float r=length(p);
  float v=fb(p*4.+t*.04+seed);
  vec2 z=p+vec2(v-.5)*.048;
  float disc=ball(z,.681);
  float half_light=smoothstep(-.008,.008,z.x);
  vec2 up=z+vec2(0.,.34),down=z-vec2(0.,.34);
  float side=mix(mix(half_light,1.,ball(up,.34)),0.,ball(down,.34));
  side=mix(mix(side,0.,ball(up,.083)),1.,ball(down,.083));
  float trim=exp(-abs(length(z)-.681)*118.);
  al=.96*disc;
  rgb=mix(ink,light_tone,side)*al*(.85+v*.35)+light_tone*(trim+.28*exp(-14.*abs(r-.69)));
  rgb+=light_tone*(.48+.37*sin(3.*a+v*5.))*exp(-abs(r-.77-.07*v)*55.);
 }else if(mode==5){
  // Poison apparition with eye and nasal cavities, tapering jaw.
  vec2 q=p+.13*(fb(p*5.+t*.035)-.5);
  q.x=abs(q.x);
  float skull=max(ellipse(q+vec2(0.,.16),vec2(.55,.56)),ellipse(q-vec2(0.,.26),vec2(.36,.38)));
  float hole=ellipse(q-vec2(.223,.04-q.x*.2),vec2(.16,.147))+ellipse(q-vec2(.0,.213),vec2(.074,.09));
  float teeth=step(.33,q.y)*step(.90,cos(q.x*38.));
  al=skull*(1.-min(1.,hole+teeth))*.82;
  rgb=light_tone*al;
 }else if(mode==6){
  vec2 q=p;
  q.y+=.28*sqrt(abs(q.x));
  float heart=1.-smoothstep(.59,.625,length(vec2(q.x,q.y*.93)));
  al=heart*.92;
  rgb=ink*al+light_tone*(exp(-20.*abs(length(q)-.59))+heart*exp(-6.*length(q+vec2(.21,.22))));
 }else if(mode==7){
  // Longitudinal light strands.
  float v=fb(vec2(p.x*8.,p.y*1.7+t*.18)+seed);
  float shaft=exp(-abs(p.x)*5.)*(.23+v*1.3);
  float edge=exp(-abs(abs(p.x)-.24-.10*v)*80.);
  rgb=(light_tone*shaft+light_tone*edge*.53+vec3(.94,.97,1.)*pow(shaft,3.))*(1.-p.y*p.y);
 }else if(mode==8){
  float r=d+.067*(fb(p*4.+t*.04+seed)-.5);
  float turn=a+sin(d*2.3);
  float v=fb(vec2(cos(turn),sin(turn))*7.+t*.08);
  rgb=light_tone*(exp(-abs(r-.68)*14.)*.44+exp(-abs(r-.63-.09*v)*90.)*.91)*smoothstep(.26,.67,v);
 }else if(mode==9){
  // The wave front propagates through loose fibres; the scatter travels outwards behind it.
  vec2 h=vec2(p.x*1.5,p.y);
  vec2 q=h*vec2(2.6,3.4)+vec2(-age*.055,age*.02)+seed;
  float u=fb(q*1.7),v=fb(q*3.2+u);
  float crease=abs(p.x-.22*(u-.5)+p.y*p.y*.57);
  float edge=exp(-12.*crease)*(1.-abs(p.y));
  float thread=exp(-125.*abs(crease-.065*v));
  rgb=light_tone*(.67*edge+thread*v*1.3)*smoothstep(.16,.58,u)+vec3(.68,.75,.75)*thread*edge;
 }else if(mode==10){
  // Ragged cone of smoke, repeatedly fed from below.
  vec2 q=vec2(p.x*1.7,p.y*.86)+vec2(seed,t*.081);
  float u=fb(q*2.5),v=fb(q*4.+vec2(2.*u,.21*t));
  float swell=.9-length(p*vec2(1.14,1.))+.84*(u-.5)+.52*(v-.5);
  al=.64*smoothstep(.15,.65,swell);
  rgb=mix(ink,light_tone,.58*u+.22*v)*al+light_tone*exp(-abs(swell-.42)*19.)*v*v*.35;
 }else if(mode==11){
  // Layers of wind-torn ink rising out of the contact point.
  vec2 q=vec2(p.x*1.9,p.y+.19*sin(p.x*4.)+t*.092);
  float u=fb(q*2.+seed),v=fb(q*3.8+u*2.+vec2(0.,t*.12));
  float k=.76-d+.63*(u-.5)+.64*(v-.5);
  al=.76*smoothstep(.08,.44,k);
  rgb=mix(ink,light_tone,.38*v)*al+light_tone*exp(-abs(k-.3)*33.)*smoothstep(.33,.75,u)*.61;
 }else if(mode==12){
  // Whitewater follows the local normal and fragments into foam.
  vec2 q=p*vec2(2.65,1.45)+vec2(seed,age*.104);
  float u=fb(q*2.4),v=fb(q*5.1+u*1.65+vec2(.03,.11)*t);
  float k=.56-d+.84*(u-.33)+.5*(v-.42);
  al=.65*smoothstep(.04,.43,k);
  rgb=mix(ink,light_tone,u*.89)*al+vec3(.72,.87,.96)*exp(-abs(k-.23)*19.)*smoothstep(.19,.67,v);
 }else if(mode==13){
  // Narrow turbulent jet, rooted at x=-1, flowing into x=+1.
  vec2 q=p*vec2(1.5,3.2)-vec2(t*.175,seed);
  float u=fb(q*1.8),v=fb(q*3.7+u*2.);
  float strand=abs(p.y+.73*(u-.5)+.23*(v-.5));
  float fil=exp(-abs(strand-.18*u)*48.);
  al=.44*(1.-smoothstep(.02,.28,strand));
  rgb=light_tone*(fil*.63+.46*exp(-strand*6.))*smoothstep(.12,.7,u)+al*ink;
 }else if(mode==14){
  // Interference in two opposed streams, never rotate a self-contained disc.
  vec2 q=p+vec2(.048,.057)*(fb(p*4.+seed+t*.035)-.5);
  float amp=.6*q.x*sin(q.y*5.)+.1*sin(t*.14);
  float c=length(q)+amp*.29;
  float stream=fb(q*4.+vec2(t*.072,t*.021));
  float surf=exp(-abs(c-.61+.08*stream)*29.);
  rgb=light_tone*surf*(.1+.84*stream);

 }else if(mode==15){
  // Tapered, pressure-driven combustion. Turbulence and tongues travel up from a connected base.
  float height=clamp(.57-.64*p.y,0.,1.);
  vec2 q=vec2(p.x*3.05,p.y*1.44+t*.186);
  float swirl=fb(q*.86+seed);
  float detail=fb(q*1.8+vec2(2.*swirl+seed,t*.107));
  float x=p.x+(swirl-.5)*(.19+.62*height);
  float tongues=fb(q*vec2(3.,1.4)+detail*2.7);
  float edge=abs(x)+.41*height-.65-(tongues-.5)*.38;
  float flame=min(-edge,.85+p.y-.94*(1.-detail)+.48*swirl);
  flame=min(flame,.73-p.y+.23*(swirl-.5));
  float hot=clamp(2.28*flame+.29*detail-.2*height,0.,1.);
  al=.85*smoothstep(-.06,.14,flame);
  rgb=mix(ink,light_tone,hot)*al+light_tone*hot*.5+vec3(1.,.84,.48)*pow(hot,4.);
  rgb+=vec3(.93,.21,.025)*exp(-abs(flame)*24.)*smoothstep(.3,.73,tongues);
 }else{
  float v=fb(p*8.+t*.026+seed);
  al=smoothstep(.18,.62,.89-d+.73*(v-.5));
  rgb=mix(ink,light_tone,v*v)*al;
 }
 float f=(1.-smoothstep(.81,.997,d))*intensity;
 COLOR=vec4(rgb*f,clamp(al*f,0.,1.));
}
