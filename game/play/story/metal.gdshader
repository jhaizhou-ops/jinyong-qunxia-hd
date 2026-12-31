shader_type spatial;
render_mode unshaded,cull_disabled,shadows_disabled,ambient_light_disabled,fog_disabled;
varying vec3 tint;
varying vec3 local_pos;
varying vec3 facet;
varying float kind;
void vertex(){
 tint=CUSTOM0.rgb;
 kind=CUSTOM1.x;
 local_pos=VERTEX;
 facet=normalize(MODELVIEW_NORMAL_MATRIX*CUSTOM2.xyz);
}
void fragment(){
 vec3 n=normalize(facet);
 if(n.z<0.)n=-n;
 vec3 r=reflect(vec3(0.,0.,-1.),n);
 float y=local_pos.y;
 float wear=fract(sin(dot(floor(local_pos.xy*410.),vec2(71.71,17.17)))*4375.);
 float soft=.45+.52*max(0.,dot(n,normalize(vec3(.44,.66,.45))));
 vec3 c=tint*(soft+.048*wear);
 if(kind>80.){
  float u=r.y+.36*r.x+.14*sin(y*12.+.4);
  float grain=sin(13.*y+93.*local_pos.x+50.*local_pos.z+sin(y*39.));
  float wave=.5+.5*sin(y*31.+grain);
  float polished=smoothstep(.26,.31,y)*(1.-smoothstep(1.37,1.42,y));
  float band=exp(-15.*(u-.33)*(u-.33));
  float edge=exp(-130.*(u+.49)*(u+.49));
  float rim=pow(1.-n.z,3.);
  float sky=.38+.33*soft+.40*band-.18*smoothstep(.56,.91,u);
  c=tint*(sky+.086*grain*polished+.031*wear);
  c*=1.-.24*polished*pow(wave,5.);
  c+=vec3(.53,.33,.132)*exp(-48.*pow(abs(u-.09+.11*grain),2.))*polished;
  c+=vec3(.74,.85,.95)*.17*pow(1.-abs(r.x-.18)*.57,8.);
  c+=vec3(1.,.86,.55)*(.29*edge+.22*rim+.14*band*band);
  if(kind<85.)c=tint*(.64+.38*soft+.12*wear)+vec3(.62,.85,.75)*pow(max(0.,dot(n,normalize(vec3(-.44,.37,1.)))),28.);
  if(kind<82.)c=tint*(.57+.5*soft+.41*band)+vec3(.72,.87,.95)*edge*.38;
 }
 ALBEDO=c;
}
