shader_type canvas_item;
render_mode blend_add, unshaded;
uniform float age;
uniform float seed;
uniform float strength;
uniform int kind;

float hash(vec2 p){
 vec3 q=fract(vec3(p.xyx)*vec3(.1031,.1030,.0973));
 q+=dot(q,q.yzx+33.33);
 return fract((q.x+q.y)*q.z);
}
float n(vec2 p){
 vec2 i=floor(p), f=fract(p);
 f=f*f*(3.-2.*f);
 return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+vec2(1,1)),f.x),f.y);
}
float fb(vec2 p){
 mat2 m=mat2(vec2(1.71,1.18),vec2(-1.18,1.71));
 return .52*n(p)+.27*n(m*p)+.14*n(m*m*p)+.07*n(m*m*m*p);
}
vec3 gold(float e){
 return vec3(e*1.55,e*(.49+.39*smoothstep(.05,.88,e)),e*(.08+.65*smoothstep(.34,1.3,e)));
}
vec3 pearl(vec2 p,float t){
 // Off-centre whorls move over a curved surface, faster near the edge.
 float d=length(p);
 float a=atan(p.y,p.x+.00001);
 float curl=a-1.57*d+t*.26;
 vec2 q=vec2(cos(curl),sin(curl))*d;
 float v=fb(q*4.+t*.12);
 float r=d+.28*(v-.5);
 float w=fb(q*vec2(4.,8.)+vec2(v*2.,3.));
 float bands=sin(19.*r+6.*w+cos(3.*a+t*.21)*1.7);
 float shell=exp(-abs(r-.93)*14.)*(.55+1.2*w);
 float body=(1.-smoothstep(.48,.98,r))*(.74+.37*bands+.78*v);
 float core=2.6*exp(-6.*dot(p,p));
 float edge=exp(-abs(r-1.17+.12*bands)*30.)*smoothstep(.37,.66,w);
 float halo=.7*exp(-1.6*d)+.19*exp(-.65*d);
 float haze=exp(-3.*abs(d-1.))*(v+.4*w);
 return gold(body*.61+shell*.78+core+edge+.25*haze)+vec3(1.,.78,.38)*halo+vec3(.45,.77,.93)*edge;
}
// A pointed bow and a broad, thinning wake. Local +X is always the strike axis.
vec3 wake(vec2 uv,float t){
 float x=uv.x;
 float y=(uv.y-.5)*2.;
 float v=fb(vec2(x*4.-t*.26,y*4.)+seed);
 float w=fb(vec2(x*4.7-t*.64,y*17.+v*2.6)+seed);
 float across=abs(y+.11*(v-.5));
 float width=.12+.32*sin(2.4*x)+.12*v;
 float s=across/width;
 float edge=exp(-abs(s-.89+.4*(w-.5))*14.);
 float tail=pow(x,1.35)*smoothstep(.02,.22,x)*(1.-smoothstep(.89,1.,x));
 float threads=smoothstep(.29,.79,w);
 float cloth=exp(-s*s*2.7)*(.5+threads*1.5);
 vec3 c=vec3(1.,.84,.51)*cloth+vec3(.60,.91,1.)*edge*threads*1.75;
 c+=vec3(.45,.77,.95)*smoothstep(.43,.79,v)*smoothstep(.41,.64,w)*exp(-s*s*.66);
 return c*tail*1.6;
}
vec3 splash(vec2 p,float t){
 // The rim stretches faster along the palm axis. It thins, perforates and tears.
 float r=length(p);
 float a=atan(p.y,p.x+.0001);
 float span=.14+.83*(1.-exp(-.19*(t+.8)));
 float d=r/span;
 float theta=a+.057*sin(d*4.+seed)+.001*t;
 vec2 ray=vec2(cos(theta),sin(theta));
 float fan=smoothstep(-.64,.97,cos(a));
 float eddy=fb(p*8.+vec2(seed-t*.1,seed));
 vec2 coord=ray*vec2(4.,5.)+vec2(d*.87-t*.04,seed)+eddy*.51;
 float veining=fb(coord*2.3);
 float jets=fb(coord);
 float spine=.5+.5*cos(theta*13.+seed+jets*4.);
 float reach=(.19+.81*fan)*(.20+jets*.84+veining*.18+spine*.25);
 float x=d/(reach+.001);
 vec2 moving=p/span*vec2(9.,13.)-ray*t*.15+seed;
 float holes=fb(moving+vec2(eddy*1.6,veining));
 float cut=holes*.66+veining*.21+.13*spine;
 float peel=.325+.034*t+.091*x;
 float thick=1.-smoothstep(.39,.91,x);
 float rim=exp(-abs(x-.83)*29.);
 float wisps=smoothstep(.49,.78,veining)*exp(-abs(x-.72)*3.);
 float fabric=smoothstep(peel-.053,peel+.03,cut);
 float edge=exp(-abs(peel-cut)*49.);
 float crest=thick*(.17+veining*.56)+rim*(.64+.68*jets)+wisps*.86;
 float hollow=smoothstep(.056*t,.25+.049*t,d+.10*holes);
 float rip=(crest*(fabric+.90*edge)+.35*edge*thick)*hollow;
 float heart=exp(-r*(10.+t*.52))*max(0.,2.75-t*.49);
 float billow=(.29*crest+.25*exp(-3.*x))*smoothstep(.20,.76,cut);
 float fall=1.-smoothstep(3.,14.,t);
 float outer=smoothstep(.32,.87,d);
 vec3 liquid=mix(vec3(1.35,.93,.43),vec3(.59,.91,1.13),outer);
 vec3 c=liquid*rip*fall+gold(heart*.82);
 c+=vec3(.96,.75,.36)*(.67*billow*fall+.30*exp(-5.*r)*fall);
 // Folded sheets peel away from the broken core. Gaps grow with travel.
 float edge_radius=.71+.094*sin(3.*a+seed)+.14*(eddy-.5);
 float lobe=abs(d-edge_radius);
 float crack=smoothstep(.39+.015*t,.74,veining+.16*holes);
 float film=(.29*exp(-lobe*11.)+.82*exp(-lobe*104.))*crack;
 c+=vec3(.61,.9,1.)*film*fan*fall;
 c*=1.-smoothstep(6.,12.,t)*.68;
 return c;
}
void fragment(){
 vec2 p=UV*2.-1.;
 vec3 rgb=vec3(0.);
 if(kind==3){
  rgb=wake(UV,age);
 }else if(kind==0){
  rgb=pearl(p*4.,age);
 }else if(kind==1){
  rgb=splash(p,age);
 }else{
  float d=length(p);
  float v=fb(p*vec2(4.,2.)+vec2(-age*.087,seed));
  rgb=vec3(.85,.62,.33)*(.11+.52*v)*smoothstep(.30,.65,v)*(1.-smoothstep(.08,1.,d));
 }
 COLOR=vec4(rgb*strength*(kind==3?1.:1.-smoothstep(.84,1.,length(p))),1.);
}
