extends RefCounted
## Local presentation wrapper for the live game only. No changes to the shared
## KysCore cache, the script API, FPC tests, script results, or gameplay RNG.
static var indexes={}
var game
var active={}
var pack=""
var scores={}
var rewards={}

class Entry:
	var key:int
	var script_ref
	var director:WeakRef
	func _init(id,source,handler):
		key=id
		script_ref=source
		director=weakref(handler)
	func run(api):
		var handler=director.get_ref()
		if not handler or not is_instance_valid(handler.game):return await script_ref.run(api)
		return await handler.perform(key,script_ref,api)

static func load_pack(edition):
	if not indexes.has(edition):
		var base="res://play/story/"+edition
		indexes[edition]=[JSON.parse_string(FileAccess.get_file_as_string(base+".json")),JSON.parse_string(FileAccess.get_file_as_string(base+"-rewards.json"))]
	return indexes[edition]

func install(host):
	game=host
	pack=host.pack
	active={}
	var files=load_pack(pack)
	scores=files[0]
	rewards=files[1]
	var event=host.core.event
	var copy={}
	for k in event.scripts:copy[k]=Entry.new(k,event.scripts[k],self)
	event.scripts=copy

func observe(s,key):
	var identity=str(key)
	var record=scores.get(identity,{})
	var learned={}
	for role in rewards.learners.get(identity,[]):
		var r=s.Rrole[int(role)]
		learned[int(role)]=Array(r.Magic)
	var prior={}
	for j in s.ItemNumber.size():
		if s.ItemNumber[j]>=0 and s.ItemAmount[j]>0:prior[s.ItemNumber[j]]=s.ItemAmount[j]
	return {"id":key,"score":record,"owned":prior,"skills":learned,"claimed":{},"shown":{},"pos":-1}

func perform(key,source,api):
	var prior=active
	var save=api.ev.save
	var mine=observe(save,key)
	active=mine
	var result=await source.run(api)
	if game.inn and not game.inn.world and game.inn.core==game.core:
		var u=game.inn
		if save.Where==1:
			await collect_training(u, mine)
			await u.scene_score.flush(u)
		if prior.is_empty():u.scene_score.finish(u)
	if is_same(active, mine):active=prior
	return result

func acquired(u,q):
	if active.is_empty() or q.count<=0 or active.claimed.has(q.item):return false
	return not active.owned.has(q.item) and u.amount(q.item)>0 and rewards.art.has(str(q.item))

func line(head,words):
	if active.is_empty():return []
	var code=(str(head)+"|"+words).sha256_text().left(18)
	var choices=active.score.get("beats",[])
	for j in choices.size():
		var idx=(active.pos+1+j)%choices.size()
		if choices[idx][0]==code and int(choices[idx][1])==head:
			active.pos=idx
			return choices[idx]
	return []

func collect_training(u, mine):
	if mine.is_empty() or not mine.has("skills"):return
	for actor in mine.skills:
		var prior=mine.skills[actor]
		var student=u.s.Rrole[actor]
		for j in student.Magic.size():
			var id=int(student.Magic[j])
			if id<=0 or id in prior or mine.shown.has(id):continue
			if not rewards.art.has("m"+str(id)):continue
			if not id in PackedInt32Array(mine.score.learn) and not id in PackedInt32Array(mine.score.grant):continue
			var book=int(rewards.manuals.get(str(id),-1))
			if mine.claimed.has(book) and not u.scene_score.pending.any(func(g):return g.item==book):continue
			mine.shown[id]=true
			u.scene_score.record_training(u,actor,id)

func speak_as(head,fallback):
	if pack=="dragon":
		var id=active.get("id",-1)
		if head in [193,199,200,204,207] and ((id>=635 and id<=689) or (id>=1019 and id<=1044)):return "江湖客"
		if head==193 and id in [69,70]:return "百姓"
		if head==201 and id in [878,879,880,881]:return "村民"
		if head==201 and id>=332 and id<=342:
			return ["魯尼","勞爾","肥羅","費哥","齊達內","貝克漢姆","羅那個弟弟噢","馬特拉齊","索林","盧西奧","李卡多"][id-332]
		if head==201 and id in [330,331]:return "金龍幫眾"
		if head==209 and id==731:return "青城弟子"
		if head==208:
			if id in [232,238,239,240,241]:return "官兵"
			if id in [742,743,744]:return "鏢師"
			if id in [761,764,765,766]:return "金刀門人"
			if id==1082:return "追兵"
		if head==196 and id in [370,375,377]:return "長樂幫眾"
		if head==196 and id==565:return "送帖人"
		if head==203 and id in [5,375,517]:return "江湖人"
		if head in [191,192,195] and id==375:return "關東來客"
		if head==199 and id in [368,369]:return "守衛"
		if head==198 and id==365:return "江湖人"
		if head in [0,244,245,246,247,248]:
			# The uninitialised DOS name field contains a single stat marker.
			var hero=game.names.role[0]
			return "少俠" if hero in ["","資"] else hero
		return {224:"麗春院姑娘",229:"陳近南",232:"綠竹翁",234:"向問天",235:"王維揚",236:"馮默風",238:"丁璫",240:"靈鷲宮弟子",241:"黎老漢",250:"智光大師",251:"趙錢孫",252:"譚婆",253:"譚公",254:"知客僧",257:"廚子",258:"柳無色",259:"小蝦米",260:"小小豬",262:"司空摘星",263:"陸小鳳",264:"花滿樓",265:"西門吹雪",266:"倭兵",111:"掌櫃",220:"店小二",221:"遺書",223:"掌櫃",225:"韋小寶",226:"神鵰",227:"回族人",237:"瑛姑",239:"焦宛兒",261:"雙兒",242:"李文秀",243:"焦公禮",249:"風清揚",255:"南賢",256:"北丑"}.get(head,fallback)
	var id=active.get("id",-1)
	if head in [79,85,86,90,93] and id in [18,478,503,505,660,661,662,669,670,929,930]:return "酒客"
	if head==91 and id==627:return "金輪寺僧人"
	return {104:"神鵰",107:"遺書",108:"大夫",109:"王語嫣",110:"掃地僧",113:"回族人",200:"告示",111:"韋小寶",112:"霍青桐",114:"軟體娃娃"}.get(head,fallback)

# The dragon scripts reuse the DOS rest instruction for unrelated decisions.
# The order is always question, result 0, result 1. No predicate is changed.
const CHOICES={
	50:["四下無人，要取走廟裡的香火錢嗎？","取走","不取"],
	232:["兩方交戰，你要幫哪一方？","幫助回人","幫助官兵"],
	255:["要將此事告知張無忌嗎？","前去告知","不去"],
	309:["要出手幫宋青書嗎？","出手相助","袖手旁觀"],
	323:["要一同查明此事嗎？","一起調查","婉拒"],
	375:["要去滅了雪山派嗎？","前往雪山","拒絕"],
	512:["為了學武，要叫歐陽鋒一聲爸爸嗎？","叫爸爸","不叫"],
	547:["要答應慕容復，與他合作嗎？","答應合作","回絕"],
	575:["要勸譚婆與師兄相見嗎？","勸她相見","勸她不見"],
	690:["要在家中歇息片刻嗎？","歇一會","陪雙兒說話"],
	871:["要幫田伯光出頭嗎？","幫他","不插手"],
	879:["要留下來教孩子們練武嗎？","留下教拳","婉拒"],
	883:["要相信令狐沖，出手助他嗎？","相信他","不信他"]
}
func choice(q,money):
	if active.is_empty():return []
	var id=active.id
	if q=="是否需要住宿？":
		var cost={30:10,1002:20} if pack=="dragon" else {235:100,502:200,664:20,575:20,480:50,658:40}
		if cost.has(id):return ["住一晚需 %d 兩，現有 %d 兩。"%[cost[id],money],"住宿","暫不"]
		if pack=="original" and id==931:return ["要歇息一晚嗎？","休息","暫不"]
		if pack=="dragon":
			if id==879 and active.pos==5:return ["要收下這五兩銀子嗎？","收下","留給孩子"]
			return CHOICES.get(id,[])
	if q=="是否要求加入？":
		if pack=="dragon" and ((id>=945 and id<=992) or id==1083):
			return ["要請對方在下一場戰鬥出場嗎？","安排出場","先候命"]
		if pack=="original" and id in [242,243]:return ["邀請令狐沖一同闖蕩江湖？","邀請同行","暫不"]
		return ["要邀請對方一同闖蕩江湖嗎？","邀請同行","暫不"]
	if q=="是否與之戰鬥？":return ["要與對方交手嗎？","出手","暫不"]
	return []
