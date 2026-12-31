extends ColorRect
## A full-viewport plate, independent of the safe-area transform of the HUD.
## The only timeline owner is the active story interlude.
# Only the chosen view's compressed illustration is decoded. No textures
# are retained by the event table once the interlude leaves the scene tree.
static var library:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://play/story/illustrations.json"))
const THEMES=["blade","snow","oath","memory","ink","jade","power","wind"]
var spec:Dictionary={}
var seconds=0.
var sounds=[]
var blackout=false

static func lookup(edition,event,token):
	return library.events.get(edition+"/"+str(event),{}).get(token,"")

const DIR="res://play/story/plates/"
const PLATES=["snake","grove","go","gift"]
const SECONDS=[2.32,2.16,2.72,3.24]
const SOUNDS=[
	[[.08,"draw",.94,0.],[.34,"stone2",.73,-6.]],
	[[.03,"leaf",.84,0.],[.33,"gust",.69,-7.]],
	[[.10,"robe",.92,-4.],[.46,"gust",.78,-7.]],
	[[.07,"heal",.78,-4.],[.53,"bell",1.17,-7.]]
]
var plate=""
var index=0
var track=0
var file=""
var art:ImageTexture
var ink=ShaderMaterial.new()
var still=false
var last_size=Vector2.ZERO

static func at_action(u,code,end,iteration):
	var id=u.game.story_route.active.get("id",-1)
	var orig=u.game.pack=="original"
	if code==7864 and end==7964 and u.place==46 and id==(640 if orig else 320):return "snake"
	if code==5974 and orig and u.place==49 and id==37:return "grove"
	if code==6486 and iteration==1 and u.place==53 and id==(534 if orig else 599):return "gift"
	return ""

static func after_line(u,beat):
	if u.world or u.classic or u.place!=53 or beat.is_empty():return false
	var route=u.game.story_route.active
	# The entire last page of Xuzhu's decision must have been dismissed.
	# Branch indices differ; match the exact shipped line fingerprint.
	if u.game.pack=="original":return route.get("id")==534 and beat[0]=="bc4596b536a5bca261"
	return route.get("id")==599 and beat[0]=="70b9658e41b02ac4b8"

func setup(u,key):
	plate=key
	index=PLATES.find(key)
	if index<0:
		spec=library.art.get(key,{})
		if spec.is_empty():return false
		index=4+THEMES.find(spec.theme)
		seconds=spec.duration
		sounds=[[.19,spec.cue[0],spec.cue[1],spec.cue[2]]]
	else:
		seconds=SECONDS[index]
		sounds=SOUNDS[index]
	still=u.game.still_panels
	z_index=120
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	ink.shader=preload("res://play/story/painting.gdshader")
	blackout=key=="grove" or spec.get("blackout",false)
	ink.set_shader_parameter("blackout",blackout)
	ink.set_shader_parameter("scene_id",index)
	ink.set_shader_parameter("still",still)
	material=ink
	var prepared=u.game.v2_entry.illustration if "v2_entry" in u.game else null
	if not layout(u.get_viewport_rect().size,prepared):return false
	ink.set_shader_parameter("moment",0.)
	return true

static func _variant(key:String,settings:Dictionary,aspect:float) -> String:
	var variant=key
	if not settings.is_empty():
		if settings.vertical and aspect<.92:variant+="_v"
		elif settings.get("wide",false) and aspect>1.23:variant+="_w"
	elif key=="snake":
		if aspect>1.37:variant="snake_w"
		elif aspect<.78:variant="snake_v"
	elif key in ["go","gift"] and aspect<.88:variant+="_v"
	return variant

static func opening_path(edition:String,event:int,window:Vector2) -> String:
	if window.x<1 or window.y<1:return ""
	var choices:Dictionary=library.events.get(edition+"/"+str(event),{})
	if choices.size()!=1:return ""
	var key:String=choices.values()[0]
	if not library.art.has(key):return ""
	return DIR+_variant(key,library.art[key],window.aspect())+".bin"

func layout(window:Vector2,prepared=null):
	if window.x<1 or window.y<1:return false
	var aspect=window.x/window.y
	var variant=_variant(plate,spec,aspect)
	if file!=variant:
		var path=DIR+variant+".bin"
		var image:Image=prepared.take(path) if prepared else null
		if not image:
			image=Image.new()
			if not FileAccess.file_exists(path) or image.load_webp_from_buffer(FileAccess.get_file_as_bytes(path))!=OK:
				push_warning("Missing story painting "+path)
				if not art:return false
				image=null
		if image:
			art=ImageTexture.create_from_image(image)
			ink.set_shader_parameter("painting",art)
			file=variant
	size=window
	last_size=window
	var src=art.get_size().aspect()
	var span=Vector2(minf(1.,aspect/src),minf(1.,src/aspect))
	var focus=Vector2(.5,.5)
	match file:
		"gift":focus=Vector2(.421,.399)
		"gift_v":focus=Vector2(.457,.464)
		"grove":focus=Vector2(.486,.466)
		"go":focus=Vector2(.495,.521)
		"go_v":focus=Vector2(.493,.545)
		"snake":focus=Vector2(.558,.456)
		"snake_v":focus=Vector2(.527,.476)
	if not spec.is_empty():
		var at=spec.get("focus",[.5,.5])
		if variant!=plate:at=spec.get("alternate",[.5,.5])
		focus=Vector2(at[0],at[1])
	var start=(focus-span*.5).clamp(Vector2.ZERO,Vector2.ONE-span)
	ink.set_shader_parameter("crop",Vector4(start.x,start.y,span.x,span.y))
	ink.set_shader_parameter("portrait",file.ends_with("_v"))
	return true

func update(u,t):
	var window=u.get_viewport_rect().size
	if window!=last_size:layout(window)
	ink.set_shader_parameter("moment",t)
	var cues=sounds
	while track<cues.size() and t>=cues[track][0]:
		var cue=cues[track]
		u.game.ensemble.foley.play(cue[1],2,cue[2],cue[3])
		track+=1
