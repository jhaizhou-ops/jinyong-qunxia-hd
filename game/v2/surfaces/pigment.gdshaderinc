uniform bool lab_lite;
uniform int finish_id; // Art palette; unlike lab_id it is not shared by related buildings.
// The cave and outdoor sheets are mutually exclusive. Use one layout for both.
#define LAB_COLOR
uniform sampler2D inlay : filter_linear_mipmap_anisotropic, repeat_disable;
#define lightField inlay
#define fern atlas0
#define details atlas1
#define geology atlas2
#define bedrock meadowMap
#include "res://v2/surfaces/depth/vertex.gdshaderinc"
#include "res://v2/surfaces/depth/coverage.gdshaderinc"
#include "res://v2/surfaces/families.gdshaderinc"

uniform vec3 cameraPosition;
uniform vec3 sole0;
uniform vec3 sole1;
uniform vec3 sole2;
uniform vec3 sole3;
uniform float dew;
uniform int mode;
uniform mat4 shadowMatrix;
uniform float shadowRes;
uniform mat3 timberRamp;
uniform mat3 caneRamp;
uniform mat3 fieldRamp;
uniform mat3 stoneRamp;
uniform mat3 barkRamp;
uniform vec3 morningsky;
uniform vec3 morningbounce;
uniform vec3 morningkey;
uniform vec4 hallBox;
uniform vec4 yardX;
uniform vec4 foothill;
uniform vec4 fogEdge;
uniform float driftEnabled;
uniform float shift;
uniform float scenePulse;
uniform float valley;
uniform vec3 actorSole;
uniform sampler2D contacts : filter_linear_mipmap, repeat_disable;
uniform sampler2D sunMap : filter_nearest, repeat_disable;
uniform sampler2D rugPaint : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D muralPaint : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D joineryPaint : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D brocadePaint : filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec4 recipe[256];
uniform vec4 pigment[256];
uniform vec4 windowUV[256];
uniform vec3 lawn_tint;
uniform vec2 path_edge;
uniform vec3 path_color;
uniform vec4 path_extent;
uniform float path_center;
uniform vec4 garden_box;
uniform vec2 garden_feather;
uniform vec4 garden_strip;
uniform vec4 garden_fog;
uniform float garden_haze;
uniform bool painted_style;
uniform bool laid_stone;

float sat(float x){ return clamp(x,0.,1.); }
float value(vec3 c){ return dot(c,vec3(.28,.59,.13)); }
vec2 mirrorUV(vec2 t){ return 1.-abs(mod(t,2.)-1.); }
vec2 _fy(vec2 uv){ return vec2(uv.x,1.-uv.y); }
vec4 _unpack(vec4 c){ return vec4(c.r+c.g/256.); }
vec3 toLight(vec3 c){ return pow(max(c,vec3(0.)),vec3(2.2)); }
vec3 toPrint(vec3 x){
    float v=max(.0001,lab_peak(x));
    float a=min(v,.47)+.56*(1.-exp(-max(v-.47,0.)*1.85));
    return pow(max(x*(a/v),vec3(.0)),vec3(.45455));
}
vec3 ramp(mat3 t,float x){ return mix(mix(t[0],t[1],sat(2.*x)),t[2],sat(2.*x-1.)); }
#include "res://v2/surfaces/light/light.gdshaderinc"

vec3 sheet(int channel,vec2 uv) {
    if(channel==1) return texture(atlas1,uv).rgb;
    if(channel==2) return texture(inlay,uv).rgb;
    if(channel==3) return texture(rugPaint,uv).rgb;
#ifndef LAB_COURTYARD
    if(channel==4) return texture(meadowMap,uv).rgb;
#endif
    if(channel==5) return texture(bandsPaint,uv).rgb;
    if(channel==6) return texture(slatePaint,uv).rgb;
#ifndef LAB_COURTYARD
    if(channel==7) return texture(joineryPaint,uv).rgb;
    if(channel==8) return texture(brocadePaint,uv).rgb;
    if(channel==9) return texture(iconPaint,uv).rgb;
#endif
    if(channel==10) return texture(atlas0,uv).rgb;
    if(channel==11) return texture(atlas2,uv).rgb;
    return texture(muralPaint,uv).rgb;
}
vec2 squareUV(float idx,vec2 t){
    return (vec2(mod(idx,4.),floor(idx*.25))+.006+.988*mirrorUV(t))*.25;
}
vec3 paint(float idx,vec2 t){return texture(atlas1,squareUV(idx,t)).rgb;}
vec3 boxPaint(float idx,vec2 t){
    return texture(muralPaint,(vec2(mod(idx,3.),floor(idx/3.))+.009+.982*mirrorUV(t))/vec2(3.,2.)).rgb;
}
vec3 timber(int id,vec3 p,vec3 n,inout float rough,out float h) {
    float tone=value(vColor);
    if(id==18) {
        rough=.92;
        h=value(texture(atlas2,.008+.484*mirrorUV(vTex*vec2(.72,.47))).rgb);
        return ramp(barkRamp,.34+.78*(h-.34)+.68*(tone-.24));
    }
    if(id==2) {
        vec2 st=vec2(abs(n.y)>.75?p.x+p.z:vTex.x,vTex.y)*vec2(.71,.38)+.136*p.xz;
        vec3 fibre=texture(atlas0,.008+.484*mirrorUV(st)).rgb;
        rough=.52+(fibre.r-.6)*.31;
        h=value(fibre);
        return ramp(caneRamp,.45+(tone-.54)*1.11+(h-.531)*1.12);
    }
    vec2 st=abs(n.y)>.7?p.xz:vec2(abs(n.x)>.65?p.z:p.x,p.y);
    h=value(texture(atlas0,vec2(.508,.008)+.484*mirrorUV(st*vec2(.36,.24))).rgb);
    rough=.54+.35*h;
    return ramp(timberRamp,.27+(tone-.24)*1.42+(h-.24)*1.15);
}
vec3 garden(vec3 p,vec4 grass_rect,vec4 tone) {
    vec2 a=texture(grain,p.xz*.036).ra;
    vec4 brush=texture(grain,p.xz*.175);
    vec2 b=brush.ra;
    vec2 uv=p.xz+.668*(a-.5)+.219*(b-.5);
    // Fine grass tips and gravel come from the faster channels of the same
    // filtered field. Blend them into the trail edge as well as its surface.
    float grit=.66*brush.b+.34*brush.g-.524;
    float channel=texture(contacts,uv/64.).g+.282*(a.y-.5)+.311*(b.x-.5)+.21*grit;
    float path=smoothstep(path_edge.x,path_edge.y,channel);
    if(petal_count>0) {
        vec2 st=grass_rect.xy+grass_rect.zw*mirrorUV(uv*tone.w+.04*a);
        vec3 meadow=texture(slatePaint,st).rgb*tone.rgb;
        vec3 sand=texture(slatePaint,vec2(.5,0.)+st).rgb*path_color;
        float lane=ll_band(p.x,path_extent)*(1.-smoothstep(.16,1.27,abs(uv.y-path_center)));
        float wear=max(lane*(.28+.37*b.x),path);
        return mix(meadow,sand,wear)*(.716+.349*a.x+.196*b.y+.34*grit);
    }
    vec3 grass=paint(1.,uv*.144+.062*a);
    vec3 dirt=paint(7.,uv*.15);
    grass=mix(grass,vec3(value(grass)),.294)*lawn_tint;
    vec3 dust=dirt*vec3(.732,.697,.683);
    vec3 c=mix(grass,dust,path)*(.741+.35*a.x+.165*b.y+.316*grit);
    c=mix(dirt*vec3(.553,.621,.537),c,smoothstep(-.47,-.168,p.y+.134*(b.y-.5)));
    return c*mix(vec3(.769,.843,.928),vec3(1.139,1.057,.886),smoothstep(.29,.84,.45*b.x+.31*a.y+.24*b.y));
}
vec3 pavement(vec3 p,inout float rough,out float h){
    vec2 u=p.xz+p.y*vec2(.45,.26), seed=floor(u+.5);
    vec2 jitter=fract(vec2(dot(seed,vec2(.237,.462)),dot(seed,vec2(.723,.892))));
    h=value(texture(atlas0,vec2(.008,.508)+.484*mirrorUV(.64*u+jitter)).rgb);
    vec4 spots=texture(grain,u*.12);
    vec2 d=abs(u-seed);
    float rim=smoothstep(.31,.5,max(d.x,d.y));
    float lichen=smoothstep(.59,.88,spots.r*.59+spots.a*.41+.19*rim);
    float tone=value(vColor);
    vec3 c=mix(ramp(stoneRamp,.49+(tone-.41)*.82+(h-.46)*1.21),ramp(fieldRamp,tone*.67),lichen*.365);
    rough=.67-.28*spots.r-.19*dew*spots.a;
    if(!laid_stone)return c*(1.-.17*rim);
    vec3 slab=paint(2.,u*.46+jitter*.4);
    float pat=texture(grain,p.xz*.034).r;
    c=mix(c,slab*mix(vec3(.71,.77,.817),vec3(1.056,1.017,.932),pat),.69)*(.77+.31*pat);
    rough=.51+.2*spots.a;
    return c*(1.-.19*rim);
}
vec3 stoneFace(vec3 p,vec3 n) {
    vec3 axis=abs(n)*n*n;axis/=max(.001,dot(axis,vec3(1.)));
    vec2 salt=texture(grain,p.xz*.029+p.y*.013).ra;
    vec3 q=p*vec3(.138,.126,.138)+salt.xyy*.118;
    q.y+=.018*p.x-.012*p.z;
    vec3 rock=paint(0.,q.zy)*axis.x+paint(0.,q.xy+.247)*axis.z+paint(0.,q.xz+.131)*axis.y;
    vec2 lap=vec2(q.x+.83*q.z,-q.y+.25*q.z)+.095*salt;
    vec3 vein=texture(atlas2,vec2(.255,.755)+.24*mirrorUV(lap*1.43)).rgb;
    rock=mix(rock,vein,.275+.285*smoothstep(.32,.68,.73*salt.r+.27*salt.g));
    rock*=mix(vec3(.63,.75,.8),vec3(1.06,1.01,.89),salt.y);
    float grass=smoothstep(.61,.95,n.y)*smoothstep(.35,.79,.6*salt.x+.4*salt.y);
    return mix(rock,paint(1.,p.xz*.175)*vec3(.57,.71,.61),.72*grass)*(.78+.26*value(vColor));
}
// Art directions are encoded in the material table. The same lookup paints
// ground, rock, screens, carpets and beams. No procedural pattern synthesis.
vec3 painted(int id, int projection, vec4 rect, float scale, vec3 n) {
    vec3 p=lab_id==46?rockP:vP;
    vec2 st=vTex;
    if(projection==1){
        vec2 top=abs(n.y)>.58?p.xz:vec2(abs(n.x)>.68?p.z:p.x,-p.y);
        if(lab_id==46) top=mat2(vec2(.95,.311),vec2(-.311,.95))*top;
        st=mirrorUV((top+.5)*scale);
    }
    if(projection==2){
        vec2 plane=abs(n.y)>.67?p.xz:vec2(abs(n.z)>.67?p.x:p.z,-p.y);
        if(lab_id==46 || id==21) plane=vec2(.73*p.x+.81*p.z-.31*p.y+2.15,-p.y+.141*p.x-.107*p.z);
        st=mirrorUV(plane*scale);
    }
    if(projection==3){
        // Each carpet covers a whole room, including its component meshes.
        st=p.x<34.? (p.xz-vec2(23.5,11.5))/vec2(9.,16.):(p.xz-vec2(35.5,18.5))/vec2(9.,9.);
    }
    if(lab_id==31 && id==3) {
        vec2 q=p.xz-vec2(29.5,33.5);
        if(max(abs(q.x),abs(q.y))<3. && n.y>.8){
            rect=vec4(.505,.005,.490,.490);
            st=.5+q/6.;
        }
    }
    vec3 c=texture(brocadePaint,rect.xy+rect.zw*clamp(st,0.,1.)).rgb;
    if(id==185){
        c=mix(c,vec3(value(c)),.127);
        if(p.x>34.)c*=vec3(.79,1.05,1.18);
    }
    if(lab_id==46 && (id==21 || id==22 || id==24)){
        float ground=1.-smoothstep(-.14,.72,p.y);
        if(ground>0.) c=mix(c,texture(brocadePaint,.506+.488*mirrorUV(p.xz*.34)).rgb,.32*ground);
    }
    return c;
}

#ifdef LAB_SPECIAL_ONLY
#include "res://v2/surfaces/sand_wear.gdshaderinc"
#include "res://v2/surfaces/vault_wear.gdshaderinc"
#else
#include "res://v2/surfaces/slab_wear.gdshaderinc"
#ifndef LAB_COURTYARD
#include "res://v2/surfaces/timber_wear.gdshaderinc"
#endif
#endif

void fragment(){
    vec4 card;
    if(!lab_visible(FRAGCOORD.xy,VIEWPORT_SIZE,FRONT_FACING,card)) discard;
    float k=floor(vInfo.x+.5);
    int id=int(clamp(k,0.,255.));
    vec4 r=recipe[id], t=pigment[id], rect=windowUV[id];
    int f=int(r.x);
    vec3 p=vP, n=normalize(vN), c=vColor;
    vec2 uv=clamp(vTex,0.,1.);
    vec2 plane=abs(n.y)>.61?p.xz:vec2(abs(n.z)>.65?p.x:p.z,-p.y);
    vec2 xy=p.xz;
    float ao=vInfo.z, rough=r.z, h=-1.;
    // In the painted palette these untextured supports keep their vertex colour.
    if(painted_style && (f==MAT_BLOCK || f==MAT_CLIFF || f==MAT_FLAGSTONE || f==MAT_CANAL || f==MAT_ROUND))
        f=MAT_VERTEX;
    // Share the floor contact with the lighting pass. Only the cottage
    // uses a cropped field. Chamber and valley lighting use all four channels.
    vec4 contact=texture(contacts,lab_id==70?(xy-4.)/48.:xy/64.);
    if(card.a>0.) {
        c=card.rgb; rough=(id==19 && !painted_style)?.66:.74;
#ifdef LAB_SPECIAL_ONLY
    } else if(lab_id==46 && (id==71 || id==73)) {
        float side=1.-smoothstep(.125,.62,abs(dot(towardsEye,vec2(.55887,.82926))));
        float weight=vColor.b;
        if(vColor.x>.49) weight=mix(weight,1.,side*mix(.899,1.,smoothstep(2.42,2.74,p.y)));
        c=mix(texture(muralPaint,vTex).rgb,texture(muralPaint,vColor.rg).rgb,weight);
    } else if(lab_id==46 && id==72) {
        c=vec3(.84,.83,.752);
#endif
#ifdef LAB_OPEN_AIR
    } else if(river_board==63. && (id==193 || id==200)) {
        bool bronze=id==193;
        vec2 face_uv=bronze?vec2(343.,3.)+674.*uv:vec2(3.,1155.)+370.*uv;
        vec3 face=texture(meadowMap,face_uv/2048.).rgb;
        vec3 back=texture(iconPaint,(vec2(bronze?1027.:1539.,3.)+vColor.rg*506.)/vec2(2048.,1536.)).rgb;
        vec3 trim=bronze?vec3(.698,.43,.156):vec3(.572,.545,.501);
        c=mix(mix(trim,face,smoothstep(.057,.142,face.r)),mix(trim,back,smoothstep(.057,.142,back.r)),vColor.b);
#endif
    } else if(f==MAT_PAINTED) {
        c=painted(id,int(r.y),rect,t.w,n)*t.rgb;
    } else if(f==MAT_ATLAS) {
        vec2 st=t.w>0.?mirrorUV(plane*t.w):uv;
        if(lab_id==14 && id==9) st=mirrorUV(vTex);
        if(id==16 && lab_id==70) st=fract(vTex);
        if(id==129 && river_board==0.) st=vec2(uv.y,FRONT_FACING?1.-uv.x:uv.x);
        if(id==59 && !FRONT_FACING) st.x=1.-st.x;
        if(id==118 && !painted_style) st=mirrorUV(plane*vec2(.314,.67));
        if(id==64 && painted_style) st=mirrorUV(vec2(p.x+p.z,p.y)*vec2(.43,1.));
        else if(id==64) st=mirrorUV(vec2(abs(n.y)>.63?p.x+.25*p.z:p.x+p.z,abs(n.y)>.63?p.z:p.y)*vec2(.43,1.));
        if(id>=150 && lab_id==1070 && t.w>0.)st=mirrorUV(plane*vec2(.612,.396));
        c=sheet(int(abs(r.y)),rect.xy+rect.zw*st)*t.rgb;
        if(r.y<0.) c*=vColor;
#ifdef LAB_OPEN_AIR
        if(id==54 && painted_style) c=vColor*mix(.4,1.06,smoothstep(.21,.66,value(c)))*vec3(1.,.82,.67);
        else if(id==54) {
            float thread=smoothstep(.33,.696,value(c));
            c=vColor*mix(.41,1.13,thread)*vec3(1.,.91,.83)*mix(.53,1.03,smoothstep(.26,.89,c.r))+vec3(.28,.21,.079)*smoothstep(.32,.64,c.g);
        }
#ifndef LAB_COURTYARD
    } else if(f==MAT_TIMBER) {
        if(!painted_style) c=timber(id,p,n,rough,h);
        else if(id==18) c=ramp(barkRamp,.25+.86*value(vColor));
        else c=ramp(timberRamp,.07+value(vColor)*1.28+.29*value(texture(atlas0,.008+.484*mirrorUV(plane*.39)).rgb));
    } else if(f==MAT_BLOCK) {
        c=pavement(p,rough,h);
    } else if(f==MAT_MEADOW) {
        vec2 st=clamp(xy,5.,51.)+sign(xy-clamp(xy,5.,51.))*5.*(1.-exp(-abs(xy-clamp(xy,5.,51.))*.2));
        c=texture(meadowMap,st/56.).rgb;
        vec2 d=vec2(1./2688.,0.);
        vec2 slope=vec2(value(texture(meadowMap,st/56.+d).rgb),value(texture(meadowMap,st/56.+d.yx).rgb))-value(c);
        n=normalize(n+vec3(-slope.x,0.,-slope.y)*.75);
        h=0.;
#endif
    } else if(f==MAT_YARD) {
        if(painted_style){
            vec2 dirt=texture(grain,p.xz*.05).ra;
            float worn=texture(contacts,(p.xz+dirt-.5)/64.).g+.35*(dirt.x-.5);
            c=mix(paint(1.,p.xz*.14)*vec3(.55,.511,.623),paint(7.,p.xz*.15)*.55,smoothstep(.22,.87,worn))*(.7+.51*dirt.y);
        } else c=garden(p,rect,t);
#ifndef LAB_COURTYARD
    } else if(f==MAT_MOSS) {
        vec4 speck=texture(grain,xy*.043);
        vec2 bend=speck.ra*.13;
        vec3 lawn=mix(paint(1.,xy*.221+bend),paint(1.,mat2(vec2(.18,.29),vec2(-.29,.18))*xy-bend),smoothstep(.25,.71,speck.r));
        c=lawn*mix(vec3(.63,.68,.65),vec3(.88,.92,.78),smoothstep(.31,.77,texture(grain,xy*.019).a));
        c=mix(c,vec3(.1,.19,.162)*(.48+value(lawn)),.44*smoothstep(.46,.87,speck.r))*(.82+.28*speck.r+.14*speck.a);
        if(lab_id==52) {
            vec2 mot=texture(grain,xy*.084).ra;
            float grit=texture(grain,xy*.369).a;
            float d=min(length((xy-vec2(33.9,26.24))*vec2(.84,.67)),length((xy-vec2(32.38,37.18))*vec2(1.22,.93)));
            float sand=1.-smoothstep(1.19,2.79,d+1.34*(mot.y-.5)+1.39*(mot.x-.5)+.81*(grit-.5));
            float lane=(1.-smoothstep(.2,1.14,abs(p.z-28.75+.56*sin(p.x*.66))+.49*(mot.y-.5)))*smoothstep(29.,32.,p.x);
            c=mix(paint(1.,xy*.246+.031*mot)*vec3(.711,.75,.731),c,.21)*(.76+.42*mot.x);
            c=mix(c,vec3(.685,.538,.347)*(.78+.24*mot.y+.33*grit),max(sand*.86,lane*.54));
        }
    } else if(f==MAT_CLIFF) {
        c=stoneFace(p,n);
    } else if(f==MAT_STRIPE) {
        vec2 st=uv;
        if(id==37) st=mirrorUV(vec2(p.y*.23,(p.x+p.z)*1.19));
        if(id==39) st=mirrorUV(vec2((p.x+p.z)*.42,p.y*1.9));
        if(painted_style && (id==37 || id==39)) st=mirrorUV(vec2(p.x+p.z,p.y)*vec2(.43,1.8));
        float tint=painted_style?.91:(id==37?.92:(id==38?.79:1.));
        c=texture(bandsPaint,vec2(st.x,(k-36.)*.25+.014+st.y*.219)).rgb*tint;
    } else if(painted_style && f==MAT_VERDIGRIS) {
        c*=vec3(.96,.95,.87);
    } else if(f==MAT_VERDIGRIS) {
        vec4 pat=texture(grain,.25*(xy+vec2(.13,.86)*p.y));
        c=mix(c*(.74+.48*pat.r),vec3(.14,.29,.233),smoothstep(.72,.96,pat.a)*.45);
        h=pat.r;
    } else if(painted_style && f==MAT_PLASTER) {
        c=paint(5.,plane*vec2(.239,.319))*.84;
    } else if(f==MAT_PLASTER) {
        vec3 brick=texture(inlay,squareUV(3.,plane*vec2(.318,.397))).rgb;
        vec3 finish=paint(5.,plane*vec2(.239,.319))*vec3(.791,.839,.894);
        c=mix(finish,brick,.103+.712*(1.-smoothstep(.12,.76,p.y)));
    } else if(f==MAT_FLAGSTONE) {
        vec2 d=abs(fract(plane+.5)-.5);
        float seam=smoothstep(.468,.5,max(d.x,d.y));
        c=mix(paint(2.,plane*.226),vec3(.615,.604,.585),.35)*vec3(.791,.831,.91)*(1.-.17*seam);
    } else if(f==MAT_CRAG) {
        if(painted_style) {
            vec2 q=vec2(vTex.x,-p.y+.157*vTex.x);
            c=lab_board((vec2(1423.,1035.)+vec2(618.,482.)*mirrorUV(q*vec2(.112,.076)))/2048.).rgb;
            c*=vec3(.695,.682,.722)*(.57+.44*vColor.r);
        } else {
            vec2 st=abs(n.y)>.57?xy:vec2(p.x+p.z,-p.y);
            vec2 wash=texture(grain,st*.027).ra;
            c=paint(0.,st*vec2(.102,.101)+.081*wash)*.673*vec3(.837,.906,.956)*(.61+.42*wash.x+.12*wash.y);
        }
    } else if(f==MAT_CASE && painted_style) {
        c=boxPaint(k-200.,id==202?uv*vec2(.573,.766)+.095*plane:uv);
        if(id==202)c=mix(c,vColor,.17);
#endif
    } else if(f==MAT_CASE) {
        float j=k-200.;
        if(id==202)c=mix(boxPaint(2.,uv*vec2(.573,.766)+.095*plane),c,.173);
        else if(id==203)c=boxPaint(3.,plane*vec2(2.,1.19))*1.16;
        else if(id==204)c=boxPaint(4.,plane*vec2(1.03,1.83))*vec3(.962,.856,.812);
        else if(id==205)c=boxPaint(5.,uv*.97+.01)*vec3(.779,.672,.611);
        else c=mix(boxPaint(0.,uv*vec2(.51,1.08)+.18*xy),boxPaint(1.,uv*vec2(.326,1.31)+.182*xy.yx),j==1.?.62:.22);
#ifndef LAB_COURTYARD
    } else if(f==MAT_CANAL) {
        vec2 st=mirrorUV(vec2(abs(n.x)>.7?p.z:p.x,-p.y)*vec2(.24,.46));
        c=lab_board((vec2(1423.,1035.)+vec2(618.,482.)*st)/2048.).rgb;
        c*=mix(vec3(.32,.56,.52),vec3(.99,.979,.90),smoothstep(-.82,.03,p.y));
        vec2 salt=texture(grain,xy*.164+p.y*.055).ra;
        float stain=smoothstep(.435,.637,.58*salt.x+.42*salt.y)*smoothstep(-.88,-.47,p.y)*(1.-smoothstep(-.29,-.13,p.y));
        c=mix(c,vec3(.263,.357,.149)*(.614+.89*salt.y),stain*.84);
#endif
    } else if(f==MAT_LEAF) {
        c=ramp(foliageRamp,.11+.9*value(c));
#ifndef LAB_COURTYARD
    } else if(painted_style && (f==MAT_FADED || f==MAT_WOODGRAIN)) {
        c*=.82+.31*texture(grain,plane*.28).r;
    } else if(painted_style && f==MAT_TILE) {
        c=paint(10.,uv)*vec3(.558,.651,.69);
    } else if(f==MAT_TILE) {
        c=(paint(10.,uv)*vec3(.55,.61,.65)+vec3(.016,.018,.022))*(.85+.27*texture(grain,plane*.104).a);
#endif
    } else if(f==MAT_WOODGRAIN) {
        c*=.87+.26*texture(grain,vTex*vec2(.12,1.)).b;
#ifndef LAB_COURTYARD
    } else if(f==MAT_ROUND) {
        float radius=length(uv-.5);
        c=ramp(timberRamp,.69+.065*sin(62.*radius+sin(uv.x*12.)*.8+sin(uv.y*18.)*.6)-.27*smoothstep(.37,.49,radius));
    } else if(f==MAT_FADED) {
        h=value(paint(2.,plane*.53));
        c*=.61+.54*h+.22*texture(grain,plane*.16).r;
        if(id==24)c=mix(c,paint(6.,plane*.82)*.85,.55);
#endif
#endif
#ifdef LAB_SPECIAL_ONLY
    } else if(f==MAT_BRICK || f==MAT_SAND || f==MAT_COURT || f==MAT_COLUMN){
        c=sand_surface(f,id,p,n,plane,contact.r,h);
#endif
    } else c*=t.rgb;
#ifdef LAB_SPECIAL_ONLY
    if (id==4 && (lab_id==5 || lab_id==46) && !battleView && n.y>.85)
        vault_wear(xy,contact,c,rough);
    if(lab_id==5) {
        if(id==32)c=vec3(.079,.051,.046);
        if(id>=21 && id<=23) {
            float top=id==21?smoothstep(.836,1.23,vColor.b):0.;
            c*=(.76+.36*vColor.g)*(1.-.51*top);
            ao*=1.-.836*top;
        }
        if (!FRONT_FACING && id!=4 && (id<21 || id>23)) n=-n;
    }
#else
    // Respect the actual slab faces. Some rooms reuse the same atlas for
    // friezes, table legs and rugs. The broad grass planes never enter here.
    if(n.y>.85 && (f==MAT_FLAGSTONE || id==122 || (id==3 && p.y<.48) || (id==79 && p.y<.26))) {
        c=slab_wear(p,id,contact.r,c,rough);
        h=value(c);
    }
#ifndef LAB_COURTYARD
    if(n.y>.985 && (id==171 || id==1 || id==150 || id==142 || id==166 || id==64))
        c=timber_wear(id,p,c,contact.r,rough);
#endif
#endif
    if(lab_id==44 && (id==151 || id==152)) ao=1.;
    float relief=r.w*(h<0.?value(c):h);
    if(lab_lite && lab_id!=15)relief=0.;
    ALBEDO=lab_light(p,n,k,c,rough,relief,ao,contact);
}
