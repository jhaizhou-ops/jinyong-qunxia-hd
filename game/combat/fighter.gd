extends Node2D
const Identity=preload("res://combat/identity/library.gd")
const SKIN=preload("res://combat/skin.gdshader")
const PARENT=[0,0,1,1,3,4,1,6,7,0,9,10,0,12,13,8]
const DIRS=["NE","SE","NW","SW"]
const AXES=[Vector2(1,-.5),Vector2(1,.5),Vector2(-1,-.5),Vector2(-1,.5)]
static var catalog: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://combat/data/catalog.json"))
static var tai: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://combat/data/taiji.json"))
static var track_cache={}
static var clipping=JSON.parse_string(FileAccess.get_file_as_string("res://combat/data/cell_clip.json"))
static var registration=JSON.parse_string(FileAccess.get_file_as_string("res://combat/data/registration.json"))
static var retakes=JSON.parse_string(FileAccess.get_file_as_string("res://combat/data/retakes.json"))
# Pose corrections are measured after the approved retakes/registration.
# Original references select the same physical record, including cross-ID refs.
static var original_fit=JSON.parse_string(FileAccess.get_file_as_string("res://combat/data/fit.json"))
static var dragon_fit=JSON.parse_string(FileAccess.get_file_as_string("res://combat/dragon/fit.json"))
# Hand and tip are measured on the final clothed pose, relative to its feet.
# Keying by picture avoids moving other poses in a combo or a mirrored guard.
static var sockets=JSON.parse_string(FileAccess.get_file_as_string("res://combat/identity/sockets.json"))
static var use_fit=true
var fit={}
var crown=410.
var impact_height=217.
var fit_gain=1.
var fit_lift=0.
var launch_gain=1.
var launch_lift=0.
var pose_fit_bound=false
var slot=""
var revisions={}
var retake_active=false
var follow_tip=Vector2.ZERO
static var grid
var body=MeshInstance2D.new()
var material_body=ShaderMaterial.new()
var home=Vector2.ZERO
var direction=Vector2.ZERO
var keyframes=[]
var textures={}
var extra=[]
var style: int
## Whose drawings to show. Differs from style only when a palm art borrows the open-hand cels.
var posed: int
var face: int
var projection:MeshInstance2D
var airborne=0.
var identity=-1
var guard_only=false
var head: int
var spec: Dictionary
var current={}
var breakdown
var custom=false
var custom_index=-1
var contact=Vector2.ZERO
var tip=Vector2.ZERO
var lead=Vector2.ZERO
var grip=Vector2.ZERO
var last_pose=""
var stance_shift=Vector2.ZERO
var takeoff=0.
var flight=4.
var settle=20.
var start=0.
var primary=0
var emission=Vector2.ZERO
var foot_lift=0.
var measured_tip=Vector2.ZERO
var travel_anchor=Vector2.ZERO

static func bank_path(k:int):
	if k>=Identity.FIRST:return Identity.file(k)+".bin"
	return "res://combat/dragon/F%03d.bin"%(k-1000) if k>=1000 else "res://combat/art/F%03d.bin"%k

static func bank(k: int):
	if not track_cache.has(k):
		var path=bank_path(k).get_basename()+".json" if k>=1000 else "res://combat/data/F%03d.json"%k
		track_cache[k]=JSON.parse_string(FileAccess.get_file_as_string(path))
		Identity.orient(k,track_cache[k],bank_path(k))
	return track_cache[k]

func _init():
	if grid==null:
		grid=QuadMesh.new()
		grid.size=Vector2(1200,1200)
		grid.subdivide_width=44
		grid.subdivide_depth=50
	material_body.shader=SKIN
	body.mesh=grid
	body.material=material_body
	add_child(body)

const Bank=preload("res://combat/release/cels.gd")

# Only decode opens a bank. A warmed pose or a deferred guard just needs its path.
func sprite(path:String,f):
	if guard_only:return path
	return Bank.fetch(path,f)

static func decode(path,f):
	var fixed=Identity.correction(path,f)
	var span=fixed if fixed else f.bytes
	var file=FileAccess.open(Identity.ROOT+"fixes.bin" if fixed else path,FileAccess.READ)
	file.seek(int(span[0]))
	var im=Image.new()
	var err=preload("res://combat/frame_codec.gd").decode(im,file.get_buffer(int(span[1])))
	if err!=OK: push_error("Bad actor texture "+path)
	# Suppress only separated edge islands identified outside the performer, including sleeve fragments from the neighbouring cell.
	var crop_id=path.get_file().get_basename()+"/"+f.get("paint_id","")
	for rect in ([] if fixed or not path.begins_with("res://combat/art/") else clipping.get(crop_id,[])):
		im.fill_rect(Rect2i(rect[0],rect[1],rect[2],rect[3]),Color.TRANSPARENT)
	if f.has("resize"):
		# An edge of an adjacent sword can fall inside a rectangular atlas crop.
		var mask=BitMap.new()
		mask.create_from_image_alpha(im,.30)
		var loops=mask.opaque_to_polygons(Rect2i(Vector2i.ZERO,im.get_size()),.52)
		var best=PackedVector2Array()
		var area=0.
		for border in loops:
			var value=0.
			for j in border.size():value+=border[j].cross(border[j-1])
			if absf(value)>area:
				best=border
				area=absf(value)
		if loops.size()>1:
			# Only exclude isolated islands outside the full silhouette.
			for boundary in loops:
				if boundary==best or Geometry2D.is_point_in_polygon(boundary[0],best):continue
				var rect=Rect2i(Rect2(boundary[0],Vector2.ZERO))
				for v in boundary:rect=rect.expand(Vector2i(v))
				rect=rect.grow(2).intersection(Rect2i(Vector2i.ZERO,im.get_size()))
				for x in range(rect.position.x,rect.end.x):
					for y in range(rect.position.y,rect.end.y):
						if not Geometry2D.is_point_in_polygon(Vector2(x,y),best):im.set_pixel(x,y,Color.TRANSPARENT)
		im.fix_alpha_edges()
		im.resize(int(f.resize[0]),int(f.resize[1]),Image.INTERPOLATE_LANCZOS)
	if Identity.reversed_frame(path,f):im.flip_x()
	return im

func setup(k:int,kind:int,facing:int,at:Vector2,hit_frame:float,distance:int=3,effect:int=-1,idle_only=false,cels:int=-1):
	guard_only=idle_only
	current={}
	react(Vector2.ZERO,-1.,0.,0.)
	custom_index=-1
	takeoff=0.
	head=k
	home=at
	position=at
	face=facing
	direction=AXES[face]
	var moves=bank(k)
	style=kind if moves.has(str(kind)) else int(moves.keys()[0])
	spec=moves[str(style)]
	posed=cels if moves.has(str(cels)) else style
	keyframes=moves[str(posed)].tracks[DIRS[face]]
	slot="%d/%d/%s/"%[head,posed,DIRS[face]]
	fit=(dragon_fit if head>=1000 else original_fit).get(slot.trim_suffix("/"),{}) if use_fit else {}
	if head>=Identity.FIRST and use_fit:fit=spec.fit[DIRS[face]]
	crown=fit.get("crown",268. if spec.mode=="beast" else 410.)
	impact_height=fit.get("hit",126. if spec.mode=="beast" else 217.)
	revisions.clear()
	for key in retakes:
		if key.begins_with(slot):
			var rec=retakes[key]
			revisions[key]=[rec,sprite("res://combat/art/retakes.bin",rec)]
	textures.clear()
	extra.clear()
	last_pose=""
	settle=hit_frame
	start=-spec.windup
	flight=clampf(1.5*distance-.5,1.,6.)
	custom=head==5 and style==1
	var path=bank_path(k)
	for f in keyframes:
		textures[int(f.pic)]=sprite(path,f)
	if custom:
		path="res://combat/art/F005-%s.bin"%DIRS[face]
		for f in tai[DIRS[face]]:extra.append([f,sprite(path,f)])
	# Use body cues instead of the last slot, which often shows a guard or fading trail.
	primary=keyframes.size()-1
	var accents={"0/4":1,"1/3":4,"2/1":3,"3/2":1,"4/3":5,"9/1":4,"10/1":4,"11/2":3,"12/1":4,"13/1":3,"14/1":3,"15/4":3,"16/1":2,"19/2":3,"21/2":2,"23/2":2,"25/4":3,"27/1":3,"29/3":2,"31/2":3,"35/2":2,"38/1":5,"43/2":1,"46/1":2,"53/1":2,"53/4":1,"59/2":1,"62/4":1,"98/4":2,"100/4":2,"102/4":1}
	primary=mini(primary,accents.get("%d/%d"%[head,posed],primary))
	if head>=1000:
		for i in keyframes.size():
			if keyframes[i].get("accent",false):primary=i
	# Attack lands on the strongest pose, with time for travel on ranged moves.
	takeoff=clampf(start+2.*keyframes[primary].begin,maxf(start+4.,start+primary*1.28),maxf(0.,start+primary*1.28))
	if primary==keyframes.size()-1 and primary==1:takeoff=0.
	if head==2 and style==1:takeoff=-1.
	breakdown=preload("res://combat/breakdowns.gd").new(self)
	if effect<0:effect=int(spec.demo) if head>=1000 else int(catalog.packs[str(head)].list[str(style)])
	preload("res://combat/delivery.gd").align_move(self,effect)
	if guard_only:
		sample(-99.)
		return
	# Sample the actual pose once. These sockets also work when seeking backward or skipping frames.
	sample(takeoff)
	launch_gain=fit_gain
	launch_lift=fit_lift
	emission=contact-home
	measured_tip=position+tip-home
	follow_tip=position+breakdown.other_tip-home
	travel_anchor=emission
	if posed==0 and head in [0,17,28,45]:
		var release=keyframes.back()
		travel_anchor=registered_point(release,5).lerp(registered_point(release,8),.5)+stance_shift
	if (head==59 and style==2) or (head==1 and style==3):
		sample(settle-7.)
		follow_tip=position+(breakdown.other_tip if head==59 else tip)-home
	sample(start-1.)

func set_tex(id:String,f,tex,scale_art:float):
	if last_pose==id:return
	last_pose=id
	if tex is String:tex=Bank.fetch(tex,f)
	body.texture=tex
	material_body.set_shader_parameter("dims",tex.get_size())
	material_body.set_shader_parameter("origin",Vector2(f.anchor[0],f.anchor[1]))
	material_body.set_shader_parameter("scale_art",scale_art)
	material_body.set_shader_parameter("side",direction.x)
	material_body.set_shader_parameter("skin",false)
	material_body.set_shader_parameter("has_blade",false)

func tai_frame(t:float):
	var times=[-14.,-12.5,minf(-10.,-5.-flight),-4.-flight,-2.-flight,-flight,1.,4.,6.,8.,16.-flight,18.-flight,20.-flight,26.,32.,35.]
	custom_index=-1
	if t<38.:
		for i in times.size():
			if t>=times[i]:custom_index=i
	if t>=29. and t<32.:custom_index=7
	var idx=custom_index
	if idx<0:
		var f=keyframes[0]
		set_tex("stand",f,textures[int(f.pic)],1.)
	else:
		var row=extra[idx]
		set_tex("tai%d"%idx,row[0],row[1],row[0].scale)
	var item=extra[maxi(idx,0)][0]
	grip=Vector2(item.cup[0],item.cup[1])
	var phase=0 if t<6. else 1
	var release=extra[5 if phase==0 else 12][0].cup
	lead=Vector2(release[0],release[1])
	tip=lead
	var off=Vector2(direction.x,direction.y*.63)
	stance_shift=-off*(66. if flight==1. else 13.)*smoothstep(-14.,-5.,t)*(1.-smoothstep(31.,38.,t))
	contact=home+stance_shift+grip

func point(f,i):
	return Vector2(f.bones[i][0],f.bones[i][1]-f.dy)

func pose(f,phase:float,strength:float):
	var side="in" if phase<0 else "out"
	var id=str(f.pic)+side
	if last_pose!=id:
		set_tex(id,f,textures[int(f.pic)],1.)
		var basis=PackedVector4Array()
		var shift=PackedVector2Array()
		var seg=PackedVector4Array()
		var co=f[side]
		for i in 16:
			var p=f.bones[PARENT[i] if i!=15 else int(f.hand)]
			var j=f.bones[i]
			seg.append(Vector4(p[0],p[1],j[0],j[1]))
			basis.append(Vector4(co[i*6],co[i*6+1],co[i*6+2],co[i*6+3]))
			shift.append(Vector2(co[i*6+4],co[i*6+5]))
		material_body.set_shader_parameter("segments",seg)
		material_body.set_shader_parameter("basis",basis)
		material_body.set_shader_parameter("shift",shift)
		material_body.set_shader_parameter("height",body.texture.get_height())
		material_body.set_shader_parameter("foot_y",float(f.dy))
		material_body.set_shader_parameter("skin",true)
		material_body.set_shader_parameter("has_blade",f.weapon)
	material_body.set_shader_parameter("gain",absf(phase))
	material_body.set_shader_parameter("impulse",strength)
	grip=point(f,int(f.hand))
	tip=point(f,15)
	for i in [int(f.hand),15]:
		var co=f[side]
		var p=point(f,i)+Vector2(0.,f.dy)
		var dx=co[i*6]*p.x+co[i*6+1]*p.y+co[i*6+4]
		var dy=co[i*6+2]*p.x+co[i*6+3]*p.y+co[i*6+5]
		var adjust=Vector2(dx,dy)*absf(phase)+Vector2(direction.x*12,4)*strength
		if i==15:tip+=adjust
		else:grip+=adjust
	body.position=Vector2(0.,-f.dy)

func registered_point(frame,i):
	var delta=correction(str(int(frame.pic)))
	return point(frame,i)*delta[0]+Vector2(0.,delta[1])

func correction(key):
	if fit.is_empty():return [1.,0.]
	return fit.poses.get(key,[1.,0.])

func sample(t:float):
	# This affine transform affects the costume and sockets, never the tile,
	# footwork, takeoff clock, projectile distance or the world-space recoil.
	breakdown.other_tip=Vector2.ZERO
	registered_pose(t)
	var key=last_pose.trim_suffix("out").trim_suffix("in").trim_suffix(".0")
	pose_fit_bound=not fit.is_empty() and fit.poses.has(key)
	var delta=correction(key)
	fit_gain=delta[0]
	fit_lift=delta[1]
	var shift=Vector2(0.,fit_lift)
	body.scale*=fit_gain
	body.position=body.position*fit_gain+shift
	grip=grip*fit_gain+shift
	tip=tip*fit_gain+shift
	lead=lead*fit_gain+shift
	breakdown.other_tip=breakdown.other_tip*fit_gain+shift
	var marks=sockets.get(slot+key) if use_fit else null
	if marks:
		if marks[0]!=null:
			grip=Vector2(marks[0][0],marks[0][1])
			lead=grip
		if marks[1]!=null:tip=Vector2(marks[1][0],marks[1][1])
	contact=position+grip

func registered_pose(t:float):
	body.scale=Vector2.ONE
	raw_pose(t)
	if custom:return
	var tag=slot+last_pose.trim_suffix("out").trim_suffix("in")
	retake_active=revisions.has(tag)
	if retake_active:
		var cel=revisions[tag]
		var rec=cel[0]
		body.texture=Bank.fetch(cel[1],rec) if cel[1] is String else cel[1]
		body.position=Vector2.ZERO
		material_body.set_shader_parameter("dims",body.texture.get_size())
		material_body.set_shader_parameter("origin",Vector2(rec.anchor[0],rec.anchor[1]))
		material_body.set_shader_parameter("scale_art",rec.scale)
		material_body.set_shader_parameter("skin",false)
		material_body.set_shader_parameter("has_blade",false)
		current={"action":"补正","hand":8,"weapon":rec.weapon}
		grip=Vector2(rec.points[0][0],rec.points[0][1])
		tip=Vector2(rec.points[1][0],rec.points[1][1])
		breakdown.other_tip=Vector2(rec.points[2][0],rec.points[2][1]) if rec.points.size()==3 else tip
	var reg=registration.get(tag) if head<1000 else [spec.get("scale",1.),0.]
	if reg!=null:
		var scale_by=float(reg[0])
		body.scale=Vector2.ONE*scale_by
		body.position=body.position*scale_by+Vector2(0.,reg[1])
		grip=grip*scale_by+Vector2(0.,reg[1])
		tip=tip*scale_by+Vector2(0.,reg[1])
		breakdown.other_tip=breakdown.other_tip*scale_by+Vector2(0.,reg[1])
	contact=position+grip

# Dragon F078 has a crouch, a vertical take-off and a horizontal flying
# claw. Its last cel must return through the landing pose instead of being
# held at ankle height through recovery.
func flying_claw(t):
	var lift=takeoff-7.
	var land=settle+11.
	var air=clampf((t-lift)/maxf(1.,land-lift),0.,1.)
	var push=smoothstep(lift,takeoff+3.,t)*(1.-smoothstep(settle-1.,land,t))
	var gather=smoothstep(start,lift,t)*(1.-smoothstep(lift,takeoff,t))
	var reach=clampf((flight-1.)*38.,0.,163.)
	var idx=0
	if t>=start+2. and t<land+9.:
		idx=1
		if t>=lift and t<land-1.:idx=2
		if t>=takeoff-1. and t<settle+3.:idx=3
	foot_lift=4.*air*(1.-air)*(176.+reach*.18)
	stance_shift=direction*(push*reach-gather*23.)+Vector2.UP*foot_lift
	current=keyframes[idx]
	var weight=-.44*gather+.32*push
	pose(current,weight*.37,weight)
	lead=grip
	position+=stance_shift

func raw_pose(t:float):
	position=home
	body.position=Vector2.ZERO
	foot_lift=0.
	stance_shift=Vector2.ZERO
	if head==1078 and style==1 and keyframes.size()==4 and not guard_only:
		flying_claw(t)
		return
	if not breakdown.key.is_empty():
		breakdown.apply(self,t)
		return
	if custom:
		tai_frame(t)
	else:
		var n=keyframes.size()
		var ending=maxf(settle+8.,start+spec.count*2.+4.)
		var attack_end=maxf(takeoff+maxf(5.,maxi(0,n-1-primary)*1.64),minf(settle, takeoff+spec.count))
		var idx=0
		var phase=0.
		if t>=start and t<ending+9.:
			var tm=0.
			if t<takeoff:
				var prep=clampf((t-start)/maxf(.1,takeoff-start),0.,1.)
				# Keep each wind-up readable. The last cel only appears as force is released.
				tm=primary*prep
				if tm>primary-1.:
					tm=primary-1.+.49*pow(tm-primary+1.,1.65)
			elif t<attack_end:
				tm=primary+maxi(0,n-1-primary)*(t-takeoff)/(attack_end-takeoff)
			else:
				tm=n-1+smoothstep(ending-3.,ending+9.,t)
			idx=roundi(tm)
			phase=(tm-idx)*1.8
			if idx==n:idx=0; phase=0.
		current=keyframes[idx]
		var seconds=t-takeoff
		var windup=smoothstep(start,takeoff-1.,t)*(1.-smoothstep(takeoff-1.,takeoff+1.,t))
		var follow=smoothstep(-1.8,1.,seconds)*(1.-smoothstep(3.,ending-takeoff+7.,seconds))
		# First overshoot and softer settling after a grounded impact.
		if seconds>=0.:follow*=1.+.31*sin(seconds*.68)*exp(-seconds*.115)
		var pace=(1.22 if spec.mode in ["kick","leap","saber"] else (.64 if spec.mode in ["music","utility","finger"] else 1.))
		var impulse=(-windup*.64+follow*.66)*pace
		if spec.mode=="beast":impulse*=1.68
		if head in [8,13,38,53] and t>takeoff:impulse+=.22*sin(seconds*.88)*follow
		stance_shift=direction*impulse*14.
		if n==3:
			# At a planted halt the body turns over the feet.
			stance_shift*=.42 if spec.mode in ["fist","sword","saber"] else .78
		phase*=.86
		if n<=3:
			# Separate loading and follow-through in short source animations.
			if idx==n-1 and seconds>2. and t<ending-3.:
				phase=.33*smoothstep(2.,16.,seconds)+.066*sin(seconds*.36)
			if idx==0 and t>=start and t<takeoff-2.:phase-=.27*windup
		if t>takeoff+1. and idx==n-1:phase=maxf(phase,.12*smoothstep(3.,13.,seconds))
		if n<=3 and idx==n-1 and seconds>=0.:
			# Hold the impact, then recover without snapping back to the full reach.
			phase=.12*smoothstep(1.,6.,seconds)+.58*smoothstep(ending-9.,ending+3.,t)
		if n==3 and ending+1.<=t and t<ending+5. and spec.mode in ["fist","finger","utility"]:
			var middle=keyframes[1]
			if "过顶" not in middle.action and "举" not in middle.action and "跳" not in middle.action:
				current=middle
				phase=-.44*smoothstep(ending+1.,ending+5.,t)
		if spec.mode=="beast":phase*=.62
		# A blade held with both hands turns as a rigid unit rather than pulling the two wrists apart.
		if current.has("replacement"):phase*=.62
		pose(current,phase,impulse)
		if spec.mode=="leap" and t>=start and t<takeoff+6.:
			var u=smoothstep(takeoff-8.,takeoff,t)*(1.-smoothstep(takeoff,takeoff+6.,t))
			var air=clampf((t-takeoff+9.)/12.,0.,1.)
			foot_lift=86.*4.*air*(1.-air)
			stance_shift+=Vector2(direction.x*42.*u,-foot_lift)
		if spec.mode=="kick":
			stance_shift.x+=direction.x*23.*follow
		if head==58 and not current.weapon:grip=point(current,5)
		lead=point(keyframes[primary],int(keyframes[primary].hand))
		contact=home+stance_shift+grip
	position+=stance_shift

func light(at:Vector2,col:Color,intensity:float,dim:float,hit:float=0.,response=null):
	material_body.set_shader_parameter("residue",response.accent if response!=null else 0.)
	material_body.set_shader_parameter("pulse_clock",response.dt if response!=null else 0.)
	material_body.set_shader_parameter("element",response.reaction if response!=null else 0)
	material_body.set_shader_parameter("light_at",(at-position-body.position)/body.scale)
	material_body.set_shader_parameter("tint",Vector3(col.r,col.g,col.b))
	material_body.set_shader_parameter("level",intensity)
	material_body.set_shader_parameter("shadow",dim)
	material_body.set_shader_parameter("hit",hit)


func react(dir:Vector2,dt:float,kick:float,weight:float):
	var delayed=0.
	var lag=0.
	if dt>=0. and dt<24.:
		delayed=sin(dt*.32)*exp(-dt*.145)*weight
		lag=sin((dt-1.)*.4)*exp(-dt*.16)*weight
	var recoil=Vector2(dir.x,dir.y*.55)
	var rib=recoil*minf(kick*1.37,34.)+Vector2(0,6.*delayed)
	var pelvis=recoil*minf(kick*.34,10.)+Vector2(0,12.*delayed)
	var head_drift=recoil*(lag*13.)
	material_body.set_shader_parameter("shoulder",rib)
	material_body.set_shader_parameter("hip",pelvis)
	material_body.set_shader_parameter("head_lag",head_drift)

func clear_impact():
	body.mesh=grid
	body.show()
	material_body.set_shader_parameter("break_tick",-1.)
	material_body.set_shader_parameter("glint",0.)
	material_body.set_shader_parameter("scar",0.)

func fragment(time,point,drive,key,crowded):
	if time>=71.:
		body.hide()
		return
	var shards=preload("res://combat/shatter.gd").mesh(crowded)
	if body.mesh!=shards:
		body.mesh=shards
		material_body.set_shader_parameter("scatter_seed",float(key))
		material_body.set_shader_parameter("drive",drive/body.scale)
		material_body.set_shader_parameter("scatter_ground",(home.y-position.y-body.position.y)/body.scale.y)
		material_body.set_shader_parameter("contact_at",(point-position-body.position)/body.scale)
	material_body.set_shader_parameter("break_tick",time)
