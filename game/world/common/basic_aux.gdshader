shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled, ambient_light_disabled, fog_disabled;
uniform vec3 color;
uniform float camNear;
uniform float camFar;
void fragment(){float d=clamp((-VERTEX.z-camNear)/(camFar-camNear),0.,1.);ALBEDO=vec3(floor(d*256.)/256.,fract(d*256.),1.);}
