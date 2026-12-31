// Stone floors use their existing atlas and a single shared noise field.
// The wash crosses tile boundaries. Mineral inclusions turn with each slab.
// Extend chips inward from the original joints, never across the painted trim.
vec3 slab_wear(vec3 p, int id, float oc, vec3 base, inout float rough) {
    vec2 q=p.xz;
    vec2 uv=id==3?q+vec2(.45,.26)*p.y:q;
    vec2 cell=floor(uv+.5);
    vec2 local=uv-cell;
    vec2 jitter=fract(mat2(vec2(.237,.723),vec2(.462,.892))*cell);
    vec2 blot=texture(grain,q*vec2(.034,.049)+vec2(.48,.19)).ra;
    vec4 rock=texture(grain,(local+.47)*vec2(.187,.266)+jitter+.064*blot);
    float broad=.62*blot.x+.38*blot.y;
    float broken=.60*rock.r+.40*rock.a;
    float pores=rock.g-.5;
    float nearWall=1.-smoothstep(.48,.97,oc);
    float edge=max(abs(local.x),abs(local.y));
    float lip=smoothstep(.31,.5,edge+.10*(broken-.5));
    float pits=smoothstep(.638,.874,rock.b+.105*lip);
    float damp=smoothstep(.469,.738,.825*broad+.175*broken+.165*nearWall+.023*lip);
    float chalk=smoothstep(.54,.78,.66*rock.a+.34*blot.y+.145*pores);
    float traffic=smoothstep(.29,.70,blot.x-.09*nearWall)*(1.-lip);
    // A fractured pale edge and the dark rim behind it. Fade sub-pixel
    // deposits at long range, retaining the broad stains and stone tones.
    float sharp=1.-smoothstep(.035,.137,fwidth(q.x)+fwidth(q.y));
    float mark=abs(broken+.187*pores-.419);
    float seam=smoothstep(.472,.499,edge+.066*(rock.g-.51));
    float vein=(1.-smoothstep(.009,.041,mark))*smoothstep(.48,.74,blot.y);
    float fleck=sharp*(.195*pores-.20*pits+.123*vein);
    vec3 stoneTint=mix(vec3(.92,.964,1.026),vec3(1.054,1.018,.904),.26*jitter.x+.74*blot.y);
    vec3 c=base*stoneTint*(.981+.031*jitter.y+.421*(broken-.5)+fleck);
    c*=mix(vec3(1.),vec3(.594,.651,.659),damp);
    c+=vec3(.071,.061,.043)*chalk*(.62+.55*traffic);
    c*=1.-.034*lip-(.037+.071*broken)*seam+.029*traffic;
    rough=clamp(rough+.17*lip-.21*traffic+.16*(broken-.5),.25,1.);
    return max(c,vec3(0.));
}
