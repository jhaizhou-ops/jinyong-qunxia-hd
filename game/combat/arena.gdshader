shader_type canvas_item;
render_mode unshaded;
uniform bool landscape=false;
uniform sampler2D fringe : filter_linear, repeat_disable;
uniform sampler2D cave_atlas : filter_linear_mipmap, repeat_disable;
uniform bool has_cave_atlas=false;
// Mirror individual cells of the exploration cave atlas, not the full atlas.
vec3 shelf(float slot,vec2 q){
 vec2 cell=vec2(mod(slot,4.),floor(slot*.25));
 return texture(cave_atlas,(cell+.012+.976*(1.-abs(mod(q,2.)-1.)))*.25).rgb;
}
uniform sampler2D venue_color:filter_linear,repeat_disable;
uniform sampler2D venue_depth:filter_nearest,repeat_disable;
uniform sampler2D weaving:source_color,filter_linear_mipmap,repeat_enable;
uniform bool has_weave=false;
uniform vec4 court;
uniform vec3 patina;
uniform int motif;
uniform int air_kind;
uniform int venue_id;
uniform float exposure=1.;
uniform vec4 world_info;

vec3 print_tone(vec3 col){
 col=max(vec3(0.),col);
 return pow(col,vec3(.88))*exposure/(1.+max(0.,exposure-1.)*col);
}
uniform bool in_scene=false;
uniform sampler2D cast_map : filter_linear,repeat_disable;
uniform int arena_id;
uniform int feature;
uniform vec3 grade=vec3(1.);
uniform vec2 extent=vec2(1280.,720.);
uniform sampler2D scenery:filter_linear,repeat_disable;
uniform sampler2D cells : filter_nearest, repeat_disable;
uniform sampler2D blended : filter_linear, repeat_disable;
uniform sampler2DArray terrain:source_color,filter_linear_mipmap,repeat_enable;
uniform sampler2D paving : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D slate : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D tuft : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D rush : source_color, filter_linear_mipmap, repeat_disable;
uniform vec2 origin;
uniform float pitch;
uniform int light_count;
uniform vec4 sources[4];
uniform vec4 pigments[4];
uniform vec2 lamp;
uniform vec3 hue;
uniform float power;
uniform float dim;
uniform float tick;
uniform vec2 focus;
uniform float light_ground;
float hash(vec2 p){
 vec3 p3=fract(vec3(p.xyx)*.1031);
 p3+=dot(p3,p3.yzx+33.33);
 return fract((p3.x+p3.y)*p3.z);
}
float noise(vec2 p){
 vec2 i=floor(p), t=fract(p);
 t=t*t*(3.-2.*t);
 return mix(mix(hash(i),hash(i+vec2(1,0)),t.x),mix(hash(i+vec2(0,1)),hash(i+1.),t.x),t.y);
}
void fragment(){
 vec2 pix=UV*extent;
 float fit=max(extent.x/1280.,extent.y/720.);
 vec2 frameUV=(pix-extent*.5)/(vec2(1280.,720.)*fit)+.5;
 vec2 pt=(pix-origin)/pitch;
 vec2 grid=vec2(pt.y-.5*pt.x,pt.y+.5*pt.x);
 vec3 c;
 if(in_scene){
  c=texture(scenery,frameUV).rgb;
  if(venue_id==82)c=print_tone(c);
 }else{
 // Invert the very same diamond transform used by the actors and cursor.

 vec2 lookup=(grid+.5)/64.;
 vec4 cell=texture(cells,lookup);
 int mat=int(round(cell.r*255.));
 vec2 local=fract(grid+.5);
 float m=noise(grid*1.7);
 float fleck=noise(grid*8.);
 float penumbra=noise(grid*.38+1.25)+.31*noise(grid*1.03);
 vec4 soil=texture(blended,lookup+vec2((fleck-.5)*.003,(m-.5)*.004));
 vec2 uv=grid*.19;
 vec2 stone_uv=grid*vec2(.19,.23);
 vec3 tile=texture(slate,stone_uv).rgb;
 vec3 flag=texture(paving,grid*.216).rgb;
 vec3 frost=texture(terrain,vec3(uv,2.)).rgb;
 vec3 moss=texture(terrain,vec3(uv,0.)).rgb;
 vec3 clay=texture(terrain,vec3(uv*.86,1.)).rgb;
 vec3 velvet=texture(terrain,vec3(grid*.227,4.)).rgb;
 vec3 cave=texture(terrain,vec3(uv,5.)).rgb;
 vec3 water=texture(terrain,vec3(uv*.61+.008*sin(tick*.04+grid.yx*3.),3.)).rgb;
 if(mat==1){
  // Soft blue daylight in the snow, keeping a value gap for white slashes.
  float ridge=clamp(frost.g*2.6-1.68,.0,1.);
  c=mix(vec3(.53,.68,.79),vec3(.87,.94,.99),ridge);
  c*=.93+.07*m;
 }else if(mat==2){
  c=mix(tile*.64,flag,.7)*vec3(.97,.91,.81);
 }else if(mat==3){
  // A continuous brocade centre with gold binding only at the outer seams.
  c=velvet*vec3(.93,.76,.73)+vec3(.052,.023,.032);
  vec2 adj=sign(local-.5)/64.;
  vec2 dist=min(local,1.-local);
  float bx=step(.002,abs(texture(cells,lookup+vec2(adj.x,0.)).r-cell.r));
  float by=step(.002,abs(texture(cells,lookup+vec2(0.,adj.y)).r-cell.r));
  float seam=min(dist.x+1.-bx,dist.y+1.-by);
  float trim=1.-smoothstep(.012,.027,abs(seam-.075));
  trim+=1.-smoothstep(.008,.021,abs(seam-.153));
  c=mix(c,vec3(.87,.60,.24),trim*.78);
  c*=.65+.35*smoothstep(0.,.052,seam);
 }else if(mat==4){
  vec2 joint=min(local,1.-local);
  float r=min(joint.x,joint.y)+.027*(fleck-.5);
  c=tile*vec3(1.11,.99,.91)*(.89+.2*hash(floor(grid+.5)));
  c*=.56+.44*smoothstep(.0,.015,r);
  c+=.046*(1.-smoothstep(.01,.023,abs(r-.022)));
 }else if(mat==5){
  c=mix(cave,vec3(.28,.32,.39),.43)*.82;
 }else if(mat==6){
  c=water*vec3(.54,.85,.9);
 }else{
  float trail=smoothstep(.19,.85,soil.b+.22*(m-.5)+.16*(fleck-.5));
  c=mix(moss*vec3(.96,.94,.8),clay*vec3(1.32,1.16,1.04),trail);
 }
 // Occluded cells are read from the building mask, not screen-space shadows.
 float occ=soil.g*.27;
 float rough=.26*(m-.49)+.12*(fleck-.5);
 float obstacle=smoothstep(.31,.59,soil.g+rough);
 vec2 within=vec2(local.y-local.x,local.x+local.y-1.);
 float seed=hash(floor(grid+.5));
 vec3 rockwall=texture(terrain,vec3(grid*.58,6.)).rgb;
 vec2 sprout=vec2(.5+within.x*.83,.47+within.y*.69);
 if(seed>.5)sprout.x=1.-sprout.x;
 vec3 grassblade=texture(tuft,sprout).rgb;
 vec3 reed=texture(rush,sprout).rgb;
 if(mat==1){
  // Round the projected footprint into a snowdrift. Shade the exposed
  // lower rock face separately from the snowy crown.
  float ridges=noise(grid*3.1)*.52+.23*noise(grid*9.4)+.25*noise(grid*19.);
  float base=soil.g+.52*(ridges-.53)+.21*(m-.45);
  float slope=texture(blended,lookup+vec2(.24/64.)).g;
  float shade0=texture(blended,lookup-vec2(.16/64.)).g;
  float bank=smoothstep(.31,.55,base);
  float cap=smoothstep(.51,.76,slope+.41*(ridges-.55)+.16*(m-.5));
  vec3 crag=mix(rockwall*vec3(.67,.71,.76),rockwall*1.36,clamp(1.-shade0+.53*(ridges-.5),0.,1.));
  c*=1.-smoothstep(.12,.6,shade0)*.30;
  c=mix(c,crag,bank);
  c=mix(c,frost*vec3(.93,.99,1.)*(.93+.06*m),cap);
  occ*=.31;
 }else if(mat==0){
  c=mix(c,moss*vec3(.41,.55,.35),obstacle*.91);
  vec3 blade=seed>.34?grassblade:reed;
  float plant=smoothstep(.03,.17,max(blade.r,blade.g))*(1.-smoothstep(.59,.78,length(within)));
  c=mix(c,blade*vec3(.78,.78,.65),cell.g*plant);
 }else if(mat==2 || mat==3 || mat==4){
  float r=min(min(local.x,local.y),min(1.-local.x,1.-local.y));
  vec3 curb=tile*.61;
  curb+=vec3(.18,.16,.125)*(1.-smoothstep(.009,.019,abs(r-.046)));
  curb*=.49+.51*smoothstep(.008,.041,r);
  c=mix(c,curb,cell.g);
 }else if(mat==5){
  c=mix(c,rockwall*.74,obstacle);
 }
 // Regional paving is cut in world coordinates. All detail holds its place
 // during zoom, target previews and knockback.
 if(feature==1 || feature==2 || feature==4 || feature==11 || feature==22 || feature==26 || feature==27){
  if(feature==1 || feature==22){
   c=mix(c,moss*vec3(.69,.83,.65),.37+.18*m);
   float shafts=.5+.5*sin(grid.x*2.7+grid.y*.82+noise(grid*.5)*4.6);
   c*=.93+.09*shafts;
  }
  if(feature==2)c=mix(c,flag*vec3(.81,.76,.66),smoothstep(.38,.94,soil.b)*.61);
  if(feature==4)c=mix(c,cave*vec3(1.31,.75,.47),.16+.21*m);
  if(feature==11)c=mix(c,moss*vec3(.91,.96,.81),.34);
  if(feature==26)c=mix(c,moss*vec3(.76,.91,.76),.41);
  if(feature==27){
   float dune=noise(grid*vec2(.58,2.4))*.11+sin(12.*grid.y+grid.x*1.27+m*3.5)*.023;
   c=mix(clay,vec3(.81,.61,.37)+dune,.68)*(1.-.36*cell.g);
  }
 }
 if(feature==3 || feature==5 || feature==6 || feature==7 || feature==8 || feature==10 || feature==14 || feature==15 || feature==25 || feature==29){
  vec2 cut=grid.yx*vec2(1.05,2.17);
  cut.x+=mod(floor(cut.y),2.)*.5;
  vec2 uv0=fract(cut);
  float seam=min(min(uv0.x,1.-uv0.x),min(uv0.y,1.-uv0.y)*.56);
  float grain0=hash(floor(cut))-.5;
  vec3 paver=mix(tile,flag,.31)*(.91+.16*grain0);
  paver*=.55+.45*smoothstep(.0,.026,seam+fleck*.009);
  paver+=.083*(1.-smoothstep(.006,.022,abs(seam-.035)));
  float aged=smoothstep(.55,.92,m*.49+fleck*.13+.39*penumbra);
  if(feature==6 || feature==7 || feature==10)paver=mix(paver,moss*.66,aged);
  if(feature==5 || feature==8)paver*=1.07;
  if(feature==15 || feature==25){
   paver=mix(paver,cave,.44)*.67;
   // A grille shadow belongs by the bars, not across the entire floor.
   float bars=1.-smoothstep(.055,.107,abs(fract((grid.x-grid.y*.42)*2.12)-.5));
   float barsEdge=1.-smoothstep(.38,3.3,(texture(fringe,lookup).r-.5)*12.14);
   paver*=1.-.26*bars*barsEdge;
   paver+=vec3(.025,.043,.057)*(.56+.48*penumbra);
  }
  if((feature==3 && venue_id!=12) || feature==14){
   float braid=abs(grid.x-(feature==3?26.5:31.));
   float edging=1.-smoothstep(.026,.061,abs(braid-2.04));
   edging+=.76*(1.-smoothstep(.01,.044,abs(braid-1.88+.076*sin(grid.y*9.))));
   vec3 runner=velvet*vec3(.89,.45,.36)+vec3(.087,.014,.009);
   paver=mix(paver,runner,1.-smoothstep(2.17,2.21,braid));
   paver=mix(paver,vec3(.74,.48,.16),min(1.,edging)*.86);
  }
  if(feature==29){
   vec2 board=grid*vec2(2.2,.28);
   float knot=noise(vec2(board.x*4.5,board.y*3.));
   float gap=1.-smoothstep(.002,.023,abs(fract(board.x)-.5));
   paver=mix(cave,vec3(.48,.31,.19),.61)*(.74+knot*.43-gap*.44);
   paver+=.082*smoothstep(.45,.76,noise(board*vec2(21.,3.)));
  }
  if(mat!=6)c=mix(paver,c,cell.g*.52);
 }
 if(feature==32){
  vec2 field=abs(grid-vec2(24.,25.));
  float marking=min(abs(length(field)-3.3),min(field.y,abs(max(field.x/7.,field.y/12.)-1.)*7.));
  c=mix(c,vec3(.81,.81,.62),(1.-smoothstep(.02,.079,marking))*(.54+.23*m));
  c*=.95+.05*cos(grid.y*1.57);
 }
 if(feature==16 || feature==17 || feature==28){
  float glow0=noise(grid*.56+vec2(.0,tick*.001));
  float pool=smoothstep(.45,.94,glow0+.16*fleck);
  vec3 color0=feature==28?vec3(.94,.26,.038):feature==16?vec3(.18,.56,.76):vec3(.22,.32,.41);
  c+=color0*pool*(.26+.06*sin(tick*.08+grid.x));
  if(feature==17){
   vec2 web=fract(grid*.22)-.5;
   float a=atan(web.y,web.x+.0001);
   float spoke=1.-smoothstep(.001,.012,abs(sin(a*8.))*length(web));
   float ring=1.-smoothstep(.003,.034,abs(fract(length(web)*16.+.16*cos(8.*a))-.5));
   c+=vec3(.26,.33,.39)*max(spoke,ring)*smoothstep(.23,.76,soil.g);
  }
 }
 if(feature==21){
  vec2 st=grid-vec2(29.5,31.5);
  float r=length(st);
  float angle=atan(st.y,st.x+.00001)+.3926991;
  float arc=mod(angle,.7853982)-.3926991;
  vec2 sector=vec2(cos(arc),sin(arc))*r;
  float rings=min(abs(r-6.18),min(abs(r-5.83),abs(r-3.36)));
  float stroke=1.-smoothstep(.026,.061,rings);
  float bar=1.-smoothstep(.053,.109,abs(mod(sector.x-.02,.44)-.22));
  if(sector.x>4. && sector.x<5.28 && abs(sector.y)<1.02){
   float t=floor((angle+.0001)/.7853982)+4.;
   if(abs(sector.y)>.151||mod(floor(t/pow(2.,floor((sector.x-4.)/.44))),2.)==1.)stroke+=bar;
  }
  float disc=1.-smoothstep(2.99,3.04,r);
  float fish=step(0.,st.x);
  fish=mix(fish,1.,1.-smoothstep(1.47,1.51,length(st-vec2(0.,1.5))));
  fish=mix(fish,0.,1.-smoothstep(1.47,1.51,length(st+vec2(0.,1.5))));
  if(length(abs(st)-vec2(.0,1.5))<.38)fish=1.-fish;
  c=mix(c,mix(vec3(.09,.12,.15),vec3(.62,.57,.43),fish),disc*.43);
  c=mix(c,vec3(.73,.53,.29),stroke*(.39+.22*m));
 }
 if(arena_id==13 && mat==0 && grid.x>18. && grid.x<40. && grid.y>19. && grid.y<43.){
   vec2 v=fract(grid+.5);
   float edge=min(min(v.x,v.y),min(1.-v.x,1.-v.y));
   c=mix(tile,flag,.36)*(.56+.44*smoothstep(0.,.05,edge));
 }
 if(arena_id==16||arena_id==17||arena_id==18||arena_id==25){
   c*=1.-.78*smoothstep(.09,.82,soil.g);
   c+=vec3(.026,.038,.05)*m;
 }
 float shade=smoothstep(.24,1.05,penumbra);
 c*=mix(.74,1.08,shade)*(1.-occ);
 c+=.014*vec3(.2,.7,1.);
 }
 if(landscape){
  float fleck=noise(grid*8.);
  vec3 scene=print_tone(texture(venue_color,frameUV).rgb);
  vec2 dep=texture(venue_depth,frameUV).rg;
  float z=world_info.x+world_info.y*(dep.x+dep.y/256.);
  vec2 dx0=(frameUV-.5)*vec2(1280.,720.)*fit/pitch;
  
  float flatZ=world_info.z-1.22474487*dx0.y*world_info.w;
  float relief=(flatZ-z)*.5;
  float reach=texture(blended,(grid+.5)/64.).a;
  float edgeDist=(texture(fringe,(grid+.5)/64.).r-.5)*12.14;
  float walkable=smoothstep(.11,.65,reach+.11*(fleck-.5));
  if(feature==26){
   float shoreNoise=noise(grid*1.74)+.41*noise(grid*3.32);
   float ripple=.097*sin(.064*tick+grid.x*1.54+grid.y*.87);
   float shore=reach+.52*(shoreNoise-.72)+ripple;
   walkable=smoothstep(.16,.59,shore);
   if(shore>.13 && shore<.53)scene+=vec3(.65,.82,.83)*(.83-abs(.32-shore)*3.);
  }
  float edge=min(min(grid.x,grid.y),min(63.-grid.x,63.-grid.y));
  walkable*=smoothstep(-.95,-.1,edge);
  // Keep exploration detail on land. A wall, high step or canopy whose
  // projection would swallow a battle foot is replaced by the local floor.
  float level=1.-smoothstep(.14,.42,abs(relief));
  float y0=dot(scene,vec3(.24,.66,.10));
  float support=level*smoothstep(.052,.215,y0);
  vec2 delta=grid-court.xy;
  float r0=length(delta);
  float angle=atan(delta.y,delta.x+.00001);
  float rim=1.-smoothstep(.015,.046,abs(r0-4.69));
  float marks=0.;
  
  if(motif==2 || motif==4 || motif==3){
   float petals=motif==2?8.:motif==4?12.:5.;
   float sweep=cos(petals*angle);
   float lobe=1.-smoothstep(.017,.057,abs(r0-2.54-.64*sweep));
   float bud=1.-smoothstep(.02,.059,abs(r0-1.55+.37*sweep));
   float arc=1.-smoothstep(.026,.073,abs(r0-3.98));
   float leaf=1.-smoothstep(.025,.058,abs(r0-3.58-.19*cos(angle*petals*2.)));
   marks=lobe+bud+arc+rim+leaf;
   marks+=.72*smoothstep(.77,.98,cos(angle*petals*3.))*(1.-smoothstep(.02,.15,abs(r0-4.36)));
   if(motif==3){marks*=.37;}
  }
  if(motif==1 || motif==6 || motif==7){
   float frame=max(abs(delta.x),abs(delta.y));
   float border=abs(frame-5.15);
   float steps=min(abs(mod(delta.x,.71)-.35),abs(mod(delta.y,.71)-.35));
   marks=1.-smoothstep(.027,.065,border);
   marks+=.68*(1.-smoothstep(.017,.055,abs(border-.24)));
   marks+=.52*(1.-smoothstep(.034,.093,steps))*(1.-smoothstep(.065,.117,border));
   if(motif==7)marks+=rim+1.-smoothstep(.02,.06,abs(r0-3.-.32*cos(8.*angle)));
   if(motif==6)marks+=.6*(1.-smoothstep(.012,.046,min(abs(fract(delta.x)-.5),abs(fract(delta.y)-.5))))*(1.-smoothstep(4.7,4.9,frame));
  }
  if(motif==10){
   float lane=abs(delta.y+.55*sin(delta.x*.32));
   marks=.48*(1.-smoothstep(.03,.113,abs(lane-.67)));
  }
  // Floor ornament is cut into individual stones. Edging is worn at
  // the joints and picks up the local key rather than emitting light.
  float pepper=noise(grid*3.8+vec2(2.,-.3));
  float wear=mix(.34,1.,smoothstep(.24,.77,pepper*.64+.36*fleck));
  float parameter=float(venue_id);
  vec2 stepUV=fract(grid+.5);
  float cracks=1.-smoothstep(.0,.028,min(min(stepUV.x,1.-stepUV.x),min(stepUV.y,1.-stepUV.y)));
  float dry=wear*(1.-.6*cracks);
  if(motif==2 || motif==3 || motif==4){
   // Raised brass lotus, five-leaf plum, and the flame tongues of Ming.
   float petals=motif==2?8.:motif==3?5.:12.;
   vec2 sector=vec2(cos(angle*petals),sin(angle*petals));
   float bent=motif==4?.92*sin(r0*1.48):0.;
   float thickness=abs(sin(angle*petals*.5+bent));
   float env=smoothstep(.45,1.74,r0)*(1.-smoothstep(1.8,3.82,r0));
   float cusp=abs(thickness-env*.93);
   float needle=1.-smoothstep(.016,.055,cusp);
   marks=(motif==3?.34:.59)*marks+step(.58,r0)*(1.-smoothstep(3.5,3.83,r0))*(needle+.17*step(thickness,env*.93));
   marks+=.69*(1.-smoothstep(.015,.053,abs(r0-.7)));
   marks+=.61*(1.-smoothstep(.04,.095,length(vec2(r0-4.36,sector.y*.85))))*step(0.,sector.x);
   if(motif==2)c=mix(c,c*vec3(.73,.64,.53),.4*(1.-smoothstep(4.65,4.8,r0)));
  }
  if(motif==7){
   float a=mod(angle+.3927,.785398)-.3927;
   vec2 st=vec2(cos(a),sin(a))*r0;
   float tip=abs(st.y)+.33*abs(st.x-2.57);
   marks+=1.-smoothstep(.02,.065,abs(tip-.55));
   marks+=.6*(1.-smoothstep(.0,.043,abs(r0-4.43)));
  }
  if(motif==4 && feature==3){
   vec2 cut=abs(delta);
   float braiding=abs(cut.x-2.87);
   float tassel=.4+.6*smoothstep(-.4,.7,sin(delta.y*9.));
   marks+=tassel*(1.-smoothstep(.03,.12,braiding));
  }
  if(feature==29 && arena_id!=29){
   vec2 q=delta/vec2(5.72,3.74);
   if(venue_id==61)q=delta.yx/vec2(9.4,2.36);
   if(venue_id==69)q=delta/vec2(6.04,5.23);
   vec2 st=abs(q);
   float bound=max(st.x,st.y);
   float seam=1.-smoothstep(.978,1.01,bound);
   vec3 wool=texture(terrain,vec3(grid*.26,4.)).rgb;
   vec3 textile=wool*vec3(.88,.58,.5)+vec3(.12,.024,.022);
   if(has_weave){
    vec3 silk=texture(weaving,q*.5+.5).rgb;
    textile=mix(textile,vec3(.21,.038,.02)+silk*vec3(.56,.38,.25),.41);
   }
   if(venue_id==61)textile=textile.bgr*vec3(.65,.79,.52)+vec3(.005,.13,.071);
   if(venue_id==69)textile=mix(textile,vec3(.61,.099,.175)*(.72+.5*pepper),.46);
   c=mix(c,textile,seam*.88);
   float edge=max(st.x,st.y);
   float twist=abs(sin((delta.x+delta.y)*8.));
   marks+=seam*(1.-smoothstep(.006,.022,min(abs(edge-.963),abs(edge-.817))))+.76*(1.-smoothstep(.008,.021,abs(edge-.882-.029*twist)));
   if(venue_id==61){
    vec2 silk=fract(q*vec2(6.,1.5)+.5)-.5;
    marks+=seam*.82*(1.-smoothstep(.019,.041,abs(abs(silk.x)+abs(silk.y)-.38)));
   }else if(venue_id==69){
    float blossom=length(q)-.43-.096*cos(5.*angle);
    marks+=seam*(1.-smoothstep(.007,.023,abs(abs(blossom)-.057)));
    marks+=seam*.75*(1.-smoothstep(.014,.037,abs(length(q)-.65)));
    marks+=seam*.85*(1.-smoothstep(.018,.034,abs(length(q)-.17-.052*sin(10.*angle))));
   }else marks+=seam*(1.-smoothstep(.011,.031,abs(length(q)-.51-.084*cos(6.*angle))));
  }
  if(feature==1 || feature==2 || feature==11 || feature==22){
   float stripe=abs(delta.x*.39+delta.y*.69-.56*sin(.58*delta.y+parameter))+.39*pepper;
   float flag=abs(fract(grid.x+.36*sin(floor(grid.y*1.4)))-.5);
   float joint=max(flag,abs(fract(grid.y*1.4)-.5));
   float grass=smoothstep(.2,.83,noise(grid*.67+parameter));
   vec3 stone=texture(paving,grid*.33).rgb*(.52+.24*grass+.22*fleck);
   float path=(1.-smoothstep(.55,1.58,stripe))*(1.-smoothstep(.376,.5,joint));
   if(venue_id==24 || venue_id==50 || venue_id==32 || venue_id==9 || venue_id==47 || venue_id==30)
    c=mix(c,stone,.64*path);
   if(feature==22 || venue_id==35 || venue_id==96){
    float shade=noise(grid*.38+vec2(.00021*tick,.03));
    c*=vec3(.81,.99,1.08)*(.74+.43*shade);
    c+=vec3(.06,.086,.048)*smoothstep(.6,.84,shade+.2*grass);
   }
   if(venue_id==37 || venue_id==96){
    vec3 lichen=venue_id==37?vec3(.26,.16,.39):vec3(.16,.35,.25);
    float spore=smoothstep(.61,.93,noise(grid*.73+.11)+.13*pepper);
    c=mix(c,lichen*(.65+.59*fleck),spore*.59);
   }
   if(venue_id==20 || venue_id==44 || venue_id==75){
    vec2 speck=grid*6.;
    vec2 id=floor(speck);
    float a=hash(id);
    float flower=1.-smoothstep(.05,.24,length((fract(speck)-.5)*vec2(.98,1.77)));
    c+=vec3(.47,.21,.19)*flower*smoothstep(.74,.94,a)*grass;
   }
  }
  if(feature==16){
   // Ice follows the rock strata in world coordinates. Broken crust
   // gathers beside the walls and gives way to dark worn walking ice.
   float bank=edgeDist;
   float m=noise(grid*1.7);
   vec2 u=grid+.27*vec2(noise(grid*.82),noise(grid*.71+2.1));
   float patch0=noise(u*.26+.13*parameter);
   vec2 r=vec2(u.x*.8-u.y*.6,u.y*.8+u.x*.6);
   vec3 bed=vec3(.23,.30,.39)*(.53+1.3*texture(terrain,vec3(grid*.19,5.)).r);
   vec3 wet=vec3(.2,.37,.52)*(.45+.84*texture(terrain,vec3(grid*.11,3.)).b);
   vec3 dust=texture(terrain,vec3(grid*.19,2.)).rgb;
   if(has_cave_atlas){
    bed=mix(shelf(7.,u*.144),shelf(10.,r*.151),.62+.33*patch0);
    wet=mix(shelf(4.,r*.188),shelf(11.,u*.154),.81);
    dust=shelf(6.,r*.279);
   }
   float frozen=smoothstep(.23,.84,.6*patch0+.29*m+.27*wet.b);
   vec3 floor0=mix(bed,wet,frozen*.76)*vec3(.96,1.01,1.03);
   dust=mix(dust,vec3(.69,.83,.92),.23);
   float broken=dot(dust,vec3(.3,.6,.1))-.63;
   float frostBand=noise(grid*1.32+.55*r)+.27*noise(grid*6.9)+.09*noise(grid*17.);
   float frostline=1.-smoothstep(.33,1.34,bank+.8*(m-.52)+.49*(patch0-.47));
   float chips=noise(grid*41.);
   float crust=smoothstep(.58,.92,frostBand+.29*(patch0-.5)+.34*broken+.23*(chips-.5));
   dust*=.79+.24*chips+.18*fleck;
   dust=mix(dust,vec3(.76,.87,.97),.5);
   float drift=1.-smoothstep(.1,1.82,bank+1.6*(patch0-.5)+.72*(m-.5)+2.*broken);
   float powder=smoothstep(.38,.77,.34*pepper+.24*fleck+.53*patch0+broken);
   floor0=mix(floor0,dust*vec3(.86,.93,1.),clamp(.34*drift+.29*powder,0.,.76));
   floor0=mix(floor0,dust,.51*crust*frostline+.11*powder);
   float shadow0=.62+.38*smoothstep(-.18,1.74,bank+.45*(m-.5));
   float vein=smoothstep(.18,.62,wet.b-bed.b+.35*broken);
   floor0+=vec3(.064,.113,.16)*vein;
   c=floor0*shadow0*(.89+.16*fleck+.11*patch0)+vec3(.012,.024,.038);
   float melt=.46*(m-.5)+.86*(patch0-.5)+.23*(fleck-.5);
   walkable=smoothstep(-2.25,.17,bank+melt);
   scene=mix(scene,scene*vec3(.70,.86,.99),.34*drift);
  }else if(feature==17 || feature==18 || feature==28){
   vec2 q=grid+.23*vec2(noise(grid*1.57),noise(grid*.94));
   float pool0=abs(noise(q*.48+parameter)-.51);
   float ridge=abs(noise(q*2.1)+.7*pool0-.78);
   float ore=exp(-ridge*54.)*(1.-smoothstep(.05,.31,pool0));
   float moisture=.6+.4*sin(noise(q*.72)*8.+tick*.025);
   vec3 stone=texture(terrain,vec3(.227*q,5.)).rgb;
   if(has_cave_atlas){
    vec3 layer=mix(shelf(7.,q*.19),shelf(10.,q*.157),smoothstep(.12,.81,noise(q*.44)));
    layer=mix(layer,shelf(8.,q*.35),.36*(1.-smoothstep(.0,2.,edgeDist)));
    stone=mix(layer,shelf(11.,q*.214),.21*moisture);
   }
   c=mix(c,stone*vec3(.91,.95,1.),.65)*(.73+.27*smoothstep(.0,1.63,edgeDist));
   float apron=.71*(noise(q*.88)-.5)+.23*(fleck-.5);
   walkable=smoothstep(-1.94,.17,edgeDist+apron);
   if(feature==28){
    float fissure=smoothstep(.27,.69,noise(q*.87)+.29*pepper-.23);
    c+=vec3(1.,.27,.032)*ore*(.53+.26*moisture)*fissure;
    c+=vec3(.11,.012,.0)*(1.-smoothstep(.01,.13,ridge))*fissure;

   }else{
    c+=vec3(.05,.11,.14)*moisture*pepper;
    if(venue_id==41 && has_cave_atlas){
     vec3 pale=shelf(11.,q*.16);
     c=mix(c,pale*vec3(.87,.94,1.02),.37+.15*pepper);
     c+=vec3(.051,.068,.079)*moisture;
    }else if(venue_id==42){
     float caustic=abs(sin(q.x*3.2+tick*.042+noise(q*.72)*9.)+cos(q.y*3.5-tick*.034));
     c*=vec3(.61,1.03,1.04);
     c+=vec3(.045,.18,.15)*exp(-caustic*9.)*moisture;
    }else if(venue_id==7){
     c*=vec3(1.32,.89,.76);
     c+=vec3(.17,.058,.015)*smoothstep(.46,.74,pepper)*moisture;
    }else if(venue_id==46){
     c+=vec3(.42,.27,.081)*ore;
    }else if(venue_id==79){
     c=mix(c,c*vec3(1.52,1.18,.89),.5+.38*moisture);
    }
   }
  }
  if(venue_id==58 || venue_id==34 || venue_id==56 || venue_id==40 || venue_id==16 || venue_id==8 || venue_id==31){
   vec2 block=fract(grid*vec2(1.,1.24)+.5);
   float stoneJoint=min(min(block.x,1.-block.x),min(block.y,1.-block.y));
   float groove=1.-smoothstep(.008,.023,stoneJoint);
   float freq=noise(floor(grid*vec2(1.,1.24)+.5)*2.49);
   if(venue_id==58){
    // White flagstones, inset double lines and the red runners leading
    // towards the receiving hall, as at Hengshan's invitation gate.
    vec3 whiteStone=mix(vec3(.66,.63,.57),texture(paving,grid*.205).rgb,.29);
    whiteStone*=.91+.14*freq+.05*fleck-.31*groove;
    float line=abs(abs(delta.x)-5.04);
    whiteStone*=1.-.48*(1.-smoothstep(.02,.048,abs(line-.13)));
    float edge=abs(delta.x);
    float velvet=1.-smoothstep(1.39,1.45,edge);
    whiteStone=mix(whiteStone,texture(terrain,vec3(grid*.12,4.)).rgb*vec3(.81,.54,.48)+vec3(.07,.0,.0),velvet);
    marks=.84*(1.-smoothstep(.019,.051,abs(edge-1.27)))+.64*(1.-smoothstep(.014,.045,abs(edge-1.15-.035*cos(9.*delta.y))));
    c=whiteStone;
   }else if(venue_id==34){
    // Kongtong: the garnet wool training rug and seven hammered brass studs.
    vec2 v=delta/vec2(8.95,6.47);
    float rim0=max(abs(v.x),abs(v.y));
    float warp=noise(grid*vec2(28.,.85));
    vec3 wood=vec3(.41,.25,.155)*(.67+.28*warp+.1*pepper);
    float weave=.67+.2*pepper+.058*sin(grid.y*113.);
    vec3 cloth=texture(terrain,vec3(grid*.18,4.)).rgb*vec3(.43,.23,.25)+vec3(.287,.046,.024)*weave;
    float rug=1.-smoothstep(.98,1.,rim0);
    c=mix(wood,cloth,rug);
    float repeat0=abs(sin((delta.x+delta.y)*6.));
    marks=rug*(1.-smoothstep(.005,.014,abs(rim0-.811))+.63*(1.-smoothstep(.005,.014,abs(rim0-.964)))+.56*(1.-smoothstep(.006,.014,abs(rim0-.86-.054*repeat0))));
    float a=mod(angle+3.14159/7.,6.28318/7.)-3.14159/7.;
    vec2 pt0=vec2(cos(a),sin(a))*r0;
    float stud=length(pt0-vec2(2.13,.0));
    marks+=.52*(1.-smoothstep(.026,.071,abs(stud-.53)))+.82*(1.-smoothstep(.04,.24,stud));
    marks+=.58*(1.-smoothstep(.017,.055,abs(r0-3.16)));
   }else if(feature!=15){
    float chill=venue_id==31?.57:.22;
    vec3 flagstone=mix(vec3(.43,.39,.33),vec3(.29,.375,.412),chill);
    c=mix(c,flagstone*(.83+.19*freq+.07*pepper-.53*groove),.51);
    if(venue_id==56)c*=vec3(1.08,.88,.75);
    if(venue_id==8)c*=vec3(1.12,.88,.76);
    if(venue_id==16)c*=vec3(1.06,1.,.76);
    if(venue_id==40)c*=vec3(.78,.92,1.06);
   }
  }
  if(venue_id==55){
   // Plum Villa: a flushed plum branch shadow in the blue-grey slabs.
   float sway=.02*sin(tick*.017+delta.x);
   float bough=smoothstep(.45,.87,noise(grid*.62+sway)*.67+.45*noise(grid*2.85));
   c*=1.-.39*bough*smoothstep(2.,7.,r0);
   c+=vec3(.027,.041,.047);
  }
  if(venue_id==28 && arena_id==8){
   float scuff=smoothstep(.24,.73,noise(grid*.47)+.09*pepper);
   float ring0=1.-smoothstep(4.91,6.35,r0+.63*pepper);
   c=mix(c,texture(terrain,vec3(grid*.127,1.)).rgb*vec3(1.16,1.02,.89),.46*scuff*ring0);
   c+=vec3(.064,.037,.009)*ring0;
  }
  if(venue_id==20 || venue_id==75 || venue_id==44){
   float border=smoothstep(2.,7.,r0);
   float shade=.68+.32*pepper;
   vec3 blossom0=venue_id==44?vec3(.97,.81,.27):venue_id==20?vec3(.99,.52,.31):vec3(.96,.58,.76);
   float seed0=hash(floor(grid*3.5));
   float petals0=smoothstep(.68,.99,seed0)*(1.-smoothstep(.08,.27,length(fract(grid*3.5)-.5)));
   c=mix(c,blossom0,petals0*(.2+.65*border)*shade);
   if(venue_id==75)c*=vec3(1.06,.99,1.08);
  }
  if(venue_id==54 || venue_id==11 || venue_id==71){
   if(feature==3 && venue_id!=11){
    float sideMat=abs(delta.x);
    vec3 brick0=texture(paving,grid*.3).rgb;
    if(venue_id==71)brick0*=vec3(.46,.68,.56);
    c=mix(c,brick0*(.54+.14*pepper),smoothstep(3.21,3.36,sideMat)*.66);
   }
  }
  // Feather natural ground in world space. Never use the walk grid as
  // a visible contour or bring tall scenery back under a fighter.
  bool meadow=feature==1 || feature==2 || feature==4 || feature==11 || feature==22;
  bool landscapeEdge=meadow || feature==0 || feature==27;
  float erode=noise(grid*.61+.017*parameter);
  float breakup=(erode-.5)*1.24+(pepper-.5)*.57+(fleck-.5)*.31;
  if(landscapeEdge){
   float d=edgeDist+breakup;
   float feather=smoothstep(-2.23,1.48,d);
   float edgeMask=smoothstep(-.87,.24,d);
   float frostCover=smoothstep(-.38,.12,d);
   walkable=mix(edgeMask,feather,support);
   // Prevent a translucent building or its rug from showing through the floor.
   if(feature==0)walkable=max(walkable,frostCover);
   if(meadow)walkable=max(walkable,smoothstep(-.47,.34,d)*.71);

   float outer=1.-smoothstep(-.75,2.76,d);
   if(meadow){
    float damp=clamp(.43+.31*erode+.22*pepper,.0,1.);
    vec3 grass=texture(terrain,vec3(grid*.124+pepper*.022,0.)).rgb;
    vec3 leafLitter=texture(terrain,vec3(grid*.263+erode*.07,1.)).rgb;
    c=mix(c,mix(leafLitter*.85,grass*vec3(.85,.91,.75),damp),outer*.32);
    c*=.96+.09*fleck;
   }
   if(feature==0){
    vec3 snowy=texture(terrain,vec3(grid*.109,2.)).rgb;
    c=mix(c,snowy*vec3(.84,.93,1.),outer*.26);
   }
   float sceneY=dot(scene,vec3(.24,.66,.1));
   float localY=dot(c,vec3(.24,.66,.1));
   vec3 matchTone=scene*clamp(localY/max(.05,sceneY),.58,1.48);
   c=mix(c,matchTone,outer*support*(feature==0?.13:.3));
  }
  if(arena_id==3 && venue_id==12 && has_weave){
   // Pin the emblem to the WAR floor, not the camera or squad bounds.
   vec2 uv=(grid.yx-vec2(27.5,29.5))/vec2(10.,13.)+.5;
   vec2 local_uv=clamp(uv,0.,1.);
   vec3 seal=texture(weaving,(vec2(2.,2.)+.008+.984*local_uv)*.25).rgb;
   float edge_seal=max(abs(uv.x-.5),abs(uv.y-.5));
   vec2 joint=min(fract(grid+.5),1.-fract(grid+.5));
   float seam=smoothstep(.004,.032,min(joint.x,joint.y));
   vec3 stone=mix(texture(slate,grid*.19).rgb,texture(paving,grid*.216).rgb,.36);
   stone=mix(stone,vec3(.39,.385,.374),.31)*(.87+.14*noise(grid*.31)+.11*hash(floor(grid+.5)));
   stone*=.69+.31*seam;
   float rim0=max(abs(grid.y-27.5)-5.,abs(grid.x-29.5)-6.5);
   vec3 hem=vec3(.64,.41,.18)*(.69+.26*fleck);
   vec3 braid=mix(vec3(.32,.072,.053),hem,1.-smoothstep(.01,.048,abs(abs(rim0-.22)-.13)));
   stone=mix(stone,braid,1.-smoothstep(.38,.43,rim0));
   c=mix(stone,seal*vec3(1.11,1.02,.96)*(.95+.10*fleck),1.-smoothstep(.497,.501,edge_seal));
   marks=0.;
  }
  marks*=dry;
  if(motif==9 && feature==26){
   vec2 tide=grid+tick*.0017;
   c=mix(c,vec3(.74,.58,.36)*(.74+.25*fleck),.56);
   marks=.3*smoothstep(.96,.998,sin(12.*noise(tide*.54)+tick*.018));
  }
  float reliefLight=clamp(texture(venue_color,frameUV).g*.41+.73,.77,1.02);
  vec3 ground=c*mix(.963,reliefLight,.16);
  // Borrow ambient colour from low surfaces, never the image of a door
  // or an upright column. Fixes double walls along the Hengshan runner.
  vec3 bounce0=mix(vec3(1.),normalize(scene+.13)*1.732,.28);
  ground*=mix(vec3(1.),bounce0,support*.41);
  ground=mix(ground,patina*mix(.62,1.06,fleck),clamp(marks*.41,0.,.65));
  if(motif==9 && feature==26){
   float surf=noise(grid*.33);
   float foam=smoothstep(.15,.68,reach)*(1.-smoothstep(.68,.99,reach));
   ground=mix(texture(terrain,vec3(grid*.11,1.)).rgb,vec3(.89,.75,.55),.61+.11*surf);
   ground*=.86+.15*fleck;
   float pool=smoothstep(.27,.62,noise(grid*.34+vec2(.008*tick,.0)));
   scene=mix(scene,vec3(.036,.26,.31)+vec3(.1,.21,.17)*pool,.48);
   ground=mix(ground,vec3(.71,.78,.63),.38*foam);
   scene+=vec3(.22,.33,.31)*foam;
  }
  if(feature==26){
    float surf=smoothstep(.08,.8,reach)*smoothstep(.0,.94,1.-reach);
    ground+=vec3(.11,.26,.23)*surf;
   }
   if(venue_id==81 || venue_id==80 || venue_id==93 || venue_id==38){
    float heightMist=smoothstep(.23,.81,noise(grid*.12+vec2(tick*.0009,0.)));
    scene=mix(scene,vec3(.61,.7,.76),heightMist*.16);
    ground=mix(ground,vec3(.59,.69,.72),heightMist*.083);
   }
   if(feature!=26 && feature!=17 && feature!=16 && feature!=18 && feature!=28){
    // A narrow hedge or wall inside the WAR court must never open a
    // rectangular window onto a second floor. Close the floor under it.
    vec2 d0=vec2(.033,0.);
    vec2 t0=(grid+.5)/64.;
    float pocket=max(min(texture(blended,t0-d0).a,texture(blended,t0+d0).a),min(texture(blended,t0-d0.yx).a,texture(blended,t0+d0.yx).a));
    float ledge=texture(blended,t0).g;
    walkable=max(walkable,smoothstep(.29,.85,pocket)*ledge);
    if(!landscapeEdge){
     // Masonry and timber end under the sill. Bias the feather outward
     // so that holes between fence posts cannot expose a second floor.
     float border=edgeDist+.12*breakup;
     float skirt=smoothstep(-1.18,.12,border);
     walkable=max(walkable,skirt);
     ground*=1.-.17*(1.-smoothstep(-.18,1.06,border));
    }
    ground*=1.-.15*ledge;
   }
   c=mix(scene,ground,walkable);
 }
 vec2 dl=(pix-lamp)*vec2(.93,1.47);
 vec2 df=(pix-focus)*vec2(.90,1.25);
 float spill=exp(-dot(dl,dl)/26800.);
 float contrast=exp(-dot(df,df)/108000.);
 if(!in_scene){
 vec2 cloud=grid*vec2(.25,.27)+vec2(.27,.74);
 float trees=smoothstep(.5,.94,noise(cloud)+.13*noise(cloud*4.4)+.2*noise(cloud*9.));
 c*=1.-.24*trees*(1.-light_ground*.52);
 vec2 dx=vec2(.0024,0.);
 vec2 dy=vec2(0.,.0043);
 float shade0=texture(cast_map,frameUV).a*.4+.15*(texture(cast_map,frameUV+dx).a+texture(cast_map,frameUV-dx).a+texture(cast_map,frameUV+dy).a+texture(cast_map,frameUV-dy).a);
 c=mix(c,c*vec3(.48,.54,.64),shade0);
 vec4 deco=texture(scenery,frameUV);
 c=c*(1.-deco.a)+deco.rgb;
 c*=1.-dim*(.21+.055*light_ground+contrast*(.21+.025*light_ground));
 if(int(round(texture(cells,(grid+.5)/64.).r*255.))==3)c.r*=1.-dim*.31;
 if(light_ground>.5){
  float seed=hash(floor(grid+.5));
  c+=dim*vec3(.0,.019,.045);
  float sparkle=smoothstep(.982,.999,noise(grid*49.))*smoothstep(.7,1.,sin(tick*.06+seed*93.));
  c+=.25*sparkle;
 }
 c+=hue*(.16+.25*c)*spill*power;
 }else{
  c*=1.-dim*(.28+.13*contrast);
  c+=hue*(.14+.17*c)*spill*power;
 }
 if(!in_scene){
  c*=grade;
  if(air_kind>0){
   // Detached foliage drifts above the floor. A second, much denser
   // population collects on the ground under the eaves.
   bool blossom=air_kind==3;
   vec3 hue0=blossom?vec3(1.,.61,.72):feature==4?vec3(.99,.32,.06):feature==8?vec3(.98,.72,.16):vec3(.52,.69,.24);
   for(int layer=0;layer<2;layer++){
    float r=float(layer);
    vec2 plane=grid*mix(2.35,.66,r);
    vec2 falling=plane+r*vec2(-.0024,.0041)*tick;
    vec2 id=floor(falling);
    float chance=hash(id+43.);
    if(chance>mix(.58,.33,r)){
     float time=6.28*hash(id)+tick*.042*r;
     vec2 uv=fract(falling)-.5+vec2(cos(time),sin(time*1.45))*(.23+r*.06);
     vec2 direction=vec2(cos(time),sin(time));
     vec2 leaf=vec2(dot(uv,direction),dot(uv,vec2(direction.y,-direction.x)));
     float v=abs(leaf.x)+abs(leaf.y+sin(leaf.x*16.)*.009)*(blossom?1.42:2.75);
     float cover=1.-smoothstep(.061-.028*r,.088-.041*r,v);
     c=mix(c,hue0*(.69+.31*chance),cover*(.69+.25*r));
    }
   }
  }
  if(feature==15 || feature==25 || feature==28){
   float flame=.84+.09*sin(tick*.15)+.065*sin(tick*.22);
   float near_wall=texture(blended,(grid+.5)/64.).g;
   c+=vec3(.32,.132,.031)*flame*near_wall*(1.-near_wall)*(.54+.45*sin(grid.x*1.4+grid.y));
  }
 }else if(arena_id==31){
  c=c*1.18+vec3(.025,.054,.061);
 }
 // Additional impacts retain their individual timing, radius and colour.
 vec3 extra=vec3(0.);
 for(int j=0;j<min(light_count,4);j++){
  vec2 center=origin+sources[j].xy*pitch/202.;
  if(distance(center,lamp)<12.)continue;
  vec2 rel=(pix-center)*vec2(.92,1.43);
  float radius=max(54.,sources[j].w*pitch/202.);
  float halo=max(0.,1.-dot(rel,rel)/(radius*radius));
  extra+=pigments[j].rgb*halo*halo*sources[j].z;
 }
 c+=(1.-exp(-extra))*(.25+.19*c);
 if(feature==0 && !in_scene){
  // Two depths of drifting powder. The ground remains visible through it.
  for(int layer=0;layer<2;layer++){
   float j=float(layer);
   vec2 fl=pix/(43.+j*37.)+grid*(.17+.13*j)+tick*vec2(.006,-.013-.003*j);
   vec2 id=floor(fl);
   vec2 loc=fract(fl)-vec2(.21+.58*hash(id),.19+.61*hash(id+43.));
   float dot0=1.-smoothstep(.0,.034+j*.009,length(loc*vec2(1.29,.91)));
   c+=dot0*.57*smoothstep(.36,.91,hash(id+18.));
  }
 }
 vec2 vign=(UV-.5)*vec2(1.04,1.19);
 c*=1.-.32*smoothstep(.27,.76,length(vign));
 c*=1.-.39*(1.-smoothstep(0.,.18,UV.y));
 COLOR=vec4(c,1.);
}
