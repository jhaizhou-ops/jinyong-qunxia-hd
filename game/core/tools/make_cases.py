#!/usr/bin/env python3
"""生成 994 个剧情事件的对拍用例（触发上下文 + 两种策略）。

触发上下文（场景号、事件格序号、坐标）是测试约定，两边一致即可：
1. 初始存档 D 数据里 Event1/2/3 指向该事件的第一个事件格；
2. 否则在所有脚本的 ModifyEvent(场景, 序号, _, _, e1, e2, e3, ...) 里找把它设上去的那一处，场景/序号为 -2 时继承该脚本自己的上下文，迭代到不动点；
3. 离队事件（950 + 2i，kys_main.pas 菜单「離隊」）在大地图（Where=0）无场景调用；
4. 仍找不到的用场景 0 的 0 号事件格兜底。
策略：A = 确认菜单全选「是」、战斗按胜；B = 全选「否」、战斗按负。种子固定 7。另出一份存档 1（原版中期存档）× 策略 A。
"""
import os, re, struct, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
## 内容包：环境变量 KYS_PACK（不设 = 原版 data_dos + event/cifa；dragon = 苍龙 data_dragon + event/cifa_dragon）
PACK = os.environ.get("KYS_PACK", "")
DATA = os.path.join(ROOT, "data_" + PACK if PACK else "data_dos")
CIFA = os.path.join(ROOT, "event/cifa" + ("_" + PACK if PACK else ""))
SRC = CIFA
d = open(os.path.join(DATA, "dos0_D.bin"), "rb").read()
ids = sorted(int(f[:-5]) for f in os.listdir(SRC) if f.endswith(".cifa"))
ctx = {}
for k in range(len(d) // 22):
    s, i = divmod(k, 200)
    v = struct.unpack_from("<11h", d, k * 22)
    for f in (2, 3, 4):
        e = v[f]
        if e > 0 and e not in ctx:
            ctx[e] = (s, i, v[9], v[10], "D")
leave = [v for v in struct.unpack("<100h", open(os.path.join(DATA, "leave.bin"), "rb").read()) if v > 0]
_ini = open(os.path.join(DATA, "kysmod.ini"), encoding="utf-8").read()
_m = re.search(r"(?mi)^BEGIN_LEAVE_EVENT\s*=\s*(-?\d+)", _ini)
LEAVE0 = int(_m.group(1)) if _m else 950
leave_events = {LEAVE0 + 2 * i for i in range(len(leave))}
mod_re = re.compile(r"modifyevent\(([^)]*)\)", re.I)
scripts = {i: open(os.path.join(SRC, f"{i}.cifa"), encoding="utf-8-sig").read() for i in ids}
changed = True
while changed:
    changed = False
    for sid, text in scripts.items():
        if sid not in ctx:
            continue
        for m in mod_re.finditer(text):
            a = [int(x) for x in m.group(1).split(",")]
            s = a[0] if a[0] >= 0 else ctx[sid][0]
            i = a[1] if a[1] >= 0 else ctx[sid][1]
            if s < 0 or i < 0:
                continue
            for e in a[4:7]:
                if e > 0 and e not in ctx:
                    ctx[e] = (s, i, -1, -1, f"M{sid}")
                    changed = True
out = []
stat = {"D": 0, "M": 0, "leave": 0, "fallback": 0}
slot_out = []
def has_slot1():
    return os.path.exists(os.path.join(DATA, "dos1_R.bin"))


for e in ids:
    if e in leave_events:
        pos = ""
        stat["leave"] += 1
    elif e in ctx:
        s, i, x, y, src = ctx[e]
        pos = f"{s} {i} {x} {y}" if x >= 0 else f"{s} {i}"
        stat["D" if src == "D" else "M"] += 1
    else:
        pos = "0 0"
        stat["fallback"] += 1
    for pol in ("--ask yes --battle win", "--ask no --battle lose"):
        out.append(f"event {e} {pos} --seed 7 {pol}".replace("  ", " "))
    slot_out.append(f"event {e} {pos} --seed 7 --ask yes --battle win --slot 1".replace("  ", " "))
open(sys.argv[1], "w").write("\n".join(out) + "\n")
open(sys.argv[1].replace(".txt", "_slot.txt"), "w").write(("\n".join(slot_out) + "\n") if has_slot1() else "")
## 物品触发：脚本里每个 isusingitem(x) 用 x 作为「使用的物品」；事件内真实战斗：含 trybattle 的事件用 sim 策略真打
ctx_line = {int(l.split()[1]): l.split(" --seed")[0] for l in out if "--ask yes" in l}
items, sims = [], []
for e in ids:
    text = scripts[e].lower()
    base = ctx_line[e].split()
    pos = base[2:] + ["-1"] * (4 - len(base[2:]))
    for it in sorted({int(x) for x in re.findall(r"isusingitem\(\s*(\d+)", text)}):
        items.append(f"event {e} {' '.join(pos[:4])} {it} --seed 7 --ask yes --battle win")
    if "trybattle" in text:
        sims.append(f"{ctx_line[e]} --seed 7 --ask yes --battle sim".replace("  ", " "))
open(sys.argv[1].replace(".txt", "_item.txt"), "w").write("\n".join(items) + "\n")
open(sys.argv[1].replace(".txt", "_sim.txt"), "w").write("\n".join(sims) + "\n")
print(f"物品触发 {len(items)} 条，事件内真打 {len(sims)} 条")
print(f"事件 {len(ids)} 个，用例 {len(out)} 条；上下文来源 {stat}")
