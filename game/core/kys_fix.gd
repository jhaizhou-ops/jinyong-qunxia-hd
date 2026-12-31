## 原版明显笔误的修正总开关（jhz：「明显 bug 修了就行」）。
## on = true（游戏默认）：按修正后的规则运行；对拍时测试运行器设为 false，与 kys-pascal 原文逐值比较。
## 每处修正在代码里标「KysFix F#」，清单与依据见 docs/kys-core-rules.md「修正登记」。
class_name KysFix
extends RefCounted

static var on := true
