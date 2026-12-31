extends RefCounted
## Key by physical path including edition, offset and crop. Only disposable
## references count toward the budget. Live fighters still own their textures.
static var resident={}
static var used=0
static var budget=(52 if OS.has_feature("mobile") else 136)*1048576

static func key(path,rec):
	return path+":"+str(int(rec.bytes[0]))+":"+str(int(rec.bytes[1]))+str(rec.get("resize",""))

static func fetch(path,rec):
	var id=key(path,rec)
	if resident.has(id):
		var entry=resident[id]
		resident.erase(id)
		resident[id]=entry
		return entry[0]
	return put(id,preload("res://combat/fighter.gd").decode(path,rec))

static func put(id,im):
	if resident.has(id):return resident[id][0]
	var tex=ImageTexture.create_from_image(im)
	var n=im.get_data_size()
	while used+n>budget and not resident.is_empty():
		var oldest=resident.keys()[0]
		used-=resident[oldest][1]
		resident.erase(oldest)
	used+=n
	resident[id]=[tex,n]
	return tex
