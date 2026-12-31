shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, ambient_light_disabled, fog_disabled;

// Actor shadow casters always have material 12. The original branch for
// material 19 (foliage) could never clip an actor or read its atlas.
uniform float camNear;
uniform float camFar;
varying float eye_depth;

void vertex(){
 vec3 p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
 POSITION=PROJECTION_MATRIX*VIEW_MATRIX*vec4(p,1.);
 vec4 eye=INV_PROJECTION_MATRIX*POSITION;
 eye_depth=-eye.z/eye.w;
}

void fragment(){
 float d=clamp((eye_depth-camNear)/(camFar-camNear),0.,1.);
 ALBEDO=vec3(floor(d*256.)/256.,fract(d*256.),1.);
}
