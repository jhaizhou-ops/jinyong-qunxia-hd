// Shared cloud wash on the water and the slopes. Its contours are fixed in
// chart coordinates. Silhouettes recede independently, not at a fixed radius.
uniform sampler2D headlands:filter_linear,repeat_disable;
vec3 mists(vec2 g,float d){
	vec2 drift=texture(paper,g*.026).gr-.5;
	vec3 cloud=texture(paper,g*vec2(.027,.061)+drift*.118).rgb-.5;
	float haze=smoothstep(4.,33.,d+5.1*drift.r+3.3*cloud.r);
	return mix(vec3(.306,.403,.423),vec3(.69,.741,.715),haze)+.112*cloud.g+.081*drift.r;
}
