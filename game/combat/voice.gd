extends AudioStreamPlayer
static var bank=JSON.parse_string(FileAccess.get_file_as_string("res://combat/data/resonance.json"))
var selected=0

func configure(code:int,double_palm:bool,magic:int=-1,item:int=-1):
	stop()
	selected=127 if code==27 and double_palm else (1000+magic if magic>=0 else 2000+item if item>=0 else code)
	var pcm=AudioStreamWAV.new()
	pcm.mix_rate=32000
	pcm.format=AudioStreamWAV.FORMAT_16_BITS
	if code>52:
		var rec=preload("res://combat/dragon/library.gd").sheets[str(code)].sound
		var file=FileAccess.open("res://combat/dragon/sound.bin",FileAccess.READ)
		file.seek(int(rec[0]))
		pcm.data=file.get_buffer(int(rec[1]))
	elif selected!=127 and bank.has(str(selected)):
		var rec=bank[str(selected)]
		var file=FileAccess.open("res://combat/art/resonance.bin",FileAccess.READ)
		file.seek(int(rec[0]))
		pcm.data=file.get_buffer(int(rec[1]))
		file.close()
	else:
		pcm.data=FileAccess.get_file_as_bytes("res://combat/art/fx%03d.pcm"%(127 if selected==127 else code))
	stream=pcm
	volume_db=-4.
