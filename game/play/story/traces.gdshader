shader_type canvas_item;
render_mode unshaded;
// A small transparent patch around the event in scene coordinates. No backbuffer pass.
uniform sampler2D scene_plate: filter_linear,repeat_disable;
uniform float moment;
uniform float seed;
uniform int effect;
float hash1(float n){return fract(sin(n*41.35+1.77)*4321.34);}
float noise(vec2 x){
 vec2 cell=floor(x),p=fract(x);
 p=p*p*(3.-2.*p);
 float h=dot(cell,vec2(1.,57.));
 return mix(mix(hash1(h),hash1(h+1.),p.x),mix(hash1(h+57.),hash1(h+58.),p.x),p.y);
}
void fragment(){
 vec2 p=(UV-.5)*2.;
 float t=moment;
 float fade=smoothstep(0.,.15,t)*(1.-smoothstep(.46,1.,t));
 vec3 c=vec3(0.);
 float alpha=0.;
 if(effect==1){
  // Brief reflected light rising off the vessel, with no solid ring.
  float height=-p.y;
  float plume=0.;
  for(int i=0;i<3;i++){
   float j=float(i);
   float z=height+.045*j;
   float sway=sin(8.*z-3.4*t+j*2.1)*(.021+.046*z);
   float k=(p.x+sway+.055*(j-1.))/(.046+.102*max(0.,z));
   plume+=exp(-k*k)*smoothstep(-.10,.08,z)*(1.-smoothstep(.11+.43*t,.28+.57*t,z));
  }
  float falloff=dot(p,p);
  float glow=exp(-falloff*25.);
  c=mix(vec3(.50,.86,.84),vec3(1.,.81,.43),glow);
  alpha=(plume*.19+glow*.42)*(.54+.62*noise(p*13.-vec2(0.,-t*3.)));
 }else if(effect==2){
  // A local surge at the crocodile, then rain falling back into the pond.
  vec2 q=p*vec2(.94,1.97);
  float rough=(noise(q*7.3+seed)-.5)*.105+(noise(q*18.-t)-.5)*.038;
  float d=length(q)+rough;
  float front=d-.052-.68*t;
  float k=front/(.055+t*.044);
  float water=k*exp(-k*k);
  vec2 bend=q/(length(q)+.01);
  vec2 duv=SCREEN_PIXEL_SIZE*bend*(water*16.+noise(q*8.+t)*3.)*(1.-smoothstep(.34,.85,d));
  vec3 base=texture(scene_plate,SCREEN_UV+duv).rgb;
  float chisel=smoothstep(.28,.78,noise(q*13.+t));
  c=base+vec3(.50,.70,.73)*water*(.08+.54*chisel);
  alpha=(1.-smoothstep(.4,.83,d))*.95;
 }else{
  // Uneven fine dust from one point of impact; no universal white spray.
  vec2 q=p-vec2(.106*t,-.053*t);
  q/=vec2(.14+.49*t,.052+.16*t);
  float grain=noise(q*2.+vec2(seed,t));
  float fog=exp(-dot(q,q)*1.6)*smoothstep(.18,.72,grain+.18*noise(q*5.));
  c=mix(vec3(.39,.245,.098),vec3(.91,.75,.51),grain);
  alpha=fog*(effect==3?.63:.33);
 }
 COLOR=vec4(c,clamp(alpha*fade,0.,1.));
}
