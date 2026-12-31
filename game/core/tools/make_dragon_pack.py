#!/usr/bin/env python3
"""生成「苍龙逐日」内容包 core/data_dragon（DOS 布局，内核与对照程序 kys-pascal MODVersion=12 共用）。
来源：~/kys-cpp-data/game-dragon（只读）。这是 kys-cpp 版的苍龙数据，苍龙的 DOS 原版发行包我们没有（见 docs/kys-core-rules.md「苍龙逐日」）。
  存档      save/N.zip（1.db + s1.grp + d1.grp）→ dos<N>_R/S/D.bin + ranger.idx（tools/db2grp.py；动作帧数从战斗包 fightframe.txt 取回）
  常数      config/kysmod.ini 的 [constant] → kysmod.ini（[system] MODVersion = 12）
  升级表    list/levelup.txt → levelup.bin（100 个 smallint）
  离队表    list/leave.txt（首行 = 离队事件起点，其后 100 项）→ leave.bin
  兵器配武功  kys-cpp 无此规则、苍龙无此表 → 按名字从原版推定 4 条（玄铁剑/金蛇剑/血刀/冷月宝刀），其余空 → match.bin
  武功特效帧数  内核不用；对照程序读，取原版 effect.bin 占位 → effect.bin
  战斗表、战场、大地图 resource/war.sta、warfld.*、*.002
  对话      resource/talk1.grp/idx（UTF-16LE）→ talkutf8.txt
  名字表    names.json（tools/gen_names.py）
用法：make_dragon_pack.py"""
import json, os, re, sqlite3, struct, subprocess, sys, tempfile, zipfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.expanduser("~/kys-cpp-data/game-dragon")
OUT = os.path.join(ROOT, "data_dragon")
os.makedirs(OUT, exist_ok=True)
FIGHT = os.path.join(SRC, "resource/fight")

## 存档：槽 0（新游戏）；其余槽是 kys-cpp 玩家存档，先只做 0
subprocess.run([sys.executable, os.path.join(ROOT, "tools/db2grp.py"), os.path.join(SRC, "save/0.zip"), OUT, "0", "--fight", FIGHT], check=True)
## 人物名乱码还原：kys-cpp 的 1.db 里有 4 个名字 Big5 转码时丢了字（存成「??」，原字节已无）。这几个是东瀛忍者/剑客，
## 战斗与剧情脚本都不引用（玩家见不到），按史实人名补：加藤段藏、柘植清廣、坂本龍馬。
## 515「??珍」：1.db 与 6 份存档都是「??」+ 珍（首字整字丢失，字节无从反推），全部战斗（war.sta 227 场）、剧本与界面都不引用。
## 按上下文推定（2026-12-17，负责人要求补字）：夹在真田系忍者（猿飛佐助、霧隱才藏）与剑豪（宮本武藏、佐佐木）之间，取日本人名常用字「宗」→「宗珍」。
NAME_FIX = {502: "加藤段藏", 506: "柘植清廣", 515: "宗珍", 519: "坂本龍馬"}
_r = bytearray(open(os.path.join(OUT, "dos0_R.bin"), "rb").read())
_role0 = struct.unpack("<6i", open(os.path.join(OUT, "ranger.idx"), "rb").read())[0]
for _rid, _nm in NAME_FIX.items():
    _at = _role0 + _rid * 182 + 8   ## Role 记录 182 字节，Name 在第 8 字节起，10 字节 Big5
    assert _r[_at:_at + 10].split(b"\0")[0].endswith(b"??") or _r[_at:_at + 10].startswith(b"??"), (_rid, _r[_at:_at + 10])
    _b = _nm.encode("big5hkscs")
    _r[_at:_at + 10] = _b + b"\0" * (10 - len(_b))
open(os.path.join(OUT, "dos0_R.bin"), "wb").write(bytes(_r))
## 槽 1：kys-cpp 目录里的玩家存档（1.zip 等）是另一版数据存的（人物 590、物品 316、场景 107，与新游戏存档记录数不同），
## DOS 布局各槽共用一份 ranger.idx，装不下，不用。苍龙只有槽 0。

## 常数
ini = open(os.path.join(SRC, "config/kysmod.ini"), encoding="utf-8", errors="replace").read()
const = ini[ini.index("[constant]"):]
const_lines = []
for line in const.splitlines()[1:]:
    if line.startswith("["):
        break
    if re.match(r"\s*[A-Za-z_0-9]+\s*=", line):
        const_lines.append(line.strip())
open(os.path.join(OUT, "kysmod.ini"), "w", encoding="utf-8").write(
    "; 由 tools/make_dragon_pack.py 从 kys-cpp-data/game-dragon/config/kysmod.ini 生成\n[system]\nMODVersion = 12\n\n[constant]\n" + "\n".join(const_lines) + "\n")

def nums(path):
    return [int(x) for x in re.findall(r"-?\d+", open(path, encoding="utf-8").read())]

## 升级经验表：kys-cpp 存的是 DOS 表「相邻两级的差」（存储格式不同；原版累加后 30 级里 28 级与 DOS 一致），转换时逐项累加还原。
## 负责人 2026-12-17 定。kys-cpp 表第 31 级起是 kys-cpp 自己的扩展（原版 kys-cpp 表尾部与苍龙相同），累加后从第 32 级超过
## 经验值上限 65535（DOS 的 Exp 是 16 位、AddExp 封顶 65535），封顶为 65535；这部分待负责人另定。
import itertools
raw = nums(os.path.join(SRC, "list/levelup.txt"))
raw = [v for v in raw if v > 0][:99]
lv = [min(v, 65535) for v in itertools.accumulate(raw)]
lv = (lv + [0] * 100)[:100]
open(os.path.join(OUT, "levelup.bin"), "wb").write(struct.pack("<100H", *lv))
le = nums(os.path.join(SRC, "list/leave.txt"))
le = (le[1:] + [0] * 100)[:100]
open(os.path.join(OUT, "leave.bin"), "wb").write(struct.pack("<100h", *[max(v, 0) for v in le]))

## 兵器配武功（推定）：原版 7 条按名字在苍龙里找同名兵器与武功
tmp = tempfile.mkdtemp()
zipfile.ZipFile(os.path.join(SRC, "save/0.zip")).extractall(tmp)
db = sqlite3.connect(os.path.join(tmp, "1.db"))
pairs = [("玄鐵劍", "玄鐵劍法", 100), ("君子劍", "玉女素心劍", 50), ("淑女劍", "玉女素心劍", 50), ("金蛇劍", "金蛇劍法", 80),
         ("血刀", "血刀大法", 50), ("冷月寶刀", "胡家刀法", 70), ("霹靂狂刀", "霹靂刀法", 100)]
match = []
for iname, mname, add in pairs:
    it = db.execute("select 编号 from item where 物品名=? and 物品类型=1", (iname,)).fetchone()
    mg = db.execute("select 编号 from magic where 名称=?", (mname,)).fetchone()
    match.append((it[0], mg[0], add) if it and mg else (-1, -1, 0))
open(os.path.join(OUT, "match.bin"), "wb").write(b"".join(struct.pack("<3h", *m) for m in match))
open(os.path.join(OUT, "effect.bin"), "wb").write(open(os.path.join(ROOT, "data_dos/effect.bin"), "rb").read())

for f in ("war.sta", "warfld.grp", "warfld.idx", "earth.002", "surface.002", "building.002", "buildx.002", "buildy.002"):
    open(os.path.join(OUT, f), "wb").write(open(os.path.join(SRC, "resource", f), "rb").read())

## 对话
idx = open(os.path.join(SRC, "resource/talk1.idx"), "rb").read()
grp = open(os.path.join(SRC, "resource/talk1.grp"), "rb").read()
offs = struct.unpack("<%di" % (len(idx) // 4), idx)
lines = []
a = 0
for b in offs:
    lines.append(grp[a:b].decode("utf-16-le", "replace").rstrip("\0").replace("\n", " "))
    a = b
open(os.path.join(OUT, "talkutf8.txt"), "w", encoding="utf-8").write("\n".join(lines) + "\n")

json.dump({"id": "dragon", "name": "金庸群俠傳之蒼龍逐日", "mod_version": 12, "scripts": "res://core/data_dragon/scripts"},
          open(os.path.join(OUT, "pack.json"), "w", encoding="utf-8"), ensure_ascii=False)
subprocess.run([sys.executable, os.path.join(ROOT, "tools/gen_names.py"), OUT], check=True)
print("兵器配武功：", match, "；对话", len(lines), "条；升级表前 8 项", lv[:8], "；离队表", [v for v in le if v > 0][:10], "…")
