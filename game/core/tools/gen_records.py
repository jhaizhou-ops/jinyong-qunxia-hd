#!/usr/bin/env python3
"""从 kys-pascal/bin-pas/kys_type.pas 的记录定义生成 GDScript 存档记录类 core/save/kys_records.gd。

原版数据全部是 16 位：smallint（有符号）、word（无符号）、ansichar 数组（Big5 字节）。
生成的类：标量字段带 setter，赋值即按 16 位截断（与 Pascal/C 存回 smallint/word 字段一致）；
数组字段用 PackedInt32Array，写入一律走 aset(字段, 下标, 值)（同样截断）；字符数组存原始字节。
字段顺序即原版存档（ranger.grp）里的字节顺序，serialize()/deserialize() 按此读写。
"""
import re, sys

PAS = sys.argv[1]
OUT = sys.argv[2]
src = open(PAS, encoding="utf-8-sig", errors="ignore").read()


def parse_record(name):
    m = re.search(name + r"\s*=\s*record\s*case\s+TCallType\s+of\s*Element:\s*\((.*?)\);\s*Address:", src, re.S)
    body = re.sub(r"\{.*?\}|//[^\n]*", "", m.group(1))
    fields = []
    for decl in body.split(";"):
        decl = decl.strip()
        if not decl:
            continue
        names, typ = decl.rsplit(":", 1)
        typ = typ.strip()
        am = re.match(r"array\s*\[\s*0\s*\.\.\s*(\d+)\s*\]\s*of\s*(\w+)", typ)
        for n in [x.strip() for x in names.split(",")]:
            if am:
                fields.append((n, am.group(2).lower(), int(am.group(1)) + 1))
            else:
                fields.append((n, typ.lower(), 1))
    return fields


RECORDS = ["TRole", "TItem", "TScene", "TMagic", "TShop", "TWarData"]
out = ["## 由 core/tools/gen_records.py 从 kys-pascal/bin-pas/kys_type.pas 生成，不要手改。",
       "## 原版存档记录：smallint=有符号 16 位，word=无符号 16 位，ansichar 数组=Big5 原始字节。",
       "class_name KysRecords", "extends RefCounted", "", "",
       "static func s16(v: int) -> int:", "\treturn ((v + 32768) & 0xFFFF) - 32768", "", "",
       "static func u16(v: int) -> int:", "\treturn v & 0xFFFF", "", ""]
for rec in RECORDS:
    fields = parse_record(rec)
    size = sum(k if t == "ansichar" else 2 * k for _, t, k in fields)
    cls = rec[1:]
    out.append(f"## {rec}：{size} 字节")
    out.append(f"class {cls}:")
    out.append("\textends RefCounted")
    out.append(f"\tconst SIZE := {size}")
    out.append("\tconst FIELDS := [" + ", ".join(f'["{n}", "{t}", {k}]' for n, t, k in fields) + "]")
    for n, t, k in fields:
        if t == "ansichar":
            out.append(f"\tvar {n} := PackedByteArray()")
        elif k > 1:
            out.append(f"\tvar {n} := PackedInt32Array()")
        else:
            fn = "s16" if t == "smallint" else "u16"
            out.append(f"\tvar {n}: int = 0:")
            out.append(f"\t\tset(v): {n} = KysRecords.{fn}(v)")
    out.append("")
    out.append("\tfunc _init() -> void:")
    for n, t, k in fields:
        if t == "ansichar":
            out.append(f"\t\t{n}.resize({k})")
        elif k > 1:
            out.append(f"\t\t{n}.resize({k})")
    out.append("\t\tpass")
    out.append("")
    # Data[i] 视图：第 i 个 16 位字 -> (字段, 下标)
    dmap = []
    for n, t, k in fields:
        if t == "ansichar":
            for j in range(k // 2):
                dmap.append(f'["{n}", {j * 2}, 2]')
        elif k > 1:
            for j in range(k):
                dmap.append(f'["{n}", {j}, 1]')
        else:
            dmap.append(f'["{n}", -1, 0]')
    out.append("\tconst DATA_MAP := [" + ", ".join(dmap) + "]")
    out.append("")
    out.append("\t## Data[i]：按第 i 个 16 位字读（一律按有符号 16 位，与 Pascal 的 Data: array of smallint 一致）")
    out.append("\tfunc dget(i: int) -> int:")
    out.append("\t\tvar m = DATA_MAP[i]")
    out.append("\t\tif m[2] == 0:")
    out.append("\t\t\treturn KysRecords.s16(get(m[0]))")
    out.append("\t\tif m[2] == 1:")
    out.append("\t\t\treturn (get(m[0]) as PackedInt32Array)[m[1]]")
    out.append("\t\treturn (get(m[0]) as PackedByteArray).decode_s16(m[1])")
    out.append("")
    out.append("\tfunc dset(i: int, v: int) -> void:")
    out.append("\t\tvar m = DATA_MAP[i]")
    out.append("\t\tif m[2] == 0:")
    out.append("\t\t\tset(m[0], v)")
    out.append("\t\telif m[2] == 1:")
    out.append("\t\t\taset(m[0], m[1], v)")
    out.append("\t\telse:")
    out.append("\t\t\tvar b: PackedByteArray = get(m[0])")
    out.append("\t\t\tb.encode_s16(m[1], KysRecords.s16(v))")
    out.append("\t\t\tset(m[0], b)")
    out.append("")
    out.append("\t## 数组字段写入（按字段类型截断）")
    out.append("\tfunc aset(field: StringName, i: int, v: int) -> void:")
    out.append("\t\tvar a: PackedInt32Array = get(field)")
    out.append("\t\ta[i] = KysRecords.s16(v)")
    out.append("\t\tset(field, a)")
    out.append("")
    out.append("\tfunc deserialize(b: PackedByteArray, o: int) -> void:")
    for n, t, k in fields:
        if t == "ansichar":
            out.append(f"\t\t{n} = b.slice(o, o + {k})")
            out.append(f"\t\to += {k}")
        elif k > 1:
            dec = "decode_s16" if t == "smallint" else "decode_u16"
            out.append(f"\t\tfor i in {k}:")
            out.append(f"\t\t\t{n}[i] = b.{dec}(o + i * 2)")
            out.append(f"\t\to += {k * 2}")
        else:
            dec = "decode_s16" if t == "smallint" else "decode_u16"
            out.append(f"\t\t{n} = b.{dec}(o)")
            out.append("\t\to += 2")
    out.append("")
    out.append("\tfunc serialize(b: PackedByteArray, o: int) -> void:")
    for n, t, k in fields:
        if t == "ansichar":
            out.append(f"\t\tfor i in {k}:")
            out.append(f"\t\t\tb[o + i] = {n}[i]")
            out.append(f"\t\to += {k}")
        elif k > 1:
            out.append(f"\t\tfor i in {k}:")
            out.append(f"\t\t\tb.encode_s16(o + i * 2, KysRecords.s16({n}[i]))")
            out.append(f"\t\to += {k * 2}")
        else:
            out.append(f"\t\tb.encode_s16(o, KysRecords.s16({n}))")
            out.append("\t\to += 2")
    out.append("")
    out.append("")
open(OUT, "w", encoding="utf-8").write("\n".join(out) + "\n")
print("生成", RECORDS)
