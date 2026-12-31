extends RefCounted
## Build once per unique shader and ownership policy. Only a view holds materials.
## Entry and late cast draws have different materials but the same declarations.
static var declarations:={}
const LOCAL := ["skin3d","nrm3d","useNrm","useMats","alphaCut","nrmFlipY"]

static func names(shader:Shader) -> Dictionary:
	if not declarations.has(shader):
		var declared:={}
		for u in shader.get_shader_uniform_list():
			declared[String(u.name)]=true
		declarations[shader]=declared
	return declarations[shader]

static func append(targets:Dictionary, materials:Array, fixed:String) -> void:
	for mat:ShaderMaterial in materials:
		var declared:=names(mat.shader)
		var own:=mat.has_meta("own")
		var omit:Array=LOCAL if own else []
		if own and mat.has_meta("ownkeys"):omit=LOCAL+Array(mat.get_meta("ownkeys"))
		var aliases:Dictionary=mat.get_meta("ua",{})
		var sources:=declared
		if not aliases.is_empty():
			sources=declared.duplicate()
			for name in aliases:
				if declared.has(aliases[name]):sources[name]=true
				else:sources.erase(name)
		for name in sources:
			if name==fixed or name in omit:continue
			if not targets.has(name):targets[name]=[]
			targets[name].append(mat)
