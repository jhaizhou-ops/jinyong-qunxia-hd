extends MultiMeshInstance2D
## Battle only. Keep the complete main scene, including its original shadows.
## Render one ground plate in the existing cutaway viewport. Its orthographic
## projection is invariant under the battle camera's pans, zooms and shakes.
const WINDOW=preload("res://combat/places/unveil.gdshader")
const SIZE=Vector2(4.20,4.80)
var _last: Array[Vector2] = []
var _window:ShaderMaterial
var _prior=Vector4.ZERO

func prepare(site):
	var lo=Vector2(128,128)
	var hi=-lo
	for k in site.venue.walk.size():
		if not site.venue.walk[k]:continue
		var x=k%64
		var z=k/64
		var pt=Vector2(x-z,(x+z)*.5)
		lo=lo.min(pt)
		hi=hi.max(pt)
	var middle=(hi+lo)*.5
	var span=hi-lo+Vector2(6.,9.)
	var density=minf(64.,(1280. if site.lite else 1664.)/maxf(span.x,span.y))
	var vp=site.thru_vp
	var cam=site.cam_thru
	vp.size=Vector2i((span*density).ceil())
	vp.transparent_bg=true
	span=Vector2(vp.size)/density
	var at=Vector3(middle.y+.5*middle.x,site.height,middle.y-.5*middle.x)
	cam.size=span.x/sqrt(2.)
	cam.near=site.NEAR
	cam.far=site.NEAR+site.RANGE
	cam.transform=Transform3D(site.cam_main.basis,at+site.cam_main.basis.z*site.CAM_DIST)
	var white=Image.create(1,1,false,Image.FORMAT_RGBA8)
	white.fill(Color.WHITE)
	var enabled=ImageTexture.create_from_image(white)
	# Keep the raised paving in halls but not furniture or the walls above it.
	var level=site.height if site.venue.id in [51,83] else maxf(site.height,0.)
	for m in site.thru_mats:
		m.set_shader_parameter("fade",enabled)
		m.set_shader_parameter("player",Vector3(-100.,level+.005,-100.))
	vp.render_target_update_mode=SubViewport.UPDATE_ONCE
	_window=ShaderMaterial.new()
	_window.shader=WINDOW
	_window.set_shader_parameter("plate",vp.get_texture())
	_window.set_shader_parameter("zmap",site.aux_vp.get_texture())
	_window.set_shader_parameter("zrange",Vector3(site.NEAR,site.RANGE,site.CAM_DIST))
	_window.set_shader_parameter("plate_view",Vector4(middle.x,middle.y,1./span.x,1./span.y))
	_window.set_shader_parameter("window_size",SIZE)
	_window.set_shader_parameter("cellblock",site.venue.tag=="d082")
	_window.set_shader_parameter("grotto",site.venue.tag=="o083")
	material=_window
	var mesh=QuadMesh.new()
	mesh.size=SIZE
	var batch=MultiMesh.new()
	batch.transform_format=MultiMesh.TRANSFORM_2D
	batch.use_custom_data=true
	batch.mesh=mesh
	batch.instance_count=32
	batch.visible_instance_count=0
	multimesh=batch

func track(player,step,base,pitch,dim):
	# The battle player already includes touch pan, zoom and recoil.
	position=player.position
	scale=player.scale*step
	var view=Vector4((640.-base.x)/pitch,(360.-base.y)/pitch,pitch,dim)
	if view!=_prior:
		_prior=view
		_window.set_shader_parameter("eye",view)
	var batch=multimesh
	if batch.instance_count<player.units.size():
		batch.instance_count=player.units.size()
		_last.clear()
	var n=0
	for i in player.units:
		var actor=player.units[i]
		if not actor.visible:continue
		var foot=actor.position/step
		if _last.size()<=n or _last[n]!=foot:
			if _last.size()<=n:_last.append(foot)
			else:_last[n]=foot
			batch.set_instance_transform_2d(n,Transform2D(0.,foot-Vector2(0.,.99)))
			batch.set_instance_custom_data(n,Color(foot.x,foot.y,0.,0.))
		n+=1
	if batch.visible_instance_count!=n:batch.visible_instance_count=n
