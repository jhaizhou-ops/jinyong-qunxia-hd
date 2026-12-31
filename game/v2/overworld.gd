extends Node
const RigDigest=preload("res://v2/rig_digest.gd")
## Keep just the active edition's renderer. Routes, quest state, menus, the lens
## and current input belong to the live Road instance, never to this cache.
const WorldView = preload("res://play/travel/relief/world_view.gd")
const TravelBank = preload("res://play/travel/relief/bank.gd")
# Hold resources only. Both viewports instantiate their own character.
const TRAVELLER_ASSETS := [
	"res://play/guren/panda.scn",
	"res://world/actors/xiaoxiami_v16.glb",
	"res://world/actors/xiaoxiami_v16_hair_shell.webp",
	"res://world/actors/xiaoxiami_v16_alb2k_ao.webp",
]
const WORLD_PROGRAMS := [
	"earth","sea","landmark","grove","solid","crests","frontier","breakers","junk","vapour","lens"
]
var travel_swatches: Array[StandardMaterial3D] = []
var _prepare_view := false
var prime_view := false
var _prime_pending := false
var _prime_region:=Rect2()
var _returning := false
var _program_index := 0
var _arrival:=Rect2()
var _art:={}
var _readers:={}
var _images:={}
var _retired:Array[Thread]=[]
var _print_bank
var _early_calls:=0
var view_costs := {}
var guest=preload("res://v2/guest.gd").new()
var _loading := []
var _assets := {}
var _bank
var _task := -1
var _reading_bank
var _wanted := -1
var upload_peak_usec := 0
var upload_frames := 0
var camera_view
var _owner_id := 0
var builds := 0
var reuses := 0

func _ready() -> void:
	add_child(guest)
	set_process(false)

# Only immutable CPU data is decoded on a worker. Wait for a superseded
# edition to finish before starting another job, including on rapid toggles.
func prepare(dragon:bool) -> void:
	RigDigest.prepare()
	_wanted=int(dragon)
	for path in TRAVELLER_ASSETS:
		if not _assets.has(path) and not path in _loading:
			if ResourceLoader.load_threaded_request(path)==OK:
				_loading.append(path)
				set_process(true)
	if _task>=0:
		if _reading_bank.dragon!=dragon:_abandon_read()
		return
	if _bank!=null and _bank.dragon==dragon: return
	if _print_bank!=null:_clear_prints()
	_bank=TravelBank.new(dragon)
	_reading_bank=_bank
	_task=WorkerThreadPool.add_task(_reading_bank.read,false,"Travel data")
	upload_peak_usec=0
	upload_frames=0
	set_process(true)

func _abandon_read() -> void:
	if _reading_bank==null:return
	_reading_bank.cancel_read()
	if _bank==_reading_bank:_bank=null

func _join() -> void:
	if _task<0: return
	WorkerThreadPool.wait_for_task_completion(_task)
	_task=-1
	_reading_bank=null

func _collect(finishing:=false) -> void:
	for i in range(_loading.size()-1,-1,-1):
		var path=_loading[i]
		if not finishing and ResourceLoader.load_threaded_get_status(path)==ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			continue
		var resource=ResourceLoader.load_threaded_get(path)
		_loading.remove_at(i)
		if _wanted>=0 and resource and not finishing:
			_assets[path]=resource
			if path==guest.Fellowship.KIT:guest.prepare(resource)

func _clear_prints() -> void:
	# Decodes cannot be interrupted. Retire them without ever handing their
	# images to a different edition, even if both maps share a numeric ID.
	_retired.append_array(_readers.values())
	_readers={}
	_images={}
	_art={}
	_print_bank=null
	_arrival=Rect2()
	_early_calls=0

func _begin_prints() -> void:
	if _arrival.size==Vector2.ZERO or _early_calls>=6 or _bank._failed:return
	if _print_bank!=_bank:
		_print_bank=_bank
		_art=WorldView.exterior_index(_bank)
	var cost:=Time.get_ticks_usec()
	WorldView.request_prints(_bank,_art,_arrival,{},_readers,_images)
	view_costs.print_step_ms=maxf(view_costs.get("print_step_ms",0.),(Time.get_ticks_usec()-cost)/1000.)
	_early_calls+=1
	if _readers.is_empty():_early_calls=6

func _process(_dt:float) -> void:
	_collect()
	for i in range(_retired.size()-1,-1,-1):
		if not _retired[i].is_alive():
			_retired[i].wait_to_finish()
			_retired.remove_at(i)
	# Program setup no longer depends on either edition's pixels. Use the
	# CPU decode window rather than starting eleven more frames afterwards.
	if _prepare_view and _program_index<WORLD_PROGRAMS.size():
		_prepare_step()
		return
	if _task>=0:
		if not WorkerThreadPool.is_task_completed(_task): return
		_join()
	if _wanted<0:
		_bank=null
		set_process(not _loading.is_empty() or not _retired.is_empty())
		return
	if _bank==null or int(_bank.dragon)!=_wanted:
		prepare(bool(_wanted))
		return
	# The CPU bank is now stable. Decode landmark images during the texture
	# upload window, rather than waiting for the renderer to exist.
	if _prepare_view and (_returning or prime_view):_begin_prints()
	if _bank._uploaded and _loading.is_empty() and _prepare_view:
		_prepare_step()
		return
	var start:=Time.get_ticks_usec()
	var done:bool=_bank.upload_step(4800 if _returning else 1500)
	upload_frames+=1
	upload_peak_usec=maxi(upload_peak_usec,Time.get_ticks_usec()-start)
	if done or _bank._failed: set_process(not _loading.is_empty() or (done and _prepare_view))

# On subsequent launches the process has no world view even though pipelines
# are cached on disk. Start only after the player has opted into exploration.
func prepare_view(dragon:bool, cell:=Vector2i(-1,-1)) -> void:
	if is_instance_valid(camera_view) or _prepare_view or DisplayServer.get_name()=="headless":return
	prepare(dragon)
	_prepare_view=true
	_program_index=0 if travel_swatches.is_empty() else WORLD_PROGRAMS.size()
	if prime_view and cell.x>=0 and cell.y>=0:
		_arrival=_region(cell,0.)
	view_costs.clear()
	set_process(true)

func is_preparing_view() -> bool:
	return _prepare_view and is_processing()

func _prepare_step() -> void:
	if _prime_pending and not _owner_id and is_instance_valid(camera_view):
		# Collect completed landmarks before illustration() would have to join
		# a worker on the submission frame. Keep the wait bounded on slow IO.
		if not camera_view.ink_readers.is_empty() and _early_calls<6:
			_early_calls+=1
			camera_view.prefetch_prints(_prime_region)
			if not camera_view.ink_readers.is_empty():return
		_prime_pending=false
		var first:=Time.get_ticks_usec()
		# Allocate the actual render target before the first exit. Activate
		# neither input nor animation until the live Road takes ownership.
		var center:=_prime_region.get_center()
		var extent:=get_viewport().get_visible_rect().size.max(Vector2.ONE)
		camera_view.set_extent(extent)
		camera_view.place_player(center,false,0.,.55)
		camera_view.sync_camera(center,84.,0.,.74,extent.x*704./minf(extent.x,extent.y),-1,true,0.)
		camera_view.render_target_update_mode=SubViewport.UPDATE_ONCE
		view_costs.prime=(Time.get_ticks_usec()-first)/1000.
		prime_view=false
		return
	if _owner_id or is_instance_valid(camera_view):
		_prepare_view=false
		set_process(false)
		return
	var start:=Time.get_ticks_usec()
	if _program_index<WORLD_PROGRAMS.size():
		var key:String=WORLD_PROGRAMS[_program_index]
		var program:=load("res://play/travel/relief/"+key+".gdshader") as Shader
		program.get_rid()
		view_costs[key]=(Time.get_ticks_usec()-start)/1000.0
		_program_index+=1
		return
	_prime_region=_arrival
	_create(_bank)
	release(0)
	view_costs["view"]=(Time.get_ticks_usec()-start)/1000.0
	if prime_view and _prime_region.has_area():
		_prime_pending=true
		return
	_prepare_view=false
	set_process(false)

# Exits fade for 0.35s. Use those frames to decode the nearest location
# prints. Rendering, texture creation and animated state stay with the live map.
func _region(cell:Vector2i, zoom:float) -> Rect2:
	var center:Vector2=preload("res://play/travel/routes.gd").chart(cell)
	var margin:=Vector2(18,16)*lerpf(1.,2.5,clampf(zoom,0.,1.))
	return Rect2(center-margin,margin*2.)

func prepare_return(cell:Vector2i, zoom:float) -> void:
	_returning=true
	var region:=_region(cell,zoom)
	if not is_instance_valid(camera_view):
		if _prepare_view:_arrival=region
		return
	# A direct restore can finish constructing the viewport before the
	# authoritative save coordinates arrive. Prime that idle view here.
	if prime_view and not _owner_id:
		_prime_region=region
		_prime_pending=true
		_prepare_view=true
		set_process(true)
	var edition:=_wanted
	for tick in 19:
		if _owner_id or _wanted!=edition or not is_inside_tree():return
		if is_instance_valid(camera_view):
			camera_view.prefetch_prints(region)
			if camera_view.ink_readers.is_empty():return
		elif not _prepare_view:return
		await get_tree().process_frame

func _create(bank) -> void:
	camera_view=WorldView.new()
	camera_view.Bank=bank
	if _print_bank==bank and not _art.is_empty():
		camera_view.art_index=_art
		camera_view.ink_readers=_readers
		camera_view.ink_ready=_images
		view_costs.prints_ready=_images.size()
		view_costs.prints_reading=_readers.size()
		_readers={}
	_clear_prints()
	add_child(camera_view)
	builds+=1

func chart(dragon:bool):
	if _bank==null or _reading_bank==_bank or _bank.dragon!=dragon: return null
	return _bank.maps.get("atlas")

func acquire(dragon:bool):
	_prime_pending=false
	_returning=false
	_prepare_view=false
	# A direct map launch can precede the title. Never join another edition
	# here. Its isolated read can finish in the background.
	if _bank!=null and _bank.dragon==dragon:
		if _reading_bank==_bank: _join()
	else:
		_abandon_read()
		_bank=TravelBank.new(dragon)
	_wanted=int(dragon)
	if _task<0: set_process(not _loading.is_empty() or not _retired.is_empty())
	return _bank

func _exit_tree() -> void:
	_clear_prints()
	for thread in _retired:thread.wait_to_finish()
	_retired.clear()
	RigDigest.finish()
	_abandon_read()
	_join()
	_collect(true)

func attach(road:Node, bank):
	if is_instance_valid(camera_view) and camera_view.Bank!=bank:
		camera_view.queue_free()
		camera_view=null
	if not is_instance_valid(camera_view):
		_create(bank)
	else:
		reuses+=1
		camera_view.last=null
		camera_view.smoothed_y=-1.
		camera_view.centring=false
		camera_view.stride.intent=null
		camera_view.stride.run=false
		camera_view.ridge_view=false
		camera_view.panorama=0.
		camera_view.process_mode=Node.PROCESS_MODE_INHERIT
		camera_view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	_owner_id=road.get_instance_id()
	road.tree_exiting.connect(release.bind(_owner_id),CONNECT_ONE_SHOT)
	return camera_view

func release(owner_id:int) -> void:
	if _owner_id!=owner_id or not is_instance_valid(camera_view):return
	camera_view.render_target_update_mode=SubViewport.UPDATE_DISABLED
	camera_view.process_mode=Node.PROCESS_MODE_DISABLED
	_owner_id=0

func drop() -> void:
	_prime_region=Rect2()
	_prime_pending=false
	prime_view=not travel_swatches.is_empty()
	_clear_prints()
	_returning=false
	_prepare_view=false
	_wanted=-1
	_abandon_read()
	_assets.clear()
	if _task<0:
		_bank=null
		set_process(not _loading.is_empty() or not _retired.is_empty())
	release(_owner_id)
	if is_instance_valid(camera_view):
		camera_view.queue_free()
		camera_view=null

func _notification(what:int) -> void:
	if what==NOTIFICATION_OS_MEMORY_WARNING and not _owner_id:
		drop()
