shader_type canvas_item;
render_mode unshaded;
// A single cropped pre-departure image. The world beneath it is always live.
uniform float progress = 0.;
uniform vec2 pivot;
uniform vec2 tiles;
uniform float direction;
void fragment(){
 vec2 p=(UV-pivot)*tiles;
 float a=progress;
 float curl=sin(4.*p.y+2.7*p.x+a*1.6)*.054+sin(p.x*11.-3.*p.y)*.019;
 float flow=clamp(.48-.075*p.y+.14*p.x*direction+curl,.24,.72);
 float erase=smoothstep(flow-.28,flow+.28,a);
 float mist=1.-smoothstep(.74,1.78,length(p*vec2(.89,1.)));
 float alpha=mix(1.-smoothstep(0.,.54,a),1.-erase,mist);
 float feather=smoothstep(0.,.09,min(min(UV.x,1.-UV.x),min(UV.y,1.-UV.y)));
 vec3 c=texture(TEXTURE,UV).rgb;
 float edge=4.*erase*(1.-erase);
 c=mix(c,c*vec3(1.08,1.,.87)+vec3(.095,.06,.015),edge*mist);
 COLOR=vec4(c,alpha*feather);
}
