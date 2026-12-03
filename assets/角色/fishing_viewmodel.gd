extends Node3D

var _forearms: Array[MeshInstance3D] = []
var _hands: Array[MeshInstance3D] = []


func build(skin_color: Color) -> void:
	var skin := StandardMaterial3D.new()
	skin.albedo_color = skin_color
	skin.roughness = 0.83
	skin.metallic_specular = 0.26
	var arm := CylinderMesh.new()
	arm.top_radius = 0.051
	arm.bottom_radius = 0.076
	arm.height = 1.0
	arm.radial_segments = 8
	arm.material = skin
	var hand := SphereMesh.new()
	hand.radius = 0.058
	hand.height = 0.168
	hand.radial_segments = 10
	hand.rings = 5
	hand.material = skin
	for index in range(2):
		var forearm := _limb(arm)
		var palm := _limb(hand)
		_forearms.append(forearm)
		_hands.append(palm)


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
	_hands[0].transform = Transform3D(Basis(Quaternion(Vector3.UP, handle_axis))
			* Basis.from_scale(Vector3(1.0, 0.63, 1.0)), palm)


func pose_carry(point: Vector3) -> void:
	_forearms[1].hide()
	_hands[1].hide()
	_pose_arm(0, Vector3(0.68, -0.74, -0.22), point)
	var palm := Basis(Vector3.RIGHT, Vector3.FORWARD, Vector3.UP)
	_hands[0].transform = Transform3D(palm * Basis.from_scale(Vector3(1.0, 0.69, 0.62)), point)


func pose_left_grip(point: Vector3) -> void:
	_forearms[1].show()
	_hands[1].show()
	_pose_arm(1, Vector3(-0.67, -0.72, -0.25), point)
	_hands[1].scale = Vector3(0.62, 0.52, 0.68)


func _pose_arm(index: int, elbow: Vector3, hand: Vector3) -> void:
	var reach := hand - elbow
	var axis := reach.normalized()
	var rotation_from_up := Basis(Quaternion(Vector3.UP, axis))
	_forearms[index].transform = Transform3D(
			rotation_from_up * Basis.from_scale(Vector3(1.0, reach.length(), 1.0)),
			elbow.lerp(hand, 0.5))
	_hands[index].transform = Transform3D(rotation_from_up, hand)


func _limb(shape: Mesh) -> MeshInstance3D:
	var limb := MeshInstance3D.new()
	limb.mesh = shape
	limb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(limb)
	return limb
