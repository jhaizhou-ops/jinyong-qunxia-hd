shader_type canvas_item;
render_mode unshaded;
// The live scene, not a screen copy: leave text, controls and portraits sharp.
uniform sampler2D scene_plate : filter_linear,repeat_disable;
uniform vec2 focus;
uniform float moment;
uniform float weight;
uniform float shade;
uniform float warmth;
uniform float trauma;
uniform float scent;
void fragment(){
 vec2 px=SCREEN_PIXEL_SIZE;
 float short_side=min(1./px.x,1./px.y);
 vec2 delta=UV-focus;
 vec2 pos=delta/(px*short_side);
 float edge=smoothstep(.045,.82,length(pos*vec2(1.,1.18)));
 float phase=moment*5.4;
 float tilt=.009*weight*sin(phase-.7);
 vec2 uv=focus+(mat2(vec2(1.,tilt),vec2(-tilt,1.))*pos)*(px*short_side)*(1.-.024*weight);
 uv+=weight*vec2(.002*sin(phase+.42),.003*cos(phase-.8));
 // Slightly unequal tangential samples break up the doubled edges.
 vec2 radial=(pos+.075*vec2(cos(phase),sin(phase)))*(.009+.007*edge);
 vec2 side=vec2(-radial.y,radial.x)*.43;
 vec2 radius=px*short_side*weight;
 vec2 a=(radial+vec2(.0018,.0004))*radius;
 vec2 b=(side+vec2(-.0006,.0016))*radius;
 uv+=trauma*weight*px*short_side*(.046*pos+.012*vec2(sin(phase*7.),0.));
 vec3 sharp=texture(scene_plate,uv).rgb;
 vec3 col=sharp*.20;
 col+=.15*(texture(scene_plate,uv+a*.54+b*.51).rgb+texture(scene_plate,uv-a*.58-b*.41).rgb);
 col+=.15*(texture(scene_plate,uv+a*.43-b*.78).rgb+texture(scene_plate,uv-a*.4+b*.81).rgb);
 col+=.10*(texture(scene_plate,uv+a).rgb+texture(scene_plate,uv-a*1.04).rgb);
 float luma=dot(col,vec3(.27,.64,.09));
 col=mix(col,vec3(luma),weight*(.07+.13*edge));
 col*=1.-weight*(.04+.43*edge+shade*.22);
 col+=weight*vec3(.017,.019,.036)*edge;
 col+=warmth*weight*vec3(.15,.094,.044)*smoothstep(.22,.85,luma);
 col+=weight*edge*(max(scent,0.)*vec3(.088,.008,.024)+max(-scent,0.)*vec3(.012,.046,.028));
 col+=trauma*weight*edge*vec3(.09,.078,.054)*exp(-4.*moment);
 COLOR=vec4(col,1.);
}
