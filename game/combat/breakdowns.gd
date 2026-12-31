extends RefCounted
## Explicit cel changes, indexed in 60 Hz ticks relative to the effect start.
## Integer IDs address the original pose sequence. Letters address the extra painted cels.
static var table=JSON.parse_string(FileAccess.get_file_as_string("res://combat/data/breakdowns.json"))
var painted=[]
var track=[]
var index=-1
var key=""
const boot=[Vector2(147,-376),Vector2(163,-335),Vector2(-163,-352),Vector2(-135,-296)]
const high=[Vector2(45,-690),Vector2(-42,-622),Vector2(34,-653),Vector2(-79,-584)]
const low=[Vector2(254,-291),Vector2(-113,-230),Vector2(146,-349),Vector2(-161,-230)]
var other_tip=Vector2.ZERO

var cue=0.
const Score=preload("res://combat/cadence.gd")
var cadence

func _init(a):
	var slot="%d/%d/%s"%[a.head,a.posed,a.DIRS[a.face]]
	if Score.table.has(slot) and slot!="25/0/SW":
		cadence=Score.new()
		cadence.build(self,a,slot)
		return
	if not table.has(slot):return
	key="%d/%d"%[a.head,a.posed]
	# Palm arts keep the clock of the punch they replace: gather, then push on the same launch frame.
	if a.posed!=a.style:key="0/palm"
	var n=a.keyframes.size()
	var launch=a.settle-a.flight
	var u=a.start
	var recover=a.settle+3.
	match key:
		"0/1":track=[[-12,0],[-10,"A"],[-8,1],[-6,"B"],[-4,2],[1,"B"],[5,1],[launch-5,"B"],[launch-2,"C"],[launch,3],[recover+3.,"C"],[recover+6.,"A"],[recover+9.,0]]
		"2/1":track=[[-10,0],[-9,1],[-7,2],[-5,"A"],[-3,"B"],[-1,"C"],[0,3],[4,"C"],[6,"B"],[8,"A"],[maxf(10.,launch-5.),"B"],[launch-2.,"A"],[launch,4],[recover+3.,5],[recover+9.,0]]
		"1/3":track=[[-10,0],[-9,1],[-8,"A"],[-6,2],[-4,3],[-2,"B"],[0,4],[3,5],[7,"C"],[13,6],[20,10],[29,"A"],[39,1],[45,0]]
		"59/2":track=[[-8,0],[-7,"A"],[-5,"B"],[-3,"C"],[0,1],[6,3],[15,8],[22,3],[29,5],[36,"A"],[43,0]]
		"0/0":track=[[u,0],[-8,"A"],[-6,1],[-4,"B"],[-2,"C"],[0,2],[8,"C"],[12,"B"],[16,"A"],[20,0]]
		"0/palm":track=[[-12,0],[-10,"A"],[-7,1],[launch-5,"B"],[launch-2,"C"],[launch,2],[recover+3.,"C"],[recover+6.,"A"],[recover+9.,0]]
		"0/2":
			track=[[u,0],[-8,"A"],[-6,1],[-3,"B"],[0,"C"],[6,2],[recover,"A"],[recover+6.,0]]
			# NW 114 repeats the raised blade. Hold the drawn thrust until recovery.
			if a.face==2:track.remove_at(5)
		"0/3":track=[[u,0],[-8,"A"],[-6,1],[-3,"B"],[0,2],[8,"C"],[recover,"A"],[recover+6,0]]
		"0/4":track=[[u,0],[-12,"A"],[-9,"B"],[-6,"C"],[0,1],[8,"B"],[13,2],[recover,"A"],[recover+8,0]]
		"2/0":track=[[u,0],[-7,"A"],[-5,1],[-3,"B"],[-1,"C"],[0,2],[10,"B"],[17,"A"],[21,0]]
		"5/2":track=[[u,0],[-7,"A"],[-6,1],[-4,2],[-2,"B"],[0,"C"],[4,3],[recover,"B"],[recover+5,"A"],[recover+11,0]]
		"6/2":track=[[u,0],[-9,"A"],[-7,1],[-5,2],[-2,"B"],[0,3],[5,"C"],[recover,"B"],[recover+6,"A"],[recover+11,0]]
		"7/2":track=[[u,0],[-9,"A"],[-6,"B"],[-2,"C"],[0,1],[recover,"C"],[recover+3,"B"],[recover+7,"A"],[recover+11,0]]
		"9/0","17/0","25/0":
			track=[[u,0],[u+2,"A"],[u*.5,"B"],[-2,"C"],[0,1],[9,"B"],[15,"A"],[20,0]]
		"28/0","45/0":
			track=[[u,0],[u+2,"A"],[-4,"B"],[0,"C"],[5,1],[recover,"C"],[recover+4,"B"],[recover+8,"A"],[recover+11,0]]
		"28/1","54/1":
			track=[[u,0],[u+1,"A"],[u*.48,"B"],[launch-4,"C"],[launch,1],[recover,"C"],[recover+4,"B"],[recover+7,"A"],[recover+10,0]]
		"50/1":
			track=[[u,0],[-12,"A"],[-8,1],[-5,"B"],[-2,"C"],[0,2],[19,"C"],[24,"B"],[28,1],[34,"A"],[40,0]]
		"101/1":track=[[u,0],[-6,"A"],[-1,"B"],[3,1],[12,"C"],[15,"A"],[21,0]]
		_:key="";return
	# The legacy SW poison cel turns toward the other side. Keep the corrected forward thrust.
	if key=="25/0" and a.face==3:
		track=[[u,0],[-8,"A"],[-4,"B"],[0,"C"],[10,"B"],[15,"A"],[20,0]]
	for rec in table[slot]:
		if rec==null:painted.append(null)
		else:painted.append([rec,a.sprite("res://combat/art/breakdowns.bin",rec)])
	if slot=="25/0/SW" and Score.table.has(slot):
		var blue=Score.table[slot][0]
		painted.append([blue,a.sprite("res://combat/art/interposes.bin",blue)])
		track.insert(track.size()-1,[18,"D"])
		track[-1][0]=23
	for i in range(track.size()-1,-1,-1):
		var id=track[i][1]
		if id is String and painted["ABCD".find(id)]==null:track.remove_at(i)
	a.takeoff=launch if key in ["0/1","0/palm","28/1","54/1"] else 0.
	a.primary={"0/1":3,"1/3":4,"2/1":3,"59/2":1,"0/4":1}.get(key,n-1)

func apply(a,t):
	if cadence:
		cadence.perform(self,a,t)
		return
	var i=0
	for j in track.size():
		if t<track[j][0]:break
		i=j
	cue=track[i][0]
	var dt=t-cue
	var id=track[i][1]
	var fire=t-a.takeoff
	var press=(1.-smoothstep(3.,15.,fire))*smoothstep(-3.,.5,fire)
	# Long holds have a visible breath and a late weight transfer, tied to takeoff.
	var wait=smoothstep(minf(a.start+3.,a.takeoff-5.),a.takeoff-4.,t)*(1.-smoothstep(a.takeoff-4.,a.takeoff,t))
	var load=smoothstep(a.start,-4.,t)*(1.-smoothstep(-4.,-.5,t))
	var weight=.52*press-.34*load-.32*wait
	a.stance_shift=a.direction*weight*12.
	if a.head==2:a.stance_shift+=a.direction*18.*smoothstep(-6.,0.,t)*(1.-smoothstep(a.settle,a.settle+9.,t))
	if a.head==59:a.stance_shift=Vector2.ZERO
	if a.head==101:
		var leap=clampf((t+4.)/14.,0.,1.)
		a.stance_shift=a.direction*103.*smoothstep(-5.,5.,t)*(1.-smoothstep(11.,22.,t))-Vector2(0.,78.*sin(leap*PI))
	if a.head==7:a.stance_shift+=a.direction*30.*smoothstep(-6.,1.,t)*(1.-smoothstep(25.,37.,t))
	a.lead=a.point(a.keyframes[a.primary],int(a.keyframes[a.primary].hand))
	if key=="25/0":
		var palm=painted[2][0].points[0]
		a.lead=Vector2(palm[0],palm[1]) if a.face==3 else a.point(a.keyframes[1],5)
	if id is String:
		index="ABCD".find(id)
		var frame=painted[index]
		var rec=frame[0]
		a.set_tex("draw"+id,rec,frame[1],rec.scale)
		a.current={"action":"过渡","weapon":a.style in [2,3],"hand":8}
		a.grip=Vector2(rec.points[0][0],rec.points[0][1])
		a.tip=Vector2(rec.points[1][0],rec.points[1][1]) if rec.points.size()>1 else a.grip
		other_tip=Vector2(rec.points[2][0],rec.points[2][1]) if rec.points.size()>2 else a.tip
	else:
		index=-1
		a.current=a.keyframes[id]
		var ease=0.
		if id>0:
			var next=track[i+1][0] if i+1<track.size() else t+1.
			ease=.19*smoothstep(0.,maxf(1.,next-cue),dt)
		if a.head==59:ease=0.
		a.pose(a.current,ease,weight)
		if key=="25/0":a.grip=a.point(a.current,5)
		other_tip=a.tip
		if a.head==2 and id==3:
			a.grip=boot[a.face]
			a.tip=a.grip
		if a.head==59 and id==8:
			a.tip=high[a.face]
			other_tip=low[a.face]
	a.position=a.home+a.stance_shift
	a.contact=a.position+a.grip
