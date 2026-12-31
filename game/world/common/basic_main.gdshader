shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled, ambient_light_disabled, fog_disabled;
// three 的 MeshBasicMaterial（飘絮）：写入渲染目标的是线性工作空间颜色
uniform vec3 color;
void fragment(){ALBEDO=color;}
