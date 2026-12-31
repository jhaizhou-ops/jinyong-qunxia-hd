#!/usr/bin/env python3
"""生成战斗对拍用例：war.sta 全部战斗（全部 getexp=1，覆盖经验、升级、秘笈修炼）。
存档 0：队伍取该战斗的原定队友（BattleInfo.TeamMate，主角在首位），种子 7、11；
另用一支固定强队（0,27,30,5,72,60）跑一次、存档 1（原版中期存档，用存档自己的队伍栏）跑一次。
另出一份手动战斗用例（_manual.txt）：玩家角色按固定策略手动操作。
有 AutoTeamMate 的战斗队伍由数据决定，--team 不起作用。"""
import os, struct, sys
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
## 内容包：环境变量 KYS_PACK（不设 = 原版 data_dos + event/cifa；dragon = 苍龙 data_dragon + event/cifa_dragon）
PACK = os.environ.get("KYS_PACK", "")
DATA = os.path.join(ROOT, "data_" + PACK if PACK else "data_dos")
CIFA = os.path.join(ROOT, "event/cifa" + ("_" + PACK if PACK else ""))
SLOTS = [k for k in (0, 1) if os.path.exists(os.path.join(DATA, "dos%d_R.bin" % k))]  ## 苍龙只有槽 0
sta = open(os.path.join(DATA, "war.sta"), "rb").read()
out = []
for b in range(len(sta) // 186):
    tm = struct.unpack_from("<6h", sta, b * 186 + 18)
    team = ([0] + [t for t in tm if t > 0])[:6]
    for seed in (7, 11):
        out.append(f"battle {b} --seed {seed} --getexp 1 --team {','.join(map(str, team))}")
    out.append(f"battle {b} --seed 7 --getexp 1 --team 0,27,30,5,72,60")
    if 1 in SLOTS:
        out.append(f"battle {b} --seed 7 --getexp 1 --slot 1")
open(sys.argv[1], "w").write("\n".join(out) + "\n")
print(f"战斗 {len(sta)//186} 场，用例 {len(out)} 条")
# 手动战斗：玩家角色按固定策略手动操作（移动、攻击、用毒、解毒、医疗、物品、等待、状态、休息轮换），走 SelectAim/SelectMagic/SelectDirector 等手动路径
man = []
for b in range(len(sta) // 186):
    tm = struct.unpack_from("<6h", sta, b * 186 + 18)
    team = ([0] + [t for t in tm if t > 0])[:6]
    man.append(f"battle {b} --seed 7 --getexp 1 --manual --team {','.join(map(str, team))}")
    man.append(f"battle {b} --seed 11 --getexp 1 --manual --team 0,27,30,5,72,60")
open(sys.argv[1].replace(".txt", "_manual.txt"), "w").write("\n".join(man) + "\n")
print(f"手动战斗用例 {len(man)} 条")
