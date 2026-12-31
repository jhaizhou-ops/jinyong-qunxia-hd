#!/usr/bin/env python3
"""对拍排查：比较两份 R（SaveR 字节布局），按记录与字段名列出差异。用法：diff_r.py a.bin b.bin"""
import re, struct, sys, os
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
a, b = open(sys.argv[1], "rb").read(), open(sys.argv[2], "rb").read()
idx = struct.unpack("<6i", open(os.path.join(ROOT, "data_dos/ranger.idx"), "rb").read())
src = open(os.path.join(ROOT, "save/kys_records.gd"), encoding="utf-8").read()
def layout(cls):
    m = re.search(r"class %s:.*?const FIELDS := (\[.*?\]\])" % cls, src, re.S)
    return eval(m.group(1))
names = {0: "Role", 1: "Item", 2: "Scene", 3: "Magic", 4: "Shop"}
for i in range(0, min(len(a), len(b)), 2):
    if a[i:i+2] == b[i:i+2]:
        continue
    va, vb = struct.unpack_from("<h", a, i)[0], struct.unpack_from("<h", b, i)[0]
    if i < idx[0]:
        print(f"头部/背包 字节{i}: {va} -> {vb}")
        continue
    t = max(k for k in range(5) if idx[k] <= i)
    lo, hi = idx[t], idx[t + 1]
    sizes = {0: 182, 1: 190, 2: 52, 3: 136, 4: 30}
    rec, off = divmod(i - lo, sizes[t])
    fname, o = f"偏移{off}", 0
    for n, typ, cnt in layout(names[t]):
        w = cnt if typ == "ansichar" else 2 * cnt
        if o <= off < o + w:
            fname = n if cnt == 1 else f"{n}[{(off - o) // (1 if typ == 'ansichar' else 2)}]"
            break
        o += w
    print(f"{names[t]}[{rec}].{fname}: {va} -> {vb}")
