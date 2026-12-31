shader_type canvas_item;
render_mode unshaded;
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform vec2 source;
uniform vec2 direction;
uniform float shock;
uniform float radius;
uniform float strength;
uniform float wake_gain=0.;
uniform vec2 wake_origin;
vec3 highlights(vec2 p,float lod){
 vec3 v=textureLod(screen,p,lod).rgb;
 return max(vec3(0.),v-.36)*v;
}
void fragment(){
 vec2 q=SCREEN_UV-source;
 vec2 p=q/SCREEN_PIXEL_SIZE;
 float r=length(p);
 vec2 unit=p/max(1.,r);
 float axis=dot(unit,direction);
 float wave=(r-radius)/33.;
 float amp=exp(-wave*wave)*shock*smoothstep(-.4,1.,axis);
 vec2 uv=SCREEN_UV-SCREEN_PIXEL_SIZE*(unit*(amp*wave*20.+strength*exp(-r*.014)*3.));
 // A light pressure crease travels under the leading blade, local to
 // its path. Sample only the existing battlefield copy, never HUD pixels.
 if(wake_gain>0.001){
   vec2 delta=(source-wake_origin)/SCREEN_PIXEL_SIZE;
   float span=max(1.,length(delta));
   vec2 forward=delta/span;
   vec2 n=vec2(-forward.y,forward.x);
   float u=clamp(-dot(p,forward)/span,0.,1.);
   float cross_d=dot(p,n);
   float crest=(abs(cross_d)-sin(3.14159*u)*34.-8.)/14.;
   float bend=sin(3.14159*u)*exp(-crest*crest);
   uv-=n*SCREEN_PIXEL_SIZE*(sign(cross_d)*bend*wake_gain*3.);
 }
 vec3 c=textureLod(screen,uv,0.).rgb;
 float edge=exp(-abs(r-radius)*.012)*shock;
 vec2 split=unit*SCREEN_PIXEL_SIZE*edge*2.7;
 c.r=textureLod(screen,uv+split,0.).r;
 c.b=textureLod(screen,uv-split,0.).b;
 vec3 glow=.32*highlights(uv,2.)+.60*highlights(uv,4.)+.86*highlights(uv,5.5);
 vec3 scatter=vec3(0.);
 for(int i=1;i<6;i++){
   vec2 point=mix(uv,source,.032*float(i));
   scatter+=highlights(point,3.4)*.077;
 }
 vec3 streak=vec3(0.);
 for(int j=1;j<=4;j++){
   vec2 offset=vec2(.020*float(j),0.);
   streak+=(highlights(uv-offset,3.)+highlights(uv+offset,3.))*.069;
 }
 vec3 emission=glow*vec3(.68,.59,.54)+scatter+streak*shock;
 c=1.-(1.-c)*exp(-strength*emission);
 c*=1.-min(1.,strength)*.17*smoothstep(.29,.72,length(SCREEN_UV-.5));
 COLOR=vec4(c,1.);
}
