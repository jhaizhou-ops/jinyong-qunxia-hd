shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;
uniform float clock;
uniform float energy;
uniform bool stars;
uniform float side;
float hash(vec2 p){
 vec3 h=fract(p.xyx*vec3(.109,.143,.113));
 h+=dot(h,h.yzx+19.4);
 return fract((h.x+h.z)*h.y);
}
float mist(vec2 p){
 vec2 i=floor(p), f=fract(p);
 f=f*f*(3.-2.*f);
 return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+vec2(1,1)),f.x),f.y);
}
float layers(vec2 p){
 mat2 m=mat2(vec2(1.73,1.11),vec2(-1.11,1.73));
 return mist(p)*.5+mist(m*p)*.26+mist(m*m*p)*.15+mist(m*m*m*p)*.09;
}
void fragment(){
 vec2 p=(UV-.5)*2.;
 p.x*=side;
 float radial=length(p);
 float fade=1.-smoothstep(.56,.99,radial);
 float t=clock*.015;
 float drift=layers(p*vec2(2.3,4.5)+vec2(-t,t*.13));
 float band=p.y+(stars?.48:.14)*p.x+.29*sin(p.x*3.3+t*.6)+.44*(drift-.5);
 float curl=layers(vec2(p.x*3.-t,band*8.+t)+drift*2.);
 float grain=layers(vec2(p.x*8.-t*2.,band*19.)+curl);
 float clouds=exp(-abs(band+curl*.22)*3.6)*(.1+curl*grain*2.3);
 vec3 lit=mix(stars?vec3(.08,.21,.69):vec3(.41,.15,.66),stars?vec3(.55,.79,1.):vec3(1.,.57,.41),smoothstep(.19,.78,clouds));
 float fiber=exp(-abs(band+.21*grain-.09)*47.)*curl;
 vec3 c=lit*(clouds+.44*fiber);
 if(stars){
  vec2 pos=p*vec2(77.,38.);
  float particle=hash(floor(pos));
  float bright=smoothstep(.91,1.,particle)*(.55+.45*sin(t*8.+particle*214.));
  c+=vec3(.72,.82,1.)*bright*exp(-length(fract(pos)-.5)*12.);
 }
 float w=energy*fade;
 COLOR=vec4(w*(c+vec3(.019,.021,.071)),w*(stars?.82:.53)*(.7+.28*drift));
}
