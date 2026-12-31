// Common footing for both meshes. Use exactly the same UV, shading and
// albedo at distance zero, with different feather widths on the two sides.
vec3 apron_ink(vec2 g,float y){
	vec2 hue=texture(land,(clamp(g,vec2(0.),vec2(479.))+.5)/480.).gb;
	vec2 patch2=texture(paper,g*.117).rg-.5;
	vec3 gravel=texture(pigment,vec3(g*.221+.035*patch2,13.)).rgb*vec3(.612,.642,.714);
	vec3 ice=texture(pigment,vec3(.193*g.x+.014*g.y,.131*g.y-.139*y,14.)).rgb;
	gravel=mix(gravel,gravel*vec3(1.126,.93,.886),hue.r);
	return mix(gravel,ice*vec3(.763,.843,.907),hue.g);
}
