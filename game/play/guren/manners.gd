extends Node3D
# Bind matrices and gestures are in model space, forward +Z. The parent is
# the map anchor. No animation can change a collision, event or saved cell.
var neck=Node3D.new()
var age=0.
var seed=0.
var amplitude=.009
var restrained=false
var rig:Skeleton3D
var perch=false
var seat_offset=Vector3.ZERO
var token:Node3D
var host
var watch=0.
var tracking=0.
var attention=0.
var nearby=false
var cool=0.
var wave_time=9.
var greeting=9.
var dialogue=false
var turn_back=false
var contact_yaw=0.
var ambient_left=0.
var walking=false
var pace=0.
var stride_weight=0.
var shuffle=0.
var pivot_weight=0.
var social_yaw=0.
var explain=0.
var listen=0.
var social=0.
var telling=0.
var nodding=0.
var tilt=0.
var offering=false
var handover=0.
var leaving=false
var gesture=Vector3.ZERO # wave, salute, offer
var variant=0
var books=false
var step_amount=0.
var step_time=0.
var reach=0.
var waving_paw=1.
var active=false
var shadow_time=0.
var idle_time=0.
var depart_body:=Transform3D.IDENTITY
var depart_head:=Transform3D.IDENTITY
var previous=Transform3D.IDENTITY
var last_head=Transform3D.IDENTITY

func configure(view,id,still):
 host=weakref(view)
 restrained=still
 books=id=="guide"
 var k=0 if books else int(id)
 variant=k%3
 seed=fposmod(seed+.381966*k,1.)
 waving_paw=1. if books or k%2==0 else -1.

func pulse(t,start,crest,hold,stop):
 return smoothstep(start,crest,t)*(1.-smoothstep(hold,stop,t))

func notice(delta,chosen):
 if not rig or restrained or leaving:return
 if chosen:
  var yaw=wrapf(atan2(delta.x,delta.y)-get_parent().rotation.y,-PI,PI)
  watch=clampf(yaw,-1.12,1.12)
  if not nearby and cool<=0. and not dialogue:
   if absf(yaw)>.5:waving_paw=-signf(yaw) # Keep the raised paw clear of the near cheek.
   wave_time=0.
   cool=15.+seed*9.
  nearby=true
 elif not chosen:
  nearby=false
  watch=0.

func hello(here):
 if not rig or restrained:return
 notice(here,true)
 dialogue=true
 greeting=0.
 cool=18.
 # Finish a wave already in progress before bringing both paws together.
 if wave_time<.16:wave_time=9.
 elif wave_time<1.22:greeting=wave_time-1.22

func give():
 if not restrained and rig:
  offering=true
  # Rapid dialogue can reach the gift before the wave is complete.
  # Lower the arm first; never interpolate across the face.
  if wave_time<.81:wave_time=.81

func release():
 offering=false
 dialogue=false
 nearby=false
 watch=0.
 cool=maxf(cool,7.)

func dirty():
 if host:
  var v=host.get_ref()
  if v:v.shadow_dirty=true

func _process(dt):
 if leaving or not is_visible_in_tree():return
 if restrained:
  if transform!=previous or neck.transform!=last_head:pose()
  return
 var d=minf(.08,dt)
 age+=d
 cool=maxf(0.,cool-d)
 wave_time+=d;greeting+=d
 var camera=get_viewport().get_camera_3d()
 if not dialogue and camera and not camera.is_position_in_frustum(global_position+Vector3.UP*.65):return
 ambient_left-=d
 if ambient_left<0. or dialogue:
  walking=false
  shuffle=0.
  listen=0.
  explain=0.
  social_yaw=0.
 if turn_back:
  var actor=get_parent()
  var angle=wrapf(contact_yaw-actor.rotation.y,-PI,PI)
  var step=clampf(angle,-d*4.8,d*4.8)
  actor.rotation.y+=step
  watch=clampf(watch-step,-1.12,1.12)
  if absf(angle)<.012:turn_back=false
  else:dirty()
 var a=TAU*seed
 var rate=1.33+.26*seed
 var wave=age*rate+a+.18*sin(.73*age+a)
 var lift=.89*sin(wave)+.11*sin(wave*2.-.25)
 var cycle=fposmod(age+19.*seed,20.5+seed*6.)
 var glance=pulse(cycle,1.4,2.28,3.04,4.12)-.57*pulse(cycle,12.,12.82,13.12,13.9)
 var nod=pulse(cycle,15.,15.48,15.63,16.37)
 var dir=1. if seed<.5 else -1.
 var target=1. if dialogue or nearby else 0.
 attention=lerpf(attention,target,1.-exp(-5.6*d))
 tracking=lerpf(tracking,watch if target>0. else 0.,1.-exp(-6.*d))
 var chatting=not dialogue and not nearby and not walking and not offering
 var response=1.-exp(-9.*d)
 stride_weight=move_toward(stride_weight,1. if walking else 0.,d*8.)
 pivot_weight=lerpf(pivot_weight,shuffle,response)
 social=lerpf(social,social_yaw if chatting else 0.,response)
 telling=lerpf(telling,explain if chatting else 0.,response)
 nodding=lerpf(nodding,listen if chatting else 0.,response)
 var bob=absf(sin(TAU*pace))*stride_weight
 var sway=sin(TAU*pace)*stride_weight
 var waving=pulse(wave_time,.06,.42,.81,1.22)
 var salute=pulse(greeting,.05,.43,.76,1.18)*(1.-waving)
 handover=move_toward(handover,1. if offering and wave_time>=1.19 else 0.,d*(2.4 if offering else 3.1))
 var giving=smoothstep(0.,1.,handover)
 var bow=pulse(greeting,.28,.55,.64,.98)*salute*(1.-giving)
 position=seat_offset+Vector3(0.,amplitude*lift+.033*bob-.011*nodding,-.014*bow)
 rotation=Vector3(.076*bow+.028*giving+.026*nodding+.038*stride_weight, .24*social+tracking*(.08 if perch else (.18 if dialogue else .295)),-.012*waving_paw*waving+.041*sway-.021*telling*waving_paw)
 neck.rotation=Vector3(.009*sin(wave)+.116*nodding-.031*telling+.04*nod+.128*bow-.076*attention, .106*dir*glance*(1.-attention)+tracking*.31+.63*social, .048*telling*waving_paw+.042*dir*glance-.057*waving_paw*waving+.024*dir*attention)
 gesture=Vector3(waving*(1.-giving),salute*(1.-giving),giving)
 reach=sin((wave_time-.35)*13.)*waving
 if rig:
  idle_time+=d
  shadow_time+=d
  if not dialogue and not nearby and not active and gesture.length_squared()<.0001 and idle_time<.032:return
  idle_time=0.
  var moving=gesture.length_squared()>.0001 or absf(tracking-watch)>.04 or stride_weight>.01 or pivot_weight>.08 or telling>.08 or nodding>.08
  if (moving and shadow_time>=.032) or (active and not moving):
   dirty()
   shadow_time=0.
  active=moving
  pose()

static func pivot(at:Vector3,b:Basis)->Transform3D:
 return Transform3D(b,at-b*at)

# The wide shoulder pad stays with the coat. Sleeve, forearm and paw
# progressively bend around different pivots so a wave doesn't pinch the cuff.
func arm(i:int,side:float,breast:Transform3D):
 var wave=gesture.x if side==waving_paw else 0.
 var together=gesture.y+gesture.z
 var base=5+i*3
 var chatting=telling if side==waving_paw else telling*.17
 if wave+together<.0001 and (chatting>.003 or stride_weight>.002):
  var swing=.22*side*sin(TAU*pace)*stride_weight
  var angle=swing-.75*chatting
  var lift=Basis(Vector3.UP,-side*.24*chatting)*Basis(Vector3.RIGHT,angle)*Basis(Vector3.BACK,-side*.26*chatting)
  var sleeve=breast*pivot(Vector3(.294*side,.77,0.),lift)
  sleeve.origin+=Vector3(0.,.012,.044)*chatting
  var arm_part=sleeve*pivot(Vector3(.387*side,.57,.006),Basis(Vector3.RIGHT,-.33*chatting))
  rig.set_bone_pose(base,sleeve)
  rig.set_bone_pose(base+1,arm_part)
  rig.set_bone_pose(base+2,arm_part)
  return
 if wave+together<.0001:
  for j in 3:rig.set_bone_pose(base+j,breast)
  return
 var shoulder=Vector3(.294*side,.77,0.)
 var elbow=Vector3(.387*side,.57,.006)
 var wrist=Vector3(.426*side,.49,.01)
 var upper:Basis
 var tip:Basis
 var shift=Vector3.ZERO
 if wave>together:
  var peak=wave*(1. if not perch else .95)
  upper=Basis(Vector3.RIGHT,-.49*peak)*Basis(Vector3.BACK,side*(1.49*peak+.185*reach))
  tip=Basis(Vector3.UP,-side*.37*peak)*Basis(Vector3.RIGHT,-.398*peak)*Basis(Vector3.BACK,side*(2.34*peak+.338*reach))
  shift=Vector3(-.018*side,.043,.116)*peak
 else:
  var grip=gesture.y/maxf(together,.001)
  var fwd=smoothstep(.0,.80,together)
  var inward=smoothstep(.16,1.,together)
  var high=.21 if perch else 0.
  upper=Basis(Vector3.UP,-side*(.14+.115*grip)*inward)*Basis(Vector3.RIGHT,-(1.27+high+.085*grip)*fwd)*Basis(Vector3.BACK,-side*.424*fwd)
  tip=Basis(Vector3.UP,-side*(.66+.32*grip)*inward)*Basis(Vector3.RIGHT,-(1.78+high+.075*grip)*fwd)*Basis(Vector3.BACK,-side*.442*fwd)
  shift=Vector3(-side*(.03+.018*grip)*inward,(.014+.023*grip)*fwd,(.125-.046*grip)*fwd)
 var up=pivot(shoulder,upper)
 up.origin+=shift
 var fore=Transform3D(upper.slerp(tip,.64),Vector3.ZERO)
 fore.origin=up*elbow-fore.basis*elbow
 var paw=Transform3D(tip,fore*wrist-tip*wrist)
 rig.set_bone_pose(base,breast*up)
 rig.set_bone_pose(base+1,breast*fore)
 rig.set_bone_pose(base+2,breast*paw)

func pose():
 if not rig:return
 previous=transform;last_head=neck.transform
 var legs=Transform3D(Basis.IDENTITY,seat_offset)*pivot(Vector3.UP*.46,Basis(Vector3.RIGHT,-1.24 if perch else 0.))
 var chest=transform
 var head=chest*neck.transform*Transform3D(Basis(Vector3.RIGHT,-.164),Basis(Vector3.RIGHT,-.164)*(-neck.position))
 var sway=sin(age*1.53+TAU*seed)
 var follow=.031*sin(TAU*pace)*stride_weight+.008*sway+.16*rotation.x+.063*gesture.x+.047*gesture.z
 rig.set_bone_pose(0,legs);rig.set_bone_pose(1,chest);rig.set_bone_pose(2,head)
 for i in 2:
  var side=2.*i-1.
  var cycle=fposmod(age+seed*11.+i*4.36,11.8+variant*1.46)
  var twitch=pulse(cycle,.02,.116,.132,.32)-.31*pulse(cycle,.25,.37,.39,.62)
  var ear=Basis(Vector3.BACK,side*(twitch*.145+.04*gesture.x))
  rig.set_bone_pose(3+i,head*pivot(Vector3(side*.30,1.45,-.03),ear))
  arm(i,side,chest)
  var flap=-follow*.6-.094*(gesture.x if side==waving_paw else 0.)-.045*gesture.z
  rig.set_bone_pose(11+i,chest*pivot(Vector3(side*.21,.82,.0),Basis(Vector3.BACK,-side*flap)))
  var lower=legs
  var boot=legs
  if not leaving and not perch and (stride_weight>.002 or pivot_weight>.005):
   # The planted paw moves backwards in local space at the same rate as
   # the body advances. Only the other leg lifts. Both settle at rest.
   var phase=fposmod(pace+.5*i,1.)
   var swing=clampf(phase*2.,0.,1.)
   var rise=sin(PI*swing)
   var ahead=(.25+smoothstep(0.,1.,swing)-phase-.5)*.78125
   var turnlift=maxf(0.,sin(age*16.+PI*i))*pivot_weight
   var offset=Vector3(0.,rise*.102*stride_weight+.038*turnlift,ahead*stride_weight)
   lower=Transform3D(Basis.IDENTITY,offset*.52)*pivot(Vector3(side*.185,.32,0.),Basis(Vector3.RIGHT,-offset.z*.44))
   boot=Transform3D(Basis.IDENTITY,offset)*pivot(Vector3(side*.185,.062,0.),Basis(Vector3.RIGHT,-.14*rise*stride_weight))
  elif step_amount>0.:
   var t=clampf((step_time-i*.43)/.57,0.,1.)
   var lift=sin(PI*t)
   var stride=Vector3(0.,lift*.061,(smoothstep(.0,1.,t)-step_time)*step_amount)
   lower=legs*pivot(Vector3(side*.185,.34,0.),Basis(Vector3.RIGHT,-.32*stride.z))
   lower.origin+=stride*.56
   boot=Transform3D(Basis.IDENTITY,stride)*pivot(Vector3(side*.185,.069,.0),Basis(Vector3.RIGHT,-.115*lift))
  rig.set_bone_pose(16+i*2,lower);rig.set_bone_pose(17+i*2,boot)
 var cord=pivot(Vector3(0,.85,.22),Basis(Vector3.RIGHT,-follow*.47))
 rig.set_bone_pose(13,chest*cord)
 rig.set_bone_pose(14,chest*cord*pivot(Vector3(0,.79,.27),Basis(Vector3.BACK,.15*follow+.024*sin(age*2.+seed))))
 rig.set_bone_pose(15,chest*pivot(Vector3(0,.72,-.18),Basis(Vector3.RIGHT,.32*follow)))
 rig.set_bone_pose(20,head*pivot(Vector3(0,1.59,0.),Basis(Vector3.BACK,.013*sway-.11*neck.rotation.z)))
 if token:
  var g=smoothstep(.45,.92,gesture.z)
  token.visible=g>.003
  if token.visible:
   token.position=Vector3(0.,(.806 if books else .820)+(.069 if perch else 0.)-.09*(1.-g),.447-.13*(1.-g))
   token.rotation=Vector3(.24 if books else .07,0.,0.)
   token.scale=Vector3.ONE*maxf(.001,g)*(1. if books else 1.14)

func farewell(t,finish,turn):
 var bow=pulse(t,.01,.285,.355,.64)
 var waving=pulse(t,.50,.91,1.14,1.49)
 var joined=pulse(t,.00,.22,.42,.72)
 gesture=Vector3(waving,joined,0)
 if t==0.:
  depart_body=transform;depart_head=neck.transform
 var p=smoothstep(.0,.17,t)
 position=depart_body.origin.lerp(seat_offset+Vector3(0,-.018*bow,-.035*bow),p)
 rotation=depart_body.basis.get_euler().lerp(Vector3(.113*bow,turn*.1*(1.-finish),-.037*waving_paw*waving),p)
 neck.rotation=depart_head.basis.get_euler().lerp(Vector3(.208*bow-.058*waving,turn*.21*(1.-finish),-.092*waving_paw*waving),p)
 reach=waving*sin((t-.76)*14.4)
 pose()
