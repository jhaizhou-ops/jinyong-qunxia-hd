shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, ambient_light_disabled, fog_disabled;
// 自动生成：surface（shadow），源自场景线 three.js 着色器，勿手改
uniform mat4 viewMatrixU;
uniform vec3 cameraPosition;
uniform float camNear;
uniform float camFar;
uniform float tick;
uniform float breeze;
uniform sampler2D fern : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D details : filter_linear_mipmap_anisotropic, repeat_disable;

vec2 _fy(vec2 uv){return vec2(uv.x,1.-uv.y);}
vec4 _unpack(vec4 t){return vec4(t.r+t.g*(1./256.));}

varying float _pz;


varying vec3 rockP;
varying vec3 vP;
varying vec3 vN;
varying vec3 vColor;
varying vec3 vInfo;
varying vec2 vTex;
void vertex(){bool _cull=false;
 vec3 p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
 rockP=p;
 if(CUSTOM1.xyz.y>0.)p.xz+=vec2(.72,.55)*CUSTOM1.xyz.y*breeze*sin(tick*1.3+p.x+.58*p.z);
 if(CUSTOM1.xyz.x==45.)p.x+=.021*sin(tick*6.42+.76*p.z+p.x)*smoothstep(.32,.62,p.y);
 vN=normalize(mat3(MODEL_MATRIX)*CUSTOM2.xyz);vColor=CUSTOM0.xyz;vInfo=CUSTOM1.xyz;
 vTex=UV;vP=p;POSITION=PROJECTION_MATRIX*VIEW_MATRIX*vec4(p,1.);
 vec4 _vv=INV_PROJECTION_MATRIX*POSITION;_pz=-_vv.z/_vv.w; if(_cull)POSITION=vec4(2.,2.,2.,1.);
}

vec3 tendrils(){
 vec3 a=texture(details,vec2(.003+.994*vColor.r,.503+.494*vColor.g)).rgb;
 if(max(a.r,a.g)<.175)discard;
 return a;
}
vec3 border(float row,vec2 t){
 return texture(details,vec2(.002+.996*fract(t.x),.004+.125*row+.117*(1.-t.y))).rgb;
}
vec3 leaf(){
 vec3 a=texture(fern,vTex).rgb;
 if(max(a.g,a.r)<.158)discard;
 return a;
}
vec4 _frag(bool _ff,vec4 _fc){
 if(abs(vInfo.x-46.)<.5)leaf();if(abs(vInfo.x-49.)<.5)tendrils();
 return vec4(1.);
}

void fragment(){vec4 _o=_frag(FRONT_FACING,vec4(FRAGCOORD.x,VIEWPORT_SIZE.y-FRAGCOORD.y,FRAGCOORD.zw));{float _d=clamp((_pz-camNear)/(camFar-camNear),0.,1.);ALBEDO=vec3(floor(_d*256.)/256.,fract(_d*256.),1.);}}
