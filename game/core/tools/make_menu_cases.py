#!/usr/bin/env python3
"""生成主菜单规则（kys_main.pas UseItem/CanEquip/MenuMedcine/MenuMedPoison/MenuLeave）的对拍用例。
- 使用物品：全部物品 × 存档 0/1，各给一件，由队伍栏第 (物品号 mod 6) 个队员使用；「此物品正有人裝備/修煉」确认选继续。
  另：剧情物品（类型 0）在场景 0 坐标 (24,19) 四个朝向各用一次。
- 自宫秘笈 78、93：确认选继续 / 取消各一次。
- 医疗、解毒：队伍 6 人两两配对（36 对），先把受治方设成受伤/中毒。
- 离队：离队表里每个角色与主角组队后离队。"""
import os, struct, sys
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
## 内容包：环境变量 KYS_PACK（不设 = 原版 data_dos + event/cifa；dragon = 苍龙 data_dragon + event/cifa_dragon）
PACK = os.environ.get("KYS_PACK", "")
DATA = os.path.join(ROOT, "data_" + PACK if PACK else "data_dos")
CIFA = os.path.join(ROOT, "event/cifa" + ("_" + PACK if PACK else ""))
SLOTS = [k for k in (0, 1) if os.path.exists(os.path.join(DATA, "dos%d_R.bin" % k))]  ## 苍龙只有槽 0
R = open(os.path.join(DATA, "dos0_R.bin"), "rb").read()
idx = struct.unpack("<6i", open(os.path.join(DATA, "ranger.idx"), "rb").read())
items = (idx[2] - idx[1]) // 190
TEAM = [0, 27, 30, 5, 72, 60]
team = ",".join(map(str, TEAM))
out = []
for slot in SLOTS:
    for i in range(items):
        out.append(f"useitem {i} --seed 7 --slot {slot} --set-team {team} --set-item {i} --members {i % 6} --confirm 1")
for i in range(items):
    itype = struct.unpack_from("<h", R, idx[1] + i * 190 + 2 + 70 + 10)[0]
    if itype == 0:
        for face in range(4):
            out.append(f"useitem {i} 0 24 19 {face} --seed 7 --set-item {i}")
for i in (78, 93):
    for c in (1, 0):
        out.append(f"useitem {i} --seed 7 --set-item {i} --members 0 --confirm {c}")
for a in range(6):
    for b in range(6):
        # Data[17]=CurrentHP, [19]=Hurt, [20]=Poison（kys_type.pas TRole 变体记录下标）
        out.append(f"medcine 0 --seed 7 --set-team {team} --set-data {TEAM[b]},17,5,{TEAM[b]},19,{10 * (a + b)} --members {a},{b}")
        out.append(f"medpoison 0 --seed 7 --set-team {team} --set-data {TEAM[b]},20,{15 * (a + b) + 3} --members {a},{b}")
leave = [v for v in struct.unpack("<100h", open(os.path.join(DATA, "leave.bin"), "rb").read()) if v > 0]
for r in leave:
    out.append(f"leave 0 --seed 7 --set-team 0,{r} --members 1 --ask yes")
open(sys.argv[1], "w").write("\n".join(out) + "\n")
print(f"菜单用例 {len(out)} 条（物品 {items} 个）")
