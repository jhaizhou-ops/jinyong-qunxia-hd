shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, ambient_light_disabled, fog_disabled, blend_add, depth_draw_never;
uniform mat4 viewMatrixU;
uniform vec3 cameraPosition;
uniform float camNear;
uniform float camFar;
uniform float scale;
uniform int _gb[16];
uniform sampler2D _kmap : filter_nearest, repeat_disable;
bool _g(int i){return ((_gb[i>>5]>>(i&31))&1)!=0;}
uniform sampler2D _kc : filter_nearest, repeat_disable;
float _K(int i){return texelFetch(_kc,ivec2(i&1023,i>>10),0).r;}
varying float _pz;
varying vec3 a;
vec2 _fy(vec2 uv){return vec2(uv.x,1.-uv.y);}
vec4 _unpack(vec4 t){return vec4(t.r+t.g*(1./256.));}
void vertex(){
 bool _cull;
 vec4 _vv;
 _cull=false;
 a=CUSTOM0.xyz;
 POSITION=PROJECTION_MATRIX*(VIEW_MATRIX*MODEL_MATRIX)*vec4(VERTEX,1.);
 POINT_SIZE=max(1.,CUSTOM1.x*scale);
 _vv=INV_PROJECTION_MATRIX*POSITION;
 _pz=-_vv.z/_vv.w;
 if(_cull)POSITION=vec4(2.,2.,2.,1.);
}
vec4 _frag(bool _ff,vec4 _fc,vec2 _pc){
 vec2 p;
 float r;
 float m;
 p=_pc-.5;
 r=dot(p,p);
 m=exp(-r*25.)*.62+exp(-r*206.)*.98;
 return vec4(a*m,1.);
 return vec4(0.);
}
void fragment(){
 vec4 _o;
 if(_g(0)){
  discard;
 }
 _o=_frag(FRONT_FACING,vec4(FRAGCOORD.x,VIEWPORT_SIZE.y-FRAGCOORD.y,FRAGCOORD.zw),POINT_COORD);
 if(_g(1)){
  ALBEDO=_o.rgb;
  ALPHA=_o.a;
 }
 if(_g(0)){
  {float _d=clamp((_pz-camNear)/(camFar-camNear),0.,1.);ALBEDO=vec3(floor(_d*256.)/256.,fract(_d*256.),_o.a);}
 }
}
