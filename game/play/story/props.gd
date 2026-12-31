extends RefCounted
## The visible prop belongs to the scene, not to a single shot. Reuse the
## scene's actual depth and sun passes, including on the light renderer.
static func place(v,mesh,where,rotation):
	var prop=Node3D.new()
	v.main_vp.add_child(prop)
	prop.transform=Transform3D(rotation,where)
	var faces=ShaderMaterial.new()
	faces.shader=preload("res://play/story/metal.gdshader")
	for pair in [[v.L_MAIN,faces],[v.L_AUX,v.scene_mats[1]],[v.L_SUN,v.sun_mats[0]],[v.L_THRU,faces],[v.L_THRU_D,v.thru_mats[1]]]:
		v._instance(mesh,Transform3D.IDENTITY,pair[1],pair[0],prop)
	v.shadow_dirty=true
	return prop

static func heaven(v,foot):
	var sword=v.main_vp.get_node_or_null("HeavenSword")
	if not sword:
		sword=place(v,preload("res://play/story/heaven.res"),foot+Vector3(-.47,.06,.03),Basis(Vector3.UP,.42)*Basis(Vector3.RIGHT,PI*.5))
		sword.name="HeavenSword"
	return sword

static func sync(v,s,edition):
	if not v.has_method("_instance"):return
	if s.CurScene==33:
		var pending=s.ddata(33,2,2)==(149 if edition=="original" else 1063)
		var sword=v.main_vp.get_node_or_null("HeavenSword")
		if pending:
			var x=s.ddata(33,2,9)
			var z=s.ddata(33,2,10)
			sword=heaven(v,Vector3(x,v.ground(x,z),z))
		if sword and sword.visible!=pending:
			sword.visible=pending
			v.shadow_dirty=true
	elif s.CurScene==40 and edition=="original":
		# The table is part of Linghu Chong's seated mesh.
		var tray=v.main_vp.get_node_or_null("WineSet")
		var diner=v.npcs.get("令狐沖@3")
		if diner and diner.visible and not tray:
			tray=place(v,preload("res://play/story/wine_set.res"),diner.global_position+Vector3(-.07,.018,.51),Basis.IDENTITY)
			tray.name="WineSet"
		if tray:tray.visible=is_instance_valid(diner) and diner.visible
