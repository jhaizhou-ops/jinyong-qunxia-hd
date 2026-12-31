shader_type spatial;
render_mode unshaded,cull_disabled,fog_disabled;
uniform sampler2DArray paint : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D cave_atlas : filter_linear_mipmap_anisotropic, repeat_disable;
uniform bool has_cave_atlas=false;
uniform sampler2D edge_map : filter_linear, repeat_disable;
vec3 cave_art(float k,vec2 p){
 vec2 start=vec2(mod(k,4.),floor(k*.25));
 return texture(cave_atlas,(start+.012+.976*(1.-abs(mod(p,2.)-1.)))*.25).rgb;
}
uniform vec3 sun=vec3(-.66,.85,.19);
uniform float clock;
uniform int environment_id;
uniform vec4 pressure;
uniform bool projected=false;
varying vec3 light_color;
varying vec3 model;
varying float kind;
varying float wind;
void vertex(){
 kind=floor(COLOR.a*255.+.5);
 wind=(kind<=2.||kind==9.||(kind>=14.&&kind<19.5)) ? 1.:0.;
 vec3 p=VERTEX;
 p.x+=wind*(.044*sin(p.x*2.+p.z*.4+clock*1.86)+.017*sin(p.y*5.2+clock*3.1))*UV.x;
 vec2 reach=p.xz-pressure.xy;
 float lag=pressure.z-length(reach)*3.7;
 float gust=pressure.w*smoothstep(.0,4.,lag)*(1.-smoothstep(6.,32.,lag))*(1.-smoothstep(2.,9.,length(reach)));
 vec2 push=reach/max(.1,length(reach))*gust*cos(lag*.24);
 p.xz+=push*wind*UV.x*.44;
 if(kind==3.)p.xz+=.11*push*UV.y;
 if(projected){p.xz+=p.y*(-sun.xz/max(.43,sun.y));p.y=.0;}
 VERTEX=p;
 model=p;
 float facing=.59+.49*max(0.,dot(NORMAL,normalize(sun)));
 float lambert=mix(facing,.87+.12*sin(p.y*1.6),wind);
 light_color=COLOR.rgb*lambert*(.71+.29*smoothstep(.0,.64,p.y));
 if(kind==3.)light_color=COLOR.rgb*(1.24+.09*sin(clock*4.+p.z)+.32*gust*sin(lag*1.34));
}
void fragment(){
 vec3 sample0=texture(paint,vec3(UV,min(kind,20.))).rgb;
 if(wind>.5 && max(max(sample0.r,sample0.g),sample0.b)<.153)discard;
 vec3 color=sample0*light_color;
 if(kind==20.){
  vec3 n=normalize(cross(dFdx(model),dFdy(model)));
  vec3 v=abs(n);
  vec2 uv0=v.y>.73?model.xz:vec2(model.x+model.z*.81,model.y*.61);
  vec3 veins=texture(paint,vec3(uv0*.67,20.)).rgb;
  vec3 mineral=texture(paint,vec3(model.xz*.41+model.y*.19,13.)).rgb;
  float side=.54+.41*max(.0,dot(n,sun))+.18*abs(n.y);
  float lip=.53+.47*smoothstep(.0,1.67,model.y);
  color=(veins*.61+sample0*.28+mineral*.11)*light_color*side*lip;
  float dust=smoothstep(.21,.69,veins.g)*smoothstep(.55,.92,v.y);
  if(environment_id==16 || environment_id==0 || environment_id==17 || environment_id==18 || environment_id==28){
   vec3 w=pow(v,vec3(3.));
   w/=max(.001,dot(w,vec3(1.)));
   vec2 p=model.xz;
   vec2 q=vec2(model.x-model.z+.14*model.y,-model.y)+.27*mineral.rg;
   vec3 rock=veins*.64+mineral*.36;
   vec3 cap=vec3(.7,.81,.92)*(.6+.4*mineral.r);
   if(has_cave_atlas){
    vec3 wall=cave_art(1.,q*vec2(.195,.32));
    vec3 wet=cave_art(2.,q*.36);
    vec3 top=cave_art(5.,p*.27);
    rock=mix(wall,wet,.34+.38*mineral.g);
    rock=mix(rock,top,w.y*.82);
    cap=cave_art(6.,p*.26);
   }
   float edge=(texture(edge_map,(p.yx+.5)/64.).r-.5)*12.14;
   float ledge=smoothstep(.45,.94,v.y+.46*(mineral.g-.36)+.37*(cap.g-.6));
   float rime=smoothstep(.57,.98,.46*veins.g+.72*mineral.g+.36*v.y);
   float foot=1.-smoothstep(.02,.38,model.y);
   float grit=texture(paint,vec3(model.xz*1.7,20.)).r;
   cap=mix(cap,vec3(.66,.81,.90),.47);
   rock=mix(rock,veins,.19+.16*grit);
   rock*=.98+.32*grit;
   float frost=clamp((.72*ledge+.3*rime)*(.48+.49*grit+.2*cap.g),.0,.82);
   float rim=.84+.17*dot(n,normalize(sun));
   color=mix(rock*vec3(.87,1.04,1.23),cap*.86,frost)*rim*(.61+.39*lip);
   color=mix(color,vec3(.21,.31,.41)*(.52+grit),.67*foot);
   float grain=texture(paint,vec3(q*.95,20.)).r;
   float windward=clamp(v.y+.49*grain+.35*grit+.22*veins.g,.0,1.8);
   float sleet=smoothstep(1.17,1.56,windward)*smoothstep(.18,.53,model.y);
   color=mix(color,(.66+.34*grain)*vec3(.53,.74,.87),.74*sleet);
   color*=.73+.36*grain+.16*veins.g;
   if(environment_id==16 && !has_cave_atlas)color*=vec3(.75,.83,.91);
   if(environment_id==0){
    float shelf=smoothstep(.31,.9,v.y+.41*(grit-.5));
    color=mix(rock*vec3(.68,.78,.87),vec3(.76,.86,.92)*(.77+.31*grain),shelf);
    color*=.66+.36*lip;
   }else if(environment_id!=16){
    float warm=environment_id==28?.79:environment_id==17?.57:.22;
    vec3 tint=mix(vec3(.77,.92,1.08),vec3(1.36,.88,.63),warm);
    float shade=clamp(.61+.36*dot(n,normalize(sun))+.14*v.y,.32,1.);
    float banding=smoothstep(.28,.76,grain*.53+veins.r*.34+.22*mineral.g);
    vec3 ridge=mix(rock,veins,.24)*tint*(.43+.84*banding);
    color=ridge*(.42+.55*lip)*shade;
    color=mix(color,mineral*tint*.22,foot*.49);
   }
   if(edge>.24+.22*grit && model.y<.12)discard;
   color*=.68+.31*light_color;
  }
  if(environment_id==28)color+=vec3(.13,.024,.007)*(1.-smoothstep(0.,.75,model.y))*smoothstep(.19,.64,veins.r);
 }
 if(kind==21.){
  float bevel=.29+.71*pow(abs(dot(normalize(cross(dFdx(model),dFdy(model))),vec3(.612,.5,.612))),2.);
  color=mix(vec3(.12,.20,.26),vec3(.46,.69,.84),smoothstep(.05,.62,UV.y))*(.44+.35*sample0.g+.53*bevel);
  color*=1.-.6*smoothstep(.68,1.,UV.y);
 }
 if(kind==6.){
  float x=fract(UV.x*10.);
  color*=.69+.26*smoothstep(.01,.16,x)+.32*(1.-smoothstep(.24,.91,x));
 }
 color+=vec3(.023,.032,.046);
 if(kind==20.)color+=.02*vec3(.3,.43,.58);
 ALBEDO=projected?vec3(0.):color;
}
