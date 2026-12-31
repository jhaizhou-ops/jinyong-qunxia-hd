// Surface lighting in world space. Only the final colour is display encoded.
// The shadow atlas stores packed linear depth with its vertical axis flipped.
float ll_depth(vec2 uv) {
    return _unpack(texture(sunMap,_fy(uv))).r;
}
float ll_shadow(vec3 p, vec3 n) {
    vec3 q=(shadowMatrix*vec4(p+n*.018,1.)).xyz*.5+.5;
    if (max(abs(q.x-.5),abs(q.y-.5))>.497) return 1.;
    float z=q.z-.00036*(2.-abs(dot(lightDir,n)));
    float size=max(1.,shadowRes);
    float pixel=1./size;
    // Bilinear comparison filtering in texel space keeps a moving shadow
    // edge continuous, including when the shadow viewport is recentered.
    vec2 texel=q.xy*size-.5;
    vec2 f=fract(texel);
    vec2 a=(floor(texel)+.5)*pixel;
    vec2 b=a+pixel;
    vec4 depth=vec4(ll_depth(a),ll_depth(vec2(b.x,a.y)),ll_depth(vec2(a.x,b.y)),ll_depth(b));
    vec4 visible=step(vec4(z),depth);
    float contact=mix(mix(visible.x,visible.y,f.x),mix(visible.z,visible.w,f.x),f.y);
    if (lab_lite) return contact;

    // The inner four taps also estimate blocker distance for the outer ring.
    // Keep contact edges narrow and soften suspended branches and eaves.
    float gap=dot(max(vec4(z)-depth,vec4(0.)),vec4(1.))/max(1.,4.-dot(visible,vec4(1.)));
    float penumbra=smoothstep(.0003,.028,gap);
    vec2 u=vec2(.92,.38)*pixel*(1.+1.16*penumbra);
    vec2 v=vec2(-u.y,u.x);
    vec4 ring=vec4(ll_depth(q.xy+u),ll_depth(q.xy-u),ll_depth(q.xy+v),ll_depth(q.xy-v));
    float outer=dot(smoothstep(vec4(z-.00013),vec4(z+.00013),ring),vec4(.25));
    return mix(contact,outer,.39+.18*penumbra);
}

float ll_sole(vec2 pos, vec3 a, vec3 b) {
    vec2 axis=b.xy-a.xy;
    vec3 nearest=mix(a,b,sat(dot(pos-a.xy,axis)/max(.00001,dot(axis,axis))));
    float h=max(0.,nearest.z);
    vec2 d=(pos-nearest.xy)/(.118+.51*h);
    return exp(-dot(d,d)-10.*h);
}

float ll_band(float x, vec4 edges) {
    return smoothstep(edges.x,edges.y,x)*(1.-smoothstep(edges.z,edges.w,x));
}
#ifdef LAB_OPEN_AIR
vec3 lab_light(vec3 p, vec3 n, float k, vec3 col, float rough, float bump, float ao, vec4 field) {
    // Recover the relief signal of the authored stone and timber on desktop.
    // Derivatives come from the same pigment lookup, with no extra samples.
    if (!lab_lite) {
        vec3 dx=dFdx(p),dy=-dFdy(p);
        vec3 tx=cross(dy,n),ty=cross(n,dx);
        float det=dot(dx,tx);
        vec3 gradient=(tx*dFdx(bump)-ty*dFdy(bump))*sign(det)/max(abs(det),.00001);
        n=normalize(n-clamp(gradient,vec3(-.16),vec3(.16)));
    }
    float sh=ll_shadow(p,n);
    if (mode==1) return .52+.47*n;
    if (mode==2) return vec3(sh);
    float oc=field.r;
    vec2 d=p.xz-player.xz;
    if (dot(d,d)<2.6 && n.y>.4 && p.y<player.y+.25) {
        float feet=max(ll_sole(p.xz,sole0,sole1),ll_sole(p.xz,sole2,sole3));
        oc*=(1.-.91*feet)*(1.-.43*exp(-5.*dot(d,d)));
    }
    float cavity=sat(ao*mix(oc,1.,sat(.72*p.y)));

    // A soft edge between cool sky fill and warm diffuse transport indoors.
    vec4 box=hallBox;
    if (petal_count>0) box=garden_box;
    if (painted_style) box=lab_id==31?vec4(22.9,12.9,37.1,27.1):vec4(11.,11.,100.,40.);
    if (lab_id==36) box=vec4(14.,-100.,44.,24.);
    if (lab_id==52) box=vec4(15.77,17.155,27.23,38.845);
    vec2 edge=min(p.xz-box.xy,box.zw-p.xz);
    float inside=sat(.5+.5*min(edge.x,edge.y));
    vec3 fill=mix(morningbounce,morningsky,.5+.5*n.y);
    fill=mix(fill,.26*fill+vec3(.406,.329,.296),inside);
#ifndef LAB_COURTYARD
    // Reflected lantern light at the two entrances of the lakeside hall.
    if (lab_id==52) {
        vec3 lamp=p-vec3(26.5,1.68,p.z<27.5?25.:30.);
        fill+=vec3(.84,.37,.114)/(.78+dot(lamp,lamp));
    }
#endif

    // Foliage admits sunlight through the reverse side of each card.
    vec3 eye=normalize(cameraPosition-p);
    float edgeLight=1.-sat(abs(dot(n,eye)));
    float nl=dot(n,lightDir);
    float diffuse=sat(nl*1.075+.032);
    bool petals=k>=130. && k<(petal_count>0?130.+float(petal_count):140.);
    float scatter=.024*edgeLight;
    if ((k>=87. && k<=89.) || petals || k==5. || k==6. || k==19. || k==27.) {
        diffuse=.195+.33*abs(nl);
        fill+=vec3(.135,.147,.116);
        scatter+=.038+.078*sat(-nl);
        if (petals) fill+=vec3(.38,.32,.304)*(.9-.36*vTex.y);
    }
    // A single projected noise field ties patches of sunlight together
    // across the ground, building facades and canopy.
    vec2 projected=p.xz-lightDir.xz*(p.y*1.44);
    vec4 skyMask=texture(grain,projected*.014+vec2(.413,.036));
    if (k==4.) {
        diffuse*=lab_id==70?.435:.63;
        // The painted Peach Island clearing has no separate trail texture.
        // Keep the fine channels on the soil, away from blossom cards.
        float grainLevel=.72*skyMask.g+.28*skyMask.b-.511;
        col*=1.+(finish_id==75?.235:.063)*grainLevel;
    }
    float cloud=.81*skyMask.r+.19*skyMask.a;
    float sunlight=.61+.73*smoothstep(.21,.79,cloud);
    float sun=sh*diffuse*(1.-.24*inside)*(lab_id==70?1.:sunlight);
    vec3 lit=fill*(.1+.9*cavity)+morningkey*(sun*(.57+.43*cavity));
    if (k==31.||k==12.) lit=mix(lit,vec3(1.),.69);
    vec3 c=toLight(col)*lit+morningkey*(sh*scatter*edgeLight*edgeLight);
    if (k==42.||k==54.) c+=vec3(1.27,.55,.126);
    if (k==43.) c+=vec3(.205,.041,.008);
    if (k==117.) c*=vec3(.818,.884,.932);
#ifndef LAB_COURTYARD
    // The painted mountain backdrop uses a ground fade and a second
    // height fade on distant cliff cards. Keep both in linear colour.
    if (painted_style && (k==4. || k==123. || k==21.)) {
        if (lab_id==31) {
            float mist=smoothstep(1.,21.,max(max(7.-p.x,p.x-52.),-p.z));
            c=mix(c,vec3(.21,.341,.383),.38*mist);
        } else if (k!=21.) {
            float edgeFog=max(max(10.-p.x,9.-p.z),max(p.x-61.,p.z-57.));
            float mist=max(smoothstep(1.,20.,edgeFog),k==123.?.81*smoothstep(.9,10.,vTex.y):0.);
            c=mix(c,vec3(.318,.504,.53),.87*mist*mist);
        }
    }
#endif
    vec3 tone=toPrint(c);
    if (lab_id==1070 && k==123.)
        tone=mix(tone,vec3(.568,.654,.72),.078+.153*sat(.10*p.y));
    vec4 bounds=petal_count>0?garden_fog:(lab_id==36?vec4(29.,29.,23.,42.):fogEdge);
    vec2 delta=abs(p.xz-bounds.xy);
    float fringe=sat((max(delta.x,delta.y)-bounds.z)/max(1.,bounds.w-bounds.z));
    if (lab_id==1070 || lab_id==36 || petal_count>0)
        tone=mix(tone,vec3(.56,.68,.72),(petal_count>0?garden_haze:.33)*fringe*fringe);
    return tone;
}
#else
// In the grotto the baked light field encodes the aperture, sky and bronze lamps.
// Natural rock carries moisture as 1-roughness and cavity attenuation in ao.
#include "res://v2/gateways/lighting.gdshaderinc"

vec3 ll_cave(vec3 p, vec3 n, float k, vec3 albedo, float gloss, float ao, float shoe,
             vec3 eye, float sh, vec3 fill, float nh, float rim) {
    vec2 at=k==12.?player.xz:p.xz;
    vec2 uv=at/64.;
    vec4 area=texture(lightField,uv);
    bool wall=k>=21.&&k<=23.;
    bool rock=wall||k==4.||k==24.;
    vec3 abyss=vec3(.016,.024,.042);
    if (k==4.&&(area.r<.54||p.z>63.54)) {
        vec2 coord=p.xz*.137+.077*texture(grain,p.xz*.028+p.y*.005).ra;
        vec3 crust=texture(bedrock,.004+.992*mirrorUV(coord)).rgb;
        return abyss+4.*area.r*area.r*(1.-smoothstep(61.,63.53,p.z))*(crust*vec3(.153,.21,.241)+vec3(.014,.026,.037));
    }
    float height=p.y+.18144;
    vec2 path=at-lightDir.xz*height/max(.001,lightDir.y);
    float sun=texture(lightField,path/64.).g;
    float veil=.76+.73*texture(grain,path*.087).r;
    vec3 sky=mix(morningkey,vec3(1.238,1.504,1.764),smoothstep(32.,45.,at.y));
    sky*=sun*veil*(.362+.757*sh)*(.206+.857*sat(dot(n,lightDir)));
    fill*=.568+.61*texture(grain,p.xz*.028+p.y*.005).r;
    float warm=area.b*(.937+.039*sin(tick*3.2+p.x)+.021*sin(tick*7.54+p.z));
    vec3 lamp=vec3(4.68,1.78,.38)*warm*(.7785+.2375*n.y)/(1.+.75*(height-.63)*(height-.63));
    float gleam=gloss*pow(nh,25.);
    if (rock) {
        vec2 d=vec2(.0026,0.);
        vec3 l=normalize(vec3(texture(lightField,uv+d).b-texture(lightField,uv-d).b+.00004,
                             .062*(.69-height)+.013,
                             texture(lightField,uv+d.yx).b-texture(lightField,uv-d.yx).b));
        lamp*=.61+1.116*sat(dot(n,l));
        lamp+=vec3(2.42,1.73,.77)*warm*(.103+.659*gloss)*pow(sat(dot(n,normalize(l+eye))),15.+24.*gloss);
        fill+=gloss*(.041+.381*rim)*vec3(.064,.26,.416);
        gleam=(.043+.462*gloss)*pow(nh,13.+36.*gloss);
        if (k==4.) {
            vec4 field=texture(geology,rockP.xz/64.);
            ao*=mix(.359,1.,smoothstep(.016,.749,1.88*field.r))*(.448+.552*field.a);
        }
    }
    vec2 delta=at-player.xz;
    vec3 c=albedo*(fill+sky+lamp+vec3(.263,.205,.126)*exp(-.26*dot(delta,delta)))*(.127+.873*ao);
    c+=gleam*sh*sun*vec3(.47,.78,.98)+vec3(.07,.165,.233)*rim*(.17+.52*sun)*ao;
    if (wall) {
        float level=rockP.y+.18144;
        float facing=smoothstep(-.69,.44,dot(vTex,towardsEye));
        c*=mix(1.,.205+.798*facing,smoothstep(.054,.331,level))*(.686+.521*smoothstep(-.16,.612,p.y));
        c*=mix(texture(geology,rockP.xz/64.).a,1.,smoothstep(.05,.29,level));
        if (k==21.) c*=1.-smoothstep(.778,1.172,vColor.b);
    }
    if (k==4.) c=c*(1.-.942*shoe)+vec3(.026,.071,.084)*sun*sh*gloss*ao*(1.-shoe);
    if (k==12.) c=albedo*(.684*fill+.485*sky+.387*lamp+vec3(.55,.462,.39));
    if (k==24.) c*=.637;
    if (k==23.) c*=.87;
    if (k==44.||k==45.) c=vec3(4.5,1.72,.324)*(k==44.?.42:1.);
    if (k==47.) c+=vec3(.214,.358,.417);
    if (k==85.) c=vec3(.747,.398,.066)*(.851+.139*sin(2.12*tick));
    if (k==48.||k==77.||k==84.) {
        float band=pow(sat(.5+.5*dot(n,normalize(vec3(.54,.77,-.331)))),9.);
        c=albedo*(.281+.351*warm+band*1.92+.474*sun)+vec3(.89,.564,.188)*(.734*pow(nh,39.)+.231*rim);
        if (k==84.) c+=vec3(.241,.127,.013)*(.37+.892*band);
    }
    if (k==87.) c=albedo*(.346+1.382*sat(n.y+.17))+vec3(.99,.946,.782)*pow(nh,48.)+vec3(.017,.074,.03)*rim;
    if (k==46.||k==49.||k==25.||k==26.||k==43.||k==64.||k==81.||k==82.||k==127.) c+=.236*albedo;
    if (k>=51.&&k<=54.) c+=(k==51.||k==54.?.416:.238)*albedo;
    if (k>=40.&&k<=42.) c+=.167*albedo;
    if (k==25.||k==26.) c*=.832;
    if (k==41.) c*=.657;
    if(k>=71. && k<=73.) c=albedo*(vec3(.515,.559,.567)+.16*sat(dot(n,lightDir)))+.13*c;
    vec3 result=toPrint(c);
    if (engraved && (wall || k==24.)) result=gateway_rubbing(result,rockP);
    if (rock||k==46.) result=mix(result,abyss,smoothstep(60.5,63.5,p.z));
    if (k==21.) result=mix(result,vec3(.009,.02,.036),smoothstep(1.033,1.177,vColor.b));
    return result;
}

// Aerial perspective stays on the actual surface, before the lens pass.
vec3 ll_haze(vec3 p, float k, vec3 c) {
    if (lab_id==15) {
        float edge=max(abs(p.x-26.),abs(p.z-27.));
        return mix(c,vec3(.819,.684,.514),.756*smoothstep(20.,43.,edge));
    }
    return c;
}

// The baked contacts map supplies floor AO, cool openings, lamp light and edge fade.
// The stone, damp streaks and floor details themselves are painted offline.
#include "res://combat/places/cellblock.gdshaderinc"
vec3 ll_vault(vec3 p,vec3 n,float k,vec3 col,float ao,float gloss,float sh,float nh,float rim,vec4 field) {
    if (k==56.) return col;
    if (k==57.) return col*vec3(1.64,.93,.65)+vec3(.23,.025,.009)*(.78+.22*sin(tick*4.33+p.z*22.));
    if (k==12.) return vec3(.025,.028,.047)+.1*col;
    if (k==62.) {
        vec2 q=2.*vTex-1.;
        float d=length(q), wave=sin(22.*d+3.*atan(q.y,q.x+.00001)+3.*tick);
        vec3 jewel=texture(atlas1,vec2(.129,.629)+vTex*.117).rgb;
        return vec3(.021,.086,.314)+jewel*vec3(.114,.26,.68)
            +vec3(.04,.331,.58)*pow(.5+.5*wave,4.)*.65
            +vec3(.31,.61,.76)*exp(-5.*d*d)*(.413+.15*sin(tick*2.1)+scenePulse);
    }
    float ember=field.b*(1.+.065*sin(6.7*tick+.79*p.x));
    vec3 key=vec3(.34,.78,1.15)*field.g+vec3(1.39,.66,.22)*ember;
    vec3 light=mix(vec3(.148,.126,.133),vec3(.201,.253,.345),sat(.5+.5*n.y))
        +key*(.312+sh*(.147+.853*sat(dot(n,lightDir)))*1.68);
    vec3 lamp=player-p;
    float range2=dot(lamp.xz,lamp.xz);
    if (battleVault) {
        light+=vec3(.28,.39,.53)+vec3(.48,.27,.13)*1.7*exp(-.026*range2)*(.32+.68*sat(dot(n,normalize(lamp+vec3(0.,1.4,0.)))));
        ao=max(.39,ao);
    } else
    light+=vec3(.48,.27,.13)*exp(-.169*range2)*(.32+.68*sat(dot(n,normalize(lamp+vec3(0.,1.4,0.)))));
    if(k>=21. && k<=23.) light+=key*(.125+.263*sat(dot(n,vec3(-.56,.37,.73))));
    if(k==33. || k==34.) light+=vec3(.198,.462,.687);
    if(k>=38. && k<=44.) light+=vec3(.456,.239,.119);
    if(k>=50. && k<=55.) light+=key*vec3(.61,.47,.398);
    if(k==60.) light+=vec3(.724,.621,.421);
    if(k==61. || k==64.) light+=vec3(.659,.641,.679);
    float spec=pow(nh,21.+43.*gloss);
    vec3 lit=(toLight(col)*light+gloss*(.641*spec*sh+.048*rim)*key)*ao;
    if(k==34.) lit+=vec3(.098,.263,.331)*(.413+.261*rim);
    if(k==40. || k==44.) lit+=vec3(.329,.219,.081)*(.062+spec+.341*rim);
    if(k==61.) lit+=vec3(.061,.12,.22)*scenePulse;
    if (battleCellblock) lit=battle_lamps(p,lit,k==4.);
    if(k==4.) {
        float feet=max(ll_sole(p.xz,sole0,sole1),ll_sole(p.xz,sole2,sole3));
        vec2 actor=p.xz-actorSole.xy;
        lit*=(.19+.81*field.r)*(1.-.46*exp(-range2*4.7))*(1.-.908*feet)
            *(1.-actorSole.z*.79*exp(-dot(actor,actor)*6.64));
        if (battleVault) return toPrint(lit)*mix(.76,1.,smoothstep(.034,.78,field.a));
        return toPrint(lit)*mix(.24,1.,smoothstep(.034,.78,field.a));
    }
    return toPrint(lit);
}

vec3 lab_light(vec3 p, vec3 n, float k, vec3 col, float rough, float bump, float ao, vec4 field) {
    if (!lab_lite || lab_id==15) {
        vec3 dx=dFdx(vP), dy=-dFdy(vP), tangent=cross(dy,n), bitangent=cross(n,dx);
        float det=dot(dx,tangent);
        vec3 slope=(tangent*dFdx(bump)-bitangent*dFdy(bump))*sign(det)/max(abs(det),.00001);
        float limit=lab_id==15?.23:.19;
        if (painted_style||bump>0.||(lab_id==15&&rough>0.))
            n=normalize(n-clamp(slope,vec3(-limit),vec3(limit)));
    }
    vec3 eye=normalize(cameraPosition-p);
    float nl=dot(n,lightDir), nv=sat(dot(n,eye)), nh=sat(dot(n,normalize(eye+lightDir)));
    float hemi=sat(.5+.5*n.y), sh=ll_shadow(p,n);
    float rim=(1.-nv)*(1.-nv)*(1.-nv), fres=rim*(1.-nv);
    vec3 base=toLight(col);
    vec3 fill=mix(morningbounce,morningsky,hemi);
    if (mode==1) return lab_id==46?.5+.5*n:.52+.47*n;
    if(lab_id==5) {
        if(mode==2) return vec3(.128+.857*sh);
        return ll_vault(p,n,k,col,ao,1.-rough,sh,nh,rim,field);
    }
    if(lab_id==4) {
        float vis=valley>.5?1.-field.a:.28+.72*field.r;
        vis=mix(vis,1.,smoothstep(.03,1.42,p.y));
        float light=sh*(k>=46.?.67:(.104+.896*sat(nl)));
        vec3 sun=morningkey;
        if(valley<.5) {
            fill=mix(vec3(.163,.218,.284),vec3(.313,.422,.577),hemi);
            sun=mix(vec3(1.264,2.609,3.176),vec3(4.246,2.979,1.429),smoothstep(35.,44.,p.x)+.58*smoothstep(35.,43.,p.z));
            light*=.044+1.497*texture(contacts,(p.xz-lightDir.xz*p.y/lightDir.y)/64.).g;
        }
        vec3 lit=base*(fill+sun*light*(k==5.?.674:1.))*mix(.139,1.,sat(vis*ao));
        if(k==1. || k==5.) {
            vec2 d=p.xz-player.xz;
            float feet=max(ll_sole(p.xz,sole0,sole1),ll_sole(p.xz,sole2,sole3));
            lit*=(1.-.89*feet)*(1.-.398*exp(-4.82*dot(d,d)));
        }
        if(k==4.) lit+=base*vec3(.242,.611,.732)+vec3(.048,.111,.131)+.359*pow(nh,24.);
        if(k==12. || k==31.) lit=base*(.59+.46*fill+.33*sun*light);
        if(k>=46.) lit+=base*vec3(.32,.33,.144);
        vec3 tone=toPrint(lit);
        if(k==6.) tone=mix(tone,vec3(.583,.702,.851),.719*smoothstep(3.,16.,p.y));
        if(k==1.) tone=mix(vec3(.014,.019,.029),tone,smoothstep(.001,.451,field.r));
        if(valley<.5 && k!=12.) tone=mix(tone,vec3(.012,.016,.023),smoothstep(1.,6.,max(p.x-47.,p.z-45.))*smoothstep(3.,9.,length(p.xz-player.xz)));
        return tone;
    }
    float oc=field.r;
    vec2 foot=p.xz-player.xz;
    float near2=dot(foot,foot), shoe=0.;
    // Restrict capsule work to the footprint. The floor mask matters only
    // here, so distant fragments do not pay for the list of ground types.
    if (near2<2.6 && (lab_id==15 || p.y<player.y+.25)) {
        bool ground=painted_style || k==4.||k==3.||k==6.||k==19.||k==52.||k==32.||k==30.||k==25.||k==96.||k==117.||k==122.||k==120.;
        if (lab_id==15) ground=k==7.||k==16.||k==15.;
        if (ground) {
            shoe=max(ll_sole(p.xz,sole0,sole1),ll_sole(p.xz,sole2,sole3));
            oc*=1.-(painted_style?.43:.39)*exp(-near2*5.);
        }
    }
    if (lab_id==14) {
        oc=mix(oc,1.,smoothstep(.07,1.52,p.y));
        return gateway_light(p,k,col,fill,sh,nl,nh,ao*oc,shoe);
    }
    if (lab_id==46) {
        vec3 result=ll_cave(p,n,k,base,1.-rough,ao*(k==4.?oc:1.),shoe,eye,sh,fill,nh,rim);
        return mode==2?vec3(.128+.857*sh):result;
    }
    if (lab_id==15) {
        vec2 plane=abs(n.y)>.698?p.xz:vec2(abs(n.x)>.7?p.z:p.x,-p.y);
        oc=mix(oc,1.,smoothstep(.08,1.36,p.y));
        if (k==7.||k==16.||k==15.) {
            vec2 d=max(abs(p.xz-vec2(19.-shift,21.))-.4,vec2(0.));
            oc*=1.-.81*exp(-18.*dot(d,d));
        }
        float visibility=mix(.124,1.,sat(ao*oc));
        fill*=.756+.33*texture(grain,plane*.047).r;
        float energy=sh*(k==10.?.638:.087+.913*sat(nl))*(k==16.?.673:1.);
        vec3 c=base*(fill+energy*morningkey)*visibility;
        if (k==8.||k==11.) c+=(k==8.?.74:.318)*(vec3(.069,.044,.022)+vec3(.38,.256,.138)*pow(nh,23.)*sh);
        if (k==15.) c=base*vec3(1.246,.97,.773)*(.024+1.64*smoothstep(-.719,.028,p.y));
        if (k==10.) c+=.081*base;
        if (k==12.) c=base*(.519+.658*fill+.633*sh*morningkey);
        if ((k==7.||k==16.)&&driftEnabled>.5) {
            vec2 uv=vec2(p.x+p.z*.26,p.z-p.x*.26);
            float wind=texture(grain,uv*vec2(.011,.122)-vec2(tick*.018,0.)).r;
            float dust=texture(grain,uv*vec2(.012,.379)-vec2(tick*.026,0.)).a;
            c=mix(c,vec3(.901,.562,.297),smoothstep(.694,.925,wind*.728+.281*dust)*(k==7.?.091:.191)*sh);
        }
        return mode==2?vec3(.075+.925*energy):ll_haze(p,k,toPrint(c*(1.-.895*shoe)));
    }
    // Profiles 4, 5, 14, 15 and 46 return above. Keep the fallback usable
    // during material preview before a profile has been assigned.
    return toPrint(base*(fill+morningkey*sh*sat(nl))*(.11+.89*sat(ao*oc)));
}
#endif
