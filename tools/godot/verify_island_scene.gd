extends SceneTree
## 验证椰影岛.tscn 能否重新加载：打印节点树、实例数、碰撞面数，并做几次射线检测。
## 用法：godot --headless --path . --script res://tools/godot/verify_island_scene.gd
## 报告同时写到 res://tools/godot/verify_report.txt（无控制台时 stdout 不可见）。

const SCENE := "res://assets/岛屿/椰影岛/椰影岛.tscn"
const REPORT := "res://tools/godot/verify_report.txt"
var _frames := 0
var _scene: Node = null
var _lines := PackedStringArray()


func _out(line: String) -> void:
	_lines.append(line)
	print(line)


func _initialize() -> void:
	var packed := load(SCENE) as PackedScene
	if packed == null:
		_out("VERIFY_FAIL 无法加载场景")
		_flush()
		quit(1)
		return
	_scene = packed.instantiate()
	get_root().add_child(_scene)
	_out("VERIFY_LOADED " + SCENE)
	_dump(_scene, 0)
	_report(_scene)


func _process(_delta: float) -> bool:
	_frames += 1
	if _frames < 3:
		return false
	_raycast(Vector3(-176.85, 60.0, 23.12), "营地")
	_raycast(Vector3(31.0, 60.0, 18.0), "蜜獾空地")
	_raycast(Vector3(-45.0, 60.0, 200.0), "钳将军小岛")
	_raycast(Vector3(-270.0, 60.0, 200.0), "深海鲨点")
	_flush()
	quit(0)
	return true


func _flush() -> void:
	var f := FileAccess.open(REPORT, FileAccess.WRITE)
	if f != null:
		f.store_string("\n".join(_lines))
		f.close()


func _dump(node: Node, depth: int) -> void:
	var extra := ""
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		extra = " mesh=%s surf=%d aabb=%s" % [str(mi.mesh != null), mi.mesh.get_surface_count() if mi.mesh else 0, str(mi.get_aabb()) if mi.mesh else ""]
	elif node is MultiMeshInstance3D:
		var mmi := node as MultiMeshInstance3D
		extra = " instances=%d mesh=%s" % [mmi.multimesh.instance_count if mmi.multimesh else -1, str(mmi.multimesh != null and mmi.multimesh.mesh != null)]
	elif node is CollisionShape3D:
		var cs := node as CollisionShape3D
		if cs.shape is ConcavePolygonShape3D:
			extra = " faces=%d" % ((cs.shape as ConcavePolygonShape3D).get_faces().size() / 3)
		else:
			extra = " shape=%s" % cs.shape
	elif node is Camera3D:
		extra = " current=%s" % str((node as Camera3D).current)
	_out("  ".repeat(depth) + node.name + " [" + node.get_class() + "]" + extra)
	for child in node.get_children():
		_dump(child, depth + 1)


func _report(root: Node) -> void:
	var markers := 0
	var mmi := 0
	var total := 0
	var meshes := 0
	for n in root.find_children("*", "", true, false):
		if n is Marker3D:
			markers += 1
		if n is MultiMeshInstance3D:
			mmi += 1
			total += (n as MultiMeshInstance3D).multimesh.instance_count
		if n is MeshInstance3D:
			meshes += 1
	_out("VERIFY_SUMMARY markers=%d multimesh_nodes=%d instances=%d mesh_instances=%d" % [markers, mmi, total, meshes])


func _raycast(from: Vector3, label: String) -> void:
	var space := get_root().get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3(0, -200, 0))
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		_out("RAY %s 无命中" % label)
	else:
		_out("RAY %s 命中 y=%.2f 节点=%s" % [label, hit["position"].y, hit["collider"].name])