extends RefCounted

## Release the body accent on the same frame as the move's first projectile.
## The DOS contact, range, clock and damage are immutable.
static func align_move(a,code:int):
	var b=a.breakdown
	var lead=a.flight
	if a.head>=a.Identity.FIRST and a.keyframes.size()==5:
		# The bank follows the kernel's original frame count. Pose timing is
		# independent of turn duration and can anticipate the same hit.
		b.key=a.slot
		a.primary=2
		var hold=clampf(a.settle*.61,4.,13.)
		var timing=a.spec.get("timing",[.27,6.,1.])
		a.takeoff=0.
		b.track=[[a.start,0],[a.start*(1.-timing[0]),1],[0.,2],[hold*timing[2],3],[hold*timing[2]+timing[1],4]]
	# Zu Qianqiu releases on the opening pulse of Five Venoms. The original
	# sheet holds the extended hand while the wave travels. Do not run all
	# three recovery drawings before the wave has even reached the target.
	if a.head==1088 and a.style==1 and code==18 and a.keyframes.size()==7:
		b.key="1088/1"
		a.primary=3
		a.takeoff=0.
		var hold=clampf(a.settle*.66,6.,15.)
		b.track=[[a.start,0],[-8.,1],[-4.,2],[0.,3],[hold,4],[hold+4.,5],[hold+9.,6]]
		return
	if code==33 and a.head==53 and a.style==1 and b.cadence:
		# The DOS recovery cel between the two extended fingers is a full
		# retreat. Instead keep the feet planted through the entire volley.
		a.takeoff=a.settle-23.
		var k=a.takeoff
		b.track=[[a.start,0],[k-18.,"A"],[k-13.,1],[k-5.,"B"],[k,2],[k+11.,4],[k+25.,"C"],[k+32.,"A"],[k+38.,0]]
		if a.flight<=1. and b.painted[1] and b.painted[2]:
			# At one tile the full lunge would put the fingertips behind
			# the victim. Keep the bent-elbow release and shift the weight back.
			b.track=[[a.start,0],[k-18.,"A"],[k-13.,1],[k-4.,"B"],[k+16.,"C"],[k+31.,"A"],[k+38.,0]]
		b.cadence.release=k
		b.cadence.after=k+25.
		return
	if code>52:
		var score=preload("res://combat/dragon/library.gd").score.profiles[str(code)]
		lead=clampf(a.flight+4.+absf(score.bend)*.043,5.,19.)
		if b.track.is_empty() and not a.custom:a.takeoff=maxf(a.takeoff,a.settle-lead)
	if b.track.is_empty() or a.custom:return
	var early={3:9.,4:13.,8:a.flight+1.,9:10.,10:10.,11:6.,13:7.,14:9.,15:9.,16:22.,17:a.flight,19:a.flight,
	20:7.,22:10.,23:8.,24:15.,25:16.,26:10.,28:a.flight,29:9.,30:14.,31:17.,32:18.,33:25.,34:7.,35:13.,37:15.,
	38:12.,39:6.,40:12.,41:9.,42:20.,43:16.,44:16.,45:17.,46:22.,47:19.,48:16.,49:18.,50:16.,51:25.}
	if code in [0,1,2,5,6,7,21,36,52]:return
	if a.spec.mode=="beast" or a.spec.mode=="kick" or a.spec.mode=="music" or a.spec.mode=="whip":return
	if a.head in [9,11,14] and a.spec.mode=="leap":return
	var preferred=a.settle-early.get(code,lead)
	if code==12 and a.style==4:preferred=a.settle-7.
	if a.head==80 or a.head==62 and code==26:return
	if a.head==13 and a.style==4:return
	var shift=roundf(maxf(0.,preferred-a.takeoff))
	if shift<1.:return
	var launch=a.takeoff
	var post=0.
	for j in b.track.size():
		var was=b.track[j][0]
		if j>0 and was<launch:
			# Keep the rest stance, extend the preparation but never hold an airborne pose.
			var u=clampf((was-a.start)/maxf(1.,launch-a.start),0.,1.)
			b.track[j][0]=was+roundf(shift*pow(u,.69))
		elif was>=launch:
			var mix=1.-smoothstep(launch+3.,maxf(launch+8.,a.settle+4.),was)
			b.track[j][0]=maxf(b.track[j-1][0]+1.,was+roundf(shift*mix))
			post=b.track[j][0]
	a.takeoff=launch+shift
	if b.cadence:
		b.cadence.release=a.takeoff
		b.cadence.after=maxf(a.takeoff+3.,post-b.cadence.tempo[4])

