extends Node2D
## Immutable 43×5 cross sections, same Bezier, widths and colour as the
## original brush. Only the three control vectors cross the CPU/GPU boundary.
const ShaderCode=preload("res://combat/release/trails.gdshader")
const BATCH=64
static var models={}
const ROWS=43
const OFFSETS=[-1.7,-.56,0.,.21,.57]
const WEIGHTS=[0.,.14,.97,.55,0.]
const COLUMNS=5
var layers=[]

static func model(count:int):
	if models.has(count):return models[count]
	# All trails use the same profile. Replicate the packed attributes and
	# write the strip indices in place, preserving the original winding.
	var profile:=PackedVector2Array()
	var paint:=PackedColorArray()
	for row in ROWS:
		for j in COLUMNS:
			profile.append(Vector2(row/float(ROWS-1),OFFSETS[j]))
			paint.append(Color(1. if j==2 else 0.,WEIGHTS[j],1.,1.))
	var pts:=PackedVector2Array()
	var indices:=PackedInt32Array()
	var uv:=PackedVector2Array()
	var colors:=PackedColorArray()
	indices.resize(count*(ROWS-1)*(COLUMNS-1)*6)
	var cursor:=0
	var strip:=PackedVector2Array()
	strip.resize(ROWS*COLUMNS)
	for i in count:
		strip.fill(Vector2(i,0.))
		pts.append_array(strip)
		uv.append_array(profile)
		colors.append_array(paint)
		for row in ROWS-1:
			var k:=(i*ROWS+row)*COLUMNS
			for j in COLUMNS-1:
				indices[cursor]=k
				indices[cursor+1]=k+COLUMNS
				indices[cursor+2]=k+1
				indices[cursor+3]=k+1
				indices[cursor+4]=k+COLUMNS
				indices[cursor+5]=k+COLUMNS+1
				k+=1
				cursor+=6
	var model=ArrayMesh.new()
	var data=[]
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX]=pts
	data[Mesh.ARRAY_TEX_UV]=uv
	data[Mesh.ARRAY_COLOR]=colors
	data[Mesh.ARRAY_INDEX]=indices
	model.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	models[count]=model
	return model

func submit(lines):
	var used=0
	for start in range(0,lines.size(),BATCH):
		var n=mini(BATCH,lines.size()-start)
		if used>=layers.size():
			var layer=MeshInstance2D.new()
			layer.material=ShaderMaterial.new()
			layer.material.shader=ShaderCode
			add_child(layer)
			RenderingServer.canvas_item_set_custom_rect(layer.get_canvas_item(),true,Rect2(-20000,-20000,40000,40000))
			layers.append(layer)
		var node=layers[used]
		var cap=nearest_po2(n)
		node.mesh=model(cap)
		var data=PackedVector4Array()
		data.resize(3*BATCH)
		for i in n:
			var r=lines[start+i]
			data[i*3]=Vector4(r[0].x,r[0].y,r[1].x,r[1].y)
			data[i*3+1]=Vector4(r[2].x,r[2].y,r[3],r[4])
			data[i*3+2]=Vector4(r[5].r,r[5].g,r[5].b,1.)
		node.material.set_shader_parameter("curves",data)
		node.show()
		used+=1
	for i in range(used,layers.size()):layers[i].hide()
