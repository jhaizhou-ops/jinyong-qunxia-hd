## 由 core/tools/gen_records.py 从 kys-pascal/bin-pas/kys_type.pas 生成，不要手改。
## 原版存档记录：smallint=有符号 16 位，word=无符号 16 位，ansichar 数组=Big5 原始字节。
class_name KysRecords
extends RefCounted


static func s16(v: int) -> int:
	return ((v + 32768) & 0xFFFF) - 32768


static func u16(v: int) -> int:
	return v & 0xFFFF


## TRole：182 字节
class Role:
	extends RefCounted
	const SIZE := 182
	const FIELDS := [["ListNum", "smallint", 1], ["HeadNum", "smallint", 1], ["IncLife", "smallint", 1], ["UnUse", "smallint", 1], ["Name", "ansichar", 10], ["Nick", "ansichar", 10], ["Sexual", "smallint", 1], ["Level", "smallint", 1], ["Exp", "word", 1], ["CurrentHP", "smallint", 1], ["MaxHP", "smallint", 1], ["Hurt", "smallint", 1], ["Poison", "smallint", 1], ["PhyPower", "smallint", 1], ["ExpForItem", "word", 1], ["Equip", "smallint", 2], ["AmiFrameNum", "smallint", 5], ["AmiDelay", "smallint", 5], ["SoundDealy", "smallint", 5], ["MPType", "smallint", 1], ["CurrentMP", "smallint", 1], ["MaxMP", "smallint", 1], ["Attack", "smallint", 1], ["Speed", "smallint", 1], ["Defence", "smallint", 1], ["Medcine", "smallint", 1], ["UsePoi", "smallint", 1], ["MedPoi", "smallint", 1], ["DefPoi", "smallint", 1], ["Fist", "smallint", 1], ["Sword", "smallint", 1], ["Knife", "smallint", 1], ["Unusual", "smallint", 1], ["HidWeapon", "smallint", 1], ["Knowledge", "smallint", 1], ["Ethics", "smallint", 1], ["AttPoi", "smallint", 1], ["AttTwice", "smallint", 1], ["Repute", "smallint", 1], ["Aptitude", "smallint", 1], ["PracticeBook", "smallint", 1], ["ExpForBook", "word", 1], ["Magic", "smallint", 10], ["MagLevel", "smallint", 10], ["TakingItem", "smallint", 4], ["TakingItemAmount", "smallint", 4]]
	var ListNum: int = 0:
		set(v): ListNum = KysRecords.s16(v)
	var HeadNum: int = 0:
		set(v): HeadNum = KysRecords.s16(v)
	var IncLife: int = 0:
		set(v): IncLife = KysRecords.s16(v)
	var UnUse: int = 0:
		set(v): UnUse = KysRecords.s16(v)
	var Name := PackedByteArray()
	var Nick := PackedByteArray()
	var Sexual: int = 0:
		set(v): Sexual = KysRecords.s16(v)
	var Level: int = 0:
		set(v): Level = KysRecords.s16(v)
	var Exp: int = 0:
		set(v): Exp = KysRecords.u16(v)
	var CurrentHP: int = 0:
		set(v): CurrentHP = KysRecords.s16(v)
	var MaxHP: int = 0:
		set(v): MaxHP = KysRecords.s16(v)
	var Hurt: int = 0:
		set(v): Hurt = KysRecords.s16(v)
	var Poison: int = 0:
		set(v): Poison = KysRecords.s16(v)
	var PhyPower: int = 0:
		set(v): PhyPower = KysRecords.s16(v)
	var ExpForItem: int = 0:
		set(v): ExpForItem = KysRecords.u16(v)
	var Equip := PackedInt32Array()
	var AmiFrameNum := PackedInt32Array()
	var AmiDelay := PackedInt32Array()
	var SoundDealy := PackedInt32Array()
	var MPType: int = 0:
		set(v): MPType = KysRecords.s16(v)
	var CurrentMP: int = 0:
		set(v): CurrentMP = KysRecords.s16(v)
	var MaxMP: int = 0:
		set(v): MaxMP = KysRecords.s16(v)
	var Attack: int = 0:
		set(v): Attack = KysRecords.s16(v)
	var Speed: int = 0:
		set(v): Speed = KysRecords.s16(v)
	var Defence: int = 0:
		set(v): Defence = KysRecords.s16(v)
	var Medcine: int = 0:
		set(v): Medcine = KysRecords.s16(v)
	var UsePoi: int = 0:
		set(v): UsePoi = KysRecords.s16(v)
	var MedPoi: int = 0:
		set(v): MedPoi = KysRecords.s16(v)
	var DefPoi: int = 0:
		set(v): DefPoi = KysRecords.s16(v)
	var Fist: int = 0:
		set(v): Fist = KysRecords.s16(v)
	var Sword: int = 0:
		set(v): Sword = KysRecords.s16(v)
	var Knife: int = 0:
		set(v): Knife = KysRecords.s16(v)
	var Unusual: int = 0:
		set(v): Unusual = KysRecords.s16(v)
	var HidWeapon: int = 0:
		set(v): HidWeapon = KysRecords.s16(v)
	var Knowledge: int = 0:
		set(v): Knowledge = KysRecords.s16(v)
	var Ethics: int = 0:
		set(v): Ethics = KysRecords.s16(v)
	var AttPoi: int = 0:
		set(v): AttPoi = KysRecords.s16(v)
	var AttTwice: int = 0:
		set(v): AttTwice = KysRecords.s16(v)
	var Repute: int = 0:
		set(v): Repute = KysRecords.s16(v)
	var Aptitude: int = 0:
		set(v): Aptitude = KysRecords.s16(v)
	var PracticeBook: int = 0:
		set(v): PracticeBook = KysRecords.s16(v)
	var ExpForBook: int = 0:
		set(v): ExpForBook = KysRecords.u16(v)
	var Magic := PackedInt32Array()
	var MagLevel := PackedInt32Array()
	var TakingItem := PackedInt32Array()
	var TakingItemAmount := PackedInt32Array()

	func _init() -> void:
		Name.resize(10)
		Nick.resize(10)
		Equip.resize(2)
		AmiFrameNum.resize(5)
		AmiDelay.resize(5)
		SoundDealy.resize(5)
		Magic.resize(10)
		MagLevel.resize(10)
		TakingItem.resize(4)
		TakingItemAmount.resize(4)
		pass

	const DATA_MAP := [["ListNum", -1, 0], ["HeadNum", -1, 0], ["IncLife", -1, 0], ["UnUse", -1, 0], ["Name", 0, 2], ["Name", 2, 2], ["Name", 4, 2], ["Name", 6, 2], ["Name", 8, 2], ["Nick", 0, 2], ["Nick", 2, 2], ["Nick", 4, 2], ["Nick", 6, 2], ["Nick", 8, 2], ["Sexual", -1, 0], ["Level", -1, 0], ["Exp", -1, 0], ["CurrentHP", -1, 0], ["MaxHP", -1, 0], ["Hurt", -1, 0], ["Poison", -1, 0], ["PhyPower", -1, 0], ["ExpForItem", -1, 0], ["Equip", 0, 1], ["Equip", 1, 1], ["AmiFrameNum", 0, 1], ["AmiFrameNum", 1, 1], ["AmiFrameNum", 2, 1], ["AmiFrameNum", 3, 1], ["AmiFrameNum", 4, 1], ["AmiDelay", 0, 1], ["AmiDelay", 1, 1], ["AmiDelay", 2, 1], ["AmiDelay", 3, 1], ["AmiDelay", 4, 1], ["SoundDealy", 0, 1], ["SoundDealy", 1, 1], ["SoundDealy", 2, 1], ["SoundDealy", 3, 1], ["SoundDealy", 4, 1], ["MPType", -1, 0], ["CurrentMP", -1, 0], ["MaxMP", -1, 0], ["Attack", -1, 0], ["Speed", -1, 0], ["Defence", -1, 0], ["Medcine", -1, 0], ["UsePoi", -1, 0], ["MedPoi", -1, 0], ["DefPoi", -1, 0], ["Fist", -1, 0], ["Sword", -1, 0], ["Knife", -1, 0], ["Unusual", -1, 0], ["HidWeapon", -1, 0], ["Knowledge", -1, 0], ["Ethics", -1, 0], ["AttPoi", -1, 0], ["AttTwice", -1, 0], ["Repute", -1, 0], ["Aptitude", -1, 0], ["PracticeBook", -1, 0], ["ExpForBook", -1, 0], ["Magic", 0, 1], ["Magic", 1, 1], ["Magic", 2, 1], ["Magic", 3, 1], ["Magic", 4, 1], ["Magic", 5, 1], ["Magic", 6, 1], ["Magic", 7, 1], ["Magic", 8, 1], ["Magic", 9, 1], ["MagLevel", 0, 1], ["MagLevel", 1, 1], ["MagLevel", 2, 1], ["MagLevel", 3, 1], ["MagLevel", 4, 1], ["MagLevel", 5, 1], ["MagLevel", 6, 1], ["MagLevel", 7, 1], ["MagLevel", 8, 1], ["MagLevel", 9, 1], ["TakingItem", 0, 1], ["TakingItem", 1, 1], ["TakingItem", 2, 1], ["TakingItem", 3, 1], ["TakingItemAmount", 0, 1], ["TakingItemAmount", 1, 1], ["TakingItemAmount", 2, 1], ["TakingItemAmount", 3, 1]]

	## Data[i]：按第 i 个 16 位字读（一律按有符号 16 位，与 Pascal 的 Data: array of smallint 一致）
	func dget(i: int) -> int:
		var m = DATA_MAP[i]
		if m[2] == 0:
			return KysRecords.s16(get(m[0]))
		if m[2] == 1:
			return (get(m[0]) as PackedInt32Array)[m[1]]
		return (get(m[0]) as PackedByteArray).decode_s16(m[1])

	func dset(i: int, v: int) -> void:
		var m = DATA_MAP[i]
		if m[2] == 0:
			set(m[0], v)
		elif m[2] == 1:
			aset(m[0], m[1], v)
		else:
			var b: PackedByteArray = get(m[0])
			b.encode_s16(m[1], KysRecords.s16(v))
			set(m[0], b)

	## 数组字段写入（按字段类型截断）
	func aset(field: StringName, i: int, v: int) -> void:
		var a: PackedInt32Array = get(field)
		a[i] = KysRecords.s16(v)
		set(field, a)

	func deserialize(b: PackedByteArray, o: int) -> void:
		ListNum = b.decode_s16(o)
		o += 2
		HeadNum = b.decode_s16(o)
		o += 2
		IncLife = b.decode_s16(o)
		o += 2
		UnUse = b.decode_s16(o)
		o += 2
		Name = b.slice(o, o + 10)
		o += 10
		Nick = b.slice(o, o + 10)
		o += 10
		Sexual = b.decode_s16(o)
		o += 2
		Level = b.decode_s16(o)
		o += 2
		Exp = b.decode_u16(o)
		o += 2
		CurrentHP = b.decode_s16(o)
		o += 2
		MaxHP = b.decode_s16(o)
		o += 2
		Hurt = b.decode_s16(o)
		o += 2
		Poison = b.decode_s16(o)
		o += 2
		PhyPower = b.decode_s16(o)
		o += 2
		ExpForItem = b.decode_u16(o)
		o += 2
		for i in 2:
			Equip[i] = b.decode_s16(o + i * 2)
		o += 4
		for i in 5:
			AmiFrameNum[i] = b.decode_s16(o + i * 2)
		o += 10
		for i in 5:
			AmiDelay[i] = b.decode_s16(o + i * 2)
		o += 10
		for i in 5:
			SoundDealy[i] = b.decode_s16(o + i * 2)
		o += 10
		MPType = b.decode_s16(o)
		o += 2
		CurrentMP = b.decode_s16(o)
		o += 2
		MaxMP = b.decode_s16(o)
		o += 2
		Attack = b.decode_s16(o)
		o += 2
		Speed = b.decode_s16(o)
		o += 2
		Defence = b.decode_s16(o)
		o += 2
		Medcine = b.decode_s16(o)
		o += 2
		UsePoi = b.decode_s16(o)
		o += 2
		MedPoi = b.decode_s16(o)
		o += 2
		DefPoi = b.decode_s16(o)
		o += 2
		Fist = b.decode_s16(o)
		o += 2
		Sword = b.decode_s16(o)
		o += 2
		Knife = b.decode_s16(o)
		o += 2
		Unusual = b.decode_s16(o)
		o += 2
		HidWeapon = b.decode_s16(o)
		o += 2
		Knowledge = b.decode_s16(o)
		o += 2
		Ethics = b.decode_s16(o)
		o += 2
		AttPoi = b.decode_s16(o)
		o += 2
		AttTwice = b.decode_s16(o)
		o += 2
		Repute = b.decode_s16(o)
		o += 2
		Aptitude = b.decode_s16(o)
		o += 2
		PracticeBook = b.decode_s16(o)
		o += 2
		ExpForBook = b.decode_u16(o)
		o += 2
		for i in 10:
			Magic[i] = b.decode_s16(o + i * 2)
		o += 20
		for i in 10:
			MagLevel[i] = b.decode_s16(o + i * 2)
		o += 20
		for i in 4:
			TakingItem[i] = b.decode_s16(o + i * 2)
		o += 8
		for i in 4:
			TakingItemAmount[i] = b.decode_s16(o + i * 2)
		o += 8

	func serialize(b: PackedByteArray, o: int) -> void:
		b.encode_s16(o, KysRecords.s16(ListNum))
		o += 2
		b.encode_s16(o, KysRecords.s16(HeadNum))
		o += 2
		b.encode_s16(o, KysRecords.s16(IncLife))
		o += 2
		b.encode_s16(o, KysRecords.s16(UnUse))
		o += 2
		for i in 10:
			b[o + i] = Name[i]
		o += 10
		for i in 10:
			b[o + i] = Nick[i]
		o += 10
		b.encode_s16(o, KysRecords.s16(Sexual))
		o += 2
		b.encode_s16(o, KysRecords.s16(Level))
		o += 2
		b.encode_s16(o, KysRecords.s16(Exp))
		o += 2
		b.encode_s16(o, KysRecords.s16(CurrentHP))
		o += 2
		b.encode_s16(o, KysRecords.s16(MaxHP))
		o += 2
		b.encode_s16(o, KysRecords.s16(Hurt))
		o += 2
		b.encode_s16(o, KysRecords.s16(Poison))
		o += 2
		b.encode_s16(o, KysRecords.s16(PhyPower))
		o += 2
		b.encode_s16(o, KysRecords.s16(ExpForItem))
		o += 2
		for i in 2:
			b.encode_s16(o + i * 2, KysRecords.s16(Equip[i]))
		o += 4
		for i in 5:
			b.encode_s16(o + i * 2, KysRecords.s16(AmiFrameNum[i]))
		o += 10
		for i in 5:
			b.encode_s16(o + i * 2, KysRecords.s16(AmiDelay[i]))
		o += 10
		for i in 5:
			b.encode_s16(o + i * 2, KysRecords.s16(SoundDealy[i]))
		o += 10
		b.encode_s16(o, KysRecords.s16(MPType))
		o += 2
		b.encode_s16(o, KysRecords.s16(CurrentMP))
		o += 2
		b.encode_s16(o, KysRecords.s16(MaxMP))
		o += 2
		b.encode_s16(o, KysRecords.s16(Attack))
		o += 2
		b.encode_s16(o, KysRecords.s16(Speed))
		o += 2
		b.encode_s16(o, KysRecords.s16(Defence))
		o += 2
		b.encode_s16(o, KysRecords.s16(Medcine))
		o += 2
		b.encode_s16(o, KysRecords.s16(UsePoi))
		o += 2
		b.encode_s16(o, KysRecords.s16(MedPoi))
		o += 2
		b.encode_s16(o, KysRecords.s16(DefPoi))
		o += 2
		b.encode_s16(o, KysRecords.s16(Fist))
		o += 2
		b.encode_s16(o, KysRecords.s16(Sword))
		o += 2
		b.encode_s16(o, KysRecords.s16(Knife))
		o += 2
		b.encode_s16(o, KysRecords.s16(Unusual))
		o += 2
		b.encode_s16(o, KysRecords.s16(HidWeapon))
		o += 2
		b.encode_s16(o, KysRecords.s16(Knowledge))
		o += 2
		b.encode_s16(o, KysRecords.s16(Ethics))
		o += 2
		b.encode_s16(o, KysRecords.s16(AttPoi))
		o += 2
		b.encode_s16(o, KysRecords.s16(AttTwice))
		o += 2
		b.encode_s16(o, KysRecords.s16(Repute))
		o += 2
		b.encode_s16(o, KysRecords.s16(Aptitude))
		o += 2
		b.encode_s16(o, KysRecords.s16(PracticeBook))
		o += 2
		b.encode_s16(o, KysRecords.s16(ExpForBook))
		o += 2
		for i in 10:
			b.encode_s16(o + i * 2, KysRecords.s16(Magic[i]))
		o += 20
		for i in 10:
			b.encode_s16(o + i * 2, KysRecords.s16(MagLevel[i]))
		o += 20
		for i in 4:
			b.encode_s16(o + i * 2, KysRecords.s16(TakingItem[i]))
		o += 8
		for i in 4:
			b.encode_s16(o + i * 2, KysRecords.s16(TakingItemAmount[i]))
		o += 8


## TItem：190 字节
class Item:
	extends RefCounted
	const SIZE := 190
	const FIELDS := [["ListNum", "smallint", 1], ["Name", "ansichar", 20], ["Name1", "ansichar", 20], ["Introduction", "ansichar", 30], ["Magic", "smallint", 1], ["AmiNum", "smallint", 1], ["User", "smallint", 1], ["EquipType", "smallint", 1], ["ShowIntro", "smallint", 1], ["ItemType", "smallint", 1], ["UnKnow5", "smallint", 1], ["UnKnow6", "smallint", 1], ["UnKnow7", "smallint", 1], ["AddCurrentHP", "smallint", 1], ["AddMaxHP", "smallint", 1], ["AddPoi", "smallint", 1], ["AddPhyPower", "smallint", 1], ["ChangeMPType", "smallint", 1], ["AddCurrentMP", "smallint", 1], ["AddMaxMP", "smallint", 1], ["AddAttack", "smallint", 1], ["AddSpeed", "smallint", 1], ["AddDefence", "smallint", 1], ["AddMedcine", "smallint", 1], ["AddUsePoi", "smallint", 1], ["AddMedPoi", "smallint", 1], ["AddDefPoi", "smallint", 1], ["AddFist", "smallint", 1], ["AddSword", "smallint", 1], ["AddKnife", "smallint", 1], ["AddUnusual", "smallint", 1], ["AddHidWeapon", "smallint", 1], ["AddKnowledge", "smallint", 1], ["AddEthics", "smallint", 1], ["AddAttTwice", "smallint", 1], ["AddAttPoi", "smallint", 1], ["OnlyPracRole", "smallint", 1], ["NeedMPType", "smallint", 1], ["NeedMP", "smallint", 1], ["NeedAttack", "smallint", 1], ["NeedSpeed", "smallint", 1], ["NeedUsePoi", "smallint", 1], ["NeedMedcine", "smallint", 1], ["NeedMedPoi", "smallint", 1], ["NeedFist", "smallint", 1], ["NeedSword", "smallint", 1], ["NeedKnife", "smallint", 1], ["NeedUnusual", "smallint", 1], ["NeedHidWeapon", "smallint", 1], ["NeedAptitude", "smallint", 1], ["NeedExp", "smallint", 1], ["NeedExpForItem", "smallint", 1], ["NeedMaterial", "smallint", 1], ["GetItem", "smallint", 5], ["NeedMatAmount", "smallint", 5]]
	var ListNum: int = 0:
		set(v): ListNum = KysRecords.s16(v)
	var Name := PackedByteArray()
	var Name1 := PackedByteArray()
	var Introduction := PackedByteArray()
	var Magic: int = 0:
		set(v): Magic = KysRecords.s16(v)
	var AmiNum: int = 0:
		set(v): AmiNum = KysRecords.s16(v)
	var User: int = 0:
		set(v): User = KysRecords.s16(v)
	var EquipType: int = 0:
		set(v): EquipType = KysRecords.s16(v)
	var ShowIntro: int = 0:
		set(v): ShowIntro = KysRecords.s16(v)
	var ItemType: int = 0:
		set(v): ItemType = KysRecords.s16(v)
	var UnKnow5: int = 0:
		set(v): UnKnow5 = KysRecords.s16(v)
	var UnKnow6: int = 0:
		set(v): UnKnow6 = KysRecords.s16(v)
	var UnKnow7: int = 0:
		set(v): UnKnow7 = KysRecords.s16(v)
	var AddCurrentHP: int = 0:
		set(v): AddCurrentHP = KysRecords.s16(v)
	var AddMaxHP: int = 0:
		set(v): AddMaxHP = KysRecords.s16(v)
	var AddPoi: int = 0:
		set(v): AddPoi = KysRecords.s16(v)
	var AddPhyPower: int = 0:
		set(v): AddPhyPower = KysRecords.s16(v)
	var ChangeMPType: int = 0:
		set(v): ChangeMPType = KysRecords.s16(v)
	var AddCurrentMP: int = 0:
		set(v): AddCurrentMP = KysRecords.s16(v)
	var AddMaxMP: int = 0:
		set(v): AddMaxMP = KysRecords.s16(v)
	var AddAttack: int = 0:
		set(v): AddAttack = KysRecords.s16(v)
	var AddSpeed: int = 0:
		set(v): AddSpeed = KysRecords.s16(v)
	var AddDefence: int = 0:
		set(v): AddDefence = KysRecords.s16(v)
	var AddMedcine: int = 0:
		set(v): AddMedcine = KysRecords.s16(v)
	var AddUsePoi: int = 0:
		set(v): AddUsePoi = KysRecords.s16(v)
	var AddMedPoi: int = 0:
		set(v): AddMedPoi = KysRecords.s16(v)
	var AddDefPoi: int = 0:
		set(v): AddDefPoi = KysRecords.s16(v)
	var AddFist: int = 0:
		set(v): AddFist = KysRecords.s16(v)
	var AddSword: int = 0:
		set(v): AddSword = KysRecords.s16(v)
	var AddKnife: int = 0:
		set(v): AddKnife = KysRecords.s16(v)
	var AddUnusual: int = 0:
		set(v): AddUnusual = KysRecords.s16(v)
	var AddHidWeapon: int = 0:
		set(v): AddHidWeapon = KysRecords.s16(v)
	var AddKnowledge: int = 0:
		set(v): AddKnowledge = KysRecords.s16(v)
	var AddEthics: int = 0:
		set(v): AddEthics = KysRecords.s16(v)
	var AddAttTwice: int = 0:
		set(v): AddAttTwice = KysRecords.s16(v)
	var AddAttPoi: int = 0:
		set(v): AddAttPoi = KysRecords.s16(v)
	var OnlyPracRole: int = 0:
		set(v): OnlyPracRole = KysRecords.s16(v)
	var NeedMPType: int = 0:
		set(v): NeedMPType = KysRecords.s16(v)
	var NeedMP: int = 0:
		set(v): NeedMP = KysRecords.s16(v)
	var NeedAttack: int = 0:
		set(v): NeedAttack = KysRecords.s16(v)
	var NeedSpeed: int = 0:
		set(v): NeedSpeed = KysRecords.s16(v)
	var NeedUsePoi: int = 0:
		set(v): NeedUsePoi = KysRecords.s16(v)
	var NeedMedcine: int = 0:
		set(v): NeedMedcine = KysRecords.s16(v)
	var NeedMedPoi: int = 0:
		set(v): NeedMedPoi = KysRecords.s16(v)
	var NeedFist: int = 0:
		set(v): NeedFist = KysRecords.s16(v)
	var NeedSword: int = 0:
		set(v): NeedSword = KysRecords.s16(v)
	var NeedKnife: int = 0:
		set(v): NeedKnife = KysRecords.s16(v)
	var NeedUnusual: int = 0:
		set(v): NeedUnusual = KysRecords.s16(v)
	var NeedHidWeapon: int = 0:
		set(v): NeedHidWeapon = KysRecords.s16(v)
	var NeedAptitude: int = 0:
		set(v): NeedAptitude = KysRecords.s16(v)
	var NeedExp: int = 0:
		set(v): NeedExp = KysRecords.s16(v)
	var NeedExpForItem: int = 0:
		set(v): NeedExpForItem = KysRecords.s16(v)
	var NeedMaterial: int = 0:
		set(v): NeedMaterial = KysRecords.s16(v)
	var GetItem := PackedInt32Array()
	var NeedMatAmount := PackedInt32Array()

	func _init() -> void:
		Name.resize(20)
		Name1.resize(20)
		Introduction.resize(30)
		GetItem.resize(5)
		NeedMatAmount.resize(5)
		pass

	const DATA_MAP := [["ListNum", -1, 0], ["Name", 0, 2], ["Name", 2, 2], ["Name", 4, 2], ["Name", 6, 2], ["Name", 8, 2], ["Name", 10, 2], ["Name", 12, 2], ["Name", 14, 2], ["Name", 16, 2], ["Name", 18, 2], ["Name1", 0, 2], ["Name1", 2, 2], ["Name1", 4, 2], ["Name1", 6, 2], ["Name1", 8, 2], ["Name1", 10, 2], ["Name1", 12, 2], ["Name1", 14, 2], ["Name1", 16, 2], ["Name1", 18, 2], ["Introduction", 0, 2], ["Introduction", 2, 2], ["Introduction", 4, 2], ["Introduction", 6, 2], ["Introduction", 8, 2], ["Introduction", 10, 2], ["Introduction", 12, 2], ["Introduction", 14, 2], ["Introduction", 16, 2], ["Introduction", 18, 2], ["Introduction", 20, 2], ["Introduction", 22, 2], ["Introduction", 24, 2], ["Introduction", 26, 2], ["Introduction", 28, 2], ["Magic", -1, 0], ["AmiNum", -1, 0], ["User", -1, 0], ["EquipType", -1, 0], ["ShowIntro", -1, 0], ["ItemType", -1, 0], ["UnKnow5", -1, 0], ["UnKnow6", -1, 0], ["UnKnow7", -1, 0], ["AddCurrentHP", -1, 0], ["AddMaxHP", -1, 0], ["AddPoi", -1, 0], ["AddPhyPower", -1, 0], ["ChangeMPType", -1, 0], ["AddCurrentMP", -1, 0], ["AddMaxMP", -1, 0], ["AddAttack", -1, 0], ["AddSpeed", -1, 0], ["AddDefence", -1, 0], ["AddMedcine", -1, 0], ["AddUsePoi", -1, 0], ["AddMedPoi", -1, 0], ["AddDefPoi", -1, 0], ["AddFist", -1, 0], ["AddSword", -1, 0], ["AddKnife", -1, 0], ["AddUnusual", -1, 0], ["AddHidWeapon", -1, 0], ["AddKnowledge", -1, 0], ["AddEthics", -1, 0], ["AddAttTwice", -1, 0], ["AddAttPoi", -1, 0], ["OnlyPracRole", -1, 0], ["NeedMPType", -1, 0], ["NeedMP", -1, 0], ["NeedAttack", -1, 0], ["NeedSpeed", -1, 0], ["NeedUsePoi", -1, 0], ["NeedMedcine", -1, 0], ["NeedMedPoi", -1, 0], ["NeedFist", -1, 0], ["NeedSword", -1, 0], ["NeedKnife", -1, 0], ["NeedUnusual", -1, 0], ["NeedHidWeapon", -1, 0], ["NeedAptitude", -1, 0], ["NeedExp", -1, 0], ["NeedExpForItem", -1, 0], ["NeedMaterial", -1, 0], ["GetItem", 0, 1], ["GetItem", 1, 1], ["GetItem", 2, 1], ["GetItem", 3, 1], ["GetItem", 4, 1], ["NeedMatAmount", 0, 1], ["NeedMatAmount", 1, 1], ["NeedMatAmount", 2, 1], ["NeedMatAmount", 3, 1], ["NeedMatAmount", 4, 1]]

	## Data[i]：按第 i 个 16 位字读（一律按有符号 16 位，与 Pascal 的 Data: array of smallint 一致）
	func dget(i: int) -> int:
		var m = DATA_MAP[i]
		if m[2] == 0:
			return KysRecords.s16(get(m[0]))
		if m[2] == 1:
			return (get(m[0]) as PackedInt32Array)[m[1]]
		return (get(m[0]) as PackedByteArray).decode_s16(m[1])

	func dset(i: int, v: int) -> void:
		var m = DATA_MAP[i]
		if m[2] == 0:
			set(m[0], v)
		elif m[2] == 1:
			aset(m[0], m[1], v)
		else:
			var b: PackedByteArray = get(m[0])
			b.encode_s16(m[1], KysRecords.s16(v))
			set(m[0], b)

	## 数组字段写入（按字段类型截断）
	func aset(field: StringName, i: int, v: int) -> void:
		var a: PackedInt32Array = get(field)
		a[i] = KysRecords.s16(v)
		set(field, a)

	func deserialize(b: PackedByteArray, o: int) -> void:
		ListNum = b.decode_s16(o)
		o += 2
		Name = b.slice(o, o + 20)
		o += 20
		Name1 = b.slice(o, o + 20)
		o += 20
		Introduction = b.slice(o, o + 30)
		o += 30
		Magic = b.decode_s16(o)
		o += 2
		AmiNum = b.decode_s16(o)
		o += 2
		User = b.decode_s16(o)
		o += 2
		EquipType = b.decode_s16(o)
		o += 2
		ShowIntro = b.decode_s16(o)
		o += 2
		ItemType = b.decode_s16(o)
		o += 2
		UnKnow5 = b.decode_s16(o)
		o += 2
		UnKnow6 = b.decode_s16(o)
		o += 2
		UnKnow7 = b.decode_s16(o)
		o += 2
		AddCurrentHP = b.decode_s16(o)
		o += 2
		AddMaxHP = b.decode_s16(o)
		o += 2
		AddPoi = b.decode_s16(o)
		o += 2
		AddPhyPower = b.decode_s16(o)
		o += 2
		ChangeMPType = b.decode_s16(o)
		o += 2
		AddCurrentMP = b.decode_s16(o)
		o += 2
		AddMaxMP = b.decode_s16(o)
		o += 2
		AddAttack = b.decode_s16(o)
		o += 2
		AddSpeed = b.decode_s16(o)
		o += 2
		AddDefence = b.decode_s16(o)
		o += 2
		AddMedcine = b.decode_s16(o)
		o += 2
		AddUsePoi = b.decode_s16(o)
		o += 2
		AddMedPoi = b.decode_s16(o)
		o += 2
		AddDefPoi = b.decode_s16(o)
		o += 2
		AddFist = b.decode_s16(o)
		o += 2
		AddSword = b.decode_s16(o)
		o += 2
		AddKnife = b.decode_s16(o)
		o += 2
		AddUnusual = b.decode_s16(o)
		o += 2
		AddHidWeapon = b.decode_s16(o)
		o += 2
		AddKnowledge = b.decode_s16(o)
		o += 2
		AddEthics = b.decode_s16(o)
		o += 2
		AddAttTwice = b.decode_s16(o)
		o += 2
		AddAttPoi = b.decode_s16(o)
		o += 2
		OnlyPracRole = b.decode_s16(o)
		o += 2
		NeedMPType = b.decode_s16(o)
		o += 2
		NeedMP = b.decode_s16(o)
		o += 2
		NeedAttack = b.decode_s16(o)
		o += 2
		NeedSpeed = b.decode_s16(o)
		o += 2
		NeedUsePoi = b.decode_s16(o)
		o += 2
		NeedMedcine = b.decode_s16(o)
		o += 2
		NeedMedPoi = b.decode_s16(o)
		o += 2
		NeedFist = b.decode_s16(o)
		o += 2
		NeedSword = b.decode_s16(o)
		o += 2
		NeedKnife = b.decode_s16(o)
		o += 2
		NeedUnusual = b.decode_s16(o)
		o += 2
		NeedHidWeapon = b.decode_s16(o)
		o += 2
		NeedAptitude = b.decode_s16(o)
		o += 2
		NeedExp = b.decode_s16(o)
		o += 2
		NeedExpForItem = b.decode_s16(o)
		o += 2
		NeedMaterial = b.decode_s16(o)
		o += 2
		for i in 5:
			GetItem[i] = b.decode_s16(o + i * 2)
		o += 10
		for i in 5:
			NeedMatAmount[i] = b.decode_s16(o + i * 2)
		o += 10

	func serialize(b: PackedByteArray, o: int) -> void:
		b.encode_s16(o, KysRecords.s16(ListNum))
		o += 2
		for i in 20:
			b[o + i] = Name[i]
		o += 20
		for i in 20:
			b[o + i] = Name1[i]
		o += 20
		for i in 30:
			b[o + i] = Introduction[i]
		o += 30
		b.encode_s16(o, KysRecords.s16(Magic))
		o += 2
		b.encode_s16(o, KysRecords.s16(AmiNum))
		o += 2
		b.encode_s16(o, KysRecords.s16(User))
		o += 2
		b.encode_s16(o, KysRecords.s16(EquipType))
		o += 2
		b.encode_s16(o, KysRecords.s16(ShowIntro))
		o += 2
		b.encode_s16(o, KysRecords.s16(ItemType))
		o += 2
		b.encode_s16(o, KysRecords.s16(UnKnow5))
		o += 2
		b.encode_s16(o, KysRecords.s16(UnKnow6))
		o += 2
		b.encode_s16(o, KysRecords.s16(UnKnow7))
		o += 2
		b.encode_s16(o, KysRecords.s16(AddCurrentHP))
		o += 2
		b.encode_s16(o, KysRecords.s16(AddMaxHP))
		o += 2
		b.encode_s16(o, KysRecords.s16(AddPoi))
		o += 2
		b.encode_s16(o, KysRecords.s16(AddPhyPower))
		o += 2
		b.encode_s16(o, KysRecords.s16(ChangeMPType))
		o += 2
		b.encode_s16(o, KysRecords.s16(AddCurrentMP))
		o += 2
		b.encode_s16(o, KysRecords.s16(AddMaxMP))
		o += 2
		b.encode_s16(o, KysRecords.s16(AddAttack))
		o += 2
		b.encode_s16(o, KysRecords.s16(AddSpeed))
		o += 2
		b.encode_s16(o, KysRecords.s16(AddDefence))
		o += 2
		b.encode_s16(o, KysRecords.s16(AddMedcine))
		o += 2
		b.encode_s16(o, KysRecords.s16(AddUsePoi))
		o += 2
		b.encode_s16(o, KysRecords.s16(AddMedPoi))
		o += 2
		b.encode_s16(o, KysRecords.s16(AddDefPoi))
		o += 2
		b.encode_s16(o, KysRecords.s16(AddFist))
		o += 2
		b.encode_s16(o, KysRecords.s16(AddSword))
		o += 2
		b.encode_s16(o, KysRecords.s16(AddKnife))
		o += 2
		b.encode_s16(o, KysRecords.s16(AddUnusual))
		o += 2
		b.encode_s16(o, KysRecords.s16(AddHidWeapon))
		o += 2
		b.encode_s16(o, KysRecords.s16(AddKnowledge))
		o += 2
		b.encode_s16(o, KysRecords.s16(AddEthics))
		o += 2
		b.encode_s16(o, KysRecords.s16(AddAttTwice))
		o += 2
		b.encode_s16(o, KysRecords.s16(AddAttPoi))
		o += 2
		b.encode_s16(o, KysRecords.s16(OnlyPracRole))
		o += 2
		b.encode_s16(o, KysRecords.s16(NeedMPType))
		o += 2
		b.encode_s16(o, KysRecords.s16(NeedMP))
		o += 2
		b.encode_s16(o, KysRecords.s16(NeedAttack))
		o += 2
		b.encode_s16(o, KysRecords.s16(NeedSpeed))
		o += 2
		b.encode_s16(o, KysRecords.s16(NeedUsePoi))
		o += 2
		b.encode_s16(o, KysRecords.s16(NeedMedcine))
		o += 2
		b.encode_s16(o, KysRecords.s16(NeedMedPoi))
		o += 2
		b.encode_s16(o, KysRecords.s16(NeedFist))
		o += 2
		b.encode_s16(o, KysRecords.s16(NeedSword))
		o += 2
		b.encode_s16(o, KysRecords.s16(NeedKnife))
		o += 2
		b.encode_s16(o, KysRecords.s16(NeedUnusual))
		o += 2
		b.encode_s16(o, KysRecords.s16(NeedHidWeapon))
		o += 2
		b.encode_s16(o, KysRecords.s16(NeedAptitude))
		o += 2
		b.encode_s16(o, KysRecords.s16(NeedExp))
		o += 2
		b.encode_s16(o, KysRecords.s16(NeedExpForItem))
		o += 2
		b.encode_s16(o, KysRecords.s16(NeedMaterial))
		o += 2
		for i in 5:
			b.encode_s16(o + i * 2, KysRecords.s16(GetItem[i]))
		o += 10
		for i in 5:
			b.encode_s16(o + i * 2, KysRecords.s16(NeedMatAmount[i]))
		o += 10


## TScene：52 字节
class Scene:
	extends RefCounted
	const SIZE := 52
	const FIELDS := [["ListNum", "smallint", 1], ["Name", "ansichar", 10], ["ExitMusic", "smallint", 1], ["EntranceMusic", "smallint", 1], ["JumpScene", "smallint", 1], ["EnCondition", "smallint", 1], ["MainEntranceY1", "smallint", 1], ["MainEntranceX1", "smallint", 1], ["MainEntranceY2", "smallint", 1], ["MainEntranceX2", "smallint", 1], ["EntranceY", "smallint", 1], ["EntranceX", "smallint", 1], ["ExitY", "smallint", 3], ["ExitX", "smallint", 3], ["JumpY1", "smallint", 1], ["JumpX1", "smallint", 1], ["JumpY2", "smallint", 1], ["JumpX2", "smallint", 1]]
	var ListNum: int = 0:
		set(v): ListNum = KysRecords.s16(v)
	var Name := PackedByteArray()
	var ExitMusic: int = 0:
		set(v): ExitMusic = KysRecords.s16(v)
	var EntranceMusic: int = 0:
		set(v): EntranceMusic = KysRecords.s16(v)
	var JumpScene: int = 0:
		set(v): JumpScene = KysRecords.s16(v)
	var EnCondition: int = 0:
		set(v): EnCondition = KysRecords.s16(v)
	var MainEntranceY1: int = 0:
		set(v): MainEntranceY1 = KysRecords.s16(v)
	var MainEntranceX1: int = 0:
		set(v): MainEntranceX1 = KysRecords.s16(v)
	var MainEntranceY2: int = 0:
		set(v): MainEntranceY2 = KysRecords.s16(v)
	var MainEntranceX2: int = 0:
		set(v): MainEntranceX2 = KysRecords.s16(v)
	var EntranceY: int = 0:
		set(v): EntranceY = KysRecords.s16(v)
	var EntranceX: int = 0:
		set(v): EntranceX = KysRecords.s16(v)
	var ExitY := PackedInt32Array()
	var ExitX := PackedInt32Array()
	var JumpY1: int = 0:
		set(v): JumpY1 = KysRecords.s16(v)
	var JumpX1: int = 0:
		set(v): JumpX1 = KysRecords.s16(v)
	var JumpY2: int = 0:
		set(v): JumpY2 = KysRecords.s16(v)
	var JumpX2: int = 0:
		set(v): JumpX2 = KysRecords.s16(v)

	func _init() -> void:
		Name.resize(10)
		ExitY.resize(3)
		ExitX.resize(3)
		pass

	const DATA_MAP := [["ListNum", -1, 0], ["Name", 0, 2], ["Name", 2, 2], ["Name", 4, 2], ["Name", 6, 2], ["Name", 8, 2], ["ExitMusic", -1, 0], ["EntranceMusic", -1, 0], ["JumpScene", -1, 0], ["EnCondition", -1, 0], ["MainEntranceY1", -1, 0], ["MainEntranceX1", -1, 0], ["MainEntranceY2", -1, 0], ["MainEntranceX2", -1, 0], ["EntranceY", -1, 0], ["EntranceX", -1, 0], ["ExitY", 0, 1], ["ExitY", 1, 1], ["ExitY", 2, 1], ["ExitX", 0, 1], ["ExitX", 1, 1], ["ExitX", 2, 1], ["JumpY1", -1, 0], ["JumpX1", -1, 0], ["JumpY2", -1, 0], ["JumpX2", -1, 0]]

	## Data[i]：按第 i 个 16 位字读（一律按有符号 16 位，与 Pascal 的 Data: array of smallint 一致）
	func dget(i: int) -> int:
		var m = DATA_MAP[i]
		if m[2] == 0:
			return KysRecords.s16(get(m[0]))
		if m[2] == 1:
			return (get(m[0]) as PackedInt32Array)[m[1]]
		return (get(m[0]) as PackedByteArray).decode_s16(m[1])

	func dset(i: int, v: int) -> void:
		var m = DATA_MAP[i]
		if m[2] == 0:
			set(m[0], v)
		elif m[2] == 1:
			aset(m[0], m[1], v)
		else:
			var b: PackedByteArray = get(m[0])
			b.encode_s16(m[1], KysRecords.s16(v))
			set(m[0], b)

	## 数组字段写入（按字段类型截断）
	func aset(field: StringName, i: int, v: int) -> void:
		var a: PackedInt32Array = get(field)
		a[i] = KysRecords.s16(v)
		set(field, a)

	func deserialize(b: PackedByteArray, o: int) -> void:
		ListNum = b.decode_s16(o)
		o += 2
		Name = b.slice(o, o + 10)
		o += 10
		ExitMusic = b.decode_s16(o)
		o += 2
		EntranceMusic = b.decode_s16(o)
		o += 2
		JumpScene = b.decode_s16(o)
		o += 2
		EnCondition = b.decode_s16(o)
		o += 2
		MainEntranceY1 = b.decode_s16(o)
		o += 2
		MainEntranceX1 = b.decode_s16(o)
		o += 2
		MainEntranceY2 = b.decode_s16(o)
		o += 2
		MainEntranceX2 = b.decode_s16(o)
		o += 2
		EntranceY = b.decode_s16(o)
		o += 2
		EntranceX = b.decode_s16(o)
		o += 2
		for i in 3:
			ExitY[i] = b.decode_s16(o + i * 2)
		o += 6
		for i in 3:
			ExitX[i] = b.decode_s16(o + i * 2)
		o += 6
		JumpY1 = b.decode_s16(o)
		o += 2
		JumpX1 = b.decode_s16(o)
		o += 2
		JumpY2 = b.decode_s16(o)
		o += 2
		JumpX2 = b.decode_s16(o)
		o += 2

	func serialize(b: PackedByteArray, o: int) -> void:
		b.encode_s16(o, KysRecords.s16(ListNum))
		o += 2
		for i in 10:
			b[o + i] = Name[i]
		o += 10
		b.encode_s16(o, KysRecords.s16(ExitMusic))
		o += 2
		b.encode_s16(o, KysRecords.s16(EntranceMusic))
		o += 2
		b.encode_s16(o, KysRecords.s16(JumpScene))
		o += 2
		b.encode_s16(o, KysRecords.s16(EnCondition))
		o += 2
		b.encode_s16(o, KysRecords.s16(MainEntranceY1))
		o += 2
		b.encode_s16(o, KysRecords.s16(MainEntranceX1))
		o += 2
		b.encode_s16(o, KysRecords.s16(MainEntranceY2))
		o += 2
		b.encode_s16(o, KysRecords.s16(MainEntranceX2))
		o += 2
		b.encode_s16(o, KysRecords.s16(EntranceY))
		o += 2
		b.encode_s16(o, KysRecords.s16(EntranceX))
		o += 2
		for i in 3:
			b.encode_s16(o + i * 2, KysRecords.s16(ExitY[i]))
		o += 6
		for i in 3:
			b.encode_s16(o + i * 2, KysRecords.s16(ExitX[i]))
		o += 6
		b.encode_s16(o, KysRecords.s16(JumpY1))
		o += 2
		b.encode_s16(o, KysRecords.s16(JumpX1))
		o += 2
		b.encode_s16(o, KysRecords.s16(JumpY2))
		o += 2
		b.encode_s16(o, KysRecords.s16(JumpX2))
		o += 2


## TMagic：136 字节
class Magic:
	extends RefCounted
	const SIZE := 136
	const FIELDS := [["ListNum", "smallint", 1], ["Name", "ansichar", 10], ["UnKnow", "smallint", 5], ["SoundNum", "smallint", 1], ["MagicType", "smallint", 1], ["AmiNum", "smallint", 1], ["HurtType", "smallint", 1], ["AttAreaType", "smallint", 1], ["NeedMP", "smallint", 1], ["Poison", "smallint", 1], ["Attack", "smallint", 10], ["MoveDistance", "smallint", 10], ["AttDistance", "smallint", 10], ["AddMP", "smallint", 10], ["HurtMP", "smallint", 10]]
	var ListNum: int = 0:
		set(v): ListNum = KysRecords.s16(v)
	var Name := PackedByteArray()
	var UnKnow := PackedInt32Array()
	var SoundNum: int = 0:
		set(v): SoundNum = KysRecords.s16(v)
	var MagicType: int = 0:
		set(v): MagicType = KysRecords.s16(v)
	var AmiNum: int = 0:
		set(v): AmiNum = KysRecords.s16(v)
	var HurtType: int = 0:
		set(v): HurtType = KysRecords.s16(v)
	var AttAreaType: int = 0:
		set(v): AttAreaType = KysRecords.s16(v)
	var NeedMP: int = 0:
		set(v): NeedMP = KysRecords.s16(v)
	var Poison: int = 0:
		set(v): Poison = KysRecords.s16(v)
	var Attack := PackedInt32Array()
	var MoveDistance := PackedInt32Array()
	var AttDistance := PackedInt32Array()
	var AddMP := PackedInt32Array()
	var HurtMP := PackedInt32Array()

	func _init() -> void:
		Name.resize(10)
		UnKnow.resize(5)
		Attack.resize(10)
		MoveDistance.resize(10)
		AttDistance.resize(10)
		AddMP.resize(10)
		HurtMP.resize(10)
		pass

	const DATA_MAP := [["ListNum", -1, 0], ["Name", 0, 2], ["Name", 2, 2], ["Name", 4, 2], ["Name", 6, 2], ["Name", 8, 2], ["UnKnow", 0, 1], ["UnKnow", 1, 1], ["UnKnow", 2, 1], ["UnKnow", 3, 1], ["UnKnow", 4, 1], ["SoundNum", -1, 0], ["MagicType", -1, 0], ["AmiNum", -1, 0], ["HurtType", -1, 0], ["AttAreaType", -1, 0], ["NeedMP", -1, 0], ["Poison", -1, 0], ["Attack", 0, 1], ["Attack", 1, 1], ["Attack", 2, 1], ["Attack", 3, 1], ["Attack", 4, 1], ["Attack", 5, 1], ["Attack", 6, 1], ["Attack", 7, 1], ["Attack", 8, 1], ["Attack", 9, 1], ["MoveDistance", 0, 1], ["MoveDistance", 1, 1], ["MoveDistance", 2, 1], ["MoveDistance", 3, 1], ["MoveDistance", 4, 1], ["MoveDistance", 5, 1], ["MoveDistance", 6, 1], ["MoveDistance", 7, 1], ["MoveDistance", 8, 1], ["MoveDistance", 9, 1], ["AttDistance", 0, 1], ["AttDistance", 1, 1], ["AttDistance", 2, 1], ["AttDistance", 3, 1], ["AttDistance", 4, 1], ["AttDistance", 5, 1], ["AttDistance", 6, 1], ["AttDistance", 7, 1], ["AttDistance", 8, 1], ["AttDistance", 9, 1], ["AddMP", 0, 1], ["AddMP", 1, 1], ["AddMP", 2, 1], ["AddMP", 3, 1], ["AddMP", 4, 1], ["AddMP", 5, 1], ["AddMP", 6, 1], ["AddMP", 7, 1], ["AddMP", 8, 1], ["AddMP", 9, 1], ["HurtMP", 0, 1], ["HurtMP", 1, 1], ["HurtMP", 2, 1], ["HurtMP", 3, 1], ["HurtMP", 4, 1], ["HurtMP", 5, 1], ["HurtMP", 6, 1], ["HurtMP", 7, 1], ["HurtMP", 8, 1], ["HurtMP", 9, 1]]

	## Data[i]：按第 i 个 16 位字读（一律按有符号 16 位，与 Pascal 的 Data: array of smallint 一致）
	func dget(i: int) -> int:
		var m = DATA_MAP[i]
		if m[2] == 0:
			return KysRecords.s16(get(m[0]))
		if m[2] == 1:
			return (get(m[0]) as PackedInt32Array)[m[1]]
		return (get(m[0]) as PackedByteArray).decode_s16(m[1])

	func dset(i: int, v: int) -> void:
		var m = DATA_MAP[i]
		if m[2] == 0:
			set(m[0], v)
		elif m[2] == 1:
			aset(m[0], m[1], v)
		else:
			var b: PackedByteArray = get(m[0])
			b.encode_s16(m[1], KysRecords.s16(v))
			set(m[0], b)

	## 数组字段写入（按字段类型截断）
	func aset(field: StringName, i: int, v: int) -> void:
		var a: PackedInt32Array = get(field)
		a[i] = KysRecords.s16(v)
		set(field, a)

	func deserialize(b: PackedByteArray, o: int) -> void:
		ListNum = b.decode_s16(o)
		o += 2
		Name = b.slice(o, o + 10)
		o += 10
		for i in 5:
			UnKnow[i] = b.decode_s16(o + i * 2)
		o += 10
		SoundNum = b.decode_s16(o)
		o += 2
		MagicType = b.decode_s16(o)
		o += 2
		AmiNum = b.decode_s16(o)
		o += 2
		HurtType = b.decode_s16(o)
		o += 2
		AttAreaType = b.decode_s16(o)
		o += 2
		NeedMP = b.decode_s16(o)
		o += 2
		Poison = b.decode_s16(o)
		o += 2
		for i in 10:
			Attack[i] = b.decode_s16(o + i * 2)
		o += 20
		for i in 10:
			MoveDistance[i] = b.decode_s16(o + i * 2)
		o += 20
		for i in 10:
			AttDistance[i] = b.decode_s16(o + i * 2)
		o += 20
		for i in 10:
			AddMP[i] = b.decode_s16(o + i * 2)
		o += 20
		for i in 10:
			HurtMP[i] = b.decode_s16(o + i * 2)
		o += 20

	func serialize(b: PackedByteArray, o: int) -> void:
		b.encode_s16(o, KysRecords.s16(ListNum))
		o += 2
		for i in 10:
			b[o + i] = Name[i]
		o += 10
		for i in 5:
			b.encode_s16(o + i * 2, KysRecords.s16(UnKnow[i]))
		o += 10
		b.encode_s16(o, KysRecords.s16(SoundNum))
		o += 2
		b.encode_s16(o, KysRecords.s16(MagicType))
		o += 2
		b.encode_s16(o, KysRecords.s16(AmiNum))
		o += 2
		b.encode_s16(o, KysRecords.s16(HurtType))
		o += 2
		b.encode_s16(o, KysRecords.s16(AttAreaType))
		o += 2
		b.encode_s16(o, KysRecords.s16(NeedMP))
		o += 2
		b.encode_s16(o, KysRecords.s16(Poison))
		o += 2
		for i in 10:
			b.encode_s16(o + i * 2, KysRecords.s16(Attack[i]))
		o += 20
		for i in 10:
			b.encode_s16(o + i * 2, KysRecords.s16(MoveDistance[i]))
		o += 20
		for i in 10:
			b.encode_s16(o + i * 2, KysRecords.s16(AttDistance[i]))
		o += 20
		for i in 10:
			b.encode_s16(o + i * 2, KysRecords.s16(AddMP[i]))
		o += 20
		for i in 10:
			b.encode_s16(o + i * 2, KysRecords.s16(HurtMP[i]))
		o += 20


## TShop：30 字节
class Shop:
	extends RefCounted
	const SIZE := 30
	const FIELDS := [["Item", "smallint", 5], ["Amount", "smallint", 5], ["Price", "smallint", 5]]
	var Item := PackedInt32Array()
	var Amount := PackedInt32Array()
	var Price := PackedInt32Array()

	func _init() -> void:
		Item.resize(5)
		Amount.resize(5)
		Price.resize(5)
		pass

	const DATA_MAP := [["Item", 0, 1], ["Item", 1, 1], ["Item", 2, 1], ["Item", 3, 1], ["Item", 4, 1], ["Amount", 0, 1], ["Amount", 1, 1], ["Amount", 2, 1], ["Amount", 3, 1], ["Amount", 4, 1], ["Price", 0, 1], ["Price", 1, 1], ["Price", 2, 1], ["Price", 3, 1], ["Price", 4, 1]]

	## Data[i]：按第 i 个 16 位字读（一律按有符号 16 位，与 Pascal 的 Data: array of smallint 一致）
	func dget(i: int) -> int:
		var m = DATA_MAP[i]
		if m[2] == 0:
			return KysRecords.s16(get(m[0]))
		if m[2] == 1:
			return (get(m[0]) as PackedInt32Array)[m[1]]
		return (get(m[0]) as PackedByteArray).decode_s16(m[1])

	func dset(i: int, v: int) -> void:
		var m = DATA_MAP[i]
		if m[2] == 0:
			set(m[0], v)
		elif m[2] == 1:
			aset(m[0], m[1], v)
		else:
			var b: PackedByteArray = get(m[0])
			b.encode_s16(m[1], KysRecords.s16(v))
			set(m[0], b)

	## 数组字段写入（按字段类型截断）
	func aset(field: StringName, i: int, v: int) -> void:
		var a: PackedInt32Array = get(field)
		a[i] = KysRecords.s16(v)
		set(field, a)

	func deserialize(b: PackedByteArray, o: int) -> void:
		for i in 5:
			Item[i] = b.decode_s16(o + i * 2)
		o += 10
		for i in 5:
			Amount[i] = b.decode_s16(o + i * 2)
		o += 10
		for i in 5:
			Price[i] = b.decode_s16(o + i * 2)
		o += 10

	func serialize(b: PackedByteArray, o: int) -> void:
		for i in 5:
			b.encode_s16(o + i * 2, KysRecords.s16(Item[i]))
		o += 10
		for i in 5:
			b.encode_s16(o + i * 2, KysRecords.s16(Amount[i]))
		o += 10
		for i in 5:
			b.encode_s16(o + i * 2, KysRecords.s16(Price[i]))
		o += 10


## TWarData：186 字节
class WarData:
	extends RefCounted
	const SIZE := 186
	const FIELDS := [["Warnum", "smallint", 1], ["Name", "ansichar", 10], ["BFieldNum", "smallint", 1], ["ExpGot", "smallint", 1], ["MusicNum", "smallint", 1], ["TeamMate", "smallint", 6], ["AutoTeamMate", "smallint", 6], ["TeamY", "smallint", 6], ["TeamX", "smallint", 6], ["Enemy", "smallint", 20], ["EnemyY", "smallint", 20], ["EnemyX", "smallint", 20]]
	var Warnum: int = 0:
		set(v): Warnum = KysRecords.s16(v)
	var Name := PackedByteArray()
	var BFieldNum: int = 0:
		set(v): BFieldNum = KysRecords.s16(v)
	var ExpGot: int = 0:
		set(v): ExpGot = KysRecords.s16(v)
	var MusicNum: int = 0:
		set(v): MusicNum = KysRecords.s16(v)
	var TeamMate := PackedInt32Array()
	var AutoTeamMate := PackedInt32Array()
	var TeamY := PackedInt32Array()
	var TeamX := PackedInt32Array()
	var Enemy := PackedInt32Array()
	var EnemyY := PackedInt32Array()
	var EnemyX := PackedInt32Array()

	func _init() -> void:
		Name.resize(10)
		TeamMate.resize(6)
		AutoTeamMate.resize(6)
		TeamY.resize(6)
		TeamX.resize(6)
		Enemy.resize(20)
		EnemyY.resize(20)
		EnemyX.resize(20)
		pass

	const DATA_MAP := [["Warnum", -1, 0], ["Name", 0, 2], ["Name", 2, 2], ["Name", 4, 2], ["Name", 6, 2], ["Name", 8, 2], ["BFieldNum", -1, 0], ["ExpGot", -1, 0], ["MusicNum", -1, 0], ["TeamMate", 0, 1], ["TeamMate", 1, 1], ["TeamMate", 2, 1], ["TeamMate", 3, 1], ["TeamMate", 4, 1], ["TeamMate", 5, 1], ["AutoTeamMate", 0, 1], ["AutoTeamMate", 1, 1], ["AutoTeamMate", 2, 1], ["AutoTeamMate", 3, 1], ["AutoTeamMate", 4, 1], ["AutoTeamMate", 5, 1], ["TeamY", 0, 1], ["TeamY", 1, 1], ["TeamY", 2, 1], ["TeamY", 3, 1], ["TeamY", 4, 1], ["TeamY", 5, 1], ["TeamX", 0, 1], ["TeamX", 1, 1], ["TeamX", 2, 1], ["TeamX", 3, 1], ["TeamX", 4, 1], ["TeamX", 5, 1], ["Enemy", 0, 1], ["Enemy", 1, 1], ["Enemy", 2, 1], ["Enemy", 3, 1], ["Enemy", 4, 1], ["Enemy", 5, 1], ["Enemy", 6, 1], ["Enemy", 7, 1], ["Enemy", 8, 1], ["Enemy", 9, 1], ["Enemy", 10, 1], ["Enemy", 11, 1], ["Enemy", 12, 1], ["Enemy", 13, 1], ["Enemy", 14, 1], ["Enemy", 15, 1], ["Enemy", 16, 1], ["Enemy", 17, 1], ["Enemy", 18, 1], ["Enemy", 19, 1], ["EnemyY", 0, 1], ["EnemyY", 1, 1], ["EnemyY", 2, 1], ["EnemyY", 3, 1], ["EnemyY", 4, 1], ["EnemyY", 5, 1], ["EnemyY", 6, 1], ["EnemyY", 7, 1], ["EnemyY", 8, 1], ["EnemyY", 9, 1], ["EnemyY", 10, 1], ["EnemyY", 11, 1], ["EnemyY", 12, 1], ["EnemyY", 13, 1], ["EnemyY", 14, 1], ["EnemyY", 15, 1], ["EnemyY", 16, 1], ["EnemyY", 17, 1], ["EnemyY", 18, 1], ["EnemyY", 19, 1], ["EnemyX", 0, 1], ["EnemyX", 1, 1], ["EnemyX", 2, 1], ["EnemyX", 3, 1], ["EnemyX", 4, 1], ["EnemyX", 5, 1], ["EnemyX", 6, 1], ["EnemyX", 7, 1], ["EnemyX", 8, 1], ["EnemyX", 9, 1], ["EnemyX", 10, 1], ["EnemyX", 11, 1], ["EnemyX", 12, 1], ["EnemyX", 13, 1], ["EnemyX", 14, 1], ["EnemyX", 15, 1], ["EnemyX", 16, 1], ["EnemyX", 17, 1], ["EnemyX", 18, 1], ["EnemyX", 19, 1]]

	## Data[i]：按第 i 个 16 位字读（一律按有符号 16 位，与 Pascal 的 Data: array of smallint 一致）
	func dget(i: int) -> int:
		var m = DATA_MAP[i]
		if m[2] == 0:
			return KysRecords.s16(get(m[0]))
		if m[2] == 1:
			return (get(m[0]) as PackedInt32Array)[m[1]]
		return (get(m[0]) as PackedByteArray).decode_s16(m[1])

	func dset(i: int, v: int) -> void:
		var m = DATA_MAP[i]
		if m[2] == 0:
			set(m[0], v)
		elif m[2] == 1:
			aset(m[0], m[1], v)
		else:
			var b: PackedByteArray = get(m[0])
			b.encode_s16(m[1], KysRecords.s16(v))
			set(m[0], b)

	## 数组字段写入（按字段类型截断）
	func aset(field: StringName, i: int, v: int) -> void:
		var a: PackedInt32Array = get(field)
		a[i] = KysRecords.s16(v)
		set(field, a)

	func deserialize(b: PackedByteArray, o: int) -> void:
		Warnum = b.decode_s16(o)
		o += 2
		Name = b.slice(o, o + 10)
		o += 10
		BFieldNum = b.decode_s16(o)
		o += 2
		ExpGot = b.decode_s16(o)
		o += 2
		MusicNum = b.decode_s16(o)
		o += 2
		for i in 6:
			TeamMate[i] = b.decode_s16(o + i * 2)
		o += 12
		for i in 6:
			AutoTeamMate[i] = b.decode_s16(o + i * 2)
		o += 12
		for i in 6:
			TeamY[i] = b.decode_s16(o + i * 2)
		o += 12
		for i in 6:
			TeamX[i] = b.decode_s16(o + i * 2)
		o += 12
		for i in 20:
			Enemy[i] = b.decode_s16(o + i * 2)
		o += 40
		for i in 20:
			EnemyY[i] = b.decode_s16(o + i * 2)
		o += 40
		for i in 20:
			EnemyX[i] = b.decode_s16(o + i * 2)
		o += 40

	func serialize(b: PackedByteArray, o: int) -> void:
		b.encode_s16(o, KysRecords.s16(Warnum))
		o += 2
		for i in 10:
			b[o + i] = Name[i]
		o += 10
		b.encode_s16(o, KysRecords.s16(BFieldNum))
		o += 2
		b.encode_s16(o, KysRecords.s16(ExpGot))
		o += 2
		b.encode_s16(o, KysRecords.s16(MusicNum))
		o += 2
		for i in 6:
			b.encode_s16(o + i * 2, KysRecords.s16(TeamMate[i]))
		o += 12
		for i in 6:
			b.encode_s16(o + i * 2, KysRecords.s16(AutoTeamMate[i]))
		o += 12
		for i in 6:
			b.encode_s16(o + i * 2, KysRecords.s16(TeamY[i]))
		o += 12
		for i in 6:
			b.encode_s16(o + i * 2, KysRecords.s16(TeamX[i]))
		o += 12
		for i in 20:
			b.encode_s16(o + i * 2, KysRecords.s16(Enemy[i]))
		o += 40
		for i in 20:
			b.encode_s16(o + i * 2, KysRecords.s16(EnemyY[i]))
		o += 40
		for i in 20:
			b.encode_s16(o + i * 2, KysRecords.s16(EnemyX[i]))
		o += 40


