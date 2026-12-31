## 渡船迎客：苍龙燕子坞（场景 52）的渡船是成对的剧情事件——坐一次就关掉本岸这条船、把对岸那条挂上（530↔531、532↔533、534↔535）。
## 玩家正常要一程程坐船回到正门那岸才走得出去，船位跟着人走；金手指传送（或剧情把人直接送走）从里面离开时船留在里面，
## 下次从正门进来就没船可坐、卡关（jhz 2026-12-19 反馈）。
## 做法：从正门进场时，从正门所在那块地出发一程程往里推：每对船里，人能走到的那一岸那条船挂上（照抄对岸那条船脚本里的 modifyevent），
## 再从它的落点继续往里。这样所有船都迎着正门来的人，正常坐船回来的玩家船位本来就是这样，不受影响。
## 不能简单恢复开局船位：第一次进门是剧情 529 直接把人送到码头岛，开局船位对应的是「人在码头岛」，不是正门。
## 成对渡船是扫两版全部剧情脚本找出来的（调查后挪动主角、且互相把对方挂上）：只有苍龙 52 有，原版没有这种来回船。
extends RefCounted

## 每对船：两岸各一条 [事件号, 坐它落到的内核格 Sx, Sy, 挂上它要执行的 modifyevent（即对岸那条船脚本里的，参数照抄，-2 已换成实数）]
const PAIRS := {
	"dragon": {52: [
		[[9, 28, 32, [[52, 8, 0, 0, 0, 0, 0, 0, 0, 0, -2, -2, -2], [52, 9, 0, 0, 530, 0, 0, 7116, 7116, 7116, -2, -2, -2]]],     ## 530 / 由 531 挂上
		 [8, 18, 31, [[52, 9, 1, 0, 0, 0, 0, 0, 0, 0, -2, -2, -2], [52, 8, 1, 0, 531, 0, 0, 7110, 7110, 7110, -2, -2, -2]]]],    ## 531 / 由 530 挂上
		[[7, 32, 44, [[52, 18, 0, 0, 0, 0, 0, 0, 0, 0, -2, -2, -2], [52, 7, 0, 0, 532, 0, 0, 7114, 7114, 7114, -2, -2, -2]]],    ## 532 / 由 533 挂上
		 [18, 32, 36, [[52, 7, 1, 0, 0, 0, 0, 0, 0, 0, -2, -2, -2], [52, 18, 1, 0, 533, 0, 0, 7112, 7112, 7112, -2, -2, -2]]]],  ## 533 / 由 532 挂上
		[[6, 32, 19, [[52, 12, 1, 0, 0, 0, 0, 0, 0, 0, -2, -2, -2], [52, 6, 1, 0, 535, 0, 0, 7112, 7112, 7112, -2, -2, -2]]],   ## 535（在 6 号）/ 由 534 挂上
		 [12, 32, 28, [[52, 6, 0, 0, 0, 0, 0, 0, 0, 0, -2, -2, -2], [52, 12, 0, 0, 534, 0, 0, 7114, 7114, 7114, -2, -2, -2]]]],  ## 534（在 12 号）/ 由 535 挂上
	]},
}


## 进门剧情演完的标志：该事件不再挡路（走=0）也不再挂踩格。燕子坞 52/0：开局挡着入口；天龙寺 523 撤掉并挂踩格 529；
## 529 第一次进门演一段船程把人直接送到码头岛，然后清掉自己。开局船位正是为 529 准备的，演完之前不能按正门挂船
## （开局正门那块地就贴着 18 号船，提前挂上等于开一条原版没有的路，还会挪走码头那条船）
const READY := {"dragon": {52: 0}}


## game.gd 收到 enter_scene 时调用（内核此刻已把人放在入场位置、CurScene 已是本场景）；返回改动的船数
static func greet(core, pack: String, scene: int) -> int:
	var pairs: Array = PAIRS.get(pack, {}).get(scene, [])
	if pairs.is_empty():
		return 0
	var save: KysSave = core.save
	var sc: KysRecords.Scene = save.Rscene[scene]
	if save.CurScene != scene or save.Sx != sc.EntranceX or save.Sy != sc.EntranceY:
		return 0   ## 不是从正门进来（读档、子场景跳回、剧情挪位），人可能就在里面，船位不动
	var gate: int = READY.get(pack, {}).get(scene, -1)
	if gate >= 0 and (save.ddata(scene, gate, 0) != 0 or save.ddata(scene, gate, 4) > 0):
		return 0   ## 进门剧情还没演完：船位交给剧情（见 READY）
	var map = core.map
	var reach := _flood(map, save.Sx, save.Sy)
	var done := {}
	var changed := 0
	var grew := true
	while grew:
		grew = false
		for k in pairs.size():
			if done.has(k):
				continue
			for end in pairs[k]:
				var e: int = end[0]
				var c := Vector2i(save.ddata(scene, e, 10), save.ddata(scene, e, 9))   ## 事件位置：内核 (Sx, Sy) = HD (z, x)
				if not _touches(reach, c):
					continue
				## 这一岸能走到：让这一岸的船挂着（已挂着就不动），落点那块地并进可达
				if save.ddata(scene, e, 2) <= 0:
					for m in end[3]:
						core.event.modifyEvent(m[0], m[1], m[2], m[3], m[4], m[5], m[6], m[7], m[8], m[9], m[10], m[11], m[12])
					changed += 1
				reach.merge(_flood(map, int(end[1]), int(end[2])))
				done[k] = true
				grew = true
				break
	return changed


static func _flood(map, sx: int, sy: int) -> Dictionary:
	var seen := {Vector2i(sx, sy): true}
	var q := [Vector2i(sx, sy)]
	while not q.is_empty():
		var p: Vector2i = q.pop_back()
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = p + d
			if n.x < 0 or n.y < 0 or n.x > 63 or n.y > 63 or seen.has(n):
				continue
			if map.CanWalkInScene(n.x, n.y):
				seen[n] = true
				q.append(n)
	return seen


static func _touches(reach: Dictionary, c: Vector2i) -> bool:
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		if reach.has(c + d):
			return true
	return false
