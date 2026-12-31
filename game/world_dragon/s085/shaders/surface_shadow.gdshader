shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, ambient_light_disabled, fog_disabled;
// 自动生成：surface（shadow），源自场景线 three.js 着色器，勿手改
uniform mat4 viewMatrixU;
uniform vec3 cameraPosition;
uniform float camNear;
uniform float camFar;
uniform sampler2D castSheet : filter_nearest, repeat_disable;
uniform sampler2D atlas0 : filter_linear_mipmap_anisotropic, repeat_disable;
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
 vInfo=CUSTOM1.xyz;vTex=UV;vN=normalize(mat3(MODEL_MATRIX)*CUSTOM2.xyz);vColor=CUSTOM0.xyz;
 vP=p;POSITION=PROJECTION_MATRIX*VIEW_MATRIX*vec4(p,1.);
 vec4 _vv=INV_PROJECTION_MATRIX*POSITION;_pz=-_vv.z/_vv.w; if(_cull)POSITION=vec4(2.,2.,2.,1.);
}

vec2 mirrorUV(vec2 v){return 1.-abs(mod(v,2.)-1.);}
vec3 rock(float slot,vec2 st){
 vec2 cell=vec2(mod(slot,4.),floor(slot*.25));
 return texture(atlas0,(cell+.007+.986*mirrorUV(st))*.25).rgb;
}
vec3 craft(float slot,vec2 st){
 vec2 cell=vec2(mod(slot,4.),floor(slot*.25));
 return texture(atlas1,(cell+.007+.986*mirrorUV(st))*.25).rgb;
}
vec3 leaf(float k){
 vec3 c=craft(k==46.?4.:k==47.?6.:5.,vTex);
 if(max(c.r,max(c.g,c.b))<.137)discard;
 return c;
}
vec4 _frag(bool _ff,vec4 _fc){
 if(vInfo.x==61.&&texture(castSheet,vTex).a<.5)discard;
 if(vInfo.x==46.||vInfo.x==47.||vInfo.x==49.)leaf(vInfo.x);
 return vec4(1.);
}

void fragment(){vec4 _o=_frag(FRONT_FACING,vec4(FRAGCOORD.x,VIEWPORT_SIZE.y-FRAGCOORD.y,FRAGCOORD.zw));{float _d=clamp((_pz-camNear)/(camFar-camNear),0.,1.);ALBEDO=vec3(floor(_d*256.)/256.,fract(_d*256.),1.);}}
