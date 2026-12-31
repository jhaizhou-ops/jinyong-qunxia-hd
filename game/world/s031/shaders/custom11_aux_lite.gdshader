shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, ambient_light_disabled, fog_disabled, blend_mix, depth_draw_never;
// 自动生成：custom11（aux），源自场景线 three.js 着色器，勿手改
uniform mat4 viewMatrixU;
uniform vec3 cameraPosition;
uniform float camNear;
uniform float camFar;

vec2 _fy(vec2 uv){return vec2(uv.x,1.-uv.y);}
vec4 _unpack(vec4 t){return vec4(t.r+t.g*(1./256.));}

varying float _pz;
varying float f;
void vertex(){bool _cull=false;f=clamp((VERTEX.y-2.31)*.39,0.,1.);POSITION=PROJECTION_MATRIX*(VIEW_MATRIX*MODEL_MATRIX)*vec4(VERTEX,1.);POINT_SIZE=clamp(PROJECTION_MATRIX[0][0]*(114.+343.*f),2.,57.); vec4 _vv=INV_PROJECTION_MATRIX*POSITION;_pz=-_vv.z/_vv.w; if(_cull)POSITION=vec4(2.,2.,2.,1.);
}
vec4 _frag(bool _ff,vec4 _fc,vec2 _pc){vec2 d=_pc-.5;return vec4(.945,.932,.835,(1.-f)*.25*exp(-14.*dot(d,d)));}
void fragment(){discard;vec4 _o=_frag(FRONT_FACING,vec4(FRAGCOORD.x,VIEWPORT_SIZE.y-FRAGCOORD.y,FRAGCOORD.zw),POINT_COORD);{float _d=clamp((_pz-camNear)/(camFar-camNear),0.,1.);ALBEDO=vec3(floor(_d*256.)/256.,fract(_d*256.),_o.a);}}
