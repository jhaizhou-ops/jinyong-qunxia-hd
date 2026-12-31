extends RefCounted
## Two independent cache budgets, explicit per-version keys even for shared art.
const BANK="res://play/folio/items.bin"
static var library={}
static var start=0
static var cache=[{},{}]
static var bank:FileAccess

static func record(pack,id):
	if not start:
		bank=FileAccess.open(BANK,FileAccess.READ)
		if not bank:return []
		var n=bank.get_32()
		library=JSON.parse_string(bank.get_buffer(n).get_string_from_utf8())
		start=4+n
	return library.get(pack+str(id),[])

static func intro(pack,id):
	var row=record(pack,id)
	return row[0].replace("*"," ") if row else ""

static func picture(pack,id,large=false):
	var row=record(pack,id)
	if row.size()<3:return null
	var span=row[2 if large else 1]
	var key=int(span[0])
	var mem=cache[int(large)]
	if not mem.has(key):
		bank.seek(start+key)
		var img=Image.new()
		if img.load_png_from_buffer(bank.get_buffer(int(span[1])))!=OK:return null
		if mem.size()>=(9 if large else 80):mem.erase(mem.keys()[0])
		img.generate_mipmaps()
		mem[key]=ImageTexture.create_from_image(img)
	return mem[key]
