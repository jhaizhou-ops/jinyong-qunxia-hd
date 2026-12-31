## 剧情脚本调用层的手写部分（cifa 的 talk/newtalk 与内建 exit）。生成的 KysScriptApi 继承本类。
## 每次脚本级调用结束都经过 _done()：对拍时据此输出与对照程序同格式的记录。
class_name KysScriptApiBase
extends RefCounted

var ev: KysEvent
var tracer := Callable()  ## func(name, args, ret)


func _init(p_ev: KysEvent) -> void:
	ev = p_ev


func _done(name: String, args: Array, ret):
	if tracer.is_valid():
		tracer.call(name, args, ret)
	return ret


func truthy(v) -> bool:
	if v is bool:
		return v
	if v is int or v is float:
		return v != 0
	return false


func exit_() -> void:
	_done("exit", [], null)


## Talk("文字", 头像, 样式, 对话号)：只显示
func talk(args: Array):
	var nums := []
	var s := ""
	for a in args:
		if a is int or a is float:
			nums.append(int(a))
		elif s.is_empty():
			s = str(a)
	while nums.size() < 3:
		nums.append(-1)
	await ev.newTalk(s, nums[0], nums[1], nums[2])
	return _done("talk", args, null)
