shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, ambient_light_disabled, fog_disabled;

#define LAB_DEPTH
uniform bool lab_lite;
#include "res://v2/surfaces/depth/vertex.gdshaderinc"
#include "res://v2/surfaces/depth/coverage.gdshaderinc"

void fragment() {
    vec4 card;
    if (!lab_visible(FRAGCOORD.xy, VIEWPORT_SIZE, FRONT_FACING, card)) discard;
    float tag = (lab_id == 4 || lab_id == 14 || lab_id == 15 || lab_id == 46) && abs(vInfo.x - 12.0) < 0.5 ? 0.4 : 1.0;
    if (lab_id==5 && abs(vInfo.x-61.)<.5 && vColor.z<.5) tag=.4;
    float z = 256.0*clamp((_pz - camNear)/(camFar - camNear),0.0,1.0);
    ALBEDO = vec3(floor(z)/256.0,fract(z),tag);
}
