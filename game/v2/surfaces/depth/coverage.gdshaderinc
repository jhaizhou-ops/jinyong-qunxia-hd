#ifndef LAB_SUN
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
#endif
// One footprint for the color pass and both depth passes. The output card stores
// the sampled, tinted pigment for color. Ordinary opaque surfaces leave it empty.
uniform vec2 harvest;
uniform sampler2D atlas0 : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D atlas1 : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D atlas2 : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D meadowMap : filter_linear_mipmap_anisotropic, repeat_disable;
#ifndef LAB_COLOR
uniform sampler2D inlay : filter_linear_mipmap_anisotropic, repeat_disable;
#endif
#ifndef LAB_COLOR
uniform sampler2D fern : filter_linear_mipmap_anisotropic, repeat_disable;
#endif
#ifndef LAB_COLOR
uniform sampler2D details : filter_linear_mipmap_anisotropic, repeat_disable;
#endif
uniform sampler2D bandsPaint : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D slatePaint : filter_linear_mipmap_anisotropic, repeat_disable;
#ifndef LAB_DEPTH
uniform mat3 foliageRamp;
#endif
#ifndef LAB_SUN
uniform sampler2D iconPaint : filter_linear_mipmap_anisotropic, repeat_disable;
uniform bool reflectPass;
// x is the physical cutoff in world units; y optionally rejects riverbed 4.
// The mirror camera itself continues to use view.water.line.
uniform vec2 reflection_clip=vec2(-100.,0.);
uniform float waterLevel;
uniform vec4 section = vec4(100.0,100.0,-100.0,-100.0);
uniform int npcN;
uniform vec4 npcQ[8];
uniform vec4 npcS[8];

bool lab_npc_occluder(vec2 pixel) {
    vec3 eye = normalize(vec3(viewMatrixU[0].z,viewMatrixU[1].z,viewMatrixU[2].z));
    vec3 right = normalize(vec3(-eye.z,0.0,eye.x));
    vec3 up = cross(right,eye);
    float noise = fract(52.9829189*fract(dot(pixel,vec2(0.06711056,0.00583715))));
    if (noise < 0.3) return false;
    for (int i = 0; i < 8; i++) {
        if (i >= npcN) break;
        vec4 bounds = npcQ[i];
        vec3 d = vP - bounds.xyz - vec3(0.0,0.5*bounds.w,0.0);
        float z = dot(d, eye);
        if (z <= 0.15 || npcS[i].x <= 0.0) continue;
        vec2 radii = vec2(max(0.001,0.8*npcS[i].y),0.575*bounds.w*up.y+0.2);
        vec2 q = vec2(dot(d,right),dot(d,up))/radii;
        float strength = npcS[i].x*smoothstep(0.15,0.6,z)*(1.0 - smoothstep(0.5,1.0,length(q)));
        if (noise >= 1.0 - 0.7*strength) return true;
    }
    return false;
}

bool lab_in_view(int kind, vec2 pixel) {
    if (cutaway && vP.y > player.y + (lab_id == 46 ? 0.038 : 0.032) &&
        dot(vP.xz-player.xz,towardsEye) > (lab_id == 46 ? -0.02 : -0.003)) return false;
    if (reflectPass) {
        float line = lab_id == 1070 ? waterLevel - 0.002 : (lab_id == 52 ? -0.887 : -0.43144);
        if (reflection_clip.x>-99.) line=reflection_clip.x;
        if (vP.y<line || (kind==4 && reflection_clip.y>.5)) return false;
    }
    if (lab_id == 58 && section.x < 90.0 && kind != 122) {
        bool trim = kind == 68 || kind == 11 || kind >= 220 || kind == 118 || kind == 44;
        float lip = trim && vP.y > 2.56 ? 0.561 : 0.0;
        bool outside = vP.x > section.x-lip || vP.z > section.y-lip || vP.x < section.z || vP.z < section.w+lip;
        if ((outside && vP.y > 0.004 && kind != 31) || (vP.z < section.w && vP.y > 0.006) ||
            (section.w > 47.0 && vP.z < 47.81 && vP.y > -0.02)) return false;
    }
    if (lab_id == 46 && ((kind >= 22 && kind <= 24) || kind == 46)) {
        if (texture(lightField,vP.xz/64.0).a < 0.241) return false;
    }
    if (npcN > 0 && ((kind >= 46 && kind <= 48) || (kind >= 87 && kind <= 91))) {
        if (lab_npc_occluder(pixel)) return false;
    }
    return true;
}
#endif

float lab_peak(vec3 rgb) { return max(max(rgb.r,rgb.g),rgb.b); }
float lab_ink(vec3 rgb) { return dot(rgb,vec3(0.28,0.59,0.13)); }

vec4 lab_board(vec2 uv) {
    float h = lab_id == 1070 ? 0.8 : ((lab_id == 31 || lab_id == 58) ? 8.0/9.0 : 1.0);
    return texture(meadowMap,uv*vec2(1.0,river_board>0.?1.:h));
}

vec2 lab_tile(int slot, float pad) {
    vec2 origin = vec2(float(slot%4), float(slot/4));
    return 0.25*(origin + pad + (1.0 - 2.0*pad)*clamp(vTex,0.0,1.0));
}

// The same silhouette, window and cutoff are used in colour, depth and sunlight.
uniform vec4 petal_uv[32];
uniform int flower_replacement = -1;
uniform vec4 flower_window;

vec3 lab_petals(int kind) {
    if (petal_count>0) {
        vec2 st=clamp(vTex,0.,1.);
        if (kind==flower_replacement) return texture(slatePaint,flower_window.xy+flower_window.zw*st).rgb;
        vec4 box=petal_uv[clamp(kind-130,0,31)];
        return texture(inlay,box.xy+box.zw*(.004+.992*st)).rgb;
    }
    if (lab_id == 58 && (kind == 135 || kind == 136)) {
        vec2 start = kind == 135 ? vec2(1284.0,1540.0) : vec2(1284.0,260.0);
        return lab_board((start + vTex*(kind == 135 ? 504.0 : 746.0))/2048.0).rgb;
    }
    if (kind >= 138) {
        vec2 index = vec2(float((kind-138)%2),float((kind-138)/2));
        return texture(inlay,0.75 + (index + 0.012 + 0.976*vTex)*0.125).rgb;
    }
    return texture(inlay,lab_tile(kind-130,0.006)).rgb;
}

vec3 lab_crown(int kind) {
    if (lab_id==44 && kind==88) return texture(inlay,lab_tile(4,.009)).rgb;
    if (lab_id == 58) {
        if (kind == 88) return texture(inlay,lab_tile(4,0.006)).rgb;
        vec2 corner = vec2(kind == 89 ? 5.0 : 1285.0,1541.0);
        return lab_board((corner + vTex*502.0)/2048.0).rgb;
    }
    if (kind == 88) return texture(atlas0,0.008 + 0.484*clamp(vTex,0.0,1.0)).rgb;
    return texture(atlas1,lab_tile(kind == 89 ? 3 : 4,0.006)).rgb;
}

vec4 lab_cast_sample(vec2 uv) {
    ivec2 size = textureSize(meadowMap,0);
    return texelFetch(meadowMap,clamp(ivec2(uv*vec2(size)),ivec2(0),size-ivec2(1)),0);
}

bool lab_visible(vec2 pixel, vec2 viewport, bool front, out vec4 card) {
    card = vec4(0.0);
    if (battleView && battle_occluded(vP,vInfo.x)) return false;
    int k = int(floor(vInfo.x + 0.5));
#ifndef LAB_SUN
    if (lab_id==14 && k==42 && torch==0.) return false;
    if (!lab_in_view(k,vec2(pixel.x,viewport.y-pixel.y))) return false;
#endif
    vec3 c;
#ifndef LAB_OPEN_AIR
    if (lab_id==4) {
        if (k==31) {
            vec4 actor=texture(atlas1,lab_tile(15,.005));
            if(actor.a<.48) return false;
            c=actor.rgb;
        } else if(k==90 || k==91) {
            // Only the local fruit windows differ on the two baked rows.
            float row=step(.25,vTex.y);
            float picked=step(.5,k==90?harvest.x:harvest.y);
            vec2 uv=vec2(.005+.99*vTex.x,.25*(row+.021+.958*(vTex.y*4.-row)));
            c=texture(atlas1,vec2(.5,.5+.125*picked)+.25*uv).rgb;
            if(max(c.r,c.g)<.085) return false;
            c*=vColor;
        } else if(k>=46 && k<=89) {
            int slot=(k==89 || k==46)?11:(k==88?12:(k==47?13:14));
            c=texture(atlas1,lab_tile(slot,.005)).rgb;
            if(max(c.r,c.g)<(slot==11?.097:.172)) return false;
            c*=vColor*(slot==11?1.179:1.045);
        } else return true;
    } else
#endif
    if(lab_id==44 && (k==151 || k==152)) {
        c=texture(inlay,lab_tile(k-139,.009)).rgb;
        if(lab_peak(c)<.071) return false;
    } else if(river_board==62. && k==193) {
        c=texture(meadowMap,(vec2(343.,3.)+674.*vTex)/2048.).rgb;
#ifdef LAB_SUN
        if(c.r<.072) return false;
#else
        if(lab_peak(c)<.072) return false;
#endif
    } else if(river_board>=62. && k==198) {
        c=texture(meadowMap,(vec2(795.,687.)+vec2(218.,326.)*vTex)/2048.).rgb;
#ifdef LAB_SUN
        if(c.g<.128) return false;
#else
        if(max(c.g,c.r)<.127) return false;
#endif
    } else if(river_board==63. && k==201) {
#ifdef LAB_SUN
        return false;
#else
        float thread=texture(meadowMap,(vec2(379.,1155.)+370.*vTex)/2048.).r;
        if(thread<.154) return false;
        c=vec3(.436,.446,.435)+thread*.48;
#endif
    } else if(river_board==63. && k==202) {
        c=texture(meadowMap,(vec2(1027.,3.)+424.*vTex)/2048.).rgb;
        if(c.r<.104) return false;
#ifndef LAB_OPEN_AIR
    } else if (lab_id == 5) {
        if (k==46 || k==47 || k==49) {
            c=texture(atlas1,lab_tile(k==46?4:(k==47?6:5),.007)).rgb;
            if (lab_peak(c)<.137) return false;
        } else if (k==61) {
            vec4 person=lab_cast_sample(vTex);
            if (person.a<.5) return false;
#ifndef LAB_SUN
            if (vColor.z<.5 && (distance(person,lab_cast_sample(vTex+vColor.xy))<.002 ||
                (person.b>1.5*person.r && person.b>1.35*person.g))) return false;
#endif
            c=person.rgb;
#ifndef LAB_SUN
        } else if (k==56) {
            float h=vTex.y, t=tick*2.17+vInfo.y, x=2.*vTex.x-1.;
            vec2 f=texture(grain,vec2(.185*x,.289*h-.46*t)+vInfo.y).rg;
            x+=h*(.338*sin(t*3.14-h*5.1)+1.2*(f.x-.5))+.134*sin(14.*h+t*6.);
            float width=max(.043,.064+.39*pow(max(0.,1.-h),1.6)+.127*sin(3.82*h));
            float heat=1.-abs(x)/width-.66*h*h+.76*(f.y-.5)+.064*sin(t*3.+x*13.);
            if (heat<.079+.75*smoothstep(.72,1.,h)) return false;
            c=mix(vec3(1.,.24,.031),vec3(1.,.96,.61),smoothstep(.071,.894,heat));
#endif
        } else return true;
    } else if (lab_id == 46) {
        if (k == 46) {
            c = texture(fern,vTex).rgb;
            if (max(c.r,c.g) < 0.158) return false;
            c *= vColor;
        } else if (k == 49) {
            c = texture(details,vec2(0.003,0.503) + vec2(0.994,0.494)*vColor.rg).rgb;
            if (max(c.r,c.g) < 0.175) return false;
            c *= vec3(0.784,0.946,0.667);
        } else return true;
    } else if (lab_id == 15) {
        if (k == 10) {
            c = texture(atlas1,lab_tile(5,0.009)).rgb;
            if (max(c.r,c.g) < 0.118) return false;
            c *= 1.386*vColor;
        } else if (k == 19) {
            if (length(vTex - 0.5) > 0.475) return false;
#ifndef LAB_DEPTH
            c = 0.932*texture(atlas1,lab_tile(13,0.009)).rgb;
#endif
        } else return true;
#endif
    } else if (k == 19 || (k == 27 && lab_id != 70)) {
        c = texture(atlas2,0.508 + 0.484*clamp(vTex,0.0,1.0)).rgb;
        if (c.b > 0.75*c.g || c.g < 0.19) return false;
#ifndef LAB_DEPTH
        if (k == 19) {
            float t = clamp(0.24 + 1.14*(lab_ink(vColor) - 0.19) + 0.58*(c.g-0.42),0.0,1.0);
            c = mix(mix(foliageRamp[0],foliageRamp[1],min(1.0,t*2.0)),foliageRamp[2],max(0.0,t*2.0-1.0));
        } else c = vColor*(0.46 + 1.12*c.g);
#endif
    } else if (lab_id == 70) {
        return true;
    } else if (k == 30 || k == 31) {
        vec2 uv = vTex;
        if (k == 30 && !front && uv.x > 0.5 && uv.x < 0.625 && uv.y < 0.5) uv.x = 1.125-uv.x;
        vec4 paint = lab_board(uv);
        if (paint.a < (k == 30 ? 0.41 : 0.45)) return false;
        c = paint.rgb;
        if (k == 31 && lab_id == 52 && uv.y > 0.704 && lab_peak(c) < 0.165) return false;
        if (k == 31 && lab_id == 31 && uv.x < 0.585 && uv.y > 0.703 && lab_ink(c) < 0.13) return false;
#ifndef LAB_DEPTH
        if (k == 30 && vN.y > 0.95 && vP.y > 0.015 && vP.y < 0.04) c *= vec3(0.73,0.79,0.84);
#endif
    } else if (lab_garden() && k >= 87 && k <= 89) {
        c = lab_crown(k);
        if (max(c.r,c.g) < (lab_id == 58 ? 0.129 : 0.168)) return false;
        c *= vColor*vec3(1.042,1.04,1.073);
    } else if ((k >= 46 && k <= 48) || k == 87 || k == 88) {
        int leaf = k >= 87 ? k - 41 : k;
        vec2 uv = lab_tile(leaf-43,0.006);
        if (lab_id == 58 && leaf == 47) c = texture(inlay,uv).rgb;
        else c = texture(atlas1,uv).rgb;
        float mask = lab_peak(c);
        if (mask < (leaf == 46 ? 0.101 : 0.183)) return false;
#ifndef LAB_DEPTH
        c *= 1.27 - 0.27*smoothstep(0.102,0.37,mask);
        float tone = lab_ink(c);
        c *= vColor;
        if (k == 47) c = lab_id == 31 ? mix(c,vec3(0.68,0.45,0.159)*tone,0.23) : mix(c,vec3(0.42,0.63,0.52)*tone,0.39);
        if (k == 48) c *= vec3(0.82,0.91,0.86);
        if (k == 88) c = lab_id == 31 ? mix(c,vColor*vec3(0.75,0.567,0.331)*tone,0.15) : mix(c,vColor*vec3(0.54,0.747,0.537)*tone,0.42);
        if (k >= 87) c *= vec3(0.913,0.927,0.966);
#endif
    } else if (k == 58) {
        c = lab_board((vec2(1283.0,1539.0) + 506.0*clamp(vTex,0.0,1.0))/2048.0).rgb;
        if (lab_peak(c) < 0.112) return false;
        c *= 0.91;
    } else if (k == 97 && lab_id != 31) {
        c = texture(atlas1,lab_tile(6,0.006)).rgb;
        if (lab_peak(c) < 0.123) return false;
        c *= lab_id == 52 ? vec3(1.08,1.04,1.12) : vColor;
    } else if (lab_shrub(k)) {
        c = lab_petals(k);
        float mask = lab_peak(c);
        if (mask < 0.097) return false;
#ifndef LAB_DEPTH
        c *= (1.24 - 0.24*smoothstep(0.096,0.399,mask))*vColor;
        c *= mix(vec3(0.936,0.97,0.882),vec3(1.055,1.02,1.06),smoothstep(0.0,0.85,1.0-vTex.y));
#endif
#ifndef LAB_SUN
    } else if ((lab_id == 36 || lab_id == 58) && k == 86) {
        c = texture(iconPaint,(vec2(1481.0,673.0) + vTex*vec2(566.0,862.0))/vec2(2048.0,1536.0)).rgb;
        if (lab_ink(c) < 0.083) return false;
#endif
    } else if (lab_id == 1070 && ((k >= 158 && k <= 161) || k == 174 || k == 180)) {
        vec2 uv = lab_tile((k-150)%16,0.008);
        if (k < 166) c = texture(bandsPaint,uv).rgb;
        else c = texture(slatePaint,uv).rgb;
        if (lab_peak(c) < 0.105) return false;
        c *= vColor;
    } else return true;
#ifndef LAB_DEPTH
    card = vec4(c,1.0);
#endif
    return true;
}
