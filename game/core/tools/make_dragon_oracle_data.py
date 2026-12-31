#!/usr/bin/env python3
"""生成苍龙逐日的对照程序数据目录 oracle_pascal/dosdata_dragon（kys-pascal 读的目录结构）。
以原版的 dosdata 为底（图片、字体等资源对照程序不画，沿用），换上苍龙内容包 core/data_dragon 的：
存档（save/ranger.grp、allsin.grp、alldef.grp、ranger.idx）、list/*.bin、war.sta、warfld、大地图 *.002；
kysmod.ini 取原版的 [system]/[music]，MODVersion 改 12，[constant] 换成苍龙的。"""
import os, re, shutil
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "oracle_pascal/dosdata")
PK = os.path.join(ROOT, "data_dragon")
OUT = os.path.join(ROOT, "oracle_pascal/dosdata_dragon")
if os.path.exists(OUT):
    shutil.rmtree(OUT)
shutil.copytree(SRC, OUT)
for f in os.listdir(os.path.join(OUT, "save")):
    os.remove(os.path.join(OUT, "save", f))
cp = lambda a, b: shutil.copyfile(os.path.join(PK, a), os.path.join(OUT, b))
cp("dos0_R.bin", "save/ranger.grp"); cp("dos0_S.bin", "save/allsin.grp"); cp("dos0_D.bin", "save/alldef.grp"); cp("ranger.idx", "save/ranger.idx")
for f in ("levelup.bin", "leave.bin", "match.bin", "effect.bin"):
    cp(f, "list/" + f)
for f in ("war.sta", "warfld.grp", "warfld.idx", "earth.002", "surface.002", "building.002", "buildx.002", "buildy.002"):
    cp(f, "resource/" + f)
ini = open(os.path.join(SRC, "kysmod.ini"), encoding="utf-8").read()
head = ini[:ini.index("[constant]")]
head = re.sub(r"(?m)^MODVersion\s*=.*$", "MODVersion = 12", head)
dc = open(os.path.join(PK, "kysmod.ini"), encoding="utf-8").read()
const = dc[dc.index("[constant]"):]
const = re.sub(r"(?mi)^max_add_pro\s*=", "MAX_ADD_PRO =", const)  ## 键名统一大写（kys-pascal 读 MAX_ADD_PRO）
open(os.path.join(OUT, "kysmod.ini"), "w", encoding="utf-8").write(head + const)
print("对照数据目录", OUT)
