extends RefCounted
## Shared irregular UV partition. Disconnected triangles carry their own
## centroids in VERTEX; the skin shader reconstructs the live pose from UV.
## No texture readback, character-specific masks or combat random draws.
static var grids={}

static func mesh(crowd:bool):
	if grids.has(crowd):return grids[crowd]
	var cols=17 if crowd else 23
	var rows=21 if crowd else 27
	var points=PackedVector2Array()
	var centers=PackedVector2Array()
	var tex=PackedVector2Array()
	var bary=PackedColorArray()
	var rng=RandomNumberGenerator.new()
	rng.seed=95831
	for y in rows+1:
		for x in cols+1:
			var dx=rng.randf_range(-.29,.29) if x>0 and x<cols else 0.
			var dy=rng.randf_range(-.29,.29) if y>0 and y<rows else 0.
			points.append(Vector2((float(x)+dx)/cols,(float(y)+dy)/rows))
	for y in rows:
		for x in cols:
			var a=y*(cols+1)+x
			var b=a+1
			var c=b+cols
			var d=c+1
			var cells=[a,b,c,c,b,d] if rng.randf()<.5 else [a,b,d,a,d,c]
			for q in [0,3]:
				var tri=[points[cells[q]],points[cells[q+1]],points[cells[q+2]]]
				var tiles=[tri]
				if rng.randf()<.41:
					var core=tri[0]*.35+tri[1]*.38+tri[2]*.27
					tiles=[[tri[0],tri[1],core],[tri[1],tri[2],core],[tri[2],tri[0],core]]
				for tile in tiles:
					var pivot=(tile[0]+tile[1]+tile[2])/3.
					for k in 3:
						tex.append(tile[k])
						centers.append((pivot-Vector2(.5,.5))*1024.)
						bary.append([Color.RED,Color.GREEN,Color.BLUE][k])
	var arrays=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=centers
	arrays[Mesh.ARRAY_TEX_UV]=tex
	arrays[Mesh.ARRAY_COLOR]=bary
	var result=ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	result.custom_aabb=AABB(Vector3(-1800,-1800,-1),Vector3(3600,3600,2))
	grids[crowd]=result
	return result
