extends RefCounted
## Shot planning in scene coordinates. Actor marks come from the live scene
## event layer, not the map's initial layout. No camera changes for supplies or hints.
const Art=preload("res://play/battle_art.gd")
const Library=preload("res://combat/dragon/library.gd")
const TINT={"snow":"f5ce98","frost":"a1def5","circle":"95dfd1","gold":"f8cc76","herb":"b4ddb4","temple":"fec480","poison":"d2b9f8","silk":"ff9798","eagle":"b5deee","court":"efb591","fire":"ffb16b","banner":"f6927e","desert":"f7c675","peach":"ffb7b9","island":"9adfd1","abyss":"a7c7ff","jade":"cddd95","music":"b2e0ca","pair":"ffc28d","lake":"aecdea"}
const LENSES={"establish":13.8,"reveal":9.4,"loss":8.4,"strike":10.7,"warm":10.,"teach":9.6,"part":12.6,"quiet":9.5,"listen":11.4}
const TITLES={1:"飛狐",3:"金面佛",5:"武當",9:"明教",13:"獅王",19:"華山",22:"嵩山",26:"日月",27:"日月",30:"劍宗",35:"華山",38:"石少俠",49:"少林",50:"喬大俠",51:"姑蘇",53:"大理",55:"郭大俠",56:"桃花島",57:"東邪",58:"神鵰俠",59:"古墓",60:"西毒",64:"老頑童",65:"南帝",69:"北丐",70:"少林"}
static var portraits={}
var cue=[]
var side=0
var tier=""
var title=""
var hue=Color.WHITE
var marked=-1
var linger=0.
var shots=0
var chapter=""
var pack=""
var actor=-1

# Only cues that explicitly change the time at the current location. Store
# the result with the line so paging back doesn't inherit a later cue.
static func light(edition,site,active):
	var event=active.get("id",-1)
	if edition=="dragon" and site==103 and event==760:return "night"
	if site==27:
		# The last exchange on Songshan runs into dusk, after the duels.
		var closing={206:34,214:34,219:34,220:34} if edition=="original" else {901:31,915:26}
		if closing.has(event) and active.pos>=closing[event]:return "dusk"
	return ""

static func physical(edition,head):
	return Library.face(head) if edition=="dragon" else head

# These lower-row crowns start inside the usual six-pixel gutter. The
# twelve rows above the old crop are clear of the upper actor on each sheet.
const HIGH_CROWNS=["dragonwomen2","dragonwomen3","gravity3","mind3","release3","schemes3","snow2"]

static func portrait(key):
	if key.is_empty():return null
	if portraits.has(key):return portraits[key]
	var sheet=key.left(-1)
	var path="res://play/story/"+("" if sheet in ["release","gravity"] else "paint/")+sheet+".bin"
	if not FileAccess.file_exists(path):return null
	var im=Image.new()
	if im.load_png_from_buffer(FileAccess.get_file_as_bytes(path))!=OK:return null
	var size=im.get_size()/2
	for j in 4:
		var box=Rect2i(Vector2i(j%2,j/2)*size,size).grow(-6)
		if sheet+str(j) in HIGH_CROWNS:box.position.y-=12
		var frame=im.get_region(box)
		frame.fix_alpha_edges()
		if portraits.size()>=12:portraits.erase(portraits.keys()[0])
		portraits[sheet+str(j)]=Art.texture(frame)
	return portraits[key]

func resolve(u,q,dispatch):
	var head=int(q.get("head",-1))
	cue=dispatch.line(head,q.text)
	pack=u.game.pack
	actor=physical(pack,head)
	side=0 if actor in [0,1000] or (pack=="dragon" and head in [244,245,246,247,248]) else 1
	if cue.is_empty():
		tier=""
		return
	var score=dispatch.active.score
	tier=score.tier
	chapter=score.title
	hue=Color(TINT.get(score.theme,"9adccb"))
	if tier=="重場" and score.beats.size()>6 and q.text.strip_edges().length()<4 and dispatch.active.pos==0 and dispatch.active.id==284:tier="日常"

func reset():
	seen.clear()
	pair=[]
	cue=[]
	marked=-1
	linger=0.
	shots=0
	tier=""

func aim(u,director):
	if not u.v or u.world or u.classic or u.game.still_panels:return
	if u.v.walker==null or cue.is_empty() or not tier in ["重場","敘事"]:return
	var v=u.v
	# An explicit pan can be pointing at a conversation across the map
	# (e.g. the hostages in 藥王廟). Do not cut back to the distant hero.
	if v.focus!=null and not v.focus.has("stage_height"):return
	var mood=cue[2]
	if shots>0 and (linger<1.5 or (marked==cue[1] and not mood in ["loss","reveal","strike"])):return
	if tier=="敘事" and shots>0:return
	if shots>0 and mood in ["listen","quiet"] and linger<6.:return
	var key=mood+str(cue[1])
	if director.key==key:return
	var hero=v.actor_mark() if v.has_method("actor_mark") else Vector2(v.walker.hero.x,v.walker.hero.z)
	var other=hero
	var best=INF
	for a in u.people:
		var who=u.labels.get(a.id,"")
		var same=not who.is_empty() and who==u.game._speaker(int(cue[1]))
		if not same and a.id!=u.scene_event and a.id!=u.s.CurEvent:continue
		var p=Vector2(a.pos.x,a.pos.z)
		var dist=hero.distance_to(p)
		if dist>6.5:continue
		var score=dist+(0. if same else 8.)
		if score<best:
			best=score
			other=p
	if director.scene<0:director.start_view(u)
	var delta=other-hero
	var point=hero.lerp(other,.62 if side else .34)
	var wider=tier=="敘事"
	var width=maxf(10.8 if wider else 8.,LENSES[mood] if shots else 13.)
	if other==hero:width=maxf(width,11.8)
	width=maxf(width,delta.length()*1.9+4.)
	var narrow=maxf(width*.73,delta.length()*1.6+3.2)
	var az=director.previous.az
	var right=Vector2(cos(az),-sin(az))
	var turn=signf(delta.dot(right))
	if turn==0.:turn=1.
	var spread=.095 if wider else .19
	var offset=spread*turn*(.8 if side else -.45)
	var angle=az+offset
	var ground=v.ground(point.x,point.y)
	var pitch=clampf(director.previous.el+.095,.61,.87)
	# Keep interior cameras above lintels. No cross-axis cut or forced zoom-out
	# on a manual close view. Centre above the dialogue safe area.
	if v.view.get("inside")!=null:pitch=maxf(.82,pitch)
	var flat=point
	if not wider:flat+=right*width*(.099 if side else -.099)
	director.key=key
	director.shot_seconds=0.
	director.compose(u,angle,pitch,
		{"point":flat,"span":width,"eye":ground+1.2,"drop":.12 if wider else .137},
		{"point":point,"span":narrow,"eye":ground+1.2,"drop":.11})
	shots+=1
	linger=0.
	marked=int(cue[1])

# Place the two people on fixed sides throughout a direct exchange. Pairing
# is enabled only once both people have appeared on this particular route.
const DUETS={
	"original":{30:[1,3],32:[1,3],320:[26,27],436:[59,58],206:[22,19],214:[22,19],219:[22,19],220:[22,19],417:[63,66],426:[65,66],487:[51,53],535:[49,52],115:[13,10],636:[54,0]},
	"dragon":{3:[1,72],5:[1,3],13:[1,3],227:[59,58],232:[74,75],268:[6,9],281:[13,9],301:[50,51],346:[91,54],416:[38,39],458:[55,56],462:[69,56],466:[57,60],467:[61,56],468:[57,56],502:[57,60],504:[56,55],547:[51,53],556:[50,51],600:[49,116],691:[255,256],740:[35,79],745:[79,36],752:[249,35],766:[35,19],804:[26,35],883:[19,35],887:[26,35],890:[26,27],898:[19,35],901:[22,19],908:[79,36],911:[26,27],912:[26,35],915:[22,19],919:[79,36],1000:[255,256]}}
var seen={}
var pair=[]
func exchange(u,dispatch):
	pair=[]
	if not cue:return
	var id=dispatch.active.id
	var h=int(cue[1])
	seen[h]=cue[3]
	var duo=DUETS[pack].get(id,[])
	if not h in duo or tier!="重場":return
	var opposite=duo[1-duo.find(h)]
	if not seen.has(opposite):return
	side=duo.find(h)
	pair=duo
