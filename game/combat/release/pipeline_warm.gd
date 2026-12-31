extends SubViewport
## Draw the same material paths into a tiny isolated pass once per process.
## In particular the curled petals and analytic blade trails use different
## canvas vertex formats. Merely preloading their shader does not compile them.
static var ready_once=false
static func attach(stage):
	if ready_once or DisplayServer.get_name()=="headless":return
	if preload("res://combat/places/prepare.gd").submitted:return
	ready_once=true
	var pass_view=load("res://combat/release/pipeline_warm.gd").new()
	stage.add_child(pass_view)

func _ready():
	size=Vector2i(16,16)
	disable_3d=true
	render_target_update_mode=SubViewport.UPDATE_ONCE
	var root=Node2D.new()
	add_child(root)
	var ink=preload("res://combat/filament.gd").new()
	root.add_child(ink)
	ink.dart(Vector2.ZERO,Vector2(13,9),3.,Color.WHITE,1.)
	var cracks=preload("res://combat/ground_burst.gd").new()
	cracks.cracks=[[Vector2.ZERO,Vector2(13,9),3.,0.]]
	cracks.material=ShaderMaterial.new()
	cracks.material.shader=cracks.FISSURE
	cracks.add_child(cracks.air)
	root.add_child(cracks)
	var trails=preload("res://combat/release/trails.gd").new()
	root.add_child(trails)
	trails.submit([[Vector2.ZERO,Vector2(5,5),Vector2(12,6),1.,1.,Color.WHITE]])
	# A fatal hit uses a coloured, non-indexed mesh instead of the guard
	# quad. Force compilation before that first kill, including its vertex layout.
	var shards=preload("res://combat/shatter.gd")
	for crowded in [false,true]:
		var piece=MeshInstance2D.new()
		piece.mesh=shards.mesh(crowded)
		piece.material=ShaderMaterial.new()
		piece.material.shader=preload("res://combat/skin.gdshader")
		piece.material.set_shader_parameter("dims",Vector2(12,12))
		piece.material.set_shader_parameter("break_tick",.1)
		piece.material.set_shader_parameter("scatter_ground",12.)
		piece.texture=preload("res://combat/legend.gd").texture("silk",0)
		root.add_child(piece)
	var petals=preload("res://combat/legend.gd").new()
	petals.add_petal(root,Vector2(4,4),0.,.8,6.,3.,.2,0.,0.,1.,0,Color.WHITE)
	for shader in [preload("res://play/battle_paper.gdshader"),preload("res://combat/matter.gdshader"),preload("res://combat/air.gdshader")]:
		var rect=ColorRect.new()
		rect.material=ShaderMaterial.new()
		rect.material.shader=shader
		rect.size=Vector2(10,10)
		root.add_child(rect)
	await get_tree().process_frame
	await get_tree().process_frame
	queue_free()
