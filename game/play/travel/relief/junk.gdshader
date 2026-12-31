shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;
uniform sampler2DArray fabrics:filter_linear_mipmap,repeat_enable;
uniform float phase;
varying float part;
varying float rise;
void vertex(){
	part=round(CUSTOM0.a*255.);
	COLOR=vec4(CUSTOM0.rgb,1.);
	if(part==2.){
		float flex=sin(UV.x*3.14159)*sin(9.424778*UV.y);
		VERTEX.z+=.024*flex*flex*sin(phase*2.48+UV.y*3.);
	}
	// Keep yard, lacing and cloth together. The sheet eases out at a beam reach.
	if(part==2. || part==4.){
		float reach=abs(normalize(MODEL_MATRIX[2].xz).x);
		float trim=.483*smoothstep(.744,1.,reach);
		mat2 yard=mat2(vec2(cos(trim),-sin(trim)),vec2(sin(trim),cos(trim)));
		VERTEX.xz=yard*(VERTEX.xz+vec2(0.,.736))-vec2(0.,.736);
		NORMAL.xz=yard*NORMAL.xz;
	}
	rise=VERTEX.y;
}
void fragment(){
	vec3 n=normalize((INV_VIEW_MATRIX*vec4(NORMAL,0.)).xyz);
	if(!FRONT_FACING)n=-n;
	float light=clamp(.69+.29*dot(n,normalize(vec3(-.54,.85,.67))),.48,1.);
	vec3 tone=COLOR.rgb;
	if(part==1.){
		vec3 boards=texture(fabrics,vec3(UV,0.)).rgb;
		tone=mix(tone,boards*vec3(1.15,.989,.877),.42);
	}else if(part==2.){
		vec3 silk=texture(fabrics,vec3(UV,1.)).rgb;
		float rib=abs(sin(9.424778*UV.y));
		float curve=sin(3.14159*UV.x);
		tone=mix(tone,silk,.675)*vec3(.912,.879,.86);
		tone*=.788+.119*curve+.102*sqrt(rib);
		light=.956;
	}else if(part==3.){
		tone=mix(tone,texture(fabrics,vec3(UV.yx,2.)).rgb,.78);
		light=.62+.34*sin(3.14159*UV.x);
	}
	tone*=vec3(.948,.947,.978);
	tone*=mix(vec3(.315,.431,.457),vec3(1.),smoothstep(-.028,.266,rise));
	float fill=part==2.?.776:.504;
	vec3 ink=pow(max(tone,vec3(.008)),vec3(2.2));
	EMISSION=ink*fill*light;
	ALBEDO=ink*(1.-.73*fill);
	NORMAL=normalize((VIEW_MATRIX*vec4(n,0.)).xyz);
}
