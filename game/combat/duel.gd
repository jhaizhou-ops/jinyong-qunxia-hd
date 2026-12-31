extends Node2D
const Fighter=preload("res://combat/fighter.gd")
const Art=preload("res://combat/technique.gd")
const Screen=preload("res://combat/air.gdshader")
const Ground=preload("res://combat/ground.gdshader")
const CENTER=Vector2(540,441)
const SIZE=Vector2(1080,882)
static var grass
var patch=Sprite2D.new()
var scene=Node2D.new()
var actor=Fighter.new()
var enemy=Fighter.new()
var fx
var lens
var ground=ShaderMaterial.new()
var hit
var frame=0.
var id=0
var reached=false
var overlay=false
var direction:Vector2
var shadows=Node2D.new()
var duration:float
var start_frame:float
var framing=1.
var frame_center=CENTER

func _init():
	add_child(scene)
	if not grass:
		var im=Image.new()
		preload("res://combat/frame_codec.gd").decode(im,FileAccess.get_file_as_bytes("res://combat/art/garden.bin"))
		grass=ImageTexture.create_from_image(im)
	patch.texture=grass
	patch.position=CENTER
	patch.scale=Vector2.ONE*1.84
	ground.shader=Ground
	ground.set_shader_parameter("lawn",true)
	ground.set_shader_parameter("center",CENTER)
	patch.material=ground
	patch.z_index=-5
	scene.add_child(patch)
	scene.add_child(shadows)
	shadows.z_index=-3
	shadows.draw.connect(draw_shadows)
	scene.add_child(actor)
	scene.add_child(enemy)
	var post=ColorRect.new()
	post.mouse_filter=Control.MOUSE_FILTER_IGNORE
	post.size=SIZE
	post.z_index=11
	lens=ShaderMaterial.new()
	lens.shader=Screen
	post.material=lens
	add_child(post)

func setup(k:int,s:int,d:int,eft:int,tiles:int=2,foe:int=1):
	if fx!=null:fx.free()
	frame=0.
	id=eft
	hit=float(Fighter.catalog.effects[str(id)].settle_frame)
	direction=Fighter.AXES[d]
	var A=Vector2(540.-direction.x*32.,614.)-direction*72.*tiles
	var T=A+direction*144.*tiles
	# Frame using both silhouettes, including the highest weapon pose.
	var extent=[80.,1000.,32.,848.]
	for item in [[k,s,A,d],[foe if k!=foe else 0,-1,T,3-d]]:
		var bank=Fighter.bank(item[0])
		var st=bank[str(item[1])] if bank.has(str(item[1])) else bank[bank.keys()[0]]
		var poses=st.tracks[Fighter.DIRS[item[3]]]
		for pose in poses:
			var dims=pose.get("resize",pose.rect.slice(2))
			var origin=item[2]-Vector2(pose.anchor[0],pose.anchor[1]+pose.dy)
			extent[0]=minf(extent[0],origin.x-12.)
			extent[1]=maxf(extent[1],origin.x+dims[0]+12.)
			extent[2]=minf(extent[2],origin.y-14.)
			extent[3]=maxf(extent[3],origin.y+dims[1]+14.)
			if item[1]==-1:break
	framing=minf(1.,minf(1000./(extent[1]-extent[0]),805./(extent[3]-extent[2])))
	frame_center=Vector2((extent[0]+extent[1])*.5,(extent[2]+extent[3])*.5)
	actor.setup(k,s,d,A,hit,tiles,id)
	enemy.setup(foe if k!=foe else 0,-1,3-d,T,hit,tiles)
	actor.z_index=2 if direction.y>0. else 3
	enemy.z_index=3 if direction.y>0. else 2
	fx=Art.new()
	scene.add_child(fx)
	fx.setup(actor,T,id)
	# Preserve character-specific readings of shared DOS effect slots.
	var pack=Fighter.catalog.packs[str(k)]
	for magic in pack.roles[1 if k in [79,80] else 0][2]:
		var move=Fighter.catalog.magic.get(str(int(magic)),{})
		if move.get("effect",-1)==id and (actor.style==int(move.style) or pack.list.size()==1):
			fx.brushwork.num=int(magic)
			break
	var framing_box=Rect2(Vector2(extent[0],extent[2]),Vector2(extent[1]-extent[0],extent[3]-extent[2])).merge(fx.envelope())
	framing=minf(framing, minf(986./framing_box.size.x,796./framing_box.size.y))
	frame_center=framing_box.get_center()
	start_frame=actor.start-15.
	duration=hit+58.-start_frame
	seek(start_frame)

func reset_lens():
	scene.scale=Vector2.ONE*framing
	scene.position=CENTER-frame_center*framing

func draw_shadows():
	shadows.draw_set_transform(Vector2.ZERO,0.,Vector2(1.,.29))
	for who in [actor,enemy]:
		var lift=maxf(0.,who.foot_lift)
		if who.head==101:lift=maxf(0.,-who.stance_shift.y)
		for j in 9:
			shadows.draw_circle((who.position+Vector2(0.,lift))/Vector2(1.,.29),144.-j*11.+lift*.12,Color(.006,.012,.03,.074*exp(-.012*lift)),true,-1.,true)

func seek(t:float):
	if fx==null:return
	frame=t
	actor.sample(t)
	enemy.sample(-99.)
	var dt=t-hit
	fx.sample(t)
	var a=maxf(0.,dt)
	var heal=id in [0,36]
	var amp=(1.-smoothstep(0.,8.,a)) if dt>=0. and not heal else 0.
	var power=fx.light
	var kick=0.
	if not heal:
		if fx.leading_time>=0. and fx.leading_push>0.:
			kick+=18.*(1.-exp(-1.1*fx.leading_time))*fx.leading_push
			amp=maxf(amp,fx.leading_push*.31)
		kick+=38.*(1.-exp(-1.1*a))*exp(-a*.15)
	enemy.position=enemy.home
	enemy.react(direction,dt,kick,0. if heal else 1.)
	actor.light(fx.lamp,fx.tint,power,fx.dim)
	amp*=fx.path_fx.flash_gain
	enemy.light(fx.lamp,fx.tint,power,fx.dim,amp,fx.legend)
	ground.set_shader_parameter("lamp",fx.lamp)
	ground.set_shader_parameter("hue",Vector3(fx.tint.r,fx.tint.g,fx.tint.b))
	ground.set_shader_parameter("power",power)
	ground.set_shader_parameter("dim",fx.dim)
	ground.set_shader_parameter("flash",amp*.046)
	shadows.queue_redraw()
	var force=fx.path_fx.shock*(1.-smoothstep(0.,13.,a)) if dt>=0. and not heal else 0.
	var zoom=framing*(1.+.055*smoothstep(actor.start,hit,t)*(1.-smoothstep(6.,32.,dt))+.026*force)
	scene.scale=Vector2.ONE*zoom
	scene.position=CENTER-frame_center*zoom+Vector2(6.*cos(a*2.1),4.*sin(2.6*a))*force
	var tf=get_global_transform_with_canvas()
	var screen_size=get_viewport_rect().size
	lens.set_shader_parameter("source",(tf*(scene.transform*fx.dest))/screen_size)
	lens.set_shader_parameter("direction",direction.normalized())
	lens.set_shader_parameter("shock",force*.96)
	lens.set_shader_parameter("radius",fx.radius*tf.x.length()*zoom)
	lens.set_shader_parameter("strength",minf(.83,power*.55+fx.dim*.26))
