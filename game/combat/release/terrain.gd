extends RefCounted
# Baked from the same hand-painted sheets as the exploration meshes. Keep the
# original keyed silhouettes of grass, leaves, lattice and animated ornaments.
const PAINT := {
	"turf":"turf","earth":"earth","paving":"paving","slate":"slate",
	"snow":"snow","ice":"ice","rug":"rug","rock":"rock","cliff":"cliff",
	"nanyue_wood":"wood","nanyue_roof":"roof","nanyue_granite":"granite",
}
var slots:Array[Image]=[]
var names
var floor_set
func load_set(keys,ground,own_thread:=false):
	names=keys
	floor_set=ground
	slots.resize(keys.size())
	if own_thread:
		for i in keys.size():decode(i)
		return slots
	var group=WorkerThreadPool.add_group_task(decode,keys.size(),4,true,"battle terrain")
	WorkerThreadPool.wait_for_group_task_completion(group)
	return slots

func decode(i):
	var key=names[i]
	var stem:String=PAINT.get(key,("field_" if floor_set else "set_")+key)
	var tile:Image=ResourceLoader.load("res://v2/combat/"+stem+".res","Image",ResourceLoader.CACHE_MODE_IGNORE)
	assert(tile and tile.has_mipmaps(),stem)
	slots[i]=tile
