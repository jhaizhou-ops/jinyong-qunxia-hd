extends RefCounted
## Textures and type are shared across both layouts and across battles.
const Dragon=preload("res://combat/dragon/library.gd")
const PATH="res://combat/art/panel/"
const Legend=preload("res://combat/legend.gd")
static var ink:Texture2D
static var icons=[]
static var strokes=[]
static var display:Font
static var regular:FontFile

static func book_type():
	if not regular:
		regular=FontFile.new()
		regular.data=FileAccess.get_file_as_bytes(PATH+"kai.bin")
		regular.generate_mipmaps=true
	return regular
static var face_index=JSON.parse_string(FileAccess.get_file_as_string("res://combat/data/faces.json"))
static var portraits={}
static var notes={}

static func _read_portrait(path,entry):
	var file=FileAccess.open(path,FileAccess.READ)
	if not file or entry.size()!=2:return PackedByteArray()
	var offset=int(entry[0])
	var length=int(entry[1])
	if length<12 or offset<0 or offset+length>file.get_length():return PackedByteArray()
	file.seek(offset)
	var data=file.get_buffer(length)
	# An art sync can replace the atlas while an older index is in memory.
	if data.size()!=length or data.decode_u32(0)!=0x46464952 or data.decode_u32(4)+8!=length:return PackedByteArray()
	return data

static func face(head,pack="original",role=-1):
	if pack=="dragon":head=Dragon.face(head,role)
	if head>=Dragon.Identity.FIRST:
		if not portraits.has(head):
			var im=Image.new()
			if preload("res://combat/frame_codec.gd").decode(im,FileAccess.get_file_as_bytes(Dragon.Identity.file(head)+"-face.bin"))!=OK:return null
			if portraits.size()>=20:portraits.clear()
			portraits[head]=texture(im)
		return portraits[head]
	var key=str(head-1000 if head>=1000 else head)
	if head<1000 and not face_index.has(key):return null
	if not portraits.has(head):
		var path="res://combat/dragon/faces.bin" if head>=1000 else "res://combat/art/faces.bin"
		var entry=Dragon.faces[key].bytes if head>=1000 else face_index[key]
		var data=_read_portrait(path,entry)
		if data.is_empty():
			var index_path="res://combat/dragon/faces.json" if head>=1000 else "res://combat/data/faces.json"
			var latest=JSON.parse_string(FileAccess.get_file_as_string(index_path))
			if not latest is Dictionary or not latest.has(key):return null
			entry=latest[key].get("bytes",[]) if head>=1000 else latest[key]
			data=_read_portrait(path,entry)
			if data.is_empty():return null
			if head>=1000:Dragon.faces=latest
			else:face_index=latest
			portraits.clear()
		var im=Image.new()
		if im.load_webp_from_buffer(data)!=OK:return null
		if portraits.size()>=20:portraits.erase(portraits.keys()[0])
		portraits[head]=texture(im)
	return portraits[head]

static func texture(im):
	im.convert(Image.FORMAT_RGBA8)
	im.generate_mipmaps()
	return ImageTexture.create_from_image(im)

static func load_png(which):
	var im=Image.new()
	var err=preload("res://combat/frame_codec.gd").decode(im,FileAccess.get_file_as_bytes(PATH+which+".bin"))
	assert(err==OK)
	return im

static var ready_plates=[]
static func preheat(count):
	if ink:return
	for i in range(ready_plates.size(),mini(14,ready_plates.size()+count)):
		var im=preload("res://combat/release/plates.gd").read("panel"+str(i))
		if im==null:
			ready_plates.clear()
			for image in build():ready_plates.append(ImageTexture.create_from_image(image))
			break
		ready_plates.append(ImageTexture.create_from_image(im))

static func prepare():
	if ink:return
	for tag in ["open","set","back","turn"]:
		var cue=AudioStreamWAV.new()
		cue.format=AudioStreamWAV.FORMAT_16_BITS
		cue.mix_rate=32000
		cue.data=FileAccess.get_file_as_bytes(PATH+tag+".bin")
		notes[tag]=cue
	var kai=load("res://fonts/wenkai.ttf") as FontFile
	var weight=FontVariation.new()
	weight.base_font=kai
	weight.variation_embolden=.43
	display=weight
	preheat(14)
	ink=ready_plates[0]
	icons=ready_plates.slice(1,11)
	strokes=ready_plates.slice(11)
	ready_plates.clear()

static func build():
	var batch=[load_png("mountains")]
	var atlas=load_png("commands")
	# The cutouts on the sheet are not uniformly spaced.
	for r in [Rect2i(36,16,368,366),Rect2i(419,17,378,363),Rect2i(858,0,302,394),Rect2i(1182,10,387,376),Rect2i(1600,8,367,377),
			Rect2i(1,426,418,333),Rect2i(472,392,259,383),Rect2i(762,424,419,330),Rect2i(1184,421,397,340),Rect2i(1584,386,399,401)]:
		var pic=atlas.get_region(r)
		pic.resize(roundi(pic.get_width()*.5),roundi(pic.get_height()*.5),Image.INTERPOLATE_LANCZOS)
		batch.append(pic)
	var strokes_atlas=load_png("brush")
	for rect in [Rect2i(0,0,2172,306),Rect2i(0,310,2172,256),Rect2i(0,568,2172,155)]:
		var stroke=strokes_atlas.get_region(rect)
		# Preserve the short-edge brush detail at the aspect used on buttons.
		if rect.position.y<500:stroke.resize(1040,rect.size.y,Image.INTERPOLATE_LANCZOS)
		batch.append(stroke)
	for im in batch:
		im.convert(Image.FORMAT_RGBA8)
		im.generate_mipmaps()
	return batch

static func theme_for(id,style,pack="original"):
	if pack=="dragon":
		var rec=Dragon.magic(id)
		var k=int(rec.get("visual",0))
		if k>52:
			if k in [58,99,209]:return ["flower",2]
			if k in [63,73,74,95,96]:return ["earth",1]
			if k in [77,81,83,84,89,97,101]:return ["weather",0]
			if k in [54,62,64,82,91,102,103]:return ["spiral",1]
			if k in [55,56,75,108]:return ["sacred",2]
		id=int(rec.get("classic",-1))
	# Motifs from the corresponding in-combat art bank.
	if id==26:return ["flower",2]
	if id in [8,13,16,17,33,44,79]:return ["earth",1]
	if id in [25,88]:return ["dragon",1] if id==25 else ["precious",2]
	if id in [20,58]:return ["spiral",0]
	if id in [27,28,29]:return ["vista",1]
	if id in [9,14,11,7]:return ["sacred",1]
	if id==18:return ["soul",1]
	if id==49:return ["wings",2]
	if id in [42,53,56]:return ["seasons",0]
	if id in [4,54]:return ["jade",2]
	if id==91:return ["soul",0]
	if id in [66,74,92]:return ["sacred",2]
	if id in [5,76,77]:return ["weather",3]
	if id in [19,30,68]:return ["weather",0]
	if id==83:return ["music",1]
	if id==57:return ["steel",1]
	if id in [22,24]:return ["precious",0]
	match int(style):
		2:return ["steel",0]
		3:return ["steel",2]
		4:return ["steel",3]
	return ["sacred",1]
