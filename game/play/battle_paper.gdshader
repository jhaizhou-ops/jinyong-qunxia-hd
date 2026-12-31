shader_type canvas_item;
render_mode unshaded;
// Blue-green silk, lit landscape and the live character cutout share one surface.
uniform sampler2D mountain : source_color,filter_linear_mipmap;
uniform sampler2D character : source_color,filter_linear_mipmap;
uniform vec2 extent;
uniform vec2 landscape;
uniform vec4 portrait;
uniform vec4 selected_box;
uniform float focus_time=1.;
uniform float arrival;
uniform float moment;
uniform bool has_face=false;
uniform bool tray=false;
float hash(vec2 v){
 vec3 h=fract(v.xyx*vec3(.1031,.103,.0973));
 h+=dot(h,h.yzx+33.33);
 return fract((h.x+h.y)*h.z);
}
void fragment(){
 vec2 p=UV*extent;
 vec2 q=p/landscape;
 float weave=hash(floor(p*1.37));
 vec2 fiber=vec2(.51+.43*UV.x,.51+.43*UV.y);
 vec3 lake=texture(mountain,fiber).rgb;
 vec3 ground=vec3(.039,.094,.127)+lake*vec3(.115,.142,.152);
 ground+=vec3(.016,.064,.057)*smoothstep(.29,1.,UV.y);
 ground+=(weave-.5)*.021;
 // The lowest wash of hills is printed into the silk behind the controls.
 vec2 hills=vec2(UV.x*.86+.14,clamp(.87-(1.-UV.y)*(tray?.64:1.87),.39,.94));
 float horizon=smoothstep(tray?.36:.69,.98,UV.y);
 ground+=texture(mountain,hills).rgb*horizon*.17;
 vec3 art=texture(mountain,clamp(q,vec2(.0),vec2(1.))).rgb;
 float mount=1.-smoothstep(.54,1.,q.y+.027*(weave-.5));
 if(tray){
  // Keep the data column legible over the bright paper moon in portrait layouts.
  mount*=1.-smoothstep(.53,1.,q.x);
  if(!has_face)mount*=.72*(1.-smoothstep(.09,.34,q.x));
  else if(extent.x<1090.)mount*=1.-.91*smoothstep(.18,.34,q.x);
  else mount*=1.-.63*smoothstep(.23,.44,q.x);
 }
 float glaze=smoothstep(.32,.78,q.x)*.55+smoothstep(.34,.98,q.y)*.26;
 vec3 col=mix(ground,mix(art,ground,glaze),mount);
 if(has_face){
  vec2 uv=(p-portrait.xy)/portrait.zw;
  vec2 st=clamp(uv,.0,1.);
  vec4 fig=texture(character,st);
  float feather=smoothstep(.0,.064,uv.x)*(1.-smoothstep(.90,1.,uv.x));
  feather*=smoothstep(.0,.03,uv.y)*(1.-smoothstep(.75+.05*lake.g,1.,uv.y+.023*(weave-.5)));
  if(tray && extent.x>=1090.)feather*=1.-smoothstep(.64,.97,uv.x)*smoothstep(.43,.68,uv.y);
  float a=smoothstep(.23,.96,fig.a)*feather;
  col=mix(col,fig.rgb*vec3(1.025,1.012,.997),a);
 }
 float light=exp(-pow(abs(p.y-mix(-22.,landscape.y+43.,arrival))/44.,2.));
 col+=vec3(.08,.058,.026)*light*mount;
 if(selected_box.z>.0){
  vec2 focus=(p-selected_box.xy)/selected_box.zw;
  float pulse=exp(-4.*dot(focus-.5,focus-.5));
  col+=vec3(.169,.114,.036)*pulse*(.88+.09*sin(moment*2.1)+.8*(1.-focus_time));
 }
 float dist=min(min(p.x,extent.x-p.x),min(p.y,extent.y-p.y));
 col*=.72+.28*smoothstep(.0,15.,dist);
 COLOR=vec4(col,.982);
}
