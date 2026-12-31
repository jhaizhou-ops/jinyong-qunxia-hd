extends Node
signal cue(tag,volume_db)
static var clips={}
var impact=AudioStreamPlayer.new()
var fall=AudioStreamPlayer.new()
var ground=AudioStreamPlayer.new()
var splash=AudioStreamPlayer.new()
func _init():
	add_child(impact)
	add_child(fall)
	add_child(ground)
	add_child(splash)
	if clips.is_empty():
		var index=JSON.parse_string(FileAccess.get_file_as_string("res://combat/data/contact.json"))
		var f=FileAccess.open("res://combat/art/contact.bin",FileAccess.READ)
		for k in index:
			f.seek(int(index[k][0]))
			var pcm=AudioStreamWAV.new()
			pcm.format=AudioStreamWAV.FORMAT_16_BITS
			pcm.mix_rate=32000
			pcm.data=f.get_buffer(int(index[k][1]))
			clips[k]=pcm

func play(tag,volume_db,audible):
	cue.emit(tag,volume_db)
	if not audible:return
	var node=impact
	match tag:
		"water":node=splash
		"fall":node=fall
		"grass","snow","stone","earth","silk":node=ground
	node.stream=clips[tag]
	node.volume_db=volume_db
	node.play()
