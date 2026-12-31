extends RefCounted
## Persist programs and small lookup data. Scene-owned materials, images and nodes can be freed.
const Surface = preload("res://v2/surfaces/bind.gd")
const SMOKE := "res://v2/marshes/smoke.gdshader"
const ROOT := "res://v2/programs/"
const ART := {
	"res://world/s015":"caravan",
	"res://world/s036":"temple_mist",
	"res://world/s052":"river_valley",
	"res://world/s070":"marsh_home",
	"res://world_dragon/s070":"tea_garden",
	"res://world/s014":"gateways",
	"res://world/s021":"marsh_reeds",
	"res://world/s050":"marsh_home",
	"res://world_dragon/s021":"marsh_reeds",
	"res://world/s001":"harbor_road",
	"res://world/s004":"karst",
	"res://world/s008":"harbor_road",
	"res://world/s022":"river_valley",
	"res://world/s032":"harbor_cove",
	"res://world/s040":"harbor_inn",
	"res://world/s044":"river_valley",
	"res://world/s056":"river_inn",
	"res://world/s061":"river_inn",
	"res://world/s062":"river_shrine",
	"res://world/s063":"river_shrine",
	"res://world/s067":"geode",
	"res://world/s075":"southern_isle",
	"res://world/s077":"southern_isle",
	"res://world/s080":"harbor_cove",
	"res://world_dragon/s001":"harbor_road",
	"res://world_dragon/s032":"harbor_cove",
	"res://world_dragon/s061":"river_inn",
	"res://world/s000":"snowyard",
	"res://world/s002":"lodges",
	"res://world/s003":"snowyard",
	"res://world/s006":"lodges",
	"res://world/s009":"tea_garden",
	"res://world/s016":"tea_garden",
	"res://world/s017":"caravan",
	"res://world/s051":"enclave_grove",
	"res://world/s069":"enclave_hall",
	"res://world/s071":"southern_hall",
	"res://world/s073":"southern_isle",
	"res://world/s076":"enclave_hall",
	"res://world/s078":"southern_isle",
	"res://world_dragon/s002":"lodges",
	"res://world_dragon/s003":"snowyard",
	"res://world/s005":"quartz",
	"res://world/s007":"cinnabar",
	"res://world/s010":"icevault",
	"res://world/s013":"crypt_cells",
	"res://world/s018":"crypt_gold",
	"res://world/s041":"grotto",
	"res://world/s042":"crypt_jade",
	"res://world/s065":"grotto",
	"res://world/s066":"quartz",
	"res://world/s072":"icevault",
	"res://world/s074":"cinnabar",
	"res://world/s079":"quartz",
	"res://world/s082":"crypt_cells",
	"res://world/s083":"crypt_gold",
	"res://world_dragon/s005":"quartz",
	"res://world_dragon/s018":"crypt_gold",
	"res://world_dragon/s065":"grotto",
	"res://world_dragon/s074":"cinnabar",
	"res://world_dragon/s079":"quartz",
	"res://world_dragon/s082":"crypt_cells",
	"res://world_dragon/s083":"crypt_cells",
	"res://world_dragon/s084":"cinnabar",
	"res://world_dragon/s085":"icevault",
	"res://world/s011":"summit",
	"res://world/s060":"outpost",
	"res://world_dragon/s017":"caravan",
	"res://world_dragon/s060":"outpost",
	"res://world/s012":"embercourt",
	"res://world/s019":"cedarcourt",
	"res://world/s025":"temple_arena",
	"res://world/s026":"temple_black",
	"res://world/s028":"temple_mist",
	"res://world/s033":"temple_mist",
	"res://world/s038":"hermitage_crag",
	"res://world/s047":"hermitage_court",
	"res://world/s053":"hermitage_bamboo",
	"res://world/s054":"hermitage_court",
	"res://world/s064":"hermitage_crag",
	"res://world/s068":"southern_hall",
	"res://world/s081":"highland_cliff",
	"res://world_dragon/s000":"snowyard",
	"res://world_dragon/s009":"tea_garden",
	"res://world_dragon/s016":"tea_garden",
	"res://world_dragon/s038":"highland_foot",
	"res://world_dragon/s068":"southern_hall",
	"res://world_dragon/s071":"southern_hall",
	"res://world_dragon/s073":"southern_isle",
	"res://world_dragon/s077":"southern_isle",
	"res://world_dragon/s078":"southern_isle",
	"res://world_dragon/s080":"highland_cliff",
	"res://world_dragon/s081":"highland_cliff",
	"res://world_dragon/s093":"highland_foot",
	"res://world_dragon/s099":"highland_foot",
	"res://world_dragon/s100":"highland_foot",
	"res://world_dragon/s008":"province_city",
	"res://world_dragon/s012":"province_city",
	"res://world_dragon/s025":"province_city",
	"res://world_dragon/s028":"province_city",
	"res://world_dragon/s040":"province_city",
	"res://world_dragon/s047":"province_manor",
	"res://world_dragon/s052":"province_manor",
	"res://world_dragon/s054":"province_manor",
	"res://world_dragon/s057":"province_city",
	"res://world_dragon/s059":"province_manor",
	"res://world_dragon/s069":"province_city",
	"res://world_dragon/s092":"province_manor",
	"res://world_dragon/s094":"province_manor",
	"res://world_dragon/s095":"province_city",
	"res://world_dragon/s097":"province_isle",
	"res://world_dragon/s098":"province_isle",
	"res://world_dragon/s102":"province_manor",
	"res://world_dragon/s103":"province_city",
	"res://world_dragon/s104":"province_isle",
	"res://world_dragon/s105":"province_manor",
	"res://world/s037":"marsh",
	"res://world/s048":"iron",
	"res://world/s049":"marsh",
	"res://world/s055":"manor",
	"res://world/s059":"manor",
	"res://world/s029":"kongtong",
	"res://world/s039":"snow",
	"res://world/s043":"kongtong",
	"res://world/s045":"orchid",
	"res://world/s020":"valley",
	"res://world/s023":"cottages",
	"res://world/s024":"cottages",
	"res://world/s027":"snow",
	"res://world/s030":"cottages",
	"res://world/s031":"ridge",
	"res://world/s034":"kongtong",
	"res://world/s035":"herbs",
	"res://world/s046":"cave",
	"res://world/s057":"huashan",
	"res://world/s058":"hall",
	"res://world_dragon/s075":"peach"
}
# Keys are playable entrances. Values supply only surface programs and
# original art, never a save, camera, actor list, collision or quest state.
const SHARED := {
	"res://world_dragon/s014":"res://world/s014",
	"res://world_dragon/s046":"res://world/s046",
	"res://world_dragon/s050":"res://world/s050",
	"res://world_dragon/s088":"res://world/s014",
	"res://world_dragon/s089":"res://world/s014",
	"res://world_dragon/s004":"res://world/s004",
	"res://world_dragon/s022":"res://world/s022",
	"res://world_dragon/s044":"res://world/s044",
	"res://world_dragon/s056":"res://world/s056",
	"res://world_dragon/s062":"res://world/s062",
	"res://world_dragon/s063":"res://world/s063",
	"res://world_dragon/s067":"res://world/s067",
	"res://world_dragon/s090":"res://world/s067",
	"res://world_dragon/s091":"res://world/s067",
	"res://world_dragon/s006":"res://world/s006",
	"res://world_dragon/s051":"res://world/s051",
	"res://world_dragon/s076":"res://world/s076",
	"res://world_dragon/s007":"res://world/s007",
	"res://world_dragon/s010":"res://world/s010",
	"res://world_dragon/s013":"res://world/s013",
	"res://world_dragon/s041":"res://world/s041",
	"res://world_dragon/s042":"res://world/s042",
	"res://world_dragon/s066":"res://world/s066",
	"res://world_dragon/s072":"res://world/s072",
	"res://world_dragon/s101":"res://world/s065",
	"res://world_dragon/s011":"res://world/s011",
	"res://world_dragon/s019":"res://world/s019",
	"res://world_dragon/s026":"res://world/s026",
	"res://world_dragon/s033":"res://world/s033",
	"res://world_dragon/s053":"res://world/s053",
	"res://world_dragon/s037":"res://world/s037",
	"res://world_dragon/s048":"res://world/s048",
	"res://world_dragon/s049":"res://world/s049",
	"res://world_dragon/s055":"res://world/s055",
	"res://world_dragon/s064":"res://world/s059",
	"res://world_dragon/s096":"res://world/s037",
	"res://world_dragon/s029":"res://world/s029",
	"res://world_dragon/s039":"res://world/s039",
	"res://world_dragon/s043":"res://world/s043",
	"res://world_dragon/s045":"res://world/s045",
	"res://world_dragon/s030":"res://world/s030",
	"res://world_dragon/s034":"res://world/s034",
	"res://world_dragon/s035":"res://world/s035",
	"res://world_dragon/s023":"res://world/s023",
	"res://world_dragon/s024":"res://world/s024",
	"res://world_dragon/s015":"res://world/s015",
	"res://world_dragon/s020":"res://world/s020",
	"res://world_dragon/s027":"res://world/s027",
	"res://world_dragon/s031":"res://world/s031",
	"res://world_dragon/s036":"res://world/s036",
	"res://world_dragon/s058":"res://world/s058",
	"res://world_dragon/s086":"res://world/s015",
	"res://world_dragon/s087":"res://world/s015"
}

static func art_for(source:String) -> String:
	return SHARED.get(source,source)

const COMMON := "res://world/common/"
static var programs := {}
static var layouts := {}
static var maps := {}
static var _lookup_textures:={}

const RAW := "res://v2/full/"

# Only content-addressed original store assets are eligible. The development
# cache never replaces authored files or changes hardware-compressed textures.
static func raw_path(source:String) -> String:
	if source.begins_with("res://world/texstore/"):return RAW+"o_"+source.get_file()
	if source.begins_with("res://world_dragon/texstore/"):return RAW+"d_"+source.get_file()
	return ""

static func streamed_image(source:String,lite_assets:bool) -> String:
	if lite_assets or OS.get_environment("V2_DISABLE_RAW")=="1":return source
	var expanded:=raw_path(source)
	if not expanded.is_empty() and FileAccess.file_exists(expanded):
		if FileAccess.get_modified_time(expanded)>=FileAccess.get_modified_time(source):
			return expanded
	return source

static func enabled(source: String) -> bool:
	return OS.get_environment("V2_DISABLE") != "1" and Surface.PROFILES.has(art_for(source))

# Edition-specific merged sheets preserve other occupants of the atlas.
# These are per-instance parameters. The source scene JSON stays immutable.
static func province(source:String) -> bool:
	return str(ART.get(source,"")).begins_with("province_")

# The installed manifest is derived from checked scene and mesh inputs.
# A local scene can use a shared program while retaining its own texture IDs.
static var _slopes:Dictionary={}
static func slope_data() -> Dictionary:
	if _slopes.is_empty():
		_slopes=JSON.parse_string(FileAccess.get_file_as_string(Surface.BASE+"slopes.json"))
	return _slopes

static var _courts:Dictionary={}
static func court_data() -> Dictionary:
	if _courts.is_empty():
		for name in ["courts","frontier","depths","lodges","waters","specials"]:
			var batch:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(Surface.BASE+name+".json"))
			for key in ["textures","meshes","uniforms","uniform_vectors","unused","alias_textures"]:
				if not _courts.has(key):_courts[key]={}
				for source in batch.get(key,{}):
					assert(not _courts[key].has(source))
					_courts[key][source]=batch[key][source]
	return _courts

static func native_store(source:String) -> bool:
	if source=="res://world_dragon/s070":return false
	if court_data().textures.has(source) and source.begins_with("res://world_dragon/"):return true
	return province(source) or source=="res://world_dragon/s075" or slope_data().textures.has(source)

static func configure(source:String, uniforms:Dictionary) -> void:
	var origin:=art_for(source)
	var courts:=court_data()
	var routes:Dictionary=courts.uniforms.get(origin,slope_data().uniforms.get(source,{}))
	var vectors:Dictionary=courts.uniform_vectors.get(origin,{})
	for key in vectors:uniforms[key]={"v4":vectors[key]}
	for key in routes:uniforms[key]={"tex":routes[key]}
	if source=="res://world_dragon/s046":uniforms.engraved=true
	if ART.get(source)=="highland_foot":
		uniforms.fogEdge={"v4":[34.,34.,13.,30.]}
		uniforms.foothill={"v4":[6.,6.,.74,.24]}
	if province(source):
		uniforms.rugPaint={"tex":"ink12"}
		uniforms.brocadePaint=uniforms.atlas1
		return
	if source=="res://world_dragon/s075":
		uniforms.rugPaint=uniforms.islePaint
		uniforms.brocadePaint=uniforms.atlas1
		uniforms.fogEdge={"v4":[29.,29.,19.,33.]}

# The keys are the exact mesh paths supplied by each scene, including the
# distinct Dragon 049 replacement. The cached copies only carry material edits.
const MESH_COPIES := {
	"res://world_dragon/s075/mesh/land.res":"peach_land",
	"res://world/s048/mesh/g0.res":"gate48_original",
	"res://world/s048/mesh_mobile/g0.res":"gate48_original_lite",
	"res://world/s049/mesh/static84.res":"gate49_original",
	"res://world/s049/mesh_mobile/static84.res":"gate49_original_lite",
	"res://world_dragon/s049/g0.res":"gate49_dragon",
	"res://world/s049/mesh/g2.res":"gate49_crowns",
	"res://world/s049/mesh_mobile/g2.res":"gate49_crowns_lite",
	"res://world/s049/mesh/g7.res":"gate49_event_original",
	"res://world/s049/mesh_mobile/g7.res":"gate49_event_original_lite",
}

static func mesh_copy(path:String) -> String:
	var remapped:String=court_data().meshes.get(path,slope_data().meshes.get(path,""))
	if remapped.is_empty():remapped=MESH_COPIES.get(path,"")
	if remapped.is_empty():return path
	var full:=Surface.BASE+remapped+".res"
	# Split v1.0.0 packs can contain only the compact twin of a Dragon mesh.
	# Keep the authored full mesh when present; never borrow a different scene.
	if path.begins_with("res://world_dragon/") and not ResourceLoader.exists(full):
		var compact:=Surface.BASE+remapped+"_lite.res"
		if ResourceLoader.exists(compact):return compact
	return full

static func wudang_mesh(source:String, geo:String, compact:bool) -> String:
	if geo=="g2":return Surface.BASE+"peak43_g2"+("_lite" if compact else "")+".res"
	if source=="res://world_dragon/s043":return Surface.BASE+"peak43_g0_dragon.res"
	return Surface.BASE+"peak43_g0_original"+("_lite" if compact else "")+".res"

# The mineral atlas uses one new texture ID. It must be visible to the
# stream before configure() runs, as well as on direct scene construction.
static func append_atlas(plan:Array,source:String,light:bool) -> void:
	var stem:String=court_data().textures.get(art_for(source),{}).get("cavernPaint","")
	if not stem.is_empty():
		plan.append([{"id":"cavernPaint","mips":true},Surface.BASE+stem+("_lite.res" if light else ".res")])

static func texture_path(source: String, uniforms: Dictionary, id: String, original: String, light: bool) -> String:
	var original_scene:=art_for(source)
	var atlas: String = ART.get(original_scene, "")
	if atlas.is_empty(): return original
	if court_data().textures.has(original_scene):
		var catalog:=court_data()
		if id in catalog.unused.get(original_scene,[]):return ""
		var target:String=catalog.alias_textures.get(source,{}).get(id,catalog.textures[original_scene].get(id,""))
		return original if target.is_empty() else Surface.BASE+target+("_lite.res" if light else ".res")
	if slope_data().textures.has(source):
		var copy:String=slope_data().textures[source].get(id,"")
		if copy.is_empty():return original
		return Surface.BASE+copy+("_lite.res" if light else ".res")
	if province(source):
		if id==uniforms.atlas1.tex:
			return Surface.BASE+atlas+("_lite.res" if light else ".res")
		return original
	if original_scene in ["res://world/s048","res://world/s049"]:
		for channel in ["atlas0","atlas1","inlay"]:
			if id==uniforms[channel].tex:
				return Surface.BASE+"gate"+original_scene.right(2)+"_"+channel+("_lite.res" if light else ".res")
	if original_scene in ["res://world/s055","res://world/s059"] and id==uniforms.meadowMap.tex:
		return Surface.BASE+"gate"+original_scene.right(2)+"_meadowMap"+("_lite.res" if light else ".res")
	if original_scene in ["res://world/s049","res://world/s059"] and id==uniforms.contacts.tex:
		return Surface.BASE+"loam_"+atlas+("_lite.res" if light else ".res")
	if original_scene in ["res://world/s039","res://world/s043"] and id in [uniforms.atlas0.tex,uniforms.atlas1.tex]:
		var crown_slot:="atlas0" if id==uniforms.atlas0.tex else "atlas1"
		return Surface.BASE+"peak"+original_scene.right(2)+"_"+crown_slot+("_lite.res" if light else ".res")
	if original_scene=="res://world/s045" and id==uniforms.contacts.tex:
		return Surface.BASE+"loam_orchid"+("_lite.res" if light else ".res")
	if original_scene=="res://world/s035" and id==uniforms.inlay.tex:
		return Surface.BASE+"herbs_inlay"+("_lite.res" if light else ".res")
	if original_scene=="res://world/s030" and id==uniforms.contacts.tex:
		return Surface.BASE+"loam_garden"+("_lite.res" if light else ".res")
	if original_scene=="res://world/s024" and id==uniforms.contacts.tex:
		var edition:="world_dragon" if source.begins_with("res://world_dragon/") else "world"
		return Surface.BASE+"loam_"+edition+("_lite.res" if light else ".res")
	if atlas=="peach":
		if id in ["t4","t5","t8"]:
			return Surface.BASE+"peach_"+id+("_lite.res" if light else ".res")
		return original
	var cave := atlas=="cave"
	var slot := "soil" if cave else ("slatePaint" if atlas in ["valley","cottages","kongtong","herbs","orchid","marsh","iron"] else "brocadePaint")
	if uniforms[slot].tex==id:
		return Surface.BASE + atlas + ("_lite.res" if light else ".res")
	if cave and id in [uniforms.cliff.tex,uniforms.drip.tex,uniforms.moss.tex]:
		return ""
	return original

# Resolve the actual programs for this edition and quality before any
# ShaderMaterial binds. The stream budgets first RID creation separately.
static func scene_programs(source:String,lite:bool) -> Array:
	source=art_for(source)
	var paths:Dictionary={}
	if source=="res://world_dragon/s012":paths[Surface.BASE+"cloud.gdshader"]=true
	if source=="res://world/s050":paths[SMOKE]=true
	if province(source):source="res://world_dragon/s070"
	for stem in Surface.PATHS.values():paths[Surface.BASE+stem+".gdshader"]=true
	paths[Surface.color_path(15)]=true
	paths[Surface.color_path(1028)]=true
	for name in ["basic_aux","basic_main","points_main","mask","sun_basic","downsample"]:
		paths[COMMON+name+".gdshader"]=true
	var edition:="dragon/" if source.begins_with("res://world_dragon/") else "orig/"
	var prefix:=edition+source.get_file()+"#"
	for family in ["air","custom","hero3d","hero3d_shadow","lens","visibility"]:
		var kind:String=family+("_lite" if lite else "")
		if not layouts.has(kind):
			layouts[kind]=JSON.parse_string(FileAccess.get_file_as_string(ROOT+kind+".json"))
		for key in layouts[kind]:
			if key.begins_with(prefix):
				paths[ROOT+kind+"_g%d.gdshader"%int(layouts[kind][key].g)]=true
	return paths.keys()

static func program(path: String) -> Shader:
	if not programs.has(path):
		var shader := load(path) as Shader
		if not shader: return null
		programs[path]=shader
	return programs[path]

static func bind(m: ShaderMaterial, shader: String, data_dir: String, lite: bool) -> bool:
	data_dir=art_for(data_dir)
	if data_dir=="res://world/s050" and shader in ["custom6_main","custom6_aux"]:
		m.shader=program(SMOKE)
		m.set_shader_parameter("depth_only",shader=="custom6_aux")
		return m.shader!=null
	if Surface.PATHS.has(shader):
		return Surface.apply(m,shader,data_dir,lite)
	if shader in ["basic_aux","basic_main","points_main","mask","sun_basic"]:
		m.shader=program(COMMON+shader+".gdshader")
		return true
	if province(data_dir):data_dir="res://world_dragon/s070"
	var kind:=shader
	var slot:=shader
	if shader in ["hero3d_main","hero3d_aux"]:
		kind="hero3d"
		slot=shader.trim_prefix("hero3d_")
	elif shader.begins_with("custom"):
		kind="custom"
		slot="c"+shader.trim_prefix("custom").replace("_","")
	kind += "_lite" if lite else ""
	if not layouts.has(kind):
		var path:=ROOT+kind+".json"
		if not FileAccess.file_exists(path): return false
		layouts[kind]=JSON.parse_string(FileAccess.get_file_as_string(path))
	var edition:="dragon/" if data_dir.begins_with("res://world_dragon/") else "orig/"
	var key:=edition+data_dir.get_file()+"#"+slot
	var spec:Dictionary=layouts[kind].get(key,{})
	if spec.is_empty(): return false
	m.shader=program(ROOT+kind+"_g%d.gdshader"%int(spec.g))
	if m.shader==null: return false
	# These dedicated passes use no remapped ground textures or lookup tables.
	if shader=="hero3d_shadow":return true
	m.set_shader_parameter("_gb",PackedInt32Array(spec.gb))
	if shader in ["hero3d_main","hero3d_aux"]:return true
	if shader=="lens":
		for name in spec.uniform_defaults:
			m.set_shader_parameter(name,_value(str(spec.uniform_defaults[name])))
		return true
	# Branch bits, defaults and aliases are local to the material. Only the
	# immutable lookup texture pair can be reused across otherwise different slots.
	var empty:bool=spec.sites==0 and spec.kmap.is_empty() and spec.get("kcn",0)==0
	var cache_key:="empty" if empty else kind+"|"+key
	if not maps.has(cache_key):
		var h:=maxi(1,int(spec.sites))
		var values:=PackedFloat32Array()
		values.resize(512*h)
		values.fill(-1.)
		for r in spec.kmap:
			for k in range(int(r[1]),int(r[2])+1):
				values[int(r[0])*512+k]=float(r[3])
		var textures:={"_kmap":_table(512,h,values)}
		if int(spec.get("kcn",0))>0:
			var rows:=ceili(float(spec.kcn)/1024.)
			var constants:=PackedFloat32Array()
			constants.resize(1024*rows)
			for e in spec.kc:
				constants[int(e[0])]=float(e[1])
			textures["_kc"]=_table(1024,rows,constants)
		maps[cache_key]=textures
	for name in maps[cache_key]:
		m.set_shader_parameter(name,maps[cache_key][name])
	var alias:Dictionary=spec.get("uniform_alias",{})
	for name in spec.uniform_defaults:
		m.set_shader_parameter(alias.get(name,name),_value(str(spec.uniform_defaults[name])))
	if not alias.is_empty(): m.set_meta("ua",alias)
	return true

static func _table(width:int,height:int,values:PackedFloat32Array) -> ImageTexture:
	# Include shape and compare all bytes. Neither an approximate signature
	# nor the shader family alone determines the constant table.
	var bytes:=values.to_byte_array()
	var key:=[width,height,bytes]
	if not _lookup_textures.has(key):
		var image:=Image.create_from_data(width,height,false,Image.FORMAT_RF,bytes)
		_lookup_textures[key]=ImageTexture.create_from_image(image)
	return _lookup_textures[key]

static func _value(s:String):
	s=s.strip_edges()
	var found:=RegEx.create_from_string("^(vec[234])\\((.*)\\)$").search(s)
	if not found: return str_to_var(s)
	var a:=Array(found.get_string(2).split(",")).map(func(x): return float(x))
	while a.size()<int(found.get_string(1).right(1)): a.append(a[0])
	match found.get_string(1):
		"vec2": return Vector2(a[0],a[1])
		"vec3": return Vector3(a[0],a[1],a[2])
		_: return Vector4(a[0],a[1],a[2],a[3])
