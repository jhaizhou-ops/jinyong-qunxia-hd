extends Node2D
## Cosmetic, camera-independent events. Local cast clock includes hit stop.
const Burst=preload("res://combat/ground_burst.gd")
const Response=preload("res://combat/hit_response.gd")
const Conditions=preload("res://combat/condition.gd")
const LIMIT=18
var terrain=PackedByteArray()
var texture_map
var floor_view
var pitch
var pl
var stage
var active_marks=[]
var scheduled={}
var generation=-1
var previous=0.
var wind=Vector4.ZERO
var wind_clock=999.
var heard=false
var wet=false
var configured=false
var emissions=0
var peak=0
signal disturbance(at,material,mode,strength)

func bind(host,floor_node,field,step):
	stage=host
	pl=stage.player
	floor_view=floor_node
	pitch=step
	process_priority=2
	# One classification per source tile. Preserve the kernel's x-major
	# layout for effects and transpose only the RGBA texture upload.
	var cells:PackedInt32Array=stage.battle.Bfield
	var classes:={}
	var pixels:=PackedByteArray()
	pixels.resize(4096*4)
	terrain.resize(4096)
	for x in 64:
		for y in 64:
			var index:int=x*64+y
			var tile:=cells[index]
			if not classes.has(tile):
				var kind:int=floor_view.surface(tile,field)
				if kind==0 and (tile in [64,144] or (tile>0 and tile<64 and tile%4==0)):kind=Burst.EARTH
				if tile==988 or tile==1130:kind=Burst.SLATE
				classes[tile]=kind
			var id:int=classes[tile]
			var blocked:=cells[4096+index]>0
			terrain[index]=255 if blocked else id
			var offset:int=(y*64+x)*4
			pixels[offset]=id
			pixels[offset+1]=255 if blocked else 0
			pixels[offset+2]=0
			pixels[offset+3]=255
	var image:=Image.create_from_data(64,64,false,Image.FORMAT_RGBA8,pixels)
	texture_map=ImageTexture.create_from_image(image)
	configured=true

func ground(c):
	if not configured or c.x<0 or c.x>=64 or c.y<0 or c.y>=64:return -1
	var k=terrain[c.x*64+c.y]
	return -1 if k==255 else k

func burst(c,axis,mode,power,main,age,token):
	if scheduled.has(token) or age<0.:return
	scheduled[token]=true
	var id=ground(c)
	if id<0 or age>35.:return
	if active_marks.size()>=LIMIT:
		if not main:return
		var oldest=active_marks.pop_front()
		oldest.hide()
		oldest.queue_free()
	var patch=Burst.new()
	add_child(patch)
	patch.setup(texture_map,terrain,pitch,c,axis,id,mode,power,main,pl.generation*171+53*c.x+771*c.y)
	patch.serial=pl.generation
	patch.launch=pl.elapsed-age
	patch.sample(age)
	active_marks.append(patch)
	peak=maxi(peak,active_marks.size())
	emissions+=1
	disturbance.emit(c,id,mode,power)
	if power>=.9 and (wind_clock>20. or power>wind.w):
		wind=Vector4(c.y,c.x,age,power)
		wind_clock=age
	if id==Burst.WATER and not wet:
		wet=true
		if pl.scored():pl.mix.play("water",pl.project_cell(c.x,c.y),-15.,2)
		else:pl.feedback_sound.play("water",-12.,pl.sound_enabled)
	elif id!=Burst.WATER and not heard and mode!=Burst.SCUFF:
		heard=true
		var tag=["grass","snow","stone","silk","stone","stone","water","earth"][id]
		if pl.scored():
			pl.mix.play(tag,pl.project_cell(c.x,c.y),-16.7+minf(power,1.4)*2.1,2,.86)
			if mode==Burst.FIRE:pl.mix.play("embers",pl.project_cell(c.x,c.y),-17.,1)
		else:pl.feedback_sound.play(tag,-15.+minf(power,1.4)*3.6,pl.sound_enabled)

func select_mode(fx):
	if fx.sequence:
		if fx.code in fx.sequence.FIRE or fx.logical_magic==91:return Burst.FIRE
		if fx.sequence.plan.kind=="frost":return Burst.FROST
		if fx.sequence.plan.kind=="internal":return Burst.PRESS
	var n=fx.brushwork.num
	if n in [66,72,74,92] or fx.brushwork.item==101:return Burst.FIRE
	if n in [8,13,16,17,33,44,79] or fx.brushwork.item==104:return Burst.FROST
	if n in [25,18,11,57,68,91,14,23]:return Burst.PRESS
	var category=Response.category(fx)
	if category=="point" or n==26:return Burst.PIERCE
	if category=="edge":return Burst.CUT
	return Burst.PRESS

func triggers():
	if pl.impacts.is_empty():return
	var fx=pl.impacts[0]
	var n=fx.brushwork.num
	if n<0 and fx.brushwork.item<0 and not fx.sequence:return
	var mode=select_mode(fx)
	var force=Response.force_of(fx)
	var wide=mode in [Burst.FROST,Burst.FIRE,Burst.PRESS] and force>=.91
	var src=pl.current.home
	var at=stage.director.inverse(src)
	var t=pl.elapsed-pl.phase_start-pl.current.takeoff
	if wide and t>=0.:
		burst(at,-fx.dir,Burst.SCUFF,force*.53,false,t,"push")
		var distance=src.distance_to(fx.target_feet)
		var count=clampi(roundi(distance/247.),1,5)
		for i in range(1,count):
			var q=float(i)/count
			var cell=stage.director.inverse(src.lerp(fx.target_feet,q))
			if cell==at or cell==stage.director.inverse(fx.target_feet):continue
			var delay=q*maxf(1.,pl.contact_frame+pl.cue_shift-pl.current.takeoff)
			burst(cell,fx.dir,Burst.SCUFF,force*.4,false,t-delay,"wake"+str(cell))
	if not pl.response.resolved:return
	var total=pl.response.total
	for r in pl.response.records.values():
		if r.code!="hp" or r.value<=0 or r.age<.0 or scheduled.has(r.slot):continue
		var cell=stage.director.inverse(r.actor.home)
		var main=r.fx.primary or total<=2
		var power=clampf(force*.8+.24*r.weight,.6,1.37)
		if mode==Burst.PIERCE:power*=.57
		if not main:
			power*=.38 if r.fx.local_only else (.52 if total>6 else .74)
		var aim=r.fx.dir
		if mode==Burst.CUT:aim=Response.cut_direction(r.fx,aim)
		burst(cell,aim,mode,power,main,r.age,r.slot)
		# A bank or pier transfers heavy impacts to adjoining water.
		if wide and main and ground(cell)!=Burst.WATER:
			for offset in [Vector2i.LEFT,Vector2i.DOWN,Vector2i.RIGHT,Vector2i.UP]:
				var near=cell+offset
				if ground(near)==Burst.WATER:
					burst(near,aim,Burst.PRESS,power*.92,false,r.age,"bank"+str(near))
					break
	# Open water can also be struck by an unoccupied cell of an area technique.
	if wide:
		for wave in pl.impacts:
			if not wave.floor_only or wave.age<0.:continue
			var c=stage.director.inverse(wave.target_feet)
			if ground(c)==Burst.WATER and scheduled.size()<9:
				burst(c,wave.dir,Burst.SCUFF,.74,false,wave.age,"bank"+str(c))

func _process(delta):
	if not configured:return
	var dt=minf(delta,.08)*60.
	if generation!=pl.generation:
		generation=pl.generation
		scheduled.clear()
		heard=false
		wet=false
		previous=pl.elapsed
	var step=maxf(.0,pl.elapsed-previous) if pl.active else dt
	previous=pl.elapsed
	wind_clock+=step
	for j in range(active_marks.size()-1,-1,-1):
		var patch=active_marks[j]
		var age=pl.elapsed-patch.launch if patch.serial==pl.generation and pl.active else patch.clock+dt
		if age>=patch.duration:
			active_marks.remove_at(j)
			patch.hide()
			patch.queue_free()
		else:patch.sample(age)
	if pl.active:triggers()
	if wind.w>0.:
		wind.z=wind_clock
		if wind_clock>62.:wind=Vector4.ZERO
		if floor_view.props:
			floor_view.props.mat.set_shader_parameter("pressure",wind)
			floor_view.props.shadow_mat.set_shader_parameter("pressure",wind)
		if floor_view.site:
			var uv=floor_view.venue.project(Vector2(wind.x,wind.y))
			floor_view.site.stirred=true
			floor_view.site.set_u("battleWind",Vector4(uv.x,uv.y,wind.z,wind.w))
	for i in pl.units:
		var actor=pl.units[i]
		if not actor.has_meta("breath"):
			var state=Conditions.new()
			actor.add_child(state)
			actor.set_meta("breath",state)
		var cell=stage.director.inverse(actor.home)
		actor.get_meta("breath").update_pose(stage,i,ground(cell)==Burst.SNOW,dt)
