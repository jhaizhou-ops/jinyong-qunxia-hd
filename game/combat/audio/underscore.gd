extends AudioStreamPlayer
## Both stems restart on the same mixer sample. The conductor follows real
## time, never the presentation speed or the battle random stream.
static var albums={}
var composition:AudioStreamSynchronized
var rhythm=-18.
var track=0
var rise=0.
var peak=0.
var fade=0.

func start(number):
	if number not in [5,6,7]:return
	track=number
	if not albums.has(number):
		var streams=[]
		for lane in 2:
			var path="res://combat/audio/music_%d_%d.bin"%[number,lane]
			if not FileAccess.file_exists(path):return
			var source=AudioStreamOggVorbis.load_from_buffer(FileAccess.get_file_as_bytes(path))
			if not source:return
			source.loop=true
			streams.append(source)
		albums[number]=streams
	composition=AudioStreamSynchronized.new()
	composition.stream_count=2
	for lane in 2:composition.set_sync_stream(lane,albums[number][lane])
	composition.set_sync_stream_volume(1,rhythm)
	stream=composition
	volume_db=-60.
	play()

func score(dt,mixer,pl):
	if not composition:return
	var enabled=pl.sound_enabled and mixer.music_level>0
	var force=smoothstep(.04,.22,mixer.focus)
	var fight=pl.active and not pl.heal
	var intensity=.85 if fight else .18
	if fight and pl.victims.size()>2:intensity=1.
	if pl.response.terminal and fight:intensity=.08
	rise=move_toward(rise,intensity,dt*(2.1 if fight else .71))
	peak=move_toward(peak,force,dt*(36. if force>peak else 3.2))
	var goal=-11.+rise*10.-peak*5.6
	rhythm=move_toward(rhythm,goal,dt*(85. if goal<rhythm else 23.))
	composition.set_sync_stream_volume(1,rhythm)
	var target=[-80.,-19.,-12.8,-9.5][mixer.music_level]+mixer.category[0]-peak*6.8
	if not fight:target-=1.5
	if fight and mixer.hero!="":target-=2.4
	if not enabled or mixer.ended:target=-80.
	volume_db=move_toward(volume_db,target,dt*(49. if mixer.ended else 142. if target<volume_db else 114. if volume_db< -21. else 21.))

func close():
	stop()
	stream=null
	composition=null
