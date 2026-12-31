extends Node
## Defer resource loading only. Every event ID and its executable still come
## from the selected pack. Never execute a script while preparing a view.
const REGISTRY:="res://v2/bootstrap/registry.json"
class Handle:
	var path:String
	var script_ref:Script
	var ledger:Dictionary
	func _init(file:String,stats:Dictionary):
		path=file
		ledger=stats
	# A call may need this resource before its threaded read is collected.
	# Count each live script only once, independently of who finished first.
	func accept(resource:Script) -> void:
		if script_ref or not resource:return
		script_ref=resource
		ledger.ready+=1
	func resolve() -> Script:
		if not script_ref:
			var start:=Time.get_ticks_usec()
			accept(load(path) as Script)
			var cost:=Time.get_ticks_usec()-start
			ledger.missed+=1
			ledger.max_miss_us=maxi(ledger.max_miss_us,cost)
		return script_ref
	func run(api):
		ledger.calls+=1
		return await resolve().run(api)

# A worker calls only the pure signed-16 reader, never the static publisher.
# The original data swaps the two building coordinate files deliberately.
class MapTables:
	var task:=-1
	var arrays:=[]
	var elapsed_us:=0
	func decode(dir:String) -> void:
		var start:=Time.get_ticks_usec()
		for file in ["earth","surface","building","buildy","buildx"]:
			var layer:=KysMap._read16(dir+"/"+file+".002")
			if layer.size()!=480*480:return
			arrays.append(layer)
		elapsed_us=Time.get_ticks_usec()-start
	func complete() -> bool:
		return task>=0 and WorkerThreadPool.is_task_completed(task)
	func join() -> void:
		if task>=0:WorkerThreadPool.wait_for_task_completion(task)
		task=-1

var _maps:Dictionary={}
var records:Dictionary={}
var verified:Dictionary={}
var stats:Dictionary={}
var _list:Array=[]
var _requests:Array=[]
var _live:Dictionary={}
var _generation:=0

func _ready() -> void:
	set_process(false)
	if OS.has_feature("editor") and OS.get_environment("V2_EVENT_MODE")=="stream" and FileAccess.file_exists(REGISTRY):
		var data=JSON.parse_string(FileAccess.get_file_as_string(REGISTRY))
		if data is Dictionary and data.get("editions") is Dictionary and data.get("tables") is Array:
			records=data

func available(dir:String) -> bool:
	if records.is_empty() or not records.editions.has(dir):return false
	if dir in verified:return verified[dir]
	var recipe:Dictionary=records.editions[dir]
	var alias:String=recipe.folder
	var original=JSON.parse_string(FileAccess.get_file_as_string(dir+"/pack.json"))
	var staged=JSON.parse_string(FileAccess.get_file_as_string(alias+"/pack.json"))
	verified[dir]=false
	if original!=recipe.pack or not staged is Dictionary:return false
	if staged.get("scripts")!="res://v2/bootstrap":return false
	staged.scripts=original.scripts
	if staged!=original or JSON.parse_string(FileAccess.get_file_as_string("res://v2/bootstrap/index.json"))!=[]:return false
	for file:String in records.tables:
		if not FileAccess.file_exists(alias+"/"+file):return false
	verified[dir]=true
	return true

# A cold map warm-up caches the tables before the menu has read any scripts.
# When the pack is already cached the menu must still prime a pending opener.
func _opening(dir:String) -> Handle:
	if KysCore._cache.get("dir","")!=dir:return null
	var item=KysCore._cache.get("scripts",{}).get(int(records.editions[dir].begin))
	return item as Handle

func prime(dir:String) -> Array:
	if KysCore._cache.get("dir","")==dir:
		var handle:=_opening(dir)
		return [handle.path] if handle and not handle.script_ref else []
	var spec:Dictionary=records.editions[dir]
	if OS.get_environment("V2_MAP_TABLES")=="1" and spec.has("prepared") and not _maps.has(dir):
		var job:=MapTables.new()
		job.task=WorkerThreadPool.add_task(job.decode.bind(dir),false,"V2 map layers")
		if job.task>=0:_maps[dir]=job
	return [spec.pack.scripts+"/e_%d.gd"%int(spec.begin)]

func retain_opening(dir:String,script:Script) -> void:
	if records.is_empty() or not records.editions.has(dir):return
	var handle:=_opening(dir)
	if handle and handle.path==script.resource_path:handle.accept(script)

func _take_layers(dir:String,spec:Dictionary) -> MapTables:
	var job:MapTables=_maps.get(dir)
	if not job or not job.complete():return null
	_maps.erase(dir)
	job.join()
	if job.arrays.size()!=5:return null
	var path:String=spec.prepared
	if FileAccess.get_file_as_bytes(path+"/pack.json")!=FileAccess.get_file_as_bytes(spec.folder+"/pack.json"):return null
	for name:String in records.tables:
		var source:=path+"/"+name
		if not FileAccess.file_exists(source):return null
		if name.ends_with(".002") and FileAccess.open(source,FileAccess.READ).get_length()!=0:return null
	return job

func tables(dir:String) -> void:
	if KysCore._cache.get("dir","")==dir:return
	discard()
	stats={}
	if not available(dir):
		KysCore._load_static(dir)
		return
	var spec:Dictionary=records.editions[dir]
	var prefix:String=spec.pack.scripts
	var ids=JSON.parse_string(FileAccess.get_file_as_string(prefix+"/index.json"))
	if not ids is Array or ids.size()!=int(spec.count):
		KysCore._load_static(dir)
		return
	# The existing static loader sees the exact table files through read-only
	# links. The bootstrap pack selects an empty eager script list. Publish
	# the complete real pack and index before KysCore.new can create a save.
	var map_job:=_take_layers(dir,spec)
	KysCore._load_static(spec.prepared if map_job else spec.folder)
	if map_job:
		KysMap.Earth=map_job.arrays[0]
		KysMap.Surface=map_job.arrays[1]
		KysMap.Building=map_job.arrays[2]
		KysMap.Buildx=map_job.arrays[3]
		KysMap.Buildy=map_job.arrays[4]
	assert(KysCore._cache.scripts.is_empty())
	stats={"maps_us":map_job.elapsed_us if map_job else 0,"pack":spec.pack.id,"total":ids.size(),"ready":0,"calls":0,"missed":0,"max_miss_us":0,"max_step_us":0}
	var all:={}
	for key in ids:
		var id:=int(key)
		var path:=prefix+"/e_%d.gd"%id
		var handle:=Handle.new(path,stats)
		if ResourceLoader.has_cached(path):
			handle.accept(load(path))
		all[id]=handle
	KysCore._cache.pack=spec.pack.duplicate(true)
	KysCore._cache.scripts=all
	KysCore._cache.dir=dir

func begin() -> void:
	var entries:Dictionary=KysCore._cache.get("scripts",{})
	if is_same(entries,_live):return
	discard()
	if entries.is_empty() or not entries.values()[0] is Handle:return
	_live=entries
	stats=entries.values()[0].ledger
	for handle:Handle in entries.values():
		if not handle.script_ref:_list.append(handle)
	_list.reverse()
	prioritize(KysMap.BEGIN_EVENT)
	set_process(not _list.is_empty() or not _requests.is_empty())

func prioritize(id:int) -> void:
	if not _live.has(id):return
	var handle:Handle=_live[id]
	if not handle.script_ref and handle in _list:
		_list.erase(handle)
		_list.append(handle)

func scene(save:KysSave,site:int) -> void:
	if _list.is_empty() or not save or site<0 or site>=save.SceneAmount:return
	var wanted:={}
	for i in 200:
		for field in [2,3,4]:
			var id:=save.ddata(site,i,field)
			if id>0:wanted[id]=true
	for id in wanted:prioritize(id)

func discard() -> void:
	_generation+=1
	_list.clear()
	_live={}
	set_process(not _requests.is_empty())

func _process(_dt:float) -> void:
	var start:=Time.get_ticks_usec()
	for i in range(_requests.size()-1,-1,-1):
		var job:Array=_requests[i]
		var handle:Handle=job[1]
		if ResourceLoader.load_threaded_get_status(handle.path)==ResourceLoader.THREAD_LOAD_IN_PROGRESS:continue
		var loaded:=ResourceLoader.load_threaded_get(handle.path)
		if job[0]==_generation and loaded:handle.accept(loaded)
		_requests.remove_at(i)
	while not _list.is_empty() and _requests.size()<4 and Time.get_ticks_usec()-start<600:
		var handle:Handle=_list.pop_back()
		if handle.script_ref:continue
		if ResourceLoader.load_threaded_request(handle.path,"Script",false)==OK:
			_requests.append([_generation,handle])
	if not stats.is_empty():stats.max_step_us=maxi(stats.max_step_us,Time.get_ticks_usec()-start)
	if not _requests and not _list:set_process(false)

func _notification(what:int) -> void:
	if what==NOTIFICATION_OS_MEMORY_WARNING:
		discard()
		for dir in _maps.keys():
			if _maps[dir].complete():
				_maps[dir].join()
				_maps.erase(dir)

func _exit_tree() -> void:
	for job in _maps.values():job.join()
	_maps.clear()
	for job in _requests:ResourceLoader.load_threaded_get(job[1].path)
	_requests.clear()
	discard()
