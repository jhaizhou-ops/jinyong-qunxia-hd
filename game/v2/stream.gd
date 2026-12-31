extends Node
const RigDigest=preload("res://v2/rig_digest.gd")
## Exactly one predicted scene. Workers only touch private images, never Nodes.
## Game state, dynamic actors and entrance conditions still bind on actual entry.
const Library = preload("res://v2/library.gd")
const SceneHealth = preload("res://v2/scene_health.gd")
const Surface = preload("res://play/inn/surface.gd")
# Scene scripts reference these two shaders with preload. Keep those
# resources on the main thread, including in standalone streaming tools.
# Both already participate in the normal warm stage.
const SCENE_SHADERS := [preload("res://play/story/metal.gdshader"),preload("res://v2/surfaces/cloud.gdshader")]
const EXPIRE_MS := 45000
const IMAGE_WINDOW := 6
const MODEL_WINDOW := 3

# Retain only immutable colour sheets actually handed to a live view. A
# speculative neighbour cannot evict the village while the player walks.
const ATLAS_LIMIT := 16 * 1024 * 1024
const ATLAS_SLOTS := 48
var _atlas_pool := {}
var _atlas_bytes := 0
var _atlas_candidates := {}
var _atlas_timeout: Timer
var _reuse := OS.get_environment("V2_TILE_CACHE")!="0" and OS.has_feature("v2_iphone")
var atlas_hits := 0
var upload_bytes := 0

func _forget_atlases() -> void:
	_atlas_pool.clear()
	_atlas_bytes=0
	_atlas_candidates.clear()

func _keep_atlases() -> void:
	for key in _atlas_candidates:
		var entry:Array=_atlas_candidates[key]
		if _atlas_pool.has(key):
			_atlas_bytes-=_atlas_pool[key][1]
			_atlas_pool.erase(key)
		while _atlas_bytes+entry[1]>ATLAS_LIMIT or _atlas_pool.size()>=ATLAS_SLOTS:
			var oldest:String=_atlas_pool.keys()[0]
			_atlas_bytes-=_atlas_pool[oldest][1]
			_atlas_pool.erase(oldest)
		_atlas_pool[key]=entry
		_atlas_bytes+=entry[1]
	if not _atlas_pool.is_empty():_atlas_timeout.start(EXPIRE_MS/1000.0)


# A ResourceLoader status transition is not a join. The Metal editor can
# still be writing the verbose completion record when the request is taken.
# Keep ownership of each result through the end of its reader, including on
# replacement and memory warnings. No worker touches a node or a live image.
class ResourceRead:
	var worker:=Thread.new()
	var kind:String
	var local_path:=""
	func start(path:String,type:String) -> bool:
		kind=type
		# The headless dummy renderer stores texture RIDs in an unsynchronized
		# pool. An actor import can race a pending image upload even when
		# model_limit is one. Keep RID construction on the main thread there.
		if DisplayServer.get_name()=="headless" and type!="scene":
			local_path=path
			return true
		return worker.start(_read.bind(path))==OK
	func _read(path:String) -> Resource:
		return ResourceLoader.load(path,"PackedScene" if kind=="scene" else "")
	func take() -> Resource:
		if not local_path.is_empty():return _read(local_path)
		return worker.wait_to_finish() as Resource

class Picture:
	var path: String
	var weight := 0
	var pixels: Image
	var mipmaps: bool
	var slot: String
	var skin: Texture2D
	var worker:=Thread.new()
	var ready:=false
	var expanded:=false

	func start() -> bool:
		return worker.start(read)==OK

	func finish(block:bool) -> bool:
		if ready:return true
		if not block and worker.is_alive():return false
		worker.wait_to_finish()
		ready=true
		return true

	func read() -> void:
		if not pixels:
			pixels=ResourceLoader.load(path,"Image",ResourceLoader.CACHE_MODE_IGNORE) as Image
		if pixels and mipmaps and not pixels.has_mipmaps() and not pixels.is_compressed():
			pixels.generate_mipmaps()
			# Metal expands RGB8 on upload. Do the identical expansion on the
			# private CPU copy after mip generation, preserving all RGB levels.
			if pixels.get_format()==Image.FORMAT_RGB8:
				pixels.convert(Image.FORMAT_RGBA8)
				expanded=true

var goal := ""
var _reserved := ""
var _candidate
var _cast_hint := {}
var _cast_manifest := {}
var cast_paths := []
var _programs := []
var _models := {}
var _reads:Dictionary[String,ResourceRead]={}
var _scene_job:ResourceRead
var _pictures: Array[Picture] = []
var _pending: Array[Picture] = []
var _next := ""
var _scene_request:=""
var _scene_started:=0
var _done := false
var _deadline := 0
var _urgent := false
var peak_step_us := 0
var steps := 0
var phase_costs := []
var shader_costs := {}
var setup_costs:={}
var expanded_skins:=0
var skin_upload_usec:=0
var skin_upload_peak_usec:=0

func _ready() -> void:
	set_process(false)
	if _reuse:
		_atlas_timeout=Timer.new()
		_atlas_timeout.one_shot=true
		_atlas_timeout.timeout.connect(_forget_atlases)
		add_child(_atlas_timeout)

func request(path:String, selected:=false) -> bool:
	if not Library.enabled(path.get_basename()): return false
	if (not selected or _urgent) and not _reserved.is_empty() and path!=_reserved: return false
	RigDigest.prepare()
	if selected: _reserved=path
	_deadline=Time.get_ticks_msec()+EXPIRE_MS
	if goal==path and _next.is_empty() and is_instance_valid(_candidate):
		_next=""
		return true
	if _next!=path:_cast_hint.clear()
	_next=path
	set_process(true)
	return true

func approach(path:String) -> bool:
	_urgent=false
	if not request(path,true): return false
	_urgent=true
	return true

# A save can change who is present between prediction and arrival. Only
# preload the referenced models. The actual cast is still placed by the
# live event layer after the kernel finishes preparing the scene.
func predict_cast(path:String, pictures:Dictionary) -> void:
	if not is_pending(path):return
	_cast_hint=pictures
	if goal==path and _next.is_empty():_queue_cast()

func _queue_cast() -> void:
	if _cast_manifest.is_empty() or _cast_hint.is_empty():return
	for slot in _cast_manifest.placements:
		if slot.get("model")==null or not _cast_manifest.models.has(slot.model):continue
		if not _candidate._is_present(int(_cast_hint.get(int(slot.ev),-1)),slot.hide_pics):continue
		var path:String=_candidate.actor_path(_cast_manifest.models[slot.model])
		if _models.has(path) or _reads.has(path) or _candidate.v2_held.has(path):continue
		if not ResourceLoader.exists(path):continue
		_models[path]="actor"
		cast_paths.append(path)
		_done=false
		set_process(true)

func _notification(what:int) -> void:
	if what==NOTIFICATION_OS_MEMORY_WARNING:
		_forget_atlases()
		cancel()

func unpin() -> void:
	if not _urgent:_reserved=""

func is_prepared(path:String) -> bool:
	return _done and path==goal and _next.is_empty() and is_instance_valid(_candidate)

# The asset queue can finish a few frames before the isolated viewport.
# Keep the transition covered until _ready has no construction left to do.
func can_present(path:String) -> bool:
	return is_prepared(path) and (DisplayServer.get_name()=="headless" or _candidate.v2_phase==4)

func is_pending(path:String) -> bool:
	return _deadline>Time.get_ticks_msec() and (path==_next or (_next.is_empty() and path==goal))

func take(path:String):
	var instance=null
	if is_prepared(path):
		if _reuse:_keep_atlases()
		instance=_candidate
		_candidate=null
	cancel()
	return instance

func cancel() -> void:
	_reserved=""
	_next=""
	_deadline=0
	_cast_hint.clear()
	_urgent=false
	_release()
	set_process(not _scene_request.is_empty() or not _reads.is_empty() or not _pending.is_empty())

func _release() -> void:
	if is_instance_valid(_candidate): _candidate.free()
	_candidate=null
	_atlas_candidates.clear()
	_models.clear()
	_programs.clear()
	_pictures.clear()
	_done=false
	goal=""

func _request_scene(path:String) -> void:
	_release()
	peak_step_us=0
	steps=0
	_cast_manifest.clear()
	cast_paths=[]
	phase_costs.clear()
	shader_costs.clear()
	atlas_hits=0
	upload_bytes=0
	expanded_skins=0
	skin_upload_usec=0
	skin_upload_peak_usec=0
	_scene_started=Time.get_ticks_usec()
	_scene_job=ResourceRead.new()
	if not _scene_job.start(path,"scene"):
		_scene_job=null
		cancel()
		return
	_scene_request=path
	setup_costs={"submit_us":Time.get_ticks_usec()-_scene_started}

func _begin(path:String) -> void:
	goal=path
	var start:=Time.get_ticks_usec()
	var packed=_scene_job.take() as PackedScene
	_scene_job=null
	_scene_request=""
	setup_costs.read_us=start-_scene_started
	setup_costs.collect_us=Time.get_ticks_usec()-start
	if packed==null:
		cancel()
		return
	start=Time.get_ticks_usec()
	_candidate=packed.instantiate()
	setup_costs.instantiate_us=Time.get_ticks_usec()-start
	start=Time.get_ticks_usec()
	if _candidate.data_dir!=path.get_basename() or not Library.enabled(_candidate.data_dir):
		cancel()
		return
	_candidate.v2_active=true
	var dir:String=_candidate.data_dir
	_candidate.data=JSON.parse_string(FileAccess.get_file_as_string(dir+"/scene.json"))
	setup_costs.scene_data_us=Time.get_ticks_usec()-start
	start=Time.get_ticks_usec()
	for pair in _candidate.v2_texture_plan():
		var picture:=Picture.new()
		picture.path=Library.streamed_image(pair[1],_candidate.lite_assets)
		picture.slot=pair[0].id
		picture.mipmaps=pair[0].mips
		if _reuse and _candidate.lite_assets and picture.mipmaps and _atlas_pool.has(picture.path):
			var cached:Array=_atlas_pool[picture.path]
			_candidate.tex[picture.slot]=cached[0]
			_atlas_candidates[picture.path]=cached
			atlas_hits+=1
			continue
		if not _candidate.lite_assets:
			var f:=FileAccess.open(picture.path,FileAccess.READ)
			if f:picture.weight=f.get_length()
		_pictures.append(picture)
	# Full-resolution atlases may be >30 MB. Start the largest jobs early.
	if not _candidate.lite_assets:
		_pictures.sort_custom(func(a,b):return a.weight>b.weight)
	if DisplayServer.get_name()!="headless":
		for shader in Library.scene_programs(dir,_candidate.lite):
			if not ResourceLoader.has_cached(shader):_programs.append(shader)
	setup_costs.texture_plan_us=Time.get_ticks_usec()-start
	start=Time.get_ticks_usec()
	var npc_file:=dir+"/npcs.json"
	var npc=JSON.parse_string(FileAccess.get_file_as_string(npc_file)) if FileAccess.file_exists(npc_file) else null
	# Character resources may themselves need mip generation. Start them
	# before meshes, so skin preparation can overlap the geometry reads.
	for f in _candidate.v2_actor_paths(npc): _models[f]="actor"
	var cast_file:=dir+"/cast.json"
	if FileAccess.file_exists(cast_file):
		_cast_manifest=JSON.parse_string(FileAccess.get_file_as_string(cast_file))
		if _cast_hint.is_empty():
			for event in _candidate.data.get("db",{}).get("events",[]):
				_cast_hint[int(event.id)]=int(event.get("pic",-1))
		_queue_cast()
	for f in _candidate.v2_mesh_paths(): _models[f]="mesh"
	if _candidate.has_method("v2_variant_paths"):
		for f in _candidate.v2_variant_paths(): _models[f]="mesh"
	if _candidate.has_method("v2_prop_paths"):
		for f in _candidate.v2_prop_paths(): _models[f]="mesh"
	setup_costs.resources_us=Time.get_ticks_usec()-start

func _process(_dt:float) -> void:
	var start:=Time.get_ticks_usec()
	var stop:=start+(4000 if _urgent else 1600)
	if not _done or not _next.is_empty() or Time.get_ticks_msec()>=_deadline:
		_step(stop)
	elif _candidate.v2_phase>=4 or DisplayServer.get_name()=="headless":
		return
	if _done and _next.is_empty() and DisplayServer.get_name()!="headless":
		var window:=get_viewport().get_visible_rect().size
		var size:Vector2i=Surface.resolution(window)
		var now:=Time.get_ticks_usec()
		while _candidate.v2_phase<4 and now<stop:
			_candidate.v2_prepare_part(size,window)
			var end:=Time.get_ticks_usec()
			phase_costs.append((end-now)/1000.)
			now=end
	peak_step_us=maxi(peak_step_us,Time.get_ticks_usec()-start)
	steps+=1

func _drain(block:bool) -> bool:
	if not _scene_request.is_empty():
		if not block and _scene_job.worker.is_alive():return false
		_scene_job.take()
		_scene_job=null
		_scene_request=""
	for path in _reads.keys():
		if not block and _reads[path].worker.is_alive():continue
		if _reads[path].worker.is_started():_reads[path].take()
		_reads.erase(path)
	for i in range(_pending.size()-1,-1,-1):
		if _pending[i].finish(block):_pending.remove_at(i)
	return _reads.is_empty() and _pending.is_empty()

func _step(until:int) -> void:
	if _deadline<=Time.get_ticks_msec():
		cancel()
		if _drain(false):set_process(false)
		return
	if not _next.is_empty():
		# Even a tiny .tscn can pull in a new script inheritance chain.
		# Let the loader resolve it before instantiating nodes on this thread.
		if _scene_request!=_next:
			if not _drain(false):return
			_request_scene(_next)
			return
		if _scene_job.worker.is_alive():return
		var planned:=_next
		_next=""
		_begin(planned)
		if not is_instance_valid(_candidate):return
	while Time.get_ticks_usec()<until:
		while _pending.size()<IMAGE_WINDOW and not _pictures.is_empty():
			var picture:Picture=_pictures.pop_front()
			if not picture.start():
				cancel()
				return
			_pending.append(picture)
		# The headless dummy mesh backend has no concurrent RID pool.
		var model_limit:=MODEL_WINDOW if _candidate.lite_assets else 7
		if DisplayServer.get_name()=="headless":model_limit=1
		while _reads.size()<model_limit and not _models.is_empty():
			var path:String=_models.keys()[0]
			var reader:=ResourceRead.new()
			if not reader.start(path,_models[path]):
				cancel()
				return
			_reads[path]=reader
			_models.erase(path)
		# ShaderInclude dependencies retain zero-reference objects when read
		# concurrently on this Godot build. Initialize each short program once,
		# on the main thread, without bundling their first RID cost into a frame.
		if not _programs.is_empty():
			var path:String=_programs.pop_front()
			var bind_at:=Time.get_ticks_usec()
			var program=Library.program(path)
			if not program:
				SceneHealth.report(goal,"shader_load_failed",path)
				cancel()
				return
			program.get_rid()
			shader_costs[path.get_file()]=(Time.get_ticks_usec()-bind_at)/1000.0
			if Time.get_ticks_usec()>=until:return
			continue
		for queued in _pending:
			if not queued.ready:queued.finish(false)
		var ready_index:=-1
		for i in _pending.size():
			if _pending[i].ready:
				ready_index=i
				break
		if ready_index>=0:
			var image:Picture=_pending.pop_at(ready_index)
			if image.pixels==null or image.pixels.is_empty():
				SceneHealth.report(goal,"stream_image_failed",image.path)
				cancel()
				return
			var stamp:=Time.get_ticks_usec()
			var texture:=ImageTexture.create_from_image(image.pixels)
			if texture==null:
				SceneHealth.report(goal,"stream_upload_failed",image.path)
				cancel()
				return
			if image.skin:
				var elapsed:=Time.get_ticks_usec()-stamp
				expanded_skins+=int(image.expanded)
				skin_upload_usec+=elapsed
				skin_upload_peak_usec=maxi(skin_upload_peak_usec,elapsed)
				_candidate._mip_cache[image.skin]=texture
			else:
				_candidate.tex[image.slot]=texture
				var bytes:=image.pixels.get_data_size()
				upload_bytes+=bytes
				if _reuse and _candidate.lite_assets and image.mipmaps and bytes>0 and bytes<=ATLAS_LIMIT:
					_atlas_candidates[image.path]=[texture,bytes]
			continue
		if not _reads.is_empty():
			# A large first mesh must not block already completed actors.
			var path:=""
			for candidate_path in _reads:
				if not _reads[candidate_path].worker.is_alive():
					path=candidate_path
					break
			if path.is_empty():return
			var resource:Resource=_reads[path].take()
			var kind:String=_reads[path].kind
			_reads.erase(path)
			if not resource:
				SceneHealth.report(goal,"stream_"+kind+"_failed",path)
				cancel()
				return
			_candidate.v2_held[path]=resource
			if kind=="actor" and not _skin_textures(resource):
				cancel()
				return
			continue
		if not _pending.is_empty(): return
		if not _candidate.v2_staged:
			var blank:=Image.create(1,1,false,Image.FORMAT_RGBA8)
			_candidate.tex["_black"]=ImageTexture.create_from_image(blank)
		_candidate.v2_staged=true
		_done=true
		return

func _skin_textures(resource:PackedScene) -> bool:
	var actor:=resource.instantiate()
	for body in actor.find_children("*","MeshInstance3D",true,false):
		var mat:=body.mesh.surface_get_material(0) as BaseMaterial3D
		if not mat: continue
		for skin in [mat.albedo_texture,mat.normal_texture]:
			if not skin or skin.has_mipmaps() or _candidate._mip_cache.has(skin):continue
			var pixels:Image=skin.get_image()
			if not pixels:
				push_error("Missing actor image in "+resource.resource_path)
				actor.free()
				return false
			_candidate._mip_cache[skin]=skin
			if pixels.has_mipmaps():continue
			var image:=Picture.new()
			image.pixels=pixels.duplicate()
			image.skin=skin
			image.mipmaps=true
			_pictures.append(image)
	actor.free()
	return true

func _exit_tree() -> void:
	_forget_atlases()
	RigDigest.finish()
	_drain(true)
	_release()
