shader_type canvas_item;
render_mode unshaded;
uniform float focus;
uniform float journey_light;
uniform float cheap;
void fragment(){
	vec2 q=UV-.5;
	vec3 source=texture(TEXTURE,UV).rgb;
	vec3 color=source;
	float defocus=smoothstep(.185,.56,abs(q.y)+.26*q.x*q.x)*focus;
	if (defocus>.018 && cheap<.5){
		vec2 radius=TEXTURE_PIXEL_SIZE*defocus*4.6;
		vec3 sum=source*2.;
		for(int j=0;j<10;j++){
			float f=float(j);
			float a=2.4*f;
			vec2 v=vec2(cos(a),sin(a))*sqrt(.1+f*.1)*radius;
			sum+=texture(TEXTURE,UV+v).rgb;
		}
		color=mix(source,sum/12.,sqrt(defocus));
	}
	float y=dot(color,vec3(.25,.62,.13));
	color=mix(vec3(y),color,1.08);
	color+=vec3(.012,.043,.063)*(1.-smoothstep(.09,.49,y));
	color+=vec3(.075,.033,.002)*smoothstep(.34,.82,y);
	color*=1.-.40*smoothstep(.14,.51,dot(q,q));
	color+=vec3(.035,.044,.060)*smoothstep(.25,.52,-q.y)*(1.-journey_light);
		// Painterly grade on the travelling image only. The HUD never enters this pass.
	if(journey_light>.001){
		float l=dot(color,vec3(.236,.657,.107));
		float light=smoothstep(.32,.796,l);
		vec3 finish=color;
		float cool=1.-smoothstep(.079,.482,l);
		finish+=vec3(-.004,.004,.009)*cool;
		finish+=vec3(.017,.007,-.008)*light*(1.-smoothstep(.79,.991,l));
		finish-=.186*max(finish-vec3(.784),vec3(0.));
		finish*=1.-.101*smoothstep(.18,.552,q.y);
		color=mix(color,finish,journey_light);
	}

	COLOR=vec4(color,1.);
}
