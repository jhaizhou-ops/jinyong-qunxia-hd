// Only the Dragon 046 cave substitutes its rubbing for the unused statue.
// Project in rest space, before foreground walls are lowered by the camera.
uniform bool engraved=false;

vec3 gateway_rubbing(vec3 color,vec3 pos) {
    if (pos.x>20.96 && pos.x<22.11 && abs(pos.z-30.5)<2. && abs(pos.y-1.22)<1.) {
        vec2 uv=vec2((32.5-pos.z)*.25,(2.22-pos.y)*.5);
        float letter=texture(muralPaint,uv).r;
        float shade=texture(muralPaint,uv+vec2(.00195,.004)).r;
        float tooth=.71+.29*smoothstep(.015,.236,color.b);
        color*=1.-.66*shade;
        color=mix(color,vec3(.787,.625,.398)*tooth+color*.21,letter*.89);
    }
    return color;
}

// The maze contact sheet also encodes oil lamps (G), skylights (B) and
// the outside fade (A). The two floor seals repeat the door's sun motif.
vec3 gateway_light(vec3 p,float k,vec3 col,vec3 fill,float sh,float nl,float nh,float oc,float shoe) {
    vec4 field=texture(contacts,p.xz/64.);
    if (k==8. && abs(vTex.y-.5)>.498) {
        vec2 end=mirrorUV(vec2(vTex.x,.5*vTex.y+.5));
        col=texture(atlas1,vec2(.50225,.25225)+.2455*end).rgb*.889;
    }
    if (k==3.) {
        vec2 a=p.xz-vec2(37.36,42.24), b=p.xz-vec2(15.9,41.8);
        vec2 seal=dot(a,a)<dot(b,b)?a/3.704:b/2.191;
        float dist=length(seal);
        if (dist<1.) {
            vec3 sunburst=texture(atlas1,vec2(.375)+.11*seal).rgb;
            col=mix(col,sunburst*vec3(1.22,1.039,.86),.64*(1.-smoothstep(.84,.987,dist)));
        }
        field.a*=1.-smoothstep(.1,3.,length(p.xz-clamp(p.xz,vec2(0.),vec2(63.))));
    }
    if (k==1. || k==2. || (k>=5. && k<=7.))
        col*=1.-.74*smoothstep(2.037,2.794,p.y)*smoothstep(.37,.836,field.g);
    vec2 foot=p.xz-lightDir.xz*(p.y/lightDir.y);
    float sun=sh*min(1.,.052+texture(contacts,foot/64.).b*(.58+.72*texture(grain,foot*.066).r));
    if (mode==2) return vec3(.075+.925*sun);
    float flame=(.953+.049*sin(5.9*tick+.814*p.x)+.037*cos(9.17*tick+p.z*.873))*(.817+.162*sin(p.x*.578+p.z*.943));
    if (k==42.) return toPrint(mix(vec3(4.22,3.28,1.174),vec3(3.32,.392,.04),smoothstep(2.078,2.415,p.y))*(.63+.47*flame)*torch);
    float amber=field.g*torch*flame/(1.+.69*(p.y-2.21)*(p.y-2.21));
    vec3 sunlight=morningkey*vec3(.754,.967,1.263)*sun*(.15+.85*sat(nl));
    vec3 warm=vec3(2.632,1.087,.341)*amber;
    fill*=.767+.191*field.b;
    vec3 base=toLight(col);
    vec3 lit=base*(sunlight+warm+fill)*mix(.106,1.,sat(oc));
    float metal=(k==13. || k==77.)?.84:(k==8.?.234:(k==15.?.47:0.));
    lit+=metal*(vec3(.029,.021,.011)+vec3(.079,.035,.023)*amber+pow(nh,27.)*sun);
    if (k==8. || k==9.) lit+=base*vec3(.174,.222,.292);
    if (k==8.) lit*=1.25;
    if (k==13.) lit*=.674;
    if (k==15.) lit+=vec3(.006,.033,.019);
    if (k==12.) lit=base*(.511+fill*.543+sunlight*.531+warm*.62);
    if (k>=74. && k<=78.) lit+=.359*base;
    vec3 result=toPrint(lit*(1.-.885*shoe));
    if (k==3. || k==4.) result=mix(vec3(.026,.022,.032)+.068*col,result,smoothstep(.0,.941,field.a));
    return result;
}
