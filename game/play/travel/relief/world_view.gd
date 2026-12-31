extends "res://play/travel/traveller.gd"
const Guard:=preload("res://play/map_guard.gd")
var Bank
var ship_paint
var grove_paints={}
var ledge_mat
var terrain_mat
var ocean_mat
var model_mat
var sun_light
var chunks=[]
var terrain_tiles := Node3D.new()
var travel_patch := MeshInstance3D.new()
var foliage={}
var compounds={}
var current_lod=128
var close_filter=-1
var model_lod=0
var look_center=Vector2.ZERO
var yaw=.0
var cam_pitch=.73
var px=60.
var smoothed_y=-1.
var last_cell=Vector2i(-1,-1)
var lst_radius=-1
var section=-1
var low_power=false
var peak_ms=0.
var air
var cliffs={}
var pine_groups={}
var ridge_view=false
var on_trail=false
var use_detail=not OS.get_cmdline_user_args().has("--classic-relief")
var branch_grade={}
var panorama=0.
var regional=0.
var fog_layer
var birds=preload("res://play/travel/relief/flock.gd").new()
var tile_ms=0.
var draw_roofs=true

# Both editions share shader resources. Per-viewport materials carry the masks.
var landmark_light: Shader
func bind_mat(shader,keys):
	var mat=ShaderMaterial.new()
	mat.shader=shader
	for k in keys:mat.set_shader_parameter(k,Bank.maps["district-ground" if k=="district_ground" else k])
	return mat

func _ready():
	if Bank==null:Bank=preload("res://play/travel/relief/bank.gd").new()
	# The base view calls make_boat() immediately. Commit staged hull and
	# fabric textures first, even if first boot interrupted a partial upload.
	Bank.load_all()
	super._ready()
	low_power=OS.has_feature("mobile") or OS.get_cmdline_user_args().has("--economy")
	if art_index.is_empty():art_index=exterior_index(Bank)
	ledge_mat=bind_mat(preload("res://play/travel/relief/crests.gdshader"),["rock_ink","exposure_map"])
	for child in hero.find_children("*","MeshInstance3D",true,false):
		if child.material_override is StandardMaterial3D:
			trail_materials.append(child.material_override)
	var families={30:0,29:4,31:8,100:12,42:16,43:20}
	for family in families:
		var mat=ShaderMaterial.new()
		mat.shader=preload("res://play/travel/relief/grove.gdshader")
		mat.set_shader_parameter("family",float(families[family]))
		mat.set_shader_parameter("trees",Bank.maps.grove)
		mat.set_shader_parameter("exposure_map",Bank.maps.exposure_map)
		grove_paints[family]=mat
	terrain_mat=bind_mat(preload("res://play/travel/relief/earth.gdshader"),["terrain","zones","land","paths","paper","grass","earth","cliff","granite","valley","schist","district_ground","voyage_field","pigment","inkfield","exposure_map","headlands"])
	ocean_mat=bind_mat(preload("res://play/travel/relief/sea.gdshader"),["zones","paper","voyage_field","pigment","exposure_map","headlands"])
	landmark_light=MAP_LIGHT
	model_mat=bind_mat(preload("res://play/travel/relief/solid.gdshader"),["paper","pigment","roof","granite","name40","name28","wine","chan_canopy","chan_cypress","chan_roof","chan_wall","cliff","schist"])
	# Only Dragon's survey contains the approach and tidal masks.
	terrain_mat.set_shader_parameter("dragon_finish",Bank.dragon)
	ocean_mat.set_shader_parameter("dragon_finish",Bank.dragon)
	ocean_mat.set_shader_parameter("foreshore",Bank.maps["district-ground"])
	model_mat.set_shader_parameter("chart_biome",Bank.maps.land)
	model_mat.set_shader_parameter("sprays",Bank.maps.leaf_paint if use_detail and Bank.trail_forms.size()==42 else vista_leaves())
	msaa_3d=travel_msaa()
	transparent_bg=false
	cam.keep_aspect=Camera3D.KEEP_WIDTH
	cam.near=.15
	cam.far=420.
	cam.environment.background_mode=Environment.BG_COLOR
	cam.environment.background_color=Color("163743")
	cam.environment.ambient_light_color=Color("dbe7ff")
	cam.environment.ambient_light_energy=.46
	cam.environment.reflected_light_source=Environment.REFLECTION_SOURCE_DISABLED
	for child in get_children():
		if child is DirectionalLight3D:sun_light=child
	sun_light.rotation_degrees=Vector3(-40,-47,0)
	sun_light.light_color=Color("ffebc8")
	sun_light.light_energy=1.18
	sun_light.shadow_enabled=true
	sun_light.shadow_bias=.018
	sun_light.shadow_normal_bias=.67
	sun_light.directional_shadow_mode=DirectionalLight3D.SHADOW_ORTHOGONAL
	sun_light.directional_shadow_max_distance=240.
	sun_light.shadow_opacity=.88
	add_child(terrain_tiles)
	travel_patch.layers=1<<19
	travel_patch.material_override=terrain_mat
	travel_patch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	travel_patch.hide()
	add_child(travel_patch)
	for y in 15:
		for x in 15:
			var patch=MeshInstance3D.new()
			patch.layers=1<<19
			patch.mesh=Bank.grid[current_lod]
			patch.material_override=terrain_mat
			patch.position=Vector3(x*32+15.5,0,y*32+15.5)
			patch.custom_aabb=AABB(Vector3(-16,-1,-16),Vector3(32,9,32))
			patch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			terrain_tiles.add_child(patch)
			chunks.append(patch)
	var sea=MeshInstance3D.new()
	sea.layers=1<<18
	sea.mesh=Bank.water
	sea.position=Vector3(239.5,0,239.5)
	sea.material_override=ocean_mat
	sea.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sea)
	make_boundary()
	air=bind_mat(preload("res://play/travel/relief/vapour.gdshader"),["paper"])
	var sheet=MeshInstance3D.new()
	fog_layer=sheet
	var quad=QuadMesh.new()
	quad.size=Vector2.ONE*2
	sheet.mesh=quad
	sheet.material_override=air
	sheet.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sheet.extra_cull_margin=1600.
	air.render_priority=98
	add_child(sheet)
	add_child(birds)

# Unshadowed background pines share four meshes. Batch by species, keeping
# the near shadow casters on their original spatial tiles. The camera may
# move within one streaming cell without rebuilding the instance buffers.
var batch_pines := false
var pine_ids := PackedInt32Array()
var pine_focus := Vector3.ZERO
var pine_tilt := 0.
var pine_size := Vector2.ZERO

# Bound each static cluster once, including the shader's billboard swivel
# and maximum sway. Split only dense tiles, not individual trees per frame.
static func pine_clusters(rows: PackedFloat32Array) -> Array:
	var groups := {}
	for i in range(0,rows.size(),12):
		var key := Vector2i.ZERO
		if rows.size()>12*3:
			# Cluster near the normal viewing slope. Actual bounds below are
			# in world coordinates and stay valid at every camera elevation.
			key=Vector2i(floori(rows[i+3]),floori(rows[i+11]-rows[i+7]))
		if not groups.has(key):groups[key]=PackedFloat32Array()
		groups[key].append_array(rows.slice(i,i+12))
	var result := []
	for group:PackedFloat32Array in groups.values():
		var bounds := AABB()
		for i in range(0,group.size(),12):
			var sx := 1.62*sqrt(group[i]*group[i]+group[i+2]*group[i+2])+.04
			var sy := absf(group[i+5])
			var root := Vector3(group[i+3],group[i+7],group[i+11])
			var box := AABB(root-Vector3(sx,.6*sy,sx),Vector3(2.*sx,2.5*sy,2.*sx))
			bounds=box if i==0 else bounds.merge(box)
		result.append([bounds.get_center(),bounds.size*.5,group])
	return result

func update_ridges(region,grade):
	var live={}
	var table=Bank.trail_archive if on_trail else Bank.crag_archive
	var cells=Bank.candidates(region,Bank.face_pages) if on_trail else table.keys()
	for key in cells:
		# 0 是山岩。1 是沿原版三维院墙排布的地基石和草边，2 是配套陈设。
		# 插画地标和苍龙的独立布局都不沿用原版墙线。
		if (chart_exterior or Bank.dragon) and (key.z==1 or key.z==2):continue
		var side=4 if on_trail and key.z!=2 else 8
		var tile_rect=Rect2(Vector2(key.x,key.y)*side,Vector2(side,side))
		if not region.intersects(tile_rect) or (key.z and grade):continue
		live[key]=true
		if not cliffs.has(key):
			var part=MeshInstance3D.new()
			part.mesh=Bank.trail_mesh(key) if on_trail else Bank.crag(key)
			part.material_override=model_mat
			part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON if key.z==2 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(part)
			cliffs[key]=part
	for key in cliffs.keys():
		if not live.has(key):
			cliffs[key].hide()
			cliffs[key].queue_free()
			cliffs.erase(key)
	var alive={}
	pine_ids.clear()
	var groups=Bank.trail_trees if on_trail else Bank.local_trees
	var active_ids=Bank.candidates(region,Bank.tree_pages) if on_trail else range(groups.size())
	for i in active_ids:
		var tree=groups[i]
		var side=4 if on_trail else 8
		var rect=Rect2(Vector2(tree.tile)*side,Vector2(side,side))
		if not region.intersects(rect):continue
		var simple=tree.species>=4 or grade or rect.get_center().distance_to(look_center)>(6. if low_power else 9.)
		if on_trail:
			# Distance to the box, not its centre: crossing a tile edge should not
			# swap every tree on screen. Hysteresis keeps zoom reversals stable.
			var axis=(rect.get_center()-look_center).abs()-Vector2(2.,2.)
			var gap=axis.max(Vector2.ZERO).length()
			var coarse=branch_grade.get(i,true)
			var limit=2.7 if low_power else 4.8
			var cutoff=42. if low_power else 30.
			simple=tree.species>=4 or px<cutoff+(-3. if not coarse else 3.) or gap>limit+(1.6 if not coarse else 0.)
			branch_grade[i]=simple
		if panorama>.54 and (low_power or tree.amount>36):simple=true
		if batch_pines and simple:
			if not tree.has("clusters"):tree.clusters=pine_clusters(Bank.frame_rows(tree.data))
			pine_ids.append(i)
			continue
		var index=i*2+int(simple)+1000000*int(chart_exterior)
		alive[index]=true
		if pine_groups.has(index):continue
		var part=MultiMeshInstance3D.new()
		var mm=MultiMesh.new()
		mm.mesh=Bank.trail_forms[tree.species%4+21*int(simple)] if on_trail else Bank.pine_form(tree.species%4+4*int(simple))
		mm.transform_format=MultiMesh.TRANSFORM_3D
		var rows=Bank.frame_rows(tree.data) if chart_exterior else tree.data
		if rows.is_empty():
			part.free()
			continue
		mm.instance_count=rows.size()/12
		mm.buffer=rows
		part.multimesh=mm
		part.extra_cull_margin=1.47 if mm.mesh==Bank.portrait[100] else .49 if on_trail else 0.
		part.material_override=grove_paints[100] if mm.mesh==Bank.portrait[100] else model_mat
		part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if simple else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		pine_groups[index]=part
		add_child(part)
	if batch_pines:refresh_pines()
	for key in pine_groups.keys():
		if not alive.has(key) and not (batch_pines and key<0):
			pine_groups[key].hide()
			pine_groups[key].queue_free()
			pine_groups.erase(key)

func refresh_pines():
	pine_focus=Vector3(look_center.x,smoothed_y,look_center.y)
	pine_tilt=cam_pitch
	pine_size=Vector2(1.,float(size.y)/size.x)*cam.size
	var batches: Array[PackedFloat32Array]=[]
	for i in 4:batches.append(PackedFloat32Array())
	var half_view := pine_size*.5+Vector2(.52,.64)
	var sn := sin(pine_tilt)
	var cs := cos(pine_tilt)
	for i in pine_ids:
		var tree=Bank.trail_trees[i]
		for cluster in tree.clusters:
			var d:Vector3=cluster[0]-pine_focus
			var r:Vector3=cluster[1]
			if absf(d.x)>half_view.x+r.x:continue
			var pitch_pad := .022*(absf(d.y)+absf(d.z)+r.y+r.z)
			if absf(cs*d.y-sn*d.z)<=half_view.y+cs*r.y+sn*r.z+pitch_pad:
				batches[tree.species%4].append_array(cluster[2])
	for species in batches.size():
		var rows=batches[species]
		if rows.is_empty():
			if pine_groups.has(-1-species):pine_groups[-1-species].hide()
			continue
		var index=-1-species
		if not pine_groups.has(index):
			var part=MultiMeshInstance3D.new()
			var mm=MultiMesh.new()
			mm.mesh=Bank.trail_forms[21+species]
			mm.transform_format=MultiMesh.TRANSFORM_3D
			part.multimesh=mm
			part.extra_cull_margin=.49
			part.material_override=model_mat
			part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			pine_groups[index]=part
			add_child(part)
		var group=pine_groups[index]
		group.show()
		# Compare the CPU copies; reading MultiMesh.buffer back stalls the GPU.
		if group.get_meta(&"pine_rows",PackedFloat32Array())==rows:continue
		group.set_meta(&"pine_rows",rows)
		var batch=group.multimesh
		if batch.instance_count!=rows.size()/12:batch.instance_count=rows.size()/12
		batch.buffer=rows

func set_extent(target):
	var base=Vector2(target)
	var ratio=minf(1.,(800. if Guard.tier()>1 else 1170. if low_power else 1780.)/base[base.max_axis_index()])
	size=Vector2i((base*ratio).round()).max(Vector2i(4,4))
	lst_radius=-1

func make_foliage(k,grade,close_id):
	var holder=Node3D.new()
	if chart_exterior and Bank.ledges.has(k):
		var ledge=MeshInstance3D.new()
		ledge.mesh=Bank.ledges[k]
		ledge.material_override=ledge_mat
		ledge.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(ledge)
	if not Bank.blocks.has(k):
		add_child(holder)
		return holder
	for mm in Bank.multi(k,grade,close_id,on_trail,chart_exterior):
		var part=MultiMeshInstance3D.new()
		part.multimesh=mm
		part.extra_cull_margin=1.47 if mm.mesh==Bank.portrait[100] else .49 if on_trail else 0.
		part.material_override=grove_paints[100] if mm.mesh==Bank.portrait[100] else model_mat
		part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if grade==1 else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		holder.add_child(part)
	add_child(holder)
	return holder

func add_building(key,detail):
	if detail==3:
		var tex=illustration(key)
		if tex:return map_landmark(key,tex)
		push_error("Missing mmap graphic for %s"%key)
		detail=0
	var pair=Bank.house(key) if detail==2 else Bank.lodge(key) if on_trail and not Bank.dragon and Bank.lodges.has(key) else Bank.building(key,detail)
	var holder=Node3D.new()
	var roof=null
	for j in 2:
		if not pair[j]:continue
		var part=MeshInstance3D.new()
		part.mesh=pair[j]
		part.material_override=model_mat
		holder.add_child(part)
		if j==1:roof=part
	add_child(holder)
	var basement=null
	if detail==2 and Bank.info[key].wall_cells==0 and Bank.info[key].roofs.is_empty() and key!=6:
		basement=MeshInstance3D.new()
		basement.mesh=Bank.building(key,0)[0]
		basement.material_override=model_mat
		basement.visible=false
		holder.add_child(basement)
	return {"node":holder,"roof":roof,"detail":detail,"basement":basement}

func refresh_chunks(span,grade,detail):
	var t=Time.get_ticks_usec()
	var size_z=span*size.y/size.x/maxf(.29,sin(cam_pitch))
	var half=Vector2(span,size_z)*.5
	var c=absf(cos(yaw))
	var s=absf(sin(yaw))
	var margin=Vector2(c*half.x+s*half.y,s*half.x+c*half.y)+Vector2(4.,6.)+Vector2.ONE*(8.*panorama)
	var region=Rect2(look_center-margin,margin*2.)
	local_detail(region,on_trail and px>=18.)
	update_ridges(region.grow(4.),grade)
	var active={}
	var a=Vector2i((region.position/16.).floor()).max(Vector2i.ZERO)
	var b=Vector2i((region.end/16.).ceil()).min(Vector2i(30,30))
	for y in range(a.y,b.y):
		for x in range(a.x,b.x):
			var k=Vector2i(x,y)
			if not Bank.blocks.has(k) and not (chart_exterior and Bank.ledges.has(k)):continue
			var g=grade
			if g==0 and (Vector2(k)*16.+Vector2(8,8)).distance_to(look_center)>22.:g=1
			if low_power and detail<0 and Bank.density.get(k,0)>155:g=1
			if low_power and g==0 and (detail<0 or k.distance_to(Vector2i(Bank.info[detail].center/16.))>0):g=2
			var key=Vector4i(x,y,g+3*int(chart_exterior),close_filter)
			if not foliage.has(key):foliage[key]=make_foliage(k,g,close_filter)
			active[key]=true
	for key in foliage.keys():
		if not active.has(key):
			foliage[key].hide()
			foliage[key].queue_free()
			foliage.erase(key)
	for id in Bank.info:
		# Two pairs of locations share the same world footprint. When inspecting
		# an annex, temporarily show that exact room instead of the outer compound.
		var site=Bank.info[id]
		var group=site.primary
		var selected=detail if detail>=0 and Bank.info[detail].primary==group else group
		var annex=id!=selected
		if annex or not region.has_point(site.center):
			if compounds.has(id):
				compounds[id].node.hide()
				compounds[id].node.queue_free()
				compounds.erase(id)
			continue
		var d=int(Bank.props.has(id*2+1) and (detail==id or (panorama>.08 and id in [27,28]) or (detail<0 and grade==0 and not low_power and site.center.distance_to(look_center)<5.25)))
		if (on_trail and px>=18. or Bank.dragon and detail>=0) and Bank.districts.has(id):d=2
		if (chart_exterior or (Bank.dragon and (panorama<.025 and not ridge_view or not Bank.props.has(id*2)))) and art_index.has(id):d=3
		if compounds.has(id) and compounds[id].detail!=d:
			compounds[id].node.hide()
			compounds[id].node.queue_free()
			compounds.erase(id)
		if not compounds.has(id):compounds[id]=add_building(id,d)
	if chart_exterior:prefetch_prints(region.grow(10.))
	tile_ms=(Time.get_ticks_usec()-t)*.001
	peak_ms=maxf(peak_ms,tile_ms)

func sync_camera(center,scale_px,angle,tilt,world_width,detail,panels,dt):
	px=scale_px
	yaw=angle
	cam_pitch=tilt
	look_center=center
	var span=world_width/scale_px
	cam.size=span
	regional=smoothstep(0.,8.,minf(minf(center.x-152.,216.-center.x),minf(center.y-204.,268.-center.y)))
	var goal=maxf(.04,Bank.height(center))
	if detail>=0:goal=Bank.info[detail].level+.22
	goal=lerpf(goal,1.63 if detail==40 else 4.01,panorama)
	if span>35:goal=lerpf(goal,.54,smoothstep(35.,96.,span))
	if smoothed_y<0:smoothed_y=goal
	smoothed_y=lerpf(smoothed_y,goal,1.-exp(-dt*7.6))
	var target=Vector3(center.x,smoothed_y,center.y)
	var dir=Vector3(sin(yaw)*cos(tilt),sin(tilt),cos(yaw)*cos(tilt))
	var range_z=span*size.y/size.x
	var depth=maxf(24.,range_z/maxf(.16,sin(tilt))*.64+12.)
	var pull=smoothstep(.015,.98,panorama)
	if pull>.01:
		cam.near=1.1
		cam.projection=Camera3D.PROJECTION_PERSPECTIVE
		depth=lerpf(maxf(100.,span*8.),(4.68 if detail==40 else 12.6),1.-pow(1.-pull,4.))
		cam.fov=rad_to_deg(2.*atan(.5*span/depth))
		cam.far=depth+94.
	else:
		cam.near=.15
		cam.projection=Camera3D.PROJECTION_ORTHOGONAL
		cam.far=depth*2.
	sun_light.directional_shadow_max_distance=depth*2.+panorama*13.
	cam.look_at_from_position(target+dir*depth,target,Vector3.UP)
	select_surface(center,span,range_z,tilt,angle,detail)
	var dense=px>37. and (not low_power or detail>=0)
	if panorama>.51 and detail!=40:dense=false
	var lod=128 if dense else (64 if px>12. else 32)
	if lod!=current_lod:
		for p in chunks:p.mesh=Bank.grid[lod]
		current_lod=lod
	cover_ground(center,span,range_z,tilt,angle,detail)
	sun_light.shadow_enabled=Guard.tier()==0 and (px>(37. if low_power else 24.) or (ridge_view and not low_power))
	sun_light.rotation_degrees=Vector3(lerpf(-40.,-31.,regional),lerpf(-47.,-56.,regional),0)
	var studio=1.-smoothstep(.0,.025,panorama) if use_detail and detail<0 else 0.
	sun_light.light_color=Color("ffebc8").lerp(Color("ffdfac"),regional).lerp(Color("ffe6b9"),studio*.64)
	sun_light.light_energy=lerpf(1.18,1.52,regional)+.078*studio*(1.-regional)
	cam.environment.ambient_light_color=Color("dbe7ff").lerp(Color("abc9e1"),regional)
	cam.environment.ambient_light_energy=lerpf(.46,.52,regional)+.023*studio
	birds.visible=panorama>.86
	if birds.visible:birds.advance(dt,detail==40)
	else:birds.seconds=0.
	# Keep the distant mountain wash, but fade it out as the walking camera
	# closes in. Skip the depth-reading overlay entirely at trail scale.
	var mist=regional*lerpf(.55 if detail>=0 else .84,1.,panorama)
	if detail<0:
		var aerial=.12*smoothstep(15.,34.,px) if use_detail else 0.
		var trail=maxf(mist,aerial)*(1.-smoothstep(29.,61.,px))
		mist=lerpf(trail,mist,smoothstep(.015,.25,panorama))
	fog_layer.visible=mist>.001 and Guard.tier()<2
	air.set_shader_parameter("centre",target)
	air.set_shader_parameter("phase",elapsed)
	air.set_shader_parameter("width",maxf(4.,span))
	air.set_shader_parameter("vista",panorama)
	air.set_shader_parameter("intensity",mist)
	model_mat.set_shader_parameter("regional",regional)
	terrain_mat.set_shader_parameter("regional",regional)
	var travel=panorama<.025 and Bank.trail_forms.size()==42 and use_detail
	if travel and (detail==27 or detail==40 or detail==(93 if Bank.dragon else 28)) and not Bank.maps.has("sprays") and not leaf_reader:
		var worker=Thread.new()
		if worker.start(Bank.read_vista_leaves)==OK:leaf_reader=worker
	if travel!=on_trail:
		for batch in [cliffs,pine_groups,foliage]:
			for item in batch.values():
				item.hide()
				item.queue_free()
			batch.clear()
		for lodge in compounds.keys():
			if not (Bank.lodges.has(lodge) or Bank.districts.has(lodge)):continue
			if compounds.has(lodge):
				compounds[lodge].node.hide()
				compounds[lodge].node.queue_free()
				compounds.erase(lodge)
		branch_grade.clear()
		on_trail=travel
		terrain_mat.set_shader_parameter("terrain",Bank.maps["shell" if travel else "terrain"])
		model_mat.set_shader_parameter("sprays",Bank.maps.leaf_paint if travel else vista_leaves())
		model_mat.set_shader_parameter("use_paint",travel)
		lst_radius=-1
	var strength=smoothstep(13.,58.,px)*float(on_trail)
	ocean_mat.set_shader_parameter("near_water",strength)
	model_mat.set_shader_parameter("trail_mix",strength)
	terrain_mat.set_shader_parameter("trail_mix",strength)
	var grade=int(px<(42. if low_power else 30.))
	var key=Vector2i((center/2.).floor())
	var radius=2000000*int(on_trail and px>=18.)+1000000*int(on_trail and px>45.)+ceili(span/3.)+100*roundi(tilt*6.)+1000*roundi(angle*3.)+100000*int(panorama>.54)
	var exterior=on_trail and (detail<0 or Bank.dragon) and not ridge_view and not art_index.is_empty()
	if exterior!=chart_exterior:
		chart_exterior=exterior
		for old in borders.values():
			old.hide()
			old.queue_free()
		borders.clear()
		lst_radius=-1
	var batching:bool=exterior and detail<0 and angle==0. and panorama==0. and span<=80. and tilt>.5 and tilt<PI*.5
	if batching!=batch_pines:
		batch_pines=batching
		lst_radius=-1
	if on_trail and not chart_exterior:Bank.warm_next(look_center)
	var projected_half=Vector2(span,range_z/sin(tilt)).length()*.5
	var rim=not ridge_view and panorama<.025 and minf(minf(center.x,center.y),minf(479.-center.x,479.-center.y))<projected_half+12.
	if rim!=boundary.visible:boundary.visible=rim
	if rim:strand_mat.set_shader_parameter("actor",hero.position)
	var filter_id=detail if detail>=0 and projected_half<(5.6 if detail==40 else 8.15) and look_center.distance_to(Bank.info[detail].center)<.7 else -1
	if filter_id!=close_filter or key!=last_cell or radius!=lst_radius or grade!=model_lod or section!=detail or detail>=0 and draw_roofs!=panels:
		close_filter=filter_id
		if span<129:refresh_chunks(span,grade,detail)
		last_cell=key
		lst_radius=radius
		section=detail
		model_lod=grade
		draw_roofs=panels
		for id in compounds:
			if compounds[id].roof:compounds[id].roof.visible=(id!=section or panels)
			if compounds[id].basement:compounds[id].basement.visible=(id==section and not panels)
	elif batch_pines and not pine_ids.is_empty():
		# While panning inside the same streaming tile the camera can expose
		# new points. Repack only when the previous conservative margin runs out.
		var dx=absf(center.x-pine_focus.x)+.5*(span-pine_size.x)
		var dy=absf(center.y-pine_focus.z)+absf(smoothed_y-pine_focus.y)+.5*(range_z-pine_size.y)
		if dx>.51 or dy>.63 or absf(tilt-pine_tilt)>.021:
			refresh_pines()
	if chart_exterior:
		for id in compounds:
			if compounds[id].detail==3:
				compounds[id].node.material_override.set_shader_parameter("walker",Vector3(-100.,0.,-100.) if detail>=0 else hero.position)
	model_mat.set_shader_parameter("inspect",float(detail>=0 or ridge_view))
	model_mat.set_shader_parameter("line_of_sight",Vector2(hero.position.y,tan(cam_pitch)))

func place_player(pos,sailing,dt,factor):
	var moving=last!=null and pos.distance_squared_to(last)>.0001
	advance(pos,sailing,dt,factor)
	bounce(pos,dt)
	var level=0. if sailing else maxf(0.,Bank.height(pos))
	var base=Vector3(pos.x,level,pos.y)
	hero.position=base-Vector3.UP*float(driver.info._ground)*driver.scale*factor
	ledge_mat.set_shader_parameter("walker",base)
	hero.scale=Vector3.ONE*driver.scale*factor
	hero.visible=hero.visible and section<0 and not ridge_view
	vessel.position=base+Vector3(0,.04*sin(elapsed*3.),0)
	vessel.scale=Vector3.ONE*.82
	if sailing:ship_paint.set_shader_parameter("phase",elapsed)
	if section<0:
		for ink in grove_paints.values():
			ink.set_shader_parameter("walker",base)
			ink.set_shader_parameter("phase",elapsed)
			ink.set_shader_parameter("reach",1.54 if sailing else 1.92*factor)
	for mat in [terrain_mat,ocean_mat,model_mat]:
		mat.set_shader_parameter("actor",pos)
		mat.set_shader_parameter("phase",elapsed)
	model_mat.set_shader_parameter("subject_height",1.92 if sailing else 2.25*factor)
	if section>=0 or ridge_view:terrain_mat.set_shader_parameter("actor",Vector2(-10,-10))
	if not sailing:ocean_mat.set_shader_parameter("actor",Vector2(-10,-10))
	var course=Vector2(sin(heading),cos(heading))
	ocean_mat.set_shader_parameter("course",course)
	model_mat.set_shader_parameter("vessel_axis",course*1.07 if sailing and use_detail else Vector2.ZERO)
	ocean_mat.set_shader_parameter("moving",float(moving))

# Exact reuse for a stationary actor. Clearance only depends on the
# immutable height field, position and whether travel probes are active.
var last_probe=Vector2.INF
var last_kind=false
var last_result=0.
func clearance(p: Vector2) -> float:
	var tight: bool=on_trail and section<0 and not ridge_view
	if p==last_probe and tight==last_kind:return last_result
	last_probe=p
	last_kind=tight
	var floor_height:=maxf(.0,Bank.height(p))
	var angle:=.0
	# At the eastern saddle the outer shoulder sample used to catch the
	# cliff on the actor's left, even when the centre ray was completely clear.
	# Only feet need clearance at the first sample; retain the full test at range.
	var bend:=0.
	if tight:
		bend=(1.-smoothstep(.69,1.9,absf(p.x-191.85)))*smoothstep(231.75,234.,p.y)*(1.-smoothstep(244.,246.5,p.y))
	var weight0:=maxf(bend,.92 if tight else 0.)
	for j: int in range(1,19):
		var d:=j*.25
		var local:=maxf(bend,.92 if tight else 0.)*(1.-smoothstep(.3,1.53,d))
		var side:=lerpf(.28,.112,local)
		# atan2 is monotonic in the rise because distance is positive.
		var high:=maxf(Bank.height(p+Vector2(-side,d)),Bank.height(p+Vector2(side,d)))
		var rise:=maxf(high,Bank.height(p+Vector2(0,d)))-floor_height
		if rise>.1:angle=maxf(angle,atan2(rise+lerpf(.11,.024,local),d))
	# Protect the mouths recessed into the southern slope. Keep orbit/vista unchanged.
	if tight:
		for id in ([2,4,78,84,85,91] if Bank.dragon else [2,67,78]):
			var loc=Bank.info[id]
			var weight=1.-smoothstep(2.4,5.4,p.distance_to(loc.center))
			if weight>0.:
				var roof_line=0.
				for j in range(4,19):
					var d:=j*.25
					var rise=Bank.height(loc.center+Vector2(0,d))-loc.level
					roof_line=maxf(roof_line,atan2(rise+.08,d))
				angle=maxf(angle,roof_line*weight)
	last_result=minf(1.21,angle)
	return last_result

func project(p):
	return cam.unproject_position(Vector3(p.x,maxf(0.,Bank.height(p)),p.y))/Vector2(size)

func pick(uv):
	var origin=cam.project_ray_origin(uv*Vector2(size))
	var dir=cam.project_ray_normal(uv*Vector2(size))
	var hit=origin-dir*(origin.y/dir.y)
	var cell=Vector2(hit.x,hit.z)
	# Trace the front surface rather than selecting a hidden valley behind the ridge.
	for j in 66:
		var z=8.-j*.125
		var b=hit+dir*(z/dir.y)
		var p=Vector2(b.x,b.z)
		var level=maxf(0.,Bank.shell_height(p) if on_trail else Bank.height(p))
		if level>=z:
			hit+=dir*(level/dir.y)
			cell=Vector2(hit.x,hit.z)
			break
	return cell

var borders={}
var recently_seen={}
func fetch_instances(rec):
	var painted=chart_exterior and Bank.portrait.has(rec[0])
	# The same immutable instance buffer can be reused on returning across a seam.
	if rec.size()==4:
		var prev=rec[3].get_ref()
		if prev and prev.mesh==(Bank.portrait[rec[0]] if painted else Bank.local_shapes[rec[0]]):return prev
	var batch=MultiMesh.new()
	batch.mesh=Bank.portrait[rec[0]] if painted else Bank.local_shapes[rec[0]]
	batch.transform_format=MultiMesh.TRANSFORM_3D
	batch.instance_count=rec[1]
	batch.buffer=Bank.anchor_rows(rec[2])
	if rec.size()==3:rec.append(weakref(batch))
	else:rec[3]=weakref(batch)
	return batch

var leaf_reader: Thread
func vista_leaves():
	if not Bank.maps.has("sprays"):
		var layers=leaf_reader.wait_to_finish() if leaf_reader else Bank.read_vista_leaves()
		leaf_reader=null
		Bank.maps.sprays=Bank.paint_layers(layers)
	return Bank.maps.sprays

func _exit_tree():
	if leaf_reader:
		leaf_reader.wait_to_finish()
		leaf_reader=null
	for t in ink_readers.values():t.wait_to_finish()
	ink_readers.clear()
	ink_ready.clear()
	Bank.finish_reads()

func local_detail(region,show_all):
	var keep={}
	if show_all:
		if not chart_exterior and (not Bank.dragon or panorama>.025):Bank.prefetch(region.grow(14.))
		var a=Vector2i((region.position/12.).floor()).max(Vector2i.ZERO)
		var b=Vector2i((region.end/12.).ceil()).min(Vector2i(40,40))
		for y in range(a.y,b.y):
			for x in range(a.x,b.x):
				var key=Vector2i(x,y)
				if not Bank.scatter_tiles.has(key):continue
				keep[key]=true
				if borders.has(key):continue
				var tile=Node3D.new()
				borders[key]=tile
				var retained=[]
				for rec in Bank.scatter_tiles[key]:
					# Omit extra rock spikes, duplicate approach props and ornamental
					# enclosure groves, not the DOS forest or road vegetation.
					if chart_exterior and (rec[0]<9 or (rec[0]>=17 and rec[0]<=21)):continue
					var record=rec
					if chart_exterior and (rec[0] in [29,30,31,41,42,43]):
						var rows=Bank.frame_rows(rec[2])
						if rows.is_empty():continue
						if rows.size()!=rec[2].size():record=[rec[0],rows.size()/12,rows]
					var m=fetch_instances(record)
					retained.append(m)
					var node=MultiMeshInstance3D.new()
					node.multimesh=m
					if rec[0] in [17,19,20,41,43]:node.extra_cull_margin=.49
					if rec[0]==44:
						node.extra_cull_margin=3.5
						node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					if chart_exterior and grove_paints.has(rec[0]):
						node.material_override=grove_paints[rec[0]]
						node.extra_cull_margin=1.46
					else:node.material_override=model_mat
					if (rec[0]>=9 and rec[0]<17) or (rec[0]>=22 and rec[0]<29):node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					tile.add_child(node)
				add_child(tile)
				recently_seen.erase(key)
				if recently_seen.size()>=32:recently_seen.erase(recently_seen.keys()[0])
				recently_seen[key]=retained
	for key in borders.keys():
		if not keep.has(key):
			borders[key].hide()
			borders[key].queue_free()
			borders.erase(key)

# One shared mesh, one draw, one mast. Heading and hull roll remain owned by Traveller.
func make_boat():
	Bank.river_assets()
	var hull=MeshInstance3D.new()
	hull.mesh=Bank.river_hull
	ship_paint=bind_mat(preload("res://play/travel/relief/junk.gdshader"),["fabrics"])
	hull.material_override=ship_paint
	vessel.add_child(hull)

# These two visibility layers are local to this SubViewport.
var surface_state=0
var filled=false
# In the unrotated orthographic view, the visible part of the height field
# fits one grid. Use the same sample lattice and triangle diagonal as the
# 32-cell tiles. Project the entire vertical AABB, not just the actor plane.
func cover_ground(center: Vector2,span: float,rise: float,tilt: float,angle: float,detail: int):
	if detail<0 and not ridge_view and panorama==0. and angle==0. and tilt>.59 and tilt<PI*.5 and span<32. and cam.projection==Camera3D.PROJECTION_ORTHOGONAL:
		var half_z := .5*rise/sin(tilt)
		var lo := center-Vector2(span*.5,half_z+(smoothed_y+1.)/tan(tilt))
		var hi := center+Vector2(span*.5,half_z+(8.-smoothed_y)/tan(tilt))
		# Round out by at least half a cell, snap to the map's -0.5 origin.
		var extent := ((hi-lo+Vector2(2,2))/8.).ceil()*8.
		if extent.x<=32. and extent.y<=32.:
			var mid := ((hi+lo)*.5+Vector2(.5,.5)).round()
			mid=mid.clamp(extent*.5,Vector2(480,480)-extent*.5)-Vector2(.5,.5)
			var mesh=Bank.travel_grid(Vector2i(extent),current_lod)
			if travel_patch.mesh!=mesh:
				travel_patch.mesh=mesh
				travel_patch.custom_aabb=AABB(Vector3(-extent.x*.5,-1.,-extent.y*.5),Vector3(extent.x,9.,extent.y))
			var pos := Vector3(mid.x,0.,mid.y)
			if travel_patch.position!=pos:travel_patch.position=pos
			if not travel_patch.visible:
				terrain_tiles.hide()
				travel_patch.show()
			return
	if travel_patch.visible:
		travel_patch.hide()
		terrain_tiles.show()

func select_surface(center: Vector2,span: float,height_span: float,tilt: float,orbit_angle: float,detail: int):
	var state:=0
	var covered:=false
	if detail<0 and absf(orbit_angle)<.00001 and panorama==0. and not ridge_view and tilt>.59 and px>46. and cam.projection==Camera3D.PROJECTION_ORTHOGONAL:
		var footprint:=center-Vector2(0.,smoothed_y/tan(tilt))
		var half_size:=Vector2(.5*span,.5*height_span/sin(tilt))+Vector2(1.6,1.6)
		var rect:=Rect2(footprint-half_size,2.*half_size)
		state=Bank.surface_sign(rect)
		covered=Rect2(0.,0.,479.,479.).encloses(rect)
	if covered!=filled:
		filled=covered
		air.set_shader_parameter("ground_fills_view",filled)
	if state!=surface_state:
		cam.set_cull_mask_value(19,state!=1)
		cam.set_cull_mask_value(20,state!=2)
		surface_state=state

# A fraction of the diffuse bounce reaches the actor under a ridge.
# Use its own baked occlusion, not a radial light source or a screen outline.
var trail_materials=[]
var indirect=0.
var previous_tint=-1.
func bounce(pos:Vector2,dt:float):
	var gain:=0.
	if use_detail and not ridge_view and panorama<.025 and section<0:
		gain=smoothstep(.22,.877,Bank.shelter(pos))
	indirect=lerpf(indirect,gain,1.-exp(-dt*6.4))
	if absf(indirect-previous_tint)>.0035 or (gain==0. and previous_tint>0. and indirect<.004):
		if gain==0. and indirect<.004:indirect=0.
		var tone=Color(1.+.237*indirect,1.+.193*indirect,1.+.119*indirect)
		for mat in trail_materials:mat.albedo_color=tone
		previous_tint=indirect

# Map exteriors are keyed by the original mmap graphic, never the interior plan.
# Only orthographic travel uses this set; the orbitable study keeps real geometry.
const MAP_ART="res://play/travel/relief/mmap-hd.bin"
const MAP_LIGHT=preload("res://play/travel/relief/landmark.gdshader")
var art_index={}
var prints={}
var chart_exterior=false

# mmap IDs, not scene numbers, identify shared artwork. Read the small
# edition-specific extension second. A reader keeps its source file and
# absolute offset, so changing edition cannot race an outstanding request.
static func exterior_index(bank) -> Dictionary:
	var index:={}
	var images={}
	var sources=[MAP_ART]
	if bank.dragon:sources.append(bank.geography+"mmap-hd.bin")
	for file in sources:
		var f=FileAccess.open(file,FileAccess.READ)
		if not f:continue
		var header=f.get_32()
		if header<2 or header>32768:continue
		var ids=JSON.parse_string(f.get_buffer(header).get_string_from_utf8())
		if not ids is Dictionary:continue
		var base=f.get_position()
		for k in ids:
			var row=ids[k]
			var offset=base+int(row[1])
			if offset<base or offset+int(row[2])>f.get_length():continue
			var entry=[int(row[0]),offset,int(row[2]),float(row[3]),file]
			if bank.dragon:images[entry[0]]=entry
			else:index[int(k)]=entry
	if bank.dragon:
		for id in bank.info:
			var key=int(bank.info[id].get("print_key",bank.info[id].art))
			if images.has(key):index[id]=images[key]
			else:push_error("Dragon: missing world illustration %d for %d"%[key,id])
	return index

func illustration(id):
	var row=art_index[id]
	var tile=int(row[0])
	if prints.has(tile):
		var hit=prints[tile]
		prints.erase(tile)
		prints[tile]=hit
		return hit
	var im=ink_ready.get(tile)
	ink_ready.erase(tile)
	if ink_readers.has(tile):
		im=ink_readers[tile].wait_to_finish()
		ink_readers.erase(tile)
	if not im:im=unpack_print(row)
	if not im:return null
	var tex=ImageTexture.create_from_image(im)
	if prints.size()>=12:prints.erase(prints.keys()[0])
	prints[tile]=tex
	return tex

func print_size(id):
	var a=Bank.info[id]
	var width=.438*((a.box[2]-a.box[0]+1.)+(a.box[3]-a.box[1]+1.))+1.24
	if id==75:width=1.59
	width=float(a.get("width",width))
	var ratio=float(art_index[id][3])
	width=minf(width,4.32/ratio)
	var height=width*ratio
	var toe=minf(.235*width,.41*height)
	return Vector3(width,height,toe)

func map_landmark(id,tex):
	var a=Bank.info[id]
	var shape=print_size(id)
	var width=shape.x
	var height=shape.y
	var quad=QuadMesh.new()
	quad.size=Vector2(width*1.23,height+width*.23)
	var paint=ShaderMaterial.new()
	paint.shader=landmark_light
	paint.set_shader_parameter("print_tex",tex)
	paint.set_shader_parameter("extent",shape)
	paint.set_shader_parameter("shade",Bank.shelter(a.center))
	if Bank.dragon:
		paint.set_shader_parameter("contact",float(a.get("contact",.54)))
		paint.set_shader_parameter("refined",a.has("print_key"))
	var node=MeshInstance3D.new()
	node.mesh=quad
	node.position=Vector3(a.center.x, Bank.shell_height(a.center)+.018, a.center.y)
	node.extra_cull_margin=height+1.
	node.material_override=paint
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return {"node":node,"roof":null,"detail":3,"basement":null}

# Only CPU images cross threads. The main thread owns the scene and textures.
var ink_readers={}
var ink_ready={}
static func unpack_print(row):
	var f=FileAccess.open(row[4],FileAccess.READ)
	if not f:return null
	f.seek(int(row[1]))
	var im=Image.new()
	if im.load_webp_from_buffer(f.get_buffer(int(row[2])))!=OK:return null
	im.fix_alpha_edges()
	im.generate_mipmaps()
	return im

func prefetch_prints(region):
	request_prints(Bank,art_index,region,prints,ink_readers,ink_ready)

# Only the main thread updates the dictionaries. Each decoder receives a single
# immutable file slice and returns an Image without touching the scene tree.
static func request_prints(bank,index,region,loaded,workers,ready_images):
	for tile in workers.keys():
		if not workers[tile].is_alive():
			ready_images[tile]=workers[tile].wait_to_finish()
			workers.erase(tile)
	var wanted={}
	for id in index:
		if bank.info[id].primary!=id or not region.has_point(bank.info[id].center):continue
		var row=index[id]
		var tile=int(row[0])
		wanted[tile]=true
		if loaded.has(tile) or ready_images.has(tile) or workers.has(tile):continue
		if workers.size()>=2 or ready_images.size()>=6:continue
		var reader=Thread.new()
		if reader.start(unpack_print.bind(row))==OK:workers[tile]=reader
	for tile in ready_images.keys():
		if not wanted.has(tile):ready_images.erase(tile)

# Outer bands use the same world sample positions as the original edge vertices.
# There is never an actor/collision/grid entry for a backdrop.
var boundary=Node3D.new()
var strand_mat
func make_boundary():
	var rock=bind_mat(preload("res://play/travel/relief/frontier.gdshader"),["land","paper","pigment","terrain","headlands"])
	strand_mat=bind_mat(preload("res://play/travel/relief/breakers.gdshader"),["rock_ink","grove","headlands"])
	add_child(boundary)
	for x in range(-1,16):
		for z in range(-1,16):
			var end_x=x<0 or x>14
			var end_z=z<0 or z>14
			if not (end_x or end_z):continue
			var slab=MeshInstance3D.new()
			slab.mesh=Bank.edge_tiles[2 if end_x and end_z else (0 if end_z else 1)]
			slab.position=Vector3(x*32.+15.5,0.,z*32.+15.5)
			slab.custom_aabb=AABB(Vector3(-131. if x<0 else -16.,-3.,-131. if z<0 else -16.),Vector3(147. if end_x else 32.,16.,147. if end_z else 32.))
			slab.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			slab.material_override=rock
			boundary.add_child(slab)
	for k in Bank.strand_mesh:
		var part=MeshInstance3D.new()
		part.mesh=Bank.strand_mesh[k]
		part.material_override=strand_mat
		part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		boundary.add_child(part)
	boundary.visible=false
