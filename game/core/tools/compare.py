#!/usr/bin/env python3
"""对拍：同一用例分别跑 kys-cpp 对照程序与 GDScript 内核，逐行比较。

用法：
  compare.py case "<参数>"                 单个用例，打印逐行比较
  compare.py batch <用例文件> <报告.json>   批量（每行一组参数），汇总读数
比较规则：行类型、函数名、返回值、设备随机数计数、R/S/D 哈希逐项相等；实参按数值比较，
对照程序记录的是脚本原样实参，内核记录的是补齐到宿主函数参数个数后的实参，比较前把前者用 -1 补齐。
"""
import json, os, subprocess, sys, tempfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
## 内容包：KYS_PACK 不设 = 原版；dragon = 苍龙逐日（对照程序 kys_oracle_dragon + dosdata_dragon，内核读 core/data_dragon）
PACK = os.environ.get("KYS_PACK", "")
SUF = "_" + PACK if PACK else ""
ORACLE = os.path.join(ROOT, "oracle_pascal/build/kys_oracle" + SUF)
GAME = os.environ.get("KYS_ORACLE_GAME", os.path.join(ROOT, "oracle_pascal/dosdata%s/" % SUF))
SCRIPTS = os.path.join(ROOT, "event/cifa")
GODOT = "/Applications/Godot_mono.app/Contents/MacOS/Godot"
PROJECT = os.path.dirname(ROOT)


def run_oracle(args):
    p = subprocess.run([ORACLE, GAME] + args, capture_output=True, text=True, timeout=600)
    return [json.loads(l) for l in p.stdout.splitlines() if l.startswith("{")]


def run_kernel_batch(cases):
    with tempfile.TemporaryDirectory() as td:
        cf = os.path.join(td, "cases.txt")
        of = os.path.join(td, "out.txt")
        open(cf, "w").write("\n".join(cases) + "\n")
        p = subprocess.run([GODOT, "--headless", "--path", PROJECT, "-s", "res://core/test/run_case.gd", "--", "--batch", cf, of],
                           capture_output=True, text=True, timeout=36000)
        if not os.path.exists(of):
            raise RuntimeError("内核未产出：\n" + p.stdout[-3000:] + p.stderr[-3000:])
        blocks = open(of).read().split("#END\n")
        errs = [l for l in (p.stdout + p.stderr).splitlines() if ("ERROR" in l or "SCRIPT ERROR" in l) and "resources still in use" not in l]
        res = []
        for b in blocks[:len(cases)]:
            res.append([json.loads(l) for l in b.splitlines() if l.startswith("{")])
        return res, errs


NON_HOST = {"talk", "newtalk", "exit"}


def num(x):
    if isinstance(x, str) and x.startswith("#"):
        import struct
        return struct.unpack("<d", struct.pack("<Q", int(x[1:], 16) & 0xFFFFFFFFFFFFFFFF))[0]
    try:
        return float(x)
    except (TypeError, ValueError):
        return x


def norm(rec, other):
    r = dict(rec)
    if r.get("type") == "call" and other and other.get("type") == "call":
        a = list(r["args"])
        n = len(other["args"])
        if len(a) < n and r is not other:
            a = a + [-1] * (n - len(a))
        r["args"] = [num(x) for x in a]
        # 宿主函数（Event 指令）实参在 C++ 侧经 int() 截断；对照程序记录的是截断前的脚本实参
        if r["fn"] not in NON_HOST:
            r["args"] = [float(int(x)) if isinstance(x, float) else x for x in r["args"]]
        if isinstance(r.get("ret"), bool):
            pass
        elif r.get("ret") is not None:
            r["ret"] = num(r["ret"])
    return r


def compare(o, k):
    """返回 (是否全等, 比较的行数, 首个差异描述)"""
    n = max(len(o), len(k))
    for i in range(n):
        if i >= len(o) or i >= len(k):
            return False, i, f"行数不同：对照 {len(o)} 内核 {len(k)}；多出 {(o[i] if i < len(o) else k[i])}"
        a, b = o[i], k[i]
        if a.get("type") == "call":
            a2 = norm(a, b)
            b2 = norm(b, b)
            b2["args"] = [num(x) for x in b["args"]]
            if isinstance(b.get("ret"), (int, float)) and not isinstance(b.get("ret"), bool):
                b2["ret"] = num(b["ret"])
        else:
            a2, b2 = a, b
        if a2 != b2:
            keys = sorted(set(a2) | set(b2))
            diff = {kk: (a2.get(kk), b2.get(kk)) for kk in keys if a2.get(kk) != b2.get(kk)}
            return False, i, f"第 {i} 行（{a.get('type')} {a.get('fn','')}）不同：{diff}"
    return True, n, ""


def main():
    if sys.argv[1] == "case":
        args = sys.argv[2].split()
        o = run_oracle(args)
        (k,), errs = run_kernel_batch([sys.argv[2]])
        ok, n, msg = compare(o, k)
        print(f"{'全等' if ok else '不等'}：比较 {n} 行（对照 {len(o)} / 内核 {len(k)}）{msg}")
        for e in errs[:10]:
            print("内核报错：", e)
        if not ok and "-v" in sys.argv:
            for i in range(min(len(o), len(k))):
                print("O", json.dumps(o[i], ensure_ascii=False)[:300])
                print("K", json.dumps(k[i], ensure_ascii=False)[:300])
    elif sys.argv[1] == "batch":
        cases = [l.strip() for l in open(sys.argv[2]) if l.strip() and not l.startswith("#")]
        report_path = sys.argv[3]
        ks, errs = run_kernel_batch(cases)
        results = []
        for c, k in zip(cases, ks):
            o = run_oracle(c.split())
            ok, n, msg = compare(o, k)
            results.append({"case": c, "equal": ok, "lines": n, "oracle_lines": len(o), "kernel_lines": len(k), "diff": msg})
        eq = sum(r["equal"] for r in results)
        json.dump({"total": len(results), "equal": eq, "kernel_errors": errs[:50], "results": results}, open(report_path, "w"), ensure_ascii=False, indent=1)
        print(f"共 {len(results)} 个用例，全等 {eq}，不等 {len(results) - eq}；内核报错 {len(errs)} 条")
        for r in results:
            if not r["equal"]:
                print("不等：", r["case"], r["diff"][:300])


if __name__ == "__main__":
    main()
