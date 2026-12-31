extends RefCounted
## The numbers are the original drawing indices. A/B/C are new cels for the same facing.
## Score: attack drawing, frames before release, hold after release, travel in px, return tempo.
const SCORE={
"3/2":[1,10,3,20,11], "4/3":[5,15,4,24,13], "8/1":[3,10,4,21,12],
"9/1":[4,14,3,47,12], "10/1":[4,13,5,24,13], "11/2":[3,12,3,46,15],
"12/1":[4,12,4,26,13], "13/1":[3,12,3,29,11], "13/4":[4,16,12,14,17],
"14/1":[5,16,5,41,12], "15/4":[3,14,4,20,15], "16/0":[3,12,6,7,16],
"16/1":[2,10,4,13,12], "17/1":[3,10,5,16,15], "18/1":[2,12,5,17,11],
"19/2":[3,14,5,22,13], "20/2":[2,16,7,12,16], "21/2":[2,13,4,20,15],
"22/1":[4,16,7,25,14], "23/2":[2,12,3,20,12], "24/2":[2,12,4,24,13],
"25/4":[3,11,3,17,11], "26/1":[2,12,6,20,16], "26/4":[2,14,11,16,18],
"27/1":[3,11,3,15,13], "29/3":[2,12,3,21,14], "31/2":[3,13,6,29,16],
"32/4":[2,12,6,30,15], "33/4":[2,15,7,22,15], "34/4":[2,14,6,9,16],
"35/2":[2,16,6,22,16], "36/2":[2,12,4,26,12], "37/3":[2,11,6,31,13],
"38/1":[5,20,9,17,19], "43/2":[1,10,3,23,14], "44/4":[2,12,7,33,16],
"45/1":[2,12,7,14,15], "46/1":[2,13,5,21,14], "46/4":[1,10,11,15,17],
"47/1":[2,10,5,17,14], "48/1":[2,16,7,29,15], "49/1":[2,14,8,21,17],
"51/2":[1,11,5,21,12], "53/1":[2,14,4,21,13], "53/4":[1,12,4,18,15],
"54/2":[2,11,4,24,13], "55/1":[3,16,8,28,18], "56/4":[2,11,5,29,12],
"57/2":[2,13,6,13,17], "58/1":[2,15,9,32,17], "58/2":[2,16,10,27,19],
"60/1":[2,18,9,48,17], "61/1":[2,13,6,25,14], "62/4":[1,10,5,23,14],
"63/2":[1,12,5,18,16], "64/1":[1,11,4,20,14], "65/1":[2,13,7,16,16],
"67/1":[2,14,7,29,15], "68/2":[2,11,6,24,13], "69/1":[2,15,9,31,18],
"70/1":[2,14,7,16,17], "71/4":[2,13,5,19,14], "76/2":[2,11,4,22,12],
"77/2":[2,10,6,19,13], "78/2":[2,13,5,27,15], "79/1":[2,11,5,24,14],
"80/4":[2,16,11,14,15], "81/2":[2,12,5,23,15], "82/2":[2,11,5,22,12],
"83/2":[2,10,5,20,13], "84/2":[2,10,5,27,12], "85/2":[2,11,6,25,14],
"86/2":[2,12,6,24,14], "87/4":[2,11,4,20,12], "88/4":[2,12,6,29,16],
"90/2":[2,10,5,22,13], "91/4":[2,12,6,25,15], "92/4":[2,10,5,21,12],
"93/4":[2,12,5,25,14], "94/3":[2,12,6,23,14], "95/2":[2,11,6,27,13],
"96/1":[2,12,7,23,15], "97/4":[2,11,5,26,14], "98/4":[2,11,5,45,17],
"99/1":[2,15,7,39,18], "100/4":[2,12,4,34,16], "102/4":[1,10,6,30,14],
"109/1":[2,13,6,13,16]}
static var table=JSON.parse_string(FileAccess.get_file_as_string("res://combat/data/interposes.json"))
var tempo
var after
var release
var attack
var aerial=false

func build(b,a,slot):
	b.key="%d/%d"%[a.head,a.style]
	tempo=SCORE[b.key]
	var path="res://combat/art/interposes.bin"
	for rec in table[slot]:
		if rec==null:b.painted.append(null)
		else:
			var frame=rec
			if slot=="18/1/SE" and a.Identity.reversed_frame(path,rec):
				frame=rec.duplicate(true)
				frame.anchor[0]=rec.rect[2]-rec.rect[0]-rec.anchor[0]
				for mark in frame.points:mark[0]=-mark[0]
			b.painted.append([frame,a.sprite(path,frame)])
	attack=mini(tempo[0],a.keyframes.size()-1)
	if b.key=="9/1":attack=a.keyframes.size()-2
	a.primary=attack
	# The presenter owns windup duration. Add early preparation on already-visible frames only.
	release=0.
	if a.spec.mode in ["fist","finger"] and a.head not in [55,69,60,58,49,53,65] and a.settle<=28.:
		release=maxf(1.,a.settle-a.flight-3.)
	a.takeoff=release
	var start=maxf(a.start,-tempo[1])
	var wait=maxf(start,release-float(tempo[1]))
	if a.head in [80,62]:wait=start
	var track=[]
	track.append([start,0])
	var hands=[]
	# For multi-hit or spin moves the original numbered frames retain their order.
	for j in range(1,attack):hands.append(j)
	hands.insert(0,"A")
	hands.append("B")
	# In these sequences the last painted cel extends the strike before the original contact frame.
	if a.head in [32,49,33,44,20,56,60,62] and attack>=2:hands.append("C")
	if a.head in [9,11,14]:aerial=true
	var time=maxf(float(hands.size()+1),release-wait)
	wait=release-time
	for j in hands.size():
		var tick=roundf(wait+time*(j+1.)/(hands.size()+1.))
		track.append([maxf(track.back()[0]+1.,tick),hands[j]])
	track.append([release,attack])
	var remaining=a.keyframes.size()-1-attack
	var hold=tempo[2]
	after=maxf(release+hold+remaining*2.,minf(a.settle+3.,release+hold+remaining*4.+7.))
	if a.head in [26,53,65,80,13,58,34]:after=maxf(after,a.settle+1.)
	if a.head in [9,10,12,17,18,20,22,27,31,32,33,35,38,44,48,49,55,56,57,60,62,63,67,68,69,70,71,87,88,91,92,93,97,99]:
		after=maxf(after,a.settle-3.)
	if a.head in [9,11,14]:after=hold+remaining*3.
	for j in remaining:
		var tick=release+hold+(after-release-hold)*j/maxf(1.,remaining)
		track.append([roundf(tick),attack+j+1])
	after=maxf(after,track.back()[0]+2.)
	if not "C" in hands:track.append([after,"C"])
	elif a.head in [20,33,32,44,56,60,62,49]:track.append([after,"B"])
	if remaining>0 and a.keyframes.back().action in ["立身","收剑","立剑","收剑立势","马步立身","持鞭立"]:
		# A finishing guard must not pop back into an attack.
		track.pop_back()
		var guard=track.pop_back()
		var rest=maxf(guard[0]+3.,after+1.)
		track.append([guard[0],"C"])
		track.append([rest,guard[1]])
		after=rest
	else:
		track.append([after+roundf(.49*tempo[4]),"A"])
	track.append([after+tempo[4],0])
	# Place each drawn breakdown by the movement it shows, not the position on a sheet.
	var land=a.settle
	match b.key:
		"3/2":
			track=[[a.start,0],[-9,"A"],[-4,"B"],[0,1],[5,"A"],[9,"B"],[13,9],[land+3.,"C"],[land+8.,"A"],[land+13.,0]]
		"4/3":
			track=[[a.start,0],[-6,"A"],[-5,1],[-3,4],[-1,"B"],[0,5],[4,7],[land-6.,"C"],[land+5.,"B"],[land+9.,0]]
		"9/1":
			track=[[a.start,0],[-9,"A"],[-8,1],[-7,"B"],[-5,attack-2],[-3,attack-1],[0,attack],[5,attack+1],[11,"C"],[17,"A"],[21,0]]
		"11/2":
			track=[[a.start,0],[-9,"A"],[-7,1],[-5,"B"],[-3,2],[0,3],[8,4],[land,"C"],[land+5.,5],[land+11.,0]]
		"14/1":
			track=[[a.start,0],[-10,1],[-8,2],[-6,3],[-4,4],[-2,"B"],[0,5],[10,"C"],[15,"A"],[21,6],[25,0]]
		"17/1":
			track=[[a.start,0],[release-5.,1],[release-4.,"A"],[release-3.,"B"],[release-2.,2],[release,3],[land+3.,"C"],[land+8.,"A"],[land+13.,0]]
		"21/2","29/3":
			track=[[a.start,0],[-10,"A"],[-7,"B"],[-4,1],[0,2],[6,3],[11,4],[16,"C"],[land+6.,"A"],[land+10.,0]]
		"25/4":
			track=[[a.start,0],[-7,"A"],[-5,1],[-3,"B"],[-1,2],[0,3],[7,4],[13,5],[land+1.,"C"],[land+8.,6],[land+11.,0]]
		"32/4","44/4","56/4","60/1":
			track=[[a.start,0],[a.start+2.,"A"],[-5,1],[-3,"B"],[0,2],[land-3.,"C"],[land+6.,"A"],[land+12.,0]]
		"37/3":
			track=[[a.start,0],[-8,"A"],[-4,"B"],[-2,1],[0,2],[land-2.,"C"],[land+7.,"A"],[land+13.,0]]
		"53/1":
			track=[[a.start,0],[-11,"A"],[-7,1],[-3,"B"],[0,2],[10,3],[15,4],[land+2.,"C"],[land+9.,"A"],[land+14.,0]]
		"62/4":
			track=[[a.start,0],[-7,"A"],[-3,"B"],[0,1],[6,"C"],[12,2],[land+4.,"A"],[land+11.,0]]
		"100/4":
			track=[[a.start,0],[-6,"A"],[-4,"B"],[-2,1],[0,2],[6,3],[14,"C"],[18,0]]
	if b.key in ["3/2","4/3","9/1","11/2","14/1","17/1","21/2","25/4","29/3","32/4","37/3","44/4","53/1","56/4","60/1","62/4","100/4"]:
		after=track[-1][0]-tempo[4]
	for pair in track:
		if pair[1] is String and b.painted["ABC".find(pair[1])]==null:continue
		b.track.append(pair)

func perform(b,a,t):
	var i=0
	for j in b.track.size():
		if b.track[j][0]>t:break
		i=j
	b.cue=b.track[i][0]
	var id=b.track[i][1]
	var next=b.track[i+1][0] if i+1<b.track.size() else b.cue+4.
	var x=clampf((t-b.cue)/maxf(next-b.cue,1.),0.,1.)
	var dt=t-release
	var rise=smoothstep(a.start,release-2.,t)
	var recoil=1.-smoothstep(after,after+tempo[4],t)
	var strike=smoothstep(-3.5,.85,dt)
	var snap=exp(-maxf(0.,dt)*.27)*sin(maxf(dt,0.)*.82)
	var push=(strike*(.72+.26*snap)-.28*rise*(1.-strike))*recoil
	if a.head in [26,46] and a.style==4:push-=.53*smoothstep(4.,a.settle,dt)*recoil
	if b.key=="53/1" and a.settle-release==23.:
		# The shoulder settles on the first thrust and drives the next
		# accents; horizontal motion is applied to the grip as well.
		var load=smoothstep(-16.,-6.,dt)*(1.-smoothstep(-6.,.0,dt))
		var press=.0
		for delay in [1.,5.,9.,11.]:
			var elapsed=maxf(0.,dt-delay)
			press+=sin(elapsed*1.08)*exp(-.38*elapsed)
		push+=.28*press-.43*load
		if a.flight<=1.:push-=2.15*rise*recoil
	a.stance_shift=a.direction*(tempo[3]*push)
	if aerial or a.head in [60,98,100,102]:
		var u=clampf((dt+8.)/10.,0.,1.) if aerial else clampf((dt+4.)/8.,0.,1.)
		a.foot_lift=(109. if aerial else 19.)*4.*u*(1.-u)
		a.stance_shift.y-=a.foot_lift
	if a.head==80:a.stance_shift-=a.direction*4.*sin(t*1.28)*strike*recoil
	var final=a.keyframes[attack]
	a.lead=a.point(final,int(final.hand))
	if id is String:
		b.index="ABC".find(id)
		var frame=b.painted[b.index]
		var rec=frame[0]
		a.set_tex("new"+id,rec,frame[1],rec.scale)
		a.current={"action":"过渡","weapon":rec.weapon,"hand":8}
		a.grip=Vector2(rec.points[0][0],rec.points[0][1])
		a.tip=Vector2(rec.points[1][0],rec.points[1][1])
		if b.key=="8/1" and a.face==2 and id=="B":
			a.grip=Vector2(-123.,-309.)
			a.tip=a.grip
	else:
		b.index=-1
		a.current=a.keyframes[id]
		var pose_gain=.21*smoothstep(0.,1.,x) if id!=0 else 0.
		if id==attack and dt>=0.:pose_gain=.09*smoothstep(2.,8.,dt)
		a.pose(a.current,pose_gain,push)
		if a.head==58 and a.style==1:a.grip=a.point(a.current,5)
		if a.head==80 and id==attack:a.tip=Vector2(155.*a.direction.x,-212.+a.direction.y*128.)
	b.other_tip=a.tip
	a.position=a.home+a.stance_shift
	a.contact=a.position+a.grip

