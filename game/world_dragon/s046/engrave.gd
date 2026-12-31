extends "res://world_dragon/adapt53.gd"
# 046: 4 x 2377 are carving cells. The wall is not a flat plane. Work before the wall's
# cutaway transform so the inlay follows both the rock and its visible height.
var carved: Shader
var stone_script: ImageTexture
const MARK := "if(k==4.||wall||k==24.||k==46.)result="
const DETAIL := """
 if((wall||k==24.) && rockP.x>20.96 && rockP.x<22.11 && abs(rockP.z-30.5)<2. && abs(rockP.y-1.22)<1.){
    vec2 inscription_uv = vec2((32.5-rockP.z)*.25,(2.22-rockP.y)*.5);
    float letter = texture(scripture,inscription_uv).r;
    float shadeLetter = texture(scripture,inscription_uv+vec2(.00195,.004)).r;
    float tooth = .71+.29*smoothstep(.015,.236,result.b);
    result*=1.-.66*shadeLetter;
    result=mix(result,vec3(.787,.625,.398)*tooth+result*.21,letter*.89);
 }
"""
func _build_scene_meshes() -> void:
	var all_items: Array = view.objects
	view.objects = all_items.filter(func(o): return o.kind != "rune")
	super._build_scene_meshes()
	view.objects = all_items
	for o in items:
		if GROUND_SHADE.has(o.spec.kind):
			_ground_shade(o.node, GROUND_SHADE[o.spec.kind])
## 尸骨、墓碑、坟包脚下的落影：贴地一片由里向外渐淡的暗色，跟着各自的物件一起显示、隐藏。[中心 x, z, 半宽 x, 半长 z]
const GROUND_SHADE := {"bones":[-.03,.13,.47,.62],"stele":[.03,0.,.52,.36],"mound":[.03,0.,.80,.76]}
const SHADE_CODE := "shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
void fragment(){float r=length(UV*2.-1.);ALBEDO=vec3(.008,.014,.02);ALPHA=.66*(1.-smoothstep(.12,1.,r));}"
func _ground_shade(node: Node3D, s: Array) -> void:
	var quad := PlaneMesh.new()
	quad.size = Vector2(s[2], s[3]) * 2.0
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = SHADE_CODE
	var mi := MeshInstance3D.new()
	mi.mesh = quad
	mi.material_override = mat
	mi.layers = L_MAIN
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3(s[0], .03, s[1])
	node.add_child(mi)
func _mat(shader: String, list: Array) -> ShaderMaterial:
	var mat := super._mat(shader,list)
	if v2_active:return mat
	if shader == "surface_main":
		if not carved:
			var code: String = mat.shader.code
			if code.count(MARK) != 1:
				push_error("046: check rock inlay hook against base shader")
				return mat
			carved = Shader.new()
			carved.code = code.replace("shader_type spatial;","shader_type spatial;\nuniform sampler2D scripture : filter_linear_mipmap,repeat_disable;").replace(MARK,DETAIL+MARK)
			stone_script=ImageTexture.create_from_image(load("res://world_dragon/s046/rubbing.res") as Image)
		mat.shader = carved
		mat.set_shader_parameter("scripture",stone_script)
	return mat
