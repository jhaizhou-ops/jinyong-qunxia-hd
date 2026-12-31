shader_type canvas_item;
render_mode unshaded;
// A shallow bust in perspective. The skull moves as a unit, independently of
// the chest. No texture-coordinate displacement or interpolated facial poses.
uniform float age=1.;
uniform float phase=0.;
uniform float speaking=0.;
uniform float motion=1.;
uniform float emotion=0.;
uniform float direction=1.;
varying float illumination;
void vertex(){
	float tick=TIME+phase;
	float breath=motion*(sin(tick*1.69-.35)+.15*sin(tick*3.38-1.0));
	float beat=motion*emotion*sin(min(1.,age*2.1)*3.14159265);
	float nod=motion*speaking*(1.+emotion*.48)*(sin(tick*2.58)+.24*sin(tick*4.91));
	vec2 p=VERTEX-vec2(.5,.68);
	float chest=smoothstep(.60,.82,UV.y);
	float shoulder=chest*smoothstep(.10,.40,abs(p.x));
	float rib=max(.0,1.-dot(p*vec2(1.95,2.45),p*vec2(1.95,2.45)));
	float depth=chest*rib*breath*.011;
	float a=.005*breath+.009*nod;
	vec2 head=mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)))*p;
	vec2 body=p/(1.-depth);
	body.x+=sign(p.x)*.0038*shoulder*breath;
	p=mix(head,body,chest);
	p.y-=(.0038+.0046*shoulder)*breath+.003*nod*(1.-chest);
	float rest=pow(1.-min(1.,age*3.8),3.);
	p.x-=rest*.082*direction;
	p.y+=rest*.023-.021*beat-.009*motion*emotion;
	VERTEX=p+vec2(.5,.68);
	illumination=.5+.5*sin(tick*1.21+2.*p.y-.6*p.x);
}
void fragment(){
	vec2 uv=UV;
	vec4 person=texture(TEXTURE,uv);
	float lamp=motion*illumination;
	float sweep=1.-smoothstep(.0,.27,abs(uv.x+.22*uv.y-age*2.65+.1));
	vec3 rim=vec3(1.,.76,.39);
	person.rgb*=1.+(lamp-.23*motion)*.089;
	person.rgb+=motion*vec3(.071,.024,-.02)*emotion*smoothstep(.0,.5,uv.y);
	person.rgb+=rim*.098*sweep;
	// Dialogue shoulders dissolve into the same ink as the listener.
	// Non-dialogue portraits keep their original compact fade.
	person.a*=1.-smoothstep(mix(.88,.78,speaking),1.,uv.y);
	person.a*=.48+.52*smoothstep(0.,.14,age);
	COLOR=person;
}
