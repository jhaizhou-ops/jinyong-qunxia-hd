#!/usr/bin/env python3
"""把 kys-cpp-data 的 cifa 剧情脚本与原版 KDEF（游泳的鱼版逐条反编译的 oldevent_*.lua）按指令序列逐条比对。

用法：verify_vs_kdef.py <event-cifa 目录> <oldevent 目录> [报告.json]
比较内容：每个事件里指令出现的顺序、编号与非跳转参数（忽略 0 号清屏、对话只比对话编号/头像/样式）。
控制流结构（if/exit）不比：两边是不同的反编译器，写法不同；指令序列一致即说明脚本内容一致。
"""
import json, os, re, sys

# cifa 名 -> (KDEF 指令号, 跳转参数位置)；跳转参数在比较时剔除
NAME2N = {"oldtalk": 1, "additem": 2, "modifyevent": 3, "isusingitem": 4, "askbattle": 5, "trybattle": 6, "forceexit": 7,
          "changemainmapmusic": 8, "askjoin": 9, "join": 10, "askrest": 11, "rest": 12, "lightscene": 13, "darkscene": 14,
          "dead": 15, "inteam": 16, "setsubmaplayerdata": 17, "haveitembool": 18, "oldsetsceneposition": 19, "teamisfull": 20,
          "leaveteam": 21, "zeroallmp": 22, "setroleusepoison": 23, "submapviewfromto": 25, "add3eventnum": 26,
          "playanimation": 27, "checkrolemorality": 28, "checkroleattack": 29, "walkfromto": 30, "checkenoughmoney": 31,
          "additemwithouthint": 32, "oldlearnmagic": 33, "addiq": 34, "setrolemagic": 35, "checkrolesexual": 36,
          "addmorality": 37, "changesubmappic": 38, "opensubmap": 39, "settowards": 40, "roleadditem": 41,
          "checkfemaleinteam": 42, "play2amination": 44, "addspeed": 45, "addmaxmp": 46, "addattack": 47, "addmaxhp": 48,
          "setmptype": 49, "checkhave5item": 50, "asksoftstar": 51, "showmorality": 52, "showfame": 53, "openallsubmap": 54,
          "checkeventid": 55, "addfame": 56, "breakstonegate": 57, "fightfortop": 58, "allleave": 59, "checksubmappic": 60,
          "check14booksplaced": 61, "backhome": 62, "setsexual": 63, "shop": 64, "playmusic": 66, "playwave": 67}
# KDEF 条件指令的参数个数（不含跳转）；指令 6 为 (战斗号, 跳1, 跳2, 失败得经验)
COND_ARGS = {4: 1, 5: 0, 9: 0, 11: 0, 16: 1, 18: 1, 20: 0, 28: 3, 29: 3, 31: 1, 36: 1, 42: 0, 43: 1, 50: 5, 55: 2, 60: 3, 61: 0}

# 有意改写的事件（fix_scripts.py 的 W 项）：对白内容与句数不同，只比非对白指令
REWRITTEN = {691: "W1 开局对白改写"}

CALL_RE = re.compile(r"\b([A-Za-z_]\w*)\s*\(([^()]*(?:\([^()]*\)[^()]*)*)\)")


def split_args(s):
    out, depth, cur, q = [], 0, "", False
    for ch in s:
        if ch == '"':
            q = not q
        if ch == "," and depth == 0 and not q:
            out.append(cur.strip()); cur = ""; continue
        depth += ch == "("; depth -= ch == ")"
        cur += ch
    if cur.strip():
        out.append(cur.strip())
    return out


def kdef_seq(path):
    seq = []
    text = open(path, encoding="gbk", errors="ignore").read()
    for line in text.splitlines():
        code = line.split("--", 1)[0]
        for m in re.finditer(r"instruct_(\d+)\(([^)]*)\)", code):
            n = int(m.group(1))
            args = [int(x) for x in m.group(2).split(",") if x.strip()]
            if n == 0:
                continue
            if n == 6:
                args = [args[0], args[3]]
            elif n in (15, 24):
                n, args = 15, []  # 15 号在 lua 里带了一个显示用参数
            elif n in COND_ARGS:
                args = args[:COND_ARGS[n]]
            if n == 43:
                n = 18
            seq.append((n, args))
    return seq


def iter_calls(text):
    """按出现顺序找出所有「标识符(」调用，参数取到匹配的右括号（含嵌套）。"""
    for m in re.finditer(r"\b([A-Za-z_]\w*)\s*\(", text):
        depth, j = 1, m.end()
        while j < len(text) and depth:
            depth += text[j] == "("
            depth -= text[j] == ")"
            j += 1
        yield m.group(1), text[m.end():j - 1]


def cifa_seq(path):
    seq = []
    text = open(path, encoding="utf-8-sig").read()
    text = "\n".join(l.split("//", 1)[0] for l in text.splitlines())
    text = re.sub(r'"(?:[^"\\]|\\.)*"', '"S"', text)
    for name, argstr in iter_calls(text):
        name = name.lower()
        args = split_args(argstr)
        if name in ("talk", "newtalk"):
            nums = [a for a in args if a != '"S"']
            try:
                if len(nums) >= 3:
                    seq.append((1, [int(nums[2]), int(nums[0]), int(nums[1])]))
                else:
                    seq.append((1, ["?"] + [int(x) for x in nums]))
            except ValueError:
                seq.append((1, ["表达式"]))
            continue
        if name not in NAME2N:
            continue
        n = NAME2N[name]
        try:
            iargs = [int(a) for a in args]
        except ValueError:
            iargs = args
        if n == 6:
            iargs = [iargs[0], iargs[1] if len(iargs) > 1 else "缺"]
        seq.append((n, iargs))
    return seq


def main():
    cdir, kdir = sys.argv[1], sys.argv[2]
    report = {"same": 0, "diff": []}
    for f in sorted(os.listdir(cdir), key=lambda x: int(x[:-5]) if x[:-5].isdigit() else 0):
        if not f.endswith(".cifa"):
            continue
        e = int(f[:-5])
        kp = os.path.join(kdir, f"oldevent_{e}.lua")
        if not os.path.exists(kp):
            report["diff"].append({"event": e, "why": "原版无此事件"})
            continue
        a, b = cifa_seq(os.path.join(cdir, f)), kdef_seq(kp)
        if e in REWRITTEN:
            a, b = [x for x in a if x[0] != 1], [x for x in b if x[0] != 1]
            report.setdefault("rewritten", []).append(e)
        if a == b:
            report["same"] += 1
            continue
        # 找第一处差异
        i = 0
        while i < min(len(a), len(b)) and a[i] == b[i]:
            i += 1
        report["diff"].append({"event": e, "at": i, "cifa": a[i:i + 3], "kdef": b[i:i + 3], "len": [len(a), len(b)]})
    kinds = {}
    for d in report["diff"]:
        k = "TryBattle 缺失败得经验参数" if d.get("cifa") and d["cifa"] and d["cifa"][0][0] == 6 and d["cifa"][0][1][1:] == ["缺"] else d.get("why", "其他")
        kinds[k] = kinds.get(k, 0) + 1
    print(f"一致 {report['same']}（其中有意改写、只比非对白指令 {report.get('rewritten', [])}），不一致 {len(report['diff'])}：{kinds}")
    if len(sys.argv) > 3:
        json.dump(report, open(sys.argv[3], "w"), ensure_ascii=False, indent=1)
    return report


if __name__ == "__main__":
    main()


# ---------------- 控制结构比对 ----------------
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))


def kdef_struct(path):
    toks = []
    text = open(path, encoding="gbk", errors="ignore").read()
    for line in text.splitlines():
        code = line.split("--", 1)[0].strip()
        if not code:
            continue
        if code.startswith("do return") or code.startswith("return"):
            toks.append(("EXIT",))
            continue
        if code == "end":
            toks.append(("END",))
            continue
        if code == "else":
            toks.append(("ELSE",))
            continue
        m = re.match(r"if\s+instruct_(\d+)\(([^)]*)\)\s*==\s*(true|false)\s+then", code)
        if m:
            n = int(m.group(1))
            args = [int(x) for x in m.group(2).split(",") if x.strip()]
            args = [args[0], args[3]] if n == 6 else args[:COND_ARGS.get(n, len(args))]
            toks.append(("IF", 18 if n == 43 else n, args, m.group(3) == "false"))
            continue
        for mm in re.finditer(r"instruct_(\d+)\(([^)]*)\)", code):
            n = int(mm.group(1))
            if n == 0:
                continue
            args = [int(x) for x in mm.group(2).split(",") if x.strip()]
            if n in (15, 24):
                n, args = 15, []
            toks.append(("CALL", n, args))
    return toks


def cifa_struct(path):
    import cifa2gd
    src = open(path, encoding="utf-8-sig").read()
    src = re.sub(r"[A-Z]", lambda m: m.group(0).lower(), src)
    prog = cifa2gd.P(cifa2gd.tokenize(src)).program()
    toks = []

    def call_tok(e):
        name, args = e[1], e[2]
        if name in ("talk", "newtalk"):
            nums = [int(a[1]) for a in args if a[0] == "num"]
            return (1, [nums[2], nums[0], nums[1]] if len(nums) >= 3 else ["?"] + nums)
        n = NAME2N.get(name)
        vals = []
        for a in args:
            if a[0] == "num":
                vals.append(int(a[1]))
            elif a[0] == "neg" and a[1][0] == "num":
                vals.append(-int(a[1][1]))
            else:
                vals.append("expr")
        if n == 6:
            vals = [vals[0], vals[1] if len(vals) > 1 else "缺"]
        return (n, vals)

    def walk(stmts):
        for s in stmts:
            if s[0] == "if":
                c, neg = s[1], False
                if c[0] == "not":
                    c, neg = c[1], True
                if c[0] != "call":
                    toks.append(("IF?", str(c)[:40]))
                else:
                    n, a = call_tok(c)
                    toks.append(("IF", n, a, neg))
                walk(s[2])
                if s[3] is not None:
                    toks.append(("ELSE",))
                    walk(s[3])
                toks.append(("END",))
            elif s[0] == "block":
                walk(s[1])
            elif s[0] == "expr":
                e = s[1]
                if e[0] == "call" and e[1] == "exit":
                    toks.append(("EXIT",))
                elif e[0] == "call":
                    n, a = call_tok(e)
                    if n is not None:
                        toks.append(("CALL", n, a))
    walk(prog)
    return toks


def struct_main(cdir, kdir, out=None):
    same, diffs = 0, []
    for f in sorted(os.listdir(cdir), key=lambda x: int(x[:-5]) if x[:-5].isdigit() else 0):
        if not f.endswith(".cifa"):
            continue
        e = int(f[:-5])
        try:
            a = cifa_struct(os.path.join(cdir, f))
        except SyntaxError as err:
            diffs.append({"event": e, "why": f"cifa 语法错误 {err}"})
            continue
        b = kdef_struct(os.path.join(kdir, f"oldevent_{e}.lua"))
        if a == b:
            same += 1
        else:
            i = 0
            while i < min(len(a), len(b)) and a[i] == b[i]:
                i += 1
            diffs.append({"event": e, "at": i, "cifa": a[i:i + 4], "kdef": b[i:i + 4]})
    print(f"结构一致 {same}，不一致 {len(diffs)}")
    if out:
        json.dump(diffs, open(out, "w"), ensure_ascii=False, indent=1)
    return diffs
