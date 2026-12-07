extends Node3D

## 第一人称双臂视图模型：带锥度前臂、手腕、掌指轮廓与拇指分区，
## 并附带跟随角色 outfit_color 的衣袖与翻边袖口，以及跟随 skin_color 的肤色材质。

var _forearms: Array[Node3D] = []
var _hands: Array[Node3D] = []
var _skin_mat: StandardMaterial3D
var _sleeve_mat: StandardMaterial3D
var _cuff_mat: StandardMaterial3D
var _skin_color := Color(-1.0, -1.0, -1.0, 1.0)
var _outfit_color := Color(-1.0, -1.0, -1.0, 1.0)


func build(skin_color: Color, outfit_color: Color = Color("#287e7c")) -> void:
	_skin_mat = _matte_material(skin_color, 0.84, 0.24)
	_sleeve_mat = _matte_material(outfit_color, 0.88, 0.16)
	_cuff_mat = _matte_material(outfit_color.darkened(0.18), 0.90, 0.14)
	_skin_color = skin_color
	_outfit_color = outfit_color

	var sleeve_mesh := _build_loft_mesh([
		{"y": -0.52, "rx": 0.088, "rz": 0.084, "ox": 0.0, "oz": 0.0},
		{"y": -0.34, "rx": 0.083, "rz": 0.079, "ox": 0.0, "oz": 0.0},
		{"y": -0.14, "rx": 0.076, "rz": 0.071, "ox": 0.0, "oz": 0.001},
		{"y": -0.02, "rx": 0.072, "rz": 0.067, "ox": 0.0, "oz": 0.002},
	], 12, true, false, _sleeve_mat)

	var cuff_mesh := _build_loft_mesh([
		{"y": -0.055, "rx": 0.074, "rz": 0.069, "ox": 0.0, "oz": 0.001},
		{"y": -0.030, "rx": 0.079, "rz": 0.074, "ox": 0.0, "oz": 0.002},
		{"y": 0.028, "rx": 0.078, "rz": 0.073, "ox": 0.0, "oz": 0.002},
		{"y": 0.042, "rx": 0.067, "rz": 0.062, "ox": 0.0, "oz": 0.002},
	], 12, false, true, _cuff_mat)

	var forearm_mesh := _build_loft_mesh([
		{"y": 0.015, "rx": 0.061, "rz": 0.056, "ox": 0.0, "oz": 0.001},
		{"y": 0.160, "rx": 0.059, "rz": 0.053, "ox": 0.0, "oz": 0.002},
		{"y": 0.340, "rx": 0.051, "rz": 0.044, "ox": 0.0, "oz": 0.001},
		{"y": 0.455, "rx": 0.045, "rz": 0.037, "ox": 0.0, "oz": 0.0},
		{"y": 0.505, "rx": 0.042, "rz": 0.035, "ox": 0.0, "oz": 0.0},
	], 12, false, true, _skin_mat)

	for index in range(2):
		var side := 1.0 if index == 0 else -1.0
		var arm_pivot := Node3D.new()
		add_child(arm_pivot)
		_attach_mesh(arm_pivot, sleeve_mesh)
		_attach_mesh(arm_pivot, cuff_mesh)
		_attach_mesh(arm_pivot, forearm_mesh)
		_forearms.append(arm_pivot)

		var hand_pivot := _build_hand_node(side)
		add_child(hand_pivot)
		_hands.append(hand_pivot)


func set_palette(skin_color: Color, outfit_color: Color) -> void:
	if _skin_mat != null and not skin_color.is_equal_approx(_skin_color):
		_skin_color = skin_color
		_skin_mat.albedo_color = skin_color
	if _sleeve_mat != null and not outfit_color.is_equal_approx(_outfit_color):
		_outfit_color = outfit_color
		_sleeve_mat.albedo_color = outfit_color
		_cuff_mat.albedo_color = outfit_color.darkened(0.18)


func pose(right: Vector3, left: Vector3) -> void:
	_forearms[1].show()
	_hands[1].show()
	_pose_arm(0, Vector3(0.69, -0.72, -0.24), right)
	_pose_arm(1, Vector3(-0.64, -0.78, -0.28), left)


func pose_right(grip: Vector3, handle_axis: Vector3) -> void:
	_forearms[1].hide()
	_hands[1].hide()
	var palm := grip + Vector3(0.024, -0.006, 0.024)
	_pose_arm(0, Vector3(0.69, -0.72, -0.24), palm)
	var grip_basis := Basis(Quaternion(Vector3.UP, handle_axis.normalized()))
	_hands[0].transform = Transform3D(grip_basis * Basis.from_scale(Vector3(0.96, 0.78, 0.96)), palm)


func pose_carry(point: Vector3) -> void:
	_forearms[1].hide()
	_hands[1].hide()
	_pose_arm(0, Vector3(0.68, -0.74, -0.22), point)
	var palm := Basis(Vector3.RIGHT, Vector3.FORWARD, Vector3.UP)
	_hands[0].transform = Transform3D(palm * Basis.from_scale(Vector3(1.02, 0.82, 0.78)), point)


func pose_left_grip(point: Vector3) -> void:
	_forearms[1].show()
	_hands[1].show()
	_pose_arm(1, Vector3(-0.67, -0.72, -0.25), point)
	_hands[1].scale = Vector3(0.72, 0.66, 0.76)


func _pose_arm(index: int, elbow: Vector3, hand: Vector3) -> void:
	var reach := hand - elbow
	var length := maxf(reach.length(), 0.001)
	var axis := reach / length
	var rotation_from_up := _arm_basis(axis, 1.0 if index == 0 else -1.0)
	_forearms[index].transform = Transform3D(
			rotation_from_up * Basis.from_scale(Vector3(1.0, length, 1.0)),
			elbow.lerp(hand, 0.5))
	_hands[index].transform = Transform3D(rotation_from_up, hand)


func _arm_basis(axis: Vector3, side: float) -> Basis:
	# 保持掌背朝外上侧，避免 Quaternion(UP, axis) 随俯仰产生不自然扭腕。
	var hint := (Vector3.UP + Vector3.RIGHT * (side * 0.25)).normalized()
	if absf(axis.dot(hint)) > 0.96:
		hint = Vector3.BACK
	var right := axis.cross(hint).normalized()
	var back := right.cross(axis).normalized()
	return Basis(right, axis, back)


func _build_hand_node(side: float) -> Node3D:
	# side = +1 右手（拇指在 -X 内侧），side = -1 左手（拇指在 +X 内侧）。
	var pivot := Node3D.new()
	var palm_mesh := _build_loft_mesh([
		{"y": -0.056, "rx": 0.041, "rz": 0.032, "ox": 0.0, "oz": 0.002},
		{"y": -0.022, "rx": 0.049, "rz": 0.036, "ox": -side * 0.003, "oz": 0.0},
		{"y": 0.022, "rx": 0.054, "rz": 0.033, "ox": -side * 0.002, "oz": -0.003},
		{"y": 0.048, "rx": 0.050, "rz": 0.028, "ox": 0.0, "oz": -0.008},
	], 10, true, true, _skin_mat)
	_attach_mesh(pivot, palm_mesh)

	# 微微弯曲的掌指块（食指到小指略带阶梯收窄）
	var finger_specs := [
		{"x": -side * 0.031, "w": 0.015, "len": 0.068, "curl": 0.46},
		{"x": -side * 0.010, "w": 0.016, "len": 0.074, "curl": 0.52},
		{"x": side * 0.012, "w": 0.015, "len": 0.069, "curl": 0.58},
		{"x": side * 0.032, "w": 0.013, "len": 0.056, "curl": 0.64},
	]
	for spec: Dictionary in finger_specs:
		var fx: float = spec["x"]
		var fw: float = spec["w"]
		var flen: float = spec["len"]
		var curl: float = spec["curl"]
		var fmesh := _build_loft_mesh([
			{"y": 0.0, "rx": fw, "rz": fw * 0.90, "ox": 0.0, "oz": 0.0},
			{"y": flen * 0.52, "rx": fw * 0.92, "rz": fw * 0.84, "ox": 0.0, "oz": -flen * 0.14},
			{"y": flen, "rx": fw * 0.72, "rz": fw * 0.68, "ox": 0.0, "oz": -flen * 0.36},
		], 8, true, true, _skin_mat)
		var fnode := _attach_mesh(pivot, fmesh)
		fnode.position = Vector3(fx, 0.038, -0.005)
		fnode.rotation = Vector3(-curl, 0.0, -side * 0.04)

	# 拇指（内侧前倾包握）
	var thumb_mesh := _build_loft_mesh([
		{"y": 0.0, "rx": 0.021, "rz": 0.019, "ox": 0.0, "oz": 0.0},
		{"y": 0.034, "rx": 0.017, "rz": 0.016, "ox": 0.0, "oz": -0.005},
		{"y": 0.064, "rx": 0.013, "rz": 0.012, "ox": 0.0, "oz": -0.014},
	], 8, true, true, _skin_mat)
	var thumb := _attach_mesh(pivot, thumb_mesh)
	thumb.position = Vector3(-side * 0.042, -0.004, -0.012)
	thumb.rotation = Vector3(-0.52, side * 0.32, side * 0.54)
	return pivot


func _build_loft_mesh(rings: Array, segments: int, cap_bottom: bool, cap_top: bool,
		mat: StandardMaterial3D) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(mat)
	var ring_count := rings.size()
	var verts: Array[PackedVector3Array] = []
	for r in range(ring_count):
		var spec: Dictionary = rings[r]
		var y: float = spec["y"]
		var rx: float = spec["rx"]
		var rz: float = spec["rz"]
		var ox: float = spec["ox"]
		var oz: float = spec["oz"]
		var row := PackedVector3Array()
		row.resize(segments)
		for s in range(segments):
			var a := TAU * float(s) / float(segments)
			row[s] = Vector3(ox + cos(a) * rx, y, oz + sin(a) * rz)
		verts.append(row)

	for r in range(ring_count - 1):
		var low := verts[r]
		var high := verts[r + 1]
		for s in range(segments):
			var sn := (s + 1) % segments
			var p0 := low[s]
			var p1 := low[sn]
			var p2 := high[sn]
			var p3 := high[s]
			# 外法线朝外（Godot 4 CW 正面绕序）
			st.add_vertex(p0)
			st.add_vertex(p1)
			st.add_vertex(p2)
			st.add_vertex(p0)
			st.add_vertex(p2)
			st.add_vertex(p3)

	if cap_bottom and ring_count > 0:
		var bspec: Dictionary = rings[0]
		var bc := Vector3(float(bspec["ox"]), float(bspec["y"]) - float(bspec["rz"]) * 0.25, float(bspec["oz"]))
		var brow := verts[0]
		for s in range(segments):
			var sn := (s + 1) % segments
			st.add_vertex(bc)
			st.add_vertex(brow[sn])
			st.add_vertex(brow[s])

	if cap_top and ring_count > 0:
		var tspec: Dictionary = rings[ring_count - 1]
		var tc := Vector3(float(tspec["ox"]), float(tspec["y"]) + float(tspec["rz"]) * 0.28, float(tspec["oz"]))
		var trow := verts[ring_count - 1]
		for s in range(segments):
			var sn := (s + 1) % segments
			st.add_vertex(tc)
			st.add_vertex(trow[s])
			st.add_vertex(trow[sn])

	st.generate_normals()
	return st.commit()


func _attach_mesh(parent: Node3D, shape: Mesh) -> MeshInstance3D:
	var inst := MeshInstance3D.new()
	inst.mesh = shape
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(inst)
	return inst


func _matte_material(color: Color, roughness: float, specular: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = roughness
	mat.metallic = 0.0
	mat.metallic_specular = specular
	mat.diffuse_mode = BaseMaterial3D.DIFFUSE_BURLEY
	return mat
