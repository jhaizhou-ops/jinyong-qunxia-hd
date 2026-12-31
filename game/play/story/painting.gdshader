shader_type canvas_item;
render_mode unshaded;
uniform sampler2D painting:filter_linear,repeat_disable;
uniform vec4 crop;
uniform int scene_id;
uniform float moment;
uniform bool still;
uniform bool portrait;
uniform bool blackout;

float hash(vec2 p){
 vec3 g=fract(p.xyx*vec3(.1337,.103,.131));
 g+=dot(g,g.zyx+33.61);
 return fract((g.x+g.y)*g.z);
}
float wash(vec2 p){
 vec2 a=floor(p),b=fract(p);
 b=b*b*(3.-2.*b);
 return mix(mix(hash(a),hash(a+vec2(1.,0.)),b.x),mix(hash(a+vec2(0.,1.)),hash(a+1.),b.x),b.y);
}
void fragment(){
 float t=moment;
 vec2 uv=crop.xy+UV*crop.zw;
 vec3 c=texture(painting,uv).rgb;
 float appear=smoothstep(0.,.13,t);
 float leave=smoothstep(.84,1.,t);
 float alpha=appear*(1.-leave);
 if(!still){
  // Let the boundary of the wash follow the object, without displacing
  // the brushwork, faces, or the straight lines of the board.
  float grain=wash(uv*vec2(11.,19.))*.67+wash(uv*43.)*.33;
  float l=dot(c,vec3(.27,.64,.09));
  float field=length(UV-vec2(.5,.52));
  vec3 light=vec3(1.,.71,.27);
  float sheen=0.;
  if(scene_id==0){
   float stroke=dot(UV,portrait?vec2(.25,-.75):vec2(.69,-.31))+(portrait?.75:.31);
   field=stroke;
   float front=(stroke-mix(.08,.91,smoothstep(.03,.46,t)))*11.;
   sheen=.62*exp(-front*front)*smoothstep(.41,.84,l)*(1.-smoothstep(.37,.51,t));
  }else if(scene_id==1){
   field=.57*UV.y+.24*UV.x;
   float mist=smoothstep(.34,.87,l)*(.5+.5*sin(uv.y*13.-t*6.));
   sheen=.095*mist;
   light=vec3(1.,.53,.29);
   c*=1.-.16*smoothstep(.25,.83,t)*smoothstep(.17,.71,length(UV-.5));
  }else if(scene_id==2){
   field=length(uv-(portrait?vec2(.46,.67):vec2(.49,.64)));
   float drift=uv.y*7.+grain*1.7+t*5.;
   sheen=.15*max(0.,sin(drift))*smoothstep(.6,.92,l);
  }else if(scene_id==3){
   vec2 palm=portrait?vec2(.49,.524):vec2(.384,.533);
   field=length(uv-palm);
   float crest=field-.61*smoothstep(.09,.92,t);
   sheen=(.24*exp(-44.*crest*crest)+.28*exp(-125.*field*field))*smoothstep(.38,.89,l)*sin(t*3.14159);
   light=mix(vec3(1.,.59,.22),vec3(.58,.97,.93),smoothstep(.08,.35,field));
  }
  // Paint on silk. Move illumination through pigments only; figures,
  // brushwork and the perspective of buildings remain completely still.
  if(scene_id>=4){
   float gold=smoothstep(.54,.91,l)*smoothstep(-.075,.16,c.r-c.b);
   float cool=smoothstep(.52,.9,l)*smoothstep(-.21,.08,c.b-c.r);
   float energy=sin(t*3.14159265);
   float drift=uv.x*.65+uv.y*.35+.12*(grain-.5);
   if(scene_id==4 || scene_id==9){
    field=UV.x*.55+(1.-UV.y)*.35;
    float flash=drift-mix(.07,1.,smoothstep(.12,.54,t));
    sheen=(gold+.7*cool)*exp(-144.*flash*flash)*.38;
    if(scene_id==4)light=vec3(.81,.91,1.);
   }else if(scene_id==5 || scene_id==11){
    field=.43*UV.y+.28*UV.x;
    light=scene_id==5?vec3(.55,.81,1.):vec3(.9,1.,.74);
    sheen=cool*(.09+.08*cos(uv.y*9.+6.*t+grain))*energy;
   }else if(scene_id==10){
    field=length(UV-.5);
    float crest=field-.75*smoothstep(.07,.84,t);
    sheen=(gold+cool*.43)*exp(-33.*crest*crest)*.35*energy;
   }else{
    field=scene_id==8?.63*UV.x:length(UV-vec2(.49,.46));
    sheen=gold*(.1+.08*sin(uv.x*7.+grain+t*4.))*energy;
   }
  }
  c+=light*sheen*(1.-c*.62);
  float border=field+.47*(grain-.5)-.1*l;
  float edge=mix(-.56,1.42,smoothstep(.0,.2,t))-border;
  float spread=smoothstep(-.15,.18,edge);
  alpha=mix(appear,spread,.76)*(1.-leave);
  c+=vec3(.15,.078,.016)*exp(-abs(edge)*14.);
 }
 // Stay opaque where the script immediately changes scenes under black.
 if(blackout){
  alpha=max(alpha,appear);
  c*=1.-smoothstep(.71,.99,t);
 }
 COLOR=vec4(c,alpha);
}
