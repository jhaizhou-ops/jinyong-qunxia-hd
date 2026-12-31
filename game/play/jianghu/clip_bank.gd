extends RefCounted
## Legacy [offset, PCM bytes] or export [offset, Ogg bytes, source frames].
## A fresh stream per distinct sample. Caller owns the normal bounded cache.
static func read(file: FileAccess, row: Array, rate: int, stereo: bool, repeat: bool) -> AudioStream:
	file.seek(int(row[0]))
	var data := file.get_buffer(int(row[1]))
	if row.size()==3:
		var ogg=AudioStreamOggVorbis.load_from_buffer(data)
		if ogg!=null:
			ogg.loop=repeat
			return ogg
		push_error("Invalid Vorbis clip at %d in %s"%[row[0],file.get_path()])
		data=PackedByteArray() # never play encoded bytes as PCM
	var wav=AudioStreamWAV.new()
	wav.format=AudioStreamWAV.FORMAT_16_BITS
	wav.stereo=stereo
	wav.mix_rate=rate
	wav.data=data
	if repeat:
		wav.loop_mode=AudioStreamWAV.LOOP_FORWARD
		wav.loop_end=data.size()/(4 if stereo else 2)
	return wav
