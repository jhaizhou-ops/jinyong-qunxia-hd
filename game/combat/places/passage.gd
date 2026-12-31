extends TextureRect
## Borrow the frozen exploration lens. Nothing is captured from the GPU or
## written into the world, and held input is never replayed across the cut.
var returning=false
var zero=0.
var duration=18.
func prepare(source,stage):
	texture=source.lens_vp.get_texture()
	expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode=TextureRect.STRETCH_SCALE
	z_index=3000
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	material=ShaderMaterial.new()
	material.shader=preload("res://combat/places/passage.gdshader")
	stage.add_child(self)
	size=stage.extent
	if source.walker:
		var hero=source.walker.hero
		var at=Vector3(hero.x,source.ground(hero.x,hero.z)+.96,hero.z)
		var uv=source.cam_main.unproject_position(at)/Vector2(source.render_size)
		material.set_shader_parameter("focus",uv.clamp(Vector2(.2,.23),Vector2(.8,.77)))
	material.set_shader_parameter("steady",stage.preferences.values[0]==1)
	material.set_shader_parameter("ratio",size.x/size.y)
	zero=stage.clock
func tick(stage):
	size=stage.extent
	var f=smoothstep(.0,1.,(stage.clock-zero)/duration)
	material.set_shader_parameter("progress",1.-f if returning else f)
	visible=returning or f<1.
func restore(stage):
	returning=true
	zero=stage.clock
	duration=14.
	tick(stage)
	while stage.clock-zero<duration:
		await stage.get_tree().process_frame
