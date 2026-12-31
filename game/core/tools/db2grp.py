#!/usr/bin/env python3
"""把 kys-cpp 的存档（save/N.zip 里的 1.db sqlite + s1.grp + d1.grp）还原成 DOS 存档（R 的字节布局同 kys-pascal SaveR）。
用途：苍龙逐日只有 kys-cpp 版数据，没有 DOS 原始存档；对照程序（kys-pascal MODVersion=12）与内核都读 DOS 布局。
验证：同一转换器转 kys-cpp 原版存档，与真正的原版 ranger.grp 逐字节比（见 --check）。
用法：db2grp.py <N.zip 或解压目录> <输出目录> <槽号> [--check 原版ranger.grp]"""
import os, re, sqlite3, struct, sys, zipfile, tempfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
src_rec = open(os.path.join(ROOT, "save/kys_records.gd"), encoding="utf-8").read()


def fields(cls):
    return eval(re.search(r"class %s:.*?const FIELDS := (\[.*?\]\])" % cls, src_rec, re.S).group(1))


def big5(text, n):
    b = (text or "").encode("big5hkscs", "replace")[:n]
    return b + b"\0" * (n - len(b))


def pack_record(cls, row, colmap=None):
    """row：sqlite 一行（按列序）；按 DOS 字段顺序逐字段写。整数列依次取用，文本列给 ansichar 字段"""
    vals = list(row)
    out = b""
    i = 0
    for name, typ, cnt in fields(cls):
        if typ == "ansichar":
            v = vals[i]
            if isinstance(v, str) or v is None:  ## 文本列：Big5 编码定长
                i += 1
                out += big5(v, cnt)
            else:  ## kys-cpp 把不用的名字字段拆成 cnt/2 个整数列（如物品「物品名无用1..10」）
                for _ in range(cnt // 2):
                    out += struct.pack("<H", int(vals[i] or 0) & 0xFFFF)
                    i += 1
        else:
            fmt = "<H" if typ == "word" else "<h"
            for _ in range(cnt):
                v = vals[i] if i < len(vals) else 0
                i += 1
                v = int(v or 0)
                out += struct.pack("<H", v & 0xFFFF)
    return out, i


## kys-cpp 改过人物记录：DOS 的 AmiFrameNum[5]、AmiDelay[5]、SoundDealy[5]（15 个字）被换成 9 个新列（装备武功等，原版数据里全是 0）。
## 还原：跳过这 9 列；动作帧数按头像号从战斗包 resource/fight/fightNNN.zip 的 fightframe.txt 取回（「式, 帧数」每行一条）；
## 动作延迟、音效延迟两项在 kys-cpp 数据里已经丢失，填 0。kys-pascal 里 AmiDelay 未用，SoundDealy 只定音效时机，均不影响规则。
CPP_ROLE_EXTRA = ["装备武功1", "装备武功2", "装备武功3", "装备武功4", "二组装备武功1", "二组装备武功2", "二组装备武功3", "二组装备武功4", "装备物品"]
FIGHT_DIR = None


def fight_frames(head):
    if FIGHT_DIR is None:
        return [0] * 5
    path = os.path.join(FIGHT_DIR, "fight%03d.zip" % head)
    out = [0] * 5
    if os.path.exists(path):
        try:
            txt = zipfile.ZipFile(path).read("fightframe.txt").decode("utf-8", "replace")
            for line in txt.splitlines():
                m = re.match(r"\s*(\d+)\s*,\s*(\d+)", line)
                if m and int(m.group(1)) < 5:
                    out[int(m.group(1))] = int(m.group(2))
        except KeyError:
            pass
    return out


def role_row(db_cols, row):
    """人物行 → 按 DOS 字段顺序的值列表（含文本）"""
    d = dict(zip(db_cols, row))
    vals = []
    for c in db_cols:
        if c in CPP_ROLE_EXTRA:
            continue
        vals.append(d[c])
        if c == "防具":
            vals += fight_frames(int(d["头像"])) + [0] * 10
    return vals


def main():
    src, out_dir, slot = sys.argv[1], sys.argv[2], int(sys.argv[3])
    if src.endswith(".zip"):
        tmp = tempfile.mkdtemp()
        zipfile.ZipFile(src).extractall(tmp)
        src = tmp
    db = sqlite3.connect(os.path.join(src, "1.db"))
    os.makedirs(out_dir, exist_ok=True)
    base = db.execute("select * from base").fetchone()
    R = b""
    # 头部：InShip, SavedSceneIndex(子场景内), My? —— DOS 顺序：InShip, SavedSceneIndex, My, Mx, Sy, Sx, MFace, ShipX, ShipY, ShipX1, ShipY1, ShipFace, TeamList[6]
    # kys-cpp base：乘船, 子场景内, 主地图X, 主地图Y, 子场景X, 子场景Y, 面朝方向, 船X, 船Y, 船X1, 船Y1, 内部编码, 队友1..6
    ## 两列语义与 DOS 不同：「子场景内」kys-cpp 存场景号（-1 = 不在场景），DOS 存场景号 + 1（0 = 不在场景）；
    ## 第 12 列 kys-cpp 挪去存文字编码（内部编码，如 936），DOS 这里是船的朝向 ShipFace，原值已丢，填 0
    base = list(base)
    base[1] = int(base[1]) + 1
    base[11] = 0
    for v in base:
        R += struct.pack("<H", int(v) & 0xFFFF)
    bag = db.execute("select 物品编号, 物品数量 from bag order by rowid").fetchall()
    for k in range(200):
        n, a = bag[k] if k < len(bag) else (-1, 0)
        R += struct.pack("<hh", int(n), int(a))
    offs = [len(R)]
    global FIGHT_DIR
    FIGHT_DIR = sys.argv[sys.argv.index("--fight") + 1] if "--fight" in sys.argv else None
    for cls, table in (("Role", "role"), ("Item", "item"), ("Scene", "submap"), ("Magic", "magic"), ("Shop", "shop")):
        cur = db.execute(f"select * from {table} order by rowid")
        cols = [c[0] for c in cur.description]
        for row in cur:
            if cls == "Role":
                row = role_row(cols, row)
            rec, used = pack_record(cls, row)
            R += rec
        offs.append(len(R))
    open(os.path.join(out_dir, f"dos{slot}_R.bin"), "wb").write(R)
    for part, name in (("S", "s1.grp"), ("D", "d1.grp")):
        open(os.path.join(out_dir, f"dos{slot}_{part}.bin"), "wb").write(open(os.path.join(src, name), "rb").read())
    open(os.path.join(out_dir, "ranger.idx"), "wb").write(struct.pack("<6i", *offs))
    print("R", len(R), "偏移", offs, "背包超出 200 格的非空项", sum(1 for k in range(200, len(bag)) if bag[k][0] >= 0))
    if "--check" in sys.argv:
        ref = open(sys.argv[sys.argv.index("--check") + 1], "rb").read()
        diff = [i for i in range(min(len(ref), len(R))) if ref[i] != R[i]]
        print("与参照", "长度", len(ref), len(R), "不同字节", len(diff))
        return diff, R, ref, offs


if __name__ == "__main__":
    main()
