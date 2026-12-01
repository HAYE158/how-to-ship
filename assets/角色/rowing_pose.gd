extends SkeletonModifier3D

var _root: int
var _chest: int
var _thighs: Array[int] = []
var _shins: Array[int] = []


func _ready() -> void:
	var rig := get_skeleton()
	_root = rig.find_bone("root")
	_chest = rig.find_bone("chest")
	for side in ["l", "r"]:
		_thighs.append(rig.find_bone("thigh_" + side))
		_shins.append(rig.find_bone("shin_" + side))


func _process_modification_with_delta(_delta: float) -> void:
	var rig := get_skeleton()
	rig.set_bone_pose_position(_root, Vector3.DOWN * 0.265)
	rig.set_bone_pose_rotation(_chest, Quaternion(Vector3.RIGHT, -0.12))
	for index in _thighs:
		rig.set_bone_pose_rotation(index, Quaternion(Vector3.RIGHT, 1.38))
	for index in _shins:
		rig.set_bone_pose_rotation(index, Quaternion(Vector3.RIGHT, -1.42))
