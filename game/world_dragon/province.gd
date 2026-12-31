extends "res://world_dragon/objects.gd"
## Shared scene-line finish. Keep all original skin, occlusion, lamp and mirror paths.
## Only the two material programs below receive extra pigment; no new rendering pass.
var finishes := {}
const SURFACE := """
vec3 pigment12(float i,vec2 t){
 vec2 tile12=vec2(mod(i,4.),floor(i*.25));
 return texture(ink12,(tile12+.009+.982*(1.-abs(mod(t,2.)-1.)))*.25).rgb;
}
"""
const PAINT := """
 if(k==4.){
   vec2 broad12=texture(grain,p.xz*.039).ra;
   vec2 fine12=texture(grain,p.xz*.291).rg;
   vec2 uv12=p.xz+.633*(broad12-.5)+.209*(fine12-.5);
   vec4 field12=texture(contacts,(uv12+.11)/64.);
   float lane12=smoothstep(.174,.774,field12.g+.31*(broad12.x-.5)+.226*(fine12.y-.5));
   float leaves12=smoothstep(.09,.79,field12.b+.31*(fine12.x-.5));
   vec3 lawn12=pigment12(8.,uv12*.115+.07*fine12);
   vec3 path12=pigment12(9.,uv12*.142);
   vec3 leaf12=pigment12(10.,uv12*.199);
   lawn12=mix(lawn12,vec3(value(lawn12)),.395)*herb12;
   vec3 fieldColor12=mix(lawn12,leaf12*vec3(.798,.823,.755),.81*leaves12);
   fieldColor12=mix(fieldColor12,path12*earth12,lane12*.84);
   fieldColor12=mix(fieldColor12,pigment12(11.,uv12*.138)*vec3(.838,.791,.713),.89*(1.-field12.a));
   col=mix(col,fieldColor12,.733)*(.833+.234*broad12.x+.078*fine12.x);
   col*=mix(vec3(.47,.576,.591),vec3(1.),smoothstep(-.47,-.204,p.y));
   bump=.062*value(col);
 }else if(k==115.){
   vec2 w12=vec2(abs(n.x)>.64?p.z:p.x,-p.y);
   col=mix(col,pigment12(0.,w12*vec2(.292,.239))*vec3(.937,.947,.966),.512);
   col*=mix(vec3(.708,.693,.639),wall12,smoothstep(.09,.89,p.y+.25*texture(grain,w12*.36).r));
 }else if(k==117.){
   vec2 stone12=abs(n.y)>.59?p.xz:vec2(abs(n.z)>.69?p.x:p.z,-p.y);
   col=mix(col,pigment12(2.,stone12*.28)*vec3(.938,.919,.868),.37);
 }else if(k==122.){
   vec2 f12=p.xz+.5;
   vec2 edge12=abs(fract(f12)-.5);
   float mask12=smoothstep(.429,.493,max(edge12.x,edge12.y));
   col=mix(col,pigment12(4.,p.xz*.156)*stone12t,.405);
   col*=1.-.099*mask12;
 }else if(k==209.){col=pigment12(13.,vTex)*vec3(.768,.813,.836);rough=.72;bump=.018*value(col);
 }else if(k==211.||k==212.){
   vec2 surf12=vec2(p.x+p.z*.77+p.y*.133,-p.y);
   vec2 erode12=texture(grain,surf12*.096).ar;
   vec2 rock12=surf12*vec2(.19,.104)+.089*erode12;
   vec3 cliff12=pigment12(5.,rock12);
   vec3 slab12=pigment12(2.,surf12*.198+.047*erode12);
   vec3 lichen12=pigment12(6.,p.xz*.21+surf12*.139);
   col=mix(slab12,cliff12,smoothstep(.16,.831,erode12.x)*.713);
   col=mix(col,lichen12,.67*smoothstep(.39,.876,abs(n.y)+.31*(erode12.y-.5)));
   col*=vColor*mix(.69,1.,smoothstep(-.29,1.6,p.y));
   rough=.75;bump=.129*value(col);
 }else if(k==213.){
   col=pigment12(1.,vTex)*vec3(.837,1.011,1.016);
   rough=.411;bump=.031*value(col);
 }else if(k==214.||k==215.){
   col=pigment12(14.,vTex*1.92)*vColor;
   col*=.864+.177*texture(grain,vec2(p.x+p.z,p.y)*.671).x;
   bump=.021*value(col);rough=.528;
 }else if(k==216.){
   col=pigment12(3.,vec2(vTex.x,vTex.y*.82))*vColor;
   rough=.376;bump=.046*value(col);
 }else if(k==217.){
   col=pigment12(7.,p.xz*.244)*vec3(.83,.926,.904);
   col*=.747+.206*texture(grain,p.xz*.165).r;
   rough=.84;bump=.034*value(col);
 }else if(k==218.){
   float midrib12=1.-smoothstep(.032,.121,abs(vTex.x-.5));
   col=vColor*(.66+.38*texture(grain,(p.xz+.734*p.y)*.456).a+.18*midrib12);
   leaf=1.;rough=.599;
 }else if(k==219.){
   col=pigment12(12.,vec2(abs(n.x)>.69?p.z:p.x,-p.y)*vec2(.28,.39))*vColor;
   rough=.798;bump=.066*value(col);
 }
"""
const WATER := """
 color=color/(1.+max(vec3(0.),color-.518)*.879);
 float fringe12=1.-smoothstep(.0,1.14,d+.149*(bed.x-.41));
 float swirl12=texture(grain,x*.218+.029*drift).r;
 float fillet12=d+.119*(swirl12-.5)+.042*sin(x.x*2.831+x.y*2.419+t*2.4);
 float rim12=(1.-smoothstep(.012,.063,abs(fillet12-.184)))*smoothstep(.43,.76,swirl12);
 vec3 quiet12=mix(color,color*lake12,.79);
 color=mix(quiet12,vec3(.197,.337,.284)+.099*gravel.x,.237*fringe12);
 color+=rim12*vec3(.197,.218,.202)*lit;
"""
func _mat(shader: String, list: Array) -> ShaderMaterial:
	var mat := super._mat(shader,list)
	if v2_active:
		if shader=="surface_main":
			var tint:Array=view.paint12.herb12
			mat.set_shader_parameter("lawn_tint",Vector3(tint[0],tint[1],tint[2]))
			mat.set_shader_parameter("path_edge",Vector2(.174,.774))
		return mat
	if shader != "surface_main" and shader != "custom0_main":return mat
	var land := shader=="surface_main"
	if not finishes.has(shader):
		var code: String=mat.shader.code
		var mark := "if(craft==226.){" if land else "if(mode==1)color="
		if code.count(mark)!=1:
			push_error("native12 shader mismatch: "+shader)
			return mat
		var defs := "uniform sampler2D ink12 : filter_linear_mipmap,repeat_disable;\nuniform vec3 herb12;\nuniform vec3 earth12;\nuniform vec3 wall12;\nuniform vec3 stone12t;" if land else "uniform vec3 lake12;"
		code=code.replace("shader_type spatial;","shader_type spatial;").replace("vec4 _frag(",defs+"\n"+(SURFACE if land else "")+"\nvec4 _frag(")
		code=code.replace(mark,(PAINT if land else WATER)+mark)
		var variant:=Shader.new()
		variant.code=code
		finishes[shader]=variant
	mat.shader=finishes[shader]
	var look:Dictionary=view["paint12"]
	for key in (["herb12","earth12","wall12","stone12t"] if land else ["lake12"]):
		var a=look[key]
		mat.set_shader_parameter(key,Vector3(a[0],a[1],a[2]))
	if land:mat.set_shader_parameter("ink12",tex["ink12"])
	return mat

# Lazy arrival attaches new skin materials and reapplies the stored uniforms.
# Recompute the map-specific shadow matrix immediately, even on a still frame.
func _add_cast(pics: Dictionary) -> void:
	var previous := npc_ev.size()
	super._add_cast(pics)
	if npc_ev.size()!=previous:
		update_camera()
		shadow_dirty=true
		sun_vp.render_target_update_mode=SubViewport.UPDATE_ONCE
