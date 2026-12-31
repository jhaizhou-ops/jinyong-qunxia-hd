extends RefCounted
## Mip-complete lossless slices. No filtering or colour changes at run time.
const BASE="res://combat/release/"
static var catalog={}
static var file:FileAccess
static func read(key):
	if not file:
		if not FileAccess.file_exists(BASE+"plates.bin"):return null
		file=FileAccess.open(BASE+"plates.bin",FileAccess.READ)
		catalog=file.get_var()
	if not catalog.has(key):return null
	var r=catalog[key]
	file.seek(r[0])
	var bytes=file.get_buffer(r[1]).decompress(r[2],FileAccess.COMPRESSION_ZSTD)
	if bytes.size()!=r[2]:return null
	return Image.create_from_data(r[3],r[4],true,r[5],bytes)
