shader_type canvas_item;
render_mode unshaded;
uniform float clock;
uniform float facing;
void fragment(){
 vec2 p=(UV-.5)*2.;
 bool poison=COLOR.b<.5;
 float q=clock*.066;
 if(poison){
  p.x+=.28*sin(p.y*3.+q)+.12*sin(p.y*5.+q*1.32);
  float density=1.-smoothstep(.09,.91,abs(p.x)+.52*p.y*p.y);
  float lace=1.-smoothstep(.02,.24,abs(p.x+.19*cos(p.y*5.+q)));
  COLOR.rgb+=vec3(.28,.14,.19)*lace;
  COLOR.a*=(.58*density+.43*lace)*(1.-smoothstep(.5,1.,abs(p.y)))*(1.-smoothstep(.76,1.,abs(UV.x*2.-1.)));
 }else{
  p.y+=.21*sin(p.x*4.+q*facing)+.08*sin(p.x*12.-q);
  float density=1.-smoothstep(.04,1.,length(p));
  COLOR.a*=density*(.82+.18*cos(12.*p.y+q))*(1.-smoothstep(.68,1.,abs(UV.y*2.-1.)));
 }
}
