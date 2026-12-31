shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;
uniform float clock;
uniform float intensity;
uniform float ash;
uniform float luminosity;
uniform vec2 flow;
uniform vec3 dye;
float hash(vec2 p) {
 vec3 u = fract(vec3(p.xyx)*vec3(.103,.118,.109));
 u += dot(u,u.zyx+31.57);
 return fract((u.x+u.y)*u.z);
}
float n(vec2 p) {
 vec2 a=floor(p), b=fract(p);
 b=b*b*(3.-2.*b);
 return mix(mix(hash(a),hash(a+vec2(1.,0.)),b.x),mix(hash(a+vec2(0.,1.)),hash(a+1.),b.x),b.y);
}
void fragment() {
 vec2 p=UV-.5;
 vec2 u=p*8.-flow*clock*.113;
 float turbulence=n(u)*.67+n(u*3.53+clock*.057)*.22+n(u*8.)*.11;
 float fade=smoothstep(ash-.12,ash+.11,turbulence+.23-.36*length(p));
 vec4 pic=texture(TEXTURE,UV);
 float edge=1.-smoothstep(.39,.5,max(abs(p.x),abs(p.y)));
 float a=pic.a*edge*intensity;
 float l=dot(pic.rgb,vec3(.3,.6,.1));
 vec3 rgb=pic.rgb*dye*(.77+luminosity*(.15+.14*turbulence));
 rgb+=dye*(l*l*.083+max(0.,1.-abs(turbulence-.5)*6.)*luminosity*.05);
 rgb+=vec3(1.,.74,.45)*4.*fade*(1.-fade)*ash;
 COLOR=vec4(a*fade*rgb,a*fade*(1.-.32*luminosity));
}
