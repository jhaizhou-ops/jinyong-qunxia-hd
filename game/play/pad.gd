extends Node
## 手柄（自动加载 Pad，2026-12-19 适配线）。全局一处：把手柄输入翻译成游戏已有的键盘操作，
## 所以凡是键盘走得通的界面，手柄就走得通；各界面不必各写一套手柄代码。
## - 键位按主机惯例（Xbox 布局；PS 同位置；Switch 系按任天堂习惯「右键确认、下键取消」）：
##   A 确认(Enter)  B 取消/选单(Esc)  X 行囊(B)  Y 同行(C)  Select 舆图(M)  Start 选单(Esc)
##   LB/RB 翻页·切目标(PageUp/PageDown)  LT/RT 减/加·战斗里换目标(−/+)  左摇杆按下 疾行(Shift)  右摇杆按下 复位视角(0)
##   十字键、左摇杆 = 方向键（菜单里长按连发）；场景里左摇杆直接 360° 行走（走触屏摇杆同一通道，stage.gd 认领）
##   右摇杆左右 = 转视角(Q/R)
## - 引擎自带的 ui_* 动作里的手柄键全部摘掉，避免 Godot 自己的按钮焦点和这里各走一次（原始手柄事件照常往下传，没有界面再认它）。
## - 有手柄输入时 active=true，界面提示换成手柄字样（hint / glyph）；碰鼠标、触屏、真键盘就恢复。
## - 按住状态不能只靠「松开」事件收尾（12-19 真机：手柄按住时断开/休眠，松开事件永远不来，翻译出的方向键一直连发，
##   键盘、战斗都被它淹掉，像卡死）。凡是可能漏掉松开的时刻都把手柄的按住全部放掉：手柄断开（引擎只清动作状态，
##   不发松开、不清按键表）、窗口失去焦点、玩家改用真键盘/鼠标/触屏。之后手柄再有动作会重新按下。
signal changed

const DEAD := 0.20            ## 摇杆死区（进）：适配 Xbox 原装手柄灵敏度
const LET_GO := 0.14          ## 摇杆死区（出）：回差，防止在边上抖
const FIRST := 0.36           ## 长按多久开始连发
const REPEAT := 0.09          ## 连发间隔
const REPEATS := [KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT, KEY_MINUS, KEY_PLUS]

var active := false
var family := "xbox"          ## xbox / ps / nintendo，按手柄名字猜
var walk := Vector2.ZERO      ## 左摇杆（死区外、已归一化到 0..1 幅度）
var _walk_claim := -10        ## stage.gd 每帧认领行走的帧号；认领时左摇杆不出方向键
var _held := {}               ## keycode -> {"by": {来源: true}, "t": 已按秒数, "next": 下次连发}
var _stick := {}              ## 摇杆来源 -> 它当前按下的方向键 {键: true}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for action in InputMap.get_actions():
		for ev in InputMap.action_get_events(action):
			if ev is InputEventJoypadButton or ev is InputEventJoypadMotion:
				InputMap.action_erase_event(action, ev)
	Input.joy_connection_changed.connect(_connection)
	_guess_family()
	## 在窗口这一层收原始输入：比任何节点的 _input 都早，有的界面（如 folio/sheet.gd）会吞掉全部输入，挡不住这里
	get_tree().root.window_input.connect(_raw)


func _connection(device: int, connected: bool) -> void:
	print("kys_pad: device %d %s (%s)" % [device, "connected" if connected else "disconnected", Input.get_joy_name(device) if connected else "-"])
	if not connected:
		_axes.erase(device)
		release_all("d%d:" % device)
	_guess_family()


func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED]:
		release_all()


## 放掉手柄层的按住（prefix 为空 = 全部；"d0:" = 0 号手柄）：发松开、停连发、停摇杆行走
func release_all(prefix := "") -> void:
	for k in _held.keys():
		for source in _held[k].by.keys():
			if source.begins_with(prefix):
				_release(k, source)
	for source in _stick.keys():
		if source.begins_with(prefix):
			_stick.erase(source)
	if prefix == "":
		_axes.clear()
	walk = _walk_vector()


func _guess_family() -> void:
	if has_meta("forced"):
		return
	var was := family
	family = "xbox"
	for d in Input.get_connected_joypads():
		var n := Input.get_joy_name(d).to_lower()
		if "nintendo" in n or "switch" in n or "pro controller" in n or "joy-con" in n:
			family = "nintendo"
		elif "playstation" in n or "dualshock" in n or "dualsense" in n or "ps4" in n or "ps5" in n or "sony" in n:
			family = "ps"
	if family != was:
		changed.emit()


## stage.gd 在场景里能走路时每帧调用：本帧左摇杆用于 360° 行走，不出方向键
func claim_walk() -> Vector2:
	_walk_claim = Engine.get_process_frames()
	for source in _stick.keys():
		for k in _stick[source]:
			_release(k, source)
	_stick.clear()
	return walk


func _claimed() -> bool:
	return Engine.get_process_frames() - _walk_claim <= 1


func _button_key(b: int) -> int:
	var confirm := JOY_BUTTON_B if family == "nintendo" else JOY_BUTTON_A
	var cancel := JOY_BUTTON_A if family == "nintendo" else JOY_BUTTON_B
	if b == confirm: return KEY_ENTER
	if b == cancel: return KEY_ESCAPE
	match b:
		JOY_BUTTON_X: return KEY_B
		JOY_BUTTON_Y: return KEY_C
		JOY_BUTTON_BACK: return KEY_M
		JOY_BUTTON_START: return KEY_ESCAPE
		JOY_BUTTON_LEFT_SHOULDER: return KEY_PAGEUP
		JOY_BUTTON_RIGHT_SHOULDER: return KEY_PAGEDOWN
		JOY_BUTTON_LEFT_STICK: return KEY_SHIFT
		JOY_BUTTON_RIGHT_STICK: return KEY_0
		JOY_BUTTON_DPAD_UP: return KEY_UP
		JOY_BUTTON_DPAD_DOWN: return KEY_DOWN
		JOY_BUTTON_DPAD_LEFT: return KEY_LEFT
		JOY_BUTTON_DPAD_RIGHT: return KEY_RIGHT
	return KEY_NONE


func _raw(ev: InputEvent) -> void:
	if ev is InputEventJoypadButton:
		_set_active(true)
		var k := _button_key(ev.button_index)
		if k != KEY_NONE:
			var source := "d%d:b%d" % [ev.device, ev.button_index]
			if ev.pressed: _press(k, source)
			else: _release(k, source)
	elif ev is InputEventJoypadMotion:
		_motion(ev)
	elif (ev is InputEventKey and not ev.has_meta("pad")) or ev is InputEventMouseButton or ev is InputEventScreenTouch:
		if ev.is_pressed():   ## 玩家改用键盘、鼠标或触屏：手柄的按住全部放掉，提示换回
			release_all()
			_set_active(false)


var _axes := {}   ## 手柄号 -> {轴: 值}
func _walk_vector() -> Vector2:
	var best := Vector2.ZERO
	for d in _axes:
		var v := Vector2(_axes[d].get(JOY_AXIS_LEFT_X, 0.0), _axes[d].get(JOY_AXIS_LEFT_Y, 0.0))
		var edge := LET_GO if walk != Vector2.ZERO else DEAD
		if v.length() >= edge and v.length() > best.length():
			best = v.limit_length(1.0)
	return best


func _motion(ev: InputEventJoypadMotion) -> void:
	if not _axes.has(ev.device):
		_axes[ev.device] = {}
	_axes[ev.device][ev.axis] = ev.axis_value
	var d := "d%d:" % ev.device
	match ev.axis:
		JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y:
			var v := Vector2(_axes[ev.device].get(JOY_AXIS_LEFT_X, 0.0), _axes[ev.device].get(JOY_AXIS_LEFT_Y, 0.0))
			var edge := LET_GO if walk != Vector2.ZERO else DEAD
			walk = _walk_vector()
			if walk != Vector2.ZERO: _set_active(true)
			_stick_keys(d + "stick", v, edge)
		JOY_AXIS_RIGHT_X:
			_axis_key(d + "rx-", KEY_Q, ev.axis_value < -DEAD, ev.axis_value < -LET_GO)
			_axis_key(d + "rx+", KEY_R, ev.axis_value > DEAD, ev.axis_value > LET_GO)
		JOY_AXIS_TRIGGER_LEFT:
			_axis_key(d + "lt", KEY_MINUS, ev.axis_value > .5, ev.axis_value > .3)
		JOY_AXIS_TRIGGER_RIGHT:
			_axis_key(d + "rt", KEY_PLUS, ev.axis_value > .5, ev.axis_value > .3)


## 轴当按键：超过进阈值按下，回落到出阈值以下才松开（回差）
func _axis_key(source: String, k: int, beyond: bool, still: bool) -> void:
	var on: bool = _held.has(k) and _held[k].by.has(source)
	if not on and beyond:
		_set_active(true)
		_press(k, source)
	elif on and not still:
		_release(k, source)


## 左摇杆当方向键（菜单用）：主方向 8 向，斜向时两个键同时按住
func _stick_keys(source: String, v: Vector2, edge: float) -> void:
	var want := {}
	if not _claimed() and v.length() >= edge:
		var a := v.angle()
		var dir := Vector2(cos(a), sin(a))
		if dir.x > .38: want[KEY_RIGHT] = true
		elif dir.x < -.38: want[KEY_LEFT] = true
		if dir.y > .38: want[KEY_DOWN] = true
		elif dir.y < -.38: want[KEY_UP] = true
	var had: Dictionary = _stick.get(source, {})
	for k in had.keys():
		if not want.has(k):
			_release(k, source)
			had.erase(k)
	for k in want:
		if not had.has(k):
			had[k] = true
			_press(k, source)
	if had.is_empty(): _stick.erase(source)
	else: _stick[source] = had


func _press(k: int, source: String) -> void:
	if _held.has(k):
		_held[k].by[source] = true
		return
	_held[k] = {"by": {source: true}, "t": 0.0, "next": FIRST}
	_emit(k, true)


func _release(k: int, source: String) -> void:
	if not _held.has(k): return
	_held[k].by.erase(source)
	if _held[k].by.is_empty():
		_held.erase(k)
		_emit(k, false)


func _process(dt: float) -> void:
	for k in _held.keys():
		if k not in REPEATS: continue
		var h: Dictionary = _held[k]
		h.t += dt
		if h.t >= h.next:
			h.next += REPEAT
			_emit(k, true)   ## 连发：再发一次「按下」（不标 echo——各界面的键盘处理都只认非 echo 的按下）


func _emit(k: int, down: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = k
	e.physical_keycode = k
	e.pressed = down
	e.device = 16   ## 键盘设备号：引擎自带 ui_* 动作只认键盘设备的按键
	e.set_meta("pad", true)   ## 认出是手柄翻译来的，不当成真键盘
	Input.parse_input_event.call_deferred(e)


func _set_active(on: bool) -> void:
	if active == on: return
	active = on
	if on: _guess_family()
	print("kys_pad: active=%s family=%s pads=%s" % [on, family, Input.get_connected_joypads()])
	changed.emit()


## 界面提示：有手柄时把键盘说法换成手柄字样（各界面画提示时过一遍；没手柄原样返回）
static func hint(text: String) -> String:
	var pad: Node = Engine.get_main_loop().root.get_node_or_null("Pad") if Engine.get_main_loop() is SceneTree else null
	if pad == null or not pad.active:
		return text
	var g := func(n): return pad.glyph(n)
	for pair in [["回車或點擊", g.call("confirm")], ["點格確認", g.call("confirm") + " 確認"], ["方向鍵", "十字鍵"], ["回車", g.call("confirm")], ["空格", g.call("confirm")],
			["Esc", g.call("cancel")], ["右鍵", g.call("cancel")], ["Shift", g.call("dash")], ["Tab 切換目標", g.call("next") + " 切換目標"],
			["Tab 換落點", g.call("minus") + "/" + g.call("plus") + " 換落點"], ["Tab 切換", g.call("minus") + "/" + g.call("plus") + " 切換"], ["滾輪", g.call("prev") + "/" + g.call("next")],
			["點選人物交談", "左搖桿行走"]]:
		text = text.replace(pair[0], pair[1])
	return text


## 界面提示用的手柄字样（name 用键盘语义：confirm/cancel/bag/party/map/menu/dash/prev/next/minus/plus/reset）
func glyph(name: String) -> String:
	var t := {
		"xbox": {"confirm": "A", "cancel": "B", "bag": "X", "party": "Y", "map": "View", "menu": "Menu", "dash": "L3", "prev": "LB", "next": "RB", "minus": "LT", "plus": "RT", "reset": "R3"},
		"ps": {"confirm": "✕", "cancel": "○", "bag": "□", "party": "△", "map": "Create", "menu": "Options", "dash": "L3", "prev": "L1", "next": "R1", "minus": "L2", "plus": "R2", "reset": "R3"},
		"nintendo": {"confirm": "A", "cancel": "B", "bag": "Y", "party": "X", "map": "−", "menu": "+", "dash": "L3", "prev": "L", "next": "R", "minus": "ZL", "plus": "ZR", "reset": "R3"},
	}
	return t[family].get(name, name)
