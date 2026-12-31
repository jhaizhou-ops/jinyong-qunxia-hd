shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, ambient_light_disabled, fog_disabled;
// 只投影的遮挡件：写入太阳深度（r+g 打包线性深度）
uniform float camNear;
uniform float camFar;
void fragment(){float d=clamp((-VERTEX.z-camNear)/(camFar-camNear),0.,1.);ALBEDO=vec3(floor(d*256.)/256.,fract(d*256.),1.);}
