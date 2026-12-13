extends SceneTree
## 生成椰影岛预览场景：地形 + 三角网格碰撞 + 建筑 + MultiMesh 实例 + 水面 + 光照 + 相机 + 标记点。
## 用法：godot --headless --path . --script res://tools/godot/build_island_scene.gd
## 输出：res://assets/岛屿/椰影岛/椰影岛.tscn（另有 build_report.txt 记录结果）

const ISLAND_DIR := "res://assets/岛屿/椰影岛"
const OUT_SCENE := ISLAND_DIR + "/椰影岛.tscn"
const WATER_SHADER := "res://assets/水/coastal_water.gdshader"
const REPORT := "res://tools/godot/build_report.txt"
var _lines := PackedStringArray()


func _out(line: String) -> void:
	_lines.append(line)
	print(line)


func _flush() -> void:
	var f := FileAccess.open(REPORT, FileAccess.WRITE)
	if f != null:
		f.store_string("\n".join(_lines))
		f.close()


func _initialize() -> void:
	var text := FileAccess.get_file_as_string(ISLAND_DIR + "/coconut_island_markers.json")
	var data: Dictionary = JSON.parse_string(text)
	if data.is_empty():
		_out("BUILD_FAIL 读取 markers JSON 失败")
		_flush()
		quit(1)
		return

	var root := Node3D.new()
	root.name = "CoconutIsland"

	# ---------- 地形 + 碰撞 ----------
	# 地形以 GLB 场景实例挂载；碰撞体单独挂在根节点下，避免写进实例内部导致保存后丢失。
	var terrain := (load(ISLAND_DIR + "/coconut_island_terrain.glb") as PackedScene).instantiate()
	terrain.name = "Terrain"
	root.add_child(terrain)
	terrain.owner = root
	var terrain_mi := _find_mesh_instance(terrain)
	var faces := _mesh_faces(terrain_mi.mesh)
	var xf := _transform_to(terrain_mi, root)
	for i in faces.size():
		faces[i] = xf * faces[i]
	var body := StaticBody3D.new()
	body.name = "TerrainBody"
	root.add_child(body)
	body.owner = root
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(faces)
	var cs := CollisionShape3D.new()
	cs.name = "TerrainShape"
	cs.shape = shape
	body.add_child(cs)
	cs.owner = root

	# ---------- 建筑（保持 GLB 场景实例，不内联子节点） ----------
	var structures := (load(ISLAND_DIR + "/coconut_island_structures.glb") as PackedScene).instantiate()
	structures.name = "Structures"
	root.add_child(structures)
	structures.owner = root

	# ---------- 实例（MultiMesh） ----------
	var holder := Node3D.new()
	holder.name = "Instances"
	root.add_child(holder)
	holder.owner = root
	var total := 0
	for key: String in data["instances"].keys():
		var rel: String = data["instance_files"][key]
		var probe := (load(ISLAND_DIR + "/" + rel) as PackedScene).instantiate()
		var mesh := _find_mesh_instance(probe).mesh
		probe.free()
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		var list: Array = data["instances"][key]
		mm.instance_count = list.size()
		for i in list.size():
			var it: Dictionary = list[i]
			var pos: Array = it["pos"]
			var s := float(it["scale"])
			var basis := Basis(Vector3.UP, float(it["yaw"])).scaled(Vector3(s, s, s))
			mm.set_instance_transform(i, Transform3D(basis, Vector3(pos[0], pos[1], pos[2])))
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "MM_" + key
		mmi.multimesh = mm
		holder.add_child(mmi)
		mmi.owner = root
		total += list.size()

	# ---------- 水面（项目 coastal_water 着色器，按真实海床深度出浅深色与浪花） ----------
	# 平面要盖过地形海床裙边（X -5040..4620，Z -3500..5040），否则裙边会露在水面外。
	var water := MeshInstance3D.new()
	water.name = "Water"
	var plane := PlaneMesh.new()
	plane.size = Vector2(12000.0, 12000.0)
	plane.subdivide_width = 300
	plane.subdivide_depth = 300
	water.mesh = plane
	var wm := ShaderMaterial.new()
	wm.shader = load(WATER_SHADER)
	# 网格单元 40 m，远大于涌浪波长，顶点位移只留很小值；其余保持项目默认值。
	wm.set_shader_parameter("wave_height", 0.04)
	water.material_override = wm
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(water)
	water.owner = root

	# ---------- 光照与环境 ----------
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.light_energy = 1.25
	sun.shadow_enabled = true
	sun.rotation_degrees = Vector3(-52.0, -35.0, 0.0)
	root.add_child(sun)
	sun.owner = root
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	sky.sky_material = ProceduralSkyMaterial.new()
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	we.environment = env
	root.add_child(we)
	we.owner = root

	# ---------- 相机：西南高空鸟瞰 ----------
	var cam := Camera3D.new()
	cam.name = "Camera"
	cam.fov = 54.0
	cam.far = 20000.0
	root.add_child(cam)
	cam.owner = root
	var from := Vector3(-330.0, 230.0, 430.0)
	cam.transform = Transform3D(Basis.IDENTITY, from).looking_at(Vector3(-10.0, 0.0, 60.0), Vector3.UP)
	cam.current = true

	# ---------- 标记点 ----------
	var markers := Node3D.new()
	markers.name = "Markers"
	root.add_child(markers)
	markers.owner = root
	for m: Dictionary in data["markers"]:
		var mk := Marker3D.new()
		mk.name = m["name"]
		var p: Array = m["pos"]
		mk.position = Vector3(p[0], p[1], p[2])
		markers.add_child(mk)
		mk.owner = root

	var packed := PackedScene.new()
	var err := packed.pack(root)
	if err != OK:
		_out("BUILD_FAIL pack 失败: %d" % err)
		_flush()
		quit(1)
		return
	err = ResourceSaver.save(packed, OUT_SCENE)
	if err != OK:
		_out("BUILD_FAIL 保存失败: %d" % err)
		_flush()
		quit(1)
		return
	_out("SCENE_SAVED %s instances=%d markers=%d collision_faces=%d terrain_xf=%s" % [OUT_SCENE, total, data["markers"].size(), faces.size() / 3, str(xf)])
	_flush()
	root.free()
	quit(0)


func _find_mesh_instance(node: Node) -> MeshInstance3D:
	if node is MeshInstance3D:
		return node
	for child in node.get_children():
		var found := _find_mesh_instance(child)
		if found != null:
			return found
	return null


func _transform_to(node: Node3D, ancestor: Node) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var n: Node = node
	while n != null and n != ancestor:
		if n is Node3D:
			xf = (n as Node3D).transform * xf
		n = n.get_parent()
	return xf


func _mesh_faces(mesh: Mesh) -> PackedVector3Array:
	var faces := PackedVector3Array()
	for s in mesh.get_surface_count():
		var arr := mesh.surface_get_arrays(s)
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var idx = arr[Mesh.ARRAY_INDEX]
		if idx != null and idx.size() > 0:
			for i in range(0, idx.size(), 3):
				faces.append(verts[idx[i]])
				faces.append(verts[idx[i + 1]])
				faces.append(verts[idx[i + 2]])
		else:
			for i in range(0, verts.size(), 3):
				faces.append(verts[i])
				faces.append(verts[i + 1])
				faces.append(verts[i + 2])
	return faces