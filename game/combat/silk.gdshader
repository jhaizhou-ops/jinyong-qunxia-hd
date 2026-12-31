shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;
varying vec4 tone;
uniform vec4 shells[120];
void vertex(){
 int base=int(VERTEX.x+.5)*3;
 float steps=VERTEX.y;
 vec4 root=shells[base];
 vec4 shape=shells[base+1];
 vec3 axis=vec3(cos(root.z),sin(root.z),0.);
 vec3 side=vec3(-axis.y,axis.x,0.);
 vec3 span=vec3(0.,0.,1.);
 float u=UV.x;
 float v=1.-UV.y;
 float k=u*2.-1.;
 vec3 p=vec3(root.xy,0.);
 for(int j=1;j<=5;j++){
  if(float(j)>v*steps+.5)break;
  float turn=root.w+(float(j)/steps-.50)*.87;
  p+=shape.y/steps*(axis*sin(turn)+span*cos(turn));
 }
 float slope=root.w+(v-.5)*.87;
 vec3 normal=axis*cos(slope)-span*sin(slope);
 vec3 rib=side*cos(shape.x)+normal*sin(shape.x);
 vec3 front=normal*cos(shape.x)-side*sin(shape.x);
 p+=rib*k*shape.z*(.76+.24*v)+front*(.32*k*k+.07*cos(7.*u+shape.w)*v)*shape.z;
 VERTEX=vec2(p.x,p.y-.30*p.z);
 float gain=clamp(.79+.28*v+.14*k+.26*abs(front.z)+.10*sin(shape.w),.45,1.55);
 tone=vec4(min(vec3(1.),shells[base+2].rgb*gain),shells[base+2].a)*COLOR;
}
void fragment(){
 vec3 art=texture(TEXTURE,UV).rgb;
 float cover=smoothstep(.035,.19,max(art.r,max(art.g,art.b)));
 float shade=.69+.33*UV.y;
 vec3 c=art*tone.rgb*shade;
 float edge=1.-smoothstep(.44,.50,max(abs(UV.x-.5),abs(UV.y-.5)));
 COLOR=vec4(c*1.13,cover*.94)*cover*edge*tone.a;
}
