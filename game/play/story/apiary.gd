extends RefCounted
## 百花谷，原版 408：一只箱子跨两格。410 是看过蜂翼后的重访，不是收箱。
## 同一视图读早期存档时只隐藏整组，避免重复注册日照和透视材质。
const ROWS = [23,26,31,34]
const WOOD = ["41251a","663216","88471f","a76029","bd7937","dc9951","ffca73",
	"202a31","394851","62727b","182627","231a16","9b6932","d49237","ffdd80","902e1e"]
const X = Vector3.RIGHT
const Y = Vector3.UP
const Z = Vector3.BACK
var st := SurfaceTool.new()
var rng := RandomNumberGenerator.new()

static func sync(v,s):
	if not v.has_method("_dress") or not v.main_vp:return
	var parent=v.main_vp.get_node_or_null("Actors")
	if not parent:return
	var yard=parent.get_node_or_null("BaihuaApiary")
	var active=true
	for z in ROWS:
		if s.sdata(20,1,z,26)!=4738 or s.sdata(20,1,z,27)!=4740:
			active=false
			break
	if not yard and active:
		yard=Node3D.new()
		yard.name="BaihuaApiary"
		parent.add_child(yard)
		new().build(v,yard)
		v.shadow_dirty=true
	elif yard and yard.visible!=active:
		yard.visible=active
		v.shadow_dirty=true

func build(v,yard):
	rng.seed=20408
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	hive()
	var mesh=st.commit()
	var wood=StandardMaterial3D.new()
	wood.albedo_texture=grain(v)
	mesh.surface_set_material(0,wood)
	for j in ROWS.size():
		var m=MeshInstance3D.new()
		m.name="Hive"+str(j)
		m.mesh=mesh
		m.position=Vector3(26.5,v.ground(26.5,ROWS[j]),ROWS[j])
		m.rotation.y=[.055,-.06,.09,-.04][j]
		yard.add_child(m)
	v._dress(yard,[],false,true)
	v._apply_uniforms()
	v.update_camera()
	contact(v,yard)
	swarm(v,yard)

# The sun map handles cast shadows. Soft foot contacts fill the short gap
# between those texels and the irregular grass surface, including in shade.
func contact(v,yard):
	var img=Image.create(80,56,false,Image.FORMAT_RGBA8)
	for j in 56:
		for i in 80:
			var x=absf(i-39.5)/36.
			var z=absf(j-27.5)/36.
			var under=1.-smoothstep(.02,.42,Vector2(maxf(x-.49,0.),maxf(z-.16,0.)).length())
			var foot=1.-smoothstep(.055,.24,Vector2(x-.625,z-.295).length())
			img.set_pixel(i,j,Color(.11,.072,.038,.34*under+.52*foot))
	img.generate_mipmaps()
	var mat=StandardMaterial3D.new()
	mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_texture=ImageTexture.create_from_image(img)
	mat.depth_draw_mode=BaseMaterial3D.DEPTH_DRAW_DISABLED
	var plane=PlaneMesh.new()
	plane.size=Vector2(80./36.,56./36.)
	plane.material=mat
	for i in ROWS.size():
		var patch=MeshInstance3D.new()
		patch.mesh=plane
		patch.transform=yard.get_node("Hive"+str(i)).transform
		patch.position.y+=.013
		patch.layers=v.L_MAIN|v.L_THRU
		patch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		yard.add_child(patch)

# One little cedar atlas, with wandering growth lines, dark pores and knots.
func grain(v):
	var img=Image.create(128,512,false,Image.FORMAT_RGB8)
	for i in WOOD.size():
		var paint=Color(WOOD[i])
		var knot=rng.randf_range(23.,104.)
		for y in 32:
			for x in 128:
				var r=Vector2((x-knot)*.32,y-17.).length()
				var t=y+.85*sin(x*.066+i)+.6*sin(x*.14+y*.12)+4.*exp(-r*r*.017)
				var light=1.+rng.randf_range(-.055,.055)
				if i<7:
					light+=.08*sin(t*1.2)+.037*sin(t*3.07)-.12*pow(absf(sin(t*.83)),14.)
					light-=exp(-r*.18)*(.19+.21*sin(r*2.6))
				else:
					light+=.033*sin(t*1.26+x*.13)
					if i in [7,8,9]:light+=.08*sin(.2*x+.3*t)+.09*cos(x*.33-t*.67)
				if i<7:light*=1.-.22*pow(absf(y-15.5)/12.,2.)
				img.set_pixel(x,i*32+y,paint*light)
	img.generate_mipmaps()
	var texture=ImageTexture.create_from_image(img)
	if v.v2_active:v._mip_cache[texture]=texture
	return texture

# Clockwise quads. UVs run along the long edges; the finish is baked once.
func face(a:Vector3,b:Vector3,c:Vector3,d:Vector3,t:int):
	var normal=(c-a).cross(b-a).normalized()
	var lo=rng.randf_range(.02,.18)
	var hi=rng.randf_range(.82,.98)
	if rng.randf()>.5:
		var temp=lo
		lo=hi
		hi=temp
	st.set_normal(normal)
	for i in [0,1,2,0,2,3]:
		st.set_uv(Vector2(lo if i==0 or i==3 else hi,(t+(.16 if i<2 else .84))/16.))
		st.add_vertex([a,b,c,d][i])

func plank(p:Vector3,size:Vector3,t:int,basis:=Basis.IDENTITY):
	var a=basis.x*size.x*.5
	var b=basis.y*size.y*.5
	var c=basis.z*size.z*.5
	for side in [-1.,1.]:
		var z=c*side
		var x=a*side
		face(p+x-b+z,p-x-b+z,p-x+b+z,p+x+b+z,t)
		face(p+x-b-z,p+x-b+z,p+x+b+z,p+x+b-z,t)
	face(p-a+b-c,p+a+b-c,p+a+b+c,p-a+b+c,t+1 if t in [1,2,3,4,7,8,13] else t)
	face(p-a-b+c,p+a-b+c,p+a-b-c,p-a-b-c,0 if t<7 else t)

func peg(p:Vector3,r:float,t:int,depth=.018):
	# Stamped hexagonal escutcheon / a small nail in the front face.
	var cap=p+Z*depth
	for i in 6:
		var a=Vector3(sin(i*PI/3.),cos(i*PI/3.),0.)*r
		var b=Vector3(sin((i+1)*PI/3.),cos((i+1)*PI/3.),0.)*r
		st.set_normal(Z)
		st.set_uv(Vector2(.45,(t+.5)/16.))
		for pt in [cap,cap+a,cap+b]:st.add_vertex(pt)
		face(p+a,p+b,cap+b,cap+a,12)

# Local +Z is the barrel axis. Rounded clay verges and small brass ferrules.
func barrel(p:Vector3,axis:Basis,length:float,r:float,t:int,segments=8):
	var f=axis.z*length*.5
	for i in segments:
		var a=axis*Vector3(cos(TAU*i/segments),sin(TAU*i/segments),0)*r
		var b=axis*Vector3(cos(TAU*(i+1)/segments),sin(TAU*(i+1)/segments),0)*r
		face(p+a-f,p+a+f,p+b+f,p+b-f,t)
		for side in [-1.,1.]:
			st.set_normal(axis.z*side)
			st.set_uv(Vector2(.45,(t+.5)/16.))
			var center=p+side*f
			for point in ([center,center+b,center+a] if side>0 else [center,center+a,center+b]):
				st.add_vertex(point)

func hive():
	# Raised runners and mortised trestle; feet extend slightly into the soil.
	for dx in [-.625,.625]:
		for dz in [-.295,.295]:
			plank(Vector3(dx,.12,dz),Vector3(.115,.31,.117),1)
			barrel(Vector3(dx,.037,dz),Basis(X,-PI*.5),.11,.114,7)
			barrel(Vector3(dx,.103,dz),Basis(X,-PI*.5),.024,.091,12)
		plank(Vector3(dx,.207,0),Vector3(.143,.104,.93),2)
	plank(Vector3(0,.135,0),Vector3(1.46,.078,.094),2)
	plank(Vector3(0,.282,0),Vector3(1.72,.082,.886),2)
	plank(Vector3(0,.59,0),Vector3(1.53,.58,.75),0)
	for i in 4:
		plank(Vector3(0,.393+i*.138,0),Vector3(1.57,.129,.79),[3,4,3,2][i])
	# Recessed flight slit, lip, and amber edge.
	plank(Vector3(0,.401,.401),Vector3(.756,.086,.019),11)
	plank(Vector3(0,.337,.478),Vector3(.94,.046,.241),4)
	plank(Vector3(0,.322,.598),Vector3(.915,.023,.019),2)
	plank(Vector3(0,.457,.433),Vector3(.83,.024,.09),1)
	for i in 12:
		plank(Vector3(.071*i-.39,.361,.517),Vector3(.008,.004,.144),2)
	for x in [-.22,0.,.22]:
		plank(Vector3(x,.401,.417),Vector3(.022,.086,.02),2)
	for sign_x in [-1.,1.]:
		var dx=sign_x*.618
		plank(Vector3(dx,.594,0),Vector3(.083,.566,.816),1)
		plank(Vector3(dx,.598,.412),Vector3(.054,.536,.018),12)
		for y in [.363,.787]:
			plank(Vector3(dx,y,.427),Vector3(.105,.082,.015),7)
			peg(Vector3(dx,y,.435),.024,14)
		# Dark forged end grips and brass sockets.
		for z in [-.13,.13]:
			plank(Vector3(.798*sign_x,.613,z),Vector3(.063,.095,.074),12)
			barrel(Vector3(.831*sign_x,.628,z),Basis(Y,PI*.5),.036,.029,13)
			barrel(Vector3(.843*sign_x,.567,z),Basis(X,PI*.5),.113,.018,10)
		barrel(Vector3(.843*sign_x,.516,0),Basis.IDENTITY,.292,.022,7)
		barrel(Vector3(.843*sign_x,.516,0),Basis.IDENTITY,.172,.026,12)
		for z in [-.33,.33]:
			plank(Vector3(.797*sign_x,.593,z),Vector3(.034,.566,.063),2)
			for y in [.358,.82]:
				barrel(Vector3(.815*sign_x,y,z),Basis(Y,PI*.5),.027,.019,13)
	# Wax seal: a red lacquer hexagon with a five-petal plum blossom.
	peg(Vector3(0,.636,.399),.153,13)
	peg(Vector3(0,.636,.42),.127,15)
	for i in 5:
		peg(Vector3(.058*sin(i*TAU/5.),.636+.058*cos(i*TAU/5.),.443),.033,6,.007)
	peg(Vector3(0,.636,.443),.025,14,.01)
	plank(Vector3(0,.868,0),Vector3(1.685,.07,.925),1)
	plank(Vector3(0,.909,0),Vector3(1.715,.037,.966),5)
	# Two pitched, overlapping courses of blue-green shingles. Copper ridge ends.
	for side in [-1.,1.]:
		var slope=Basis(X,side*.36)
		for k in 3:
			var edge=Vector3(0,1.13-k*.064,side*(.106+k*.176))
			plank(edge,Vector3(1.888,.065,.232),7,slope)
			for i in 10:
				var point=edge+X*((i-4.5)*.189)+slope.y*.035
				plank(point,Vector3(.186,.02,.211),8,slope)
			for i in 9:
				var collar=edge+X*((i-4)*.189)+slope.y*.046
				barrel(collar,slope,.206,.044,8)
				barrel(collar+slope.z*.101*side,slope,.019,.048,9 if k==2 else 7)
				if k==2:
					barrel(collar+slope.z*.113*side,slope,.015,.029,7)
					barrel(collar+slope.z*.123*side,slope,.01,.012,13,6)
			for end in [-1.,1.]:
				plank(edge+X*.948*end,Vector3(.064,.11,.222),2,slope)
		plank(Vector3(0,.936,side*.55),Vector3(1.946,.051,.046),3)
		barrel(Vector3(side*.945,1.211,0),Basis(Y,PI*.5),.078,.099,12,12)
		barrel(Vector3(side*.986,1.211,0),Basis(Y,PI*.5),.026,.075,7,12)
		barrel(Vector3(side*1.006,1.211,0),Basis(Y,PI*.5),.017,.045,13)
		plank(Vector3(side*.93,1.023,0),Vector3(.019,.18,.306),1)
		barrel(Vector3(side*.951,1.035,0),Basis(Y,PI*.5),.035,.067,12,6)
		barrel(Vector3(side*.977,1.035,0),Basis(Y,PI*.5),.026,.041,13,6)
	barrel(Vector3(0,1.214,0),Basis(Y,PI*.5),1.88,.085,8,12)
	for x in [-.68,-.34,0.,.34,.68]:
		barrel(Vector3(x,1.214,0),Basis(Y,PI*.5),.018,.091,7,12)

# All insects share one mesh and one flight clock. No per-bee nodes or scripts.
func swarm(v,yard):
	var fleet=MultiMesh.new()
	fleet.transform_format=MultiMesh.TRANSFORM_3D
	fleet.use_custom_data=true
	fleet.mesh=worker()
	fleet.instance_count=28
	fleet.custom_aabb=AABB(Vector3(23,-1,20),Vector3(8,5,17))
	for i in fleet.instance_count:
		var h=yard.get_node("Hive"+str(i%4))
		fleet.set_instance_transform(i,h.transform)
		fleet.set_instance_custom_data(i,Color((i/4+rng.randf()*.5)/7.,rng.randf(),rng.randf(),rng.randf()))
	for depth in [false,true]:
		var cloud=MultiMeshInstance3D.new()
		cloud.name="BeeDepth" if depth else "Honeybees"
		var mat=ShaderMaterial.new()
		mat.shader=preload("res://play/story/apiary.gdshader")
		mat.set_shader_parameter("depth_pass",depth)
		mat.set_shader_parameter("clip_range",Vector2(v.NEAR,v.RANGE))
		cloud.multimesh=fleet
		cloud.material_override=mat
		cloud.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cloud.layers=(v.L_AUX|v.L_THRU_D) if depth else (v.L_MAIN|v.L_THRU)
		yard.add_child(cloud)

func worker():
	var bee=SurfaceTool.new()
	bee.begin(Mesh.PRIMITIVE_TRIANGLES)
	bee.set_uv(Vector2.ZERO)
	# Tapered abdomen, black girdles, pollen-gold thorax and dark head.
	var rings=[[-.080,.002],[-.057,.022],[-.044,.029],[-.027,.031],[-.013,.027],[.001,.02],[.024,.030],[.045,.023],[.053,.024],[.070,.009]]
	var bands=["392116","f19a22","3a2319","ffc137","482614","c57817","f5b637","34251a","211510"]
	for j in bands.size():
		for i in 7:
			var a=TAU*i/7.
			var b=TAU*(i+1)/7.
			var shade=.77+.23*cos(a)
			bee.set_color(Color(bands[j])*shade)
			for k in [0,1,2,0,2,3]:
				var q=rings[j+(1 if k==1 or k==2 else 0)]
				var t=a if k<2 else b
				bee.add_vertex(Vector3(q[1]*sin(t),q[1]*cos(t),q[0]))
	# Bent legs, dark eyes and paired feelers stay part of the shared draw.
	for side in [-1.,1.]:
		for z in [-.014,.012,.032]:
			bee.set_color(Color("312114"))
			for point in [Vector3(.012,-.012,z),Vector3(.035,-.037,z-.014),Vector3(.023,-.012,z+.011),
					Vector3(.032,-.033,z-.01),Vector3(.038,-.036,z-.015),Vector3(.017,-.046,z-.025),
					Vector3(.019,-.024,z),Vector3(.024,-.019,z+.012),Vector3(.033,-.029,z+.005)]:
				bee.add_vertex(point*Vector3(side,1,1))
		for point in [Vector3(.009,.012,.057),Vector3(.013,.012,.061),Vector3(.025,.031,.084)]:
			bee.add_vertex(point*Vector3(side,1,1))
		bee.set_color(Color("160f14"))
		for point in [Vector3(.019,.003,.047),Vector3(.026,.018,.056),Vector3(.02,-.003,.067)]:
			bee.add_vertex(point*Vector3(side,1,1))
	# Two overlapping pairs, folding back when perched.
	for side in [-1.,1.]:
		for fore in [false,true]:
			var r=1. if fore else .68
			bee.set_color(Color("ffefc0") if fore else Color("cab584"))
			for i in 8:
				bee.set_uv(Vector2(side,0.))
				bee.add_vertex(Vector3(0,.024,.022))
				for j in [i,i+1]:
					var a=TAU*j/8.
					bee.set_uv(Vector2(side,1.))
					bee.add_vertex(Vector3(side*(.048+.046*cos(a))*r,.021,(.013 if fore else -.018)+.022*sin(a)))
	return bee.commit()
