extends RefCounted
## Only for an immediate mount (debug starts and direct-draw verification).
## Read the image resources into thread-private storage and join the readers
## before their paths are retired. Live travel uses stream.gd instead.
const WINDOW:=6

class Reader:
	var paths:Array[String]=[]
	var images:Dictionary={}
	var worker:=Thread.new()
	func read() -> void:
		for path in paths:
			images[path]=ResourceLoader.load(path,"Image",ResourceLoader.CACHE_MODE_IGNORE)

static func images(plan:Array) -> Dictionary:
	var queue:Dictionary={}
	for entry in plan:queue[entry[1]]=true
	if queue.is_empty():return {}
	var readers:Array[Reader]=[]
	for i in mini(WINDOW,queue.size()):readers.append(Reader.new())
	var index:=0
	for path:String in queue:
		readers[index].paths.append(path)
		index=(index+1)%readers.size()
	for reader in readers:
		if reader.worker.start(reader.read)!=OK:reader.read()
	var result:Dictionary={}
	for reader in readers:
		if reader.worker.is_started():reader.worker.wait_to_finish()
		result.merge(reader.images)
	return result
