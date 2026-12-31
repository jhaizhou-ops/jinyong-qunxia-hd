shader_type canvas_item;
render_mode blend_mix;
// 自动生成：visibility，源自场景线 three.js 后处理，勿手改
uniform float _vh;
uniform sampler2D heroMask : filter_linear, repeat_disable;
uniform sampler2D depthMap : filter_nearest, repeat_disable;
uniform vec2 playerUV;
uniform vec2 cardSpan;
uniform float playerDepth;
uniform float span;
uniform float viewAspect = 1.6;
uniform float pitch;
uniform float range;
uniform float dt;

vec2 _fy(vec2 uv){return vec2(uv.x,1.-uv.y);}
vec4 _unpack(vec4 t){return vec4(t.r+t.g*(1./256.));}

// One texel of temporal state. Sample the hero's actual silhouette (heroMask, rendered by hero3d.js over the CARD region),
// not its bounding rectangle. Positive depth gap = a surface in front of the hero.
vec4 _main(vec2 v,vec4 _fc){
 float hits=0.,possible=0.;
 for(int j=0;j<19;j++)for(int i=0;i<11;i++){
  vec2 st=vec2((float(i)+.5)/11.,(float(j)+.5)/19.);
  // 取样区：CARD 中脚点线以上的人身部分（v 自下而上）：v∈[96/576, 490/576]，x∈[73.6, 310.4]/384
  vec2 uv=vec2(73.6/384.,96./576.)+st*vec2(236.8/384.,394./576.);
  float a=step(.55,texture(heroMask,_fy(uv)).a);
  vec2 offset=(uv-.5)*cardSpan;
  vec2 p=playerUV+offset*vec2(1.,viewAspect)/span;
  float gap=(playerDepth-_unpack(texture(depthMap,_fy(p))).r)*range-offset.y*pitch;
  possible+=a;
  // 人物自己的像素（合成缓冲透明通道标记 0.4）不算遮挡物：三维模型的手脚会比取样区中心平面更靠近镜头
  float own=step(.7,texture(depthMap,_fy(p)).b);
  hits+=a*own*smoothstep(.045,.13,gap);
 }
 float occluded=hits/max(possible,1.);
 float target=smoothstep(.005,.105,occluded);
 float k=target>.5?22.:12.;
 return vec4(target,occluded,0.,1.-exp(-k*dt));
}

void fragment(){COLOR=_main(vec2(SCREEN_UV.x,1.-SCREEN_UV.y),vec4(FRAGCOORD.x,_vh-FRAGCOORD.y,FRAGCOORD.zw));}
