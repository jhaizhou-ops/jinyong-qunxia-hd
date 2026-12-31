extends RefCounted
## File-only work, shared across the two prefetchers. No Actor, Mesh or
## skeleton crosses a thread. Rig identity and transforms are checked live.
const MODEL:="res://world/actors/xiaoxiami_v16.glb"
const CONTROLLER:="res://world/hero3d.gd"

class ReadJob:
	var hashes:PackedStringArray
	var elapsed_usec:=0

	func read() -> void:
		var start:=Time.get_ticks_usec()
		hashes=PackedStringArray([FileAccess.get_sha256(MODEL),FileAccess.get_sha256(CONTROLLER)])
		elapsed_usec=Time.get_ticks_usec()-start

static var _pending:ReadJob
static var _task:=-1
static var _stamp:=PackedInt64Array()
static var _hashes:=PackedStringArray()
static var worker_usec:=0
static var hits:=0

static func _versions() -> PackedInt64Array:
	return PackedInt64Array([FileAccess.get_modified_time(MODEL),FileAccess.get_modified_time(CONTROLLER)])

static func prepare() -> void:
	if _task>=0 or not _hashes.is_empty():return
	if OS.get_environment("V2_BAKE_RIG")=="1":return
	_stamp=_versions()
	_pending=ReadJob.new()
	_task=WorkerThreadPool.add_task(_pending.read,false,"V2 rig file hashes")

static func finish() -> void:
	if _task<0:return
	WorkerThreadPool.wait_for_task_completion(_task)
	worker_usec=_pending.elapsed_usec
	if _stamp==_versions() and not "" in _pending.hashes:
		_hashes=_pending.hashes
	_pending=null
	_task=-1

static func resolve() -> PackedStringArray:
	if _task>=0 and WorkerThreadPool.is_task_completed(_task):finish()
	if not _hashes.is_empty():
		if _stamp==_versions():
			hits+=1
			return _hashes.duplicate()
		_hashes.clear()
	# No prefetch or file changed since the request. Preserve the original
	# synchronous check without waiting for an unfinished worker.
	var direct:=ReadJob.new()
	direct.read()
	return direct.hashes
