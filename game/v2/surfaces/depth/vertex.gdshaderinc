// CUSTOM1 = material, flexibility, occlusion. CUSTOM2 stores a local offset on cards.
// lab_lite is declared by the entry shader so every pass uses the same wind.
uniform int lab_id;
// A full-height picture sheet can coexist with the older padded layout.
uniform float river_board=0.;
uniform int petal_count = 0;
uniform float tick;
uniform float breeze;
#include "res://combat/places/surface.gdshaderinc"
uniform float camNear;
uniform float camFar;
uniform vec3 lightDir;
#ifndef LAB_SUN
uniform mat4 viewMatrixU;
uniform vec3 player;
uniform vec3 centre;
uniform float span;
uniform float pitch;
uniform vec2 towardsEye;
uniform bool cutaway;
uniform sampler2D fade : filter_linear, repeat_disable;
#ifndef LAB_COLOR
uniform sampler2D lightField : filter_linear, repeat_disable;
#endif
#endif

varying vec3 vP;
varying vec3 vInfo;
varying vec3 vColor;
varying vec2 vTex;
varying float _pz;
#ifndef LAB_DEPTH
varying vec3 vN;
varying vec3 rockP;
#endif

bool lab_garden() {
    return petal_count > 0 || lab_id == 36 || lab_id == 58 || lab_id == 1070;
}

bool lab_shrub(int kind) {
    if (petal_count > 0) return kind>=130 && kind<130+petal_count;
    return lab_garden() && kind >= 130 && kind < (lab_id == 36 ? 200 : 140);
}

#ifndef LAB_SUN
// A cave wall stores its plan-view normal in UV, and the pivot in the color channel.
// Sample the room mask behind it to distinguish ledges from internal partitions.
float lab_lower_wall(vec2 pivot, vec2 wall, float y) {
    float facing = dot(towardsEye, wall);
    float room = 0.0;
    for (int i = 0; i < 5; i++) {
        float d = 0.91 + 0.72 * float(i);
        float opening = textureLod(lightField, (pivot - d*towardsEye)/64.0, 0.0).a;
        room = max(room, opening * (1.0 - smoothstep(0.24, 2.58, pitch*d)));
    }
    vec2 rel = pivot - centre.xz;
    float gap = abs(dot(rel, vec2(towardsEye.y, -towardsEye.x)));
    float side = dot(rel, towardsEye);
    float back = (1.0 - smoothstep(6.9, 14.0, span)) * (1.0 - smoothstep(-0.45, 0.1, side));
    float keep = smoothstep(-0.48, 0.375, facing) * (1.0 - 0.894*room*(1.0 - back));
    keep = mix(keep, 1.0, back*smoothstep(-0.03, 0.52, facing));
    float close = smoothstep(-0.15, 0.5, side) * (1.0 - smoothstep(0.75, 2.58, gap));
    close *= (1.0 - smoothstep(7.0, 15.0, span));
    keep *= 1.0 - close * (1.0 - min(smoothstep(0.59, 1.83, gap), smoothstep(-0.12, 0.27, facing)));
    float height = max(0.0, y + 0.18144);
    float foot = min(0.24, height);
    return y - (1.0 - keep) * (0.939*(height - foot) + 0.115*foot);
}
#endif

#include "res://v2/gateways/hinges.gdshaderinc"

// Use a coherent gust over the whole canopy. The second wave only moves weighted tips.
vec3 lab_wind(vec3 p, vec2 uv, float weight, int kind) {
    if (lab_id == 5 || lab_id == 14) return p;
    // Rigid fragments of the architecture dominate large meshes.
    if (weight == 0.0 && kind!=42 && kind!=45 && kind!=59 && kind!=66 && kind!=226 && kind!=129) return p;
    float flex = weight*breeze;
    if (lab_id == 15) {
        if (kind == 10) {
            float t = dot(p.xz, vec2(0.581, 0.258)) - 2.01*tick;
            p.xz += flex*vec2(1.0 + sin(t), 0.337*cos(1.672*t + p.y));
        }
        return p;
    }
    if (lab_id == 46) {
        if (flex > 0.0) p.xz += vec2(0.72, 0.55)*flex*sin(tick*1.3 + p.x + 0.58*p.z);
        if (kind == 45) p.x += 0.021*sin(tick*6.42 + 0.76*p.z + p.x)*smoothstep(0.32, 0.62, p.y);
        return p;
    }
    if (lab_id == 58 && (kind == 129 || kind == 196 || kind == 199)) {
        if (kind == 129 || (kind == 196 && uv.x >= 1.0)) flex *= smoothstep(0.0, 0.095, uv.y);
        float t = 1.712*tick - 2.707*uv.x + dot(p.xz, vec2(0.269, 0.473));
        p.xz += vec2(0.594, 0.803)*flex*(0.22*sin(t) + 0.043*sin(2.663*t + 0.731*p.y));
        p.y += 0.037*flex*sin(t*1.372);
        return p;
    }
    if (flex > 0.0 && (!lab_garden() || kind < 130 || lab_shrub(kind))) {
        float wave = dot(p.xz, vec2(0.78, 0.37)) - 1.59*tick;
        vec2 push = vec2(sin(wave), 0.44*cos(wave*1.34));
        if (!lab_lite) {
            push += vec2(0.49, 0.31)*sin(vec2(1.9*p.y + p.z, 3.0*p.x) - tick*vec2(2.7, 1.26));
            p.y += flex*0.18*sin(dot(p.xz,vec2(4.2, 2.0)) - tick*2.6);
        }
        p.xz += push*flex*(0.56 + 0.27*sin(wave*0.38 + tick*0.23));
    }
    if (lab_id == 70) return p;
    if (kind == 42) {
        p.xy += 0.019*smoothstep(1.54, 1.865, p.y)*sin(vec2(6.7, 5.2)*tick + vec2(p.z+0.9*p.x,p.x));
    } else if (kind == 59) {
        float flap = sin(1.92*tick + 0.89*p.x + 0.39*p.z - 4.0*uv.y);
        p.xz += vec2(0.033,0.035)*flap*sin(uv.y*PI)*sin(uv.x*PI);
    } else if (battleSummit && kind == 66) {
        // Both summit meshes remap all 1,728 vertices of the original
        // material 102 to 66. Retain its banner phase in the direct battle.
        float flap=uv.x*uv.x*breeze;
        p.z+=flap*.187*sin(3.661*tick+.54*p.x-6.1*uv.x+uv.y);
        p.y+=flap*.074*cos(3.2*tick+.389*p.x-5.9*uv.x);
    } else if (kind == 66 || kind == 226) {
        float t = kind == 66 ? 2.42*tick + 0.48*p.x + 0.23*p.z - 6.25*uv.x :
                              -2.67*tick + 0.51*p.x + 0.39*p.z + 7.3*uv.x;
        float w = breeze*uv.x*(kind == 66 ? uv.x : 1.0);
        p.y += w*(0.12*sin(t) + 0.04*sin(1.7*t));
        p.xz += vec2(0.078,0.07)*w*cos(t);
    } else if (lab_id == 1070 && kind == 129) {
        float t = 0.63*p.x + 0.41*p.z - 1.83*tick + 5.26*uv.y;
        float w = breeze*uv.y*uv.y*(0.17 + 0.83*smoothstep(0.74,1.0,uv.y));
        p.xz += w*vec2(0.076,0.083)*sin(t + 0.84*uv.x);
        p.y += w*0.032*cos(t + 1.86*uv.x);
    }
    return p;
}

void vertex() {
#ifndef LAB_SUN
    // When the reveal blend is zero there is no visible patch. Reject
    // the whole draw before computing wind, billboards or cave pivots.
    if (cutaway && textureLod(fade, vec2(0.5), 0.0).r == 0.0) {
        POSITION = vec4(2.0,2.0,2.0,1.0);
    } else {
#endif
    int kind = int(floor(CUSTOM1.x + 0.5));
    vec3 rest = (MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
    vec3 p = lab_wind(rest, UV, CUSTOM1.y, kind);
    vec3 axis = CUSTOM2.xyz;
    if (lab_id==14) gateway_move(p,axis,kind,CUSTOM0.xyz,CUSTOM1.y);
    // The wing axis, phase seed and offset remain part of the mesh. Use
    // one transform for the primary, shadow, reveal and reflection views.
    if (lab_id==44 && (kind==151 || kind==152)) {
        float seed=CUSTOM1.z*13.157;
        float t=tick*(.71+.27*sin(seed*2.13))+seed;
        float visit=smoothstep(-.76,.13,sin(t*.784));
        vec2 arc=vec2(cos(t)+.314*sin(2.17*t+seed),.773*sin(t*1.194)+.218*cos(t*2.51));
        vec2 dir=normalize(vec2(-sin(t)+.681*cos(2.17*t+seed),.924*cos(t*1.194)-.547*sin(t*2.51))+.018);
        vec2 right=vec2(-dir.y,dir.x);
        float beat=tick*(27.41+5.14*cos(seed))+.74*sin(1.72*t)+seed;
        float flap=mix(.29+.19*sin(beat*.31),.545+.732*sin(beat),visit)*axis.z+.15*cos(t*1.62)*visit;
        p.xz+=arc*(.611+.19*cos(seed))+dir*axis.y+right*(axis.x*cos(flap));
        p.y=mix(.313+.037*sin(seed),p.y+.166*sin(t*2.15)+.073*cos(t*4.7),visit)+axis.x*sin(flap);
        axis=vec3(-right.x*sin(flap),cos(flap),-right.y*sin(flap));
    }
    if (river_board==63. && kind==202) {
#ifdef LAB_SUN
        vec2 face=normalize(lightDir.xz);
        float sy=1.;
#else
        vec2 face=normalize(towardsEye);
        float sy=min(1.34,sqrt(1.+pitch*pitch));
#endif
        p.xz+=axis.x*vec2(face.y,-face.x);
        p.y+=axis.y*sy;
        axis=normalize(vec3(face.x,.31,face.y));
    }
    bool upright = petal_count==0 && lab_garden() && kind == 31;
    bool crown = (lab_garden() || lab_id == 31 || lab_id == 52) &&
                 kind >= 87 && kind <= (lab_garden() ? 89 : 88);
    if (lab_id==4 && (kind==88 || kind==89)) crown=true;
    if (upright || crown || lab_shrub(kind)) {
#ifdef LAB_SUN
        vec3 look = lightDir;
#else
        vec3 look = vec3(towardsEye.x, pitch, towardsEye.y);
#endif
        if (upright) look.y = 0.0;
        look = normalize(look);
        vec3 right = normalize(vec3(look.z, 0.0, -look.x));
        vec3 offset = mat3(right, cross(look, right), look)*axis;
        p += offset;
#ifndef LAB_DEPTH
        if (upright) axis = look + vec3(0.0, 0.27, 0.0);
        else if (crown) axis = offset * (0.72/max(length(offset),0.0001)) + vec3(0.0,0.733,0.0) + 0.12*look;
        else axis = offset*0.671 + vec3(0.0,0.65,0.14) + look*0.186;
#endif
    }
#ifndef LAB_SUN
    // The older stone vaults carry a wall normal in UV, not a room mask.
    if (lab_id == 5 && ((kind >= 21 && kind <= 23) || kind == 49)) {
        vec2 inward = kind == 49 ? normalize(mat3(MODEL_MATRIX)*axis).xz : UV;
        float cut = smoothstep(-.22,.751,-dot(towardsEye,inward));
        float height = mix(.35,.19,smoothstep(15.,51.,span)) + .115*smoothstep(.8,2.,pitch);
        p.y = mix(p.y,(p.y+.18144)*height-.18144,cut);
    }
    if (lab_id == 46 && ((kind >= 21 && kind <= 23) || kind == 49)) {
        p.y = lab_lower_wall(kind == 49 ? p.xz : CUSTOM0.xy, UV, p.y);
    }
#endif
#ifndef LAB_DEPTH
    vN = normalize(mat3(MODEL_MATRIX)*axis);
    rockP = rest;
#endif
    vColor = CUSTOM0.xyz;
    vInfo = CUSTOM1.xyz;
    vTex = UV;
    if (battleView) p=battle_position(p,UV,CUSTOM1.xy);
    vP = p;
    vec4 eye = VIEW_MATRIX*vec4(p, 1.0);
    _pz = -eye.z;
    POSITION = PROJECTION_MATRIX*eye;
#ifndef LAB_SUN
    }
#endif
}
