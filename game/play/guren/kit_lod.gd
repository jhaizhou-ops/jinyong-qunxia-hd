extends RefCounted
## 给熊猫件挂上远近精简层级（panda_lod.json 由 tools/pack/panda_lod.gd 烘；发热专项 2026-12-22）。
## 引擎按「误差小于 1 像素」自动选层级：阴影图、远镜头用精简的，拉近仍是原件。顶点、材质、骨骼都不动，只多几份索引。
const TABLE := "res://play/guren/panda_lod.json"
static var _table := {}

static func ready(mesh: Mesh, tag: String) -> Mesh:
	if not mesh is ArrayMesh or mesh.has_meta("lod_ready"): return mesh
	mesh.set_meta("lod_ready", true)
	if _table.is_empty(): _table = JSON.parse_string(FileAccess.get_file_as_string(TABLE))
	var row: Dictionary = _table.get(tag, {})
	if row.is_empty() or mesh.get_surface_count() != 1: return mesh
	## 索引对不上原件（资源包换过模型）就不挂，照原样画
	if mesh.surface_get_array_len(0) != int(row.vertices) or mesh.surface_get_array_index_len(0) != int(row.indices): return mesh
	var surfaces: Array = mesh.get("_surfaces")
	var lods := []
	for l in row.lods:
		lods.append(float(l[0]))
		lods.append(Marshalls.base64_to_raw(l[2]).decompress(int(l[1]), FileAccess.COMPRESSION_ZSTD))
	surfaces[0]["lods"] = lods
	mesh.set("_surfaces", surfaces)
	return mesh
