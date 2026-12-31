#!/usr/bin/env python3
"""从原版存档导出人物/物品/场景/武功名字的 UTF-8 表（原版名字是 Big5 字节，Godot 不能解码）。
输出 data_dos/names.json：{"role": [...], "item": [...], "scene": [...], "magic": [...]}。用法：gen_names.py <data_dos 目录>"""
import json, os, re, struct, sys
D = sys.argv[1]
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
R = open(os.path.join(D, "dos0_R.bin"), "rb").read()
idx = struct.unpack("<6i", open(os.path.join(D, "ranger.idx"), "rb").read())
src = open(os.path.join(ROOT, "save/kys_records.gd"), encoding="utf-8").read()
def name_off(cls):
    F = eval(re.search(r"class %s:.*?const FIELDS := (\[.*?\]\])" % cls, src, re.S).group(1))
    o = 0
    for n, t, c in F:
        if n == "Name":
            return o, c
        o += c if t == "ansichar" else 2 * c
out = {}
for key, cls, k, size in (("role", "Role", 0, 182), ("item", "Item", 1, 190), ("scene", "Scene", 2, 52), ("magic", "Magic", 3, 136)):
    o, n = name_off(cls)
    out[key] = [R[b + o:b + o + n].split(b"\0")[0].decode("big5hkscs", "replace") for b in range(idx[k], idx[k + 1], size)]
json.dump(out, open(os.path.join(D, "names.json"), "w", encoding="utf-8"), ensure_ascii=False)
print({k: len(v) for k, v in out.items()}, out["role"][:3], out["scene"][59], out["item"][143])
