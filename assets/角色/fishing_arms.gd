extends SkeletonModifier3D

signal right_socket_corrected(correction: Basis)

const HOLD_ELBOW_HINT := Vector3(0.52, -1.0, 0.15)
const WRIST_FLEX_WEIGHT := 0.42

var right_grip := Vector3.ZERO
var left_grip := Vector3.ZERO
var use_left_hand := true
var use_right_hand := true
var use_right_socket := false
var palm_up := false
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
	if use_right_hand and use_right_socket:
		_solve_right_socket(rig, _chains[0], wrist_target)
	elif use_right_hand:
		_solve(rig, _chains[0], wrist_target, Vector3(1.0, -0.7, 0.15))
	if use_left_hand:
		_solve(rig, _chains[1], rig.to_local(left_grip), Vector3(-1.0, -0.7, 0.15))


func _solve_right_socket(rig: Skeleton3D, chain: Vector3i, grip: Vector3) -> void:
	if chain.x < 0 or chain.y < 0 or chain.z < 0:
		return
	var desired := (rig.global_basis.inverse() * right_socket_basis).orthonormalized()
	_solve(rig, chain, grip, HOLD_ELBOW_HINT)
	var wrist_basis := _wrist_basis(rig, chain, desired)
	# 掌心与腕关节有偏移，按收敛后的腕向再校准一次握点。
	_solve(rig, chain, grip - wrist_basis * right_socket_offset, HOLD_ELBOW_HINT)
	wrist_basis = _wrist_basis(rig, chain, desired)
	var forearm := rig.get_bone_global_pose(chain.y)
	if palm_up:
		var axis := forearm.origin.direction_to(rig.get_bone_global_pose(chain.z).origin)
		var current_top := (forearm.basis.z - axis * forearm.basis.z.dot(axis)).normalized()
		var wanted_top := (wrist_basis.z - axis * wrist_basis.z.dot(axis)).normalized()
		if not current_top.is_zero_approx() and not wanted_top.is_zero_approx():
			var turned := forearm.basis.rotated(axis, current_top.signed_angle_to(wanted_top, axis))
			var upper := rig.get_bone_global_pose(chain.x).basis
			rig.set_bone_pose_rotation(chain.y, (upper.inverse() * turned).get_rotation_quaternion())
			forearm.basis = turned
	rig.set_bone_pose_rotation(chain.z, (forearm.basis.inverse() * wrist_basis).get_rotation_quaternion())
	right_socket_corrected.emit(wrist_basis.inverse() * desired)


func _wrist_basis(rig: Skeleton3D, chain: Vector3i, desired: Basis) -> Basis:
	var forearm := rig.get_bone_global_pose(chain.y)
	var wrist := rig.get_bone_global_pose(chain.z)
	var lower := forearm.origin.direction_to(wrist.origin)
	# 手掌沿前臂延伸，持物朝向只提供少量屈腕。
	var fingers := (lower - desired.y * WRIST_FLEX_WEIGHT).normalized()
	if palm_up:
		var across := desired.z.cross(fingers).normalized()
		if not across.is_zero_approx():
			return Basis(across, -fingers, across.cross(-fingers))
	return (Basis(Quaternion(-forearm.basis.y.normalized(), fingers)) * forearm.basis).orthonormalized()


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
