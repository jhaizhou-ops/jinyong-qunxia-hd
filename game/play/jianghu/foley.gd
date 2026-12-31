## Non-combat playback only. One shared voice pool, independent RNG and no game timers.
extends RefCounted

const BASE := "res://play/jianghu/"   ## 全平台一份高音质（44.1kHz 立体声；2026-12-18 定，不再有手机版）
const BUTTONS := ["set","back","page","map","bag","start","menu","party","pin","switch","focus","travel","deny","prompt"]
const DETAILS := {
	"inn":["cup","pour","fire"], "home":["fire","bird"], "grove":["leaf","bird"],
	"field":["leaf","bird","gust"], "peak":["gust","leaf"], "brook":["bird","drip"],
	"marsh":["drip","leaf"], "temple":["bell","leaf","bird"], "market":["cup","pour"],
	"coast":["gust","bird"], "sea":["hull","gust"], "cave":["drip"],
	"winter":["ice","gust"], "desert":["gust"], "ruins":["gust","drip"]
}
const OPEN_PICS := {2468:"chest", 2492:"drawer", 2608:"chest", 2612:"chest", 3496:"chest", 3500:"drawer", 4664:"book"}
const ANIMATION := {6316:"bow",6342:"bow",5722:"drink",6704:"dig",6716:"shovel",6420:"splash",6890:"rise",6934:"robe",6988:"robe"}
const COOLDOWN := {"page":130,"focus":110,"set":85,"get":210,"coin":240,"give":180,"robe":380,"wave16":290,"pay":240}
var host
var index: Dictionary
const Clips=preload("res://play/jianghu/clip_bank.gd")
var pcm: FileAccess
var cache := {}
var variants := {}
var due := 0.
var previous_detail := ""
var rewards: Array[String] = []
var release_at := 0.
var active_pack := ""
var save_ref: WeakRef
var biome := ""
var biome_cells := 0
var party := PackedInt32Array()
var purchasing := false
var next_step := 0.
var side := 0
var terrain := ""
var place := -1
var now := 0.
var rng := RandomNumberGenerator.new()

func setup(owner):
	host=owner
	rng.randomize()
	index=JSON.parse_string(FileAccess.get_file_as_string(BASE+"cues.json"))
	pcm=FileAccess.open(BASE+"cues.bin",FileAccess.READ)
	for i in 12:
		var p=AudioStreamPlayer.new()
		host.add_child(p)
		host.voices.append(p)
	for k in ["set","back","page0","focus","start"]:sample(k)
	reset()

func reset():
	place=-1
	terrain=""
	next_step=now
	clear_rewards()
	host.last.clear()
	for p in host.voices:
		if p.playing and p.get_meta("group")!=3:p.stop()
	schedule()

func clear_rewards():
	rewards.clear()
	release_at=0.
	purchasing=false

func sample(key:String):
	if cache.has(key):return cache[key]
	var region=index[key]
	var clip=Clips.read(pcm,region,44100,true,false)
	if cache.size()>=32:cache.erase(cache.keys()[0])
	cache[key]=clip
	return clip

func schedule():
	due=now+rng.randf_range(15000.,29000.)

func moved(key:String):
	# Retire occasional room details when changing location. Loops fade in the host.
	for p in host.voices:
		if p.playing and p.get_meta("group")==1:p.stop()
	previous_detail=""
	if key=="temple":due=now+rng.randf_range(5200.,10800.)
	elif key in ["inn","brook","cave","market"]:due=now+rng.randf_range(4500.,9500.)
	else:schedule()

func advance(ms:float):
	now=ms
	if not rewards.is_empty() and now>=release_at:
		play(rewards.pop_front())
		if not rewards.is_empty():release_at=now+180.
	if now<due or host.spoken:return
	schedule()
	var choices=DETAILS.get(host.bed,[])
	if choices.is_empty() or not host.levels[1]:return
	var pick=choices[rng.randi_range(0,choices.size()-1)]
	if pick==previous_detail and choices.size()>1:pick=choices[(choices.find(pick)+1)%choices.size()]
	previous_detail=pick
	if pick=="bell":due+=18500.
	# Short, isolated details stay audible without reinstating the continuous hiss.
	var trim=-6. if pick in ["leaf","gust","fire","bird"] else -2.
	play(pick,1,1.,trim)

func variant(key:String,count:int)->String:
	var n=rng.randi_range(0,count-1)
	if n==variants.get(key,-1):n=(n+1+rng.randi_range(0,count-2))%count
	variants[key]=n
	return key+str(n)

func play(key:String, group:=-1, pitch:=1., trim:=0.):
	if host.suspended:return
	if group<0:group=3 if key in BUTTONS else 2
	if host.levels[group]==0 or now-host.last.get(key,-5000.)<COOLDOWN.get(key,80):return
	var actual=variant("page",3) if key=="page" else key
	if not index.has(actual):return
	var target=null
	for p in host.voices:
		if not p.playing:
			target=p
			break
		# A script sound can take a button or a sparse background voice.
		if not target and group==2 and p.get_meta("group")!=2:target=p
	if target==null:return
	host.last[key]=now
	if group==3 or key in ["bow","dig","shovel","robe"]:pitch*=rng.randf_range(.956,1.042)
	if group==1:
		pitch*=rng.randf_range(.92,1.06)
		trim+=rng.randf_range(-2.,0.)
	target.stream=sample(actual)
	target.set_meta("group",group)
	target.set_meta("trim",db_to_linear(trim))
	target.volume_linear=host._gain(group)*db_to_linear(trim)
	target.pitch_scale=pitch
	target.play()

func room(id:int,label:String,entry:int)->String:
	place=id
	terrain=""
	next_step=now
	if "客棧" in label:return "inn"
	if "洛陽" in label or "部落" in label:return "market"
	if "沙漠" in label or "高昌" in label or "白駝" in label:return "desert"
	if "鱷" in label or "五毒" in label or "五仙" in label or "黑龍潭" in label:return "marsh"
	if "冰火" in label or "雪" in label or "云鶴" in label or id in [0,24,39,68]:return "winter"
	if "島" in label or "海邊" in label or "臺灣" in label:return "coast"
	if "廢墟" in label or "破廟" in label or "牢" in label or "地窖" in label or "古墓" in label:return "ruins"
	if "洞" in label or "地道" in label or "迷宮" in label:return "cave"
	if "寺" in label or "宮" in label or "庵" in label or id in [28,43,33,83,93]:return "temple"
	if "崖" in label or "山" in label or id in [8,11,26,35,38,39,68,69]:return "peak"
	if "谷" in label or "潭" in label or "塢" in label or "仙境" in label:return "brook"
	if "居" in label or "莊" in label or "屋" in label or id==70:return "home"
	if entry==12:return "cave"
	return "grove"

# Ground numbers are the original doubled atlas indices, before division by two.
func surface(tile:int,world:bool)->String:
	if world and host.floor_kind=="oar":return "oar"
	if tile<0:return host.floor_kind
	if tile>=710 and tile<=1014:return "snow"
	if tile in [62,64,242,244,300,302] or (tile>=246 and tile<=298):return "sand"
	if tile==0:return host.floor_kind
	if tile>=4 and tile<=60:return "earth"
	if tile>=70 and tile<242:return "grass"
	if world:return "earth"
	if tile in [1058,1060,1062,1244,1246] or (tile>=1138 and tile<=1152):return "wood"
	if tile>=1130 and tile<=1136 and host.bed in ["inn","home"]:return "wood"
	if tile>=1158 and tile<=1174:return "carpet"
	if tile>=614 and tile<=670:return "carpet"
	if tile>=1350 and tile<1390:return "sand" if host.bed=="desert" else "earth"
	if tile>=1024:return "stone"
	return host.floor_kind

func step(tile:=-1,world:=false,running:=false):
	if host.suspended:return
	var ground=surface(tile,world)
	if world and ground!="oar":
		# Short crossings keep the existing bed instead of loading three loops at a border.
		var layer="winter" if ground=="snow" else ("desert" if ground=="sand" else "field")
		if layer!=biome:
			biome=layer
			biome_cells=0
		biome_cells+=1
		if biome_cells==4:host.air(layer)
	if now<next_step and (terrain==ground or terrain==""):return
	if terrain!=ground and now<host.last.get("sole",-1000.)+112.:return
	terrain=ground
	side=1-side
	var boat=ground=="oar"
	next_step=now+(770. if boat else (175. if running else 201.))
	if not host.levels[2]:return
	host.last["sole"]=now
	var key=variant("wood" if ground=="carpet" else ground,4 if boat else 6)
	var trim=-6. if ground=="carpet" else 0.
	if running and not boat:trim+=1.1
	play(key,2,rng.randf_range(.963,1.039)+(0.018 if side else -.014),trim+rng.randf_range(-1.,.2))

func sail(ship:bool):
	biome=""
	biome_cells=0
	place=-1
	terrain=""
	next_step=now+(660. if ship else 235.)

# A completed script instruction can confirm actions that have no presentation
# request, e.g. opening a chest, paying the innkeeper or resting overnight.
func instruction(command:String,args:Array,_result):
	if host.suspended:return
	match command:
		"modifyevent":
			# The two packs use different codes to deactivate a used event.
			var disabled=0 if active_pack=="dragon" else -1
			if args[0]==-2 and args[1]==-2 and args[4]==disabled and OPEN_PICS.has(args[7]):
				var k=OPEN_PICS[args[7]]
				play(k)
				release_at=now+235.
		"rest":play("rest")
		"additemwithouthint":
			if args[0]==174 and args[1]<0:play("pay")
		"join","leaveteam","allleave":refresh_party()

func bind_core(core,pack):
	active_pack=pack
	save_ref=weakref(core.save)
	party=core.save.TeamList.duplicate()
	# Keep any caller-provided trace intact. Never install on the battle API.
	if not core.event.api.tracer.is_valid():core.event.api.tracer=instruction

func refresh_party():
	var state=save_ref.get_ref()
	if not state:return
	var current=state.TeamList
	var before=party
	party=current.duplicate()
	if current.count(-1)<before.count(-1):play("join")
	elif current.count(-1)>before.count(-1):play("part")

func request(req:Dictionary):
	if host.suspended:return
	match req.type:
		"animation":
			var start=int(req.begin)
			if ANIMATION.has(start):play(ANIMATION[start])
		"item_notice":
			var k="get" if req.count>0 else "give"
			if req.item==174:k="coin" if req.count>0 else "pay"
			elif req.item==194 and req.count>0 and active_pack=="original" and place==40:k="wine"
			if purchasing and req.count>0:
				play("pay")
				purchasing=false
				release_at=now+190.
			# Dragon events 27–29 award loot before changing the chest sprite.
			# Wait until the next audio update so the latch can still sound first.
			if req.count>0 and (active_pack=="dragon" or now<release_at or not rewards.is_empty()):
				if k not in rewards:rewards.append(k)
			else:play(k)
		"notice":
			match req.get("kind",""):
				"learn_magic":play("learn")
				"hp","mp","attack","speed","iq":play("heal")
				"ethics","repute":play("study")
		"event_end":purchasing=false
		"ask","confirm":play("prompt")
		"ending":play("ending")
