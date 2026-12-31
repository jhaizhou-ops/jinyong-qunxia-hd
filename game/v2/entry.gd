extends Node
## Read-only script resources for the selected edition. The kernel still loads
## its own tables, constants and saves, and remains the only script dispatcher.
const Routes=preload("res://play/travel/routes.gd")
var events:=preload("res://v2/event_index.gd").new()
var illustration:=preload("res://v2/opening_paint.gd").new()
var _route_map:WeakRef
var _grid_budget:=3500
var grid_peak_usec:=0
var grid_frames:=0
var _dir := ""
var _jobs := []
var _inflight := []
var _held := []
var peak_usec := 0
# Keep speculative work small. Once the user commits a new game or restore,
# overlap more file reads, still limiting work on the presentation thread.
var _confirmed:=false
var _generation:=0
var _alternate:=""
var _other_jobs:=[]
var _other_held:=[]
var _prefer_other:=false

func _ready() -> void:
	add_child(events)
	set_process(false)

func _paths(dir:String) -> Array:
	if events.available(dir):return events.prime(dir)
	if KysCore._cache.get("dir","")==dir:return []
	var pack=JSON.parse_string(FileAccess.get_file_as_string(dir+"/pack.json"))
	var scripts:String=pack.scripts
	var paths:=[]
	for id in JSON.parse_string(FileAccess.get_file_as_string(scripts+"/index.json")):
		paths.append(scripts+"/e_%d.gd"%int(id))
	paths.reverse()
	return paths

# The opening and title can overlap both script sets. Share the speculative
# budget and keep the two caches separate until the player selects a pack.
func prepare_menu(first:String,second:String) -> void:
	if _dir==first and _alternate==second:return
	discard()
	peak_usec=0
	_dir=first
	_alternate=second
	_jobs=_paths(first)
	_other_jobs=_paths(second)
	set_process(true)

func prepare(dir:String) -> void:
	if not _alternate.is_empty():
		if dir==_alternate:
			_jobs=_other_jobs
			_held=_other_held
			_dir=dir
		_other_jobs=[]
		_other_held=[]
		_alternate=""
	if dir==_dir:return
	discard()
	_dir=dir
	peak_usec=0
	_jobs=_paths(dir)
	set_process(true)

func prefer(dir:String) -> void:
	# Prioritise the focused menu entry. A 50/50 split delayed a fast
	# default start on a busy host. Keep completed work when focus changes.
	_prefer_other=dir==_alternate

func change_pack() -> void:
	# Menu reads remain local to their own pack until a choice is made.
	if _alternate.is_empty():discard()

func confirm() -> void:
	_confirmed=true


func scripts_pending() -> bool:
	if _jobs or _other_jobs:return true
	# Stale reads must be collected, but do not gate the chosen pack.
	for job:Array in _inflight:
		if job[2]==_generation and (job[0]==_dir or job[0]==_alternate):return true
	return false

func routes_pending() -> bool:
	return _route_map!=null

func prepare_routes(map:KysMap, immediate:=false) -> void:
	_grid_budget=6600 if immediate else 3500
	_route_map=weakref(map)
	grid_peak_usec=0
	grid_frames=0
	set_process(true)

func release_illustration() -> void:
	if not illustration.discard():set_process(true)

func discard() -> void:
	illustration.discard()
	_generation+=1
	_confirmed=false
	_alternate=""
	_prefer_other=false
	_other_jobs.clear()
	_other_held.clear()
	_route_map=null
	Routes.draft.clear()
	_dir=""
	_jobs.clear()
	_held.clear()
	set_process(not _inflight.is_empty() or illustration.draining())

func _process(_dt:float) -> void:
	var start:=Time.get_ticks_usec()
	for i in range(_inflight.size()-1,-1,-1):
		var job:Array=_inflight[i]
		if ResourceLoader.load_threaded_get_status(job[1])==ResourceLoader.THREAD_LOAD_IN_PROGRESS:continue
		var script=ResourceLoader.load_threaded_get(job[1])
		if job[2]==_generation and script:
			if job[0]==_dir or job[0]==_alternate:events.retain_opening(job[0],script)
			if job[0]==_dir:_held.append(script)
			elif job[0]==_alternate:_other_held.append(script)
		_inflight.remove_at(i)
	var jobs:=180 if _confirmed else 40
	var limit:=2400 if _confirmed else 1300
	while (_jobs or _other_jobs) and _inflight.size()<jobs and Time.get_ticks_usec()-start<limit:
		var other:=not _other_jobs.is_empty() and (_jobs.is_empty() or _prefer_other)
		var path:String=_other_jobs.pop_back() if other else _jobs.pop_back()
		if ResourceLoader.load_threaded_request(path)==OK:
			_inflight.append([_alternate if other else _dir,path,_generation])
	peak_usec=maxi(peak_usec,Time.get_ticks_usec()-start)
	if _inflight.is_empty() and _jobs.is_empty() and _other_jobs.is_empty():
		if _route_map:
			var map=_route_map.get_ref()
			var done:bool=not map or Routes.prepare(map,_grid_budget)
			grid_frames+=1
			grid_peak_usec=maxi(grid_peak_usec,Time.get_ticks_usec()-start)
			if not done:return
			_route_map=null
			Routes.draft.clear()
		if illustration.draining() and not illustration.discard():return
		set_process(false)

func _notification(what:int) -> void:
	if what==NOTIFICATION_OS_MEMORY_WARNING: discard()

func _exit_tree() -> void:
	illustration.discard(true)
	for job in _inflight:ResourceLoader.load_threaded_get(job[1])
	_inflight.clear()
	discard()
