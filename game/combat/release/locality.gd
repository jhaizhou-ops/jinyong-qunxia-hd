extends RefCounted
## A generic WAR map is a combat space in its own right. Borrow the light
## and materials, but never replace its passability layer with a story map.
const ORIGIN={0:39,1:50,2:24,3:12,4:48,5:58,6:55,7:55,8:28,10:29,11:75,13:77,14:43,15:8,16:67,17:46,19:11,20:33,21:25,22:36,23:26,24:51,25:83,26:4,27:17,28:90,29:28,31:104,32:105}
const LIGHT_KEYS=["lightDir","morningsky","morningkey","morningbounce"]
var uniforms={}
var material_map
var place=-1
var grade=Color.WHITE
var wind=Vector2.ZERO
var feature=0

func resolve(field,battle,dragon,source):
	place=ORIGIN.get(field,-1)
	var n=battle.CurrentBattle
	if dragon and field==3:place=11
	if dragon and field==14 and n!=22:place=54 if n<=196 else 40
	if dragon and field==25:place=82
	if field==21:
		if n in [23,24]:place=31
		elif n<40:place=27
		elif dragon and n==91:place=15
	if field==24 and n in [91,92,93]:place=8 if n!=93 else 63
	var actual=source.get("data") if is_instance_valid(source) else null
	var env={}
	if actual is Dictionary and actual.has("uniforms"):
		place=battle.save.CurScene
		env=actual.uniforms
		var art=source.get("tex")
		if art is Dictionary and env.has("slatePaint"):material_map=art.get(env.slatePaint.tex)
	else:
		var folder=("res://world_dragon/s%03d/" if dragon else "res://world/s%03d/")%place
		if FileAccess.file_exists(folder+"scene.json"):
			var record=JSON.parse_string(FileAccess.get_file_as_string(folder+"scene.json"))
			if record:env=record.get("uniforms",{})
	for k in LIGHT_KEYS:
		if env.has(k):uniforms[k]=env[k]
	if uniforms.size()<4:uniforms.clear()
	feature=field
	match field:
		0:grade=Color("daeafa")
		1:grade=Color("d5eced")
		2:grade=Color("f8ebd6")
		3:grade=Color("ffc894")
		4:grade=Color("ffd19c")
		5:grade=Color("e6ecde")
		6,7:grade=Color("c2d8e2")
		8:grade=Color("ffe5b9")
		10:grade=Color("bbdddf")
		11:grade=Color("ffdcda")
		14:grade=Color("ffeece")
		15:grade=Color("e1ba99")
		16:grade=Color("b9e6ff")
		17:grade=Color("c2c5dd")
		20:grade=Color("c1d6ec")
		21:grade=Color("ffe0ae") if place==27 else Color("e0eeff") if place==31 else Color("f6e5c6")
		22:grade=Color("afdccc")
		24:grade=Color("e6d0ac")
		25:grade=Color("b2cada")
		26:grade=Color("cfecde")
		27:grade=Color("ffe4b4")
		28:grade=Color("ffa972")
		29:grade=Color("e3b181")
		32:grade=Color("c9efc1")
	if place in [15,86,87]:feature=27
	if place==75:feature=11

func bind(mat):
	mat.set_shader_parameter("grade",Vector3(grade.r,grade.g,grade.b))
	mat.set_shader_parameter("feature",feature)
	if material_map:mat.set_shader_parameter("slate",material_map)
