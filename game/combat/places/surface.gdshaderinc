// Battle cameras use the same material objects' shader resources as exploration.
// Only the per-view uniforms below enable the WAR silhouette and pressure wave.
uniform bool battleView=false;
uniform bool battleWindEnabled=false;
uniform bool battleCenser=false;
uniform bool battleSummit=false;
uniform bool battleVault=false;
uniform bool battleCellblock=false;
uniform vec4 battleBox;
uniform vec4 battleWind;
uniform float battleY;

vec3 battle_position(vec3 p,vec2 uv,vec2 info) {
    if (battleWindEnabled && battleWind.w>0.) {
        vec2 ray=p.xz-battleWind.xy;
        float radius=length(ray);
        float drift=battleWind.z-radius*3.7;
        float pulse=battleWind.w*smoothstep(.0,4.,drift)*(1.-smoothstep(6.,32.,drift))*(1.-smoothstep(2.,10.,radius));
        float flex=clamp(abs(info.y*breeze)*1.3,.0,.4);
        if (abs(info.x-42.)<.5) flex=.13*smoothstep(1.54,1.865,p.y);
        if (abs(info.x-59.)<.5) flex=.18*sin(uv.x*3.14159)*sin(uv.y*3.14159);
        p.xz+=ray/max(.1,radius)*pulse*cos(.24*drift)*flex;
    }
    // The bronze censer occupies four blocked cells on Guangming Peak.
    if (battleCenser) {
        vec3 base=vec3(29.5,-.181444,30.5);
        vec3 rel=p-base;
        float k=floor(info.x+.5);
        if (max(abs(rel.x),abs(rel.z))<1.36 && rel.y>-.02 && rel.y<2.15 &&
            (k==52. || k==44. || k==109. || k==11. || k==37.)) p=base+rel*.55;
    }
    return p;
}

bool battle_occluded(vec3 p,float kind) {
    if (abs(kind-31.)<.48) return true;
#ifndef LAB_SUN
    float over=p.y-battleY;
    vec2 at=p.xz-over*1.22474487;
    if (over>.23 && at.x>battleBox.x && at.y>battleBox.y &&
        at.x<battleBox.z+2.25 && at.y<battleBox.w+2.25 &&
        (p.x>battleBox.z || p.z>battleBox.w)) return true;
#endif
    return false;
}
