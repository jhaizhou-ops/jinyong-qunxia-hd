extends RefCounted
## World coordinates are (map Y, map X). The exploration camera can move
## relative to a WAR court, but characters, input and magic stay in WAR space.
static var routes=JSON.parse_string(FileAccess.get_file_as_string("res://combat/places/encounters.json"))
static var places=JSON.parse_string(FileAccess.get_file_as_string("res://combat/places/venues.json"))
var id=-1
var tag=""
var field=0
var direct=false
var center=Vector2.ZERO
var span=Vector2.ZERO
var anchor=Vector2.ZERO
var ratio=1.
var style=0
var tint=Color.WHITE
var trim=Color.WHITE
var air=0
var motif=0
var material_id=0
var strength=1.
var rock=false
var walk=PackedByteArray()
const NEIGHBORS := [-1,1,-64,64]

func configure(battle,number,dragon,context):
	field=number
	var edition="dragon" if dragon else "original"
	id=context if context>=0 else int(routes[edition].get(str(battle.CurrentBattle),-1))
	tag=("d" if dragon else "o")+"%03d"%id
	var recipe=places.get(tag,places.get("o%03d"%id,places.default))
	# Only the actual location gets to select a direct set. Field 24 is
	# used at the Beggar camp and at several unrelated story sites.
	direct={13:77,14:43,19:11,20:33,23:26,24:51,25:83,31:104}.get(field,-1)==id
	# WAR 03 is a single floor; the exploration bedrooms overlap valid deployments.
	if dragon and field==25:direct=id==82
	var lo=Vector2(64,64)
	var hi=Vector2.ZERO
	for i in battle.BRoleAmount:
		var b=battle.Brole[i]
		var at=Vector2(b.Y,b.X)
		lo=lo.min(at)
		hi=hi.max(at)
	center=(lo+hi)*.5
	span=hi-lo
	if battle.BRoleAmount==0:
		center=Vector2(31.5,31.5)
		span=Vector2(16.,16.)
	anchor=Vector2(recipe[0],recipe[1])
	style=int(recipe[3])
	tint=Color(recipe[4])
	trim=Color(recipe[5])
	air=int(recipe[6])
	motif=int(recipe[7])
	material_id=int(recipe[8])
	strength=recipe[9]
	ratio=clampf(recipe[2]*clampf(19./(span.x+span.y+6.),.68,1.44),.54,1.85)
	if id==55 and field==7:
		anchor=Vector2(33.,30.)
		motif=6
	if field==29 and id==28:
		anchor=Vector2(30.,28.)
		style=29
		motif=8
		material_id=4
	if field==32:
		style=32
		motif=0
		material_id=0
	if field==21 and id==25:
		center=Vector2(31.5,29.5)
		ratio=1.
	if direct:
		ratio=1.
		anchor=center
	rock=style in [16,17,18,25,28] or tag=="d082"
	# Use an independent read-only flood, starting at the real deployment.
	# Kernel water, not decoration or scene collision, defines the playing area.
	walk.resize(4096)
	walk.fill(0)
	var todo=PackedInt32Array()
	for i in battle.BRoleAmount:
		var role=battle.Brole[i]
		var k=role.X*64+role.Y
		if k>=0 and k<4096:
			todo.append(k)
			walk[k]=1
	# The first two kernel layers are contiguous 64 × 64 tile/obstacle
	# arrays. Test a wall or water tile only once even at a concave corner.
	var cells:PackedInt32Array=battle.Bfield
	var visited:=walk.duplicate()
	var cursor:=0
	while cursor<todo.size():
		var k:int=todo[cursor]
		cursor+=1
		for step:int in NEIGHBORS:
			var t:=k+step
			if t<0 or t>=4096 or visited[t]!=0 or (absi(step)==1 and t>>6!=k>>6):continue
			visited[t]=1
			if cells[4096+t]>0 or KysBattle._is_water(cells[t]):continue
			walk[t]=1
			todo.append(t)

func project(pt):
	return anchor+(pt-center)*ratio

func bind(mat,site):
	mat.set_shader_parameter("court",Vector4(center.y,center.x,span.y,span.x))
	mat.set_shader_parameter("patina",Vector3(trim.r,trim.g,trim.b))
	mat.set_shader_parameter("motif",motif)
	mat.set_shader_parameter("air_kind",air)
	mat.set_shader_parameter("venue_id",id)
	mat.set_shader_parameter("feature",style)
	mat.set_shader_parameter("grade",Vector3(tint.r,tint.g,tint.b))
	mat.set_shader_parameter("exposure",strength)
	if not site:return
	mat.set_shader_parameter("venue_color",site.color.get_texture())
	mat.set_shader_parameter("venue_depth",site.aux_vp.get_texture())
	mat.set_shader_parameter("landscape",not direct)
	mat.set_shader_parameter("world_info",Vector4(site.NEAR,site.RANGE,site.CAM_DIST,ratio))
	if direct:return
	
	# The flame roundel (material 176) belongs to the second 4x4 paint sheet.
	var sheet="slatePaint" if tag=="o012" and field==3 else "rugPaint"
	var cloth=site.data.uniforms.get(sheet,{}).get("tex","")
	if site.tex.has(cloth):
		mat.set_shader_parameter("weaving",site.tex[cloth])
		mat.set_shader_parameter("has_weave",true)
