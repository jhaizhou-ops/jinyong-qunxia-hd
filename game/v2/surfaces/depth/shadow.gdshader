shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, ambient_light_disabled, fog_disabled;

#define LAB_DEPTH
#define LAB_SUN
uniform bool lab_lite;
#include "res://v2/surfaces/depth/vertex.gdshaderinc"
#include "res://v2/surfaces/depth/coverage.gdshaderinc"

void fragment() {
    vec4 card;
    if (!lab_visible(FRAGCOORD.xy, VIEWPORT_SIZE, FRONT_FACING, card)) discard;
    float z = 256.0*clamp((_pz - camNear)/(camFar - camNear),0.0,1.0);
    ALBEDO = vec3(floor(z)/256.0,fract(z),1.0);
}
