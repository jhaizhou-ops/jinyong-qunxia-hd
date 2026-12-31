## 随机数：与 kys-pascal（Free Pascal RTL）的 random() 逐值一致。
## FPC：RandSeed 初始化标准 MT19937（init_genrand），random(l) = (genrand_u32 * l) shr 32；random(0) 也消耗一个数。
## jhz 定「随机数怎么方便怎么来」：取与真值程序一致的这一种，便于逐值对拍；游戏运行时以真随机种子初始化即可。
class_name KysRand
extends RefCounted

const MASK32 := 0xFFFFFFFF
static var mt := PackedInt64Array()
static var idx := 624
static var count := 0  ## 调用次数（对拍定位用）


static func srand(seed: int) -> void:
	mt.resize(624)
	mt[0] = seed & MASK32
	for i in range(1, 624):
		var prev: int = mt[i - 1]
		mt[i] = (1812433253 * (prev ^ (prev >> 30)) + i) & MASK32
	idx = 624
	count = 0


static func _next_u32() -> int:
	if idx >= 624:
		for i in 624:
			var y: int = (mt[i] & 0x80000000) | (mt[(i + 1) % 624] & 0x7fffffff)
			var v: int = mt[(i + 397) % 624] ^ (y >> 1)
			if y & 1:
				v ^= 0x9908b0df
			mt[i] = v
		idx = 0
	var y: int = mt[idx]
	idx += 1
	y ^= (y >> 11)
	y ^= (y << 7) & 0x9d2c5680
	y ^= (y << 15) & 0xefc60000
	y ^= (y >> 18)
	return y & MASK32


## Pascal random(l)
static func random(l: int) -> int:
	count += 1
	if l < 0:
		push_error("random 负参数未移植")
		l += 1
	return (_next_u32() * l) >> 32
