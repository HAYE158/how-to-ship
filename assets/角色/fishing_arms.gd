extends SkeletonModifier3D

var right_grip := Vector3.ZERO
var left_grip := Vector3.ZERO
var use_left_hand := true
var use_right_socket := false
var right_socket_basis := Basis.IDENTITY
var right_socket_offset := Vector3.ZERO
var _chains: Array[Vector3i] = []


func _ready() -> void:
	var rig := get_skeleton()
	for side in ["r", "l"]:
		_chains.append(Vector3i(rig.find_bone("upper_arm_" + side),
				rig.find_bone("forearm_" + side), rig.find_bone("hand_" + side)))


func _process_modification_with_delta(_delta: float) -> void:
	if _chains.size() != 2:
		return
	var rig := get_skeleton()
	var wrist_target := rig.to_local(right_grip)
	var desired_basis := rig.global_basis.inverse() * right_socket_basis
	if use_right_socket:
		wrist_target -= desired_basis * right_socket_offset
	_solve(rig, _chains[0], wrist_target, Vector3(1.0, -0.7, 0.15))
	var wrist := _chains[0].z
	if use_right_socket and wrist >= 0:
		var forearm := rig.get_bone_global_pose(_chains[0].y)
		rig.set_bone_pose_rotation(wrist, (forearm.basis.inverse() * desired_basis).get_rotation_quaternion())
	if use_left_hand:
		_solve(rig, _chains[1], rig.to_local(left_grip), Vector3(-1.0, -0.7, 0.15))


func _solve(rig: Skeleton3D, chain: Vector3i, grip: Vector3, elbow_hint: Vector3) -> void:
	if chain.x < 0 or chain.y < 0 or chain.z < 0:
		return
	var arm := rig.get_bone_rest(chain.y).origin
	var forearm := rig.get_bone_rest(chain.z).origin
	var shoulder := rig.get_bone_global_pose(chain.x).origin
	var reach := grip - shoulder
	if reach.length_squared() < 0.00001:
		return
	var direction := reach.normalized()
	var a := arm.length()
	var b := forearm.length()
	var distance := clampf(reach.length(), absf(a - b) + 0.003, a + b - 0.003)
	var along := (a * a - b * b + distance * distance) / (2.0 * distance)
	var bend := (elbow_hint - direction * elbow_hint.dot(direction)).normalized()
	var elbow := shoulder + direction * along + bend * sqrt(maxf(a * a - along * along, 0.0))
	_aim_bone(rig, chain.x, arm, elbow)
	_aim_bone(rig, chain.y, forearm, shoulder + direction * distance)


func _aim_bone(rig: Skeleton3D, index: int, child_offset: Vector3, target: Vector3) -> void:
	var bone := rig.get_bone_global_pose(index)
	var source := (bone.basis * child_offset).normalized()
	var aim := bone.origin.direction_to(target)
	if aim.is_zero_approx():
		return
	var parent := rig.get_bone_global_pose(rig.get_bone_parent(index))
	var aimed := Basis(Quaternion(source, aim)) * bone.basis
	rig.set_bone_pose_rotation(index, (parent.basis.inverse() * aimed).get_rotation_quaternion())
