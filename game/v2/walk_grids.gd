extends RefCounted
## Cache of immutable 64x64 snapshots produced by KysMap during development.
## A changed byte in either of the two input layers requires a fresh kernel scan.
const FILE := "res://v2/entrance_grids.bin"
static var _grids:Dictionary
static var _loaded:=false

static func key(layers:PackedByteArray, events:PackedByteArray) -> String:
	var hash:=HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(layers)
	hash.update(events)
	return hash.finish().hex_encode()

static func lookup(layers:PackedByteArray, events:PackedByteArray) -> PackedByteArray:
	if not _loaded:
		_loaded=true
		if FileAccess.file_exists(FILE):
			var file:=FileAccess.open(FILE,FileAccess.READ)
			if file:
				var records=file.get_var(false)
				if records is Dictionary:_grids=records
	var cells=_grids.get(key(layers,events))
	if cells is PackedByteArray and cells.size()==4096:return cells.duplicate()
	return PackedByteArray()
