shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, ambient_light_disabled, fog_disabled;
// 自动生成：surface（shadow），源自场景线 three.js 着色器，勿手改
uniform mat4 viewMatrixU;
uniform vec3 cameraPosition;
uniform float camNear;
uniform float camFar;
uniform float tick;
uniform float breeze;
uniform sampler2D atlas1 : filter_linear_mipmap_anisotropic, repeat_disable;

vec2 _fy(vec2 uv){return vec2(uv.x,1.-uv.y);}
vec4 _unpack(vec4 t){return vec4(t.r+t.g*(1./256.));}

varying float _pz;


varying vec3 vP;
varying vec3 vN;
varying vec3 vColor;
varying vec3 vInfo;
varying vec2 vTex;
void vertex(){bool _cull=false;
 vec3 p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
 vec3 lightingNormal=CUSTOM2.xyz;
 if(abs(CUSTOM1.xyz.x-10.)<.5){
   float t=dot(p.xz,vec2(.581,.258))-tick*2.01;
   float k=CUSTOM1.xyz.y*breeze;
   p.x+=k*(1.+sin(t)+.241*sin(1.315*t));
   p.z+=k*.337*cos(1.672*t+p.y);
 }
 vN=normalize(mat3(MODEL_MATRIX)*lightingNormal);vColor=CUSTOM0.xyz;vInfo=CUSTOM1.xyz;

 vTex=UV;vP=p;POSITION=PROJECTION_MATRIX*VIEW_MATRIX*vec4(p,1.);
 vec4 _vv=INV_PROJECTION_MATRIX*POSITION;_pz=-_vv.z/_vv.w; if(_cull)POSITION=vec4(2.,2.,2.,1.);
}

vec4 _frag(bool _ff,vec4 _fc){
 if(abs(vInfo.x-10.)<.5){
  vec3 sprig=texture(atlas1,(vec2(1.,1.)+.009+.982*vTex)*.25).rgb;
  if(max(sprig.r,sprig.g)<.118) discard;
 }
 return vec4(1.);
}

void fragment(){vec4 _o=_frag(FRONT_FACING,vec4(FRAGCOORD.x,VIEWPORT_SIZE.y-FRAGCOORD.y,FRAGCOORD.zw));{float _d=clamp((_pz-camNear)/(camFar-camNear),0.,1.);ALBEDO=vec3(floor(_d*256.)/256.,fract(_d*256.),1.);}}
