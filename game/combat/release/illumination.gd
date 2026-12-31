extends RefCounted
## Terrain, actor cloth and projected silhouettes share the same light basis.
const MAX_LIGHTS=4
var key=Vector3(1.09,1.,.88)
var sky=Vector3(.91,.97,1.07)
var bounce=Vector3(.40,.36,.27)
var beam=Vector3(-.66,.85,.19)
var axis=Vector2.ZERO
var shadow=Vector2.ZERO
var suns
var depth
var engine_lite=OS.has_feature("mobile") or OS.get_environment("LITE")!=""
var points=PackedVector4Array()
var tints=PackedVector4Array()
var count=0
var floor_y=0.
var last=0
static var foot:Texture2D

static func triple(a):
	return Vector3(a[0],a[1],a[2])
func configure(floor_view,field):
	points.resize(MAX_LIGHTS)
	tints.resize(MAX_LIGHTS)
	var site=floor_view.site
	if site:
		var u=site.data.uniforms
		beam=triple(u.lightDir.v3)
		key=Vector3.ONE.lerp(triple(u.morningkey.arr).normalized()*1.732,.49)
		sky=Vector3.ONE.lerp(triple(u.morningsky.arr).normalized()*1.732,.45)
		bounce=triple(u.morningbounce.arr)
		floor_y=site.height
		suns=site.scene_mats[0].get_shader_parameter("shadowMatrix")
		if floor_view.venue.direct:depth=site.sun_vp.get_texture()
		elif floor_view.props:
			for material in [floor_view.props.mat,floor_view.props.shadow_mat]:
				material.set_shader_parameter("sun",beam)
	elif field in [0,16]:
		key=Vector3(.95,1.04,1.12)
		sky=Vector3(.84,.98,1.16)
		bounce=Vector3(.55,.68,.83)
	elif field in [17,18,25]:
		key=Vector3(1.14,.92,.75)
		sky=Vector3(.79,.91,1.15)
		bounce=Vector3(.23,.18,.17)
	if not site and floor_view.get("locality") and not floor_view.locality.uniforms.is_empty():
		var u=floor_view.locality.uniforms
		beam=triple(u.lightDir.v3)
		key=key.lerp(triple(u.morningkey.arr).normalized()*1.732,.34)
		sky=sky.lerp(triple(u.morningsky.arr).normalized()*1.732,.32)
		bounce=bounce.lerp(triple(u.morningbounce.arr),.46)
		if floor_view.props:
			for material in [floor_view.props.mat,floor_view.props.shadow_mat]:
				material.set_shader_parameter("sun",beam)
	axis=Vector2((beam.x-beam.z)*.707,-beam.y*.866+(beam.x+beam.z)*.3535).normalized()
	shadow=Vector2(beam.z-beam.x,-.5*(beam.x+beam.z))*.54/maxf(.5,beam.y)
	if absf(shadow.y)<.22:shadow.y=.22*signf(shadow.y+.00001)
	if foot==null:
		var im=Image.create(128,64,false,Image.FORMAT_RGBA8)
		for x in 128:
			for y in 64:
				var p=Vector2((x-63.5)/63.5,(y-31.5)/31.5)
				var v=exp(-4.9*p.length_squared())*.55+exp(-12.*p.length_squared())*.22
				im.set_pixel(x,y,Color(.018,.025,.041,v))
		im.generate_mipmaps()
		foot=ImageTexture.create_from_image(im)

func lights(pl,floor_view):
	count=0
	var limit=2 if engine_lite else MAX_LIGHTS
	if pl.active:
		for fx in pl.impacts:
			if fx.floor_only or fx.light<.026:continue
			var k=count
			for j in count:
				if Vector2(points[j].x,points[j].y).distance_squared_to(fx.lamp)<18496.:
					k=j
					break
			if k>=limit:
				k=0
				for j in count:
					if points[j].z<points[k].z:k=j
			if k<count and points[k].z>=fx.light:continue
			if k==count:count+=1
			points[k]=Vector4(fx.lamp.x,fx.lamp.y,minf(1.18,fx.light),maxf(275.,minf(485.,fx.radius+210.)))
			tints[k]=Vector4(fx.tint.r,fx.tint.g,fx.tint.b,1.)
		if pl.impacts and pl.impacts[0].code==33 and pl.impacts[0].master:
			var volley=pl.impacts[0].master
			for ref in volley.reflections:
				if count>=limit:break
				var p=ref[0]
				if p.distance_squared_to(volley.tip)<11000.:continue
				var c=ref[1]
				points[count]=Vector4(p.x,p.y,ref[2]*.79*volley.brightness,321.)
				tints[count]=Vector4(c.r,c.g,c.b,1.)
				count+=1
	if count>0 or last:
		bind(floor_view.light)
		last=count
func bind(mat):
	mat.set_shader_parameter("light_count",count)
	if count>0:
		mat.set_shader_parameter("sources",points)
		mat.set_shader_parameter("pigments",tints)

func subject(actor,stage,i):
	if not foot:return
	var mat=actor.material_body
	if not actor.projection:
		var cast=MeshInstance2D.new()
		actor.projection=cast
		cast.self_modulate.a=.5
		cast.z_as_relative=false
		cast.z_index=-1
		actor.add_child(cast)
		cast.material=mat
		mat.set_shader_parameter("ambient_sky",sky)
		mat.set_shader_parameter("sun_color",key)
		mat.set_shader_parameter("sun_axis",axis)
		mat.set_shader_parameter("ambient_floor",bounce)
		if depth:
			mat.set_shader_parameter("solar_map",depth)
			mat.set_shader_parameter("solar_matrix",suns)
			mat.set_shader_parameter("plane_y",floor_y)
			mat.set_shader_parameter("use_sun",true)
	var body=actor.body
	var ground=actor.position+Vector2.DOWN*maxf(actor.airborne,actor.foot_lift)
	var loc=actor.position+body.position
	mat.set_shader_parameter("map_pose",Vector4(loc.x,loc.y,body.scale.x,body.scale.y))
	mat.set_shader_parameter("anchor_xy",ground)
	bind(mat)
	var cast=actor.projection
	var strength=stage.player.response.shadow(i)
	cast.visible=strength>.018 and body.visible
	if not cast.visible:return
	cast.texture=body.texture
	cast.mesh=body.mesh
	cast.transform=body.transform
	var extend=shadow
	var visibility=.46
	if engine_lite:visibility=.38
	if count:
		var best=0.
		for j in count:
			var away=ground-Vector2(points[j].x,points[j].y+120.)
			var power=points[j].z*(1.-smoothstep(90.,690.,away.length()))
			if power>best:
				best=power
				extend=shadow.lerp(away.normalized()*Vector2(.56,.30),minf(.82,power*.73))
		visibility+=best*.085
	if absf(extend.y)<.09:extend.y=.09 if extend.y>0. else -.09
	mat.set_shader_parameter("projection",Vector4(extend.x,extend.y,(ground.y-loc.y)/body.scale.y,strength*visibility))

func contact(stage,actor,strength):
	if not foot:return
	var elevation=maxf(actor.airborne,actor.foot_lift)
	var pos=stage.player.transform*(actor.position+Vector2.DOWN*elevation)
	var gain=1.-.74*smoothstep(0.,120.,elevation)
	var wide=1.25 if actor.spec.mode=="beast" else 1.
	stage.draw_set_transform(pos,0.,stage.player.scale*Vector2(wide,1.))
	stage.draw_texture_rect(foot,Rect2(-146,-49,292,98),false,Color(1.,1.,1.,strength*gain))
