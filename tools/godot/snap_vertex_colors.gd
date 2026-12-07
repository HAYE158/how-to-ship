@tool
extends SceneTree
## 顶点色统一调色板吸附工具（对照 docs/小型动物模型规范.md v0.2 §8）。
##
## 用途：
##   1) 命令行批处理 / 单文件运行（绝不覆盖源文件，需指定 --out 或 --dry-run）：
##        Godot_v4.7.2-stable_win64_console.exe --headless --path . \
##          --script res://tools/godot/snap_vertex_colors.gd -- \
##          res://assets/动物/fox.tscn --dry-run
##
##        Godot_v4.7.2-stable_win64_console.exe --headless --path . \
##          --script res://tools/godot/snap_vertex_colors.gd -- \
##          res://assets/动物/fox.tscn --out res://tmp/fox_snapped.tscn --metric weighted
##
##   2) 在编辑器 @tool 脚本中复用静态方法：
##        const Snapper = preload("res://tools/godot/snap_vertex_colors.gd")
##        var stats: Dictionary = Snapper.snap_scene_node(root_node, true)
##
## 注意：顶部 PALETTE 与 res://assets/materials/stylized_palette.tres 保持严格一致（24 色）。

const PALETTE_RESOURCE_PATH: String = "res://assets/materials/stylized_palette.tres"

# 24 色海岛低多边形暖调实用调色板（sRGB），与 stylized_palette.tres 完全一致
const PALETTE: Array[Color] = [
	# A. 海洋与天空 / UI 强调
	Color("#19292f"), # 00 deep_sea_steel  深海钢蓝
	Color("#335461"), # 01 harbor_slate    港湾青灰
	Color("#9ce8d3"), # 02 mint_seafoam    薄荷青
	Color("#c8dce4"), # 03 sea_salt_gray   海盐灰
	# B. 沙滩、礁石与营地基础
	Color("#e6cfa8"), # 04 warm_sand       沙暖米
	Color("#c4a678"), # 05 wet_sand        湿沙卡其
	Color("#8b9294"), # 06 sea_rock_light  海岩浅灰
	Color("#4e5659"), # 07 sea_rock_dark   海岩深灰
	# C. 木材与金属
	Color("#ffd58c"), # 08 warm_brass      暖金黄铜
	Color("#c97b38"), # 09 amber_rust      琥珀锈铜
	Color("#9c744f"), # 10 driftwood_brown 漂流木棕
	Color("#523826"), # 11 walnut_dark     胡桃暗棕
	# D. 植被与海岛地貌
	Color("#8bc45a"), # 12 meadow_fresh    草地嫩绿
	Color("#4f8c46"), # 13 island_leaf     岛叶翠绿
	Color("#2c5938"), # 14 pine_deep       苍松深绿
	Color("#8a8f4c"), # 15 dry_olive       枯草橄榄
	# E. 沙滩生物与暖色点缀
	Color("#d95830"), # 16 crab_orange     红蟹橘
	Color("#9e2f28"), # 17 crimson_shell   绯红甲壳
	Color("#f09086"), # 18 coral_pink      珊瑚粉
	Color("#f5ebd6"), # 19 shell_cream     贝壳乳白
	# F. 动物毛皮与中性明暗
	Color("#b85d2e"), # 20 fur_russet      兽毛赤棕
	Color("#8c6244"), # 21 fur_tawny       兽毛暖棕
	Color("#d4d6d2"), # 22 fur_silver      兽毛银白
	Color("#232629"), # 23 charcoal_black  炭黑
]

const PALETTE_NAMES: Array[String] = [
	"deep_sea_steel", "harbor_slate", "mint_seafoam", "sea_salt_gray",
	"warm_sand", "wet_sand", "sea_rock_light", "sea_rock_dark",
	"warm_brass", "amber_rust", "driftwood_brown", "walnut_dark",
	"meadow_fresh", "island_leaf", "pine_deep", "dry_olive",
	"crab_orange", "crimson_shell", "coral_pink", "shell_cream",
	"fur_russet", "fur_tawny", "fur_silver", "charcoal_black",
]


func _initialize() -> void:
	call_deferred("_run_cli")


func _run_cli() -> void:
	var user_args: PackedStringArray = OS.get_cmdline_user_args()
	if user_args.is_empty():
		_print_usage()
		quit(0)
		return

	var input_arg: String = ""
	var out_arg: String = ""
	var dry_run: bool = false
	var weighted_srgb: bool = true
	var i: int = 0
	while i < user_args.size():
		var tok: String = user_args[i]
		if tok == "--help" or tok == "-h":
			_print_usage()
			quit(0)
			return
		elif tok == "--dry-run":
			dry_run = true
		elif tok == "--out":
			if i + 1 >= user_args.size():
				push_error("[snap_vertex_colors] --out 缺少目标路径参数")
				quit(2)
				return
			i += 1
			out_arg = user_args[i]
		elif tok == "--metric":
			if i + 1 >= user_args.size():
				push_error("[snap_vertex_colors] --metric 缺少参数（weighted | euclidean）")
				quit(2)
				return
			i += 1
			var m_val: String = user_args[i].to_lower()
			if m_val == "weighted":
				weighted_srgb = true
			elif m_val == "euclidean":
				weighted_srgb = false
			else:
				push_error("[snap_vertex_colors] 不支持的 --metric: %s（可选 weighted | euclidean）" % m_val)
				quit(2)
				return
		elif tok.begins_with("-"):
			push_error("[snap_vertex_colors] 未知参数: " + tok)
			quit(2)
			return
		elif input_arg.is_empty():
			input_arg = tok
		else:
			push_error("[snap_vertex_colors] 多余的位置参数: " + tok)
			quit(2)
			return
		i += 1

	if input_arg.is_empty():
		push_error("[snap_vertex_colors] 请指定输入 .tscn 或 ArrayMesh 资源路径")
		_print_usage()
		quit(2)
		return

	if not dry_run and out_arg.is_empty():
		push_error("[snap_vertex_colors] 禁止覆盖源文件！请指定 --out <输出路径> 或使用 --dry-run")
		quit(2)
		return

	var in_res_path: String = _normalize_path(input_arg)
	var in_abs: String = _canonical_abs(in_res_path)
	if not FileAccess.file_exists(in_abs):
		push_error("[snap_vertex_colors] 找不到输入文件: " + input_arg)
		quit(2)
		return

	var out_res_path: String = ""
	if not dry_run:
		out_res_path = _normalize_path(out_arg)
		var out_abs: String = _canonical_abs(out_res_path)
		if in_abs.to_lower() == out_abs.to_lower():
			push_error("[snap_vertex_colors] 拒绝覆盖源文件！输入与 --out 路径相同: " + in_abs)
			quit(2)
			return

	var res: Resource = ResourceLoader.load(in_res_path)
	if res == null:
		push_error("[snap_vertex_colors] 无法加载资源: " + in_res_path)
		quit(1)
		return

	var metric_label: String = "weighted(redmean sRGB)" if weighted_srgb else "euclidean(sRGB)"
	var mode_tag: String = "DRY-RUN" if dry_run else "WRITE"

	if res is PackedScene:
		var packed_in: PackedScene = res as PackedScene
		var inst: Node = packed_in.instantiate()
		if inst == null:
			push_error("[snap_vertex_colors] 场景实例化失败: " + in_res_path)
			quit(1)
			return
		var stats: Dictionary = snap_scene_node(inst, weighted_srgb)
		_print_stats(mode_tag, in_res_path, out_res_path, metric_label, stats)
		if not dry_run:
			_ensure_parent_dir(out_res_path)
			var packed_out: PackedScene = PackedScene.new()
			var pack_err: Error = packed_out.pack(inst)
			if pack_err != OK:
				inst.free()
				push_error("[snap_vertex_colors] PackedScene.pack 失败，错误码: %d" % pack_err)
				quit(1)
				return
			var save_err: Error = ResourceSaver.save(packed_out, out_res_path)
			if save_err != OK:
				inst.free()
				push_error("[snap_vertex_colors] 保存失败 (%s)，错误码: %d" % [out_res_path, save_err])
				quit(1)
				return
		inst.free()
		quit(0)
	elif res is ArrayMesh:
		var src_mesh: ArrayMesh = res as ArrayMesh
		var result: Dictionary = snap_array_mesh(src_mesh, weighted_srgb)
		var stats_m: Dictionary = {
			"mesh_nodes": 1,
			"array_meshes": 1,
			"surfaces_total": int(result["surfaces_total"]),
			"surfaces_snapped": int(result["surfaces_snapped"]),
			"vertices_total": int(result["vertices_total"]),
			"vertices_changed": int(result["vertices_changed"]),
			"max_delta": float(result["max_delta"]),
			"palette_hits": result["palette_hits"],
		}
		_print_stats(mode_tag, in_res_path, out_res_path, metric_label, stats_m)
		if not dry_run:
			_ensure_parent_dir(out_res_path)
			var out_mesh: ArrayMesh = result["mesh"] as ArrayMesh
			var save_err2: Error = ResourceSaver.save(out_mesh, out_res_path)
			if save_err2 != OK:
				push_error("[snap_vertex_colors] 保存 ArrayMesh 失败 (%s)，错误码: %d" % [out_res_path, save_err2])
				quit(1)
				return
		quit(0)
	else:
		push_error("[snap_vertex_colors] 仅支持 PackedScene (.tscn) 或 ArrayMesh (.tres/.res/.mesh)，当前类型: " + res.get_class())
		quit(2)


## 将单个 sRGB 颜色吸附到 PALETTE 中最近色，默认保留原始 Alpha。
static func snap_color(color: Color, weighted_srgb: bool = true, preserve_alpha: bool = true) -> Color:
	var idx: int = find_nearest_palette_index(color, weighted_srgb)
	var out: Color = PALETTE[idx]
	if preserve_alpha:
		out.a = color.a
	return out


## 返回 PALETTE 中距离最近的颜色索引。
static func find_nearest_palette_index(color: Color, weighted_srgb: bool = true) -> int:
	var best_idx: int = 0
	var best_dist: float = INF
	var r1: float = color.r
	var g1: float = color.g
	var b1: float = color.b
	for i: int in range(PALETTE.size()):
		var p: Color = PALETTE[i]
		var dr: float = r1 - p.r
		var dg: float = g1 - p.g
		var db: float = b1 - p.b
		var dist: float
		if weighted_srgb:
			# redmean 加权 sRGB 近似感知距离
			var rmean: float = 0.5 * (r1 + p.r)
			dist = (2.0 + rmean) * dr * dr + 4.0 * dg * dg + (3.0 - rmean) * db * db
		else:
			dist = dr * dr + dg * dg + db * db
		if dist < best_dist:
			best_dist = dist
			best_idx = i
	return best_idx


## 返回新的已吸附 ArrayMesh 副本与统计信息（不修改传入源 ArrayMesh）。
static func snap_array_mesh(src_mesh: ArrayMesh, weighted_srgb: bool = true) -> Dictionary:
	var out_mesh: ArrayMesh = ArrayMesh.new()
	out_mesh.resource_name = src_mesh.resource_name
	out_mesh.blend_shape_mode = src_mesh.blend_shape_mode
	for b: int in range(src_mesh.get_blend_shape_count()):
		out_mesh.add_blend_shape(src_mesh.get_blend_shape_name(b))

	var surf_count: int = src_mesh.get_surface_count()
	var snapped_surfs: int = 0
	var verts_total: int = 0
	var verts_changed: int = 0
	var max_delta: float = 0.0
	var hits: Dictionary = {}

	var src_surfaces_var: Variant = src_mesh.get("_surfaces")
	var src_surfaces: Array = src_surfaces_var if src_surfaces_var is Array else []

	for s: int in range(surf_count):
		var prim_type: Mesh.PrimitiveType = src_mesh.surface_get_primitive_type(s)
		var arrays: Array = src_mesh.surface_get_arrays(s)
		var blend_arrays: Array[Array] = src_mesh.surface_get_blend_shape_arrays(s)
		var lods: Dictionary = {}
		if s < src_surfaces.size() and src_surfaces[s] is Dictionary:
			var sd: Dictionary = src_surfaces[s]
			if sd.has("lods") and sd["lods"] is Dictionary:
				lods = (sd["lods"] as Dictionary).duplicate(true)

		var col_var: Variant = arrays[Mesh.ARRAY_COLOR] if arrays.size() > Mesh.ARRAY_COLOR else null
		if col_var is PackedColorArray:
			var cols: PackedColorArray = (col_var as PackedColorArray).duplicate()
			if cols.size() > 0:
				snapped_surfs += 1
				verts_total += cols.size()
				for vi: int in range(cols.size()):
					var orig: Color = cols[vi]
					var pi: int = find_nearest_palette_index(orig, weighted_srgb)
					var snapped: Color = PALETTE[pi]
					snapped.a = orig.a
					var pname: String = PALETTE_NAMES[pi]
					hits[pname] = int(hits.get(pname, 0)) + 1
					var delta: float = sqrt(
						(orig.r - snapped.r) * (orig.r - snapped.r)
						+ (orig.g - snapped.g) * (orig.g - snapped.g)
						+ (orig.b - snapped.b) * (orig.b - snapped.b)
					)
					if delta > 0.002:
						verts_changed += 1
					if delta > max_delta:
						max_delta = delta
					cols[vi] = snapped
				arrays[Mesh.ARRAY_COLOR] = cols

		out_mesh.add_surface_from_arrays(prim_type, arrays, blend_arrays, lods)
		out_mesh.surface_set_name(s, src_mesh.surface_get_name(s))
		var mat: Material = src_mesh.surface_get_material(s)
		if mat != null:
			out_mesh.surface_set_material(s, mat)

	return {
		"mesh": out_mesh,
		"surfaces_total": surf_count,
		"surfaces_snapped": snapped_surfs,
		"vertices_total": verts_total,
		"vertices_changed": verts_changed,
		"max_delta": max_delta,
		"palette_hits": hits,
	}


## 递归吸附场景节点树中所有 MeshInstance3D 的 ArrayMesh 顶点色（替换为其吸附副本）。
static func snap_scene_node(root_node: Node, weighted_srgb: bool = true) -> Dictionary:
	var stack: Array[Node] = [root_node]
	var cache: Dictionary = {}
	var mesh_nodes: int = 0
	var array_meshes: int = 0
	var surfaces_total: int = 0
	var surfaces_snapped: int = 0
	var vertices_total: int = 0
	var vertices_changed: int = 0
	var max_delta: float = 0.0
	var all_hits: Dictionary = {}

	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		for child: Node in cur.get_children(true):
			stack.append(child)
		if not (cur is MeshInstance3D):
			continue
		var mi: MeshInstance3D = cur as MeshInstance3D
		if mi.mesh == null:
			continue
		mesh_nodes += 1
		if not (mi.mesh is ArrayMesh):
			continue
		var am: ArrayMesh = mi.mesh as ArrayMesh
		var key: int = am.get_instance_id()
		if cache.has(key):
			mi.mesh = cache[key] as ArrayMesh
			continue
		array_meshes += 1
		var res: Dictionary = snap_array_mesh(am, weighted_srgb)
		var snapped_mesh: ArrayMesh = res["mesh"] as ArrayMesh
		cache[key] = snapped_mesh
		if int(res["surfaces_snapped"]) > 0:
			mi.mesh = snapped_mesh
		surfaces_total += int(res["surfaces_total"])
		surfaces_snapped += int(res["surfaces_snapped"])
		vertices_total += int(res["vertices_total"])
		vertices_changed += int(res["vertices_changed"])
		max_delta = maxf(max_delta, float(res["max_delta"]))
		var ph: Dictionary = res["palette_hits"]
		for k: Variant in ph.keys():
			var ks: String = str(k)
			all_hits[ks] = int(all_hits.get(ks, 0)) + int(ph[k])

	return {
		"mesh_nodes": mesh_nodes,
		"array_meshes": array_meshes,
		"surfaces_total": surfaces_total,
		"surfaces_snapped": surfaces_snapped,
		"vertices_total": vertices_total,
		"vertices_changed": vertices_changed,
		"max_delta": max_delta,
		"palette_hits": all_hits,
	}


static func _normalize_path(raw: String) -> String:
	var cleaned: String = raw.replace("\\", "/")
	if cleaned.begins_with("res://") or cleaned.begins_with("user://"):
		return cleaned
	return ProjectSettings.localize_path(cleaned)


static func _canonical_abs(path_str: String) -> String:
	return ProjectSettings.globalize_path(path_str).simplify_path().replace("\\", "/")


static func _ensure_parent_dir(path_str: String) -> void:
	var abs_parent: String = ProjectSettings.globalize_path(path_str).get_base_dir()
	if not DirAccess.dir_exists_absolute(abs_parent):
		DirAccess.make_dir_recursive_absolute(abs_parent)


static func _print_stats(tag: String, in_path: String, out_path: String, metric: String, stats: Dictionary) -> void:
	print("==============================================================================")
	print("[%s] snap_vertex_colors.gd" % tag)
	print("  输入       : ", in_path)
	if not out_path.is_empty():
		print("  输出       : ", out_path)
	print("  距离度量   : ", metric, " (色板 ", PALETTE.size(), " 色)")
	print("  网格统计   : MeshInstance3D=%d, 唯一 ArrayMesh=%d, 表面=%d (含顶点色=%d)" % [
		int(stats["mesh_nodes"]),
		int(stats["array_meshes"]),
		int(stats["surfaces_total"]),
		int(stats["surfaces_snapped"]),
	])
	print("  顶点色统计 : 总计=%d, 变更=%d, 最大RGB偏移=%.4f" % [
		int(stats["vertices_total"]),
		int(stats["vertices_changed"]),
		float(stats["max_delta"]),
	])
	var hits: Dictionary = stats["palette_hits"]
	if hits.is_empty():
		print("  命中色板   : 无（目标网格不含 ARRAY_COLOR 顶点色）")
	else:
		var pairs: Array[String] = []
		for k: Variant in hits.keys():
			pairs.append("%s:%d" % [str(k), int(hits[k])])
		pairs.sort()
		print("  命中色板   : ", ", ".join(pairs))
	print("==============================================================================")


static func _print_usage() -> void:
	print("用法:")
	print("  Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tools/godot/snap_vertex_colors.gd -- <输入.tscn|ArrayMesh.tres> [--out <输出路径>] [--dry-run] [--metric weighted|euclidean]")
	print("说明:")
	print("  - 默认绝不覆盖源文件：非 --dry-run 时必须提供独立 --out 路径。")
	print("  - 内置 PALETTE (%d 色) 与 %s 一致。" % [PALETTE.size(), PALETTE_RESOURCE_PATH])
