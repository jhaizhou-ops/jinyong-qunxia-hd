## Gameplay music, room tone and Foley. No global buses or gameplay RNG.
extends Node

const BASE := "res://play/jianghu/"
var preferences_path := "user://jianghu_audio.cfg"
const LABELS := ["配樂", "環境", "動作與劇情", "按鍵"]
const KEYS := ["music", "ambience", "effects", "buttons"]
const Foley = preload("res://play/jianghu/foley.gd")
const WORLD := 19
const DEFAULTS := [8, 7, 8, 8]
var levels := DEFAULTS.duplicate()
var score := -1
var score_key := ""
var land_score := WORLD
var bed := ""
var floor_kind := "earth"
var loops := []
# One previous destination (music and ambience). Players, offsets and
# random starting points belong to the live mix, never to these assets.
var _recent_loops := {}
var voices := []
var foley = Foley.new()
var last := {}
var positions := {}
var rng := RandomNumberGenerator.new()
# Independent owners: a call or lock screen must never release the battle or
# intro cover. Don't resume players until focus AND foreground have returned.
var suspended := false
var _covered := false
var _missing_focus := false
var _background := false
var _settle := 0.0
var _pending_music := -1
var _pending_restart := false
var _pending_bed := ""
var spoken := false
var duck := 0.0
var waking_damp := 0.0
var fresh := true
var time_ms := 0.0

func _ready():
	rng.randomize()
	var cfg := ConfigFile.new()
	if cfg.load(preferences_path) == OK:
		for i in levels.size():
			levels[i] = clampi(int(cfg.get_value("level",KEYS[i],levels[i])),0,10)
	foley.setup(self)

func adjust(i:int, value:int):
	levels[i] = clampi(value, 0, 10)
	var cfg := ConfigFile.new()
	for j in levels.size():
		cfg.set_value("level",KEYS[j],levels[j])
	if cfg.save(preferences_path) != OK:
		push_warning("無法儲存聲音設定")
	for p in voices:
		if p.playing and p.get_meta("group") == i:
			p.volume_linear = _gain(i)*p.get_meta("trim",1.)

func _gain(i:int) -> float:
	return pow(levels[i]*.1,1.55)

func begin():
	_pending_music = -1
	_pending_bed = ""
	foley.reset()
	fresh = true
	land_score = WORLD
	positions.clear()
	spoken = false

func title():
	begin()
	music(16)
	# No room loop or random bird/leaf cues on the title screen.
	bed = ""
	for slot in loops:
		if slot.group == 1:slot.active = false

func music(id:int, restart := false):
	if _covered or id in [5,6,7] or id<0 or id>23:return
	if suspended:
		_pending_music=id
		_pending_restart=restart or fresh or id==0
		return
	var key := "%02d"%id
	if key == score_key and not restart:return
	if _change(0,key, restart or fresh or id==0):
		score = id
		score_key = key

func air(key:String):
	if suspended:
		if not _covered:_pending_bed=key
		return
	if bed != key and _change(1,key,false):
		bed = key
		foley.moved(key)

func _change(group:int, key:String, restart:bool) -> bool:
	# A rapid return can reverse a fade already in progress.
	var next = null
	for slot in loops:
		if slot.group == group and slot.key == key:
			next = slot
			break
	if next == null:
		var recent:Dictionary = _recent_loops.get(group,{})
		var stream:AudioStreamOggVorbis
		if recent.get("key") == key:
			stream = recent.stream
			_recent_loops.erase(group)
		else:
			var path := BASE+key+".bin"
			var data := FileAccess.get_file_as_bytes(path)
			stream = AudioStreamOggVorbis.load_from_buffer(data)
			if stream == null:return false
			stream.loop = true
		var p := AudioStreamPlayer.new()
		add_child(p)
		p.volume_linear = 0.
		p.stream = stream
		var offset := 0.0
		if not restart and group==0:offset = positions.get(key,0.)
		if group==1:offset = rng.randf_range(0.,stream.get_length()*.9)
		p.play(offset)
		next = {"p":p,"key":key,"group":group,"fade":0.,"active":true}
		loops.append(next)
	elif restart:
		next.p.play()
	for slot in loops:
		if slot.group == group:slot.active = slot.key == key
	return true

func _process(dt):
	if suspended:
		if _covered or _background or _missing_focus:return
		_settle=maxf(0.,_settle-minf(dt,.033))
		if _settle>0.:return
		_sync_pause()
		# Never advance music/fx clocks by time spent in the background.
		return
	time_ms += dt*1000.
	foley.advance(time_ms)
	duck = move_toward(duck,1. if spoken else 0.,dt*(4. if spoken else 1.4))
	for j in range(loops.size()-1,-1,-1):
		var slot = loops[j]
		var p:AudioStreamPlayer = slot.p
		var is_music:bool = slot.group==0
		var seconds := 1.35 if bed!="" else .16
		if is_music:
			# The masters already have tapered starts. Keep the first pluck.
			seconds = .12 if slot.active else .36
			if fresh and score==16:seconds=.12
		slot.fade = move_toward(slot.fade,1. if slot.active else 0.,dt/seconds)
		var damp := (2.7 if is_music else 4.0)*duck
		if score==0 and is_music:damp=0.
		damp+=waking_damp*(6. if is_music else 9.)
		p.volume_linear = sin(slot.fade*PI*.5)*_gain(slot.group)*db_to_linear(-damp)
		if not slot.active and slot.fade<=0.:
			if is_music:positions[slot.key] = fmod(p.get_playback_position(),p.stream.get_length())
			p.stop()
			_recent_loops[slot.group] = {"key":slot.key,"stream":p.stream}
			p.queue_free()
			loops.remove_at(j)

func _mobile_audio() -> bool:
	return OS.has_feature("mobile")

func _notification(what:int) -> void:
	match what:
		NOTIFICATION_OS_MEMORY_WARNING:
			_recent_loops.clear()
			return
		NOTIFICATION_APPLICATION_PAUSED:_background=true
		NOTIFICATION_APPLICATION_RESUMED:_background=false
		NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_APPLICATION_FOCUS_IN:
			if not _mobile_audio():return
			_missing_focus=what==NOTIFICATION_APPLICATION_FOCUS_OUT
		_:return
	if _background or _missing_focus:
		_settle=.085
		_sync_pause()
	# Start only on the next active frames, never inside the native callback.

func cover(value:bool):
	_covered=value
	_sync_pause()

func _sync_pause():
	var value=_covered or _missing_focus or _background or _settle>0.
	if suspended==value:return
	suspended = value
	for slot in loops:
		if not value:
			slot.p.volume_linear = 0.
			slot.fade = 0.
		slot.p.stream_paused = value
	if value:
		foley.clear_rewards()
		foley.schedule()
		for p in voices:p.stop()
	else:
		var next_score=_pending_music
		var next_bed=_pending_bed
		_pending_music=-1
		_pending_bed=""
		if next_score>=0:music(next_score,_pending_restart)
		if not next_bed.is_empty():air(next_bed)

func enter(id:int, label:String, entry:int, opening_cue:=false):
	# -1 inherits the preceding cue. Cold loads need a meaningful starting theme.
	if entry>0:music(entry)
	elif id==70 and (fresh or not opening_cue):music(14)
	elif fresh or score==18:music(land_score)
	fresh = false
	var key=foley.room(id,label,entry)
	air(key)
	floor_kind = "wood" if key in ["home","inn"] else ("stone" if key in ["cave","temple","peak","market","ruins"] else "earth")

func road(ship:bool, exit_id := -1):
	if exit_id>0:land_score = exit_id
	elif exit_id==0 and score>0 and score!=18:land_score=score
	music(18 if ship else land_score)
	air("sea" if ship else "field")
	floor_kind = "oar" if ship else "earth"
	foley.sail(ship)
	fresh=false

func step(tile:=-1, world:=false, running:=false):
	foley.step(tile,world,running)

func cue(key:String):
	foley.play(key)
