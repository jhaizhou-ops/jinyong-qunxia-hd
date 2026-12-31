extends SubViewport
## Orthographic miniature of the same rig used in HD scenes, plus a sailing junk.
var hero
var driver
var vessel=Node3D.new()
var cam=Camera3D.new()
var stride={"x":0.,"z":0.,"run":false,"running":true,"intent":null,"look":null,"drive":null,"driveW":0.}
var mesh=ImmediateMesh.new()
var heading=.5
var elapsed=0.
var last=null

static func travel_msaa() -> Viewport.MSAA:
	if preload("res://play/map_guard.gd").on():return Viewport.MSAA_DISABLED
	return Viewport.MSAA_2X if OS.has_feature("mobile") or OS.get_cmdline_user_args().has("--economy") else Viewport.MSAA_4X

static func travel_material(hair: bool, texture: Texture2D) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = texture
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = 1.
	if hair:mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	return mat

func _ready():
	size=Vector2i(224,224)
	transparent_bg=true
	own_world_3d=true
	msaa_3d=Viewport.MSAA_4X
	render_target_update_mode=SubViewport.UPDATE_ALWAYS
	cam.projection=Camera3D.PROJECTION_ORTHOGONAL
	cam.size=3.62
	var env=Environment.new()
	env.background_mode=Environment.BG_CLEAR_COLOR
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("ffe9d3")
	env.ambient_light_energy=.94
	cam.environment=env
	add_child(cam)
	var sun=DirectionalLight3D.new()
	add_child(sun)
	sun.rotation_degrees=Vector3(-48,-34,0)
	sun.light_energy=1.28
	hero=load("res://world/actors/xiaoxiami_v16.glb").instantiate()
	add_child(hero)
	for part in hero.find_children("*","MeshInstance3D",true,false):
		var hair: bool = "hair_shell" in part.name
		var mat := travel_material(hair,load("res://world/actors/xiaoxiami_v16_hair_shell.webp" if hair else "res://world/actors/xiaoxiami_v16_alb2k_ao.webp"))
		part.material_override=mat
	driver=Hero3D.new(hero,JSON.parse_string(FileAccess.get_file_as_string("res://world/actors/xiaoxiami_v16.json")),func(_x,_z):return 0.)
	driver.sole_uniform=func(_i,_v):pass
	add_child(vessel)
	make_boat()

func quad(a,b,c,d,color):
	var normal=(b-a).cross(c-a).normalized()
	mesh.surface_set_normal(normal)
	mesh.surface_set_color(Color(color))
	for v in [a,b,c,a,c,d]:mesh.surface_add_vertex(v)

func stick(a,b,r,col):
	var axis=(b-a).normalized()
	var u=axis.cross(Vector3.FORWARD if absf(axis.z)<.95 else Vector3.RIGHT).normalized()*r
	var v=axis.cross(u)
	quad(a-u,b-u,b+u,a+u,col)
	quad(a-v,b-v,b+v,a+v,col)

func make_boat():
	var obj=MeshInstance3D.new()
	vessel.add_child(obj)
	obj.mesh=mesh
	var mat=StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo=true
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	mat.roughness=1.
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES,mat)
	var prev=[]
	for i in 15:
		var f=i/7.-1.
		var w=.455*(1.-pow(absf(f),2.6))+.03
		var y=.23+.25*f*f
		var z=f*1.5
		var row=[Vector3(-w,y,z),Vector3(w,y,z),Vector3(-w*.68,-.04,z),Vector3(w*.68,-.04,z)]
		if prev:
			quad(prev[0],row[0],row[1],prev[1],"be8852" if i%2==0 else "d19b62")
			for j in 2:
				quad(prev[j],prev[j+2],row[j+2],row[j],"613521")
				stick(prev[j],row[j],.028,"492614")
				stick(prev[j]*.7+prev[j+2]*.3,row[j]*.7+row[j+2]*.3,.017,"edb65d")
		prev=row
	for m in [0,1]:
		var z=.32 if m==0 else -.76
		var h=2.12 if m==0 else 1.4
		stick(Vector3(0,.15,z),Vector3(0,h+.18,z),.032,"562c16")
		var bottom=[]
		for j in 7:
			var f=j/6.
			var width=(.6-.18*f)*h*.53
			var y=lerpf(.49,h,f)
			var left=Vector3(-width,y,z-.23)
			var right=Vector3(width*.72,y+.09,z+.16)
			var center=(left+right)*.5+Vector3(0,0,.22)
			if bottom:
				quad(bottom[0],left,center,bottom[1],"f0ca82")
				quad(bottom[1],center,right,bottom[2],"fde5ac")
			stick(left,center,.016,"873916")
			stick(center,right,.016,"873916")
			bottom=[left,center,right]
		quad(Vector3(0,h+.18,z),Vector3(.1,h+.12,z-.55),Vector3(.1,h-.04,z-.48),Vector3(0,h+.05,z),"ca301a")
		for sign_x in [-1,1]:
			stick(Vector3(0,h+.02,z),Vector3(sign_x*.26,.35,z-.6),.009,"522f1d")
	mesh.surface_end()

# Keep the rig's odometer in natural model units. Integrate displacements,
# never absolute coordinates: changing zoom at rest must not advance a foot.
var centring=false
var was_sailing=false
var travel_clock=1.
func advance(pos,water,dt,factor=1.):
	elapsed+=dt
	var motion=Vector2.ZERO if last==null else pos-last
	last=pos
	var moving=motion.length_squared()>.00000001
	if moving:heading=lerp_angle(heading,atan2(motion.x,motion.y),1.-exp(-dt*13.))
	hero.visible=not water
	vessel.visible=water
	stride.run=moving and not water
	if stride.run:
		var dir=motion.normalized()
		# The last correction to a legal cell centre is not a cardinal input.
		if not centring or stride.intent==null:
			stride.intent=[dir.x,dir.y]
		# In fast-forward or on long frames a full update can skip a contact.
		# Sample the same path in smaller increments; never advance gameplay here.
		var local=motion/factor
		var samples=clampi(ceili(local.length()/.36),1,5)
		for i in samples:
			stride.x+=local.x/samples
			stride.z+=local.y/samples
			driver.update(stride,dt*travel_clock/samples)
	else:
		stride.intent=null
		# Let an outstanding start/stop finish. Sailing never clocks a run loop.
		if not water or not was_sailing or driver.w>0. or driver.one!=null:
			driver.update(stride,dt*travel_clock)
	was_sailing=water
	var base=Vector3(pos.x,0,pos.y)
	vessel.rotation=Vector3(.036*sin(elapsed*2.8),heading,.065*sin(elapsed*2.))
	vessel.position=base+Vector3(0,.04*sin(elapsed*3.),0)
	var target=base+Vector3.UP*.92
	cam.look_at_from_position(target+Vector3(0,7,10),target,Vector3.UP)
