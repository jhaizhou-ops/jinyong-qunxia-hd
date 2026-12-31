extends RefCounted
## Read-only prediction. Bounds are the two extremes of the actual combat
## rolls, never a sample or a peek at the next random value.
var rows={}
var order=[]
var focus=-1
var minimum_kills=0
var maximum_kills=0
var drain=false
var strikes=1
var levels=[]
var mp_cost=0
var warning=""

static func interval(lo:int,hi:int):
	return str(lo) if lo==hi else "%d–%d"%[lo,hi]

static func mastery(role,index):
	if index==KysBattle.REUNION:return {"level":10,"ratio":1.,"remain":0,"text":"已領悟"}
	var points=clampi(role.MagLevel[index],0,999)
	var level=int(points/100)+1
	if level>=10:return {"level":10,"ratio":1.,"remain":0,"text":"已滿級"}
	var left=100-points%100
	var times=2 if role.AttTwice>0 else 1
	var note="升 %d 級還差 %d 點"%[level+1,left]
	if left<=times:note="差 %d 點  ·  本次升至 %d 級"%[left,level+1]
	elif left<=times*2:note="差 %d 點  ·  可望升至 %d 級"%[left,level+1]
	return {"level":level,"ratio":float(points%100)*.01,"remain":left,"text":note}

static func blow(terms:Vector3i,level:int):
	if level<=0:return Vector2i(1,10)
	var low=maxi(terms.x-terms.y-19,int(terms.x/10)-9)*terms.z/100
	var high=maxi(terms.x-terms.y+19,int(terms.x/10)+9)*terms.z/100
	# A non-positive roll is replaced with 1..10, not clamped to 1.
	if low<=0:
		low=1
		high=maxi(10,high)
	return Vector2i(mini(9999,low),mini(9999,high))

func clear():
	rows.clear()
	order.clear()
	levels.clear()
	mp_cost=0
	focus=-1
	minimum_kills=0
	maximum_kills=0
	strikes=1
	drain=false
	warning=""

func _store(slot,now,cap,lo,hi):
	now=maxi(0,now)
	lo=clampi(lo,0,now)
	hi=clampi(hi,lo,now)
	rows[slot]={"now":now,"cap":maxi(1,cap),"low":lo,"high":hi,"after_min":now-hi,"after_max":now-lo}
	order.append(slot)
	if not drain:
		if lo>=now:minimum_kills+=1
		if hi>=now:maximum_kills+=1

func prepare(b,actor,skill,item,hits,picked):
	clear()
	if hits.is_empty():return
	var source=b.R(actor)
	if item>=0:
		var tool=b.save.Ritem[item]
		if tool.ItemType!=4 or tool.UnKnow7>0:return
		for i in hits:
			var victim=b.R(i)
			var raw=(int(source.HidWeapon/2)-int(tool.AddCurrentHP/3)-victim.HidWeapon)*(int(victim.Hurt/33)+1)
			_store(i,victim.CurrentHP,victim.MaxHP,maxi(raw,1),maxi(raw,10))
	elif skill==KysBattle.REUNION:
		for i in hits:
			var victim=b.R(i)
			var amount=b.reunion_damage(actor,i)
			_store(i,victim.CurrentHP,victim.MaxHP,amount,amount)
	elif skill>=0:
		var key=source.Magic[skill]
		var m=b.save.Rmagic[key]
		if m.UnKnow[4]>0 or m.HurtType not in [0,1] or not KysFix.on:return
		drain=m.HurtType==1
		strikes=2 if source.AttTwice>0 else 1
		var learned=clampi(int(source.MagLevel[skill]/100)+1,1,10)
		var first=KysBattle.usable_level(source.CurrentMP,m.NeedMP,learned)
		mp_cost=KysBattle.level_cost(m.NeedMP,first)
		var balance=source.CurrentMP-mp_cost
		levels.append(first)
		var second=KysBattle.usable_level(balance,m.NeedMP,learned)
		if strikes==2:
			levels.append(second)
			if not drain:mp_cost+=KysBattle.level_cost(m.NeedMP,second)
		if first<learned:warning="內力不足" if first==0 else "降至 %d 級"%first
		elif strikes==2 and second<learned and not drain:warning="次擊內力不足" if second==0 else "次擊降至 %d 級"%second
		if drain:
			_drain(b,hits,m,source,learned,first,balance)
		else:
			for i in hits:
				var victim=b.R(i)
				var hit=blow(b.damage_terms(actor,i,key,first),first)
				if strikes==2:
					# The second blow uses the first hit's injury and the remaining MP.
					# Check all reachable injury bands, including the 1..10 fallback.
					var low=99999
					var high=0
					var start=hit.x
					while start<=hit.y:
						var band=int(start/KysBattle.LIFE_HURT)
						var stop=mini(hit.y,(band+1)*KysBattle.LIFE_HURT-1)
						var injury=mini(99,victim.Hurt+band)
						var next=blow(b.damage_terms(actor,i,key,second,injury),second)
						low=mini(low,start+next.x)
						high=maxi(high,stop+next.y)
						start=stop+1
					hit=Vector2i(low,high)
				_store(i,victim.CurrentHP,victim.MaxHP,hit.x,hit.y)
	if rows.is_empty():return
	# A direct target takes priority. On a vacant AoE centre inspect the
	# toughest survivor first, without altering the actual aiming cell.
	focus=order[0]
	for i in order:
		if rows[i].after_max>rows[focus].after_max:focus=i
	if rows.has(picked):focus=picked

func _drain(b,hits,m,source,learned,first,balance):
	var power=m.HurtMP[first-1]
	var low=power-4
	var high=power+4
	if strikes==2:
		# All victims restore the caster's MP before the next strike.
		# The MP cap can increase but never needs to exceed the learned cost.
		var least=clampi(balance+hits.size()*low,0,source.MaxMP)
		var most=clampi(balance+hits.size()*high,0,KysBattle.MAX_MP)
		var l=KysBattle.usable_level(least,m.NeedMP,learned)
		var h=KysBattle.usable_level(most,m.NeedMP,learned)
		levels[1]=l
		var min_power=m.HurtMP[l-1]
		var max_power=min_power
		for lv in range(l+1,h+1):
			min_power=mini(min_power,m.HurtMP[lv-1])
			max_power=maxi(max_power,m.HurtMP[lv-1])
		low+=min_power-4
		high+=max_power+4
		if l<learned:warning="次擊可能降級" if h>l else "次擊內力不足"
	for i in hits:
		var victim=b.R(i)
		_store(i,victim.CurrentMP,victim.MaxMP,low,high)

func step(direction):
	if order.size()<2:return
	focus=order[posmod(order.find(focus)+direction,order.size())]

func summary():
	var many=order.size()>1
	var times="連擊兩次" if strikes==2 else ""
	var main="命中 %d 人"%order.size() if many else ""
	if drain:main="吸取內力" if not many else main
	elif maximum_kills>0:
		if many:main+="   預計擊倒 %s 人"%interval(minimum_kills,maximum_kills)
		else:main="可擊倒" if minimum_kills==1 else "可能擊倒"
	elif not many:
		main="消耗內力 %d"%mp_cost if mp_cost>0 else "傷害預估"
	if not warning.is_empty():
		if not many and not drain:main=times if times!="" else "內力不足" if warning!="內力不足" else "傷害預估"
		return main+"   "+warning
	return main+("   "+times if times!="" else "")

## The same segmented forecast appears on the map and in the command panel.
## Solid = HP left even at maximum damage. Gold = variance. Hatched = loss.
func draw_bar(canvas,slot,box,full):
	var row=rows[slot]
	var start=box.position
	var w=box.size.x
	var h=box.size.y
	var current=w*row.now/row.cap
	var left=w*row.after_min/row.cap
	var right=w*row.after_max/row.cap
	var body=Color("7bc6f3") if drain else Color("e99378")
	var loss=Color("524483") if drain else Color("832d32")
	var ink=Color("d1b5ff") if drain else Color("ffb59c")
	canvas.draw_rect(box,Color("142427"))
	if left>0.:canvas.draw_rect(Rect2(start,Vector2(left,h)),body)
	if right>left:canvas.draw_rect(Rect2(start+Vector2(left,0),Vector2(right-left,h)),Color("ffcf67"))
	if current>right:
		canvas.draw_rect(Rect2(start+Vector2(right,0),Vector2(current-right,h)),loss)
		var x=right
		while x<current:
			var k=minf(h*.52,current-x)
			canvas.draw_line(start+Vector2(x,h-1.),start+Vector2(x+k,h-1.-k*1.65),Color(ink,.84 if full else .59),1.3 if full else 1.,true)
			x+=8. if full else 6.
	if current>0.:canvas.draw_line(start+Vector2(current-1.,0.),start+Vector2(current-1.,h),Color("fff2da"),1.25)
