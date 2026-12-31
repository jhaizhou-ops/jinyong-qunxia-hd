extends ColorRect
## Render the DOS terrain and obstacle layers directly on the projected combat grid.
const SHADER=preload("res://combat/arena.gdshader")
const ART=["turf","earth","paving","slate","snow","ice","rug","rock","cliff","tuft","rush"]
static var tiles={}
const ARRAY_NAMES=["turf","earth","snow","ice","rug","rock","cliff"]
var light=ShaderMaterial.new()
var bright=false
const Landmark=preload("res://combat/landmark.gd")
var venue=preload("res://combat/places/venue.gd").new()
var context=-1
var locality
var site
var source
var props


func _init():
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	size=Vector2(1280,720)
	light.shader=SHADER
	material=light
	z_index=-2
	light.set_shader_parameter("pitch",170.)

static func build_tiles(images:Array[Image]):
	if tiles.is_empty():
		var layers:Array[Image]=[]
		for name in ARRAY_NAMES:
			var im=images[ART.find(name)]
			if im.get_format()!=Image.FORMAT_RGBA8:im.convert(Image.FORMAT_RGBA8)
			if not im.has_mipmaps():im.generate_mipmaps()
			layers.append(im)
		var array=Texture2DArray.new()
		var result=array.create_from_images(layers)
		assert(result==OK)
		tiles["terrain"]=array
		for i in ART.size():
			if not ART[i] in ARRAY_NAMES:tiles[ART[i]]=ImageTexture.create_from_image(images[i])

func terrain_textures():
	if tiles.is_empty():
		build_tiles(preload("res://combat/release/terrain.gd").new().load_set(ART,true))
	for kind in tiles:
		light.set_shader_parameter(kind,tiles[kind])

func surface(tile,field):
	if KysBattle._is_water(tile):return 6
	if venue.id>=0 and not venue.direct:
		if venue.material_id!=0 or venue.style==32:return venue.material_id
		if tile>=786 and tile<=942:return 1
		return 0
	if tile>0:
		if field in [3,5,6,7,8,10,14,15,29] and tile in [64,70,144,152,1182,1390]:return 4 if field in [3,6,7,10,14,15,29] else 2
		if field==28:return 5
	if tile==0:return 1 if field==0 else (5 if field in [16,17,18,25] else 0)
	if tile>=786 and tile<=942:return 1
	if tile>=1156 and tile<=1174:return 3
	if tile==1030:return 2
	if tile>=1132 and tile<=1190:return 4
	if tile>=1366 and tile<=1398:return 5
	return 0

func configure(battle,field,dragon=false):
	if is_instance_valid(source) and source.get("data_dir"):context=battle.save.CurScene
	venue.configure(battle,field,dragon,context)
	var place=venue.id
	light.set_shader_parameter("arena_id",int(field))
	var folder=("res://world_dragon/s%03d" if dragon else "res://world/s%03d")%place
	if place>=0 and FileAccess.file_exists(folder+"/scene.json") and FileAccess.file_exists(folder+"/view.json"):
		site=Landmark.new()
		site.venue=venue
		if not site.bind_assets(folder):
			site.free()
			site=null
	if site:
		if is_instance_valid(source) and source.get("data_dir")==folder and source.get("lite_assets")==site.lite_assets and source.get("v2_active")==true:
			site.tex=source.tex.duplicate()
		add_child(site)
		site.height=site.ground(venue.anchor.x,venue.anchor.y)
		if venue.direct:
			site.height=0.
			for i in battle.BRoleAmount:
				var b=battle.Brole[i]
				site.height+=site.ground(b.Y,b.X)
			site.height/=maxi(1,battle.BRoleAmount)
		site.frame_fighters(battle)
		print("VENUE ",field," -> ",folder," direct ",venue.direct," center ",venue.center," eye ",venue.anchor," scale ",venue.ratio)
		if venue.direct:
			light.set_shader_parameter("scenery",site.color.get_texture())
			light.set_shader_parameter("in_scene",true)
			venue.bind(light,site)
			return
	if not site:
		locality=preload("res://combat/release/locality.gd").new()
		locality.resolve(field,battle,dragon,source)
	terrain_textures()
	var coverage=venue.walk
	if site and not venue.rock and venue.style!=26:
		coverage=floor_support(venue.walk,battle)
	props=preload("res://combat/field_set.gd").new()
	add_child(props)
	venue.bind(light,site)
	if site:
		props.edge_map=shoreline(coverage)
		light.set_shader_parameter("fringe",props.edge_map)
		if venue.style in [16,17,18,28]:
			var atlas=site.data.uniforms.get("atlas0",{}).get("tex","")
			if site.tex.has(atlas) and venue.id!=83:
				light.set_shader_parameter("cave_atlas",site.tex[atlas])
				light.set_shader_parameter("has_cave_atlas",true)
				props.cave_atlas=site.tex[atlas]
	props.build(battle,field,venue)
	light.set_shader_parameter("scenery",props.get_texture())
	light.set_shader_parameter("cast_map",props.shade.get_texture())
	var raster=Image.create(64,64,false,Image.FORMAT_RGBA8)
	var count=0
	for x in 64:
		for y in 64:
			var tile=battle.bf(0,x,y)
			var k=surface(tile,field)
			var wall=battle.bf(1,x,y)>0
			var dirt=tile==64 or tile==144 or (tile<64 and tile>0 and tile%4==0)
			raster.set_pixel(x,y,Color8(k,255 if wall else 0,255 if dirt else 0,255*coverage[x*64+y]))
			if k==1:count+=1
	var text=ImageTexture.create_from_image(raster)
	light.set_shader_parameter("cells",text)
	light.set_shader_parameter("blended",text)
	bright=count>1024
	light.set_shader_parameter("light_ground",1. if bright else 0.)

func illuminate(player,step,clock,focus,lamp,color,power,dim):
	var fit=maxf(size.x/1280.,size.y/720.)
	var base=Vector2(640,360)+(player.position-size*.5)/fit
	var pitch=step*player.scale.x/fit
	if props:props.follow(base,pitch,clock)
	if site:
		site.follow(base,pitch,clock)
		if site.unveil:
			site.unveil.track(player,step,base,pitch,dim)
	light.set_shader_parameter("extent",size)
	light.set_shader_parameter("origin",player.position)
	light.set_shader_parameter("pitch",maxf(step*player.scale.x,.01))
	light.set_shader_parameter("tick",clock)
	light.set_shader_parameter("focus",focus)
	light.set_shader_parameter("lamp",lamp)
	light.set_shader_parameter("hue",Vector3(color.r,color.g,color.b))
	light.set_shader_parameter("power",power)
	light.set_shader_parameter("dim",dim)

# Positive distance on the playable side, negative on the scenery side.
# Derived only once from the flood above. The walk mask itself stays intact.
static func shoreline(walk:PackedByteArray) -> ImageTexture:
	var dist=PackedFloat32Array()
	dist.resize(4096)
	dist.fill(6.)
	for i in 4096:
		if (i%64!=0 and walk[i-1]!=walk[i]) or (i%64<63 and walk[i+1]!=walk[i]) or (i>=64 and walk[i-64]!=walk[i]) or (i<4032 and walk[i+64]!=walk[i]):
			dist[i]=.5
	for step in [1,-1]:
		for n in 4096:
			var i=n if step==1 else 4095-n
			var prev=i-64*step
			var side=i%64>0 if step==1 else i%64<63
			if side:dist[i]=minf(dist[i],dist[i-step]+1.)
			if prev<0 or prev>=4096:continue
			dist[i]=minf(dist[i],dist[prev]+1.)
			if side:dist[i]=minf(dist[i],dist[prev-step]+1.4142)
			if not (i%64==63 if step==1 else i%64==0):
				dist[i]=minf(dist[i],dist[prev+step]+1.4142)
	var pixels=PackedByteArray()
	pixels.resize(4096)
	for i in 4096:
		pixels[(i%64)*64+(i>>6)]=roundi(127.5+dist[i]*(21. if walk[i] else -21.))
	return ImageTexture.create_from_image(Image.create_from_data(64,64,false,Image.FORMAT_R8,pixels))

# A planter surrounded by walkable cells still needs a floor under it.
# Ignore the outside component and water. This copy is only for compositing.
static func floor_support(walk:PackedByteArray,battle) -> PackedByteArray:
	var result=walk.duplicate()
	var visited=walk.duplicate()
	for start in 4096:
		if visited[start]:continue
		var region=PackedInt32Array([start])
		visited[start]=1
		var cursor=0
		var enclosed=true
		while cursor<region.size():
			var i=region[cursor]
			cursor+=1
			if i<64 or i>=4032 or i%64==0 or i%64==63:enclosed=false
			if enclosed and KysBattle._is_water(battle.bf(0,i>>6,i%64)):enclosed=false
			for step in [-1,1,-64,64]:
				var j=i+step
				if j<0 or j>=4096 or visited[j] or (absi(step)==1 and j>>6!=i>>6):continue
				visited[j]=1
				region.append(j)
		if enclosed and region.size()<=64:
			for i in region:result[i]=1
	return result
