extends RefCounted
## Read the supplied DOS tile archives, retaining draw origins and alpha holes.
const DIR="res://core/oracle_pascal/dosdata/resource/"
var idx
var data
var colors=[]
var cache={}
func _init(name):
	idx=FileAccess.get_file_as_bytes(DIR+name+".idx").to_int32_array()
	data=FileAccess.get_file_as_bytes(DIR+name+".grp")
	var pal=FileAccess.get_file_as_bytes(DIR+"mmap.col")
	for i in 256:
		colors.append(Color8(4*pal[3*i],4*pal[3*i+1],4*pal[3*i+2]))
func tile(id):
	if id<0 or id>=idx.size():return null
	if cache.has(id):return cache[id]
	var start=idx[id-1] if id else 0
	if idx[id]-start<8:return null
	var w=data.decode_u16(start)
	var h=data.decode_u16(start+2)
	if w*h==0:return null
	var origin=Vector2(data.decode_s16(start+4),data.decode_s16(start+6))
	var im=Image.create(w,h,false,Image.FORMAT_RGBA8)
	var j=start+8
	for y in h:
		var end=j+1+data[j]
		j+=1
		var x=0
		while j<end:
			x+=data[j]
			var count=data[j+1]
			j+=2
			for i in count:
				im.set_pixel(x,y,colors[data[j]])
				j+=1
				x+=1
	im.generate_mipmaps()
	cache[id]=[ImageTexture.create_from_image(im),origin]
	return cache[id]
