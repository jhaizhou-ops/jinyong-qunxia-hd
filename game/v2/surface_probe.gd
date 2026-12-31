extends RefCounted
## 进场时检查一次已渲染的主画面和同机位辅助深度。只读回两张并排的缩略图。
const GRID := Vector2i(48, 32)
const SIZE := Vector2i(GRID.x * 2, GRID.y)
const SKIP := {"failed": false, "reason": "unavailable"}

static func check(view) -> Dictionary:
	if DisplayServer.get_name() == "headless" or not is_instance_valid(view) or not view.is_inside_tree():
		return SKIP
	# 先让刚挂树的相机画完一帧。探针是临时子节点，切场景时随父节点销毁。
	await RenderingServer.frame_post_draw
	if not is_instance_valid(view) or not view.is_inside_tree() or view.is_queued_for_deletion():
		return SKIP
	var main: SubViewport = view.main_vp
	var aux: SubViewport = view.aux_vp
	var size := main.size
	if size != aux.size or size.x < GRID.x or size.y < GRID.y:
		return SKIP
	var clear: Color = view.cam_main.environment.background_color.srgb_to_linear()
	var probe := SubViewport.new()
	probe.size = SIZE
	probe.use_hdr_2d = true
	probe.disable_3d = true
	probe.render_target_update_mode = SubViewport.UPDATE_ONCE
	for source in [main, aux]:
		var rect := TextureRect.new()
		rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		rect.texture = source.get_texture()
		rect.size = Vector2(GRID)
		rect.position.x = GRID.x if source == aux else 0
		probe.add_child(rect)
	view.add_child(probe)
	await RenderingServer.frame_post_draw
	if not is_instance_valid(probe):
		return SKIP
	probe.queue_free()
	if not probe.is_inside_tree() or view.is_queued_for_deletion() or size != main.size or size != aux.size:
		return SKIP
	return _analyze(probe.get_texture().get_image(), clear, _expects_ground(view))

# 两层都空时，只有镜头附近有可走地面且静态网格可见才有足够依据。
static func _expects_ground(view) -> bool:
	if not view.walker:
		return false
	var walk: String = view.walker.walkable
	if walk.length() != 4096:
		return false
	var cells := 0
	for z in range(roundi(view.S.z) - 2, roundi(view.S.z) + 3):
		for x in range(roundi(view.S.x) - 2, roundi(view.S.x) + 3):
			if x >= 0 and x < 64 and z >= 0 and z < 64 and walk[z * 64 + x] == "1":
				cells += 1
	if cells < 3:
		return false
	for mesh in view.geo_nodes.values():
		if is_instance_valid(mesh) and mesh.visible:
			return true
	return false

static func _analyze(image: Image, clear: Color, expects_ground: bool) -> Dictionary:
	if image == null or image.get_size() != SIZE:
		return SKIP
	# HDR 主画面按线性值与相机清屏色比较，给半精度和移动端浮点格式留量化余量。
	var tolerance := maxf(.00025, maxf(clear.r, maxf(clear.g, clear.b)) * .025)
	var painted := 0
	var terrain := 0
	var nearest := 1.0
	var farthest := 0.0
	var actors := 0
	var empty := 0
	for y in GRID.y:
		for x in GRID.x:
			var c := image.get_pixel(x, y)
			var d := image.get_pixel(x + GRID.x, y)
			if not is_finite(c.r + c.g + c.b + d.r + d.g + d.b):
				return SKIP
			var visible := (absf(c.r - clear.r) > tolerance
				or absf(c.g - clear.g) > tolerance
				or absf(c.b - clear.b) > tolerance)
			if visible:
				painted += 1
			# 辅助图 R/G 为深度，B 为材质标记，人物为 .4，清屏色为洋红。
			if d.r > .99 and d.g < .01 and d.b > .99:
				empty += 1
			elif d.r > .01 and d.r < .99:
				if d.b > .98:
					terrain += 1
					nearest = minf(nearest, d.r)
					farthest = maxf(farthest, d.r)
				elif visible and absf(d.b - .4) < .02:
					actors += 1
	var count := GRID.x * GRID.y
	var reason := ""
	if painted <= count * .04:
		# 全色占位纹理也可能碰巧有 B=1，需有真实的近远深度变化。
		if terrain >= count * .4 and farthest - nearest >= 1.0 / 256.0:
			reason = "main_clear_with_depth"
		elif expects_ground and actors > 0 and empty >= count * .96 and terrain <= count * .01:
			reason = "only_actors"
	return {"failed": not reason.is_empty(), "reason": reason, "painted": painted, "terrain": terrain, "actors": actors}
