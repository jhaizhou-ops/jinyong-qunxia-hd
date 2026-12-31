// World-locked projections for the land, freestanding rocks and shore cliffs.
// Each existing paint layer is read at most once. The two vertical planes
// follow the long split faces, the diagonal plane carries shorter fractures.
vec3 ridge_paint(vec3 pos,vec3 normal,float desert,float winter,vec2 pool,vec2 wide){
	vec2 g=pos.xz;
	vec3 weights=vec3(.274,.592,.134);
	float crown=smoothstep(.52,.936,normal.y+.136*pool.x);
	float wall=1.-crown;
	vec2 direction=vec2(.968,.251);
	vec2 along=vec2(dot(g,direction),dot(g,vec2(-direction.y,direction.x)));
	// A slow lean and a little lateral displacement break the repeated
	// upright columns. Their UVs never move with the camera or the normal.
	float height=-.148*pos.y+.043*wide.y+.009*pool.x;
	vec2 uv=vec2(.235*along.x+.012*pos.y,height+.017*along.y)+.042*wide+.011*pool;
	vec2 flank=vec2(.269*along.y-.018*pos.y,1.116*height-.021*along.x)+.057*wide.yx+.014*pool.yx;
	vec3 buff=texture(pigment,vec3(uv,4.)).rgb;
	vec3 wild=texture(pigment,vec3(flank+vec2(.393,.241),7.)).rgb;
	// Let the better exposed projection carry the entire split face.
	// Use pigment variation only where the two planes are both legible.
	float aspect=dot(normal.xz,direction);
	float facing=aspect*aspect/max(.07,dot(normal.xz,normal.xz));
	float mineral=.25*wide.g+.29*pool.r+.42*(wild.g-buff.g);
	float seam=smoothstep(.264,.736,facing+mineral);
	vec3 body=mix(buff*vec3(.942,.987,1.076),wild,seam);
	float base_value=dot(body,weights);
	// Reserve the red wash for the sediment. Keep the vertical fissures
	// in the strata and let the sunlit shoulders retain a sandy limestone.
	if(desert>.018){
		vec2 veins=vec2(.137*along.x+.162*along.y,height-.038*along.y)+.041*wide;
		vec3 red=texture(pigment,vec3(veins,8.)).rgb*vec3(.926,1.,1.158);
		float layer=smoothstep(.24,.68,red.g+.106*pool.g);
		float dry=desert*(.38+.266*layer);
		body=mix(body,red,dry)+vec3((base_value-.46)*dry*.23);
	}
	// The fine stone sample spans all three axes. It colours the shelf
	// directly, with only its darker fractures incised on upright walls.
	vec2 chip_uv=vec2(.373*g.x-.106*g.y,.089*g.x+.358*g.y-.329*pos.y)+pool.gr*.035;
	vec3 grit=texture(pigment,vec3(chip_uv,13.)).rgb;
	float chip=dot(grit,weights);
	body=mix(body,grit,.694*crown);
	float fracture=1.-smoothstep(.198,.426,chip);
	float lip=smoothstep(.58,.807,chip);
	float cleft=1.-smoothstep(.156,.395,base_value);
	float edge=smoothstep(.538,.826,base_value);
	float relief=wall*(.115*edge-.156*cleft+.061*lip-.145*fracture);
	body*=1.+relief*(1.15-.66*desert);
	if(winter>.012){
		vec2 shelf=vec2(.193*g.x+.014*g.y,.131*g.y-.139*pos.y+.004*g.x);
		shelf=(shelf+wide*.042+pool*.003)*1.084;
		vec3 ice=texture(pigment,vec3(shelf,14.)).rgb;
		vec3 rock=vec3(.806,.922,1.094)*dot(body,weights);
		float snow=smoothstep(.488,.866,ice.b+.22*crown-.127*cleft);
		vec3 frozen=mix(rock,ice*vec3(.976,1.,1.022),.865+.135*snow);
		body=mix(body,frozen*(1.+relief*.185),winter);
	}
	float luma=dot(body,weights);
	body=mix(body,vec3(luma)*vec3(.86,.978,1.065),(.222+.024*desert)*(1.-winter));
	float face=smoothstep(-.63,.56,dot(normal,vec3(-.668,.51,.526)));
	body*=mix(vec3(.664,.742,.842),vec3(.847,.832,.817),face);
	return max(vec3(.009),body+vec3(.006,.012,.016));
}
