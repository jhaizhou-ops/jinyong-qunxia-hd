extends RefCounted
## 场景网格按空间切块（渲染减负专项 2026-12-20）：让主画面、深度、切透两遍、倒影的视锥裁剪生效，画面零变化。
## 起因：场景导出时合并成十来个大网格，包围盒覆盖全景，又为顶点位移（风、转向卡片）设了 16384 的裁剪余量，等于不裁剪；
##   实测镜头只看得到全景三角形的 3–7%，切透块不到 1%，其余顶点每帧白算（work/perf/报告.md 第 13 节）。
## 做法：按水平 CELL×CELL 格子（三角形重心所在格）把一个表面拆成多块；每块只带自己用到的顶点，
##   顶点与属性字节原样拷贝（压缩格式的坐标以表面 AABB 为基准，各块沿用原 AABB 作解压基准，数值逐位不变），三角形保持原顺序；
##   裁剪范围 = 块内每个顶点「位置 ± 位移上限」的包围（位移上限按 CUSTOM1.y 风强度、CUSTOM2.xyz 卡片偏移逐顶点算），再外扩 MARGIN。
## 不缓存：全部 190 景的块存盘要 2 GB 以上。由 scene_view 在后台线程切，切好再把整网格实例原地换成块（画面逐像素相同，见报告第 13 节），块随场景释放。
## 线程：read() 在主线程读表面数据；split() 只处理字节、新建 ArrayMesh，可在后台线程跑，不碰场景树。
const CELL := 6.0
const MARGIN := 0.05   # 位移已逐顶点算进每块范围，这里只留浮点余量
const MIN_TRIS := 8000
const BIG_TRIS := 6000   # 已预拆成多表面的网格：单个表面仍超过这个数就再按方格切（预拆受 256 表面上限约束，大景的方格被放大到 12–24 米，一块能有 14 万三角形，等于没切；发热专项 2026-12-22）
## 顶点着色器里会按 CUSTOM2.xyz 平移顶点的材质号（转向卡片、树冠、灌木、河边牌子）；其余材质的 CUSTOM2 是法线，不产生位移
const CARD_KINDS := [31, 87, 88, 89, 202]
## 与 CUSTOM1.y 风强度无关、自己会摆的材质号（旗帜、门帘、布幔）
const FLAG_KINDS := [42, 45, 59, 66, 129, 226]

## 返回 [[ArrayMesh, AABB(网格本地坐标，未外扩)], ...]；不适合切的返回空数组（调用方照用原网格）
## 主线程调用：读出网格各表面的原始数据（RenderingServer.mesh_get_surface 要同步主线程，不能放进后台任务）
static func read(mesh: Mesh) -> Array:
	var out := []
	if mesh == null:
		return out
	for si in mesh.get_surface_count():
		out.append(RenderingServer.mesh_get_surface(mesh.get_rid(), si))
	return out

## 一个表面的全部三角形顶点（每 3 个一组，网格本地坐标）。手机精简件是压缩坐标、没有法线，引擎的 surface_get_arrays 读出来是空的，只能自己解
static func triangles(d: Dictionary) -> PackedVector3Array:
	var out := PackedVector3Array()
	var vb: PackedByteArray = d.vertex_data
	var ib: PackedByteArray = d.get("index_data", PackedByteArray())
	var vc: int = d.vertex_count
	var n: int = d.get("index_count", 0)
	var packed := bool(int(d.format) & Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
	var stride := 8 if packed else 12
	var box: AABB = d.aabb
	var wide := n > 0 and ib.size() / n == 4
	out.resize(n if n > 0 else vc)
	for i in out.size():
		var o := stride * ((ib.decode_u32(4 * i) if wide else ib.decode_u16(2 * i)) if n > 0 else i)
		if packed: out[i] = box.position + Vector3(vb.decode_u16(o), vb.decode_u16(o + 2), vb.decode_u16(o + 4)) / 65535.0 * box.size
		else: out[i] = Vector3(vb.decode_float(o), vb.decode_float(o + 4), vb.decode_float(o + 8))
	return out

## 后台线程可调用：只处理 read() 给的字节，不碰渲染服务器的读接口
static func split(surfaces: Array) -> Array:
	if surfaces.is_empty():
		return []
	# 手机精简件已在生成时按方格拆成多表面（world/tools/compact_mesh.gd，修 z-fighting）：每个表面就是一块，只算裁剪范围
	var many := surfaces.size() > 1
	var out := []
	var tris := 0
	for d: Dictionary in surfaces:
		var pieces := _surface(d, many and int(d.get("index_count", 0)) / 3 <= BIG_TRIS)
		if pieces.is_empty():
			return []
		tris += int(d.get("index_count", 0)) / 3
		for c in pieces:
			var one := ArrayMesh.new()
			one.set("_surfaces", [c[0]])
			out.append([one, c[1]])
	if tris < MIN_TRIS or out.size() <= 1:
		return []
	return out

## 一个表面切成的块 [[表面字典, 裁剪 AABB], ...]；布局不符返回空。whole：整个表面算一块（已预先拆好的多表面网格）
static func _surface(d: Dictionary, whole: bool) -> Array:
	var fmt: int = d.get("format", 0)
	if d.get("primitive", -1) != Mesh.PRIMITIVE_TRIANGLES:
		return []
	if fmt & (Mesh.ARRAY_FORMAT_BONES | Mesh.ARRAY_FORMAT_WEIGHTS) or not (d.get("skin_data", PackedByteArray()) as PackedByteArray).is_empty():
		return []
	if not (d.get("blend_shape_data", PackedByteArray()) as PackedByteArray).is_empty() or not (d.get("lods", []) as Array).is_empty():
		return []
	var ic: int = d.get("index_count", 0)
	var vc: int = d.get("vertex_count", 0)
	if ic < 3 or vc <= 0:
		return []
	# 只切已知的两种布局：
	#   手机精简件：压缩坐标 8 字节 + UV + CUSTOM0/1/2 各 RGBA 半精度（每顶点属性 28 字节：UV 4、C0 8、C1 8、C2 8）
	#   完整件（苍龙二十多景的地形）：浮点坐标 12 字节 + UV + CUSTOM0/1/2 各 RGB 浮点（44 字节：UV 8、C0 12、C1 12、C2 12）
	# 位移上限要读 CUSTOM1.y（风强度）与 CUSTOM2.xyz（卡片偏移），布局不符就不切
	var want := Mesh.ARRAY_FORMAT_VERTEX | Mesh.ARRAY_FORMAT_TEX_UV | Mesh.ARRAY_FORMAT_CUSTOM0 | Mesh.ARRAY_FORMAT_CUSTOM1 | Mesh.ARRAY_FORMAT_CUSTOM2 | Mesh.ARRAY_FORMAT_INDEX
	var packed := bool(fmt & Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
	var kind := Mesh.ARRAY_CUSTOM_RGBA_HALF if packed else Mesh.ARRAY_CUSTOM_RGB_FLOAT
	if fmt & 0x1fff != want or (fmt >> Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) & 7 != kind or (fmt >> Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT) & 7 != kind or (fmt >> Mesh.ARRAY_FORMAT_CUSTOM2_SHIFT) & 7 != kind:
		return []
	var vb: PackedByteArray = d.vertex_data
	var ab: PackedByteArray = d.get("attribute_data", PackedByteArray())
	var ib: PackedByteArray = d.index_data
	if vb.size() != vc * (8 if packed else 12) or ab.size() != vc * (28 if packed else 44) or ib.size() % ic != 0:
		return []
	var box: AABB = d.aabb
	return _cut(d, vb, ab, ib, vc, ic, box, whole, packed)

static func _cut(d: Dictionary, vb: PackedByteArray, ab: PackedByteArray, ib: PackedByteArray, vc: int, ic: int, box: AABB, whole: bool, packed: bool) -> Array:
	var vstride := vb.size() / vc
	var astride := ab.size() / vc
	var iw := ib.size() / ic
	var idx := PackedInt32Array()
	idx.resize(ic)
	if iw == 2:
		for i in ic: idx[i] = ib.decode_u16(2 * i)
	else:
		for i in ic: idx[i] = ib.decode_u32(4 * i)
	# 顶点坐标（压缩格式：3×u16 以 AABB 归一化）
	var px := PackedFloat32Array(); px.resize(vc)
	var py := PackedFloat32Array(); py.resize(vc)
	var pz := PackedFloat32Array(); pz.resize(vc)
	var raw := PackedFloat32Array() if packed else vb.to_float32_array()
	if not packed:
		for i in vc:
			px[i] = raw[3 * i]; py[i] = raw[3 * i + 1]; pz[i] = raw[3 * i + 2]
	else: for i in vc:
		px[i] = box.position.x + vb.decode_u16(8 * i) / 65535.0 * box.size.x
		py[i] = box.position.y + vb.decode_u16(8 * i + 2) / 65535.0 * box.size.y
		pz[i] = box.position.z + vb.decode_u16(8 * i + 4) / 65535.0 * box.size.z
	# 每顶点位移上限（顶点着色器 v2/surfaces/depth/vertex.gdshaderinc 的 lab_wind、转向卡片、河边牌子、旗帜门帘）：
	#   卡片偏移旋转不改长度、牌子竖起最多放大 1.34 → 1.4×|CUSTOM2.xyz|；风位移 ≤ 2.1×flex → 2.5×|CUSTOM1.y|；旗帜、门帘与 flex 无关的摆动 ≤ 0.2 → +0.3
	#   只有 CARD_KINDS 与灌木、落花（130–225）的 CUSTOM2 是位置偏移，别的材质那里存的是单位法线：
	#   原来一律当偏移算，每块四周白白胖出 1.7 米，2.5 米宽的切透块也要画进一大圈（发热专项 2026-12-22）
	var disp := PackedFloat32Array(); disp.resize(vc)
	var attr := PackedFloat32Array() if packed else ab.to_float32_array()
	for i in vc:
		var o := 28 * i
		var k := roundi(ab.decode_half(o + 12) if packed else attr[11 * i + 5])
		var flex := absf(ab.decode_half(o + 14) if packed else attr[11 * i + 6])
		disp[i] = 2.5 * flex + (0.3 if k in FLAG_KINDS else 0.02)
		if (k >= 130 and k < 226) or k in CARD_KINDS:
			var axis := Vector3(ab.decode_half(o + 20), ab.decode_half(o + 22), ab.decode_half(o + 24)) if packed else Vector3(attr[11 * i + 8], attr[11 * i + 9], attr[11 * i + 10])
			disp[i] += 1.4 * axis.length() + 0.3
	# 三角形按重心落格（保持原顺序）
	var nx := 1 if whole else maxi(1, ceili(box.size.x / CELL))
	var nz := 1 if whole else maxi(1, ceili(box.size.z / CELL))
	var cells := {}
	for t in ic / 3:
		var a := idx[3 * t]; var b := idx[3 * t + 1]; var c := idx[3 * t + 2]
		var cx := clampi(floori(((px[a] + px[b] + px[c]) / 3.0 - box.position.x) / CELL), 0, nx - 1)
		var cz := clampi(floori(((pz[a] + pz[b] + pz[c]) / 3.0 - box.position.z) / CELL), 0, nz - 1)
		var k := cz * nx + cx
		if not cells.has(k): cells[k] = []   # 普通 Array（引用）：PackedInt32Array 是值类型，取出再 append 改不到原数组
		cells[k].append(t)
	var out := []
	var keys := cells.keys()
	keys.sort()
	var remap := PackedInt32Array(); remap.resize(vc)
	for k in keys:
		var tris: Array = cells[k]
		remap.fill(-1)
		var nvb := PackedByteArray()
		var nab := PackedByteArray()
		var nidx := PackedInt32Array()
		var n := 0
		var lo := Vector3(INF, INF, INF); var hi := -lo
		for t in tris:
			for j in 3:
				var v := idx[3 * t + j]
				if remap[v] < 0:
					remap[v] = n
					n += 1
					nvb.append_array(vb.slice(vstride * v, vstride * v + vstride))
					if astride > 0: nab.append_array(ab.slice(astride * v, astride * v + astride))
					var p := Vector3(px[v], py[v], pz[v])
					var e := Vector3.ONE * disp[v]
					lo = lo.min(p - e); hi = hi.max(p + e)
				nidx.append(remap[v])
		var nib := PackedByteArray()
		if n <= 65535:
			nib.resize(nidx.size() * 2)
			for i in nidx.size(): nib.encode_u16(2 * i, nidx[i])
		else:
			nib.resize(nidx.size() * 4)
			for i in nidx.size(): nib.encode_u32(4 * i, nidx[i])
		var s := {
			"format": d.format, "primitive": d.primitive,
			"vertex_data": nvb, "attribute_data": nab, "vertex_count": n,
			"index_data": nib, "index_count": nidx.size(),
			"aabb": d.aabb,   # 解压基准：沿用原表面 AABB，坐标字节不变
			"uv_scale": d.get("uv_scale", Vector4()),
		}
		lo.y = minf(lo.y, -0.25)   # 5、46 号景的墙按视角往下压到地面（只降不升）
		out.append([s, AABB(lo, hi - lo)])
	return out
