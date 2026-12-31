shader_type canvas_item;
render_mode unshaded;
uniform float progress=0.;
uniform bool steady=false;
uniform vec2 focus=vec2(.5,.5);
uniform float ratio=1.;
float dust(vec2 p){
 vec3 q=fract(vec3(p.xyx)*vec3(.1031,.1273,.1099));
 q+=dot(q,q.yzx+31.21);
 return fract((q.x+q.y)*q.z);
}
float felt(vec2 p){
 vec2 t=fract(p); t=t*t*(3.-2.*t);vec2 b=floor(p);
 return mix(mix(dust(b),dust(b+vec2(1,0)),t.x),mix(dust(b+vec2(0,1)),dust(b+1.),t.x),t.y);
}
void fragment(){
 vec3 last=texture(TEXTURE,UV).rgb;
 vec2 p=(UV-focus)*vec2(ratio,1.);
 vec2 paper=vec2(p.x-.37*p.y,p.y+.37*p.x);
 float grain=felt(paper*vec2(21.,187.))-.5;
 float bleed=.11*(felt(paper*4.)-.5)+.02*grain+.029*(felt(paper*vec2(6.,36.))-.5);
 float distance0=length(p*vec2(.92,1.16))/length(vec2(ratio,1.));
 float rim=distance0+bleed-mix(-.19,1.42,progress);
 float alpha=smoothstep(-.055,.046,rim);
 float ink=1.-smoothstep(.03,.23,rim);
 vec3 color=mix(last,vec3(.031,.062,.071)+grain*.045,ink*.85);
 color+=vec3(.46,.293,.131)*(1.-smoothstep(.0,.018,abs(rim-.046)))*max(.0,grain+.3);
 COLOR=steady?vec4(last,1.-progress):vec4(color,alpha);
}
