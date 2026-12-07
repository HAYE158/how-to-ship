extends SceneTree
## 全项目 3D 资产自动化质量审计脚本（headless）。
## 运行方式：
##   Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tests/asset_audit_check.gd
## 输出报告：
##   res://docs/asset_quality_audit.md

const SCAN_ROOTS: Array[Dictionary] = [
	{"dir": "res://assets/动物", "category": "动物", "tri_budget": 3000},
	{"dir": "res://assets/beach_crab", "category": "beach_crab", "tri_budget": 3000},
	{"dir": "res://assets/道具", "category": "道具", "tri_budget": 3000},
	{"dir": "res://assets/船", "category": "船", "tri_budget": -1},
	{"dir": "res://assets/角色", "category": "角色", "tri_budget": -1},
	{"dir": "res://assets/营地", "category": "营地", "tri_budget": -1},
]

const REPORT_RES_PATH: String = "res://docs/asset_quality_audit.md"
const ROUGHNESS_MIN: float = 0.78
const ROUGHNESS_MAX: float = 0.92
const ROUGHNESS_EPS: float = 0.0005
const METALLIC_EPS: float = 0.0001
const LOW_TEX_DIM: int = 64
const LOW_TEX_PIXELS: int = 4096
const SMALL_ASSET_TRI_LIMIT: int = 3000


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var records: Array[Dictionary] = []
	var load_errors: Array[String] = []

	for root_cfg: Dictionary in SCAN_ROOTS:
		var dir_path: String = str(root_cfg["dir"])
		var category: String = str(root_cfg["category"])
		var tri_budget: int = int(root_cfg["tri_budget"])
		if not DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(dir_path)):
			continue
		var files: PackedStringArray = _collect_asset_files(dir_path)
		files.sort()
		for res_path: String in files:
			var rec: Dictionary = _audit_asset(res_path, category, tri_budget)
			records.append(rec)
			var err_msg: String = str(rec.get("error", ""))
			if not err_msg.is_empty():
				load_errors.append("%s: %s" % [res_path, err_msg])

	var md_text: String = _build_markdown_report(records, load_errors)
	var abs_report: String = ProjectSettings.globalize_path(REPORT_RES_PATH)
	var parent_dir: String = abs_report.get_base_dir()
	if not DirAccess.dir_exists_absolute(parent_dir):
		DirAccess.make_dir_recursive_absolute(parent_dir)

	var fa: FileAccess = FileAccess.open(abs_report, FileAccess.WRITE)
	if fa == null:
		push_error("无法写入审计报告: " + abs_report)
		quit(1)
		return
	fa.store_string(md_text)
	fa.close()

	_print_stdout_summary(records, load_errors, REPORT_RES_PATH)
	quit(0)


func _collect_asset_files(dir_path: String) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	var da: DirAccess = DirAccess.open(dir_path)
	if da == null:
		return out
	da.list_dir_begin()
	while true:
		var entry: String = da.get_next()
		if entry.is_empty():
			break
		if entry.begins_with("."):
			continue
		var full_path: String = dir_path.path_join(entry)
		if da.current_is_dir():
			var sub: PackedStringArray = _collect_asset_files(full_path)
			for s: String in sub:
				out.append(s)
		else:
			var lower: String = entry.to_lower()
			if lower.ends_with(".tscn") or lower.ends_with(".glb"):
				out.append(full_path)
	da.list_dir_end()
	return out


func _get_file_size_kb(res_path: String) -> float:
	var abs_path: String = ProjectSettings.globalize_path(res_path)
	var fa: FileAccess = FileAccess.open(abs_path, FileAccess.READ)
	if fa == null:
		return 0.0
	var length: int = fa.get_length()
	fa.close()
	return float(length) / 1024.0


func _check_glb_import_generate_lods(res_path: String) -> bool:
	if not res_path.to_lower().ends_with(".glb"):
		return false
	var import_path: String = ProjectSettings.globalize_path(res_path + ".import")
	if not FileAccess.file_exists(import_path):
		return false
	var cfg: ConfigFile = ConfigFile.new()
	if cfg.load(import_path) != OK:
		return false
	var val: Variant = cfg.get_value("params", "meshes/generate_lods", false)
	return bool(val)


func _is_primitive_placeholder(mesh: Mesh) -> bool:
	return (
		mesh is BoxMesh
		or mesh is SphereMesh
		or mesh is CylinderMesh
		or mesh is CapsuleMesh
		or mesh is PrismMesh
		or mesh is TorusMesh
	)


func _count_mesh_triangles(mesh: Mesh) -> int:
	if mesh == null:
		return 0
	var total: int = 0
	if mesh is PrimitiveMesh:
		var prim_mesh: PrimitiveMesh = mesh as PrimitiveMesh
		var arrays: Array = prim_mesh.get_mesh_arrays()
		total += _count_surface_arrays_triangles(arrays, Mesh.PRIMITIVE_TRIANGLES)
		return total
	var surf_count: int = mesh.get_surface_count()
	for s: int in range(surf_count):
		var prim_type: int = Mesh.PRIMITIVE_TRIANGLES
		if mesh is ArrayMesh:
			var am: ArrayMesh = mesh as ArrayMesh
			prim_type = am.surface_get_primitive_type(s)
		var arrays: Array = mesh.surface_get_arrays(s)
		total += _count_surface_arrays_triangles(arrays, prim_type)
	return total


func _count_surface_arrays_triangles(arrays: Array, prim_type: int) -> int:
	if arrays.size() <= Mesh.ARRAY_VERTEX:
		return 0
	var count: int = 0
	if arrays.size() > Mesh.ARRAY_INDEX and arrays[Mesh.ARRAY_INDEX] != null:
		var idx_var: Variant = arrays[Mesh.ARRAY_INDEX]
		if idx_var is PackedInt32Array:
			var idx_arr: PackedInt32Array = idx_var
			count = idx_arr.size()
	if count == 0 and arrays[Mesh.ARRAY_VERTEX] != null:
		var v_var: Variant = arrays[Mesh.ARRAY_VERTEX]
		if v_var is PackedVector3Array:
			var v_arr: PackedVector3Array = v_var
			count = v_arr.size()
	if prim_type == Mesh.PRIMITIVE_TRIANGLES:
		return count / 3
	if prim_type == Mesh.PRIMITIVE_TRIANGLE_STRIP:
		return maxi(0, count - 2)
	return 0


func _array_mesh_has_embedded_lods(mesh: Mesh) -> bool:
	if not (mesh is ArrayMesh):
		return false
	var surfaces_var: Variant = mesh.get("_surfaces")
	if surfaces_var is Array:
		var surfaces: Array = surfaces_var
		for item: Variant in surfaces:
			if item is Dictionary:
				var sd: Dictionary = item
				if sd.has("lods"):
					var lods_var: Variant = sd["lods"]
					if lods_var is Dictionary:
						var lods_dict: Dictionary = lods_var
						if lods_dict.size() > 0:
							return true
	return false


func _gather_nodes_recursive(node: Node, out: Array[Node]) -> void:
	out.append(node)
	for child: Node in node.get_children(true):
		_gather_nodes_recursive(child, out)


func _diffuse_mode_name(mode: int) -> String:
	match mode:
		BaseMaterial3D.DIFFUSE_BURLEY:
			return "BURLEY(0)"
		BaseMaterial3D.DIFFUSE_LAMBERT:
			return "LAMBERT(1)"
		BaseMaterial3D.DIFFUSE_LAMBERT_WRAP:
			return "LAMBERT_WRAP(2)"
		BaseMaterial3D.DIFFUSE_TOON:
			return "TOON(3)"
		_:
			return "UNKNOWN(%d)" % mode


func _audit_asset(res_path: String, category: String, tri_budget: int) -> Dictionary:
	var file_kb: float = _get_file_size_kb(res_path)
	var ext: String = res_path.get_extension().to_lower()
	var lower_name: String = res_path.get_file().to_lower()
	var is_preview: bool = lower_name.contains("preview")
	var import_generate_lods: bool = _check_glb_import_generate_lods(res_path)

	var rec: Dictionary = {
		"path": res_path,
		"rel_path": res_path.replace("res://", ""),
		"category": category,
		"ext": ext,
		"is_preview": is_preview,
		"size_kb": file_kb,
		"tri_budget": tri_budget,
		"triangles": 0,
		"mesh_node_count": 0,
		"primitive_mesh_count": 0,
		"array_mesh_count": 0,
		"other_mesh_count": 0,
		"primitive_types": [],
		"pure_primitive": false,
		"mixed_primitive": false,
		"material_count": 0,
		"surface_slot_count": 0,
		"null_material_slots": 0,
		"shader_material_count": 0,
		"has_lod": import_generate_lods,
		"lod_sources": [],
		"texture_issues": [],
		"texture_summaries": [],
		"pbr_issues": [],
		"over_tri_budget": false,
		"error": "",
	}
	if import_generate_lods:
		var ls_init: Array = rec["lod_sources"]
		ls_init.append("import:generate_lods")

	var loaded: Resource = ResourceLoader.load(res_path)
	if loaded == null:
		rec["error"] = "ResourceLoader.load 返回 null"
		return rec
	if not (loaded is PackedScene):
		rec["error"] = "资源不是 PackedScene（类型: %s）" % loaded.get_class()
		return rec

	var packed: PackedScene = loaded as PackedScene
	var inst: Node = packed.instantiate()
	if inst == null:
		rec["error"] = "PackedScene.instantiate 返回 null"
		return rec

	var all_nodes: Array[Node] = []
	_gather_nodes_recursive(inst, all_nodes)

	var total_tris: int = 0
	var mesh_nodes: int = 0
	var prim_count: int = 0
	var arr_count: int = 0
	var other_count: int = 0
	var prim_type_set: Dictionary = {}
	var seen_mat_ids: Dictionary = {}
	var seen_tex_ids: Dictionary = {}
	var lod_source_set: Dictionary = {}
	if import_generate_lods:
		lod_source_set["import:generate_lods"] = true

	var surface_slots: int = 0
	var null_mat_slots: int = 0
	var shader_mat_count: int = 0
	var tex_issues: Array[Dictionary] = []
	var tex_summaries: Array[String] = []
	var pbr_issues: Array[Dictionary] = []

	for n: Node in all_nodes:
		var nname_lower: String = n.name.to_lower()
		if nname_lower.contains("lod1") or nname_lower.contains("lod2") or nname_lower.ends_with("_lod") or nname_lower.contains("_lod_"):
			lod_source_set["node:" + String(n.name)] = true

		if n is GeometryInstance3D:
			var gi: GeometryInstance3D = n as GeometryInstance3D
			if gi.visibility_range_begin > 0.0 or gi.visibility_range_end > 0.0:
				lod_source_set["visibility_range"] = true

		if not (n is MeshInstance3D):
			continue
		var mi: MeshInstance3D = n as MeshInstance3D
		var mesh: Mesh = mi.mesh
		if mesh == null:
			continue

		mesh_nodes += 1
		total_tris += _count_mesh_triangles(mesh)

		if _is_primitive_placeholder(mesh):
			prim_count += 1
			prim_type_set[mesh.get_class()] = true
		elif mesh is ArrayMesh:
			arr_count += 1
			if _array_mesh_has_embedded_lods(mesh):
				lod_source_set["array_mesh_lods"] = true
		else:
			other_count += 1
			prim_type_set[mesh.get_class()] = true

		var sc: int = maxi(1, mesh.get_surface_count())
		for s: int in range(sc):
			surface_slots += 1
			var mat: Material = null
			if mi.material_override != null:
				mat = mi.material_override
			elif s < mi.get_surface_override_material_count() and mi.get_surface_override_material(s) != null:
				mat = mi.get_surface_override_material(s)
			elif s < mesh.get_surface_count():
				mat = mesh.surface_get_material(s)

			if mat == null:
				null_mat_slots += 1
				tex_issues.append({
					"node": String(mi.name),
					"material": "<默认空材质>",
					"reason": "未指定材质（无 albedo_texture）",
				})
				pbr_issues.append({
					"node": String(mi.name),
					"material": "<默认空材质>",
					"deviations": ["未指定材质（Godot 默认 roughness=1.0）"],
				})
				continue

			var mid: int = mat.get_instance_id()
			if seen_mat_ids.has(mid):
				continue
			seen_mat_ids[mid] = true

			var mat_label: String = mat.resource_name if not mat.resource_name.is_empty() else ("%s@%s[s%d]" % [mat.get_class(), String(mi.name), s])

			if mat is BaseMaterial3D:
				var bm: BaseMaterial3D = mat as BaseMaterial3D
				var atex: Texture2D = bm.albedo_texture
				if atex == null:
					var vc_note: String = "（启用了 vertex_color_use_as_albedo）" if bm.vertex_color_use_as_albedo else "（纯色 albedo=%s）" % bm.albedo_color.to_html(false)
					tex_issues.append({
						"node": String(mi.name),
						"material": mat_label,
						"reason": "无 albedo_texture " + vc_note,
					})
				else:
					var tw: int = atex.get_width()
					var th: int = atex.get_height()
					var tid: int = atex.get_instance_id()
					if not seen_tex_ids.has(tid):
						seen_tex_ids[tid] = true
						var t_kind: String = atex.resource_path.get_file() if not atex.resource_path.is_empty() else atex.get_class()
						tex_summaries.append("%dx%d(%s)" % [tw, th, t_kind])
					if tw <= 0 or th <= 0:
						tex_issues.append({
							"node": String(mi.name),
							"material": mat_label,
							"reason": "albedo_texture 尺寸无效 (%dx%d)" % [tw, th],
						})
					elif mini(tw, th) <= LOW_TEX_DIM or (tw * th) <= LOW_TEX_PIXELS:
						tex_issues.append({
							"node": String(mi.name),
							"material": mat_label,
							"reason": "贴图分辨率过低 (%dx%d, ≤%d 或像素≤%d)" % [tw, th, LOW_TEX_DIM, LOW_TEX_PIXELS],
						})

				var devs: Array[String] = []
				if bm.roughness < ROUGHNESS_MIN - ROUGHNESS_EPS or bm.roughness > ROUGHNESS_MAX + ROUGHNESS_EPS:
					devs.append("roughness=%.2f (要求 %.2f–%.2f)" % [bm.roughness, ROUGHNESS_MIN, ROUGHNESS_MAX])
				if bm.metallic > METALLIC_EPS:
					devs.append("metallic=%.2f (要求 0.0)" % bm.metallic)
				if bm.cull_mode == BaseMaterial3D.CULL_DISABLED:
					devs.append("cull_mode=CULL_DISABLED (双面渲染)")
				if bm.diffuse_mode != BaseMaterial3D.DIFFUSE_BURLEY:
					devs.append("diffuse_mode=%s (要求 BURLEY(0))" % _diffuse_mode_name(bm.diffuse_mode))

				if devs.size() > 0:
					pbr_issues.append({
						"node": String(mi.name),
						"material": mat_label,
						"deviations": devs,
					})
			elif mat is ShaderMaterial:
				shader_mat_count += 1
				var sm: ShaderMaterial = mat as ShaderMaterial
				var sh_name: String = sm.shader.resource_path.get_file() if sm.shader != null and not sm.shader.resource_path.is_empty() else "inline Shader"
				var sh_label: String = "Shader(%s)" % sh_name
				if not tex_summaries.has(sh_label):
					tex_summaries.append(sh_label)
			else:
				tex_issues.append({
					"node": String(mi.name),
					"material": mat_label,
					"reason": "非 BaseMaterial3D 类型 (%s)" % mat.get_class(),
				})

	inst.free()

	var prim_types: Array[String] = []
	for k: Variant in prim_type_set.keys():
		prim_types.append(str(k))
	prim_types.sort()

	var lod_sources: Array[String] = []
	for lk: Variant in lod_source_set.keys():
		lod_sources.append(str(lk))
	lod_sources.sort()

	rec["triangles"] = total_tris
	rec["mesh_node_count"] = mesh_nodes
	rec["primitive_mesh_count"] = prim_count
	rec["array_mesh_count"] = arr_count
	rec["other_mesh_count"] = other_count
	rec["primitive_types"] = prim_types
	rec["pure_primitive"] = (mesh_nodes > 0 and prim_count == mesh_nodes)
	rec["mixed_primitive"] = (prim_count > 0 and prim_count < mesh_nodes)
	rec["material_count"] = seen_mat_ids.size()
	rec["surface_slot_count"] = surface_slots
	rec["null_material_slots"] = null_mat_slots
	rec["shader_material_count"] = shader_mat_count
	rec["has_lod"] = (lod_sources.size() > 0)
	rec["lod_sources"] = lod_sources
	rec["texture_issues"] = tex_issues
	rec["texture_summaries"] = tex_summaries
	rec["pbr_issues"] = pbr_issues
	rec["over_tri_budget"] = (tri_budget > 0 and total_tris > tri_budget and not is_preview)
	return rec


func _build_markdown_report(records: Array[Dictionary], load_errors: Array[String]) -> String:
	var lines: PackedStringArray = PackedStringArray()
	var ver_info: Dictionary = Engine.get_version_info()
	var godot_ver: String = "%s.%s.%s" % [str(ver_info.get("major", 4)), str(ver_info.get("minor", 7)), str(ver_info.get("patch", 0))]
	var date_str: String = Time.get_datetime_string_from_system(false, true)

	lines.append("# 3D 资产质量审计报告（自动生成）")
	lines.append("")
	lines.append("- **生成脚本**：`tests/asset_audit_check.gd`（headless 自动化扫描）")
	lines.append("- **引擎版本**：Godot %s" % godot_ver)
	lines.append("- **生成时间**：%s" % date_str)
	lines.append("- **参照规范**：`docs/小型动物模型规范.md`（v0.2）与统一材质模板 `assets/materials/stylized_base.tres`")
	lines.append("- **审计阈值**：")
	lines.append("  - 动物 / 道具单资产三角面上限：`≤ %d` 面（预览聚合场景 `*_preview.tscn` 单独标注，不计入单资产超面数）" % SMALL_ASSET_TRI_LIMIT)
	lines.append("  - 贴图低分辨率阈值：`min(w, h) ≤ %d` 或 `w × h ≤ %d`" % [LOW_TEX_DIM, LOW_TEX_PIXELS])
	lines.append("  - 统一 PBR 风格：`roughness ∈ [%.2f, %.2f]`、`metallic == 0.0`、`cull_mode != CULL_DISABLED`（单面）、`diffuse_mode == DIFFUSE_BURLEY`（注：Godot 4.7.2 中 `BaseMaterial3D.DIFFUSE_BURLEY = 0`，`DIFFUSE_LAMBERT = 1`）" % [ROUGHNESS_MIN, ROUGHNESS_MAX])
	lines.append("")

	# 分类汇总统计表
	var pure_prim_list: Array[Dictionary] = []
	var mixed_prim_list: Array[Dictionary] = []
	var tex_issue_assets: Array[Dictionary] = []
	var pbr_issue_assets: Array[Dictionary] = []
	var over_tri_assets: Array[Dictionary] = []
	var no_lod_assets: Array[Dictionary] = []
	var preview_assets: Array[Dictionary] = []
	var total_pbr_mat_count: int = 0

	var cat_stats: Dictionary = {}
	for cfg: Dictionary in SCAN_ROOTS:
		var cname: String = str(cfg["category"])
		cat_stats[cname] = {
			"total": 0, "preview": 0, "tris": 0, "kb": 0.0,
			"pure_prim": 0, "tex_bad": 0, "pbr_bad": 0, "over_tri": 0, "no_lod": 0,
		}

	for r: Dictionary in records:
		var cat: String = str(r["category"])
		var st: Dictionary = cat_stats[cat]
		st["total"] = int(st["total"]) + 1
		st["kb"] = float(st["kb"]) + float(r["size_kb"])
		if bool(r["is_preview"]):
			st["preview"] = int(st["preview"]) + 1
			preview_assets.append(r)
			continue
		st["tris"] = int(st["tris"]) + int(r["triangles"])
		if bool(r["pure_primitive"]):
			st["pure_prim"] = int(st["pure_prim"]) + 1
			pure_prim_list.append(r)
		elif bool(r["mixed_primitive"]):
			mixed_prim_list.append(r)
		var ti: Array = r["texture_issues"]
		if ti.size() > 0:
			st["tex_bad"] = int(st["tex_bad"]) + 1
			tex_issue_assets.append(r)
		var pi: Array = r["pbr_issues"]
		if pi.size() > 0:
			st["pbr_bad"] = int(st["pbr_bad"]) + 1
			pbr_issue_assets.append(r)
			total_pbr_mat_count += pi.size()
		if bool(r["over_tri_budget"]):
			st["over_tri"] = int(st["over_tri"]) + 1
			over_tri_assets.append(r)
		if int(r["mesh_node_count"]) > 0 and not bool(r["has_lod"]):
			st["no_lod"] = int(st["no_lod"]) + 1
			no_lod_assets.append(r)

	var non_preview_count: int = records.size() - preview_assets.size()
	lines.append("## 1. 汇总统计")
	lines.append("")
	lines.append("本次共扫描 **%d** 个文件（其中正式/单体资产 **%d** 个，预览聚合场景 **%d** 个；加载失败 **%d** 个）。下表面数与问题计数针对非预览资产统计：" % [
		records.size(), non_preview_count, preview_assets.size(), load_errors.size()
	])
	lines.append("")
	lines.append("| 目录分类 | 文件数（含预览） | 有效资产数 | 累计三角面 | 累计体积 (KB) | 纯原生占位 | 无贴图/低清 | PBR 偏离资产 | 超面数 (>3,000) | 缺少 LOD |")
	lines.append("|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|")

	var sum_files: int = 0
	var sum_valid: int = 0
	var sum_tris: int = 0
	var sum_kb: float = 0.0
	var sum_prim: int = 0
	var sum_tex: int = 0
	var sum_pbr: int = 0
	var sum_over: int = 0
	var sum_nolod: int = 0

	for cfg: Dictionary in SCAN_ROOTS:
		var cname: String = str(cfg["category"])
		var st: Dictionary = cat_stats[cname]
		var f_cnt: int = int(st["total"])
		var p_cnt: int = int(st["preview"])
		var v_cnt: int = f_cnt - p_cnt
		var t_sum: int = int(st["tris"])
		var kb_sum: float = float(st["kb"])
		var pp: int = int(st["pure_prim"])
		var tb: int = int(st["tex_bad"])
		var pb: int = int(st["pbr_bad"])
		var ot: int = int(st["over_tri"])
		var nl: int = int(st["no_lod"])
		sum_files += f_cnt
		sum_valid += v_cnt
		sum_tris += t_sum
		sum_kb += kb_sum
		sum_prim += pp
		sum_tex += tb
		sum_pbr += pb
		sum_over += ot
		sum_nolod += nl
		lines.append("| %s | %d | %d | %d | %.1f | %d | %d | %d | %d | %d |" % [
			cname, f_cnt, v_cnt, t_sum, kb_sum, pp, tb, pb, ot, nl
		])

	lines.append("| **合计** | **%d** | **%d** | **%d** | **%.1f** | **%d** | **%d** | **%d** | **%d** | **%d** |" % [
		sum_files, sum_valid, sum_tris, sum_kb, sum_prim, sum_tex, sum_pbr, sum_over, sum_nolod
	])
	lines.append("")

	if load_errors.size() > 0:
		lines.append("> **加载错误（%d 项）**：" % load_errors.size())
		for le: String in load_errors:
			lines.append("> - `%s`" % le)
		lines.append("")

	# 2. 全量资产明细表
	lines.append("## 2. 全量资产明细")
	lines.append("")
	lines.append("| 分类 | 资产路径 | 体积 (KB) | 三角面 | 网格构成 (Array/Prim) | 材质数 | 贴图摘要 | LOD | 状态标记 |")
	lines.append("|---|---|---:|---:|---|---:|---|---|---|")
	for r: Dictionary in records:
		var tags: Array[String] = []
		if bool(r["is_preview"]):
			tags.append("预览场景")
		elif not str(r["error"]).is_empty():
			tags.append("LOAD_ERR")
		else:
			if bool(r["pure_primitive"]):
				tags.append("纯原生占位")
			elif bool(r["mixed_primitive"]):
				tags.append("含原生几何")
			if (r["texture_issues"] as Array).size() > 0:
				tags.append("贴图问题")
			if (r["pbr_issues"] as Array).size() > 0:
				tags.append("PBR偏离")
			if bool(r["over_tri_budget"]):
				tags.append("超面数")
			if int(r["mesh_node_count"]) > 0 and not bool(r["has_lod"]):
				tags.append("无LOD")
		var tag_str: String = "PASS" if tags.is_empty() else ", ".join(tags)
		var ts_arr: Array = r["texture_summaries"]
		var tex_str: String = ", ".join(ts_arr) if ts_arr.size() > 0 else "—"
		var lod_str: String = ("有 (%s)" % ", ".join(r["lod_sources"] as Array)) if bool(r["has_lod"]) else ("—" if int(r["mesh_node_count"]) == 0 else "无")
		var other_cnt: int = int(r["other_mesh_count"])
		var mesh_comp: String = "%d / %d" % [int(r["array_mesh_count"]), int(r["primitive_mesh_count"])]
		if other_cnt > 0:
			mesh_comp += " (+%d)" % other_cnt
		lines.append("| %s | `%s` | %.1f | %d | %s | %d | %s | %s | %s |" % [
			str(r["category"]),
			str(r["rel_path"]),
			float(r["size_kb"]),
			int(r["triangles"]),
			mesh_comp,
			int(r["material_count"]),
			tex_str,
			lod_str,
			tag_str,
		])
	lines.append("")

	# 3.1 纯原生几何体占位清单
	lines.append("## 3. 问题分类清单")
	lines.append("")
	lines.append("### 3.1 纯原生几何体占位清单（%d 个）" % pure_prim_list.size())
	lines.append("")
	lines.append("仅使用 `BoxMesh` / `SphereMesh` / `CylinderMesh` / `CapsuleMesh` / `PrismMesh` / `TorusMesh` 拼装的资产：")
	lines.append("")
	if pure_prim_list.is_empty():
		lines.append("_无纯原生几何体占位资产。_")
	else:
		lines.append("| 分类 | 资产路径 | 节点数 | 三角面 | 原生网格类型 | 体积 (KB) |")
		lines.append("|---|---|---:|---:|---|---:|")
		for r: Dictionary in pure_prim_list:
			lines.append("| %s | `%s` | %d | %d | %s | %.1f |" % [
				str(r["category"]),
				str(r["rel_path"]),
				int(r["mesh_node_count"]),
				int(r["triangles"]),
				", ".join(r["primitive_types"] as Array),
				float(r["size_kb"]),
			])
	lines.append("")
	if mixed_prim_list.size() > 0:
		lines.append("**附：混合使用 `ArrayMesh` 与原生几何体的资产（%d 个）**：" % mixed_prim_list.size())
		lines.append("")
		for r: Dictionary in mixed_prim_list:
			lines.append("- `%s`（ArrayMesh=%d, 原生=%d [%s]，总面数 %d）" % [
				str(r["rel_path"]),
				int(r["array_mesh_count"]),
				int(r["primitive_mesh_count"]),
				", ".join(r["primitive_types"] as Array),
				int(r["triangles"]),
			])
		lines.append("")

	# 3.2 无 albedo_texture 或贴图分辨率过低清单
	lines.append("### 3.2 无 `albedo_texture` 或贴图分辨率过低清单（%d 个资产）" % tex_issue_assets.size())
	lines.append("")
	lines.append("检查标准：缺失 `albedo_texture`（含默认空材质/纯色/纯顶点色），或分辨率 `min(w, h) ≤ %d` / `w × h ≤ %d`：" % [LOW_TEX_DIM, LOW_TEX_PIXELS])
	lines.append("")
	if tex_issue_assets.is_empty():
		lines.append("_无贴图缺失或低分辨率资产。_")
	else:
		lines.append("| 分类 | 资产路径 | 节点 | 材质 | 问题描述 |")
		lines.append("|---|---|---|---|---|")
		for r: Dictionary in tex_issue_assets:
			var ti_list: Array = r["texture_issues"]
			for item_var: Variant in ti_list:
				var item: Dictionary = item_var
				lines.append("| %s | `%s` | `%s` | `%s` | %s |" % [
					str(r["category"]),
					str(r["rel_path"]),
					str(item["node"]),
					str(item["material"]),
					str(item["reason"]),
				])
	lines.append("")

	# 3.3 PBR 参数偏离统一风格清单
	lines.append("### 3.3 PBR 参数偏离统一风格清单（%d 个资产 / %d 个材质项）" % [pbr_issue_assets.size(), total_pbr_mat_count])
	lines.append("")
	lines.append("检查标准：`roughness ∈ [%.2f, %.2f]`、`metallic == 0.0`、`cull_mode != CULL_DISABLED`、`diffuse_mode == DIFFUSE_BURLEY(0)`：" % [ROUGHNESS_MIN, ROUGHNESS_MAX])
	lines.append("")
	if pbr_issue_assets.is_empty():
		lines.append("_全部材质均符合统一 PBR 参数规范。_")
	else:
		lines.append("| 分类 | 资产路径 | 节点 | 材质 | 偏离项 |")
		lines.append("|---|---|---|---|---|")
		for r: Dictionary in pbr_issue_assets:
			var pi_list: Array = r["pbr_issues"]
			for item_var: Variant in pi_list:
				var item: Dictionary = item_var
				var devs: Array = item["deviations"]
				lines.append("| %s | `%s` | `%s` | `%s` | %s |" % [
					str(r["category"]),
					str(r["rel_path"]),
					str(item["node"]),
					str(item["material"]),
					"；".join(devs),
				])
	lines.append("")

	# 3.4 超面数或缺少 LOD 清单
	lines.append("### 3.4 超面数或缺少 LOD 清单")
	lines.append("")
	lines.append("#### (a) 动物 / 道具超面数资产（> %d 面，共 %d 个）" % [SMALL_ASSET_TRI_LIMIT, over_tri_assets.size()])
	lines.append("")
	if over_tri_assets.is_empty():
		lines.append("_无超出 3,000 面的动物或道具资产。_")
	else:
		lines.append("| 分类 | 资产路径 | 三角面 | 超出预算 | 体积 (KB) | LOD 状态 |")
		lines.append("|---|---|---:|---:|---:|---|")
		for r: Dictionary in over_tri_assets:
			var tris: int = int(r["triangles"])
			var over: int = tris - SMALL_ASSET_TRI_LIMIT
			var ls: String = ("有 (%s)" % ", ".join(r["lod_sources"] as Array)) if bool(r["has_lod"]) else "无"
			lines.append("| %s | `%s` | %d | +%d | %.1f | %s |" % [
				str(r["category"]),
				str(r["rel_path"]),
				tris,
				over,
				float(r["size_kb"]),
				ls,
			])
	lines.append("")

	lines.append("#### (b) 缺少 LOD 的含网格资产（共 %d 个）" % no_lod_assets.size())
	lines.append("")
	if no_lod_assets.is_empty():
		lines.append("_所有含网格资产均已配置 LOD。_")
	else:
		lines.append("| 分类 | 资产路径 | 三角面 | 体积 (KB) | 建议 |")
		lines.append("|---|---|---:|---:|---|")
		for r: Dictionary in no_lod_assets:
			var tris: int = int(r["triangles"])
			var advice: String = "优先减面或补 LOD1（高频/高面）" if tris > 1500 else ("低面可暂缓，同屏成群时建议 LOD/MultiMesh" if tris > 400 else "极低面可免 LOD")
			lines.append("| %s | `%s` | %d | %.1f | %s |" % [
				str(r["category"]),
				str(r["rel_path"]),
				tris,
				float(r["size_kb"]),
				advice,
			])
	lines.append("")

	# 4. 工单 D 整改优先级建议
	lines.append("## 4. 工单 D 整改优先级建议")
	lines.append("")
	lines.append("结合 PRD v0.2.11《模型与贴图的实体对应》与 `docs/小型动物模型规范.md`（v0.2），建议按以下四个优先级推进工单 D：")
	lines.append("")
	lines.append("| 优先级 | 整改项 | 涉及范围 | 推荐工具与执行动作 |")
	lines.append("|---|---|---|---|")
	lines.append("| **P0（实体化替换）** | 替换纯原生几何体占位模型 | 上表 §3.1 共 **%d** 个纯原生占位资产（优先玩家高频可见的道具/角色/营地/船只部件） | 制作或引入低多边形网格 + 单张 ≤512×512 sRGB albedo 贴图；经 `tools/glb_clean.py` 与 `tools/inspect_glb.py` 验收后入库 |" % pure_prim_list.size())
	lines.append("| **P1（v0.2 贴图补齐）** | 补齐缺失 `albedo_texture` 与升级低清贴图 | 上表 §3.2 共 **%d** 个资产 | 统一基于 `assets/materials/stylized_palette.tres`（24 色）绘制/导出 `256×256` 或 `512×512` sRGB 无 Alpha albedo；低清内嵌图（≤64px）按系列合并至图集或升至 256–512px |" % tex_issue_assets.size())
	lines.append("| **P2（面数与 GLB 清洗）** | 治理超面数动物/道具与原始 GLB 规范化 | 上表 §3.4(a) 共 **%d** 个超 3,000 面资产（重点关注 `beach_crab.glb` 尺寸/轴心/1024 贴图与 5,628 面） | 使用 `python tools/glb_clean.py <src.glb> --out assets/models/<name> --palette 32` 清洗缩放、归底与缩图；Blender Decimate 压至 ≤3,000 面或显式提供 LOD1 |" % over_tri_assets.size())
	lines.append("| **P3（材质风格统一 & LOD）** | 统一 PBR 参数与高频模型 LOD 配置 | 上表 §3.3 共 **%d** 个资产（**%d** 个材质项）；§3.4(b) 中 >1,500 面的无 LOD 资产 | 材质对齐 `assets/materials/stylized_base.tres`（`DIFFUSE_BURLEY`、`roughness=0.85`、`metallic=0.0`、`metallic_specular=0.25`、单面）；使用顶点色的模型运行 `tools/godot/snap_vertex_colors.gd` 吸附色板；对 >1,500 面 `.tscn` 导出 `.glb` 开启 `meshes/generate_lods` 或配置 `visibility_range` |" % [pbr_issue_assets.size(), total_pbr_mat_count])
	lines.append("")
	lines.append("### 附：预览聚合场景（共 %d 个，未计入单体超面数统计）" % preview_assets.size())
	lines.append("")
	if preview_assets.is_empty():
		lines.append("_无。_")
	else:
		for r: Dictionary in preview_assets:
			lines.append("- `%s`（总面数 %d，体积 %.1f KB）" % [str(r["rel_path"]), int(r["triangles"]), float(r["size_kb"])])
	lines.append("")

	return "\n".join(lines)


func _print_stdout_summary(records: Array[Dictionary], load_errors: Array[String], report_path: String) -> void:
	var valid: int = 0
	var previews: int = 0
	var pure_prim: int = 0
	var mixed_prim: int = 0
	var tex_bad: int = 0
	var pbr_bad: int = 0
	var pbr_mats: int = 0
	var over_tri: int = 0
	var no_lod: int = 0
	var total_tris: int = 0

	for r: Dictionary in records:
		if bool(r["is_preview"]):
			previews += 1
			continue
		valid += 1
		total_tris += int(r["triangles"])
		if bool(r["pure_primitive"]):
			pure_prim += 1
		elif bool(r["mixed_primitive"]):
			mixed_prim += 1
		if (r["texture_issues"] as Array).size() > 0:
			tex_bad += 1
		var pi: Array = r["pbr_issues"]
		if pi.size() > 0:
			pbr_bad += 1
			pbr_mats += pi.size()
		if bool(r["over_tri_budget"]):
			over_tri += 1
		if int(r["mesh_node_count"]) > 0 and not bool(r["has_lod"]):
			no_lod += 1

	print("==============================================================================")
	print("ASSET AUDIT COMPLETE -> ", report_path)
	print("  Scanned files     : %d (assets=%d, previews=%d, load_errors=%d)" % [records.size(), valid, previews, load_errors.size()])
	print("  Total triangles   : %d (non-preview)" % total_tris)
	print("  Pure primitive    : %d (mixed=%d)" % [pure_prim, mixed_prim])
	print("  Tex missing/low   : %d assets" % tex_bad)
	print("  PBR deviated      : %d assets (%d material items)" % [pbr_bad, pbr_mats])
	print("  Over 3000 tris    : %d (animals/props)" % over_tri)
	print("  Missing LOD       : %d mesh assets" % no_lod)
	print("==============================================================================")
