shader_type canvas_item;
render_mode unshaded;
uniform int light_count;
uniform vec4 sources[4];
uniform vec4 pigments[4];
// Both meshes use one pose material. A private alpha tag on the second
// mesh selects the projection pass without a canvas instance UBO (GLES).
uniform vec4 projection=vec4(0.);
varying float shadow_pass;
uniform vec4 map_pose;
uniform vec2 anchor_xy;
uniform vec2 sun_axis;
uniform vec3 ambient_sky=vec3(1.);
uniform vec3 sun_color=vec3(1.);
uniform vec3 ambient_floor;
uniform mat4 solar_matrix;
uniform sampler2D solar_map:filter_nearest,repeat_disable;
uniform bool use_sun=false;
uniform float plane_y;
uniform vec2 dims;
uniform vec2 origin;
uniform float scale_art=1.;
uniform bool skin;
uniform vec4 segments[16];
uniform vec4 basis[16];
uniform vec2 shift[16];
uniform float gain;
uniform float impulse;
uniform float side;
uniform vec2 light_at;
uniform vec3 tint;
uniform float hit;
// Auxiliary depth from the orthographic HD scene. Keep a faint silhouette
// at an obstruction, so a selectable actor never vanishes behind a prop.
uniform bool use_world_depth=false;
uniform sampler2D world_depth : filter_nearest,repeat_disable;
uniform vec2 world_window;
uniform float foot_depth;
uniform float rise_depth;
uniform float cut_strength;
uniform float presence = 1.0;
uniform float shade_back = 0.0;
uniform float residue;
uniform float pulse_clock;
uniform int element;
uniform vec4 bearing;
uniform vec4 gait;
uniform float robe;
uniform vec4 condition;
uniform vec4 held_line;
uniform vec2 shoulder;
uniform vec2 hip;
uniform vec2 head_lag;
uniform float shadow;
uniform float level;
uniform float foot_y;
uniform float height;
uniform bool has_blade;
varying vec2 loc;
// The fracture wave reaches pieces closest to the contact first. Every
// triangle starts exactly on the original skinned surface and lands on its
// own point on the isometric ground plane. Times are in local 60 Hz ticks.
uniform float break_tick=-1.;
uniform vec2 drive;
uniform float scatter_seed;
uniform float scatter_ground;
uniform vec2 contact_at;
uniform float glint;
uniform float soft_flash;
uniform float scar;
uniform float scar_angle;
varying vec4 chip;
varying vec3 edge_dist;
float random_chip(vec2 a){
 vec3 x=fract(vec3(a.xyx)*vec3(.1031,.103,.0973));
 x+=dot(x,x.yzx+31.32);
 return fract((x.x+x.y)*x.z);
}
vec2 crumble(vec2 skin_pos,vec2 centroid,vec2 source_uv,out vec4 params){
 vec2 p=(centroid*dims-origin)*scale_art;
 vec2 diff=p-contact_at;
 float u=random_chip(centroid*329.41+scatter_seed);
 float v=random_chip(centroid*547.1+scatter_seed+7.);
 float m=random_chip(centroid*958.79+scatter_seed*.5);
 float delay=min(8.5,length(diff)*.017+1.9*u);
 float t=max(.0,break_tick-delay);
 vec2 rel=(source_uv-centroid)*dims*scale_art;
 vec2 pivot=skin_pos-rel;
 float outward=(.56+u*.58);
 vec2 force=drive*outward+normalize(diff+vec2(.01))*(3.+5.*v);
 float vx=force.x+10.*(m-.5);
 float vy=-2.-v*9.+force.y*.44;
 float gravity=.95+u*.48;
 float plane=scatter_ground+(m-.5)*109.+drive.y*(4.+6.*v);
 float altitude=max(0.,plane-p.y);
 float land=(sqrt(vy*vy+2.*gravity*altitude)-vy)/gravity;
 float air=min(t,land);
 float b=max(.0,t-land);
 float bounce=clamp((land*gravity+vy)*(.09+.185*m),1.,9.);
 float lift=max(.0,bounce*b-.5*gravity*b*b);
 float rest=smoothstep(.0,7.,b);
 float alive=1.-smoothstep(7.+5.*v,16.+6.*u,b);
 float stride=(1.-exp(-air*.047))*21.3+min(b,14.)*.22;
 vec2 ballistic=vec2(vx*stride,vy*air+.5*gravity*air*air-lift);
 vec2 pos=pivot+ballistic;
 if(t>=land)pos.y=plane-lift;
 float a=(m-.51)*.51*(air+min(b,9.));
 mat2 rot=mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)));
 float shrink=mix(1.,.73+.5*v,smoothstep(.0,16.,t))*mix(.34,1.,alive);
 vec2 flake=rot*rel*shrink;
 flake.y*=mix(1.,.64,rest);
 flake.x*=mix(1.,.77+.23*cos(t*.43+v*4.),smoothstep(.0,9.,t));
 params=vec4(alive,exp(-abs(break_tick-delay-1.)*.39),rest,m);
 return pos+flake;
}
void vertex(){
 vec2 centroid=VERTEX/1024.+.5;
 shadow_pass=abs(COLOR.a-.5)<.01?1.:0.;
 edge_dist=COLOR.rgb;
 chip=vec4(1.,.0,.0,.0);
 highp vec2 p=UV*dims-origin;
 float shaft=0.;
 if(skin && (abs(gain)>.00001 || abs(impulse)>.00001)){
  highp vec2 motion=vec2(0.);highp float total=0.;
  float metal=0.;
  vec2 weapon_motion=vec2(0.);
  for(int i=0;i<16;i++){
   vec2 a=segments[i].xy;
   vec2 b=segments[i].zw;
   vec2 v=b-a;
   float u=clamp(dot(p-a,v)/max(1.,dot(v,v)),0.,1.);
   vec2 e=p-(a+u*v);
   float spread=(i<3?43.:(i<9?29.:35.));
   if(i==15)spread=has_blade?28.:6.;
   float w=1./(1.+dot(e,e)/(spread*spread));
   w=w*w*w;
   vec4 r=basis[i];
   vec2 rigid=vec2(dot(r.xy,p),dot(r.zw,p))+shift[i];
   if(i==15 && has_blade && dot(v,v)>3600.) {
    // Suppress bending along the exposed blade. Keep the grip coupled to the wrist.
    metal=(1.-smoothstep(9.,23.,length(e)))*smoothstep(.03,.22,u);
    if(gait.w>0.){
     // Extend a vertical staff through the grip, including the unmarked butt.
     float near_side=smoothstep(22.,55.,abs(a.x))*smoothstep(52.,108.,abs(v.y)-abs(v.x));
     shaft=max(1.-smoothstep(16.,54.,length(e)),near_side*smoothstep(.65,.97,p.x*sign(a.x)/max(30.,abs(a.x))));
     metal=max(metal,shaft);
    }
    weapon_motion=rigid;
   }
   motion+=rigid*w;
   total+=w;
  }
  float foot_pin=gait.w>0.?1.:1.-smoothstep(-38.,-1.,p.y-foot_y);
  vec2 shift0=motion/max(.00001,total);
  if(gait.w>0.){
   float cloth=robe*(1.-smoothstep(60.,210.,foot_y-p.y));
   vec2 drift=vec2(-gait.z*(5.+2.*sin(gait.x)),3.*cos(gait.x))*gait.y;
   shift0=mix(shift0,drift,cloth*.63);
  }
  p+=mix(shift0,weapon_motion,metal)*gain*mix(foot_pin,1.,metal);
  float chest=smoothstep(0.,max(40.,height*.63),foot_y-p.y);
  p+=vec2(12.*side,4.)*impulse*mix(chest,1.,metal);
 }
 // Feet stay on the ground. Translate a rigid blade with the wrist, then let head and rib cage lag.
 vec2 bt=p*scale_art;
 if(gait.y>0.){
  float cycle=gait.x;
  float effort=gait.y;
  float ahead=bt.x*gait.z;
  float down=1.-smoothstep(.07,.51,-bt.y/330.);
  float curve=sin(2.*cycle-ahead*.023);
  if(gait.w==2.){
   // The wave travels from neck to tail. The head leads on a quiet line.
   float tail=1.-smoothstep(-170.,140.,ahead);
   bt+=vec2(-gait.z*.53,1.)*curve*effort*(3.+tail*18.);
  }else if(gait.w==3.){
   float tip=1.-smoothstep(-220.,40.,ahead);
   bt.y+=effort*curve*(4.+tip*20.);
   bt.x+=effort*gait.z*down*sin(cycle+sign(ahead)*1.57)*16.;
  }else if(gait.w==4.){
   float leg=sin(2.*cycle+ahead*.047);
   bt+=effort*down*vec2(gait.z*leg*16.,-11.*max(0.,leg));
  }else if(gait.w==5.){
   float launch=sin(2.*cycle);
   bt.y+=effort*(launch*down*16.+ahead*.09*launch);
   bt.x+=effort*gait.z*launch*(1.-smoothstep(-80.,106.,ahead))*21.;
  }else{
   float edge=smoothstep(47.,110.,abs(bt.x))*(1.-smoothstep(180.,252.,abs(bt.x)));
   float hem=smoothstep(18.,61.,-bt.y)*(1.-smoothstep(115.,198.,-bt.y));
   bt+=vec2(-gait.z*(9.+5.*curve),curve*5.)*edge*hem*effort*(1.-shaft);
  }
 }
 float lift=smoothstep(24.,181.,-bt.y);
 float rib=smoothstep(108.,267.,-bt.y);
 float skull=smoothstep(265.,364.,-bt.y);
 if (has_blade && skin) {
  vec4 blade=segments[15];
  vec2 line=blade.zw-blade.xy;
  float along=clamp(dot(p-blade.xy,line)/max(dot(line,line),1.),0.,1.);
  float held=1.-smoothstep(8.,29.,length(p-blade.xy-along*line));
  rib=mix(rib,1.,held);
  lift=mix(lift,1.,held);
  skull*=1.-held;
 }
 VERTEX=bt+lift*mix(hip,shoulder,rib)+skull*head_lag;
 // Idle posture bends through the hips. A blade follows the wrist as a rigid body.
 if(dot(bearing,bearing)>.00001 || condition.z>.0){
  vec2 grip=held_line.xy;
  vec2 steel=held_line.zw-grip;
  float u=clamp(dot(bt-grip,steel)/max(1.,dot(steel,steel)),0.,1.);
  float metal=step(100.,dot(steel,steel))*(1.-smoothstep(10.,33.,length(bt-grip-u*steel)));
  float waist=smoothstep(21.,251.,-bt.y);
  float neck=smoothstep(239.,345.,-bt.y);
  vec2 step0=bearing.xy*waist+bearing.zw*neck;
  if(dot(steel,steel)>100.){
   // Some guards put the supporting wrist in the middle of a horizontal blade.
   // Move both hands and the whole upper body in one rigid frame, bending
   // through the knees below it. The tip must not kink at the second wrist.
   float bow=clamp(bearing.w*.0055,0.,.095)*sign(steel.x)*smoothstep(.0,110.,abs(steel.x));
   vec2 arm=bt+vec2(0.,200.);
   vec2 pivot=mat2(vec2(cos(bow),sin(bow)),vec2(-sin(bow),cos(bow)))*arm-arm;
   float bend=smoothstep(9.,185.,-bt.y);
   float stance=max(bend,metal*smoothstep(85.,177.,abs(bt.x)));
   step0=(bearing.xy*.73+bearing.zw*.21+pivot)*stance;
  }
  VERTEX+=step0;
  // At peak inner force only the loose outer hem lifts. Pin feet, grip and weapon.
  if(condition.z>.0){
   float hem=smoothstep(31.,74.,-bt.y)*(1.-smoothstep(104.,171.,-bt.y));
   hem*=smoothstep(31.,98.,abs(bt.x))*(1.-metal)*(1.-smoothstep(149.,219.,abs(bt.x)));
   float flutter=sin(.052*bt.x+.032*bt.y-condition.w);
   VERTEX+=vec2(sign(bt.x)*(3.+2.5*flutter),-5.+3.*flutter)*hem*condition.z;
  }
 }
 loc=VERTEX;
 if(break_tick>=0.){
  VERTEX=crumble(VERTEX,centroid,UV,chip);
  loc=VERTEX;
 }
 if(shadow_pass>.5){
  float altitude=max(0.,projection.z-VERTEX.y);
  VERTEX=vec2(VERTEX.x,projection.z)+projection.xy*altitude;
 }
}
float sunlight(vec2 p){
 if(!use_sun)return 1.;
 float width=(p.x-anchor_xy.x)/404.;
 float vertical_px=max(0.,(anchor_xy.y-p.y)/247.4);
 vec2 ground=vec2(anchor_xy.y+.5*anchor_xy.x,anchor_xy.y-.5*anchor_xy.x)/202.;
 vec3 world=vec3(ground.x+width,plane_y+vertical_px,ground.y-width);
 vec3 uv=(solar_matrix*vec4(world,1.)).xyz*.5+.5;
 vec2 uv0=vec2(uv.x,1.-uv.y);
 vec2 packed_z=texture(solar_map,uv0).rg;
 return smoothstep(-.002,.001,packed_z.x+packed_z.y/256.-uv.z+.0011);
}
void fragment(){
 vec4 src=texture(TEXTURE,UV);
 vec2 point=map_pose.xy+loc*map_pose.zw;
 if(shadow_pass>.5){
  float vertical_px=clamp((projection.z-loc.y)/420.,0.,1.);
  vec2 off=vec2(1.+vertical_px*4.)/dims;
  float shade=src.a*.32+.17*(texture(TEXTURE,UV+off).a+texture(TEXTURE,UV-off).a+texture(TEXTURE,UV+vec2(off.x,-off.y)).a+texture(TEXTURE,UV-vec2(off.x,-off.y)).a);
  COLOR=vec4(.038,.054,.085,shade*projection.w*(1.-vertical_px*.44)*(.38+.62*sunlight(point)));
 }else{
 vec2 q=loc-light_at;
 float d=length(q);
 float f=exp(-.0078*d)*level;
 vec2 px=vec2(2.3)/dims;
 float le=texture(TEXTURE,UV-vec2(px.x,0.)).a;
 float ri=texture(TEXTURE,UV+vec2(px.x,0.)).a;
 float up=texture(TEXTURE,UV-vec2(0.,px.y)).a;
 float dn=texture(TEXTURE,UV+vec2(0.,px.y)).a;
 vec2 grad=vec2(le-ri,up-dn);
 float rim=max(0.,dot(grad,-q/max(d,1.)));
 float l=dot(src.rgb,vec3(.28,.6,.12));
 vec3 rgb=src.rgb*vec3(.94,.985,1.04)*(1.-shadow*.25);
 if(map_pose.z>0.){
  float high=clamp((anchor_xy.y-point.y)/410.,0.,1.);
  float sun=sunlight(point);
  vec2 face=vec2(clamp(loc.x/145.,-1.,1.),-.45);
  float facing=clamp(.51+.43*dot(face,sun_axis),.03,1.);
  float metal=smoothstep(.51,.87,l)*(1.-smoothstep(.09,.33,abs(src.r-src.b)));
  vec3 sky=mix(ambient_sky,vec3(1.),.53);
  vec3 key=mix(sky*.76,sun_color*1.13,sun*(.34+.63*facing));
  rgb*=key*(.94+.10*high);
  rgb+=ambient_floor*(1.-high)*(.055+.13*l);
  rgb+=sun_color*max(0.,dot(grad,sun_axis))*(.08+.21*sun+.15*metal);
  vec3 local=vec3(0.);
  for(int j=0;j<min(light_count,4);j++){
   vec2 ray=sources[j].xy-point;
   float dist=length(ray);
   float glow=max(0.,1.-dist/(sources[j].w*1.45));
   vec2 dir=ray/max(1.,dist);
   float edge=max(0.,dot(grad,dir));
   float specular=metal*pow(max(0.,dot(dir,normalize(face))),7.);
   local+=pigments[j].rgb*glow*glow*sources[j].z*(.09+.53*l+.64*edge+.36*specular);
  }
  rgb+=(1.-exp(-local))*(1.-min(vec3(.68),rgb*.54));
 }else{
  rgb+=vec3(.09,.18,.24)*max(0.,dot(grad,vec2(-.5,-.8)));
 }
 rgb+=tint*f*(.074+l*.66+rim*1.16);
 if(has_blade && src.a<.88 && src.b>src.r && l>.42){
  rgb+=tint*level*.38;
 }
 rgb=mix(rgb,mix(vec3(1.),tint,.68),hit*.095);
 if(residue>.001){
  float h=clamp(-loc.y/420.,0.,1.);
  float wave=.5+.5*sin(8.*h-pulse_clock*.3+loc.x*.013);
  float facets=fract(sin(dot(floor(loc/9.),vec2(32.21,14.7)))*1328.21);
  vec3 treated=rgb;
  if(element==1){
   treated=rgb*.46+vec3(1.,.235,.033)*(.20+.38*wave+rim*.77)*(.58+facets*.53);
  }else if(element==2){
   float frost=smoothstep(.0,.31,1.21-h+facets*.33-.98*exp(-.17*pulse_clock));
   treated=mix(rgb,vec3(.10,.44,.75)+vec3(.63,.80,.91)*(.44*l+.18*facets+rim*.72),frost);
  }else if(element==3){
   float arc=step(.47,sin(pulse_clock*1.39));
   treated=rgb*.27+vec3(.37,.55,1.)*(rim*1.23+arc*(wave*.78+.21));
  }else if(element==4){
   treated=rgb*.38+tint*(.22+.22*wave+rim*.65);
  }else if(element==5){
   treated=rgb*.4+vec3(.49,.77,.11)*(.24+.24*wave+.41*rim);
  }else if(element==6){
   treated=rgb*vec3(1.,.64,.69)+vec3(.86,.13,.17)*(.12+.21*wave+rim*.56);
  }else if(element==7){
   treated=rgb+tint*(.24+.31*wave+rim*.49);
  }else{
   treated=rgb+tint*(.12*wave+rim*.54);
  }
  rgb=mix(rgb,treated,residue*.82);
 }
 if(break_tick<.0){
  float toxin=condition.x;
  float pallor=min(1.,condition.y*.34+toxin*.39);
  rgb=mix(rgb,vec3(l*.96,l,l*.94),pallor);
  float skinmask=smoothstep(.04,.23,src.r-src.b)*smoothstep(.24,.63,l);
  rgb*=1.-toxin*vec3(.21,.028,.29)*(.37+skinmask*.63);
  rgb+=toxin*vec3(.095,.18,.026)*(length(grad)*.55+skinmask*.44);
  rgb+=condition.z*tint*(.078+.28*rim)*(.5+.5*cos(loc.y*.029-condition.w*3.));
 }
 if(glint>.0){
  float glare=glint*(1.-.7*soft_flash);
  vec3 hot=mix(vec3(1.,.96,.81),tint,.21);
  rgb=mix(rgb,hot,clamp(glare*(.74+.26*l),.0,1.));
  rgb+=hot*glare*(.12+.49*rim);
 }
 if(scar>.0){
  vec2 v=vec2(cos(scar_angle),sin(scar_angle));
  float line=abs(dot(loc-contact_at,vec2(-v.y,v.x)));
  float z=exp(-line*.084)*scar;
  rgb=mix(rgb,vec3(1.,.91,.69),z)+tint*z*.33;
 }
 if(break_tick>=.0){
  rgb=mix(rgb,src.rgb,clamp(.24+chip.z*.45,.0,1.));
  float rim_chip=1.-smoothstep(.018,.116,min(min(edge_dist.r,edge_dist.g),edge_dist.b));
  rgb=mix(rgb,vec3(1.,.84,.44),chip.y*(.13+.38*rim_chip));
  rgb+=chip.y*mix(tint,vec3(1.,.66,.23),.63)*(.17+rim_chip*.91);
  rgb*=1.-chip.z*.18;
  rgb+=vec3(1.,.68,.32)*smoothstep(.78,.99,chip.w)*(.31+.58*chip.z);
  src.a*=chip.x;
 }
 if(hit>.05 && src.a<.44 && break_tick<0.){
  rgb=vec3(.07,.025,.025);
  src.a=max(src.a,hit*max(max(le,ri),max(up,dn)));
 }
 rgb=mix(rgb,rgb*vec3(.52,.61,.69),shade_back);
 if(use_world_depth){
   vec2 dt=texture(world_depth,(SCREEN_UV-.5)*world_window+.5).rg;
   float z=dt.r+dt.g/256.;
   float actor_z=foot_depth+loc.y*rise_depth;
   float behind=smoothstep(.31,1.12,(actor_z-z)*170.);
   src.a*=1.-cut_strength*behind;
 }
 COLOR=vec4(rgb,src.a*presence);
}
}
