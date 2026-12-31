shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, ambient_light_disabled, fog_disabled;

// Exploration only: the fallback for devices that lose the full colour pass.
// Silhouettes and motion are the very code the depth pass keeps running in this
// mode, so cards, cut walls and reflections agree with it. The colour side adds
// no shadow reads, derivatives, loops or uniform arrays. The three palette rows
// are recipe, tint + scale and texture window, as in the full program.
#define LAB_COLOR
uniform bool lab_lite;
uniform sampler2D safe_palette : filter_nearest, repeat_disable;
uniform sampler2D inlay : filter_linear_mipmap, repeat_disable;
// The cave and outdoor sheets are mutually exclusive, see CAVE_SLOTS.
#define lightField inlay
#define fern atlas0
#define details atlas1
#define geology atlas2
#define bedrock meadowMap
#include "res://v2/surfaces/depth/vertex.gdshaderinc"
#include "res://v2/surfaces/depth/coverage.gdshaderinc"
#include "res://v2/surfaces/families.gdshaderinc"

uniform sampler2D contacts : filter_linear_mipmap, repeat_disable;
uniform sampler2D rugPaint : filter_linear_mipmap, repeat_disable;
uniform sampler2D muralPaint : filter_linear_mipmap, repeat_disable;
uniform sampler2D joineryPaint : filter_linear_mipmap, repeat_disable;
uniform sampler2D brocadePaint : filter_linear_mipmap, repeat_disable;
uniform int mode;
uniform mat3 timberRamp;
uniform mat3 caneRamp;
uniform mat3 fieldRamp;
uniform mat3 stoneRamp;
uniform mat3 barkRamp;
uniform vec3 morningsky;
uniform vec3 morningbounce;
uniform vec3 morningkey;
uniform vec4 hallBox;
uniform vec4 fogEdge;
uniform float valley;
uniform vec3 lawn_tint;
uniform vec2 path_edge;
uniform vec3 path_color;
uniform vec4 garden_box;
uniform vec4 garden_fog;
uniform float garden_haze;
uniform bool painted_style;
uniform bool laid_stone;

// Without a shadow map every surface is lit. This is the usual open share.
const float OPEN_SUN = .80;

float sat(float x){ return clamp(x,0.,1.); }
float value(vec3 c){ return dot(c,vec3(.28,.59,.13)); }
vec2 mirrorUV(vec2 t){ return 1.-abs(mod(t,2.)-1.); }
vec3 toLight(vec3 c){ return pow(max(c,vec3(0.)),vec3(2.2)); }
vec3 toPrint(vec3 x){
    float v=max(.0001,lab_peak(x));
    float a=min(v,.47)+.56*(1.-exp(-max(v-.47,0.)*1.85));
    return pow(max(x*(a/v),vec3(.0)),vec3(.45455));
}
vec3 ramp(mat3 t,float x){ return mix(mix(t[0],t[1],sat(2.*x)),t[2],sat(2.*x-1.)); }
#include "res://v2/gateways/lighting.gdshaderinc"
// The wear only asks for the pixel footprint to fade fine grain at a distance.
// The width of the view answers that without derivatives.
#define fwidth(x) (.0009*span)
#include "res://v2/surfaces/slab_wear.gdshaderinc"

vec3 sheet(int channel,vec2 uv) {
    if(channel==1) return texture(atlas1,uv).rgb;
    if(channel==2) return texture(inlay,uv).rgb;
    if(channel==3) return texture(rugPaint,uv).rgb;
    if(channel==4) return texture(meadowMap,uv).rgb;
    if(channel==5) return texture(bandsPaint,uv).rgb;
    if(channel==6) return texture(slatePaint,uv).rgb;
    if(channel==7) return texture(joineryPaint,uv).rgb;
    if(channel==8) return texture(brocadePaint,uv).rgb;
    if(channel==9) return texture(iconPaint,uv).rgb;
    if(channel==10) return texture(atlas0,uv).rgb;
    if(channel==11) return texture(atlas2,uv).rgb;
    return texture(muralPaint,uv).rgb;
}
vec3 tile(float slot,vec2 uv) {
    return texture(atlas1,(vec2(mod(slot,4.),floor(slot*.25))+.006+.988*mirrorUV(uv))*.25).rgb;
}
vec3 box_paint(float slot,vec2 uv) {
    return texture(muralPaint,(vec2(mod(slot,3.),floor(slot/3.))+.009+.982*mirrorUV(uv))/vec2(3.,2.)).rgb;
}

// The painted rooms: carpets, cave walls, gates and screens.
vec3 painted(int id,int projection,vec4 rect,float scale,vec3 n) {
    vec3 p=lab_id==46?rockP:vP;
    vec2 st=vTex;
    if(projection==1) {
        vec2 top=abs(n.y)>.58?p.xz:vec2(abs(n.x)>.68?p.z:p.x,-p.y);
        if(lab_id==46) top=mat2(vec2(.95,.311),vec2(-.311,.95))*top;
        st=mirrorUV((top+.5)*scale);
    }
    if(projection==2) {
        vec2 plane=abs(n.y)>.67?p.xz:vec2(abs(n.z)>.67?p.x:p.z,-p.y);
        if(lab_id==46 || id==21) plane=vec2(.73*p.x+.81*p.z-.31*p.y+2.15,-p.y+.141*p.x-.107*p.z);
        st=mirrorUV(plane*scale);
    }
    if(projection==3)
        st=p.x<34.?(p.xz-vec2(23.5,11.5))/vec2(9.,16.):(p.xz-vec2(35.5,18.5))/vec2(9.,9.);
    if(lab_id==31 && id==3) {
        vec2 q=p.xz-vec2(29.5,33.5);
        if(max(abs(q.x),abs(q.y))<3. && n.y>.8) {
            rect=vec4(.505,.005,.490,.490);
            st=.5+q/6.;
        }
    }
    return texture(brocadePaint,rect.xy+rect.zw*clamp(st,0.,1.)).rgb;
}

vec3 pigment_of(int id,vec4 r,vec4 t,vec4 rect,vec3 n,vec4 contact) {
    int f=int(r.x);
    vec3 p=vP, c=vColor;
    vec2 uv=clamp(vTex,0.,1.), xy=p.xz;
    vec2 plane=abs(n.y)>.61?xy:vec2(abs(n.z)>.65?p.x:p.z,-p.y);
    // In the painted palette these untextured supports keep their vertex colour.
    if(painted_style && (f==MAT_BLOCK || f==MAT_CLIFF || f==MAT_FLAGSTONE || f==MAT_CANAL || f==MAT_ROUND))
        f=MAT_VERTEX;
    if(lab_id==46 && (id==71 || id==73)) return texture(muralPaint,vTex).rgb;
    if(lab_id==46 && id==72) return vec3(.84,.83,.752);
    if(river_board==63. && (id==193 || id==200)) {
        bool bronze=id==193;
        vec3 face=texture(meadowMap,(bronze?vec2(343.,3.)+674.*uv:vec2(3.,1155.)+370.*uv)/2048.).rgb;
        return mix(bronze?vec3(.698,.43,.156):vec3(.572,.545,.501),face,smoothstep(.057,.142,face.r));
    }
    if(f==MAT_PAINTED) return painted(id,int(r.y),rect,t.w,n)*t.rgb;
    if(f==MAT_ATLAS) {
        vec2 st=t.w>0.?mirrorUV(plane*t.w):uv;
        if(lab_id==14 && id==9) st=mirrorUV(vTex);
        if(id==16 && lab_id==70) st=fract(vTex);
        if(id==129 && river_board==0.) st=vec2(uv.y,uv.x);
        if(id==118 && !painted_style) st=mirrorUV(plane*vec2(.314,.67));
        if(id==64) st=mirrorUV(vec2(p.x+p.z,abs(n.y)>.63 && !painted_style?p.z:p.y)*vec2(.43,1.));
        if(id>=150 && lab_id==1070 && t.w>0.) st=mirrorUV(plane*vec2(.612,.396));
        c=sheet(int(abs(r.y)),rect.xy+rect.zw*st)*t.rgb;
        if(r.y<0.) c*=vColor;
        if(id==54 && lab_id!=46 && lab_id!=5) {
            float thread=smoothstep(.33,.696,value(c));
            c=vColor*mix(.41,1.13,thread)*vec3(1.,.88,.75);
        }
        return c;
    }
    if(f==MAT_TIMBER) {
        float tone=value(vColor);
        if(id==18) return ramp(barkRamp,.34+.78*(value(texture(atlas2,.008+.484*mirrorUV(vTex*vec2(.72,.47))).rgb)-.34)+.68*(tone-.24));
        if(id==2 && !painted_style) {
            vec2 st=vec2(abs(n.y)>.75?p.x+p.z:vTex.x,vTex.y)*vec2(.71,.38)+.136*xy;
            return ramp(caneRamp,.45+(tone-.54)*1.11+(value(texture(atlas0,.008+.484*mirrorUV(st)).rgb)-.531)*1.12);
        }
        vec2 st=abs(n.y)>.7?xy:vec2(abs(n.x)>.65?p.z:p.x,p.y);
        float h=value(texture(atlas0,vec2(.508,.008)+.484*mirrorUV(st*vec2(.36,.24))).rgb);
        return ramp(timberRamp,.27+(tone-.24)*1.42+(h-.24)*1.15);
    }
    if(f==MAT_BLOCK) {
        vec2 u=xy+p.y*vec2(.45,.26);
        float h=value(texture(atlas0,vec2(.008,.508)+.484*mirrorUV(.64*u)).rgb);
        c=ramp(stoneRamp,.49+(value(vColor)-.41)*.82+(h-.46)*1.21);
        vec2 d=abs(fract(u+.5)-.5);
        c*=1.-.18*smoothstep(.31,.5,max(d.x,d.y));
        if(!laid_stone) return c;
        return mix(c,tile(2.,u*.46)*vec3(.88,.90,.88),.69)*.92;
    }
    if(f==MAT_MEADOW) return texture(meadowMap,clamp(xy,0.,56.)/56.).rgb;
    if(f==MAT_YARD) {
        vec2 wash=texture(grain,xy*.036).ra;
        vec2 soft=xy+.67*(wash-.5);
        float path=smoothstep(path_edge.x,path_edge.y,texture(contacts,soft/64.).g+.28*(wash.y-.5));
        if(petal_count>0) {
            vec2 st=rect.xy+rect.zw*mirrorUV(soft*t.w);
            return mix(texture(slatePaint,st).rgb*t.rgb,texture(slatePaint,vec2(.5,0.)+st).rgb*path_color,path)*(.80+.36*wash.x);
        }
        vec3 lawn=tile(1.,soft*.144), dirt=tile(7.,soft*.15);
        lawn=mix(lawn,vec3(value(lawn)),.294)*lawn_tint;
        c=mix(lawn,dirt*vec3(.732,.697,.683),path)*(.82+.35*wash.x);
        return mix(dirt*vec3(.553,.621,.537),c,smoothstep(-.47,-.168,p.y));
    }
    if(f==MAT_MOSS) {
        vec2 speck=texture(grain,xy*.043).ra;
        c=tile(1.,xy*.221+.13*speck)*vec3(.755,.80,.785)*(.82+.28*speck.x+.14*speck.y);
        if(lab_id==52) {
            float d=min(length((xy-vec2(33.9,26.24))*vec2(.84,.67)),length((xy-vec2(32.38,37.18))*vec2(1.22,.93)));
            float lane=(1.-smoothstep(.2,1.14,abs(p.z-28.75+.56*sin(p.x*.66))))*smoothstep(29.,32.,p.x);
            c=mix(c,vec3(.685,.538,.347)*(.78+.24*speck.y),max(.86*(1.-smoothstep(1.19,2.79,d+1.3*(speck.x-.5))),lane*.54));
        }
        return c;
    }
    if(f==MAT_CLIFF) {
        vec2 st=abs(n.y)>.61?xy:vec2(p.x+p.z,-p.y+.2*p.z);
        c=mix(tile(0.,st*.138),texture(atlas2,vec2(.255,.755)+.24*mirrorUV(st*.197)).rgb,.42);
        return c*vec3(.845,.88,.845)*(.78+.26*value(vColor));
    }
    if(f==MAT_STRIPE) {
        vec2 st=uv;
        if(id==37) st=mirrorUV(vec2(p.y*.23,(p.x+p.z)*1.19));
        if(id==39) st=mirrorUV(vec2((p.x+p.z)*.42,p.y*1.9));
        if(painted_style && (id==37 || id==39)) st=mirrorUV(vec2(p.x+p.z,p.y)*vec2(.43,1.8));
        return texture(bandsPaint,vec2(st.x,(float(id)-36.)*.25+.014+st.y*.219)).rgb*(id==38?.79:.93);
    }
    if(f==MAT_VERDIGRIS) return c*.95;
    if(f==MAT_PLASTER) {
        c=tile(5.,plane*vec2(.239,.319));
        if(painted_style) return c*.84;
        vec3 brick=texture(inlay,(vec2(3.,0.)+.006+.988*mirrorUV(plane*vec2(.318,.397)))*.25).rgb;
        return mix(c*vec3(.791,.839,.894),brick,.103+.712*(1.-smoothstep(.12,.76,p.y)));
    }
    if(f==MAT_FLAGSTONE) {
        vec2 d=abs(fract(plane+.5)-.5);
        c=mix(tile(2.,plane*.226),vec3(.615,.604,.585),.35)*vec3(.791,.831,.91);
        return c*(1.-.17*smoothstep(.468,.5,max(d.x,d.y)));
    }
    if(f==MAT_CRAG) {
        if(painted_style) {
            vec2 q=mirrorUV(vec2(vTex.x,-p.y+.157*vTex.x)*vec2(.112,.076));
            return lab_board((vec2(1423.,1035.)+vec2(618.,482.)*q)/2048.).rgb*vec3(.695,.682,.722)*(.57+.44*vColor.r);
        }
        return tile(0.,(abs(n.y)>.57?xy:vec2(p.x+p.z,-p.y))*.102)*vec3(.50,.54,.57);
    }
    if(f==MAT_CASE) {
        if(painted_style) return box_paint(float(id-200),id==202?uv*vec2(.573,.766)+.095*plane:uv);
        if(id==202) return mix(box_paint(2.,uv*vec2(.573,.766)+.095*plane),c,.173);
        if(id==203) return box_paint(3.,plane*vec2(2.,1.19))*1.16;
        if(id==204) return box_paint(4.,plane*vec2(1.03,1.83))*vec3(.962,.856,.812);
        if(id==205) return box_paint(5.,uv*.97+.01)*vec3(.779,.672,.611);
        return mix(box_paint(0.,uv*vec2(.51,1.08)+.18*xy),box_paint(1.,uv*vec2(.326,1.31)+.182*xy.yx),id==201?.62:.22);
    }
    if(f==MAT_CANAL) {
        vec2 st=mirrorUV(vec2(abs(n.x)>.7?p.z:p.x,-p.y)*vec2(.24,.46));
        c=lab_board((vec2(1423.,1035.)+vec2(618.,482.)*st)/2048.).rgb;
        return c*mix(vec3(.32,.56,.52),vec3(.99,.979,.90),smoothstep(-.82,.03,p.y));
    }
    if(f==MAT_LEAF) return ramp(foliageRamp,.11+.9*value(c));
    if(f==MAT_TILE) return (tile(10.,uv)*vec3(.55,.61,.65)+vec3(.016,.018,.022))*.985;
    if(f==MAT_ROUND) return ramp(timberRamp,.69-.27*smoothstep(.37,.49,length(uv-.5)));
    if(f==MAT_FADED && !painted_style) {
        c*=.72+.54*value(tile(2.,plane*.53));
        return id==24?mix(c,tile(6.,plane*.82)*.85,.55):c;
    }
    if(f==MAT_FADED || f==MAT_WOODGRAIN) return c*.98;
    if(f==MAT_COLUMN) {
        vec3 wood=tile(7.,(abs(n.y)>.7?xy:vec2(p.x+p.z,p.y))*vec2(.342,.886));
        return id==13?mix(vec3(.572,.097,.058),wood,.26):wood*vec3(.908,.781,.66);
    }
    if(f==MAT_BRICK) {
        vec2 a=vec2(abs(n.x)>.71?p.z:p.x,-p.y);
        vec2 mot=texture(grain,plane*.047).ra;
        vec3 brick=tile(0.,a*vec2(.206,.293));
        vec3 wall=id==1?mix(brick,tile(1.,plane*vec2(.183,.273)),.27+.659*smoothstep(.31,.709,mot.x*.69+.419*mot.y)):mix(tile(6.,plane*.361),brick,.72);
        wall*=vec3(.832,.893,1.012);
        wall=mix(wall,vec3(.42,.311,.231),.311*(1.-smoothstep(.4,1.411,p.y)));
        return mix(wall,vec3(.716,.493,.286),.71*(1.-smoothstep(.05,.21,p.y)));
    }
    if(f==MAT_COURT) {
        vec2 mot=texture(grain,xy*.047).ra;
        float margin=min(min(p.x-14.52,36.49-p.x),min(p.z-12.5,41.51-p.z));
        float bank=max(1.-smoothstep(.12,1.63,margin),sat(1.92*(1.-contact.r)));
        float cover=.91*smoothstep(.524,.735,.41*mot.x+.59*mot.y+.303*bank);
        return mix(tile(2.,xy*.113)*vec3(.867,.875,.962)*(.816+.31*mot.y),tile(3.,xy*.143)*vec3(.852,.897,1.048),cover);
    }
    if(f==MAT_SAND) {
        vec2 mot=texture(grain,xy*.047).ra;
        vec2 w=xy+.698*mot;
        float amount=smoothstep(.123,.785,texture(contacts,w/64.).g+.489*(mot.y-.5)+.311*(mot.x-.489));
        amount*=1.-smoothstep(.0,6.,length(xy-clamp(xy,0.,63.)));
        vec3 dune=mix(tile(3.,w*.069),tile(1.,w*.178)*vec3(1.046,.967,.814),.5)*.95;
        return mix(dune,tile(4.,w*.18)*vec3(.941,1.074,1.027),amount*.91)*(.78+.271*mot.x+.161*mot.y);
    }
    return c*t.rgb;
}

// One colour of light per kind of place. The baked fields carry the lamps, the
// openings and the fade into the dark, so the caves keep their black surround.
vec3 cave_light(vec3 p,vec3 n,float k,vec3 base,float ao) {
    vec2 at=k==12.?player.xz:p.xz;
    vec4 area=texture(lightField,at/64.);
    bool wall=k>=21. && k<=23.;
    vec3 abyss=vec3(.016,.024,.042);
    if(k==4. && (area.r<.54 || p.z>63.54)) {
        vec3 crust=texture(bedrock,.004+.992*mirrorUV(p.xz*.137)).rgb;
        return abyss+4.*area.r*area.r*(1.-smoothstep(61.,63.53,p.z))*(crust*vec3(.153,.21,.241)+vec3(.014,.026,.037));
    }
    float height=p.y+.18144;
    float sun=texture(lightField,(at-lightDir.xz*height/max(.001,lightDir.y))/64.).g;
    vec3 sky=mix(morningkey,vec3(1.238,1.504,1.764),smoothstep(32.,45.,at.y))*sun*(.206+.857*sat(dot(n,lightDir)));
    vec3 fill=mix(morningbounce,morningsky,.5+.5*n.y)*.87;
    vec3 lamp=vec3(4.68,1.78,.38)*area.b*(.78+.24*n.y)/(1.+.75*(height-.63)*(height-.63));
    if(k==4.) {
        vec4 field=texture(geology,rockP.xz/64.);
        ao*=mix(.359,1.,smoothstep(.016,.749,1.88*field.r))*(.448+.552*field.a);
    }
    vec2 delta=at-player.xz;
    vec3 c=base*(fill+sky+lamp+vec3(.263,.205,.126)*exp(-.26*dot(delta,delta)))*(.127+.873*ao);
    if(wall) {
        float level=rockP.y+.18144;
        float facing=smoothstep(-.69,.44,dot(vTex,towardsEye));
        c*=mix(1.,.205+.798*facing,smoothstep(.054,.331,level))*(.686+.521*smoothstep(-.16,.612,p.y));
        c*=mix(texture(geology,rockP.xz/64.).a,1.,smoothstep(.05,.29,level));
        if(k==21.) c*=1.-smoothstep(.778,1.172,vColor.b);
    }
    if(k==12.) c=base*(.684*fill+.485*sky+.387*lamp+vec3(.55,.462,.39));
    if(k==24.) c*=.637;
    if(k==44. || k==45.) c=vec3(4.5,1.72,.324)*(k==44.?.42:1.);
    if(k==47.) c+=vec3(.214,.358,.417);
    if(k==85.) c=vec3(.747,.398,.066);
    if(k==48. || k==77. || k==84.) c=base*(1.05+.351*area.b+.474*sun);
    if(k==87.) c=base*(.346+1.382*sat(n.y+.17));
    if(k==46. || k==49. || k==25. || k==26. || k==43. || k==64. || k==81. || k==82. || k==127. || (k>=51. && k<=54.)) c+=.25*base;
    if(k>=71. && k<=73.) c=base*(vec3(.515,.559,.567)+.16*sat(dot(n,lightDir)))+.13*c;
    vec3 result=toPrint(c);
    if(engraved && (wall || k==24.)) result=gateway_rubbing(result,rockP);
    if(wall || k==4. || k==24. || k==46.) result=mix(result,abyss,smoothstep(60.5,63.5,p.z));
    if(k==21.) result=mix(result,vec3(.009,.02,.036),smoothstep(1.033,1.177,vColor.b));
    return result;
}

vec3 vault_light(vec3 p,vec3 n,float k,vec3 col,float ao,vec4 field) {
    if(k==56.) return col;
    if(k==57.) return col*vec3(1.64,.93,.65)+vec3(.23,.025,.009);
    if(k==12.) return vec3(.025,.028,.047)+.1*col;
    if(k==62.) {
        vec2 q=2.*vTex-1.;
        vec3 jewel=texture(atlas1,vec2(.129,.629)+vTex*.117).rgb;
        return vec3(.021,.13,.36)+jewel*vec3(.114,.26,.68)+vec3(.31,.61,.76)*exp(-5.*dot(q,q))*.413;
    }
    vec3 key=vec3(.34,.78,1.15)*field.g+vec3(1.39,.66,.22)*field.b;
    vec3 light=mix(vec3(.148,.126,.133),vec3(.201,.253,.345),sat(.5+.5*n.y))
        +key*(.312+OPEN_SUN*(.147+.853*sat(dot(n,lightDir)))*1.68);
    vec3 lamp=player-p;
    float range2=dot(lamp.xz,lamp.xz);
    light+=vec3(.48,.27,.13)*exp(-.169*range2)*(.32+.68*sat(dot(n,normalize(lamp+vec3(0.,1.4,0.)))));
    if(k>=21. && k<=23.) light+=key*(.125+.263*sat(dot(n,vec3(-.56,.37,.73))));
    if(k==33. || k==34.) light+=vec3(.198,.462,.687);
    if(k>=38. && k<=44.) light+=vec3(.456,.239,.119);
    if(k>=50. && k<=55.) light+=key*vec3(.61,.47,.398);
    if(k==60.) light+=vec3(.724,.621,.421);
    if(k==61. || k==64.) light+=vec3(.659,.641,.679);
    vec3 lit=toLight(col)*light*ao;
    if(k==4.) {
        lit*=(.19+.81*field.r)*(1.-.46*exp(-range2*4.7));
        return toPrint(lit)*mix(.24,1.,smoothstep(.034,.78,field.a));
    }
    return toPrint(lit);
}

vec3 lake_light(vec3 p,vec3 n,float k,vec3 base,float ao,vec4 field) {
    float hemi=sat(.5+.5*n.y);
    float vis=mix(valley>.5?1.-field.a:.28+.72*field.r,1.,smoothstep(.03,1.42,p.y));
    float light=OPEN_SUN*(k>=46.?.67:(.104+.896*sat(dot(n,lightDir))));
    vec3 fill=mix(morningbounce,morningsky,hemi), sun=morningkey;
    if(valley<.5) {
        fill=mix(vec3(.163,.218,.284),vec3(.313,.422,.577),hemi);
        sun=mix(vec3(1.264,2.609,3.176),vec3(4.246,2.979,1.429),smoothstep(35.,44.,p.x)+.58*smoothstep(35.,43.,p.z));
        light*=.044+1.497*texture(contacts,(p.xz-lightDir.xz*p.y/lightDir.y)/64.).g;
    }
    vec3 lit=base*(fill+sun*light*(k==5.?.674:1.))*mix(.139,1.,sat(vis*ao));
    if(k==4.) lit+=base*vec3(.242,.611,.732)+vec3(.048,.111,.131);
    if(k==12. || k==31.) lit=base*(.59+.46*fill+.33*sun*light);
    if(k>=46.) lit+=base*vec3(.32,.33,.144);
    vec3 tone=toPrint(lit);
    if(k==6.) tone=mix(tone,vec3(.583,.702,.851),.719*smoothstep(3.,16.,p.y));
    if(k==1.) tone=mix(vec3(.014,.019,.029),tone,smoothstep(.001,.451,field.r));
    if(valley<.5 && k!=12.) tone=mix(tone,vec3(.012,.016,.023),smoothstep(1.,6.,max(p.x-47.,p.z-45.))*smoothstep(3.,9.,length(p.xz-player.xz)));
    return tone;
}

vec3 open_light(vec3 p,vec3 n,float k,vec3 base,float ao,vec4 field) {
    float cavity=sat(ao*mix(field.r,1.,sat(.72*p.y)));
    if(lab_id==15) {
        float visibility=mix(.124,1.,sat(ao*mix(field.r,1.,smoothstep(.08,1.36,p.y))));
        vec3 sky=mix(morningbounce,morningsky,.5+.5*n.y)*.92;
        float energy=OPEN_SUN*(k==10.?.638:.087+.913*sat(dot(n,lightDir)))*(k==16.?.673:1.);
        vec3 c=base*(sky+energy*morningkey)*visibility;
        if(k==15.) c=base*vec3(1.246,.97,.773)*(.024+1.64*smoothstep(-.719,.028,p.y));
        if(k==12.) c=base*(.519+.658*sky+.633*OPEN_SUN*morningkey);
        float edge=max(abs(p.x-26.),abs(p.z-27.));
        return mix(toPrint(c),vec3(.819,.684,.514),.756*smoothstep(20.,43.,edge));
    }
    vec4 box=hallBox;
    if(petal_count>0) box=garden_box;
    if(painted_style) box=lab_id==31?vec4(22.9,12.9,37.1,27.1):vec4(11.,11.,100.,40.);
    if(lab_id==36) box=vec4(14.,-100.,44.,24.);
    if(lab_id==52) box=vec4(15.77,17.155,27.23,38.845);
    vec2 edge=min(p.xz-box.xy,box.zw-p.xz);
    float inside=sat(.5+.5*min(edge.x,edge.y));
    vec3 fill=mix(morningbounce,morningsky,.5+.5*n.y);
    fill=mix(fill,.26*fill+vec3(.406,.329,.296),inside);
    if(lab_id==52) {
        vec3 lamp=p-vec3(26.5,1.68,p.z<27.5?25.:30.);
        fill+=vec3(.84,.37,.114)/(.78+dot(lamp,lamp));
    }
    float nl=dot(n,lightDir), diffuse=sat(nl*1.075+.032);
    bool petals=k>=130. && k<(petal_count>0?130.+float(petal_count):140.);
    if((k>=87. && k<=89.) || petals || k==5. || k==6. || k==19. || k==27.) {
        diffuse=.195+.33*abs(nl);
        fill+=vec3(.135,.147,.116);
        if(petals) fill+=vec3(.38,.32,.304)*(.9-.36*vTex.y);
    }
    if(k==4.) diffuse*=lab_id==70?.435:.63;
    // Rooms sit in the shade of their own walls most of the day.
    float sun=OPEN_SUN*diffuse*(1.-.55*inside);
    if(lab_id==70 && k!=4.) sun*=.55;
    vec3 lit=fill*(.1+.9*cavity)+morningkey*(sun*(.57+.43*cavity));
    if(k==31. || k==12.) lit=mix(lit,vec3(1.),.69);
    vec3 c=base*lit;
    if(k==42. || k==54.) c+=vec3(1.27,.55,.126);
    if(k==43.) c+=vec3(.205,.041,.008);
    if(k==117.) c*=vec3(.818,.884,.932);
    if(painted_style && (k==4. || k==123. || k==21.)) {
        if(lab_id==31) {
            float mist=smoothstep(1.,21.,max(max(7.-p.x,p.x-52.),-p.z));
            c=mix(c,vec3(.21,.341,.383),.38*mist);
        } else if(k!=21.) {
            float edgeFog=max(max(10.-p.x,9.-p.z),max(p.x-61.,p.z-57.));
            float mist=max(smoothstep(1.,20.,edgeFog),k==123.?.81*smoothstep(.9,10.,vTex.y):0.);
            c=mix(c,vec3(.318,.504,.53),.87*mist*mist);
        }
    }
    vec3 tone=toPrint(c);
    if(lab_id==1070 && k==123.) tone=mix(tone,vec3(.568,.654,.72),.078+.153*sat(.10*p.y));
    if(lab_id==1070 || lab_id==36 || petal_count>0) {
        vec4 bounds=petal_count>0?garden_fog:(lab_id==36?vec4(29.,29.,23.,42.):fogEdge);
        vec2 delta=abs(p.xz-bounds.xy);
        float fringe=sat((max(delta.x,delta.y)-bounds.z)/max(1.,bounds.w-bounds.z));
        tone=mix(tone,vec3(.56,.68,.72),(petal_count>0?garden_haze:.33)*fringe*fringe);
    }
    return tone;
}

// The lens cannot blend a cutaway patch here. Whatever stands between the
// camera and the hero is thinned out instead, like the leaves in front of the
// other people (lab_npc_occluder), but walls and roofs give way as well.
bool hides_hero(vec2 pixel) {
    if(reflectPass || cutaway || battleView || vP.y<player.y+.06) return false;
    vec3 eye=normalize(vec3(viewMatrixU[0].z,viewMatrixU[1].z,viewMatrixU[2].z));
    vec3 right=normalize(vec3(-eye.z,0.,eye.x));
    vec3 d=vP-player-vec3(0.,.9,0.);
    float z=dot(d,eye);
    if(z<.2) return false;
    float near=length(vec2(dot(d,right)/.86,dot(d,cross(right,eye))/1.22));
    if(near>=1.) return false;
    float noise=fract(52.9829189*fract(dot(pixel,vec2(.06711056,.00583715))));
    return noise<.84*smoothstep(.2,.55,z)*(1.-smoothstep(.62,1.,near));
}

void fragment() {
    vec4 card;
    if(!lab_visible(FRAGCOORD.xy,VIEWPORT_SIZE,FRONT_FACING,card)) discard;
    if(hides_hero(FRAGCOORD.xy)) discard;
    float k=floor(vInfo.x+.5);
    int id=int(clamp(k,0.,255.));
    vec3 p=vP, n=normalize(vN);
    vec4 contact=texture(contacts,lab_id==70?(p.xz-4.)/48.:p.xz/64.);
    vec3 c=card.a>0.?card.rgb:pigment_of(id,texelFetch(safe_palette,ivec2(id,0),0),
        texelFetch(safe_palette,ivec2(id,1),0),texelFetch(safe_palette,ivec2(id,2),0),n,contact);
    int family=int(texelFetch(safe_palette,ivec2(id,0),0).x);
    if(card.a==0. && n.y>.85 && lab_id!=4 && lab_id!=5 && lab_id!=14 && lab_id!=15 && lab_id!=46
        && ((family==MAT_FLAGSTONE && !painted_style) || id==122 || (id==3 && p.y<.48) || (id==79 && p.y<.26))) {
        float gloss=.5;
        c=slab_wear(p,id,contact.r,c,gloss);
    }
    float ao=vInfo.z;
    if(lab_id==44 && (id==151 || id==152)) ao=1.;
    if(lab_id==5) {
        if(id==32) c=vec3(.079,.051,.046);
        if(id>=21 && id<=23) {
            float top=id==21?smoothstep(.836,1.23,vColor.b):0.;
            c*=(.76+.36*vColor.g)*(1.-.51*top);
            ao*=1.-.836*top;
        } else if(!FRONT_FACING && id!=4) n=-n;
    }
    vec2 shoe=p.xz-player.xz;
    if(abs(p.y-player.y)<.23) contact.r*=1.-.5*exp(-6.*dot(shoe,shoe));

    if(lab_id==5) c=vault_light(p,n,k,c,ao,contact);
    else if(lab_id==46) c=cave_light(p,n,k,toLight(c),ao);
    else if(lab_id==4) c=lake_light(p,n,k,toLight(c),ao,contact);
    else if(lab_id==14) c=gateway_light(p,k,c,mix(morningbounce,morningsky,.5+.5*n.y),OPEN_SUN,dot(n,lightDir),0.,
        ao*mix(contact.r,1.,smoothstep(.07,1.52,p.y)),0.);
    else c=open_light(p,n,k,toLight(c),ao,contact);
    ALBEDO=clamp(c,0.,1.);
}
