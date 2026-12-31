extends RefCounted
# CPU data, instance transforms and lightweight compound meshes are immutable.
# Detailed temple roofs are uploaded only when their own district is visible.
const ROOT="res://play/travel/relief/"
const DRAGON_ROOT="res://play/travel/dragon/"
var dragon:bool
var geography:String
func _init(is_dragon=false):
	dragon=is_dragon
	geography=DRAGON_ROOT if dragon else ROOT

var heights: Image
var height_data: PackedByteArray
# These three archives are indexed and queried by the main thread. Reuse
# each seek table instead of reopening it on every newly visible tile.
var _archives := {}
func _reader(path: String) -> FileAccess:
	var f := FileAccess.open(path, FileAccess.READ)
	if f and f.get_buffer(4).get_string_from_ascii()=="GCPF":
		f.close()
		return FileAccess.open_compressed(path, FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
	if f:f.seek(0)
	return f

func _archive(path: String) -> FileAccess:
	if not _archives.has(path):_archives[path]=_reader(path)
	return _archives[path]

func _read_height() -> PackedByteArray:
	var f=_reader(geography+"height.bin")
	return f.get_buffer(f.get_length())

var maps={}
var forms={}
var groves={}
var blocks={}
var buildings={}
var grid={}
var close_grids := {}

func travel_grid(extent: Vector2i, lod: int) -> PlaneMesh:
	if extent==Vector2i(32,32):return grid[lod]
	var key := Vector3i(extent.x,extent.y,lod)
	if not close_grids.has(key):
		var patch := PlaneMesh.new()
		patch.size=Vector2(extent)
		patch.subdivide_width=extent.x*lod/32-1
		patch.subdivide_depth=extent.y*lod/32-1
		close_grids[key]=patch
	return close_grids[key]

var props={}
var info={}
var density={}
var crag_archive={}
var local_trees=[]
var forms_song=[]
var local_cache={}
var trail_forms=[]
var lodges={}
var trail_archive={}
var trail_trees=[]
var trail_cache={}
var water
# Byte offsets are safe after the decode worker releases its file handles.
# Only the eight rock sources feed the default travel view.
var forest_offsets := {}
var bough_offsets := []
var camp_offsets := {}

func _skip_brush(file: FileAccess) -> int:
	var offset := file.get_position()
	var count := file.get_32()
	var end := file.get_position()+count*36
	if end<file.get_length():file.seek(end)
	return offset

func forest_form(index: int):
	if forms[index]==null and forest_offsets.has(index):
		var file=_archive(geography+"forest.bin")
		file.seek(forest_offsets[index])
		forms[index]=read_mesh(file,true)
	return forms[index]

func pine_form(index: int):
	if forms_song[index]==null:
		var file=_archive(ROOT+"boughs.bin")
		file.seek(bough_offsets[index])
		forms_song[index]=read_mesh(file,true)
	return forms_song[index]

func lodge(id: int):
	if lodges[id].is_empty():
		var file=_archive(ROOT+"trail.bin")
		file.seek(camp_offsets[id])
		lodges[id]=[read_mesh(file,true),read_mesh(file,true)]
	return lodges[id]

func read_mesh(file,brush=false):
	var count=file.get_32()
	if count==0:return null
	var arrays=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=file.get_buffer(count*12).to_vector3_array()
	arrays[Mesh.ARRAY_NORMAL]=file.get_buffer(count*12).to_vector3_array()
	arrays[Mesh.ARRAY_CUSTOM0]=file.get_buffer(count*4)
	if brush:arrays[Mesh.ARRAY_TEX_UV]=file.get_buffer(count*8).to_vector2_array()
	return _mesh(arrays)

# Reject only foreground stems that mask a map icon. The source matrices
# remain immutable so the orbital view never inherits this composition mask.
var windows={}
func frame_rows(src:PackedFloat32Array)->PackedFloat32Array:
	if src.is_empty():return src
	if windows.is_empty():
		for id in info:
			if info[id].primary!=id:continue
			var a=info[id]
			var radius=.445*a.span+.39
			for z in range(floori(a.center.y-.7),ceili(a.center.y+radius+2.)):
				for x in range(floori(a.center.x-radius),ceili(a.center.x+radius)):
					var edge=absf(x+.5-a.center.x)/radius
					if edge<=1. and z-a.center.y<1.55+radius*(1.-edge):
						windows[x+z*512]=true
	var result:=PackedFloat32Array()
	var start:=0
	for offset in range(0,src.size(),12):
		var cell:=floori(src[offset+3])+512*floori(src[offset+11])
		if windows.has(cell):
			if start<offset:result.append_array(src.slice(start,offset))
			start=offset+12
	if start==0:return src
	if start<src.size():result.append_array(src.slice(start))
	return result

func multi(key,lod,close_id,travel=false,exterior=false):
	var id=Vector4i(key.x,key.y,lod+3*int(travel)+6*int(exterior),close_id)
	if groves.has(id):return groves[id]
	if groves.size()>=112:groves.erase(groves.keys()[0])
	var result=[]
	for group in blocks[key]:
		if lod==1 and group.type>=17:continue
		var matrices=group.data
		# Rocks on sharp drops used to protrude into thin air because their
		# centre alone followed the height map. Seat each at its downslope toe.
		if travel and group.has("seated"):
			matrices=group.seated
		elif travel and group.type>=13 and group.type<=16:
			matrices=group.data.duplicate()
			for i in range(0,matrices.size(),12):
				var base=Vector2(matrices[i+3],matrices[i+11])
				var foot=shell_height(base)
				var radius=Vector2(matrices[i],matrices[i+2]).length()*.235
				var toe=foot
				for axis in [Vector2.LEFT,Vector2.UP,Vector2.DOWN,Vector2.RIGHT]:
					toe=minf(toe,shell_height(base+radius*axis))
				var m=minf(.33*absf(matrices[i+5]),maxf(0.,foot-toe)*.71)
				matrices[i+7]=foot-.034-m
				matrices[i+5]*=.684 if m>.087 else .838
			group.seated=matrices
		elif travel:
			matrices=anchor_rows(matrices)
			group.seated=matrices
		# A tiny inspection frustum should not pull a whole 16x16 grove into both
		# colour and shadow passes. Keep a padded footprint and cache its transforms.
		if exterior and group.type<17:
			matrices=frame_rows(matrices)
			if matrices.is_empty():continue
		if close_id>=0:
			var source_rows=matrices
			matrices=PackedFloat32Array()
			var center=info[close_id].center
			for i in range(0,source_rows.size(),12):
				var distance=Vector2(source_rows[i+3],source_rows[i+11]).distance_to(center)
				if distance<(7.5 if close_id==40 else 10.25)+absf(source_rows[i+7]-info[close_id].level)*1.3:
					matrices.append_array(source_rows.slice(i,i+12))
			if matrices.is_empty():continue
		var mm=MultiMesh.new()
		var simplified=lod==1 or (lod==2 and group.type<17)
		if travel and group.type>=13 and group.type<=16:
			mm.mesh=dressed[group.type+21*int(simplified)]
		elif travel and group.type==12:
			mm.mesh=portrait[100] if exterior else trail_forms[20+21*int(simplified)]
		elif travel and (group.type<12 or group.type>=17):
			mm.mesh=trail_forms[4+group.type-(5 if group.type>=17 else 0)+21*int(simplified)]
		else:
			mm.mesh=forest_form(group.type+21*int(simplified))
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.instance_count=matrices.size()/12
		mm.buffer=matrices
		result.append(mm)
	groves[id]=result
	return result

func building(id,lod):
	var k=id*2+lod
	if buildings.has(k):return buildings[k]
	var file=_archive(geography+"compounds.bin")
	file.seek(props[k])
	var pair=[read_mesh(file,lod==1),read_mesh(file)]
	buildings[k]=pair
	return pair

# Per-edition, single flight. The caller may run read() on a worker, then
# join and call upload() on the main thread. No reference to a Node or RID
# is required while decoding. The old synchronous entry remains valid.
var _gate:=Mutex.new()
# A discard must never take _gate: the decoder owns it throughout the read.
# Stop between assets; never expose half-decoded pages to the active camera.
var _cancel_lock:=Mutex.new()
var _cancelled:=false

func cancel_read() -> void:
	_cancel_lock.lock()
	_cancelled=true
	_cancel_lock.unlock()

func _abandoned() -> bool:
	_cancel_lock.lock()
	var stop:=_cancelled
	_cancel_lock.unlock()
	return stop

var _reading:=false
var _read_ok:=false
var _failed:=false
var _uploaded:=false
var _upload_cursor:=0
var _height_image:Image
var _images:Dictionary={}
# Replay the original GPU creation order, including the point at which a
# rough mesh is replaced by its painted equivalent. This preserves draw
# ordering for coplanar transparent fragments on Metal.
enum Op { PLANES, DRESS, QUADS, EDGES }
var _queue:Array=[]

func _image(key:String,data):
	_images[key]=data
	_queue.append(key)

func _replace(slots:Array,key:int,value):
	if slots[key]!=null:_queue.append([slots[key]])
	slots[key]=value


class MeshPage:
	var arrays:Array
	var tint_stone:=false
	var baked:ArrayMesh
	func _init(data:Array):
		arrays=data
	func upload():
		if not baked:
			baked=ArrayMesh.new()
			baked.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],{},Mesh.ARRAY_FORMAT_CUSTOM0)
			arrays=[]
			if tint_stone:
				# Preserve the original mesh round trip, including packed normals.
				var a=baked.surface_get_arrays(0)
				var color=a[Mesh.ARRAY_CUSTOM0]
				for i in range(3,color.size(),4):color[i]=10
				a[Mesh.ARRAY_CUSTOM0]=color
				baked=ArrayMesh.new()
				baked.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a,[],{},Mesh.ARRAY_FORMAT_CUSTOM0)
		return baked

func _mesh(data:Array):
	var page=MeshPage.new(data)
	if _reading:
		_queue.append(page)
		return page
	return page.upload()

func read() -> bool:
	_gate.lock()
	if not _read_ok and not _failed and not _abandoned():
		_reading=true
		_decode()
		_reading=false
		# A worker never hands a live file cursor to the render thread.
		_archives.clear()
		if _abandoned():
			_queue.clear()
			_images.clear()
			_gate.unlock()
			return false
		_read_ok=lodges.size()==3 and _images.has_all(["terrain","shell","rock_ink","grove","headlands","inkfield","exposure_map","leaf_paint"])
		_failed=not _read_ok
		if _failed:push_error("Incomplete travel assets: "+geography)
	_gate.unlock()
	return _read_ok

func _realize(collection):
	for key in (collection.keys() if collection is Dictionary else range(collection.size())):
		var page=collection[key]
		if page is MeshPage:collection[key]=page.upload()

func upload() -> bool:
	return upload_step(0)

# Preserve dependency order. A single texture or mesh is indivisible.
func upload_step(budget_usec:int) -> bool:
	if OS.get_thread_caller_id()!=OS.get_main_thread_id():
		return false
	if _uploaded:return true
	if not read():return false
	var start:=Time.get_ticks_usec()
	var first:=_upload_cursor
	while _upload_cursor<_queue.size():
		if budget_usec>0 and _upload_cursor>first and Time.get_ticks_usec()-start>=budget_usec:
			return false
		var op=_queue[_upload_cursor]
		_upload_cursor+=1
		if op is MeshPage:
			op.upload()
		elif op is String:
			var packet=_images[op]
			if packet is Image:maps[op]=ImageTexture.create_from_image(packet)
			else:maps[op]=paint_layers(packet)
			_images.erase(op)
		elif op is Array:
			op[0].baked=null
		elif op==Op.PLANES:_upload_planes()
		elif op==Op.DRESS:
			_realize(forms)
			_dress_forms()
		elif op==Op.QUADS:_upload_quads()
		elif op==Op.EDGES:_upload_edges()
	_queue.clear()
	if river_hull is MeshPage:river_hull=river_hull.upload()
	heights=_height_image
	_height_image=null
	for data in [ledges,forms_song,trail_forms,local_shapes,strand_mesh]:_realize(data)
	for pair in lodges.values():_realize(pair)
	_uploaded=true
	return true

func load_all():
	return upload()

func _upload_planes():
	for slices in [128,64,32]:
		var tile=PlaneMesh.new()
		tile.size=Vector2.ONE*32
		tile.subdivide_width=slices-1
		tile.subdivide_depth=slices-1
		grid[slices]=tile
	water=PlaneMesh.new()
	water.size=Vector2.ONE*800

func _upload_quads():
	for id in [29,30,31,42,43,100]:
		var patch=QuadMesh.new()
		patch.size=Vector2(2.,2.)
		patch.center_offset=Vector3(0.,1.,0.)
		portrait[id]=patch

func _upload_edges():
	for j in 3:
		var patch=PlaneMesh.new()
		patch.size=Vector2.ONE*32.
		patch.subdivide_width=127 if j==0 else 63
		patch.subdivide_depth=127 if j==1 else 63
		edge_tiles[j]=patch

func _dress_forms():
	for k in [13,14,15,16,34,35,36,37]:
		var data=forms[k].surface_get_arrays(0)
		var attr=data[Mesh.ARRAY_CUSTOM0]
		for i in range(3,attr.size(),4):
			attr[i]=11 if k%21==16 else 10
			attr[i-3]=107
			attr[i-2]=111
			attr[i-1]=105
		data[Mesh.ARRAY_CUSTOM0]=attr
		var resource=ArrayMesh.new()
		resource.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data,[],{},Mesh.ARRAY_FORMAT_CUSTOM0)
		dressed[k]=resource

# Read-only worker job. Normal travel already uses leaf_paint. The older
# array is only sampled in the orbital panorama and classic renderer.
static func read_vista_leaves() -> Array[Image]:
	var old_sprays:Array[Image]=[]
	for key in ["canopy","cypress","tuft","wild"]:
		var im=Image.new()
		var err=im.load_webp_from_buffer(FileAccess.get_file_as_bytes(ROOT+key+".bin"))
		assert(err==OK)
		im.convert(Image.FORMAT_RGBA8)
		im.generate_mipmaps()
		old_sprays.append(im)
	return old_sprays

func _decode():
	if _abandoned():return
	var chart=Image.new()
	var chart_path=DRAGON_ROOT+"atlas.bin" if dragon else "res://play/inn/atlas.bin"
	if chart.load_webp_from_buffer(FileAccess.get_file_as_bytes(chart_path))==OK:
		chart.convert(Image.FORMAT_RGBA8)
		chart.generate_mipmaps()
		_image("atlas",chart)
	if _abandoned():return
	river_assets()
	if _abandoned():return
	height_data=_read_height()
	_height_image=Image.create_from_data(1921,1921,false,Image.FORMAT_RH,height_data)
	if _abandoned():return
	read_pages()
	if _abandoned():return
	mount_ridges()
	if _abandoned():return
	mount_paint()
	if _abandoned():return
	mount_crests()
	if _abandoned():return
	_image("terrain",_height_image)
	for key in ["land","paths","paper","zones","valley","district-ground","voyage_field"]:
		if _abandoned():return
		var im=Image.new()
		var path=(ROOT if key in ["zones","valley","district-ground","voyage_field"] else "res://play/travel/")+key+".bin"
		if dragon and key not in ["paper","valley"]:path=geography+key+".bin"
		var error=im.load_png_from_buffer(FileAccess.get_file_as_bytes(path))
		assert(error==OK)
		if key!="land":im.generate_mipmaps()
		_image(key,im)
	for key in ["grass","earth","cliff","roof","granite","name40","name28","wine","chan_canopy","chan_cypress","chan_roof","chan_wall","schist"]:
		if _abandoned():return
		var im=Image.new()
		var err=im.load_webp_from_buffer(FileAccess.get_file_as_bytes(ROOT+key+".bin"))
		assert(err==OK)
		im.generate_mipmaps()
		_image(key,im)
	if _abandoned():return
	var cfg=JSON.parse_string(FileAccess.get_file_as_string(geography+"layouts.json"))
	for key in cfg:
		var a=cfg[key]
		var id=int(key)
		info[id]=a
		a.center=Vector2(a.center[0],a.center[1])
		a.door=Vector2(a.door[0],a.door[1])
		a.primary=int(a.get("primary",{80:22,81:57}.get(id,id)))
		a.span=maxf(a.box[2]-a.box[0],a.box[3]-a.box[1])+1.
	if _abandoned():return
	var file=FileAccess.open(geography+"forest.bin",FileAccess.READ)
	for i in 42:
		if i%21>=13 and i%21<=16:
			forms[i]=read_mesh(file,true)
		else:
			forest_offsets[i]=_skip_brush(file)
			forms[i]=null
	var n=file.get_32()
	for j in n:
		var key=Vector2i(file.get_32(),file.get_32())
		var groups=[]
		density[key]=0
		for i in file.get_32():
			var type=file.get_32()
			var total=file.get_32()
			if type<13:density[key]+=total
			groups.append({"type":type,"count":total,"data":file.get_buffer(total*48).to_float32_array()})
		blocks[key]=groups
	if _abandoned():return
	file=_archive(geography+"compounds.bin")
	# FileAccessCompressed.seek(length) can leave get_position() at the
	# previous block. Keep a logical cursor and never seek past the last mesh.
	var cursor:=0
	while cursor<file.get_length():
		file.seek(cursor)
		var id=file.get_32()
		var lod=file.get_32()
		props[id*2+lod]=file.get_position()
		for i in 2:
			if i==1:file.seek(cursor)
			var count=file.get_32()
			cursor=file.get_position()+count*(36 if lod==1 and i==0 else 28)
	if _abandoned():return
	_queue.append(Op.PLANES)
	var archive=_archive(ROOT+"bluffs.bin")
	archive.seek(0)
	for i in archive.get_32():
		var key=Vector3i(archive.get_32(),archive.get_32(),archive.get_32())
		crag_archive[key]=archive.get_position()
		var count=archive.get_32()
		var next_block=archive.get_position()+count*36
		if next_block<archive.get_length():archive.seek(next_block)
	archive=FileAccess.open(ROOT+"boughs.bin",FileAccess.READ)
	forms_song.resize(8)
	for i in 8:bough_offsets.append(_skip_brush(archive))
	for i in archive.get_32():
		var tile=Vector2i(archive.get_32(),archive.get_32())
		var species=archive.get_32()
		var ntrees=archive.get_32()
		var raw=archive.get_buffer(ntrees*48).to_float32_array()
		local_trees.append({"tile":tile,"species":species,"data":raw,"amount":ntrees})

	# Independent close-range archive. F remains on the reviewed original buffers.
	if _abandoned():return
	var layer=_archive(ROOT+"trail.bin")
	if not layer:return
	layer.seek(0)
	var magic=layer.get_buffer(4).get_string_from_ascii()
	if magic!="KYT5":return
	for j in 42:
		if j%21<16:
			var count=layer.get_32()
			layer.seek(layer.get_position()+36*count)
			trail_forms.append(null)
		else:trail_forms.append(read_mesh(layer,true))
	for j in layer.get_32():
		var address=Vector3i(layer.get_32(),layer.get_32(),layer.get_32())
		trail_archive[address]=layer.get_position()
		var vertices=layer.get_32()
		layer.seek(layer.get_position()+vertices*36)
	for j in layer.get_32():
		var tile=Vector2i(layer.get_32(),layer.get_32())
		var species=layer.get_32()
		var amount=layer.get_32()
		var raw=layer.get_buffer(amount*48).to_float32_array()
		trail_trees.append({"tile":tile,"species":species,"data":raw,"amount":amount})

	_queue.append(Op.DRESS)
	if _abandoned():return
	load_districts()
	if _abandoned():return
	read_voyage()
	if _abandoned():return
	load_brushwork()
	if _abandoned():return
	crowns()
	if _abandoned():return
	grove_assets()
	_queue.append(Op.QUADS)
	if _abandoned():return
	survey_rim()
	_queue.append(Op.EDGES)
	if _abandoned():return
	index_trail()
	for camp_id in [6,17,35]:
		camp_offsets[camp_id]=_skip_brush(layer)
		_skip_brush(layer)
		lodges[camp_id]=[]

func trail_mesh(key):
	if not trail_cache.has(key):
		if trail_cache.size()>95:trail_cache.erase(trail_cache.keys()[0])
		var file=_archive(ROOT+"trail.bin")
		file.seek(trail_archive[key])
		trail_cache[key]=read_mesh(file,true)
	return trail_cache[key]

func crag(key):
	if not local_cache.has(key):
		var archive=_archive(ROOT+"bluffs.bin")
		archive.seek(crag_archive[key])
		local_cache[key]=read_mesh(archive,true)
	return local_cache[key]

func height(p: Vector2) -> float:
	# Same clamp, texel footprint, half-float values and interpolation as the RH image.
	var q: Vector2=((p+Vector2(.5,.5))*4).clamp(Vector2.ZERO,Vector2(1919.999,1919.999))
	var x:=int(q.x)
	var y:=int(q.y)
	var p0: int=(y*1921+x)*2
	var p1:=p0+3842
	var a:=height_data.decode_half(p0)
	var b:=height_data.decode_half(p0+2)
	var c:=height_data.decode_half(p1)
	var d:=height_data.decode_half(p1+2)
	return lerpf(lerpf(a,b,q.x-x),lerpf(c,d,q.x-x),q.y-y)

# Regional exterior archive (same transform ABI as the base game). No textures are duplicated.
var districts={}
var dressed={}
var local_shapes=[]
var scatter_tiles={}
var villa={}
var readers={}
var ready_list={}
func load_districts():
	var f=FileAccess.open(geography+"district.bin",FileAccess.READ)
	var header_RG04=f.get_buffer(4).get_string_from_ascii()
	assert(header_RG04=="RG04")
	for _j in f.get_32():
		var id=f.get_32()
		var length=f.get_32()
		districts[id]=f.get_position()
		f.seek(f.get_position()+length)
	for j in f.get_32():
		var rock=read_mesh(f,j>=17)
		if j==15:rock.tint_stone=true
		local_shapes.append(rock)
	for _j in f.get_32():
		var tile=Vector2i(f.get_32(),f.get_32())
		var species=f.get_32()
		var count=f.get_32()
		if not scatter_tiles.has(tile):scatter_tiles[tile]=[]
		scatter_tiles[tile].append([species,count,f.get_buffer(count*48).to_float32_array()])
	assert(f.get_position()==f.get_length())

func unpack_pair(offset):
	var f=FileAccess.open(geography+"district.bin",FileAccess.READ)
	f.seek(offset)
	var pair=[]
	for i in 2:
		var size=f.get_32()
		var count=f.get_32()
		if size==0:
			pair.append(null)
			continue
		var data=f.get_buffer(count).decompress(size,FileAccess.COMPRESSION_ZSTD)
		assert(data.size()==size)
		var n=data.decode_u32(0)
		var ni=data.decode_u32(4)
		assert(size==8+n*28+ni*4)
		var arrays=[]
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX]=data.slice(8,8+n*12).to_vector3_array()
		arrays[Mesh.ARRAY_NORMAL]=data.slice(8+n*12,8+n*24).to_vector3_array()
		arrays[Mesh.ARRAY_CUSTOM0]=data.slice(8+n*24,8+n*28)
		arrays[Mesh.ARRAY_INDEX]=data.slice(8+n*28).to_int32_array()
		pair.append(arrays)
	return pair

# Only immutable CPU arrays on worker threads. All RIDs and scene nodes stay on main.
func prefetch(region):
	for id in readers.keys():
		if not readers[id].is_alive():
			ready_list[id]=readers[id].wait_to_finish()
			readers.erase(id)
	for id in ready_list.keys():
		if not region.grow(8.).has_point(info[id].center):ready_list.erase(id)
	for id in districts:
		if readers.size()>=2:break
		if villa.has(id) or ready_list.has(id) or readers.has(id) or not region.has_point(info[id].center):continue
		var worker=Thread.new()
		if worker.start(unpack_pair.bind(districts[id]))==OK:readers[id]=worker

func warm_next(pos):
	# Consume at most one completed read per frame while still outside the view.
	# Do not evict a needed neighbour in dense clusters.
	for id in readers.keys():
		if not readers[id].is_alive():
			ready_list[id]=readers[id].wait_to_finish()
			readers.erase(id)
	if ready_list.is_empty():return
	for k in ready_list:
		if villa.size()>=8:
			var candidate=-1
			var farthest=info[k].center.distance_squared_to(pos)+25.
			for v in villa:
				var distance=info[v].center.distance_squared_to(pos)
				if distance>farthest:
					candidate=v
					farthest=distance
			if candidate<0:return
			villa.erase(candidate)
		house(k)
		return

func finish_reads():
	for id in readers:readers[id].wait_to_finish()
	readers.clear()
	ready_list.clear()

func house(id):
	if villa.has(id):
		var cached=villa[id]
		villa.erase(id)
		villa[id]=cached
		return cached
	var raw
	if readers.has(id):
		raw=readers[id].wait_to_finish()
		readers.erase(id)
	elif ready_list.has(id):
		raw=ready_list[id]
		ready_list.erase(id)
	else:raw=unpack_pair(districts[id])
	var pair=[]
	for arrays in raw:
		if not arrays:pair.append(null)
		else:
			var item=ArrayMesh.new()
			item.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],{},Mesh.ARRAY_FORMAT_CUSTOM0)
			pair.append(item)
	if villa.size()>=8:villa.erase(villa.keys()[0])
	villa[id]=pair
	return pair

# Shared immutable 12-cell batches. No new nodes or CPU updates per blade.
func read_voyage():
	var f=FileAccess.open(geography+"voyage.bin",FileAccess.READ)
	var header_WLD1=f.get_buffer(4).get_string_from_ascii()
	assert(header_WLD1=="WLD1")
	var base=local_shapes.size()
	assert(base==22)
	var n=f.get_32()
	for j in n:local_shapes.append(read_mesh(f,(j>=2 and j<=9) or (j>=19 and j<=21)))
	for j in f.get_32():
		var tile=Vector2i(f.get_32(),f.get_32())
		var species=f.get_32()
		var count=f.get_32()
		if not scatter_tiles.has(tile):scatter_tiles[tile]=[]
		scatter_tiles[tile].append([species+base,count,f.get_buffer(count*48).to_float32_array()])
	assert(f.get_position()==f.get_length())

# 4/8-cell source pages fit wholly inside these index cells. The renderer
# still performs the exact old intersection tests after this coarse lookup.
var tree_pages={}
var face_pages={}
func index_trail():
	for i in trail_trees.size():
		var key=Vector2i(trail_trees[i].tile)/4
		if not tree_pages.has(key):tree_pages[key]=[]
		tree_pages[key].append(i)
	for address in trail_archive:
		var key=Vector2i(address.x,address.y)/(2 if address.z==2 else 4)
		if not face_pages.has(key):face_pages[key]=[]
		face_pages[key].append(address)

func candidates(region,book):
	var result=[]
	var a=Vector2i((region.position/16.).floor())
	var b=Vector2i((region.end/16.).ceil())
	for y in range(a.y,b.y):
		for x in range(a.x,b.x):
			var tile=Vector2i(x,y)
			if book.has(tile):result.append_array(book[tile])
	return result

# The y=0 plane is fully behind opaque terrain, or fully in front, only
# if ALL pages touched by the projected footprint have one certified sign.
var water_pages=PackedByteArray()
func read_pages():
	var path=geography+"water-pages.bin"
	if not FileAccess.file_exists(path):return
	var bytes:=FileAccess.get_file_as_bytes(path)
	if bytes.size()!=14468 or bytes.slice(0,4).get_string_from_ascii()!="OC01":return
	var digest:=HashingContext.new()
	digest.start(HashingContext.HASH_SHA256)
	digest.update(height_data)
	if digest.finish()!=bytes.slice(4,36):return
	var payload:=bytes.slice(68)
	digest.start(HashingContext.HASH_SHA256)
	digest.update(payload)
	if digest.finish()!=bytes.slice(36,68):return
	water_pages=payload

func surface_sign(rect: Rect2) -> int:
	if water_pages.is_empty():return 0
	var a:=Vector2i(((rect.position+Vector2(.5,.5))*.25).floor())
	var b:=Vector2i(((rect.end+Vector2(.5,.5))*.25).floor())
	if a.x<0 or a.y<0 or b.x>=120 or b.y>=120:return 0
	var state:=int(water_pages[a.y*120+a.x])
	if state==0:return 0
	for z in range(a.y,b.y+1):
		var k: int=z*120
		for x in range(a.x,b.x+1):
			if water_pages[k+x]!=state:return 0
	return state

# Raw brush assets remain local; the build's packed color pages are reusable across the atlas.
func paint_layers(layers:Array[Image]):
	var pages=Texture2DArray.new()
	var result=pages.create_from_images(layers)
	assert(result==OK)
	return pages

const PAINTED_TERRAIN := "res://v2/terrain.bin"
const RIDGES := "res://v2/massif.bin"
const SHORE := "res://v2/shore.bin"
const WOODLAND := "res://v2/mountain.bin"
const RIVER_JUNK := "res://v2/river-junk.bin"
var terrain_source:String={"base":ROOT+"paint.bin","painted":PAINTED_TERRAIN,"massif":RIDGES,"shore":SHORE}.get(OS.get_environment("V2_TERRAIN"),WOODLAND)

func mount_paint():
	var f=FileAccess.open(terrain_source,FileAccess.READ)
	var header_HDP4=f.get_buffer(4).get_string_from_ascii()
	assert(header_HDP4=="HDP4")
	var layers:Array[Image]=[]
	var vegetation:Array[Image]=[]
	for i in 22:
		if _abandoned():return
		var im=Image.new()
		var err=im.load_webp_from_buffer(f.get_buffer(f.get_32()))
		assert(err==OK and im.get_width()==(640 if i<14 or i==21 else 384))
		im.convert(Image.FORMAT_RGBA8)
		im.generate_mipmaps()
		if i<14 or i==21:layers.append(im)
		else:vegetation.append(im)
	assert(f.get_position()==f.get_length())
	_image("pigment",layers)
	# Organic, larger inside boughs, sharing the array with the older fine tip sprays.
	var extra=FileAccess.open(ROOT+"sprigs.bin",FileAccess.READ)
	var header_FOL1=extra.get_buffer(4).get_string_from_ascii()
	assert(header_FOL1=="FOL1")
	for j in 5:
		var image=Image.new()
		var status=image.load_webp_from_buffer(extra.get_buffer(extra.get_32()))
		assert(status==OK and image.get_width()==384 and image.get_height()==384)
		image.convert(Image.FORMAT_RGBA8)
		image.generate_mipmaps()
		vegetation.append(image)
	assert(extra.get_position()==extra.get_length())

	_image("leaf_paint",vegetation)
	var payload=FileAccess.get_file_as_bytes(geography+"inkfield.bin").decompress(7372800,FileAccess.COMPRESSION_ZSTD)
	assert(payload.size()==1920*1920*2)
	var ground=Image.create_from_data(1920,1920,false,Image.FORMAT_RG8,payload)
	ground.generate_mipmaps()
	_image("inkfield",ground)

func load_brushwork():
	var pack=FileAccess.open(ROOT+"brushwork.bin",FileAccess.READ)
	var length=pack.get_32()
	var data=pack.get_buffer(pack.get_length()-4).decompress(length,FileAccess.COMPRESSION_ZSTD)
	assert(data.size()==length)
	var offset=4
	for j in data.decode_u32(0):
		var id=data.decode_u32(offset)
		var n=data.decode_u32(offset+4)
		offset+=8
		assert(id<local_shapes.size() and n>0 and n%3==0 and offset+n*36<=length)
		_replace(local_shapes,id,unpack_brush(data,offset,n))
		offset+=36*n
	assert(offset==length)

# The travel surface has the exact original samples on playable terrain.
# Height queries for walking / camera clearance always use the physical map.
var relief_bytes:PackedByteArray
var ridge_blocks={}
func mount_ridges():
	var bytes:=FileAccess.get_file_as_bytes(geography+"ridgelight.bin")
	assert(bytes.size()>72 and bytes.slice(0,4).get_string_from_ascii()=="SLN2")
	var hash:=HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(height_data)
	# Release strips assert expressions. Finish both passes even without checks.
	var height_digest:=hash.finish()
	assert(height_digest==bytes.slice(8,40))
	var data:=bytes.slice(72).decompress(bytes.decode_u32(4),FileAccess.COMPRESSION_ZSTD)
	hash.start(HashingContext.HASH_SHA256)
	hash.update(data)
	var relief_digest:=hash.finish()
	assert(relief_digest==bytes.slice(40,72))
	var n:=data.decode_u32(0)
	assert(n<1921*1921 and data.size()==4+n*6+960*960*2)
	relief_bytes=height_data.duplicate()
	for i in n:
		var index:=data.decode_u32(4+4*i)
		relief_bytes.encode_u16(2*index,data.decode_u16(4+4*n+2*i))
		var key:=Vector2i(index%1921,int(index/1921))/32
		ridge_blocks[key]=true
	var image=Image.create_from_data(1921,1921,false,Image.FORMAT_RH,relief_bytes)
	_image("shell",image)
	shade_bytes=data.slice(4+6*n)
	var light=Image.create_from_data(960,960,false,Image.FORMAT_RG8,shade_bytes)
	light.generate_mipmaps()
	_image("exposure_map",light)

func shell_height(p:Vector2) -> float:
	var q:Vector2=((p+Vector2(.5,.5))*4).clamp(Vector2.ZERO,Vector2(1919.999,1919.999))
	var x:=int(q.x)
	var y:=int(q.y)
	var u:=2*(x+1921*y)
	var v:=u+3842
	return lerpf(lerpf(relief_bytes.decode_half(u),relief_bytes.decode_half(u+2),q.x-x),lerpf(relief_bytes.decode_half(v),relief_bytes.decode_half(v+2),q.x-x),q.y-y)

func anchor_rows(rows:PackedFloat32Array)->PackedFloat32Array:
	var adjusted:=PackedFloat32Array()
	for i in range(0,rows.size(),12):
		var p:=Vector2(rows[i+3],rows[i+11])
		var k:=Vector2i((p+Vector2(.5,.5))*.125)
		if not ridge_blocks.has(k) and not ridge_blocks.has(k+Vector2i.RIGHT) and not ridge_blocks.has(k+Vector2i.DOWN) and not ridge_blocks.has(k+Vector2i.ONE):continue
		var dy:=shell_height(p)-height(p)
		if dy!=0.:
			if adjusted.is_empty():adjusted=rows.duplicate()
			adjusted[i+7]=rows[i+7]+dy
	return rows if adjusted.is_empty() else adjusted

var shade_bytes: PackedByteArray
func shelter(pos:Vector2)->float:
	var p:=((pos+Vector2(.5,.5))*2.-Vector2(.5,.5)).clamp(Vector2.ZERO,Vector2(958.999,958.999))
	var x:=int(p.x)
	var y:=int(p.y)
	var i:=2*(x+960*y)
	var u:=p.x-x
	return lerpf(lerpf(shade_bytes[i],shade_bytes[i+2],u),lerpf(shade_bytes[i+1920],shade_bytes[i+1922],u),p.y-y)/255.

func unpack_brush(data:PackedByteArray,offset:int,n:int):
	var a=[]
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX]=data.slice(offset,offset+12*n).to_vector3_array()
	a[Mesh.ARRAY_NORMAL]=data.slice(offset+12*n,offset+24*n).to_vector3_array()
	a[Mesh.ARRAY_CUSTOM0]=data.slice(offset+24*n,offset+28*n)
	a[Mesh.ARRAY_TEX_UV]=data.slice(offset+28*n,offset+36*n).to_vector2_array()
	return _mesh(a)

# Shaped tree types share one set of leader points and cutouts across detail tiers.
func crowns():
	var f=FileAccess.open(ROOT+"crown.bin",FileAccess.READ)
	var header_FAN1=f.get_buffer(4).get_string_from_ascii()
	assert(header_FAN1=="FAN1")
	var length=f.get_32()
	var raw=f.get_buffer(f.get_length()-8).decompress(length,FileAccess.COMPRESSION_ZSTD)
	assert(raw.size()==length)
	var p=0
	for species in 16:
		for lod in 2:
			var size=raw.decode_u32(p)
			p+=4
			assert(size>0 and size%3==0 and p+36*size<=length)
			var slot=(species+4 if species<12 else species-12)+21*lod
			_replace(trail_forms,slot,unpack_brush(raw,p,size))
			p+=36*size
	assert(p==length)
	for pair in [[17,10],[19,3],[20,1],[41,10],[43,1]]:
		_replace(local_shapes,pair[0],trail_forms[4+pair[1]])


# Pages share the existing 16-cell cull grid. No per-frame placement or tree search.
var ledges={}
func mount_crests():
	var art=FileAccess.open(ROOT+"crests.bin",FileAccess.READ)
	if art.get_buffer(4).get_string_from_ascii()!="QBC1":return
	var ink:Array[Image]=[]
	for index in 16:
		if _abandoned():return
		var im=Image.new()
		if im.load_webp_from_buffer(art.get_buffer(art.get_32()))!=OK:return
		im.convert(Image.FORMAT_RGBA8)
		im.fix_alpha_edges()
		im.generate_mipmaps()
		ink.append(im)
	_image("rock_ink",ink)
	var pages=FileAccess.open(geography+"ledge-pages.bin",FileAccess.READ)
	if pages.get_buffer(4).get_string_from_ascii()!="LDG1":return
	for page in pages.get_32():
		var key=Vector2i(pages.get_32(),pages.get_32())
		ledges[key]=read_mesh(pages,true)
	assert(pages.get_position()==pages.get_length())

# World travel: rigid, grounded silhouettes for the old radial brush species.
# The orbital closeup uses the original three-dimensional trees.
var portrait={}
var river_hull
func read_paint_stack(f,count,trim):
	var stack:Array[Image]=[]
	for i in count:
		var im=Image.new()
		var err=im.load_webp_from_buffer(f.get_buffer(f.get_32()))
		assert(err==OK)
		im.convert(Image.FORMAT_RGBA8)
		if trim:im.fix_alpha_edges()
		im.generate_mipmaps()
		stack.append(im)
	return stack if _reading else paint_layers(stack)

func river_assets():
	if river_hull:return
	var f=FileAccess.open(RIVER_JUNK if terrain_source==WOODLAND else ROOT+"river-junk.bin",FileAccess.READ)
	if f.get_buffer(4).get_string_from_ascii()!="SAI1":return
	river_hull=read_mesh(f,true)
	var fabrics=read_paint_stack(f,3,false)
	if _reading:_image("fabrics",fabrics)
	else:maps.fabrics=fabrics
	assert(f.get_position()==f.get_length())

func grove_assets():
	var f=FileAccess.open(ROOT+"grove.bin",FileAccess.READ)
	if f.get_buffer(4).get_string_from_ascii()!="GRO1":return
	_image("grove",read_paint_stack(f,28,true))

var strand_mesh={}
var edge_tiles={}
func survey_rim():
	# RGBA8: absolute height, shoal/shoulder energy, land fraction, aerial perspective.
	var data=FileAccess.get_file_as_bytes(geography+"headlands.bin")
	if data.slice(0,4).get_string_from_ascii()!="YUN1" or data.decode_u32(4)!=1088:
		push_error("Invalid frontier field")
		return
	var raw=data.slice(40).decompress(1088*1088*4,FileAccess.COMPRESSION_ZSTD)
	var digest=HashingContext.new()
	digest.start(HashingContext.HASH_SHA256)
	digest.update(raw)
	if raw.size()!=1088*1088*4 or data.slice(8,40)!=digest.finish():
		push_error("Damaged frontier field")
		return
	var field=Image.create_from_data(1088,1088,false,Image.FORMAT_RGBA8,raw)
	_image("headlands",field)
	var f=FileAccess.open(geography+"strand.bin",FileAccess.READ)
	if f.get_buffer(4).get_string_from_ascii()!="JKS1":return
	for i in f.get_32():
		var page=Vector2i(f.get_32(),f.get_32())
		strand_mesh[page]=read_mesh(f,true)
	assert(f.get_position()==f.get_length())
