extends RefCounted
## 苍龙原档独有陈设。合并几何并提供共享渲染器所需的顶点颜色、材质、原始法线。
var pos := PackedVector3Array()
var uv := PackedVector2Array()
var paint := PackedFloat32Array()
var surface := PackedFloat32Array()
var normals := PackedFloat32Array()
var indices := PackedInt32Array()
const WOOD := 0x75402a
const DARK := 0x442621
const GOLD := 0xd6a45e
const STONE := 0xaca690

func add(mesh: PrimitiveMesh, at: Vector3, color: int, mat: int, basis := Basis.IDENTITY):
	var arr := mesh.get_mesh_arrays()
	var start := pos.size()
	var c := Vector3(color>>16,(color>>8)&255,color&255)/255.0
	for i in arr[Mesh.ARRAY_VERTEX].size():
		pos.append(at + basis*arr[Mesh.ARRAY_VERTEX][i])
		uv.append(arr[Mesh.ARRAY_TEX_UV][i])
		var n:Vector3 = basis*arr[Mesh.ARRAY_NORMAL][i]
		paint.append_array(PackedFloat32Array([c.x,c.y,c.z]))
		surface.append_array(PackedFloat32Array([mat,0.0,1.0]))
		normals.append_array(PackedFloat32Array([n.x,n.y,n.z]))
	for j in arr[Mesh.ARRAY_INDEX]:
		indices.append(start+j)

func box(x,y,z,w,h,d,c=WOOD,k=11,r=0.0):
	var m:=BoxMesh.new()
	m.size=Vector3(w,h,d)
	add(m,Vector3(x,y,z),c,k,Basis(Vector3.RIGHT,r))

func ball(x,y,z,w,h,d,c,k=11,rot=0.0):
	var m:=SphereMesh.new()
	m.radius=1.0
	m.height=2.0
	m.radial_segments=12
	m.rings=7
	var arr:=m.get_mesh_arrays()
	var b:=Basis(Vector3.RIGHT,rot).scaled_local(Vector3(w,h,d))
	var start:=pos.size()
	add(m,Vector3(x,y,z),c,k)
	for i in arr[Mesh.ARRAY_VERTEX].size():
		pos[start+i]=Vector3(x,y,z)+b*arr[Mesh.ARRAY_VERTEX][i]
		var n:Vector3=(b.inverse().transposed()*arr[Mesh.ARRAY_NORMAL][i]).normalized()
		var j:int=(start+i)*3
		normals[j]=n.x
		normals[j+1]=n.y
		normals[j+2]=n.z

func finish() -> ArrayMesh:
	var a: Array=[]
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX]=pos
	a[Mesh.ARRAY_TEX_UV]=uv
	a[Mesh.ARRAY_INDEX]=indices
	a[Mesh.ARRAY_CUSTOM0]=paint
	a[Mesh.ARRAY_CUSTOM1]=surface
	a[Mesh.ARRAY_CUSTOM2]=normals
	var mesh:=ArrayMesh.new()
	var flags=(Mesh.ARRAY_CUSTOM_RGB_FLOAT<<Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)|(Mesh.ARRAY_CUSTOM_RGB_FLOAT<<Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)|(Mesh.ARRAY_CUSTOM_RGB_FLOAT<<Mesh.ARRAY_FORMAT_CUSTOM2_SHIFT)
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a,[],{},flags)
	return mesh

func shape(kind:String) -> ArrayMesh:
	match kind:
		"gate":
			box(0,1.28,0,.98,2.56,.139,0x84231b)
			for t in [-1,1]:
				box(t*.441,1.286,0,.073,2.574,.192,DARK)
				for level in [.205,1.216,2.363]:
					box(0,level,.082*t,.941,.092,.046,0x9c7141)
					for j in [-1,0,1]:ball(.327*j,level,t*.119,.033,.034,.021,GOLD)
				ball(.241,1.154,t*.129,.099,.109,.045,0xa77a36)
		"seal":
			box(0,1.335,0,.616,2.719,.969,0xffffff,54)
			for s in [-1,1]:
				for y in [.119,1.84,2.56]:box(s*.318,y,0,.034,.066,.942,GOLD,40)
				for t in [-1,1]:
					box(s*.328,1.373,t*.415,.054,2.671,.079,WOOD,41)
					for j in 6:ball(s*.37,.34+.36*j,t*.421,.068,.058,.058,GOLD,40)
		"stone_jamb":
			box(0,1.419,0,.785,2.84,1,0xffffff,50)
			for h in [.169,2.671]:box(0,h,0,.861,.336,1,0xffffff,51)
		"blade":
			box(0,.738,0,.156,1.415,.062,0x887974,41)
			for i in [-1,1]:box(i*.077,.759,0,.019,1.392,.042,0x655c54,40)
			box(0,1.473,0,.582,.102,.106,GOLD,40)
			box(0,1.752,0,.089,.52,.096,DARK,38)
			for j in 6:box(0,1.55+.072*j,0,.112,.021,.112,GOLD,40)
			ball(0,2.046,0,.104,.081,.076,GOLD,40)
			for i in 6:ball(.184*cos(i),.05,.192*sin(i),.194,.183+.067*cos(i),.196,0x93887a,30)
		"falcon":
			for s in [-1,1]:
				ball(s*.168,.227,.021,.053,.234,.058,0xad6426,31)
				for j in [-1,0,1]:ball(s*.165+.067*j,.063,.133,.042,.034,.155,0xca872d,31)
			ball(0,.814,0,.321,.546,.339,0x513f34,31,.081)
			ball(0,1.317,.109,.207,.331,.215,0x594338,31,.219)
			ball(0,1.567,.231,.224,.211,.235,0x3e322a,31)
			for s in [-1,1]:
				for i in 9:
					var z:=.208-i*.074
					ball(s*(.297+.063*sin(i*.35)),.848-.037*i,z,.073,.416+.057*cos(i*.7),.096,0x473d32 if i%2 else 0x605041,31,.51)
				ball(.158*s,1.605,.367,.042,.044,.043,0xf5b854,31)
				ball(.17*s,1.611,.387,.023,.024,.027,0x221b18,31)
			ball(0,1.522,.474,.092,.074,.146,0xe0a03d,31,-.21)
			ball(0,1.473,.58,.047,.069,.042,0xb56928,31)
		"altar":
			box(0,.424,0,3.911,.837,.801,DARK)
			box(0,.873,0,4,.111,.897,0x962019)
			for s in [-1,1]:
				box(0,.766,s*.423,3.98,.118,.068,0x991c14)
				box(0,.699,s*.449,3.982,.032,.031,GOLD)
				for j in range(-3,4):
					box(j*.544,.418,s*.401,.486,.49,.036,0x96452c)
					ball(j*.544,.529,s*.434,.053,.046,.039,GOLD)
		"mat":
			ball(0,.036,0,.432,.043,.432,0xe2ba7a)
			ball(0,.057,0,.375,.036,.375,0xb48a55)
		"sack":
			ball(0,.143,0,.378,.174,.268,0xad8149)
			ball(.35,.148,0,.113,.101,.17,0x7c542c)
		"grass","reed":
			for j in 17:
				var angle:=2.41*j
				var len_y:=.209+.096*cos(j*1.438)+(.32 if kind=="reed" else 0.0)
				var m:=CylinderMesh.new()
				m.top_radius=.003
				m.bottom_radius=.026
				m.height=len_y*1.36
				m.radial_segments=4
				m.rings=1
				add(m,Vector3(.216*sin(angle),len_y*.49,.205*cos(angle)),0x577237 if j%2 else 0x728944,11,Basis(Vector3.UP,angle)*Basis(Vector3.RIGHT,.68))
				if kind=="reed" and j%3==0:
					ball(.247*sin(angle),len_y,.25*cos(angle),.034,.093,.035,0xc59c57)
		"cushion":
			box(0,.07,0,.807,.125,.737,0x94431f)
			box(0,.139,0,.709,.019,.649,0xba7031)
			for s in [-1,1]:
				box(.354*s,.13,0,.023,.033,.726,GOLD)
				box(0,.13,.333*s,.747,.033,.023,GOLD)
		"hedge":
			for j in range(-3,4):
				var t:=.131*j
				ball(t,.174,.09*sin(j*4.1),.175,.205+.038*sin(j*3.8),.16,0x485834,11)
				ball(t,.29,.14*cos(j*2.1),.109,.221,.12,0x758442,11)
		"jamb":
			for side in [-1,1]:
				box(.728*side,1.315,0,.538,2.64,.231,0x77452c)
				box(.728*side,.249,0,.546,.498,.279,0x999185)
				box(.471*side,1.312,0,.079,2.63,.324,DARK)
				for h in [.164,.42,2.446]:box(.471*side,h,0,.092,.053,.338,GOLD)
			box(0,2.514,0,.979,.181,.219,DARK)
		"iron":
			box(0,1.19,0,.191,2.381,.933,0x514741,11)
			for j in [-1,1]:
				box(0,1.22,.436*j,.259,2.454,.114,0x41342b)
				for h in [.1,1.811,2.36]:box(.107*j,h,0,.036,.092,1,0x81653b)
				for t in range(-3,4):box(.114*j,1.963,t*.117,.028,.424,.052,0x282128)
		"seat":
			for s in [-1,1]:
				for t in [-1,1]:box(.267*s,.246,.231*t,.068,.479,.068,WOOD,38)
				box(.243*s,.749,-.247,.056,.626,.052,DARK,38)
			box(0,.483,0,.62,.062,.574,WOOD,38)
			box(0,1.029,-.252,.703,.084,.084,DARK,38)
			box(0,.736,-.235,.127,.541,.057,WOOD,38)
		"couch":
			box(0,.287,0,2.883,.417,.933,WOOD,38)
			box(0,.564,0,2.775,.17,.904,0x813227,39)
			box(0,.988,-.387,2.817,.859,.146,WOOD,38)
			for s in [-1,1]:
				box(1.281*s,.831,.054,.249,.392,.815,WOOD,38)
				for j in 3:ball(1.28*s+.052*j-.05,1.061,.282,.053,.099,.063,GOLD,40)
			for j in [-1,0,1]:box(j*.736,.204,.483,.626,.036,.031,GOLD,40)
		"canopy":
			box(0,.311,0,2.86,.336,1.64,DARK,38)
			box(0,.524,0,2.738,.146,1.54,0xe3c895,31)
			box(-.953,.67,0,.463,.168,1.139,0x9a4234,39)
			for s in [-1,1]:
				for t in [-1,1]:
					box(1.364*s,.924,.77*t,.077,1.848,.077,WOOD,38)
					for i in 6:
						var h:=.653+.18*i
						ball(s*(1.338-.045*i),h,t*.767,.069+.042*i,.216,.052,0x9a3327,39)
					box(1.337*s,1.112,.77*t,.144,.089,.149,GOLD,40)
				box(0,1.698,s*.789,2.818,.274,.072,0xc38630,31)
				box(0,1.544,s*.79,2.846,.063,.113,GOLD,40)
			box(0,1.861,0,2.984,.157,1.799,0xc29646,31)
			box(0,1.953,0,2.755,.044,1.59,WOOD,38)
		"jar","wine":
			ball(0,.264,0,.312,.301,.303,0x824224,31)
			ball(0,.451,0,.248,.117,.25,0x9d6339,31)
			ball(0,.54,0,.189,.067,.189,0x66331a,31)
			ball(0,.586,0,.146,.031,.146,0x2d201b,31)
			if kind=="wine":
				ball(0,.612,0,.221,.075,.221,0xac3120,39)
				box(0,.644,0,.327,.064,.105,GOLD,40)
			else:
				for j in range(-1,2):box(.101*j,.622,0,.093,.053,.311,WOOD,38)
		"sticks":
			for j in range(4):
				for t in range(-4,5):
					var sign_t:=1.0 if j%2==0 else -1.0
					var rot:=.817*sign_t+.143*sin(j*7.14+t)
					var x:=.06*t
					var z:=-sign_t*.052*t
					var h:=.05+j*.079
					var m:=CylinderMesh.new()
					m.top_radius=.027
					m.bottom_radius=.041
					m.height=.743+.106*cos(t*2.31)
					m.radial_segments=6
					m.rings=1
					add(m,Vector3(x,h,z),WOOD,38,Basis(Vector3.UP,rot)*Basis(Vector3.RIGHT,PI/2))
		"rocks","stonepile":
			for j in range(5 if kind=="rocks" else 2):
				var r:=.214+.06*cos(2.931*j)
				ball(.209*sin(2.23*j),.133+j*.061,.246*cos(2.23*j),r,.193,r*1.116,0x9c8367,30,j*.701)
		"redfrog":
			ball(0,.196,0,.296,.176,.334,0xa7241b,31)
			ball(0,.294,.17,.265,.157,.217,0xd63720,31)
			for s in [-1,1]:
				ball(.188*s,.411,.223,.08,.074,.067,0xe79333,31)
				ball(.188*s,.434,.268,.046,.046,.025,0x311913,31)
				ball(.286*s,.109,-.113,.143,.109,.191,0x982419,31)
				ball(.27*s,.071,.231,.064,.056,.161,0xc63619,31)
				for t in range(3):ball(.17*s,.34,-.174+.082*t,.035,.038,.031,0xe28832,31)
		"tile":
			box(0,.011,0,.992,.047,.992,0x776e62,30)
		"runner":
			box(0,.013,0,1,.039,1,0x993326,39)
		"rune":
			box(0,1.228,0,.094,2.393,.907,0x744932,38)
			for t in range(-2,3):
				box(.059,1.219,.177*t,.044,2.282,.023,0xa68944,40)
			for h in [.114,2.32]:box(.031,h,0,.148,.088,.99,GOLD,40)
		"rock_end":
			var rng:=RandomNumberGenerator.new()
			rng.seed=673
			for i in range(-5,8):
				var z:=i*.534
				var height:=3.21+.365*cos(z*2.1)
				box(.65,height*.5-.22,z,1.63,height+.3,.613,0xbfa17c,2)
				for j in 5:
					var rad:=rng.randf_range(.361,.609)
					ball(.144+rng.randf_range(-.04,.16),.28+j*.63,z+cos(j*5+i)*.069,rad,.606,rad*1.31,0xad976e,2,rng.randf_range(-.42,.42))
				for j in 3:
					var rad:=rng.randf_range(.06,.189)
					ball(-.411+rng.randf_range(-.183,.19),.032,z+.19*j,rad,.745*rad,rad*1.03,0xbca775,3)
		"corridor":
			# 高昌迷宫新横墙与两头旧墙相接，避免重复内面。
			box(0,1.484,0,11.46,2.992,.736,0xffffff,1)
			for level in [[.135,.31,.887,2],[.332,.098,.85,16],[2.38,.257,.764,7],[2.856,.134,.804,2],[2.964,.118,.85,16]]:
				box(0,level[0],0,11.47,level[1],level[2],0xffffff,level[3])
			for i in range(-5,6):
				box(i,3.035+.022*cos(i*5.413),0,.996,.155+.038*sin(i*3.37),.817,0xffffff,2)
				for side in [-1,1]:
					for j in 4:
						ball(i+.23*j-.34,.038,.436*side,.144,.062+.031*cos(i+j*1.669),.109,0xab8873,14)
		"stone":
			box(0,.097,0,.881,.19,.531,0x7f817a)
			box(0,.218,0,.746,.091,.386,STONE)
			box(0,.969,0,.658,1.468,.254,0x898a80)
			box(0,1.698,0,.591,.086,.239,0x9a998a)
			box(0,1.755,0,.496,.039,.194,STONE)
			for j in [-1,1]:
				box(0,.985,.129*j,.553,1.297,.008,0xbcb69d)
				for s in [-1,1]:
					box(.237*s,.997,.135*j,.013,1.225,.009,0x696358)
					box(0,.997+.606*s,.135*j,.481,.014,.009,0x696358)
		"offering":
			box(0,.113,0,.836,.21,.692,DARK)
			box(0,.553,0,.749,.707,.612,0x772616)
			box(0,.914,0,.855,.088,.724,WOOD)
			box(0,.965,0,.36,.016,.064,0x271b16)
			for a in [-1,1]:
				box(.347*a,.535,0,.051,.707,.655,GOLD)
				box(0,.535,.309*a,.612,.438,.016,0xa3391a)
				for h in [.277,.79]:box(0,h,.323*a,.712,.027,.023,GOLD)
				ball(0,.572,.326*a,.104,.097,.023,GOLD)
		"table":
			for a in [-1,1]:
				for b in [-1,1]:
					box(a*.337,.418,b*.33,.082,.788,.082,DARK)
					box(a*.337,.115,b*.33,.092,.044,.092,GOLD)
				box(0,.668,.321*a,.675,.12,.083,WOOD)
				box(.337*a,.668,0,.078,.12,.648,WOOD)
			box(0,.795,0,.911,.089,.885,WOOD)
			box(0,.737,0,.86,.031,.854,GOLD)
		"case":
			for x in [-.365,.365]:
				for z in [-.295,.295]:
					box(x,.422,z,.079,.843,.079,DARK)
					box(x,.087,z,.088,.054,.088,GOLD)
				box(x,.48,0,.055,.614,.575,WOOD)
			box(0,.461,-.285,.767,.666,.069,DARK)
			for h in [.172,.433,.777]:
				box(0,h,0,.737,.049,.568,WOOD)
			box(0,.841,0,.886,.097,.76,0x985639)
			box(0,.781,0,.857,.023,.725,GOLD)
			for j in 4:
				box(.143,.217+j*.043,0,.295,.039,.243,0xd6b580 if j%2 else 0x3f586b)
		"slats":
			for j in 10:
				box(.034+j*.066,0,0,.041,.55,.061,0x995337)
			for h in [-.26,.26]:
				box(.329,h,0,.66,.054,.072,DARK)
			ball(.58,.028,.054,.041,.041,.034,GOLD)
		"chest":
			box(0,.232,0,.918,.37,.67,WOOD)
			for s in [-1,1]:
				for h in [.078,.397]:box(0,h,s*.344,.939,.046,.037,GOLD)
				box(s*.452,.236,0,.05,.346,.692,DARK)
				for t in [-1,1]:
					box(.38*s,.215,.343*t,.055,.34,.042,GOLD)
					for y in [.12,.33]:ball(.38*s,y,.37*t,.017,.018,.013,0xffdc86)
			ball(0,.323,.354,.082,.092,.034,GOLD)
			box(0,.328,.389,.017,.052,.017,DARK)
			box(0,.423,0,.842,.016,.6,0x78291b)
		"lid":
			box(0,.029,.333,.94,.064,.69,WOOD)
			for i in 12:
				var a:float=(i+.5)*PI/12
				var y:float=.045+.21*sin(a)
				var z:float=.335-.328*cos(a)
				var angle:float=-atan2(.21*cos(a),.328*sin(a))
				box(0,y,z,.941,.05,.099,0x8f4326,11,angle)
				for dx in [-.442,.442,-.311,.311]:box(dx,y+.013,z,.039,.061,.099,GOLD,11,angle)
			for dx in [-.45,.45]:ball(dx,.068,.335,.027,.181,.325,DARK)
			box(0,.024,.71,.087,.17,.034,GOLD)
		"marten":
			# 3632 在 1067 中为貂，四肢蜷缩，尾端向背部卷起。
			ball(0,.321,0,.177,.166,.394,0xe4b468,31,-.27)
			ball(0,.426,.265,.129,.177,.192,0xffdc9c,31,-.29)
			ball(0,.536,.387,.158,.143,.164,0xf6c781,31)
			ball(0,.506,.513,.105,.071,.11,0xffe1b0,31)
			ball(0,.52,.61,.042,.029,.023,0x34251b,31)
			for s in [-1,1]:
				ball(.113*s,.654,.334,.071,.085,.047,0xd4955a,31)
				ball(.115*s,.662,.37,.045,.048,.019,0x784430,31)
				ball(.094*s,.57,.505,.025,.031,.023,0x271c1a,31)
				ball(.105*s,.17,-.174,.087,.13,.151,0xc1874d,31)
				for t in [-.17,.213]:
					ball(.107*s,.119,t,.049,.116,.053,0x8f6144,31)
					ball(.105*s,.046,t+.057,.053,.038,.083,0x55372b,31)
			for j in 12:
				var t:=j/11.0
				var r:=.055+.055*sin(t*PI)
				ball(.097*sin(t*PI),.274+.461*t,-.254-.347*sin(t*2.24),r,.106,r,0xffe6b5 if j>=8 else 0xe3ae70,31)
		"bones","stele","mound":
			return relic(kind)
		_:
			push_error("未定义陈设 "+kind)
	return finish()

## 046 金蛇山洞的尸骨、墓碑、坟包：pipeline/scene-port/snake_cave_relics.py 雕好的网格，明暗已烘进顶点，随 App 走不进资源包
func relic(kind:String) -> ArrayMesh:
	var d:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://world_dragon/s046/relics.json"))[kind]
	var p:=Marshalls.base64_to_raw(d.pos)
	var n:=Marshalls.base64_to_raw(d.nor)
	var c:=Marshalls.base64_to_raw(d.rgba)
	var f:=Marshalls.base64_to_raw(d.idx)
	for i in int(d.n):
		pos.append(Vector3(p.decode_s16(i*6),p.decode_s16(i*6+2),p.decode_s16(i*6+4))/10000.0)
		uv.append(Vector2.ZERO)
		paint.append_array([c[i*4]/255.0,c[i*4+1]/255.0,c[i*4+2]/255.0])
		surface.append_array([31.0,0.0,c[i*4+3]/255.0])
		normals.append_array([n.decode_s8(i*3)/127.0,n.decode_s8(i*3+1)/127.0,n.decode_s8(i*3+2)/127.0])
	for i in range(0,f.size(),2):
		indices.append(f.decode_u16(i))
	return finish()
