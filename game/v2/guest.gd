extends Node
## The visitor kit is shared by both editions, but each encounter is created
## by its own live event script. Prime just the four common images, including the shared visitor props.
const Fellowship = preload("res://play/guren/fellowship.gd")
const Stream = preload("res://v2/stream.gd")
var _queue: Array[Texture2D] = []
var _job: Stream.Picture
var _drop_job := false
var prop_meshes:Dictionary={}
var prepared := 0
var peak_us := 0

func _ready() -> void:
	set_process(false)

func prepare(kit:PackedScene) -> void:
	var state:=kit.get_state()
	for i in state.get_node_count():
		if state.get_node_name(i) not in ["Wanderer","Lids","TwinJugs"]:continue
		for j in state.get_node_property_count(i):
			if state.get_node_property_name(i,j)!="mesh":continue
			var mesh:=state.get_node_property_value(i,j) as Mesh
			if not mesh or not mesh.get_surface_count():continue
			var mat:=mesh.surface_get_material(0) as BaseMaterial3D
			if not mat:continue
			for image in [mat.albedo_texture,mat.normal_texture]:
				if not image or image.has_mipmaps() or Fellowship._kit_mips.has(image):continue
				if _job and not _drop_job and _job.skin==image:continue
				if image not in _queue:_queue.append(image)
	if not _queue.is_empty():set_process(true)

func _step() -> void:
	if _job:
		if not _job.finish(false):return
		if not _drop_job and not Fellowship._kit_mips.has(_job.skin):
			Fellowship._kit_mips[_job.skin]=ImageTexture.create_from_image(_job.pixels)
			prepared+=1
		_job=null
		_drop_job=false
		return
	if _queue.is_empty():
		set_process(false)
		return
	var skin:Texture2D=_queue.pop_front()
	if Fellowship._kit_mips.has(skin):return
	var pixels:=skin.get_image()
	if not pixels:return
	if pixels.has_mipmaps():
		Fellowship._kit_mips[skin]=skin
		return
	if pixels.is_compressed():return
	_job=Stream.Picture.new()
	_job.skin=skin
	# A backend can return the original CPU image. Never modify a shared source.
	_job.pixels=pixels.duplicate()
	_job.mipmaps=true
	if not _job.start():_job=null

func _process(_dt:float) -> void:
	var before:=Time.get_ticks_usec()
	_step()
	peak_us=maxi(peak_us,Time.get_ticks_usec()-before)

func _notification(what:int) -> void:
	if what==NOTIFICATION_OS_MEMORY_WARNING:
		_queue.clear()
		_drop_job=_job!=null
		Fellowship._kit_mips.clear()
		prop_meshes.clear()

func _exit_tree() -> void:
	if _job:_job.finish(true)
