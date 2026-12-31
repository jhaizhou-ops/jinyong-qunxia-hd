shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, ambient_light_disabled, fog_disabled, blend_mix, depth_draw_never;
// 自动生成：custom6（aux），源自场景线 three.js 着色器，勿手改
uniform mat4 viewMatrixU;
uniform vec3 cameraPosition;
uniform float camNear;
uniform float camFar;
uniform float clock;

vec2 _fy(vec2 uv){return vec2(uv.x,1.-uv.y);}
vec4 _unpack(vec4 t){return vec4(t.r+t.g*(1./256.));}

varying float _pz;

 varying vec2 v;
void vertex(){bool _cull=false;
  v=UV;vec4 p=(VIEW_MATRIX*MODEL_MATRIX)*vec4(0.,VERTEX.y,0.,1.);
  p.x+=VERTEX.x;POSITION=PROJECTION_MATRIX*p;
  vec4 _vv=INV_PROJECTION_MATRIX*POSITION;_pz=-_vv.z/_vv.w; if(_cull)POSITION=vec4(2.,2.,2.,1.);
}

vec4 _frag(bool _ff,vec4 _fc){
  float h=v.y,swirl=h*15.-clock*2.43;
  float x=(v.x-.5)*2.;
  float a=exp(-pow(abs(x+.154*sin(swirl)),2.)*10.);
  float b=exp(-pow(abs(x-.315*cos(swirl*1.14)),2.)*33.);
  float density=(.57*a+.29*b)*(1.-smoothstep(.38,1.,h))*(.84+.14*sin(swirl+.24));
  return vec4(.91,.868,.774,density);
 }
void fragment(){discard;vec4 _o=_frag(FRONT_FACING,vec4(FRAGCOORD.x,VIEWPORT_SIZE.y-FRAGCOORD.y,FRAGCOORD.zw));{float _d=clamp((_pz-camNear)/(camFar-camNear),0.,1.);ALBEDO=vec3(floor(_d*256.)/256.,fract(_d*256.),_o.a);}}
