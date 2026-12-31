## 存档 R/S/D：原版 DOS 布局（kys-pascal LoadR/SaveR，kys_main.pas）。
## R = 全局信息 + 队伍 + 背包(200 格) + 角色/物品/场景/武功/商店记录，字节与原版 ranger.grp 一致；
## S = SData[场景][层][i1][i2]（allsin.grp），D = DData[场景][事件][11]（alldef.grp）。
## 运行时状态 Where/CurScene/CurEvent/CurItem 也放在这里（kys-pascal 中是全局变量）。
class_name KysSave
extends RefCounted

static var inst: KysSave = null

static var MAX_ITEM_AMOUNT := 200  ## 背包格数，由内容包的 kysmod.ini 设定（决定 R 的字节布局）
const S_SCENE := 6 * 64 * 64  ## 每个场景的 int16 个数
const D_SCENE := 200 * 11
const MAX_SCENE := 401  ## kys-pascal SData/DData 的第一维长度，越界写入落在未用区，不进哈希

var InShip := 0
var My := 0
var Mx := 0
var Sy := 0
var Sx := 0
var MFace := 0
var ShipX := 0
var ShipY := 0
var ShipX1 := 0
var ShipY1 := 0
var ShipFace := 0
var TeamList := PackedInt32Array([-1, -1, -1, -1, -1, -1])
var ItemNumber := PackedInt32Array()  ## RItemList[i].Number
var ItemAmount := PackedInt32Array()  ## RItemList[i].Amount

var Rrole: Array = []
var Ritem: Array = []
var Rscene: Array = []
var Rmagic: Array = []
var RShop: Array = []
var offsets := PackedInt32Array()  ## ranger.idx：角色、物品、场景、武功、商店起点与总长
var SceneAmount := 0

var S := PackedByteArray()
var D := PackedByteArray()
## 主角名（玩家起名，UTF-8，不受原版 Role.Name 的 10 字节 Big5 限制）。存为 dos<槽>_N.bin；空 = 用内容包默认名。
## 原版 R 记录里的 Name 字节不动（对拍与原版存档布局不变）。
var hero_name := ""
## Stable Guren ids, separate from DOS events, inventory and character names.
var guren: Dictionary = {}
## Sparse exceptions: absent = original gift, 0 = declined, positive = actual quantity.
var guren_gifts: Dictionary = {}
var guren_skill := false
var guren_photo := false
var guren_notified := false # per loaded session: a missed invitation is never lost
var guren_falcon := 0  ## Optional progress for 125, never counted as a guest.

func guren_bytes() -> PackedByteArray:
	var page := {"version":1,"met":guren.keys()}
	if guren.has("125") and guren_falcon in [1,2,3]:
		page["falcon"]=guren_falcon
	if not guren_gifts.is_empty():page["gift_counts"]=guren_gifts
	if guren_skill:page["reunion"]=true
	if guren_photo:page["farewell"]=true
	return JSON.stringify(page).to_utf8_buffer()

## 运行时（kys_type.pas 全局变量）
var Where := 0  ## 0-主地图 1-场景 2-战场 3-开头/结束 4-死亡
var CurScene := 0
var CurEvent := -1
var CurItem := -1
var x50 := PackedInt32Array()


func _init() -> void:
	ItemNumber.resize(MAX_ITEM_AMOUNT)
	ItemAmount.resize(MAX_ITEM_AMOUNT)
	x50.resize(0x8000)


## LoadR：r_bytes 为 SaveR 格式（含头部），idx 为 ranger.idx 的 6 个起点
func load_dos(r_bytes: PackedByteArray, s_bytes: PackedByteArray, d_bytes: PackedByteArray, idx: PackedInt32Array) -> void:
	guren = {}
	guren_gifts = {}
	guren_skill=false
	guren_photo=false
	guren_notified=false
	guren_falcon = 0
	offsets = idx
	var o := 0
	InShip = r_bytes.decode_s16(0)
	var saved_idx := r_bytes.decode_s16(2)
	My = r_bytes.decode_s16(4)
	Mx = r_bytes.decode_s16(6)
	Sy = r_bytes.decode_s16(8)
	Sx = r_bytes.decode_s16(10)
	MFace = r_bytes.decode_s16(12)
	ShipX = r_bytes.decode_s16(14)
	ShipY = r_bytes.decode_s16(16)
	ShipX1 = r_bytes.decode_s16(18)
	ShipY1 = r_bytes.decode_s16(20)
	ShipFace = r_bytes.decode_s16(22)
	for i in 6:
		TeamList[i] = r_bytes.decode_s16(24 + i * 2)
	o = 36
	for i in MAX_ITEM_AMOUNT:
		ItemNumber[i] = r_bytes.decode_s16(o)
		ItemAmount[i] = r_bytes.decode_s16(o + 2)
		o += 4
	Rrole = _read_records(r_bytes, idx[0], idx[1], KysRecords.Role)
	Ritem = _read_records(r_bytes, idx[1], idx[2], KysRecords.Item)
	Rscene = _read_records(r_bytes, idx[2], idx[3], KysRecords.Scene)
	Rmagic = _read_records(r_bytes, idx[3], idx[4], KysRecords.Magic)
	RShop = _read_records(r_bytes, idx[4], idx[5], KysRecords.Shop)
	SceneAmount = Rscene.size()
	S = s_bytes.duplicate()
	S.resize(MAX_SCENE * S_SCENE * 2)
	D = d_bytes.duplicate()
	D.resize(MAX_SCENE * D_SCENE * 2)
	## LoadR：SavedSceneIndex > 0 则在场景内
	if saved_idx > 0:
		CurScene = saved_idx - 1
		Where = 1
	else:
		CurScene = -1
		Where = 0


func _read_records(b: PackedByteArray, from: int, to: int, cls) -> Array:
	var out := []
	var size: int = cls.SIZE
	var o := from
	while o + size <= to:
		var r = cls.new()
		r.deserialize(b, o)
		out.append(r)
		o += size
	return out


func load_files(dir: String, slot: int = 0) -> void:
	var idx_b := FileAccess.get_file_as_bytes(dir + "/ranger.idx")
	var idx := PackedInt32Array()
	for k in 6:
		idx.append(idx_b.decode_s32(k * 4))
	load_dos(FileAccess.get_file_as_bytes(dir + "/dos%d_R.bin" % slot), FileAccess.get_file_as_bytes(dir + "/dos%d_S.bin" % slot), FileAccess.get_file_as_bytes(dir + "/dos%d_D.bin" % slot), idx)
	var book_path := dir + "/dos%d_G.bin" % slot
	if FileAccess.file_exists(book_path):
		var book := JSON.new()
		if book.parse(FileAccess.get_file_as_string(book_path)) == OK and book.data is Dictionary and book.data.get("version")==1 and book.data.get("met") is Array:
			for key in book.data.met:
				if key is String and (key=="guide" or (key.length()==3 and key.is_valid_int())):
					guren[key]=true
			var amounts=book.data.get("gift_counts",{})
			if amounts is Dictionary:
				for id in amounts:
					var n=amounts[id]
					if id!="guide" and guren.has(id) and (n is int or n is float) and n>=0 and n<=32767 and n==floorf(n):
						guren_gifts[id]=int(n)
			guren_skill=is_same(book.data.get("reunion"),true)
			guren_photo=is_same(book.data.get("farewell"),true)
			var progress = book.data.get("falcon",0)
			if guren.has("125") and (progress is int or progress is float) and progress >= 1 and progress <= 3 and float(progress) == floorf(float(progress)):
				guren_falcon=int(progress)
	var name_path := dir + "/dos%d_N.bin" % slot
	if FileAccess.file_exists(name_path):  ## 没有名字文件（内容包初始存档、旧存档）时保留当前值
		hero_name = FileAccess.get_file_as_bytes(name_path).get_string_from_utf8()


## SaveR：写成原版 DOS 存档（dos<槽>_R/S/D.bin，与原版 r<槽>/s<槽>/d<槽>.grp 字节布局相同）与索引 ranger.idx。
## 游戏里 dir 用 user:// 下的目录；读回用 load_files(dir, slot)。
func save_files(dir: String, slot: int) -> Error:
	DirAccess.make_dir_recursive_absolute(dir)
	var files := {"dos%d_R.bin" % slot: serialize_R(), "dos%d_S.bin" % slot: serialize_S(), "dos%d_D.bin" % slot: serialize_D()}
	var idx := PackedByteArray()
	idx.resize(24)
	for k in 6:
		idx.encode_s32(k * 4, offsets[k])
	files["ranger.idx"] = idx
	if hero_name != "":
		files["dos%d_N.bin" % slot] = hero_name.to_utf8_buffer()
	elif FileAccess.file_exists(dir + "/dos%d_N.bin" % slot):  ## 没起名的局存进同一槽：清掉上一局的名字
		DirAccess.remove_absolute(dir + "/dos%d_N.bin" % slot)
	var extra := "dos%d_G.bin" % slot
	if not guren.is_empty():
		files[extra] = guren_bytes()
	elif FileAccess.file_exists(dir + "/" + extra):
		var err := DirAccess.remove_absolute(dir + "/" + extra)
		if err != OK:return err
	for name in files:
		var f := FileAccess.open(dir + "/" + name, FileAccess.WRITE)
		if f == null:
			return FileAccess.get_open_error()
		f.store_buffer(files[name])
		f.close()
	return OK


## SaveR 的字节流
func serialize_R() -> PackedByteArray:
	var b := PackedByteArray()
	b.resize(offsets[5])
	b.encode_s16(0, InShip)
	b.encode_s16(2, KysRecords.s16(CurScene + 1) if Where == 1 else 0)
	var head := [My, Mx, Sy, Sx, MFace, ShipX, ShipY, ShipX1, ShipY1, ShipFace]
	for i in head.size():
		b.encode_s16(4 + i * 2, KysRecords.s16(head[i]))
	for i in 6:
		b.encode_s16(24 + i * 2, KysRecords.s16(TeamList[i]))
	var o := 36
	for i in MAX_ITEM_AMOUNT:
		b.encode_s16(o, KysRecords.s16(ItemNumber[i]))
		b.encode_s16(o + 2, KysRecords.s16(ItemAmount[i]))
		o += 4
	var tables := [[Rrole, offsets[0]], [Ritem, offsets[1]], [Rscene, offsets[2]], [Rmagic, offsets[3]], [RShop, offsets[4]]]
	for t in tables:
		o = t[1]
		for r in t[0]:
			r.serialize(b, o)
			o += r.SIZE
	return b


func serialize_S() -> PackedByteArray:
	return S.slice(0, SceneAmount * S_SCENE * 2)


func serialize_D() -> PackedByteArray:
	return D.slice(0, SceneAmount * D_SCENE * 2)


static func sha256_hex(data: PackedByteArray) -> String:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(data)
	return ctx.finish().hex_encode()


func hash_all() -> Dictionary:
	return {"R": sha256_hex(serialize_R()), "S": sha256_hex(serialize_S()), "D": sha256_hex(serialize_D())}


# ---- S/D 访问（与 kys-pascal 的 SData[s][l][i1][i2]、DData[s][e][f] 同下标；越界与 C 一样落到相邻内存）----
func _sk(s: int, l: int, i1: int, i2: int) -> int:
	var k := ((s * 6 + l) * 64 + i1) * 64 + i2
	if k < 0 or k >= MAX_SCENE * S_SCENE:
		push_error("SData 越界 %d,%d,%d,%d" % [s, l, i1, i2])
		return -1
	return k * 2


func sdata(s: int, l: int, i1: int, i2: int) -> int:
	var k := _sk(s, l, i1, i2)
	return 0 if k < 0 else S.decode_s16(k)


func set_sdata(s: int, l: int, i1: int, i2: int, v: int) -> void:
	var k := _sk(s, l, i1, i2)
	if k >= 0:
		S.encode_s16(k, KysRecords.s16(v))


func _dk(s: int, e: int, f: int) -> int:
	var k := (s * 200 + e) * 11 + f
	if k < 0 or k >= MAX_SCENE * D_SCENE:
		push_error("DData 越界 %d,%d,%d" % [s, e, f])
		return -1
	return k * 2


func ddata(s: int, e: int, f: int) -> int:
	var k := _dk(s, e, f)
	return 0 if k < 0 else D.decode_s16(k)


func set_ddata(s: int, e: int, f: int, v: int) -> void:
	var k := _dk(s, e, f)
	if k >= 0:
		D.encode_s16(k, KysRecords.s16(v))
