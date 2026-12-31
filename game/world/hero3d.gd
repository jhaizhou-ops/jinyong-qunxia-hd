class_name Hero3D
extends RefCounted
## 主角三维步态（逐句搬自场景线 hero3d.js，v16 小虾米）：
## 站、走、跑循环与起跑、停跑、跑步 180° 转身单次动作的交叉淡化（同 three.js AnimationMixer 的累加规则），
## 叠加层：脚部锁定（两节腿 IK）、下摆随动与扭转骨、摆臂调整（后摆加大、前摆斜向中线、单次动作限制外甩）。
## Godot 的 Skeleton3D 全局姿态延迟更新，这里自己维护骨骼局部/全局姿态（同 three 的 updateMatrixWorld），每帧末写回骨架。

const K := 144.0 * 1.4142135623730951
var HEIGHT := (480.0 - 88.0) / (K * cos(PI / 6))
const FADE := 0.2
const TURN := 12.0
const NAMES := ["idle", "walk", "run", "start", "stop", "turn_cw", "turn_ccw"]
const ONCE := ["start", "stop", "turn_cw", "turn_ccw"]

var inst: Node3D
var mid: Node3D
var sk: Skeleton3D
var body: MeshInstance3D
var info: Dictionary
var scale := 1.0
var level: Callable          # (x, z) -> 地面高度
var on_step: Callable = func(): pass
var sole_uniform: Callable   # (i, Vector3) 写鞋底接地阴影统一量

# 自管骨骼
var nb := 0
var parent := PackedInt32Array()
var lp: Array[Vector3] = []
var lr: Array[Quaternion] = []
var ls: Array[Vector3] = []
var orig_p: Array[Vector3] = []
var orig_r: Array[Quaternion] = []
var orig_s: Array[Vector3] = []
var gx: Array[Transform3D] = []
var _all_bones := PackedInt32Array()
var _subtrees: Array[PackedInt32Array] = []
var B := {}                  # 去掉 mixamorig 前缀的骨名 → 序号

# 动作（同 three AnimationAction 的状态）
var _weights := PackedFloat64Array()
var _partial: Array[int] = []
var clips := {}
var A := {}

var yaw := PI / 4
var w := 0.0
var px = null
var pz = null
var one = null
var fading := []
var was_moving := false
var steps := 0
var nat := {}
var pass_t := 0.0
var ONE := {"start": {"fin": .08}, "stop": {"fin": .15}, "turn_cw": {"fin": .1}, "turn_ccw": {"fin": .1}}
var hits := {}
var turn_raw := {}
var start_speed := []
var ARM_BACK := {"walk": -19 / 57.3, "run": -42 / 57.3}
var INWARD := {"walk": [1.15, 1.15], "run": [1.0, 1.25]}
var ELBOW := {"walk": 18 / 57.3, "run": 0.0}
var arm_range := {}
var lat_max := []
var sole_ids := []
var low := []
var debug_foot := true
var debug_arm := true
var story_pose: Callable

func _init(node: Node3D, info_: Dictionary, level_: Callable) -> void:
	inst = node
	info = info_
	level = level_
	sk = inst.find_child("Skeleton3D", true, false)
	mid = sk.get_parent()
	var biggest := 0
	for m in sk.find_children("*", "MeshInstance3D", false, false):
		var n: int = m.mesh.surface_get_array_len(0)
		if n > biggest and not m.name.ends_with("_aux") and not m.name.ends_with("_sun"):
			biggest = n
			body = m
	scale = HEIGHT / float(info._height)
	nb = sk.get_bone_count()
	parent.resize(nb)
	_weights.resize(nb * 4)
	for i in nb:
		parent[i] = sk.get_bone_parent(i)
		# 保留全骨架的父子顺序，不假定同一分支的骨骼编号连续。
		_all_bones.append(i)
		_subtrees.append(PackedInt32Array())
		var ancestor := i
		while ancestor >= 0:
			_subtrees[ancestor].append(i)
			ancestor = parent[ancestor]
		lp.append(sk.get_bone_pose_position(i))
		lr.append(sk.get_bone_pose_rotation(i))
		ls.append(sk.get_bone_pose_scale(i))
		gx.append(Transform3D())
		B[sk.get_bone_name(i).replace("mixamorig_", "")] = i
	orig_p = lp.duplicate()
	orig_r = lr.duplicate()
	orig_s = ls.duplicate()
	var ap: AnimationPlayer = inst.find_child("AnimationPlayer", true, false)
	ap.stop()
	ap.active = false
	for n in NAMES:
		var an: Animation = ap.get_animation(n)
		var tracks := []
		for t in an.get_track_count():
			var path := String(an.track_get_path(t))
			var bi := sk.find_bone(path.get_slice(":", 1))
			var ty := an.track_get_type(t)
			if bi >= 0 and ty in [Animation.TYPE_POSITION_3D, Animation.TYPE_ROTATION_3D, Animation.TYPE_SCALE_3D]:
				tracks.append([bi, ty, t])
		clips[n] = {"anim": an, "dur": an.length, "tracks": tracks}
		A[n] = {"time": 0.0, "weight": 0.0, "ts": 1.0, "once": n in ONCE, "paused": false, "active": true, "enabled": true}
	A.idle.weight = 1.0
	# 量测时人物在原点、朝 +Z（同网页加载时）
	inst.position = Vector3.ZERO
	inst.rotation = Vector3.ZERO
	inst.scale = Vector3.ONE * scale
	_globals()
	_prepare()

# ———————————— 骨骼工具 ————————————
func base_xf() -> Transform3D:
	return inst.transform * mid.transform * sk.transform

func _globals(bones: PackedInt32Array = _all_bones) -> void:
	for i in bones:
		var t := Transform3D(Basis(lr[i]).scaled_local(ls[i]), lp[i])
		gx[i] = t if parent[i] < 0 else gx[parent[i]] * t

func wp(n: String) -> Vector3:
	return base_xf() * gx[B[n]].origin

func world_q(i: int) -> Quaternion:
	return (base_xf().basis * gx[i].basis).get_rotation_quaternion()

func parent_q(i: int) -> Quaternion:
	return base_xf().basis.get_rotation_quaternion() if parent[i] < 0 else world_q(parent[i])

func set_world_q(i: int, q: Quaternion) -> void:
	lr[i] = (parent_q(i).inverse() * q).normalized()
	_globals(_subtrees[i])

func turn_bone(i: int, axis: Vector3, phi: float) -> void:
	set_world_q(i, Quaternion(axis.normalized(), phi) * world_q(i))

func vertex_world(id: int) -> Vector3:
	var v: Vector3 = _varr[id]
	var acc := Vector3.ZERO
	for k in 4:
		var wt: float = _vw[id * 4 + k]
		if wt <= 0.0:
			continue
		var b: int = _vb[id * 4 + k]
		acc += wt * (gx[_bind_bone[b]] * _bind_pose[b] * v)
	return base_xf() * acc

var _varr: PackedVector3Array
var _vb: PackedInt32Array
var _vw: PackedFloat32Array
var _bind_pose: Array[Transform3D] = []
var _bind_bone: Array[int] = []

# ———————————— 动作混合（three AnimationMixer 的规则） ————————————
# 顺序与权重算法不变。首条轨道直接写局部姿态，只有总权重不足 1 的通道需要混回初始姿态。
func _sample(n: String, t: float, wt: float) -> void:
	var c: Dictionary = clips[n]
	var an: Animation = c.anim
	for tr in c.tracks:
		var bi: int = tr[0]
		var ty: int = tr[1]
		var key := bi * 4 + ty
		var prev := _weights[key]
		_weights[key] = prev + wt
		if prev == 0.0 and wt < 1.0:
			_partial.append(key)
		if ty == Animation.TYPE_POSITION_3D:
			var v := an.position_track_interpolate(tr[2], t)
			lp[bi] = v if prev == 0.0 else lp[bi].lerp(v, wt / _weights[key])
		elif ty == Animation.TYPE_ROTATION_3D:
			var q := an.rotation_track_interpolate(tr[2], t)
			lr[bi] = q if prev == 0.0 else lr[bi].slerp(q, wt / _weights[key])
		elif ty == Animation.TYPE_SCALE_3D:
			var s := an.scale_track_interpolate(tr[2], t)
			ls[bi] = s if prev == 0.0 else ls[bi].lerp(s, wt / _weights[key])

func _apply() -> void:
	for key in _partial:
		var wt := _weights[key]
		if wt >= 1.0:
			continue
		var bi: int = key / 4
		var ty := key % 4
		if ty == Animation.TYPE_POSITION_3D:
			lp[bi] = lp[bi].lerp(orig_p[bi], 1.0 - wt)
		elif ty == Animation.TYPE_ROTATION_3D:
			lr[bi] = lr[bi].slerp(orig_r[bi], 1.0 - wt)
		else:
			ls[bi] = ls[bi].lerp(orig_s[bi], 1.0 - wt)
	_partial.clear()
	_weights.fill(0.0)
	_globals()

func mixer_update(dt: float) -> void:
	for n in NAMES:
		var a: Dictionary = A[n]
		if not a.active:
			continue
		if a.enabled and not a.paused:
			a.time += dt * a.ts
			var d: float = clips[n].dur
			if a.once:
				if a.time >= d:
					a.time = d
					a.paused = true
			elif a.time >= d or a.time < 0.0:
				a.time -= d * floorf(a.time / d)
		if a.weight > 0.0 and a.enabled:
			_sample(n, a.time, a.weight)
	_apply()

func act_reset(n: String) -> void:
	var a: Dictionary = A[n]
	a.paused = false
	a.enabled = true
	a.time = 0.0

func act_stop(n: String) -> void:
	A[n].active = false
	act_reset(n)

func act_play(n: String) -> void:
	A[n].active = true

# 离线扫描：只用一段动作摆姿势
func pose_at(n: String, t: float) -> void:
	_sample(n, t, 1.0)
	_apply()

func scan(n: String, N: int, f: Callable, loop := true) -> Array:
	var out := []
	var d: float = clips[n].dur
	for i in N:
		var t := d * i / (N if loop else N - 1)
		pose_at(n, t)
		out.append(f.call(t))
	return out

# ———————————— 加载时的量测（同 hero3d.js） ————————————
# Only the most recent rig is retained. Shared measurements contain no Nodes,
# transient pose, current action time, callback, terrain data or IK lock.
static var _rig_key: Array = []
static var _measurements: Dictionary = {}

func _prepare() -> void:
	var signature: Array = [body.mesh,body.skin,base_xf(),parent,orig_p,orig_r,orig_s,info]
	for name in NAMES:
		signature.append(clips[name].anim)
	if signature==_rig_key:
		var memo:=_measurements
		_varr=memo.vertices
		_vb=memo.bones
		_vw=memo.weights
		_bind_pose=memo.bind_pose.duplicate()
		_bind_bone=memo.bind_bone.duplicate()
		_restore_metrics(memo)
	else:
		_measure()
		_rig_key=signature.duplicate(true)
		_measurements={
			"vertices":_varr, "bones":_vb, "weights":_vw,
			"bind_pose":_bind_pose.duplicate(), "bind_bone":_bind_bone.duplicate(),
			"natural":nat.duplicate(), "pass_t":pass_t, "one":ONE.duplicate(true),
			"hits":hits.duplicate(true), "start_speed":start_speed.duplicate(),
			"arm_range":arm_range.duplicate(true), "lat_max":lat_max.duplicate(),
			"sole_ids":sole_ids.duplicate(true), "low":low.duplicate(),
		}
	_foot_setup()
	_secondary_setup()
	lp = orig_p.duplicate()
	lr = orig_r.duplicate()
	ls = orig_s.duplicate()
	_globals()

const METRICS := "res://v2/walk.bin"
var baked_metrics := false

const RigDigest=preload("res://v2/rig_digest.gd")
func _metric_key() -> Array:
	var path:=inst.scene_file_path
	if path!=RigDigest.MODEL or not FileAccess.file_exists(path):return []
	var files:=RigDigest.resolve()
	return [Engine.get_version_info().hash,OS.get_name(),files[0],files[1],
		hash([info,base_xf(),parent,orig_p,orig_r,orig_s,_varr.size()])]

func _restore_metrics(memo:Dictionary) -> void:
	nat=memo.natural.duplicate()
	pass_t=memo.pass_t
	ONE=memo.one.duplicate(true)
	hits=memo.hits.duplicate(true)
	turn_raw={"turn_cw":info.turn_cw.yaw,"turn_ccw":info.turn_ccw.yaw}
	start_speed=memo.start_speed.duplicate()
	arm_range=memo.arm_range.duplicate(true)
	lat_max=memo.lat_max.duplicate()
	sole_ids=memo.sole_ids.duplicate(true)
	low=memo.low.duplicate()

func _from_package() -> bool:
	if OS.get_environment("V2_BAKE_RIG")=="1" or not FileAccess.file_exists(METRICS):return false
	var file:=FileAccess.open(METRICS,FileAccess.READ)
	if not file:return false
	var packet=file.get_var(false)
	if not packet is Array or packet.size()!=2 or packet[0]!=_metric_key():return false
	if not packet[1] is Dictionary or not packet[1].has_all(["natural","pass_t","one","hits","start_speed","arm_range","lat_max","sole_ids","low"]):return false
	_restore_metrics(packet[1])
	return true

func _measure() -> void:
	var arr := body.mesh.surface_get_arrays(0)
	_varr = arr[Mesh.ARRAY_VERTEX]
	_vb = arr[Mesh.ARRAY_BONES]
	_vw = arr[Mesh.ARRAY_WEIGHTS]
	for b in body.skin.get_bind_count():
		_bind_pose.append(body.skin.get_bind_pose(b))
		var bi := body.skin.get_bind_bone(b)
		_bind_bone.append(bi if bi >= 0 else sk.find_bone(body.skin.get_bind_name(b)))
	baked_metrics=_from_package()
	if baked_metrics:return
	nat = {"walk": _natural("walk"), "run": _natural("run")}
	var best := 1e9
	for r in scan("walk", 120, func(t): var a := wp("LeftFoot"); var b := wp("RightFoot"); return [t, Vector2(a.x - b.x, a.z - b.z).length()]):
		if r[1] < best:
			best = r[1]
			pass_t = r[0]
	for n in ["start", "turn_cw", "turn_ccw"]:
		ONE[n].entry = _closest("run", _pose_at(n, clips[n].dur - FADE))
	hits = {"walk": _strikes("walk", true), "run": _strikes("run", true), "start": _strikes("start", false), "stop": _strikes("stop", false), "turn_cw": _strikes("turn_cw", false), "turn_ccw": _strikes("turn_ccw", false)}
	turn_raw = {"turn_cw": info.turn_cw.yaw, "turn_ccw": info.turn_ccw.yaw}
	_start_speed()
	for n in ["walk", "run"]:
		var rr := []
		for S in ["Left", "Right"]:
			var th := scan(n, 60, func(_t): return arm_frame(S).th)
			rr.append([th.min(), th.max()])
		arm_range[n] = rr
	for S in ["Left", "Right"]:
		lat_max.append(scan("run", 60, func(_t): return hand_lat(S).lat).max())
	# 鞋底贴地顶点：两只脚各取最后跟、最前尖
	var ymin := INF
	for v in _varr:
		ymin = minf(ymin, v.y)
	for side in [1, -1]:
		var lo := []
		for i in _varr.size():
			var v := _varr[i]
			if v.y < ymin + .012 and signf(v.x) == side:
				lo.append([v.z, i])
		lo.sort_custom(func(a, b): return a[0] < b[0])
		sole_ids.append({"heel": lo[0][1], "toe": lo[-1][1]})
	low = [1e9, 1e9, 1e9, 1e9]
	scan("walk", 121, func(_t):
		for s in 2:
			for k in 2:
				var v := vertex_world(sole_ids[s]["heel" if k == 0 else "toe"])
				low[s * 2 + k] = minf(low[s * 2 + k], v.y - inst.position.y)
		return 0, false)

func _natural(n: String) -> float:
	var N := 240
	var pts := ["LeftFoot", "LeftToeBase", "RightFoot", "RightToeBase"]
	var S := scan(n, N + 1, func(_t): return pts.map(func(p): return wp(p)), false)
	var dt: float = clips[n].dur / N
	var vs := []
	for k in pts.size():
		var lo := INF
		for r in S:
			lo = minf(lo, r[k].y)
		for i in range(1, N + 1):
			if S[i][k].y < lo + .015 and S[i - 1][k].y < lo + .015:
				vs.append(-(S[i][k].z - S[i - 1][k].z) / dt)
	vs.sort()
	return vs[vs.size() >> 1]

func _strikes(n: String, loop: bool) -> Array:
	var N := 120
	var S := scan(n, N, func(t): return [t, wp("LeftFoot").y, wp("RightFoot").y], loop)
	var out := []
	for k in [1, 2]:
		var th := INF
		for r in S:
			th = minf(th, r[k])
		th += .015
		for i in range(0 if loop else 1, N):
			if S[i][k] < th and S[(i + N - 1) % N][k] >= th:
				out.append(S[i][0])
	out.sort()
	return out

func _pose() -> Array:
	var h := wp("Hips")
	return ["LeftFoot", "LeftToeBase", "RightFoot", "RightToeBase"].map(func(n): return wp(n) - h)

func _pose_at(n: String, t: float) -> Array:
	pose_at(n, t)
	return _pose()

func _closest(loop_name: String, ref: Array) -> float:
	var best := 1e9
	var t0 := 0.0
	for r in scan(loop_name, 120, func(t):
		var p := _pose()
		var d := 0.0
		for i in p.size():
			d += p[i].distance_squared_to(ref[i])
		return [t, d]):
		if r[1] < best:
			best = r[1]
			t0 = r[0]
	return t0

func _start_speed() -> void:
	var d: float = clips.start.dur
	var N := roundi(d * 60) + 1
	var dt_ := d / (N - 1)
	var S := scan("start", N, func(_t): return ["LeftFoot", "LeftToeBase", "RightFoot", "RightToeBase"].map(func(k): var p := wp(k) - inst.position; return [p.y, p.z]), false)
	var lo := [0, 1, 2, 3].map(func(k): var m := INF; for r in S: m = minf(m, r[k][0]); return m)
	var v := []
	v.resize(N)
	for i in range(1, N - 1):
		var k := 0
		for q in 4:
			if S[i][q][0] - lo[q] < S[i][k][0] - lo[k]:
				k = q
		if S[i][k][0] - lo[k] < .025 and S[i - 1][k][0] - lo[k] < .025:
			v[i] = -(S[i][k][1] - S[i - 1][k][1]) / dt_
	v[N - 1] = nat.run
	var known := []
	for i in N:
		if v[i] != null:
			known.append(i)
	for i in N:
		if v[i] == null:
			var a = null
			var b = null
			for j in known:
				if j < i:
					a = j
				elif b == null and j > i:
					b = j
			v[i] = v[b] if a == null else v[a] + (v[b] - v[a]) * (i - a) / float(b - a)
	start_speed = []
	for i in N:
		var s := 0.0
		var c := 0
		for j in range(maxi(0, i - 2), mini(N, i + 3)):
			s += v[j]
			c += 1
		start_speed.append(s / c)

func start_speed_at(t: float) -> float:
	var c := start_speed
	var f := minf(c.size() - 1, maxf(0, t / clips.start.dur * (c.size() - 1)))
	var i := int(f)
	var j := mini(c.size() - 1, i + 1)
	return c[i] + (c[j] - c[i]) * (f - i)

func raw_at(n: String, t: float) -> float:
	var c: Array = turn_raw[n]
	var f := minf(c.size() - 1, t * 60)
	var i := int(f)
	var j := mini(c.size() - 1, i + 1)
	return c[i] + (c[j] - c[i]) * (f - i)

# ———————————— 摆臂叠加层 ————————————
func _fwd() -> Vector3:
	return Vector3(sin(inst.rotation.y), 0, cos(inst.rotation.y))

func arm_frame(S: String) -> Dictionary:
	var d := (wp("Hips") - wp("Neck")).normalized()
	var f := _fwd()
	f = (f - d * f.dot(d)).normalized()
	var a := (wp(S + "ForeArm") - wp(S + "Arm")).normalized()
	return {"th": atan2(a.dot(f), a.dot(d)), "axis": d.cross(f).normalized()}

func arm_swing(g: String, k: float) -> void:
	if k <= 0:
		return
	for i in 2:
		var S: String = ["Left", "Right"][i]
		var lo: float = arm_range[g][i][0]
		var hi: float = arm_range[g][i][1]
		var tgt: float = ARM_BACK[g]
		if tgt >= lo:
			continue
		var fr := arm_frame(S)
		var th2: float = hi - (hi - fr.th) * (hi - tgt) / (hi - lo)
		turn_bone(B[S + "Arm"], fr.axis, (th2 - fr.th) * k)

func solve(axis: Vector3, sh: Vector3, hand: Vector3, L: Vector3, nk: Vector3, c: float, lim: float) -> float:
	var r := hand - sh
	var par := axis * r.dot(axis)
	var perp := r - par
	var a := perp.dot(L)
	var b := axis.cross(r).dot(L)
	var R := Vector2(a, b).length()
	if R < 1e-6:
		return 0.0
	var cc := clampf(c - (sh - nk).dot(L) - par.dot(L), -R, R)
	var base := atan2(b, a)
	var ac := acos(cc / R)
	var best := INF
	for x in [base + ac, base - ac]:
		var y := atan2(sin(x), cos(x))
		if absf(y) < absf(best):
			best = y
	return clampf(best, -lim, lim)

func arm_inward(g: String, k: float) -> void:
	if k <= 0:
		return
	var nk := wp("Neck")
	var d := (wp("Hips") - nk).normalized()
	var f := _fwd()
	f = (f - d * f.dot(d)).normalized()
	var L := d.cross(f).normalized()
	for i in 2:
		var S: String = ["Left", "Right"][i]
		var hi: float = arm_range[g][i][1]
		var lo := minf(arm_range[g][i][0], ARM_BACK[g])
		var mid_ := (lo + hi) / 2
		var th: float = arm_frame(S).th
		var p := clampf((th - mid_) / (hi - mid_), 0, 1)
		if p <= 0:
			continue
		var sh := wp(S + "Arm")
		var side := signf((sh - nk).dot(L))
		var hw := absf((sh - nk).dot(L))
		if ELBOW[g] > 0:
			var el := wp(S + "ForeArm")
			var ua := (el - sh).normalized()
			var hinge := ua.cross(f).normalized()
			if hinge.length_squared() > .5:
				turn_bone(B[S + "ForeArm"], hinge, ELBOW[g] * p * k)
		var lat := func(): return (wp(S + "Hand") - nk).dot(L) * side / hw
		var now: float = lat.call()
		var want: float = now + (minf(now, INWARD[g][i]) - now) * p * k
		if want >= now - 1e-4:
			continue
		var u := (wp(S + "ForeArm") - sh).normalized()
		turn_bone(B[S + "Arm"], u, solve(u, sh, wp(S + "Hand"), L, nk, want * hw * side, .785))
		if lat.call() > want + 1e-3:
			turn_bone(B[S + "Arm"], d, solve(d, sh, wp(S + "Hand"), L, nk, want * hw * side, .35))

func hand_lat(S: String) -> Dictionary:
	var nk := wp("Neck")
	var d := (wp("Hips") - nk).normalized()
	var f := _fwd()
	f = (f - d * f.dot(d)).normalized()
	var L := d.cross(f).normalized()
	var sh := wp(S + "Arm")
	var side := signf((sh - nk).dot(L))
	var hw := absf((sh - nk).dot(L))
	return {"nk": nk, "f": f, "L": L, "sh": sh, "side": side, "hw": hw, "lat": (wp(S + "Hand") - nk).dot(L) * side / hw}

func arm_clamp(k: float) -> void:
	if k <= 0:
		return
	for i in 2:
		var S: String = ["Left", "Right"][i]
		var h := hand_lat(S)
		if h.lat <= lat_max[i]:
			continue
		var want: float = h.lat + (lat_max[i] - h.lat) * k
		turn_bone(B[S + "Arm"], h.f, solve(h.f, h.sh, wp(S + "Hand"), h.L, h.nk, want * h.hw * h.side, .52))

# ———————————— 脚部锁定 ————————————
var legs := []
var _yaw0 = null
const H_ := .012
const REL := .03
const MAXOFF := .12
const SLOW := 1.2

func _foot_setup() -> void:
	legs = []
	for i in 2:
		var s: String = ["Left", "Right"][i]
		legs.append({"up": B[s + "UpLeg"], "kn": B[s + "Leg"], "ft": B[s + "Foot"],
			"pts": [{"id": sole_ids[i].heel, "low": low[i * 2], "prev": null, "lock": null}, {"id": sole_ids[i].toe, "low": low[i * 2 + 1], "prev": null, "lock": null}],
			"w": 0.0, "off": Vector3.ZERO, "rot": Quaternion.IDENTITY})

func _aim_child(bone: int, from: Vector3, to: Vector3) -> void:
	var q := Quaternion(from, to) if from.cross(to).length_squared() > 1e-12 else Quaternion.IDENTITY
	set_world_q(bone, q * world_q(bone))

func lock_feet(dt: float, ground_y: float, moving: bool) -> void:
	var y := inst.rotation.y
	var turned: bool = _yaw0 != null and absf(y - _yaw0) > .02
	_yaw0 = y
	moving = moving and not turned
	for L in legs:
		var C := wp_i(L.ft)
		var foot_q := world_q(L.ft)
		var st := []
		for p in L.pts:
			var v := vertex_world(p.id)
			var sp := 0.0
			if p.prev != null and dt > 0:
				sp = Vector2(v.x - p.prev.x, v.z - p.prev.z).length() / dt
			p.prev = v
			var shown: Vector3 = L.rot * (v - C) + C + L.off * L.w
			st.append({"v": v, "h": v.y - ground_y - p.low, "sp": sp, "shown": shown})
		for k in 2:
			var p: Dictionary = L.pts[k]
			var ok: bool = st[k].h < H_ and st[k].sp < SLOW * (3.0 if moving else 1.0) and not (turned and not moving)
			if p.lock != null and (st[k].h > REL or (turned and not moving)):
				p.lock = null
			elif p.lock == null and ok:
				var lk: Vector3 = st[k].shown
				lk.y = st[k].v.y
				p.lock = lk
		var h: Dictionary = L.pts[0]
		var t: Dictionary = L.pts[1]
		var any: bool = h.lock != null or t.lock != null
		L.w = 1.0 if any else maxf(0.0, L.w - dt / .1)
		var R := Quaternion.IDENTITY
		if h.lock != null and t.lock != null:
			var a: Vector3 = st[1].v - st[0].v
			var b: Vector3 = t.lock - h.lock
			a.y = 0
			b.y = 0
			if a.length_squared() > 1e-8 and b.length_squared() > 1e-8:
				R = Quaternion(a.normalized(), b.normalized())
		var base := 0 if h.lock != null else (1 if t.lock != null else -1)
		if base >= 0:
			var pnt: Vector3 = R * (st[base].v - C) + C
			var off: Vector3 = L.pts[base].lock - pnt
			off.y = 0
			L.off = off
			if off.length() > MAXOFF:
				for p in L.pts:
					p.lock = null
				L.off = Vector3.ZERO
				R = Quaternion.IDENTITY
		L.rot = Quaternion.IDENTITY.slerp(R, L.w)
		if L.w <= 0:
			L.off = Vector3.ZERO
			continue
		var Tt: Vector3 = C + L.off * L.w
		var Ap := wp_i(L.up)
		var Bp := wp_i(L.kn)
		var l1 := Ap.distance_to(Bp)
		var l2 := Bp.distance_to(C)
		var dd := minf(Ap.distance_to(Tt), (l1 + l2) * .999)
		var U := (Tt - Ap).normalized()
		var W := Bp - Ap
		W = (W - U * W.dot(U)).normalized()
		var ca := clampf((l1 * l1 + dd * dd - l2 * l2) / (2 * l1 * dd), -1, 1)
		var sa := sqrt(1 - ca * ca)
		var P := Ap + U * (ca * l1) + W * (sa * l1)
		_aim_child(L.up, (Bp - Ap).normalized(), (P - Ap).normalized())
		Bp = wp_i(L.kn)
		C = wp_i(L.ft)
		_aim_child(L.kn, (C - Bp).normalized(), (Tt - Bp).normalized())
		set_world_q(L.ft, L.rot * foot_q)

func wp_i(i: int) -> Vector3:
	return base_xf() * gx[i].origin

# ———————————— 下摆随动、扭转骨 ————————————
var _secondary_bones := PackedInt32Array()
var hem := []
var tw := []
var _sprev := Vector3.ZERO
var _svel := Vector3.ZERO
var _sfirst := true
var up_h := Vector3.UP
var nt0 = null
var head0 := Quaternion.IDENTITY

func _secondary_setup() -> void:
	pose_at("idle", 0.0)
	lp = orig_p.duplicate()
	lr = orig_r.duplicate()
	ls = orig_s.duplicate()
	_globals()
	if not B.has("Hips"):
		return
	var hq := world_q(B.Hips).inverse()
	up_h = (hq * Vector3.UP).normalized()
	for k in 8:
		if not B.has("hem_%d" % k):
			return
	for k in 8:
		var b: int = B["hem_%d" % k]
		var r: Vector3 = lp[b]
		r = (r - up_h * r.dot(up_h)).normalized()
		hem.append({"b": b, "q0": lr[b], "axis": r.cross(up_h).normalized(), "r": r, "th": 0.0, "w": 0.0})
	for S in ["Left", "Right"]:
		tw.append({"fo": B[S + "ForeArm"], "ha": B[S + "Hand"], "ft": B.get(S + "ForeArmTwist", -1), "ar": B[S + "Arm"], "at": B.get(S + "ArmTwist", -1),
			"h0": lr[B[S + "Hand"]], "a0": lr[B[S + "Arm"]], "ft0": lr[B[S + "ForeArmTwist"]] if B.has(S + "ForeArmTwist") else null, "at0": lr[B[S + "ArmTwist"]] if B.has(S + "ArmTwist") else null})
	if B.has("NeckTwist"):
		nt0 = lr[B.NeckTwist]
	head0 = lr[B.Head]
	# 下摆与扭转骨一起更新，分支若有重叠只计算一次。
	var roots := {}
	for h in hem:
		roots[h.b] = true
	if nt0 != null:
		roots[B.NeckTwist] = true
	for t in tw:
		roots[t.ft] = true
		roots[t.at] = true
	for i in nb:
		if roots.has(i) or (parent[i] >= 0 and _secondary_bones.has(parent[i])):
			_secondary_bones.append(i)

static func twist_angle(d: Quaternion, axis: Vector3) -> float:
	var p := d.x * axis.x + d.y * axis.y + d.z * axis.z
	var t := 2 * atan2(p, d.w)
	if t > PI:
		t -= 2 * PI
	if t < -PI:
		t += 2 * PI
	return t

func secondary(dt: float) -> void:
	if dt <= 0 or hem.size() < 8:
		return
	var a := wp("Hips")
	if _sfirst:
		_sprev = a
		_sfirst = false
	var nv := (a - _sprev) / dt
	var acc := (nv - _svel) / dt
	_svel = nv
	_sprev = a
	if acc.length() > 60:
		acc = acc.normalized() * 60
	var inv := world_q(B.Hips).inverse()
	var acc_h := inv * acc
	var legs_ := []
	for pr in [["LeftUpLeg", "LeftLeg"], ["RightUpLeg", "RightLeg"]]:
		var d := wp(pr[1]) - wp(pr[0])
		var L := d.length()
		if L == 0:
			L = 1
		d = inv * d
		d -= up_h * d.dot(up_h)
		legs_.append(d / L)
	var Kk := 140.0
	var D := 2 * sqrt(Kk) * .6
	for h in hem:
		var push := 0.0
		for l in legs_:
			push = maxf(push, l.dot(h.r))
		var target := minf(.6, push * .9) - clampf(acc_h.dot(h.r) * .018, -.35, .35)
		h.w += (Kk * (target - h.th) - D * h.w) * dt
		h.th += h.w * dt
		h.th = clampf(h.th, -.25, .85)
		lr[h.b] = Quaternion(h.axis, h.th) * h.q0
	if nt0 != null:
		var rel: Quaternion = lr[B.Head] * head0.inverse()
		lr[B.NeckTwist] = Quaternion.IDENTITY.slerp(rel, .5) * nt0
	for t in tw:
		if t.ft >= 0:
			var d: Quaternion = t.h0.inverse() * lr[t.ha]
			var ax: Vector3 = lp[t.ha].normalized()
			var ang := twist_angle(d, t.h0.inverse() * ax)
			lr[t.ft] = t.ft0 * Quaternion((t.ft0.inverse() * ax).normalized(), ang)
		if t.at >= 0:
			var d: Quaternion = t.a0.inverse() * lr[t.ar]
			var ax: Vector3 = lp[t.fo].normalized()
			var ang := twist_angle(d, ax)
			lr[t.at] = t.at0 * Quaternion((t.at0.inverse() * ax).normalized(), -.5 * ang)
	_globals(_secondary_bones)

# ———————————— 每帧 ————————————
## h：{x, z, run, running, intent, look, drive, driveW}（walker 的主角状态）
func update(h: Dictionary, dt: float) -> void:
	var Y: float = level.call(h.x, h.z)
	var speed := 0.0
	var target = null
	if px != null and dt > 0:
		var dx: float = h.x - px
		var dz: float = h.z - pz
		var dd := Vector2(dx, dz).length()
		speed = dd / dt
		if h.intent != null:
			target = atan2(h.intent[0], h.intent[1])
		elif dd > 1e-5:
			target = atan2(dx, dz)
		elif h.look != null:
			var lx: float = h.look[0] - h.x
			var lz: float = h.look[1] - h.z
			if lx * lx + lz * lz > 1e-6:
				target = atan2(lx, lz)
	px = h.x
	pz = h.z
	var moving: bool = h.run and (speed > .05 or h.driveW > 0)
	var gait := "run" if h.running else "walk"
	var err := 0.0 if target == null else fposmod(target - yaw + PI, 2 * PI) - PI
	if moving and gait == "run" and w == 0 and one == null:
		_play("start", {})
	if not moving and was_moving and h.running and (one == null or one.n != "stop"):
		_play("stop", {})
	if moving and was_moving and w > .5 and gait == "run" and absf(err) > 2.36 and (one == null or not String(one.n).begins_with("turn")):
		var wr := func(x): return fposmod(x + PI, 2 * PI) - PI
		var n := "turn_cw"
		if absf(wr.call(err - turn_raw.turn_ccw[-1])) < absf(wr.call(err - turn_raw.turn_cw[-1])):
			n = "turn_ccw"
		_play(n, {"y0": yaw, "dir": yaw + err, "t": 0.0})
	if one != null and ((one.n == "stop" and moving) or (one.n == "start" and (not moving or gait != "run"))):
		one.cancel = true
	if one != null and String(one.n).begins_with("turn") and not one.cancel:
		one.t += dt
		one.peak = maxf(one.get("peak", 0.0), one.ow)
		yaw = one.y0 + raw_at(one.n, one.t) * one.peak
	elif target != null:
		yaw += clampf(err, -TURN * dt, TURN * dt)
	if moving and w == 0 and gait == "walk":
		A.walk.time = pass_t
	w = clampf(w + (1.0 if moving else -1.0) * dt / FADE, 0, 1)
	if one != null:
		var D: float = clips[one.n].dur
		var left: float = D - A[one.n].time
		var out: bool = one.cancel or left <= FADE
		if not one.handed and not one.cancel and left <= FADE and ONE[one.n].has("entry") and moving:
			A.run.time = ONE[one.n].entry
			one.handed = true
		if out:
			one.ow = minf(one.ow, one.ow - dt / FADE if one.cancel else left / FADE)
		else:
			one.ow = minf(1, one.ow + dt / ONE[one.n].fin)
		one.ow = maxf(0, one.ow)
		if out and one.ow <= 0:
			A[one.n].weight = 0.0
			act_stop(one.n)
			one = null
	for f in fading:
		f.ow = maxf(0, f.ow - dt / FADE)
		A[f.n].weight = f.ow
		if f.ow <= 0:
			A[f.n].weight = 0.0
			act_stop(f.n)
	fading = fading.filter(func(f): return f.ow > 0)
	var ow: float = one.ow if one != null else 0.0
	var fs := 0.0
	for f in fading:
		fs += f.ow
	var ov := minf(1, ow + fs)
	var loop := "run" if gait == "run" else "walk"
	var other := "walk" if gait == "run" else "run"
	A[loop].weight = w * (1 - ov)
	A[other].weight = 0.0
	A.idle.weight = (1 - w) * (1 - ov)
	if one != null:
		A[one.n].weight = ow
	if moving:
		A[loop].ts = speed / nat[gait]
	var lead = null
	if one != null and ow >= w * (1 - ow):
		lead = one.n
	elif w > 0:
		lead = gait
	var t0: float = A[lead].time if lead != null else 0.0
	mixer_update(dt)
	if lead != null and (moving or lead == "stop"):
		var D: float = clips[lead].dur
		var loopy: bool = lead == gait
		var adv: float = fposmod(A[lead].time - t0, D) if loopy else A[lead].time - t0
		for s in hits[lead]:
			var d: float = fposmod(s - t0, D) if loopy else s - t0
			if d > 0 and d <= adv:
				steps += 1
				on_step.call()
	was_moving = moving
	inst.position = Vector3(h.x, Y - float(info._ground) * scale, h.z)
	inst.rotation = Vector3(0, yaw, 0)
	inst.scale = Vector3.ONE * scale
	var driving: bool = one != null and not one.cancel and (one.n == "start" or String(one.n).begins_with("turn"))
	if driving and one.n == "start":
		var v := start_speed_at(A.start.time)
		var r: float = atan2(h.intent[0], h.intent[1]) if h.intent != null else yaw
		h.drive = [sin(r) * v, cos(r) * v]
	elif driving:
		var sp: Array = info[one.n].speed
		var f := minf(sp.size() - 1, A[one.n].time * 60)
		var i := int(f)
		var j := mini(sp.size() - 1, i + 1)
		var v: float = nat.run * (sp[i] + (sp[j] - sp[i]) * (f - i))
		h.drive = [sin(one.dir) * v, cos(one.dir) * v]
	else:
		h.drive = null
	h.driveW = one.ow if driving else 0.0
	if debug_arm:
		var k: float = w * (1 - (one.ow if one != null else 0.0))
		arm_swing(gait, k)
		arm_inward(gait, k)
		if one != null and one.n != "stop":
			arm_clamp(one.ow)
	if debug_foot:
		lock_feet(dt, inst.position.y, moving)
	# One-shot upper-body choreography shares skinning, twist and shadow passes.
	# Keep unkeyed rotations from accumulating on the following frame.
	if story_pose.is_valid():
		var idle := lr.duplicate()
		var base_position := lp.duplicate()
		story_pose.call(self)
		secondary(dt)
		_commit()
		lr=idle
		lp=base_position
	else:
		secondary(dt)
		_commit()
	var names := ["LeftFoot", "LeftToeBase", "RightFoot", "RightToeBase"]
	for i in 4:
		var v := wp(names[i])
		sole_uniform.call(i, Vector3(v.x, v.z, maxf(0, v.y - Y - .05)))

func _play(n: String, extra: Dictionary) -> void:
	fading = fading.filter(func(f): return f.n != n)
	if one != null:
		fading.append(one)
	act_reset(n)
	act_play(n)
	A[n].weight = 0.0
	one = {"n": n, "ow": 0.0, "cancel": false, "handed": false}
	one.merge(extra)

func _commit() -> void:
	for i in nb:
		sk.set_bone_pose_position(i, lp[i])
		sk.set_bone_pose_rotation(i, lr[i])
		sk.set_bone_pose_scale(i, ls[i])

func gait_state() -> Dictionary:
	return {"w": w, "one": one}
