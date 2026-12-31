extends RefCounted
## Coordinates are the approved guard's local joints, before registration.
## Keep attacks, travel distance, facing, action points and RNG in KysBattle.
const Fighter=preload("res://combat/fighter.gd")
const Scuff=preload("res://combat/ground_burst.gd")
var bones=PackedVector2Array()
var posed=PackedVector2Array()
var basis=PackedVector4Array()
var offset=PackedVector2Array()
var segments=PackedVector4Array()
var unit
var last_face=-1
var animal=0
var turns=0
var stride_count=1
var floating=false
var last_contact=-1
var ticks=0.
var total=1.
var route=[]
var facing=[]
var end_face=0
var resting_z=0
var distance=0
var force=0.
var weight=0.
var robe=0.
var armed=false
var weapon_hand=8

static func species(k):
	match k:
		98,1212:return 1 # serpent
		100,1216:return 2 # crocodile
		101:return 3 # spider
		102,1211:return 4 # toad
		99:return 5 # snow giant
	return 0

func configure(actor,track,side,speed,manual):
	unit=actor
	animal=species(actor.head)
	resting_z=actor.z_index
	end_face=side
	route=track
	distance=route.size()-1
	weight=smoothstep(18.,105.,speed)
	floating=animal==0 and speed>=78 and distance>=3
	stride_count=ceili(distance/(2.6 if floating else 1.8 if animal==4 else 1.))
	for j in distance:
		var d=track[j+1]-track[j]
		var face=(0 if d.y<0 else 1) if d.x>0 else (2 if d.y<0 else 3)
		if j>0 and face!=facing[-1]:turns+=1
		facing.append(face)
	var pace=lerpf(7.8,5.3,weight) if manual else lerpf(6.,4.4,weight)
	if animal==5:pace+=1.
	total=maxf(9.,distance*pace+minf(4.,turns*1.2)+3.5)
	basis.resize(16)
	offset.resize(16)
	segments.resize(16)
	turn(facing[0])

func turn(side):
	if last_face==side:return
	if side!=unit.face or not unit.guard_only:
		unit.setup(unit.head,-1,side,unit.home,20.,3,-1,true)
	last_face=side
	var f=unit.keyframes[0]
	armed=f.weapon
	weapon_hand=int(f.hand)
	bones.resize(16)
	for j in 16:bones[j]=Vector2(f.bones[j][0],f.bones[j][1])
	for j in 16:
		var joint=bones[j]
		var parent=bones[Fighter.PARENT[j] if j!=15 else weapon_hand]
		segments[j]=Vector4(parent.x,parent.y,joint.x,joint.y)
	var mat=unit.material_body
	robe=1.-smoothstep(64.,148.,absf(bones[11].x-bones[14].x))
	mat.set_shader_parameter("robe",robe)
	mat.set_shader_parameter("segments",segments)
	mat.set_shader_parameter("has_blade",armed)
	mat.set_shader_parameter("height",float(unit.body.texture.get_height()))
	mat.set_shader_parameter("foot_y",float(f.dy))

# Bend the knee on the same side as the painted stance. Fold, never
# stretch, the shin on a swing. Clearance is measured above the ground.
func leg(start,phase,amount,dir,low):
	var hip=posed[start]
	var knee=bones[start+1]
	var foot=bones[start+2]
	var reach=bones[start].distance_to(knee)
	var shin=knee.distance_to(foot)
	var swing=maxf(0.,sin(phase))
	var drive=-cos(phase)*amount
	var lift=swing*(19.+10.*weight+low*12.)*force*(1.-.63*robe)
	var target=foot+dir*drive-Vector2.DOWN*lift
	var v=target-hip
	var dist=clampf(v.length(),absf(reach-shin)+.1,maxf(.11,reach+shin-.08))
	var axis=v.normalized()
	var along=clampf((reach*reach-shin*shin+dist*dist)/(2.*dist),-reach,reach)
	var normal=axis.orthogonal()
	var bend=(knee-bones[start]).dot((foot-bones[start]).normalized().orthogonal())
	var sign0=signf(bend) if absf(bend)>3. else signf(dir.x)
	var folded=hip+axis*along+normal*sign0*sqrt(maxf(0.,reach*reach-along*along))
	posed[start+1]=knee+(folded-knee).limit_length(26.-robe*15.)*minf(1.,force*1.35)
	posed[start+2]=hip+axis*dist

func figure(phase,dir,brake,pivot):
	posed=bones.duplicate()
	var slow=animal==5
	var gain=.76 if slow else 1.
	var low=1. if floating else 0.
	var shoulder=sin(phase)*force
	var push=(18.+weight*14.+low*22.)*force-brake*17.-pivot*8.
	var bend=(10.+10.*cos(phase*2.))*force+brake*13.+pivot*6.
	var pelvis=Vector2(dir.x*(6.*force+shoulder*4.),bend*.56)
	var ribs=Vector2(dir.x*push*gain,bend+low*13.*force)
	posed[0]+=pelvis
	posed[1]+=ribs
	posed[2]+=ribs+Vector2(dir.x*3.,-3.)*force
	for k in 2:
		var sign0=1.-2.*k
		var base=3+k*3
		var arm=cos(phase+.37)*sign0*force
		var swing=dir*arm*(10. if armed else 26.)*gain
		posed[base]+=ribs+swing*.3
		posed[base+1]+=ribs+swing*.82+Vector2(0.,6.)*force
		posed[base+2]+=ribs+swing+Vector2(0.,-8.*absf(arm))
		var index=9+k*3
		posed[index]+=pelvis+dir*(shoulder*sign0*3.)
		var spread=absf(bones[14].x-bones[11].x)
		var amount=lerpf(39.,23.,smoothstep(92.,231.,spread))*force*gain*(1.-.63*robe)
		leg(index,phase+k*PI,amount,dir,low)
	posed[15]=posed[weapon_hand]+(bones[15]-bones[weapon_hand]).rotated(dir.x*(shoulder*.046+brake*.038))
	for j in 16:
		var p=Fighter.PARENT[j] if j!=15 else weapon_hand
		var v=bones[j]-bones[p]
		var w=posed[j]-posed[p]
		var angle=v.angle_to(w) if v.length_squared()>16. else 0.
		if j in [10,11,13,14]:angle=clampf(angle,-.24,.24)*(1.-.74*robe)
		var c=cos(angle)-1.
		var s=sin(angle)
		basis[j]=Vector4(c,-s,s,c)
		offset[j]=posed[p]-bones[p].rotated(angle)
	var mat=unit.material_body
	mat.set_shader_parameter("basis",basis)
	mat.set_shader_parameter("shift",offset)
	mat.set_shader_parameter("skin",true)
	mat.set_shader_parameter("gain",1.)
	mat.set_shader_parameter("impulse",0.)

func sample(time):
	ticks=clampf(time,0.,total)
	var u=ticks/total
	# Start and land on the actual selected cells, with a near-linear middle.
	var ease=minf(.23,2.5/total)
	var t=(u-ease*.5)/(1.-ease)
	if u<ease:t=u*u/(2.*ease*(1.-ease))
	if u>1.-ease:t=1.-(1.-u)*(1.-u)/(2.*ease*(1.-ease))
	var p=clampf(t*distance,0.,distance)
	var j=mini(distance-1,floori(p))
	var frac=p-j
	var pivot=0.
	if j>0 and facing[j-1]!=facing[j]:pivot=1.-smoothstep(0.,.4,frac)
	if j+1<distance and facing[j+1]!=facing[j]:pivot=maxf(pivot,smoothstep(.55,1.,frac))
	turn(facing[j])
	var d=Fighter.AXES[last_face]
	var at=route[j].lerp(route[j+1],frac)
	force=smoothstep(0.,2.8,ticks)*smoothstep(0.,3.4,total-ticks)
	var brake=smoothstep(0.,1.95,total-ticks)*(1.-smoothstep(1.95,5.,total-ticks))
	var phase=t*stride_count*PI
	var step=absf(sin(phase))
	var rise=step*(63. if floating else 9.)*force
	if animal==4:rise=step*73.*force
	if animal in [1,2,3]:rise=step*(3. if animal!=1 else 0.)*force
	unit.airborne=rise
	unit.position=at-Vector2.DOWN*rise
	unit.z_index=2+roundi(at.y*2./202.)*10
	var mat=unit.material_body
	mat.set_shader_parameter("gait",Vector4(phase,force,d.x,float(animal+1)))
	if animal in [0,5]:figure(phase,d,brake,pivot)
	else:mat.set_shader_parameter("skin",false)
	return at

func contact(stage,at,finish=false):
	var n=roundi(stride_count*ticks/total)
	if not finish and (n<=last_contact or unit.airborne>12.):return
	last_contact=n
	var pl=stage.player
	var cell=stage.director.inverse(at)
	var ground=stage.director.life.ground(cell)
	var dir=Fighter.AXES[last_face]
	if pl.scored():pl.mix.foot(unit,at,ground,finish)
	if ground<0 or not stage.director.life.configured:return
	if not finish and ground in [Scuff.RUG,Scuff.PAVING,Scuff.SLATE] and n%2!=0:return
	var gain=.44 if finish or floating else .28
	if animal==5:gain*=1.32
	stage.director.life.burst(cell,dir,Scuff.SCUFF,gain,false,0.,"step%d/%d/%d"%[pl.generation,n,int(finish)])

func settle():
	unit.material_body.set_shader_parameter("gait",Vector4.ZERO)
	unit.airborne=0.
	unit.z_index=resting_z
	unit.setup(unit.head,-1,end_face,unit.home,20.,3,-1,true)
	unit.sample(-99.)
