shader_type spatial;
render_mode cull_disabled,unshaded;
uniform sampler2D terrain:filter_linear,repeat_disable;
uniform sampler2D land:filter_linear,repeat_disable;
uniform sampler2D paper:filter_linear_mipmap,repeat_enable;
uniform sampler2DArray pigment:filter_linear_mipmap,repeat_enable;
varying vec3 wp;
varying float distance_out;
varying float ridgeline;
varying float sea_mix;
#include "res://play/travel/relief/stone.gdshaderinc"

float expand(float x){
	float beyond=max(abs(x)-240.,0.);
	return x+sign(x)*.155*max(beyond-5.,0.)*max(beyond-5.,0.);
}
#include "res://play/travel/relief/mist.gdshaderinc"
#include "res://play/travel/relief/talus.gdshaderinc"
void vertex(){
	vec2 x=(MODEL_MATRIX*vec4(VERTEX,1.)).xz-239.5;
	vec2 g=vec2(expand(x.x),expand(x.y))+239.5;
	vec2 base=clamp(g,vec2(-.5),vec2(479.5));
	float d=length(g-base);
	float floor_height=textureLod(terrain,((base+.5)*4.+.5)/1921.,0.).r;
	vec4 f=textureLod(headlands,(g-239.5)/544.+.5,0.);
	float y=mix(floor_height,f.r*9.-1.,smoothstep(.0,.75,d));
	wp=vec3(g.x,y,g.y);
	VERTEX=wp-MODEL_MATRIX[3].xyz;
	distance_out=d;
	sea_mix=1.-f.b;
	ridgeline=f.g;
}
void fragment(){
	vec2 g=wp.xz;
	vec4 f=texture(headlands,(g-239.5)/544.+.5);
	vec3 n=normalize(cross(dFdx(wp),dFdy(wp)));
	if(n.y<0.)n=-n;
	float d=distance_out;
	float veil=f.a;
	vec3 air=mists(g,d);
	vec3 c=air;
	if(veil<.999){
		vec2 shade=texture(paper,g*.117).rg-.5;
		vec2 wide=texture(paper,g*.027).rg-.5;
		vec2 climate=texture(land,(clamp(g,vec2(0.),vec2(479.))+.5)/480.).gb;
		float anvil=smoothstep(.044,.86,ridgeline+.21*shade.g);
		vec3 stone=ridge_paint(wp,n,climate.r,climate.g,shade,wide);
		vec3 bushes=texture(pigment,vec3(g*.173+.032*shade,0.)).rgb*vec3(.55,.603,.807);
		vec3 soil=mix(bushes,vec3(.663,.437,.236),climate.r);
		soil=mix(soil,vec3(.728,.756,.809)+.12*shade.g,climate.g);
		float cap=smoothstep(.48,.97,n.y+.245*shade.r)*(.113+.609*anvil);
		vec3 bed=mix(stone,soil,cap);
		float light=clamp(dot(n,vec3(-.58,.76,.433)),0.,1.);
		bed*=.535+.419*light+.153*anvil;
		bed=mix(bed,stone*vec3(.48,.6,.766),smoothstep(.24,.84,sea_mix));
		c=mix(bed,air,veil);
	}
	if(d<1.94){
		float softness=.65+.97*f.g;
		float k=1.-smoothstep(.085,softness,d);
		c=mix(c,apron_ink(g,wp.y),k);
	}
	ALBEDO=pow(max(c,vec3(.005)),vec3(2.2));
}
