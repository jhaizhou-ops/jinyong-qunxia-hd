shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, ambient_light_disabled, fog_disabled;
// 主角剪影（hero3d.js silhouette：白色 MeshBasicMaterial，透明背景）
void fragment(){ALBEDO=vec3(1.);ALPHA=1.;}
