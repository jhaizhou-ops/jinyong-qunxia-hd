shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform sampler2D cloud_sheet : filter_linear_mipmap, repeat_disable;
varying float seed;
void vertex(){
 vec2 eye=normalize(INV_VIEW_MATRIX[2].xz);
 seed=VERTEX.x*.17+VERTEX.z*.45;
 VERTEX.xz+=vec2(eye.y,-eye.x)*CUSTOM2.x;
 VERTEX.y+=CUSTOM2.y;
}
void fragment(){
 vec4 vapour=texture(cloud_sheet,UV);
 float a=clamp((vapour.a-.04)*.45,0.,.43);
 ALBEDO=mix(vec3(.45,.62,.68),vec3(.91,.94,.953),vapour.g);
 ALPHA=a*(.83+.14*sin(seed));
}
