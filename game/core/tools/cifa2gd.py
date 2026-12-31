#!/usr/bin/env python3
"""把 kys-cpp-data 的 .cifa 剧情脚本一次性转写成 GDScript。

用法：python3 cifa2gd.py <event-cifa 目录> <输出目录 game/core/event/scripts>

语义照 kys-cpp 的执行路径（不是照 C 语言直觉）：
- ScriptCifa::runScript 先把整个脚本内容转成小写（字符串字面量里的 ASCII 字母也会变小写），函数名不分大小写。
- 宿主函数实参不足时补 -1，数字实参用 int() 截断（ScriptCifa::runner_impl：I < args.size() ? int(args[I]) : -1）。
- Talk/NewTalk：第一个字符串为对话内容，数字依次为头像、样式、语音（ScriptCifa newTalkFunc）。
- exit() 立即结束脚本，脚本返回 0（视为成功）。
- cifa 的数值是 double；只有 692 号脚本用到变量与算术，按 double 运算转写。
生成物不手改：改转换程序后重新生成。
"""
import json, os
import re
import sys

# 宿主函数表：cifa 名（小写） -> (Event 方法名, 参数个数, 是否返回 bool)。
# 出处：ScriptCifa::registerEventFunctions 的 REGISTER_CIFA 列表与 Event.h 的函数签名。
HOST = {
    "oldtalk": ("oldTalk", 3, False),
    "additem": ("addItem", 2, False),
    "modifyevent": ("modifyEvent", 13, False),
    "isusingitem": ("isUsingItem", 1, True),
    "askbattle": ("askBattle", 0, True),
    "trybattle": ("tryBattle", 2, True),
    "forceexit": ("forceExit", 0, False),
    "changemainmapmusic": ("changeMainMapMusic", 1, False),
    "askjoin": ("askJoin", 0, True),
    "join": ("join", 1, False),
    "askrest": ("askRest", 0, True),
    "rest": ("rest", 0, False),
    "lightscene": ("lightScene", 0, False),
    "darkscene": ("darkScene", 0, False),
    "dead": ("dead", 0, False),
    "inteam": ("inTeam", 1, True),
    "setsubmaplayerdata": ("setSubMapLayerData", 5, False),
    "haveitembool": ("haveItemBool", 1, True),
    "oldsetsceneposition": ("oldSetScenePosition", 2, False),
    "teamisfull": ("teamIsFull", 0, True),
    "leaveteam": ("leaveTeam", 1, False),
    "zeroallmp": ("zeroAllMP", 0, False),
    "setroleusepoison": ("setRoleUsePoison", 2, False),
    "submapviewfromto": ("subMapViewFromTo", 4, False),
    "add3eventnum": ("add3EventNum", 5, False),
    "playanimation": ("playAnimation", 3, False),
    "checkrolemorality": ("checkRoleMorality", 3, True),
    "checkroleattack": ("checkRoleAttack", 3, True),
    "walkfromto": ("walkFromTo", 4, False),
    "checkenoughmoney": ("checkEnoughMoney", 1, True),
    "additemwithouthint": ("addItemWithoutHint", 2, False),
    "oldlearnmagic": ("oldLearnMagic", 3, False),
    "addiq": ("addIQ", 2, False),
    "setrolemagic": ("setRoleMagic", 4, False),
    "checkrolesexual": ("checkRoleSexual", 1, True),
    "addmorality": ("addMorality", 1, False),
    "changesubmappic": ("changeSubMapPic", 4, False),
    "opensubmap": ("openSubMap", 1, False),
    "settowards": ("setTowards", 1, False),
    "roleadditem": ("roleAddItem", 3, False),
    "checkfemaleinteam": ("checkFemaleInTeam", 0, True),
    "play2amination": ("play2Amination", 6, False),
    "play3amination": ("play3Amination", 7, False),
    "addspeed": ("addSpeed", 2, False),
    "addmaxmp": ("addMaxMP", 2, False),
    "addattack": ("addAttack", 2, False),
    "addmaxhp": ("addMaxHP", 2, False),
    "setmptype": ("setMPType", 2, False),
    "checkhave5item": ("checkHave5Item", 5, True),
    "asksoftstar": ("askSoftStar", 0, False),
    "showmorality": ("showMorality", 0, False),
    "showfame": ("showFame", 0, False),
    "openallsubmap": ("openAllSubMap", 0, False),
    "checkeventid": ("checkEventID", 2, True),
    "addfame": ("addFame", 1, False),
    "breakstonegate": ("breakStoneGate", 0, False),
    "fightfortop": ("fightForTop", 0, False),
    "allleave": ("allLeave", 0, False),
    "checksubmappic": ("checkSubMapPic", 3, True),
    "check14booksplaced": ("check14BooksPlaced", 0, True),
    "backhome": ("backHome", 6, False),
    "setsexual": ("setSexual", 2, False),
    "shop": ("shop", 0, False),
    "playmusic": ("playMusic", 1, False),
    "playwave": ("playWave", 1, False),
}
# instruct_N 别名（EventMacro.h），脚本里未出现，保留映射以覆盖语法
INSTRUCT = {0: "blank", 1: "oldtalk", 2: "additem", 3: "modifyevent", 4: "isusingitem", 5: "askbattle", 6: "trybattle",
            7: "forceexit", 8: "changemainmapmusic", 9: "askjoin", 10: "join", 11: "askrest", 12: "rest", 13: "lightscene",
            14: "darkscene", 15: "dead", 16: "inteam", 17: "setsubmaplayerdata", 18: "haveitembool", 19: "oldsetsceneposition",
            20: "teamisfull", 21: "leaveteam", 22: "zeroallmp", 23: "setroleusepoison", 24: "dead", 25: "submapviewfromto",
            26: "add3eventnum", 27: "playanimation", 28: "checkrolemorality", 29: "checkroleattack", 30: "walkfromto",
            31: "checkenoughmoney", 32: "additemwithouthint", 33: "oldlearnmagic", 34: "addiq", 35: "setrolemagic",
            36: "checkrolesexual", 37: "addmorality", 38: "changesubmappic", 39: "opensubmap", 40: "settowards",
            41: "roleadditem", 42: "checkfemaleinteam", 43: "haveitembool", 44: "play2amination", 45: "addspeed",
            46: "addmaxmp", 47: "addattack", 48: "addmaxhp", 49: "setmptype", 50: "checkhave5item", 51: "asksoftstar",
            52: "showmorality", 53: "showfame", 54: "openallsubmap", 55: "checkeventid", 56: "addfame", 57: "breakstonegate",
            58: "fightfortop", 59: "allleave", 60: "checksubmappic", 61: "check14booksplaced", 62: "backhome", 63: "setsexual",
            64: "shop", 66: "playmusic", 67: "playwave"}
# 其他宿主函数（ScriptCifa.cpp 中单独注册）与 cifa 内建函数：api 上同名方法，返回 double 或 null
OTHER = {"talk": "talk", "newtalk": "talk"}


# ---------------- 词法 ----------------
TOKEN_RE = re.compile(r'''
    (?P<ws>\s+)
  | (?P<comment>//[^\n]*)
  | (?P<bcomment>/\*.*?\*/)
  | (?P<num>\d+(\.\d+)?)
  | (?P<str>"(?:[^"\\]|\\.)*")
  | (?P<id>[A-Za-z_][A-Za-z0-9_]*)
  | (?P<op>&&|\|\||==|!=|<=|>=|[-+*/%<>=!(){}\[\],;])
''', re.S | re.X)


def tokenize(src):
    toks = []
    pos = 0
    while pos < len(src):
        m = TOKEN_RE.match(src, pos)
        if not m:
            raise SyntaxError(f"无法识别的字符 {src[pos:pos+20]!r}")
        pos = m.end()
        k = m.lastgroup
        if k in ("ws", "comment", "bcomment"):
            continue
        toks.append((k, m.group(k)))
    toks.append(("eof", ""))
    return toks


# ---------------- 语法 ----------------
class P:
    def __init__(self, toks):
        self.t = toks
        self.i = 0

    def peek(self, k=0):
        return self.t[self.i + k]

    def eat(self, v=None, kind=None):
        tk = self.t[self.i]
        if v is not None and tk[1] != v:
            raise SyntaxError(f"期望 {v!r} 得到 {tk!r}")
        if kind is not None and tk[0] != kind:
            raise SyntaxError(f"期望 {kind} 得到 {tk!r}")
        self.i += 1
        return tk

    def program(self):
        out = []
        while self.peek()[0] != "eof":
            out.append(self.stmt())
        return out

    def block(self):
        if self.peek()[1] == "{":
            self.eat("{")
            out = []
            while self.peek()[1] != "}":
                out.append(self.stmt())
            self.eat("}")
            return out
        return [self.stmt()]

    def stmt(self):
        tk = self.peek()
        if tk[1] == ";":
            self.eat(";")
            return ("empty",)
        if tk[1] == "{":
            return ("block", self.block())
        if tk == ("id", "if"):
            self.eat("if")
            self.eat("(")
            c = self.expr()
            self.eat(")")
            then = self.block()
            els = None
            if self.peek() == ("id", "else"):
                self.eat("else")
                els = self.block()
            return ("if", c, then, els)
        e = self.expr()
        self.eat(";")
        return ("expr", e)

    # 优先级：= < || < && < == != < < > <= >= < + - < * / % < 一元 < 后缀
    def expr(self):
        left = self.or_()
        if self.peek()[1] == "=":
            self.eat("=")
            right = self.expr()
            return ("assign", left, right)
        return left

    def or_(self):
        l = self.and_()
        while self.peek()[1] == "||":
            self.eat()
            l = ("bin", "||", l, self.and_())
        return l

    def and_(self):
        l = self.eq()
        while self.peek()[1] == "&&":
            self.eat()
            l = ("bin", "&&", l, self.eq())
        return l

    def eq(self):
        l = self.rel()
        while self.peek()[1] in ("==", "!="):
            op = self.eat()[1]
            l = ("bin", op, l, self.rel())
        return l

    def rel(self):
        l = self.add()
        while self.peek()[1] in ("<", ">", "<=", ">="):
            op = self.eat()[1]
            l = ("bin", op, l, self.add())
        return l

    def add(self):
        l = self.mul()
        while self.peek()[1] in ("+", "-"):
            op = self.eat()[1]
            l = ("bin", op, l, self.mul())
        return l

    def mul(self):
        l = self.unary()
        while self.peek()[1] in ("*", "/", "%"):
            op = self.eat()[1]
            l = ("bin", op, l, self.unary())
        return l

    def unary(self):
        if self.peek()[1] == "!":
            self.eat()
            return ("not", self.unary())
        if self.peek()[1] == "-":
            self.eat()
            return ("neg", self.unary())
        return self.postfix()

    def postfix(self):
        e = self.primary()
        while True:
            if self.peek()[1] == "(" and e[0] == "var":
                self.eat("(")
                args = []
                if self.peek()[1] != ")":
                    args.append(self.expr())
                    while self.peek()[1] == ",":
                        self.eat(",")
                        args.append(self.expr())
                self.eat(")")
                e = ("call", e[1], args)
            elif self.peek()[1] == "[":
                self.eat("[")
                idx = self.expr()
                self.eat("]")
                e = ("index", e, idx)
            else:
                return e

    def primary(self):
        tk = self.peek()
        if tk[0] == "num":
            self.eat()
            return ("num", float(tk[1]))
        if tk[0] == "str":
            self.eat()
            return ("str", tk[1])
        if tk[0] == "id":
            self.eat()
            return ("var", tk[1])
        if tk[1] == "(":
            self.eat("(")
            e = self.expr()
            self.eat(")")
            return e
        if tk[1] == "{":
            self.eat("{")
            items = []
            if self.peek()[1] != "}":
                items.append(self.expr())
                while self.peek()[1] == ",":
                    self.eat(",")
                    items.append(self.expr())
            self.eat("}")
            return ("array", items)
        raise SyntaxError(f"意外的记号 {tk!r}")


# ---------------- 生成 ----------------
def unescape_cifa_string(lit):
    body = lit[1:-1]
    out = []
    i = 0
    while i < len(body):
        c = body[i]
        if c == "\\" and i + 1 < len(body):
            n = body[i + 1]
            out.append({"n": "\n", "t": "\t", "\\": "\\", '"': '"'}.get(n, n))
            i += 2
        else:
            out.append(c)
            i += 1
    return "".join(out)


def gd_string(s):
    return '"' + s.replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n").replace("\t", "\\t") + '"'


def fmt_num(v):
    return str(int(v)) if v == int(v) else repr(v)


class Gen:
    def __init__(self, uses_vars):
        self.uses_vars = uses_vars  # 692 一类：变量与算术，按 double

    def host_name(self, name):
        if name.startswith("instruct_") and name[9:].isdigit():
            n = int(name[9:])
            if n == 65:
                return ("noop", None)
            return ("host", INSTRUCT[n]) if INSTRUCT[n] in HOST else ("noop", None)
        if name in HOST:
            return ("host", name)
        if name in OTHER:
            return ("other", OTHER[name])
        raise SyntaxError(f"未知函数 {name}")

    def int_arg(self, e):
        """宿主函数数字实参：int(args[I])"""
        if e[0] == "num":
            return str(int(e[1]))  # 截断
        if e[0] == "neg" and e[1][0] == "num":
            return str(-int(e[1][1]))
        return f"int({self.val(e)})"

    def call(self, e):
        _, name, args = e
        kind, target = self.host_name(name)
        if kind == "noop":
            return "null"
        if kind == "host":
            meth, n, _ = HOST[target]
            parts = [self.int_arg(a) for a in args[:n]]
            while len(parts) < n:
                parts.append("-1")  # 实参不足补 -1
            # 多余实参 cifa 会求值但宿主忽略
            return f"(await api.{target}({', '.join(parts)}))"
        # talk 与内建：参数原样（double / 字符串）传给 api，以数组形式
        return f"(await api.{target}([{', '.join(self.val(a) for a in args)}]))"

    def val(self, e):
        k = e[0]
        if k == "num":
            return fmt_num(e[1]) + ".0" if e[1] == int(e[1]) else repr(e[1])
        if k == "str":
            return gd_string(unescape_cifa_string(e[1]))
        if k == "var":
            return f"v_{e[1]}"
        if k == "call":
            return self.call(e)
        if k == "not":
            return f"(not api.truthy({self.val(e[1])}))"
        if k == "neg":
            return f"(-{self.val(e[1])})"
        if k == "bin":
            op = e[1]
            a, b = self.val(e[2]), self.val(e[3])
            if op == "&&":
                return f"(api.truthy({a}) and api.truthy({b}))"
            if op == "||":
                return f"(api.truthy({a}) or api.truthy({b}))"
            if op == "+":
                return f"api.add({a}, {b})"
            return f"({a} {op} {b})"
        if k == "index":
            return f"{self.val(e[1])}[int({self.val(e[2])})]"
        if k == "array":
            return "[" + ", ".join(self.val(x) for x in e[1]) + "]"
        if k == "assign":
            raise SyntaxError("赋值只能作语句")
        raise SyntaxError(f"未知表达式 {e}")

    def is_bool_call(self, e):
        if e[0] != "call":
            return False
        kind, target = self.host_name(e[1])
        return kind == "host" and HOST[target][2]

    def cond(self, e):
        if self.is_bool_call(e):
            return self.val(e)[1:-1]
        if e[0] == "not":
            inner = self.cond(e[1])
            return f"not ({inner})"
        return f"api.truthy({self.val(e)})"

    def stmts(self, body, ind, out):
        if not body:
            out.append("\t" * ind + "pass")
            return
        for s in body:
            self.stmt(s, ind, out)

    def stmt(self, s, ind, out):
        p = "\t" * ind
        k = s[0]
        if k == "empty":
            return
        if k == "block":
            self.stmts(s[1], ind, out)
            return
        if k == "if":
            out.append(f"{p}if {self.cond(s[1])}:")
            self.stmts(s[2], ind + 1, out)
            if s[3] is not None:
                out.append(f"{p}else:")
                self.stmts(s[3], ind + 1, out)
            return
        e = s[1]
        if e[0] == "call" and e[1] == "exit":
            out.append(f"{p}await api.exit_()")
            out.append(f"{p}return 0")
            return
        if e[0] == "assign":
            tgt = e[1]
            if tgt[0] != "var":
                raise SyntaxError("只支持给变量赋值")
            out.append(f"{p}v_{tgt[1]} = {self.val(e[2])}")
            return
        v = self.val(e)
        if v.startswith("(await ") and v.endswith(")"):
            v = v[1:-1]
        out.append(f"{p}{v}")


def collect_vars(stmts, acc):
    for s in stmts:
        if s[0] == "if":
            collect_vars(s[2], acc)
            if s[3]:
                collect_vars(s[3], acc)
        elif s[0] == "block":
            collect_vars(s[1], acc)
        elif s[0] == "expr" and s[1][0] == "assign":
            acc.append(s[1][1][1])


FAILED = []


def convert(path, event_id):
    src = open(path, encoding="utf-8-sig").read()
    # 修正后的脚本源（event/cifa，由 fix_scripts.py 生成）函数名已是小写，字符串保持原样
    src_lower = src
    try:
        prog = P(tokenize(src_lower)).program()
    except SyntaxError as err:
        # cifa 编译失败：kys-cpp 中 run_script 不执行任何语句，runScriptString 返回 1，callEvent 返回 false
        FAILED.append((event_id, str(err)))
        head = [f"## 由 game/core/tools/cifa2gd.py 从 game/core/event/cifa/{event_id}.cifa 生成，不要手改。",
                f"## 原脚本在 kys-cpp 的 cifa 中编译失败（{err}），整段不执行，事件返回失败。照抄，见 rules 待议项。",
                "extends RefCounted", "", "", "static func run(api: KysScriptApi) -> int:", "\treturn 1"]
        return "\n".join(head) + "\n"
    vars_ = []
    collect_vars(prog, vars_)
    seen = []
    for v in vars_:
        if v not in seen:
            seen.append(v)
    g = Gen(bool(seen))
    body = []
    for v in seen:
        body.append(f"\tvar v_{v} = null")
    g.stmts(prog, 1, body)
    body.append("\treturn 0")
    head = [
        f"## 由 game/core/tools/cifa2gd.py 从 game/core/event/cifa/{event_id}.cifa 生成，不要手改。",
        "## 原脚本：",
    ]
    for line in src.replace("\r", "").split("\n"):
        if line.strip():
            head.append("##   " + line)
    head += ["extends RefCounted", "", "", "static func run(api: KysScriptApi) -> int:"]
    return "\n".join(head + body) + "\n"


def main():
    src_dir, out_dir = sys.argv[1], sys.argv[2]
    os.makedirs(out_dir, exist_ok=True)
    ids = sorted(int(f[:-5]) for f in os.listdir(src_dir) if f.endswith(".cifa") and f[:-5].isdigit())
    ok = 0
    for eid in ids:
        code = convert(os.path.join(src_dir, f"{eid}.cifa"), eid)
        open(os.path.join(out_dir, f"e_{eid}.gd"), "w", encoding="utf-8").write(code)
        ok += 1
    # 脚本索引：编号清单（内容包加载用，见 kys_core.gd _load_scripts）
    json.dump(ids, open(os.path.join(out_dir, "index.json"), "w"))
    old = os.path.join(out_dir, "kys_event_scripts.gd")
    for f in (old, old + ".uid"):
        if os.path.exists(f):
            os.remove(f)
    # 脚本 API 的宿主函数包装（ScriptCifa::registerEventFunctions 的 REGISTER_CIFA 部分）
    api = ["## 由 cifa2gd.py 生成：cifa 宿主函数 -> KysEvent 方法（出处 ScriptCifa.cpp registerEventFunctions），不要手改。",
           "class_name KysScriptApi", "extends KysScriptApiBase", "", ""]
    api.append("func _init(p_ev: KysEvent) -> void:\n\tsuper(p_ev)\n\n")
    for name, (meth, n, is_bool) in HOST.items():
        params = ", ".join(f"a{i}: int" for i in range(n))
        argl = ", ".join(f"a{i}" for i in range(n))
        api.append(f"## REGISTER_CIFA({meth})")
        api.append(f"func {name}({params}):")
        api.append(f"\tvar ret = await ev.{meth}({argl})")
        api.append(f"\treturn _done(\"{name}\", [{argl}], {'ret' if is_bool else 'null'})")
        api.append("")
        api.append("")
    ## 宿主函数表各内容包共用（指令集相同），固定写到 core/event/
    open(os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "event/kys_script_api.gd"), "w", encoding="utf-8").write("\n".join(api))
    print(f"转写 {ok} 个脚本，其中编译失败照抄 {len(FAILED)} 个：{FAILED}")




# ---------------- Pascal 输出（对照程序 oracle_pascal 用）----------------
def pas_string(s):
    return "'" + s.replace("'", "''") + "'"


class PasGen:
    def host(self, e):
        _, name, args = e
        if name in ("talk", "newtalk"):
            text = ""
            nums = []
            for a in args:
                if a[0] == "str":
                    if not text:
                        text = unescape_cifa_string(a[1])
                elif a[0] == "num":
                    nums.append(str(int(a[1])))
                elif a[0] == "neg" and a[1][0] == "num":
                    nums.append(str(-int(a[1][1])))
            return f"T_talk({pas_string(text)}, [{', '.join(nums)}])"
        if name not in HOST:
            raise SyntaxError(f"Pascal 输出不支持 {name}")
        meth, n, _ = HOST[name]
        vals = []
        for a in args[:n]:
            if a[0] == "num":
                vals.append(str(int(a[1])))
            elif a[0] == "neg" and a[1][0] == "num":
                vals.append(str(-int(a[1][1])))
            else:
                raise SyntaxError("Pascal 输出只支持常数实参")
        while len(vals) < n:
            vals.append("-1")
        return f"T_{name}({', '.join(vals)})" if vals else f"T_{name}"

    def cond(self, e):
        if e[0] == "call":
            return self.host(e)
        if e[0] == "not":
            return f"not ({self.cond(e[1])})"
        if e[0] == "bin" and e[1] in ("&&", "||"):
            op = "and" if e[1] == "&&" else "or"
            return f"({self.cond(e[2])}) {op} ({self.cond(e[3])})"
        raise SyntaxError(f"Pascal 输出不支持条件 {e}")

    def stmts(self, body, ind, out):
        for s in body:
            self.stmt(s, ind, out)

    def stmt(self, s, ind, out):
        p = "  " * ind
        if s[0] == "empty":
            return
        if s[0] == "block":
            self.stmts(s[1], ind, out)
            return
        if s[0] == "if":
            out.append(f"{p}if {self.cond(s[1])} then")
            out.append(f"{p}begin")
            self.stmts(s[2], ind + 1, out)
            if s[3] is not None:
                out.append(f"{p}end")
                out.append(f"{p}else")
                out.append(f"{p}begin")
                self.stmts(s[3], ind + 1, out)
            out.append(f"{p}end;")
            return
        e = s[1]
        if e[0] == "call" and e[1] == "exit":
            out.append(f"{p}T_exit;")
            out.append(f"{p}exit;")
            return
        if e[0] != "call":
            raise SyntaxError("Pascal 输出只支持调用语句")
        out.append(f"{p}{self.host(e)};")


def gen_pascal(src_dir, out_file):
    ids = sorted(int(f[:-5]) for f in os.listdir(src_dir) if f.endswith(".cifa") and f[:-5].isdigit())
    out = ["{ 由 game/core/tools/cifa2gd.py 从 game/core/event/cifa/*.cifa 生成，不要手改。对照程序用。 }",
           "unit oracle_events;", "{$mode delphi}", "{$codepage utf8}", "interface", "function RunEvent(id: integer): boolean;",
           "implementation", "uses oracle_api;", ""]
    g = PasGen()
    for eid in ids:
        src = open(os.path.join(src_dir, f"{eid}.cifa"), encoding="utf-8-sig").read()
        prog = P(tokenize(src)).program()
        out.append(f"procedure ev_{eid};")
        out.append("begin")
        g.stmts(prog, 1, out)
        out.append("end;")
        out.append("")
    out.append("function RunEvent(id: integer): boolean;")
    out.append("begin")
    out.append("  Result := True;")
    out.append("  case id of")
    for eid in ids:
        out.append(f"    {eid}: ev_{eid};")
    out.append("  else")
    out.append("    Result := False;")
    out.append("  end;")
    out.append("end;")
    out.append("")
    out.append("end.")
    open(out_file, "w", encoding="utf-8").write("\n".join(out) + "\n")
    print(f"Pascal：{len(ids)} 个事件 -> {out_file}")


if __name__ == "__main__":
    if len(sys.argv) > 1 and sys.argv[1] == "--pascal":
        gen_pascal(sys.argv[2], sys.argv[3])
    else:
        main()
