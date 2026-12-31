extends RefCounted
## Each slot alternates between two banks. The manifest is written last.
static func valid(dir, meta, edition="original"):
	var files = meta.get("files", {})
	if meta.get("edition") != edition or files.size() not in [4, 5, 6]:
		return false
	for key in ["dos1_R.bin","dos1_S.bin","dos1_D.bin","ranger.idx"]:
		if not files.has(key):return false
	if files.has("dos1_G.bin") != FileAccess.file_exists(dir+"/dos1_G.bin"):return false
	for key in files:
		if key not in ["dos1_R.bin","dos1_S.bin","dos1_D.bin","ranger.idx","dos1_N.bin","dos1_G.bin"]:return false
		var path = dir + "/" + key
		if not FileAccess.file_exists(path) or KysSave.sha256_hex(FileAccess.get_file_as_bytes(path)) != files[key]:
			return false
	return true

static func read_slot(base, slot, edition="original"):
	var best = {}
	for bank in ["a","b"]:
		var dir = base + "/inn_%d_" % slot + bank
		var path = dir + "/record.json"
		if not FileAccess.file_exists(path): continue
		var json = JSON.new()
		if json.parse(FileAccess.get_file_as_string(path)) != OK or not json.data is Dictionary: continue
		var doc = json.data
		if doc.get("number",0) > best.get("number",0) and valid(dir,doc,edition):
			best = doc
			best.dir = dir
			best.bank = bank
	return best

static func store(game,slot):
	var edition = game.pack
	var old = read_slot(game.SAVE_DIR, slot, edition)
	var dir = game.SAVE_DIR + "/inn_%d_" % slot + ("b" if old.get("bank") == "a" else "a")
	var s = game.core.save
	if s.save_files(dir,1) != OK: return false
	var hashes = s.hash_all()
	var files = {}
	for k in hashes: files["dos1_"+k+".bin"] = hashes[k]
	var idx = PackedByteArray()
	idx.resize(24)
	for k in 6: idx.encode_s32(k*4,s.offsets[k])
	files["ranger.idx"] = KysSave.sha256_hex(idx)
	if s.hero_name != "":files["dos1_N.bin"] = KysSave.sha256_hex(s.hero_name.to_utf8_buffer())
	if not s.guren.is_empty():files["dos1_G.bin"] = KysSave.sha256_hex(s.guren_bytes())
	var doc = {"edition":edition,"files":files,"number":int(old.get("number",0))+1,
		"date":Time.get_datetime_string_from_system(false,true).left(16),"pin":game.inn_pin,"location":game.inn.place_name,
		"team":6-s.TeamList.count(-1),"level":s.Rrole[0].Level,"hero":game.names.role[0]}
	if not valid(dir,doc,edition): return false
	var f = FileAccess.open(dir+"/record.json",FileAccess.WRITE)
	if not f: return false
	f.store_string(JSON.stringify(doc))
	f.close()
	return read_slot(game.SAVE_DIR,slot,edition).get("dir") == dir
