shader_type canvas_item;
render_mode unshaded;
uniform sampler2D scene_plate:filter_linear,repeat_disable;
uniform vec2 focus;
uniform float moment;

void fragment(){
 float p=moment;
 vec2 scale=SCREEN_PIXEL_SIZE/max(SCREEN_PIXEL_SIZE.x,SCREEN_PIXEL_SIZE.y);
 vec2 off=(UV-focus)/scale;
 float edge=smoothstep(.093,.62,length(off*vec2(.91,.87)));
 float shock=smoothstep(.0,.18,p)*(1.-smoothstep(.22,.64,p));
 float after=smoothstep(.31,.49,p)*(1.-smoothstep(.51,.88,p));
 float swell=shock+.38*after;
 float sway=shock-.55*after;
 float tilt=.031*sway;
 vec2 tangent=vec2(-off.y,off.x);
 vec2 at=UV+scale*(tilt*tangent-.022*swell*off+vec2(.011,-.005)*sway);
 vec2 slip=scale*(vec2(.026,-.011)+.026*tangent+.024*off)*sway;
 vec2 blur=scale*(off*.021+tangent*.008)*swell;
 vec3 base=texture(scene_plate,at).rgb;
 vec3 soft=(texture(scene_plate,at+blur).rgb+texture(scene_plate,at-blur).rgb+
            texture(scene_plate,at+blur*.46).rgb+texture(scene_plate,at-blur*.46).rgb)*.25;
 vec3 ghost=texture(scene_plate,at-slip).rgb;
 vec3 c=mix(base,soft,edge*.86);
 c=mix(c,ghost,edge*swell*.39);
 float luma=dot(c,vec3(.27,.65,.08));
 c=mix(c,vec3(luma)*vec3(.87,.96,1.05),swell*(.14+.48*edge));
 float lid=smoothstep(.06,.19,p)*(1.-smoothstep(.19,.37,p));
 float shade=smoothstep(.23,.62,abs(UV.y-.47)+.16*lid+.155*pow(abs(UV.x-.5)*2.,2.));
 c*=1.-(.39*swell+.34*lid)*shade;
 // A soft eyelid crossing the light, with a narrow warm afterimage.
 float close=abs(UV.y-.46+.08*sway*(UV.x-.45))+.235*(UV.x-.5)*(UV.x-.5);
 float blink=smoothstep(.05,.163,p)*(1.-smoothstep(.163,.31,p));
 c*=1.-.78*blink*smoothstep(.08,.43,close+.062*blink);
 c+=vec3(.091,.06,.024)*max(ghost.r-.46,0.)*edge*shock;
 c+=vec3(.13,.079,.024)*after*smoothstep(.24,.88,luma);
 COLOR=vec4(c,1.);
}
