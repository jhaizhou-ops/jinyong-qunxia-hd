#!/usr/bin/env python3
"""生成行走对拍用例（kys_main.pas Walk/WalkInScene 主循环 vs 内核 KysMap）。
按键：U/D/L/R 走一步，A 调查面前。随机按键成串：随机方向连按 1–6 次，约 1/6 概率夹一次调查。
- 场景：84 个场景 × 存档 0/1，从场景入口坐标出发，80 键。
- 进场景：每个大地图入口 × 存档 0/1，先执行原版 instruct_54（打开所有场景；84 个场景初始 77 个锁着），
  从入口四邻里能站的格子出发、朝入口按一下，再随机 40 键；队伍用一支固定强队（有人轻功 > 70 才能进的场景）。
- 大地图：主角初始位置出发，10 条 300 键的长路。"""
import os, random, struct, sys
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
## 内容包：环境变量 KYS_PACK（不设 = 原版 data_dos + event/cifa；dragon = 苍龙 data_dragon + event/cifa_dragon）
PACK = os.environ.get("KYS_PACK", "")
DATA = os.path.join(ROOT, "data_" + PACK if PACK else "data_dos")
CIFA = os.path.join(ROOT, "event/cifa" + ("_" + PACK if PACK else ""))
SLOTS = [k for k in (0, 1) if os.path.exists(os.path.join(DATA, "dos%d_R.bin" % k))]  ## 苍龙只有槽 0
R = open(os.path.join(DATA, "dos0_R.bin"), "rb").read()
idx = struct.unpack("<6i", open(os.path.join(DATA, "ranger.idx"), "rb").read())
def scene(i):
    v = struct.unpack_from("<26h", R, idx[2] + i * 52)
    # ListNum, Name(5 字), ExitMusic, EntranceMusic, JumpScene, EnCondition, MainEntranceY1, X1, Y2, X2, EntranceY, EntranceX, ...
    return dict(my1=v[10], mx1=v[11], my2=v[12], mx2=v[13], ey=v[14], ex=v[15])
earth = struct.unpack("<230400h", open(os.path.join(DATA, "earth.002"), "rb").read())
bx = struct.unpack("<230400h", open(os.path.join(DATA, "buildy.002"), "rb").read())
def walkable(x, y):
    if x <= 0 or x >= 479 or y <= 0 or y >= 479: return False
    e = earth[x * 480 + y]
    return bx[x * 480 + y] == 0 and not (e == 838 or 612 <= e <= 670)
rnd = random.Random(7)
def keys(n, action=True):
    out = ""
    while len(out) < n:
        if action and rnd.random() < 1 / 6:
            out += "A"
        else:
            out += rnd.choice("UDLR") * rnd.randint(1, 6)
    return out[:n]
FACE_KEY = "URLD"  # 朝向 0..3 对应按键
D = [(-1, 0), (0, 1), (0, -1), (1, 0)]
out = []
nsc = (idx[3] - idx[2]) // 52
for slot in SLOTS:
    for s in range(nsc):
        sc = scene(s)
        out.append(f"walk 1 {s} {sc['ex']} {sc['ey']} 0 --seed 7 --slot {slot} --ask yes --battle win --keys {keys(80)}")
for slot in SLOTS:
    for s in range(nsc):
        sc = scene(s)
        for (x, y) in ((sc["mx1"], sc["my1"]), (sc["mx2"], sc["my2"])):
            if x <= 0 or y <= 0:
                continue
            for f, (dx, dy) in enumerate(D):
                sx, sy = x - dx, y - dy  # 站在入口反方向一格，朝向 f 正对入口
                if walkable(sx, sy):
                    out.append(f"walk 0 {sx} {sy} {f} --seed 7 --slot {slot} --open-all --set-team 0,27,30,5,72,60 --ask yes --battle win --keys {FACE_KEY[f]}{keys(40)}")
                    break
MY0, MX0 = struct.unpack_from("<2h", R, 4)  ## 存档头部：InShip, SavedSceneIndex, My, Mx（主角大地图坐标）
for k in range(10):
    out.append(f"walk 0 {MX0} {MY0} 0 --seed 7 --ask yes --battle win --keys {keys(300, action=False)}")
open(sys.argv[1], "w").write("\n".join(out) + "\n")
print(f"行走用例 {len(out)} 条（场景 {nsc} 个）")

# 点地寻路（FindWay + Moveman）：大地图从主角初始位置到附近 60 个随机目标；每个场景从入口到 5 个随机目标
fw = []
for k in range(60):
    fw.append(f"findway 0 {MX0} {MY0} {MX0 + rnd.randint(-20, 20)} {MY0 + rnd.randint(-20, 20)}")
for s in range(nsc):
    sc = scene(s)
    for k in range(5):
        fw.append(f"findway 1 {s} {sc['ex']} {sc['ey']} {rnd.randint(0, 63)} {rnd.randint(0, 63)}")
open(sys.argv[1].replace("walk", "findway"), "w").write("\n".join(fw) + "\n")
print(f"寻路用例 {len(fw)} 条")
