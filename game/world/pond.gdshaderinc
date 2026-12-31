// Positions are in world tiles, independent of camera and player after contact.
// xy = planted boot, z = birth time + 1, w = facing (signed offset for run).
uniform vec4 footWave0;
uniform vec4 footWave1;
uniform vec4 footWave2;
uniform vec4 footWave3;
vec2 impactSlope(vec2 pos, vec4 hit, float now, vec2 eddy, float pixel) {
 float age=now+1.-hit.z;
 if(hit.z<=0. || age<0. || age>=1.06) return vec2(0.);
 vec2 delta=pos-hit.xy;
 if(dot(delta,delta)>3.65) return vec2(0.);
 float running=step(5.,hit.w);
 float yaw=hit.w-10.*running;
 vec2 forward=vec2(sin(yaw),cos(yaw));
 float life=1.-smoothstep(.12,1.06,age);
 float radius=.084+age*(1.74+.18*running-.46*age);
 // The sole pushes a little more water forward and leaves two unequal wakes.
 delta-=forward*(.13+.095*running)*age;
 delta-=.147*dot(delta,forward)*forward;
 delta+=eddy*(.07+.12*age);
 float distanceToFoot=sqrt(dot(delta,delta)+.0004);
 vec2 normal=delta/distanceToFoot;
 float lobe=dot(normal,forward);
 float wing=dot(normal,vec2(forward.y,-forward.x));
 float front=distanceToFoot-radius*(1.+.072*lobe*wing+.031*wing);
 float sigma=.058+.057*age+pixel*.5;
 float q=front/sigma;
 float tail=(front+.235+.10*age)/(sigma*.78);
 // Slopes of two packets, not painted lines. A crest has a dark and a bright side.
 float slope=q*exp(-q*q*1.18)-.53*tail*exp(-tail*tail)*smoothstep(.07,.31,age);
 float broken=.28+.72*smoothstep(-.44,.57,eddy.x*1.8+eddy.y+wing*wing-.36*lobe);
 return normal*slope*broken*life*smoothstep(0.,.056,age)*(.313+.065*running);
}
vec2 pondSteps(vec2 x,vec2 here,float t,float d,vec2 drift) {
 float pixel=length(fwidth(x));
 vec2 gap=x-here;
 if(dot(gap,gap)>108. || d<.014) return vec2(0.);
 float last=max(max(footWave0.z,footWave1.z),max(footWave2.z,footWave3.z));
 if(last<=0. || t+1.-last>=1.06) return vec2(0.);
 vec2 eddy=textureLod(grain,x*.213+drift*.076+vec2(.005,-.012)*t,0.).ra-.5;
 vec2 sum=impactSlope(x,footWave0,t,eddy,pixel)+impactSlope(x,footWave1,t,eddy,pixel)
         +impactSlope(x,footWave2,t,eddy,pixel)+impactSlope(x,footWave3,t,eddy,pixel);
 return sum*smoothstep(.014,.38,d)*(1.-smoothstep(.12,.39,pixel));
}
