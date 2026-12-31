shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, ambient_light_disabled, fog_disabled, blend_mix, depth_draw_never;
// Shared by both editions of the inn and both qualities. A translucent
// plume must not write the auxiliary occluder surface.
uniform bool depth_only = false;
uniform float clock;
void vertex() {
    vec4 p = (VIEW_MATRIX * MODEL_MATRIX) * vec4(0.,VERTEX.y,0.,1.);
    p.x += VERTEX.x;
    POSITION = PROJECTION_MATRIX * p;
}
void fragment() {
    if (depth_only) discard;
    float h = UV.y;
    float phase = h*15. - clock*2.43;
    float x = (UV.x-.5)*2.;
    float a = x + .154*sin(phase);
    float b = x - .315*cos(phase*1.14);
    float plume = .57*exp(-a*a*10.) + .29*exp(-b*b*33.);
    ALBEDO = vec3(.91,.868,.774);
    ALPHA = plume*(1.-smoothstep(.38,1.,h))*(.84+.14*sin(phase+.24));
}
