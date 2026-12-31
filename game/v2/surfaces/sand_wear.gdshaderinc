// Shared by the two desert ruins. The material table still controls the
// strength of relief. h is the unscaled height used by the lighting pass.
vec3 sand_surface(int family, int id, vec3 p, vec3 n, vec2 plane, float contact, out float h) {
    vec2 xy=p.xz;
    vec2 mot=texture(grain,plane*.047).ra;
    h=-1.;
    if (family==MAT_COLUMN) {
        vec3 wood=paint(7.,(abs(n.y)>.7?xy:vec2(p.x+p.z,p.y))*vec2(.342,.886));
        return id==13?mix(vec3(.572,.097,.058),wood,.26):wood*vec3(.908,.781,.66);
    }
    if (family==MAT_BRICK) {
        vec2 a=vec2(abs(n.x)>.71?p.z:p.x,-p.y);
        vec3 brick=paint(0.,a*vec2(.206,.293)+.057*(mot-.5));
        vec3 lime=paint(1.,plane*vec2(.183,.273)+.092*mot);
        float fadeBrick=smoothstep(.31,.709,mot.x*.69+.419*mot.y+.079*sin(p.x*1.4+p.z*.81));
        vec3 wall=id==1?mix(brick,lime,.27+.659*fadeBrick):mix(paint(6.,plane*.361),brick,.666+.117*mot.y);
        wall*=vec3(.832,.893,1.012)*(.863+.263*mot.x);
        wall=mix(wall,vec3(.42,.311,.231),.311*(1.-smoothstep(.4,1.411,p.y)));
        float crack=smoothstep(.113,.358,paint(14.,a*.192+.327*mot.x).r)*smoothstep(.218,.61,mot.y);
        wall*=1.-.499*crack;
        // Windward stone stays exposed. A broken tide mark climbs the leeside.
        float lee=sat(.52+.46*dot(n.xz,vec2(.968,.252)));
        float rise=.042+(.13+.205*lee)*mot.y+.074*(lime.r-.52);
        float dust=1.-smoothstep(rise-.068,rise+.094,p.y);
        h=value(wall)-.26*crack+.14*dust;
        return mix(wall,vec3(.716,.493,.286)*(.8+.37*mot.x),.71*dust);
    }

    // Project onto the same wind direction as the moving dust in lab_light.
    // An elongated noise field breaks the crests into short, uneven ribbons.
    vec2 wind=vec2(xy.x+.26*xy.y,xy.y-.26*xy.x);
    vec4 streak=texture(grain,wind*vec2(.021,.135)+.036*mot).rgba;
    float phase=wind.y*13.4+3.78*streak.r+5.6*mot.x;
    float ripple=sin(phase)*(1.-smoothstep(.65,2.5,fwidth(phase)));
    float grit=streak.g-.5;
    if (family==MAT_COURT) {
        vec2 tileUV=xy*.113+.002*mot;
        vec3 tile=paint(2.,tileUV);
        vec3 sand=paint(3.,xy*.143+.217*mot);
        float margin=min(min(p.x-14.52,36.49-p.x),min(p.z-12.5,41.51-p.z));
        // Follow the eight horizontal joints of the actual atlas cell,
        // including its gutter and mirrored repeats. The staggered end joints
        // and chips are dark in the painting, so they trap fine sand as well.
        float course=8.*(.006+.988*mirrorUV(tileUV).y);
        float depositLine=abs(fract(course+.038*(streak.r-.5))-.5);
        float joint=(1.-smoothstep(.009,.061+.058*mot.x,depositLine))
            *smoothstep(.275,.628,.56*streak.a+.44*mot.y);
        float pits=1.-smoothstep(.286,.454,value(tile));
        float seam=max(joint,pits);
        float bank=max(1.-smoothstep(.12,1.63,margin),sat(1.92*(1.-contact)));
        float trail=.41*mot.x+.27*mot.y+.32*streak.r;
        float deposit=trail+.303*bank+.151*(streak.a-.5)+.073*grit;
        float bed=smoothstep(.524,.735,deposit);
        float caught=seam*smoothstep(.362,.672,deposit);
        float cover=sat(.91*bed+(.73-.50*bed)*caught);
        float ridge=ripple*(.24+.76*bed)+.39*(streak.b-.54);
        vec3 gritColor=sand*vec3(.852,.897,1.048)*(.962+.089*streak.r+.09*ridge+.132*grit);
        vec3 stone=tile*vec3(.867,.875,.962)*(.816+.31*mot.y);
        // A tapering lip on the deep deposits. Keep the darker joint below
        // thin dust and let the relief pass pick up the soft windward slope.
        h=mix(value(tile)-.084*seam,.524+.19*bed+.079*ridge+.058*grit,cover);
        return mix(stone,gritColor,cover);
    }

    vec2 w=xy+.698*mot+.734*texture(grain,xy*.014).ra;
    float amount=smoothstep(.123,.785,texture(contacts,w/64.).g+.489*(mot.y-.5)+.311*(mot.x-.489));
    amount*=1.-smoothstep(.0,6.,length(xy-clamp(xy,0.,63.)));
    vec3 dune=mix(paint(3.,w*.069+.099*mot),paint(1.,w*.178)*vec3(1.046,.967,.814),.411+.174*mot.x);
    float exposed=(1.-amount)*smoothstep(.29,.69,streak.r);
    float crest=exposed*(ripple+.76*(streak.a-.5));
    h=value(dune)+.089*crest+.037*grit;
    dune*=.917+.069*crest+.063*grit;
    return mix(dune,paint(4.,w*.18)*vec3(.941,1.074,1.027),amount*.91)*(.78+.271*mot.x+.161*mot.y);
}
