shader_type canvas_item;
render_mode unshaded, blend_add;
uniform vec4 curves[192];
varying vec4 pigment;
void vertex(){
 int base=3*int(VERTEX.x+.5);
 vec4 ab=curves[base];
 vec4 cw=curves[base+1];
 float x=UV.x;
 float s=1.-x;
 vec2 d=(ab.zw-ab.xy)*s+(cw.xy-ab.zw)*x;
 vec2 normal=vec2(d.y,-d.x)/max(length(d),.001);
 float width=cw.z*(.02+sin(3.14159265*x)*(.62+.65*x));
 VERTEX=ab.xy*s*s+ab.zw*2.*x*s+cw.xy*x*x+normal*width*UV.y;
 vec3 paint=mix(curves[base+2].rgb,vec3(1.,.980392,.878431),COLOR.r);
 pigment=vec4(paint,COLOR.g*cw.w*pow(max(x,.000001),.55))*vec4(1.,1.,1.,COLOR.a);
}
void fragment(){ COLOR=pigment; }
