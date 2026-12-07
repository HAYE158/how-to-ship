extends SkeletonModifier3D

## 划船坐姿骨骼修改器：接收独木舟双桨相位与左右划力，驱动躯干前后俯仰、
## 轻微转肩与头部视线补偿；停桨时平滑回落到放松坐姿。

const REST_SEAT_DROP := 0.265
const REST_SPINE_PITCH := -0.02
const REST_CHEST_PITCH := -0.10
const REST_HEAD_PITCH := 0.06
const PITCH_AMPLITUDE_SPINE := 0.14
const PITCH_AMPLITUDE_CHEST := 0.16
const TURN_YAW_AMPLITUDE := 0.15
const ROLL_AMPLITUDE := 0.045
const CLAVICLE_SWEEP := 0.12

var _root: int = -1
var _pelvis: int = -1
var _spine: int = -1
var _chest: int = -1
var _head: int = -1
var _clavicle_l: int = -1
var _clavicle_r: int = -1
var _thighs: Array[int] = []
var _shins: Array[int] = []

var _phase := 0.0
var _left_stroke := 0.0
var _right_stroke := 0.0
var _smooth_pitch := 0.0
var _smooth_yaw := 0.0
var _smooth_roll := 0.0
var _smooth_lift := 0.0
var _smooth_clav_l := 0.0
var _smooth_clav_r := 0.0


func _ready() -> void:
	var rig := get_skeleton()
	_root = rig.find_bone("root")
	_pelvis = rig.find_bone("pelvis")
	_spine = rig.find_bone("spine")
	_chest = rig.find_bone("chest")
	_head = rig.find_bone("head")
	_clavicle_l = rig.find_bone("clavicle_l")
	_clavicle_r = rig.find_bone("clavicle_r")
	for side in ["l", "r"]:
		_thighs.append(rig.find_bone("thigh_" + side))
		_shins.append(rig.find_bone("shin_" + side))


## motion = Vector3(phase_rad, left_stroke [-1..1], right_stroke [-1..1])
func set_stroke(motion: Vector3) -> void:
	_phase = motion.x
	_left_stroke = clampf(motion.y, -1.0, 1.0)
	_right_stroke = clampf(motion.z, -1.0, 1.0)


func reset_stroke() -> void:
	_left_stroke = 0.0
	_right_stroke = 0.0
	_smooth_pitch = 0.0
	_smooth_yaw = 0.0
	_smooth_roll = 0.0
	_smooth_lift = 0.0
	_smooth_clav_l = 0.0
	_smooth_clav_r = 0.0


func _process_modification_with_delta(delta: float) -> void:
	var rig := get_skeleton()
	if rig == null:
		return
	var dt := maxf(delta, 0.0)
	var effort := maxf(absf(_left_stroke), absf(_right_stroke))
	var active_stroke := effort > 0.02
	var wave := sin(_phase)
	var dip_wave := cos(_phase)
	var mean_stroke := 0.5 * (_left_stroke + _right_stroke)
	var steer_diff := _left_stroke - _right_stroke

	# canoe._pose_oar 中 sin(phase) * stroke > 0 时桨柄前送（-Z），躯干顺势前倾（-X）；
	# sin(phase) * stroke < 0 时桨柄后拉（+Z），躯干后仰发力（+X）。
	var target_pitch := -wave * mean_stroke if active_stroke else 0.0
	var target_yaw := -wave * steer_diff * TURN_YAW_AMPLITUDE if active_stroke else 0.0
	var target_roll := (steer_diff * 0.65 + wave * steer_diff * 0.35) * ROLL_AMPLITUDE if active_stroke else 0.0
	var target_lift := 0.014 * dip_wave * effort if active_stroke else 0.0
	var target_clav_l := -wave * _left_stroke * CLAVICLE_SWEEP if active_stroke else 0.0
	var target_clav_r := wave * _right_stroke * CLAVICLE_SWEEP if active_stroke else 0.0

	var rate := 12.0 if active_stroke else 5.5
	var blend := 1.0 - exp(-rate * dt) if dt > 0.0 else 1.0
	_smooth_pitch = lerpf(_smooth_pitch, target_pitch, blend)
	_smooth_yaw = lerpf(_smooth_yaw, target_yaw, blend)
	_smooth_roll = lerpf(_smooth_roll, target_roll, blend)
	_smooth_lift = lerpf(_smooth_lift, target_lift, blend)
	_smooth_clav_l = lerpf(_smooth_clav_l, target_clav_l, blend)
	_smooth_clav_r = lerpf(_smooth_clav_r, target_clav_r, blend)

	if _root >= 0:
		rig.set_bone_pose_position(_root, Vector3(0.0, -REST_SEAT_DROP + _smooth_lift, 0.0))
	if _pelvis >= 0:
		rig.set_bone_pose_rotation(_pelvis, Quaternion.from_euler(Vector3(
			_smooth_pitch * 0.06,
			_smooth_yaw * 0.18,
			_smooth_roll * 0.35
		)))
	if _spine >= 0:
		rig.set_bone_pose_rotation(_spine, Quaternion.from_euler(Vector3(
			REST_SPINE_PITCH + _smooth_pitch * PITCH_AMPLITUDE_SPINE,
			_smooth_yaw * 0.38,
			_smooth_roll * 0.55
		)))
	if _chest >= 0:
		rig.set_bone_pose_rotation(_chest, Quaternion.from_euler(Vector3(
			REST_CHEST_PITCH + _smooth_pitch * PITCH_AMPLITUDE_CHEST,
			_smooth_yaw * 0.62,
			_smooth_roll * 0.45
		)))
	if _head >= 0:
		var total_dyn_pitch := _smooth_pitch * (0.06 + PITCH_AMPLITUDE_SPINE + PITCH_AMPLITUDE_CHEST)
		rig.set_bone_pose_rotation(_head, Quaternion.from_euler(Vector3(
			REST_HEAD_PITCH - total_dyn_pitch * 0.78,
			-_smooth_yaw * 0.55,
			-_smooth_roll * 0.50
		)))
	if _clavicle_l >= 0:
		rig.set_bone_pose_rotation(_clavicle_l, Quaternion.from_euler(Vector3(0.0, _smooth_clav_l, 0.0)))
	if _clavicle_r >= 0:
		rig.set_bone_pose_rotation(_clavicle_r, Quaternion.from_euler(Vector3(0.0, _smooth_clav_r, 0.0)))
	for index in _thighs:
		if index >= 0:
			rig.set_bone_pose_rotation(index, Quaternion(Vector3.RIGHT, 1.38))
	for index in _shins:
		if index >= 0:
			rig.set_bone_pose_rotation(index, Quaternion(Vector3.RIGHT, -1.42))
