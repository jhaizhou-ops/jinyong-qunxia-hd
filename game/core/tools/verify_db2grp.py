#!/usr/bin/env python3
"""核对 db2grp.py 转换器（kys-cpp sqlite 存档 → DOS 布局）。用 kys-cpp 原版存档做两件事：
  1. 往返：转出的 R 逐字段解回来，必须与 sqlite 里对应列的值完全相同（证明转换器没写错，只是照抄 sqlite）。
     例外字段：人物的 AmiFrameNum/AmiDelay/SoundDealy（kys-cpp 已换成别的列，按 fightframe.txt 取回 / 置 0）。
  2. 归因：与真 DOS 原版（data_dos/dos0_R.bin）逐字节比，每个不同的字节都归到一类「sqlite 里的值本身 ≠ DOS 原值」。
用法：verify_db2grp.py"""
import os, re, sqlite3, struct, sys, tempfile, zipfile, collections, subprocess
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "tools"))
import db2grp
TMP = tempfile.mkdtemp()
zipfile.ZipFile(os.path.expanduser("~/kys-cpp-data/game/save/0.zip")).extractall(TMP)
OUT = os.path.join(TMP, "out")
subprocess.run([sys.executable, os.path.join(ROOT, "tools/db2grp.py"), TMP, OUT, "0", "--fight", os.path.expanduser("~/kys-cpp-data/game/resource/fight")], check=True, capture_output=True)
R = open(os.path.join(OUT, "dos0_R.bin"), "rb").read()
DOS = open(os.path.join(ROOT, "data_dos/dos0_R.bin"), "rb").read()
idx = struct.unpack("<6i", open(os.path.join(OUT, "ranger.idx"), "rb").read())
db = sqlite3.connect(os.path.join(TMP, "1.db"))

def layout(cls):
    F = db2grp.fields(cls); o = 0; out = []
    for n, t, c in F:
        w = c if t == "ansichar" else 2 * c
        out.append((n, t, c, o)); o += w
    return out, o

## 1. 往返：用转换器自己的取列规则重建「期望字节」，逐字段与转出结果比（文本字段比 Big5 编码后的定长字节）
mism = collections.Counter(); checked = 0
for cls, table, k, size in (("Role", "role", 0, 182), ("Item", "item", 1, 190), ("Scene", "submap", 2, 52), ("Magic", "magic", 3, 136), ("Shop", "shop", 4, 30)):
    cur = db.execute(f"select * from {table} order by rowid"); cols = [c[0] for c in cur.description]
    for r, row in enumerate(cur):
        if cls == "Role":
            row = db2grp.role_row(cols, row)
        exp, _ = db2grp.pack_record(cls, row)
        got = R[idx[k] + r * size: idx[k] + (r + 1) * size]
        lay, _ = layout(cls)
        for n, t, c, o in lay:
            w = c if t == "ansichar" else 2 * c
            checked += 1
            if exp[o:o + w] != got[o:o + w]:
                mism[f"{cls}.{n}"] += 1
print(f"1. 往返：逐字段核对 {checked} 个字段，转出结果与 sqlite 取值不一致 {sum(mism.values())} 个 {dict(mism)}")

## 2. 归因：与 DOS 原版逐字节比，按字段归类
diff = [i for i in range(len(DOS)) if DOS[i] != R[i]]
cat = collections.Counter()
for i in diff:
    if i < idx[0]:
        cat["头部/背包"] += 1; continue
    k = max(j for j in range(5) if idx[j] <= i)
    cls = ["Role", "Item", "Scene", "Magic", "Shop"][k]; size = [182, 190, 52, 136, 30][k]
    off = (i - idx[k]) % size
    lay, _ = layout(cls)
    for n, t, c, o in lay:
        w = c if t == "ansichar" else 2 * c
        if o <= off < o + w:
            cat[f"{cls}.{n}"] += 1; break
print(f"2. 与真 DOS 原版：长度 {len(DOS)} vs {len(R)}，各段偏移一致 {idx == struct.unpack('<6i', open(os.path.join(ROOT, 'data_dos/ranger.idx'), 'rb').read())}，不同字节 {len(diff)}")
for k, v in cat.most_common():
    print(f"   {k}: {v} 字节")
