// Southern cellblock lamps are located on the wall posts in cellblock.gd.
// Use the vault's own painted rock for the cell floor.
vec3 battle_lamps(vec3 p,vec3 lit,bool floorRock) {
    float arcLight=.0;
    for(int i=0;i<4;i++){
        vec2 spot=i==0?vec2(24.,38.69):i==1?vec2(28.,38.69):i==2?vec2(22.61,40.):vec2(22.61,44.);
        arcLight+=exp(-dot(p.xz-spot,p.xz-spot)*.43)*(.89+.065*cos(tick*5.+float(i)));
    }
    if(floorRock){
        vec2 q=fract(p.xz*vec2(.94,1.83)+vec2(.5*mod(floor(p.z*1.83),2.),0.));
        float line=min(min(q.x,1.-q.x),min(q.y,1.-q.y)*.58);
        vec2 uv=1.-abs(mod(p.xz*.265,2.)-1.);
        vec3 stone=texture(atlas0,(vec2(3.)+.012+.976*uv)*.25).rgb;
        lit=mix(lit,toLight(stone)*vec3(.55,.73,.88),.64);
        lit*=.54+.46*smoothstep(.0,.029,line);
        lit+=vec3(.13,.067,.027)*arcLight;
        float stripes=smoothstep(.05,.37,fract(p.z*3.74+p.x*1.33));
        lit+=vec3(.019,.038,.064)*stripes*exp(-.2*abs(p.x-22.5));
    }
    return lit+vec3(.157,.053,.013)*arcLight;
}
