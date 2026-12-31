class_name NpcPlacer
extends RefCounted
## 场景人物 3D 模型（按 game/world/sNNN/npcs.json，源自场景人物线的 npc-manifest.json）：
## 摆放同 npc3d.js place()：模型包围盒底面中心落在 (gx+dx, 地面, gz+dz)，总高缩放到 height 格，绕 y 转 yaw；
## 用场景同一套 HERO3D 着色（主画面 / 深度 / 阴影替身 / 切透 / 倒影）。
## 在场判定：事件当前贴图仍在 hide_pics 里 → 在场（apply_event_pics）。

static func place(view, cfg: Dictionary, holder: Node3D) -> Dictionary:
	var out := {}
	for p in cfg.placements:
		if p.get("model") == null:
			continue
		var scene: PackedScene = load(view.actor_path(cfg.models[p.model]))   # 手机精简档换手机版模型
		if scene == null:
			push_error("场景人物模型缺失：" + str(p.model))
			continue
		var root: Node3D = scene.instantiate()
		var wrap := Node3D.new()
		wrap.name = str(p.key)
		holder.add_child(wrap)
		wrap.add_child(root)
		# 包围盒（模型自身坐标，含节点变换）
		var box := AABB()
		var first := true
		for mi in root.find_children("*", "MeshInstance3D", true, false):
			var xf: Transform3D = root.global_transform.affine_inverse() * mi.global_transform if root.is_inside_tree() else _rel(root, mi)
			var b: AABB = xf * mi.get_aabb()
			box = b if first else box.merge(b)
			first = false
		var c := box.get_center()
		root.position = Vector3(-c.x, -box.position.y, -c.z)
		var k: float = float(p.height) / maxf(box.size.y, 1e-6)
		var x: float = float(p.gx) + float(p.get("dx", 0.0))
		var z: float = float(p.gz) + float(p.get("dz", 0.0))
		wrap.transform = Transform3D(Basis(Vector3.UP, float(p.yaw)).scaled(Vector3.ONE * k), Vector3(x, view.ground(x, z) + float(p.get("lift", 0.0) if p.get("lift") != null else 0.0), z))   # lift：坐在台基等高处的离地抬高（格）
		view._dress(root, [], false)
		## hide_pics 转成整数：JSON 读进来是小数，apply_event_pics 用 int(pic) in hide_pics 比较，小数永远不等（2026-12-17 内核接入时修）
		var hp := []
		for v in p.get("hide_pics", []):
			hp.append(int(v))
		## 按条目键存：同一事件可挂多个模型（一桌食客、剧情前后换人），按事件号存会互相覆盖
		out[str(p.get("key", "%d-%d" % [int(p.ev), out.size()]))] = {"node": wrap, "hide_pics": hp, "name": p.get("name", ""), "ev": int(p.ev), "gx": float(p.gx), "gz": float(p.gz)}
	return out

static func _rel(root: Node3D, n: Node3D) -> Transform3D:
	var t := Transform3D.IDENTITY
	var cur: Node = n
	while cur != root and cur != null:
		if cur is Node3D:
			t = (cur as Node3D).transform * t
		cur = cur.get_parent()
	return t
