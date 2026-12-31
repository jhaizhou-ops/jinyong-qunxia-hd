## 手动战斗的固定玩家策略：对拍（core/test/run_case.gd）和无人值守演示（play/battle_stage.gd）共用。
## 对照程序 oracle_pascal/src/kys_oracle.pas 的 HookMan* 是同一套规则的 Pascal 版，两边必须一致。
## 规则：
##   菜单：本回合第一次能移动就移动；之后按轮换表 [攻击, 用毒, 医疗, 解毒, 等待, 物品, 休息, 状态] 选一项（不可用则休息）；同一回合第 4 次起一律休息。
##   武功：第一个有武功的栏位；同一次攻击里第二次问就取消。
##   选格：移动 = 可达格里离最近敌人最近的（同距按 x、y 从小到大）；攻击、用毒 = 范围内第一个有活敌人的格；医疗、解毒 = 自己。
##   方向：朝最近的敌人（|dx| ≥ |dy| 取 x 方向）。
##   僵局：本场行动数超过 3000 就选「自动」，交给 AI。
class_name KysManualPolicy
extends RefCounted

const ACTIONS := [1, 2, 4, 3, 6, 5, 8, 7]

var battle: KysBattle
var turn_key := -1
var k := 0
var t := 0
var last := 9
var magic_calls := 0


func menu(bnum: int, mask: int) -> int:
	if battle.action_count > 3000:  ## 策略打成僵局（够不着敌人）时交给 AI，对照程序相同
		return 9
	var key: int = battle.BattleRound * 1000 + battle.Brole[bnum].rnum
	if key != turn_key:
		turn_key = key
		k = 0
		t += 1
	else:
		k += 1
	var a := 8
	if k == 0 and mask & 1:
		a = 0
	elif k <= 2:
		a = ACTIONS[t % 8]
		if a <= 4 and mask & (1 << a) == 0:
			a = 8
	last = a
	magic_calls = 0
	return a


func magic(rnum: int) -> int:
	magic_calls += 1
	if magic_calls > 1:
		return -1
	var r: KysRecords.Role = battle.save.Rrole[rnum]
	for i in 10:
		if r.Magic[i] > 0:
			return i
	return -1


func _enemy_dist(bnum: int, x: int, y: int) -> int:
	var b := battle
	var d := 9999
	for i in b.BRoleAmount:
		if b.Brole[i].Dead == 0 and b.Brole[i].Team != b.Brole[bnum].Team:
			d = mini(d, absi(x - b.Brole[i].X) + absi(y - b.Brole[i].Y))
	return d


## 返回 [x, y]，或 null = 取消
func aim(bnum: int, step: int):
	var b := battle
	var bx := -1
	var by := -1
	var best := 99999
	for x in 64:
		for y in 64:
			if b.bf(3, x, y) < 0 or absi(x - b.Bx) + absi(y - b.By) > step:
				continue
			match last:
				0:
					var d := _enemy_dist(bnum, x, y)
					if d < best:
						best = d
						bx = x
						by = y
				1, 2:
					var o := b.bf(2, x, y)
					if bx < 0 and o >= 0 and b.Brole[o].Dead == 0 and b.Brole[o].Team != b.Brole[bnum].Team:
						bx = x
						by = y
				3, 4:
					if x == b.Bx and y == b.By:
						bx = x
						by = y
	if bx < 0 or (last == 0 and bx == b.Bx and by == b.By):
		return null
	return [bx, by]


func director(bnum: int):
	var b := battle
	var best := 99999
	var dx := 0
	var dy := 0
	for i in b.BRoleAmount:
		if b.Brole[i].Dead == 0 and b.Brole[i].Team != b.Brole[bnum].Team:
			var d := absi(b.Brole[i].X - b.Bx) + absi(b.Brole[i].Y - b.By)
			if d < best:
				best = d
				dx = b.Brole[i].X - b.Bx
				dy = b.Brole[i].Y - b.By
	if dx == 0 and dy == 0:
		return null
	var ax: int = b.Bx
	var ay: int = b.By
	if absi(dx) >= absi(dy):
		ax += signi(dx)
	else:
		ay += signi(dy)
	return [ax, ay]
