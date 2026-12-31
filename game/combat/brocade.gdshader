shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;
uniform float tick;
uniform float level;
uniform float opacity;
uniform float open;
uniform float decay;
uniform float spark;
uniform vec3 dye;
uniform int mode;
uniform float grain;
uniform int paper;
float hash(vec2 p){
 vec3 q=fract(vec3(p.xyx)*vec3(.123,.113,.109));
 q+=dot(q,q.yzx+19.19);
 return fract((q.x+q.y)*q.z);
}
float noise(vec2 p){
 vec2 i=floor(p),b=fract(p);b=b*b*(3.-2.*b);
 return mix(mix(hash(i),hash(i+vec2(1.,0.)),b.x),mix(hash(i+vec2(0.,1.)),hash(i+1.),b.x),b.y);
}
void fragment(){
 vec2 p=UV*2.-1.;
 vec2 t=UV*8.+grain+vec2(-tick*.027,tick*.052);
 float n=noise(t)*.64+noise(2.1*t+3.7)*.25+noise(4.3*t)*.11;
 float r=length(p);
 vec3 pic=texture(TEXTURE,UV).rgb;
 float l=max(pic.r,max(pic.g,pic.b));
 float frame=max(abs(p.x),abs(p.y));
 float border=frame+.13*(n-.52)*smoothstep(.61,.91,frame);
 float edge=1.-smoothstep(.713,1.,border);
 edge*=1.-smoothstep(.89,1.,frame);
 edge*=1.-smoothstep(1.01,1.32,r+.19*(n-.5));
 // Roaring mane: dissolve the outer flares on irregular radial
 // contours rather than revealing the corners of the source sheet.
 if(mode==6){
  float angle=atan(p.y,p.x+.00001);
  float fringe=(n-.5)*.34+.068*sin(angle*13.+tick*.23)+.033*sin(angle*31.-tick*.33);
  edge*=1.-smoothstep(.57,1.01,r+fringe*smoothstep(.36,.68,r));
 }
 float front=r*.83;
 if(mode==1)front=1.-UV.y;
 if(mode==2)front=UV.x;
 if(mode==3)front=UV.y;
 if(mode==4)front=abs(p.x);
 if(mode==5)front=0.;
 float line=front+.39*(n-.5)-mix(-.3,1.36,open);
 float on=(1.-smoothstep(-.12,.09,line))*smoothstep(.03,.15,l);
 float dissolve=n+.18*(1.-r)-mix(-.29,1.47,decay);
 float alive=smoothstep(-.03,.18,dissolve);
 float hot=exp(-abs(line)*21.)*.8+exp(-abs(dissolve-.07)*24.)*.91;
 vec3 c=pic*dye;
 c*=.93+spark*(.74*n+.09);
 c+=spark*(hot*mix(c,vec3(1.,.72,.36),.58)*1.35+pow(l,4.)*c*.32);
 float k=level*edge*on*alive;
 if(paper==0){
  COLOR=vec4(c*k,clamp(opacity*k*smoothstep(.085,.55,l),0.,1.));
 }else{
  // Sumi: black pigment absorbs light. White is unpainted, not an emissive value.
  float carbon=1.-dot(pic,vec3(.299,.587,.114));
  float bleed=noise(UV*127.+grain);
  float pigment=clamp(carbon+(.47-bleed)*carbon*.16,0.,1.);
  float amount=1.-smoothstep(-.07,.10,line);
  float m=edge*amount*alive*level;
  float mask=smoothstep(.026,.36,pigment);
  vec3 base=mix(vec3(.013,.025,.027),vec3(.19,.22,.21),1.-pigment);
  if(paper==2){
    mask=smoothstep(.01,.45,pigment);
    base=dye*(.78+.18*bleed+.04*n);
  }
  if(paper==3){
    float wet=clamp(.89-r+.56*(n-.45)+.12*(bleed-.5),0.,1.);
    mask=max(smoothstep(.028,.38,pigment),smoothstep(.0,.30,wet)*.93);
    base=mix(dye,vec3(.016,.035,.034),pow(pigment,.72))*(.93+.09*bleed);
  }
  if(paper==4)base=mix(vec3(.45,.022,.008),vec3(1.,.215,.052),.23+.71*pigment);
  float a=clamp(opacity*mask*m,0.,1.);
  COLOR=vec4(base*a,a);
 }
}
