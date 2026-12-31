extends Node
## Read the shared terrain in parallel with the existing two warm-up frames.
## The game never waits for this task. Upload on the main thread only, once
## per texture array, and keep the original on-demand path for direct starts.
const Terrain=preload("res://combat/release/terrain.gd")
const Arena=preload("res://combat/arena.gd")
const Props=preload("res://combat/field_set.gd")
var reader:=Thread.new()
var floor_images:Array[Image]=[]
var prop_images:Array[Image]=[]
var discard:=false

static func begin(host:Node) -> void:
	if not Arena.tiles.is_empty() and Props.atlas:return
	if host.has_node("WarSurfaces"):return
	var loader=load("res://v2/warm/terrain.gd").new()
	loader.name="WarSurfaces"
	host.add_child(loader)

func _ready() -> void:
	if reader.start(_read)!=OK:
		set_process(false)
		queue_free()

func _read() -> void:
	floor_images=Terrain.new().load_set(Arena.ART,true,true)
	prop_images=Terrain.new().load_set(Props.ART+["cliff"],false,true)

func _process(_dt:float) -> void:
	if reader.is_started():
		if reader.is_alive():return
		reader.wait_to_finish()
	if not discard:
		if not floor_images.is_empty():
			Arena.build_tiles(floor_images)
			floor_images.clear()
			return
		Props.textures(prop_images)
	set_process(false)
	queue_free()

func _notification(what:int) -> void:
	if what==NOTIFICATION_OS_MEMORY_WARNING:discard=true

func _exit_tree() -> void:
	if reader.is_started():reader.wait_to_finish()
