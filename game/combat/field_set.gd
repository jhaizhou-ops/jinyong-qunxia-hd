extends SubViewport
## Build the independent battle maps from the original obstacle records.
## All faces share one mesh and one texture array. Positions are in grid units.
const MATERIAL=preload("res://combat/set_piece.gdshader")
const ART=["ling_snowcap","ling_pine","ling_cypress","ling_lantern",
 "nanyue_bark","nanyue_wood","nanyue_roof","nanyue_brick","nanyue_frieze",
 "nanyue_shrub","nanyue_lattice","nanyue_lime","nanyue_bronze","nanyue_granite",
 "emei_pine","emei_cypress","emei_wild","ping_pine","ping_cypress","ping_fern"]
const Y=Vector3.UP
const X=Vector3.RIGHT
const Z=Vector3.BACK
const WHITE=Color.WHITE
const BRASS=Color(1.34,1.13,.84)
const INK=Color(.51,.48,.49)
const RED=Color(1.2,.49,.31)
static var atlas
var eye=Camera3D.new()
var shade=SubViewport.new()
var shadow_eye=Camera3D.new()
var shadow_mat=ShaderMaterial.new()
var mat=ShaderMaterial.new()
var vertices:=PackedVector3Array()
var normals:=PackedVector3Array()
var colors:=PackedColorArray()
var coords:=PackedVector2Array()
var indices:=PackedInt32Array()
var rng=RandomNumberGenerator.new()
var field=0
var region=-1
var origin=Vector3.ZERO
var along=X
var out=Z
var cave_atlas:Texture2D
var edge_map:Texture2D
var snow=false
var count=0

func _init():
	size=Vector2i(1280,720)
	own_world_3d=true
	use_hdr_2d=true
	transparent_bg=true
	msaa_3d=Viewport.MSAA_2X
	eye.projection=Camera3D.PROJECTION_ORTHOGONAL
	eye.keep_aspect=Camera3D.KEEP_WIDTH
	eye.near=.1
	eye.far=187.
	add_child(eye)
	eye.current=true
	shade.size=Vector2i(640,360)
	shade.transparent_bg=true
	shade.world_3d=world_3d
	add_child(shade)
	shade.add_child(shadow_eye)
	shadow_eye.projection=Camera3D.PROJECTION_ORTHOGONAL
	shadow_eye.keep_aspect=Camera3D.KEEP_WIDTH
	shadow_eye.far=187.
	shadow_eye.cull_mask=2
	shadow_eye.current=true
	eye.cull_mask=1

static func textures(images:Array[Image]=[]):
	if atlas!=null:return atlas
	if images.is_empty():
		images=preload("res://combat/release/terrain.gd").new().load_set(ART+["cliff"],false)
	atlas=Texture2DArray.new()
	var code=atlas.create_from_images(images)
	assert(code==OK)
	return atlas

func follow(base,pitch,time):
	var pt=(Vector2(640.,360.)-base)/pitch
	var aim=Vector3(pt.y+pt.x*.5,0.,pt.y-pt.x*.5)
	eye.size=1280./(sqrt(2.)*pitch)
	eye.look_at_from_position(aim+Vector3(.612372436,.5,.612372436)*84.,aim,Y)
	shadow_eye.size=eye.size
	shadow_eye.transform=eye.transform
	mat.set_shader_parameter("clock",time/60.)
	shadow_mat.set_shader_parameter("clock",time/60.)

# Share vertices only within a face. Each edge keeps its own flat normal,
# tint, material ID and UV seam. Both the colour and cast meshes use this order.
func face(a:Vector3,b:Vector3,c:Vector3,d:Vector3,tex:int,tone:Color=WHITE):
	var n:=(b-a).cross(d-a).normalized()
	if n.y<-.001:n=-n
	if absf(n.y)<.001 and n.x+n.z<0.:n=-n
	var tint:=Color(tone,tex/255.)
	var start:=vertices.size()
	vertices.append(a)
	vertices.append(b)
	vertices.append(c)
	vertices.append(d)
	coords.append(Vector2.DOWN)
	coords.append(Vector2.ONE)
	coords.append(Vector2.RIGHT)
	coords.append(Vector2.ZERO)
	for i in 4:
		normals.append(n)
		colors.append(tint)
	indices.append(start)
	indices.append(start+1)
	indices.append(start+2)
	indices.append(start)
	indices.append(start+2)
	indices.append(start+3)

func _mesh() -> ArrayMesh:
	var data:=[]
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX]=vertices
	data[Mesh.ARRAY_NORMAL]=normals
	data[Mesh.ARRAY_COLOR]=colors
	data[Mesh.ARRAY_TEX_UV]=coords
	data[Mesh.ARRAY_INDEX]=indices
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	data.clear()
	vertices.clear()
	normals.clear()
	colors.clear()
	coords.clear()
	indices.clear()
	return mesh

func block(at,dx,dy,dz,k,c=WHITE):
	var a=at-dx-dz
	var b=at+dx-dz
	var e=at+dx+dz
	var f=at-dx+dz
	var h=Y*dy
	face(a,b,b+h,a+h,k,c)
	face(b,e,e+h,b+h,k,c)
	face(e,f,f+h,e+h,k,c)
	face(f,a,a+h,f+h,k,c)
	face(a+h,b+h,e+h,f+h,k,c)

func post(a,b,r,tip,tex,tone=WHITE,steps=7):
	var tangent=(b-a).normalized()
	var axis=tangent.cross(Z if absf(tangent.z)<.75 else X).normalized()
	var other=tangent.cross(axis)
	for j in steps:
		var u=axis*cos(j*TAU/steps)+other*sin(j*TAU/steps)
		var v=axis*cos((j+1)*TAU/steps)+other*sin((j+1)*TAU/steps)
		face(a+u*r,a+v*r,b+v*tip,b+u*tip,tex,tone)

func branch(at,dir,w,h,k,tone):
	var a=Vector3(dir.x,0.,dir.z).normalized()*w*.5
	var b=Y*h*.5+Vector3(a.z,0.,-a.x)*.23
	face(at-a-b,at+a-b,at+a+b,at-a+b,k,tone)

func tree(p,kind,high):
	var tall=rng.randf_range(3.4,5.1) if high else rng.randf_range(1.4,2.34)
	var top=p+Y*tall+X*rng.randf_range(-.28,.28)
	var pine=snow or kind in [2792,2794,2798,2800,2802] and field not in [4,11]
	var autumn=kind in [2806,2808,4584] or field in [4,10] and not pine
	var plum=kind in [4578,4580,4584] or field in [6,7,11]
	var trunk=Color(.81,.73,.7)
	post(p,top,.126,.031,4,trunk)
	for j in (12 if high else 7):
		var t=float(j)/12.
		var angle=j*2.4+top.x*1.8
		var v=Vector3(cos(angle),0.,sin(angle))
		var length=(1.-t*.64)*rng.randf_range(1.06,1.68)*(1. if high else .54)
		var a=p.lerp(top,.36+t*.61 if pine else .37+t*.38)
		var tip=a+v*length+Y*(length*(-.07 if pine else .51))
		post(a,tip,.045,.016,4,trunk,4)
		var width=length*1.73
		var end=a.lerp(tip,.78)
		var k=(0 if j%3 else 1) if snow else (17 if pine else (15 if autumn else 14))
		var hue=WHITE if snow else Color(.91,1.,.76)
		if plum:hue=Color(1.55,.72,.87) if field==11 else Color(1.28,1.04,.97)
		if field==4:hue=Color(1.7,.64,.31)
		if j%2==0:hue=hue.darkened(.13)
		branch(end,v,width,width*(.52 if pine else .84),k,hue)
		branch(end+Y*.08,Vector3(v.z,0.,-v.x),width*.9,width*.63,k,hue)
		if plum:branch(end+Y*.18,X-Z,1.2,.85,16,Color(1.23,.71,.79))
	for j in 3:
		var dir=Vector3(cos(j*1.8),0.,sin(j*1.8))
		branch(top,dir,1.61 if high else .89,1.53 if high else .8,2 if snow else (18 if pine else 15 if autumn else 14),WHITE)

func bamboo(p):
	for n in 5:
		var foot=p+X*rng.randf_range(-.37,.37)+Z*rng.randf_range(-.36,.36)
		var up=Vector3(rng.randf_range(-.13,.13),1.,rng.randf_range(-.13,.13))
		var h=rng.randf_range(2.35,4.08)
		post(foot,foot+up*h,.043,.026,5,Color(.67,.99,.53),5)
		for j in 5:
			var joint=foot+up*h*(.16+j*.17)
			post(joint,joint+up*.032,.048,.048,5,Color(.37,.61,.38),5)
			if j>1:
				var dir=X*cos(j+float(n)*4.)+Z*sin(j+float(n)*4.)
				branch(joint+.23*dir,dir,1.16,.84,19,Color(.61,1.,.73))

func practice_post(p):
	block(p,along*.24,.13,out*.24,13)
	post(p,p+Y*1.47,.17,.14,5,Color(.79,.41,.24),8)
	for h in [.36,.92,1.29]:
		post(p+Y*h,p+Y*(h+.054),.18,.18,12,BRASS)
		var d=(out+along*sin(h*4.)).normalized()
		post(p+Y*h-d*.38,p+Y*(h+.1)+d*.41,.048,.043,5,BRASS)

func prison(p):
	block(p,along*.53,.29,out*.26,7)
	for i in [-.38,0.,.38]:
		post(p+along*i,p+along*i+Y*2.18,.044,.044,12,INK,6)
	for h in [.41,1.91,2.14]:block(p+Y*h,along*.51,.115,out*.076,5,Color(.45,.36,.31))

# Shared vertex rings keep the crown closed. The steep ledges and the
# broken talus at the base use the same world-space material as the cliff.
func outcrop(p:Vector3,h:float,radius:float):
	var rings=[Vector2(0.,1.),Vector2(.19,.86),Vector2(.34,.89),Vector2(.46,.65),Vector2(.58,.73),Vector2(.82,.6),Vector2(.93,.42),Vector2(1.,.1)]
	var points=[]
	var n=13 if h>1.1 else 8 if h>.36 else 6
	if h<.36:rings=[rings[0],rings[3],rings[6],rings[7]]
	var phase=rng.randf_range(0.,TAU)
	var lean=Vector3(rng.randf_range(-.13,.13),0.,rng.randf_range(-.14,.14))
	var spread=rng.randf_range(.74,1.14)
	var slant=rng.randf_range(-.24,.24)
	var tone=Color.WHITE.darkened(rng.randf_range(.0,.18))
	for j in n:
		var angle=TAU*j/n+phase
		var dir=Vector3(cos(angle),0.,sin(angle)*spread)
		var ridge=radius*(1.+.11*sin(angle*3.+phase)+rng.randf_range(-.14,.14))
		var bias=rng.randf_range(-.155,.155)
		for k in rings.size():
			var f=rings[k]
			var point=p+lean*f.x+dir*ridge*f.y*rng.randf_range(.89,1.12)
			point.y+=h*(f.x+bias*sin(f.x*PI)+slant*dir.x*f.x*f.y)
			points.append(point)
	var stride=rings.size()
	for j in n:
		var start=j*stride
		var next=(j+1)%n*stride
		for k in stride-1:
			face(points[start+k],points[next+k],points[next+k+1],points[start+k+1],20,tone)
		face(points[start+stride-1],points[next+stride-1],p+lean+Y*h,p+lean+Y*h,20,tone)

func crag(p,h,w):
	outcrop(p,h,w)

func banner(p):
	var wide=along*.425
	post(p,p+Y*3.26,.049,.046,5,INK)
	var tip=p+Y*3.07
	post(tip-wide*1.24,tip+wide*1.24,.034,.034,12,BRASS)
	var end=tip-Y*1.76
	face(end-wide,end+wide,tip+wide,tip-wide,5,Color(1.5,.28,.19))
	face(end-wide+out*.015,end+wide+out*.015,end+wide+out*.015+Y*.12,end-wide+out*.015+Y*.12,12,BRASS)
	for sign1 in [-1.,1.]:
		var side0=out*sign1*.03
		var mid=tip-Y*.74+side0
		var h=Y*.47
		face(mid-h,mid+wide*.7,mid+h,mid-wide*.7,8,Color(1.28,1.14,.82))
		post(end+wide*sign1,end+wide*sign1-Y*.36,.033,.011,12,BRASS)

func lantern(p,height):
	var h=Y*height
	post(p,p+h,.062,.043,5,RED,6)
	var cap=p+h
	post(cap-Y*.49,cap,.157,.149,3,Color(1.,.96,.78),8)
	for dy in [-.52,0.]:
		block(cap+Y*dy,X*.149,.049,Z*.149,12,BRASS)
	post(cap-Y*.74,cap-Y*.52,.032,.022,5,RED,5)

func fence(h,stone):
	var k=13 if stone else 5
	var tone=Color(.85,.88,.92) if stone else Color(.73,.63,.55)
	var rail=origin+Y*h
	block(origin,along*.098,h+.14,out*.098,k,tone)
	block(rail+Y*.14,along*.127,.069,out*.127,k,tone)
	block(origin,along*.127,.16,out*.127,k,tone)
	for mult in [.31,.93]:
		block(origin+Y*h*mult,along*.54,.084,out*.06,k,tone)
	if stone:
		for j in [-.34,.34]:
			block(origin+along*j+Y*.27,along*.031,h*.53,out*.047,13,tone)

func wall(height,id):
	var shade=Color(.83,.86,.83)
	var bamboo=id>=3000 and id<=3054
	var red=id>=4300 or id in [1618,1620,1622,1830]
	var pane=10 if id in [1816,1824,1804,1786,1788] else 7 if id in [1982,1984,1986] or red else 11
	block(origin,along*.52,.25,out*.155,7,shade)
	if height<.66:
		fence(.58,true)
		return
	if bamboo:
		for j in 7:
			var x=origin+along*(j-3.)*.148
			post(x,x+Y*(height+rng.randf_range(-.1,.08)),.083,.077,5,Color(.98,.85,.61),5)
		for j in [.18,.81]:block(origin+Y*height*j,along*.52,.07,out*.112,5,INK)
		return
	block(origin+Y*.24,along*.51,height-.28,out*.087,pane,Color(1.,.48,.31) if red else shade)
	block(origin+Y*(height-.22),along*.53,.18,out*.112,5,RED if red else INK)
	block(origin-along*.437,along*.069,height,out*.102,5,RED if field in [3,5,8,19,20] else INK)
	for k in [-1.,1.]:
		var v=out*k
		var root=origin+Y*height
		var edge=root+v*.318
		block(edge-Y*.062,along*.54,.066,v*.044,5,INK)
		face(edge-along*.52,edge+along*.52,root+along*.52+Y*.25,root-along*.52+Y*.25,6,Color(.59,.64,.67))
		for i in range(-2,3):
			var a=root+along*i*.21+Y*.247
			post(a,a+v*.327-Y*.25,.032,.036,6,Color(.62,.69,.71),4)
	block(origin+Y*(height+.238),along*.53,.084,out*.065,6,INK)

func brazier(p):
	block(p,X*.39,.21,Z*.39,7,INK)
	block(p+Y*.21,X*.27,.39,Z*.27,13)
	block(p+Y*.61,X*.35,.11,Z*.35,12,BRASS)
	block(p+Y*.72,X*.21,.43,Z*.21,3)
	block(p+Y*1.15,X*.39,.08,Z*.39,6,INK)
	post(p+Y*1.22,p+Y*1.47,.31,.049,6,INK,4)

func cauldron(p):
	# The four original sections of the bronze incense burner form one vessel.
	for i in 3:
		var leg=Vector3(cos(i*TAU/3.),0.,sin(i*TAU/3.))
		post(p+leg*.67,p+Y*.56+leg*.46,.077,.123,12,INK)
	post(p+Y*.34,p+Y*.51,.39,.76,12,Color(.46,.61,.58),18)
	post(p+Y*.51,p+Y*1.01,.76,.68,12,Color(.62,.78,.7),18)
	for i in [.55,.87,1.02]:
		post(p+Y*i,p+Y*(i+.064),.78,.78,12,BRASS,18)
	post(p+Y*.97,p+Y*1.48,.73,.16,12,Color(.66,.74,.71),14)
	for side in [-1.,1.]:
		var a=p+X*side*.64+Y*.72
		var b=p+X*side*.93+Y*.93
		post(a,b,.052,.044,12,BRASS)
		post(b,p+X*side*.67+Y*1.08,.044,.044,12,BRASS)
	post(p+Y*1.46,p+Y*1.63,.16,.058,12,BRASS)

func rack(at,drum):
	block(at,along*.43,.11,out*.28,5)
	for i in [-1.,1.]:post(at+along*.39*i,at+along*.39*i+Y*1.32,.05,.05,5,RED)
	if drum:
		var hub=at+Y*1.02
		post(hub-out*.4,hub+out*.4,.41,.41,5,RED,16)
		for side in [-1.,1.]:
			for j in 16:
				var a=along*cos(TAU*j/16.)+Y*sin(TAU*j/16.)
				var b=along*cos(TAU*(j+1)/16.)+Y*sin(TAU*(j+1)/16.)
				var p=hub+out*.42*side
				face(p+a*.39,p+b*.39,p+b*.005,p+a*.005,11,Color(.91,.73,.48))
	else:
		block(at+Y*.84,along*.4,.111,out*.11,5,RED)
		for j in range(-2,3):
			var pt=at+along*.14*j
			var top=pt+Y*rng.randf_range(1.06,1.48)
			post(pt,top,.024,.023,5,INK)
			post(top,top+Y*.34,.066,.004,13,WHITE)

static var geometry={}
func build(battle,id,venue=null):
	var key=(venue.tag+"-"+str(hash(venue.walk)) if venue else "")+"-"+str(id)+"-"+str(hash(battle.Bfield.slice(0,8192)))
	field=venue.style if venue else id
	if geometry.has(key):
		_mount(geometry[key])
		return
	snow=field in [0,16]
	region=venue.id if venue else -1
	rng.seed=0x416753+field*773+(venue.id*683 if venue else 0)
	# Work in world X=map Y, Z=map X coordinates, like the scene renderer.
	for x in 64:
		for y in 64:
			var k=battle.bf(1,x,y)
			if k<=0:continue
			if venue and not venue.walk[maxi(0,x-1)*64+y] and not venue.walk[mini(63,x+1)*64+y] and not venue.walk[x*64+maxi(0,y-1)] and not venue.walk[x*64+mini(63,y+1)]:continue
			origin=Vector3(y,0,x)
			var edge=false
			var front=false
			for q in [Vector2i.LEFT,Vector2i.UP,Vector2i.RIGHT,Vector2i.DOWN]:
				var pt=Vector2i(x,y)+q
				if pt.x<0 or pt.y<0 or pt.x>=64 or pt.y>=64:continue
				if battle.bf(1,pt.x,pt.y)==0 and battle.bf(0,pt.x,pt.y)>0:
					edge=true
					if q.x+q.y<0:front=true
			var a=int(x>0 and battle.bf(1,maxi(0,x-1),y)>0)+int(x<63 and battle.bf(1,mini(63,x+1),y)>0)
			var b=int(y>0 and battle.bf(1,x,maxi(0,y-1))>0)+int(y<63 and battle.bf(1,x,mini(63,y+1))>0)
			along=X if b>a or (b==a and k%4==2) else Z
			out=Z if along==X else X
			count+=1
			# Placed on occupied border cells only. Low front silhouettes
			# leave feet and adjacent grid choices exposed.
			var variant=(x*7+y*13+region*5)%17
			if field in [16,17,18,28]:
				if not edge:continue
				if venue:
					front=front or (x>0 and venue.walk[(x-1)*64+y]) or (y>0 and venue.walk[x*64+y-1])
					if x>0 and y>0 and venue.walk[(x-1)*64+y-1]:front=true
				var rise=rng.randf_range(.18,.42) if front else rng.randf_range(1.58,3.12)
				outcrop(origin,rise,rng.randf_range(.65,.94))
				for j in (4 if front else 3):
					var rubble=origin+along*rng.randf_range(-.56,.56)+out*rng.randf_range(-.68,.68)
					outcrop(rubble,rise*rng.randf_range(.09,.35),rng.randf_range(.12,.37))
				if field==16 and not front and variant in [1,3,4,6,7,10,12,13]:
					for j in 4:
						var at=origin+along*rng.randf_range(-.34,.34)+(X+Z)*.32+Y*rise*.79
						post(at,at-Y*rng.randf_range(.27,.95),.048,.002,21,WHITE,6)
				if field!=16 and not front and (x*3+y)%7==1:brazier(origin+Vector3(.57,0.,.53))
				continue
			if field==26:
				if not front and variant%5==0:tree(origin,2796,false)
				elif variant%3==0:crag(origin,.3+variant*.019,.52)
				continue
			if field==27 and k in [2842,2840,2832,2826,3010,3000]:
				fence(.43+float(variant%3)*.08,false)
				if not front and variant in [3,14]:banner(origin+out*.18)
				continue
			if field==15:
				if not front:
					prison(origin)
					if variant%4==0:lantern(origin+out*.21,1.86)
				else:fence(.47,false)
				continue
			if field==29 and id!=29:
				fence(.62,false)
				if not front and variant%4==1:lantern(origin,2.4)
				continue
			if field==22 and not front and variant%3==1:bamboo(origin)
			if field==11 and not front and variant%4==1:tree(origin,4584,true)
			if region in [31,34,58,68,56,48] and not front and variant in [4,11]:
				if region==56:rack(origin,false)
				elif region==31:tree(origin,2792,true)
				else:banner(origin)
			if region in [28,63,16,8] and field==8 and not front and variant in [3,12]:
				if region==28:rack(origin,variant==3)
				else:tree(origin,2794,true)
			if field in [1,22] and edge and not front and (x*3+y*5)%9==2:
				bamboo(origin)
			if field in [6,7,11] and edge and not front and (x+y*5)%7==3:
				tree(origin,4584,true)
			if field in [5,8,10] and edge and not front and variant==6:
				brazier(origin-out*.31)
			if id==29 and edge and (x+y)%2==0:
				practice_post(origin)
				continue
			if field in [15,25] and edge:
				if front:fence(.55,true)
				else:
					prison(origin)
					if (x+y)%4==0:lantern(origin+out*.27,1.88)
				continue
			if k in [3574,3576,3578,2792,2794,2796,2798,2800,2802,2806,2808,2810,4578,4580,4584,4364,4366]:
				tree(origin,k,not front)
			elif k>=3500 and k<3660:
				crag(origin,rng.randf_range(.22,.65),.74)
				if k%4==0:crag(origin+Vector3(.36,0.,-.18),.28,.39)
			elif k>=2286 and k<=2376:
				if field in [3,5,6,7,8,10,21,29] and edge:
					var edge_height=.23 if front else .38
					block(origin,along*.49,edge_height,out*.41,13,Color(.58,.57,.54))
					block(origin+Y*edge_height,along*.49,.062,out*.423,7)
					for j in 3:
						var leafy=origin+along*.23*(j-1)+Y*(edge_height+.18)
						branch(leafy,along+out*(j-1),.79,.73,9,Color(.83,.83,.58))
						branch(leafy+Y*.13,out-along*.5,.71,.49,16,Color(1.18,.81,.44) if region in [34,31,29] else Color(.87,1.07,.77))
					if not front and variant==3:lantern(origin,2.13)
					continue
				if k in [2352,2354,2330,2344,2338]:
					if not edge and rng.randf()>.16:continue
					for j in 3:
						branch(origin+Y*.39,Vector3(cos(j),0,sin(j)),1.21,.96,9 if j==0 else 14,WHITE)
					if not front and rng.randf()<.063:tree(origin,k,true)
				elif edge and rng.randf()<.25:
					branch(origin+Y*.36,X-Z,1.,.93,19 if k<2302 else 16,WHITE)
			elif k in [2702,2704,2706,2708]:
				if k==2702:cauldron(origin-X*.5-Z*.5)
			elif k in [2604,2620,2622,2624]:
				rack(origin,k==2604)
			elif k>=2820 and k<2900:
				if field in [1,2,11,22,26,32]:
					fence(.69 if not front else .4,false)
					if not front and variant%4==1:
						if field==22:bamboo(origin)
						elif field!=32:tree(origin,4584 if field==11 else 2796,true)
				else:fence(.85 if not front else .53,k<2857)
				if (x+y)%7==0 and not front:lantern(origin,2.41)
				if field in [3,8,21,27,29] and (x+y)%5==0 and not front:banner(origin)
				if field==21 and (x+y)%7==2 and not front:rack(origin+out*.42,true)
			elif k in [2510,4664,2268,2274]:brazier(origin)
			elif edge or max(a,b)>0:
				if field in [8,10,22] and (x+y)%7==0 and not front:banner(origin+out*.47)
				wall(.58 if front else 2.28,k)
				if not front and (x+y)%6==1:lantern(origin+out*.31,2.04)
	if vertices.is_empty():return
	var mesh=_mesh()
	if geometry.size()>=(1 if OS.has_feature("mobile") else 3):geometry.erase(geometry.keys()[0])
	geometry[key]=mesh
	_mount(mesh)

func _mount(mesh):
	var item=MeshInstance3D.new()
	item.mesh=mesh
	mat.shader=MATERIAL
	mat.set_shader_parameter("environment_id",field)
	mat.set_shader_parameter("paint",textures())
	if edge_map:mat.set_shader_parameter("edge_map",edge_map)
	if cave_atlas:
		mat.set_shader_parameter("cave_atlas",cave_atlas)
		mat.set_shader_parameter("has_cave_atlas",true)
	item.material_override=mat
	add_child(item)
	var contact=MeshInstance3D.new()
	contact.layers=2
	contact.mesh=item.mesh
	contact.extra_cull_margin=12.
	shadow_mat.shader=MATERIAL
	shadow_mat.set_shader_parameter("projected",true)
	shadow_mat.set_shader_parameter("paint",atlas)
	contact.material_override=shadow_mat
	add_child(contact)
