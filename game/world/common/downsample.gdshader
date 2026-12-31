shader_type canvas_item;
render_mode blend_disabled;
// 主画面 mip 链：目标像素中心落在上一级 2×2 块中心，双线性一次取样 = 盒式平均（同 WebGL 生成 mipmap）
uniform sampler2D src : filter_linear, repeat_disable;
void fragment(){COLOR=vec4(texture(src,SCREEN_UV).rgb,1.);}
