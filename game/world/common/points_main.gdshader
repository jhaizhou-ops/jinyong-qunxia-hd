shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, ambient_light_disabled, fog_disabled;
// three 的 PointsMaterial（正交相机下不随距离缩放：点大小 = size 像素）；加色混合、不写深度
uniform vec3 color;
uniform float opacity;
uniform float size;
uniform bool attenuate;
uniform bool useMap;
uniform sampler2D map : filter_linear_mipmap, repeat_disable;
void vertex(){POINT_SIZE=size;}
void fragment(){vec4 t=useMap?texture(map,POINT_COORD):vec4(1.);ALBEDO=color*t.rgb;ALPHA=opacity*t.a;}
