// Gaochang only. We keep unwelded corner indices in both quality tiers.
uniform float gate_phase=0.;
uniform float torch=1.;

void gateway_move(inout vec3 p,inout vec3 axis,int kind,vec3 pivot,float delay_tag) {
    if (kind==42) {
        float tip=smoothstep(2.06,2.45,p.y);
        p.x+=tip*.06*sin(tick*6.5+p.x*2.156+p.z*.716);
        p.y+=tip*.078*sin(tick*9.2+p.z+p.x*.153);
    } else if (delay_tag<0. && gate_phase>0.) {
        float t=max(0.,gate_phase+delay_tag);
        float rnd=fract(sin(dot(pivot,vec3(.14,14.3,42.7)))*312.7);
        float a=t*t*(rnd-.5)*15.;
        mat2 rot=mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)));
        p.xy=pivot.xy+rot*(p.xy-pivot.xy);
        axis.xy=rot*axis.xy;
        p.y+=t*(1.42+rnd)-t*t*24.8;
        p.z+=t*(pivot.z-15.)*(.374+rnd);
        p.x+=t*(rnd-.51)*2.58;
    }
}
