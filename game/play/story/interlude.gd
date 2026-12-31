extends Node2D
## Presentation only. The event kernel owns the eventual D pictures.
const TYPES={5468:"vow",5722:"wine",5974:"faint",5994:"daze",6010:"rise",6014:"rise",6026:"rise",6228:"palm",6316:"bow",6342:"bow",6420:"splash",6486:"transfer",6702:"reset",6704:"dig",6716:"soil",6820:"spirit",6862:"spirit",6890:"rise",6934:"rise",6988:"rise",7184:"lesson",7208:"light",7536:"meal",7864:"draw"}
const Painting=preload("res://play/story/painting.gd")
var painting
var elapsed=0.
var kind=""
var length=0.
var skip=false
var allowed=false
var count=0
var reduced=false
var overlay:ColorRect
var ink:ShaderMaterial
var waking
var staged=false
var emphasis=1.

func show_painting(u,key,row=[]):
	var art=Painting.new()
	if not art.setup(u,key):
		art.free()
		return false
	painting=art
	add_child(art)
	reduced=u.game.still_panels
	length=art.seconds
	# The handover replaces the middle beat of a continuous three-part
	# shot. Preserve its camera path behind the painting, without replaying
	# the 3D effects or the sound. The next beat starts at the same lens.
	if key=="gift" and not reduced and u.v.get("h3"):
		waking=preload("res://play/story/stage_action.gd").new(u,int(row[1]),count)
		waking.arrange(u,self,row)
	allowed=true
	var t=0.
	while t<length and not skip:
		elapsed=t/length
		art.update(u,elapsed)
		if waking:
			waking.phase=(count+elapsed)/3.
			waking.framing(u)
		if key=="snake" and elapsed>.29 and u.v.geo_nodes.has("g6") and u.v.geo_nodes.g6.visible:
			u.v.geo_nodes.g6.hide()
			u.v.shadow_dirty=true
		await get_tree().process_frame
		t+=get_process_delta_time()
	allowed=false
	if waking:
		waking.finish()
		waking=null
	if key=="snake":
		var sword=u.v.geo_nodes.get("g6")
		if sword:
			sword.hide()
			u.v.shadow_dirty=true
	if art.blackout and not skip and u.game.busy:
		art.update(u,1.)
		await u.game._fade(1.)
	art.hide()
	painting=null
	return true

func show_action(u,req,iteration):
	var events=req.events if req.has("events") else [[req.event,req.begin,req.end]]
	var code=int(events[0][1])
	var v=u.v
	kind=TYPES.get(code,"gate")
	count=iteration
	var key=Painting.at_action(u,code,int(events[0][2]),iteration)
	if key and await show_painting(u,key,events[0]):return
	reduced=u.game.still_panels
	length=clampf((absf(events[0][2]-code)*.5+1.)*.05,.1,2.5)
	var actions=[]
	for pair in events:
		if pair[0]<0:continue
		var prefix="event-%d-"%int(pair[0])
		for row in v._named:
			if row[1].begins_with(prefix) and row[1].trim_prefix(prefix).is_valid_int():
				var id=int(row[1].trim_prefix(prefix))
				if id>=pair[1]/2 and id<=pair[2]/2:
					actions.append(pair)
					break
	if reduced:
		length=minf(.34,length)
		if code==7864:u.game.ensemble.foley.play("draw" if events[0][2]>7912 else "strain")
	elif v.get("h3"):
		if code in [6890,6934,6988]:
			if u.game.pack=="original" and u.place==70 and u.game.story_route.active.get("id",-1)==691:
				waking=preload("res://play/story/awakening.gd").new(u,code,count)
				if code==6890:length=1.72
		elif kind not in ["reset","gate"]:
			staged=true
			waking=preload("res://play/story/stage_action.gd").new(u,code,count)
			length=waking.arrange(u,self,events[0])
	if waking and v.lens_vp and code not in [6934,6988] and kind not in ["daze","faint","lesson"] and (kind!="rise" or code==6890):
		ink=ShaderMaterial.new()
		ink.shader=waking.lens() if staged else preload("res://play/story/awakening.gdshader")
		ink.set_shader_parameter("scene_plate",v.lens_vp.get_texture())
		overlay=ColorRect.new()
		overlay.mouse_filter=Control.MOUSE_FILTER_IGNORE
		overlay.material=ink
		overlay.show_behind_parent=true
		add_child(overlay)
	var t=0.
	var step=-1
	allowed=true
	while t<length and not skip:
		elapsed=t/length
		if not reduced and actions:
			var next=int(elapsed*(events[0][2]-code)*.5)
			if next!=step:
				step=next
				var pics={}
				for e in actions:pics[e[0]]=int(lerpf(e[1],e[2],elapsed)/2)
				v.apply_event_pics(pics)
		if waking:
			position=u.position
			scale=u.scale
			if overlay:
				overlay.position=-u.position/u.scale
				overlay.size=u.get_viewport_rect().size/u.scale
			waking.sample(elapsed,u,ink)
		queue_redraw()
		await get_tree().process_frame
		t+=get_process_delta_time()
	allowed=false
	if waking:
		waking.finish()
		waking=null
	if actions:
		var pics={}
		for e in actions:pics[e[0]]=int(e[2]/2)
		v.apply_event_pics(pics)
	hide()

func _draw():
	if staged and waking:waking.paint(self)

func _exit_tree():
	if waking:waking.finish()
