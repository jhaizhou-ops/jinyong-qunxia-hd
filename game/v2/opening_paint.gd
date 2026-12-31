extends RefCounted
## One immutable WebP from the selected opening event. Only decode pixels.
## Placement, cue timing, crop and playback are owned by the story renderer.
class Read:
	var path:String
	var image:Image
	var elapsed:=0
	func decode() -> void:
		var start:=Time.get_ticks_usec()
		var pixels:=Image.new()
		if FileAccess.file_exists(path) and pixels.load_webp_from_buffer(FileAccess.get_file_as_bytes(path))==OK:
			image=pixels
		elapsed=Time.get_ticks_usec()-start

var _reader:Read
var _job:=-1
var _drop:=false
var taken:=""
var decode_us:=0

func request(path:String) -> void:
	if path.is_empty() or _job>=0:return
	taken=""
	decode_us=0
	_drop=false
	_reader=Read.new()
	_reader.path=path
	_job=WorkerThreadPool.add_task(_reader.decode,false,"Opening illustration")

func take(path:String) -> Image:
	if _job<0 or _drop or _reader.path!=path or not WorkerThreadPool.is_task_completed(_job):return null
	WorkerThreadPool.wait_for_task_completion(_job)
	var pixels:=_reader.image
	decode_us=_reader.elapsed
	_job=-1
	_reader=null
	if pixels:taken=path
	return pixels

func discard(block:=false) -> bool:
	if _job<0:return true
	_drop=true
	if not block and not WorkerThreadPool.is_task_completed(_job):return false
	WorkerThreadPool.wait_for_task_completion(_job)
	_job=-1
	_reader=null
	return true

func draining() -> bool:
	return _drop and _job>=0
