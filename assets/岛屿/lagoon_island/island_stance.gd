extends SkeletonModifier3D
## The arm IK runs after this modifier so hands stay on their targets.

var riding := false
var surf := -1.
var turn := 0.
var crouch := 0.
var roll := 0.
var flex := .08
var bones := {}


func _ready() -> void:
	for key in ["root","chest","spine","thigh_l","thigh_r","shin_l","shin_r"]:
		bones[key] = get_skeleton().find_bone(key)


func _process_modification_with_delta(_dt: float) -> void:
	var rig := get_skeleton()
	if surf>=0.:
		var tuck := sin(surf*PI)
		var bend := .22+.65*tuck
		rig.set_bone_pose_position(bones.root,Vector3.UP*(.09+.075*tuck))
		rig.set_bone_pose_rotation(bones.spine,Quaternion.from_euler(Vector3(-bend*.38,.24,.14*tuck)))
		rig.set_bone_pose_rotation(bones.thigh_l,Quaternion(Vector3.RIGHT,bend+.23))
		rig.set_bone_pose_rotation(bones.thigh_r,Quaternion(Vector3.RIGHT,bend-.23))
		for shin in [bones.shin_l,bones.shin_r]:
			rig.set_bone_pose_rotation(shin,Quaternion(Vector3.RIGHT,-2.*bend))
		return
	if not riding:
		if crouch>0.:
			rig.set_bone_pose_position(bones.root,rig.get_bone_pose_position(bones.root)-Vector3.UP*.095*crouch)
			for thigh in [bones.thigh_l,bones.thigh_r]:
				rig.set_bone_pose_rotation(thigh,Quaternion(Vector3.RIGHT,.36*crouch)*rig.get_bone_pose_rotation(thigh))
			for shin in [bones.shin_l,bones.shin_r]:
				rig.set_bone_pose_rotation(shin,Quaternion(Vector3.RIGHT,-.72*crouch)*rig.get_bone_pose_rotation(shin))
		rig.set_bone_pose_rotation(bones.chest,Quaternion(Vector3.UP,turn)*Quaternion(Vector3.BACK,roll)*rig.get_bone_pose_rotation(bones.chest))
		return
	rig.set_bone_pose_position(bones.root,Vector3.UP*(.127-.42*flex*flex))
	rig.set_bone_pose_rotation(bones.spine,Quaternion.from_euler(Vector3(-.13-flex*.4,0,turn*.52)))
	rig.set_bone_pose_rotation(bones.thigh_l,Quaternion.from_euler(Vector3(.21+flex,0,.054)))
	rig.set_bone_pose_rotation(bones.thigh_r,Quaternion.from_euler(Vector3(-.21+flex,0,-.054)))
	for shin in [bones.shin_l,bones.shin_r]:
		rig.set_bone_pose_rotation(shin,Quaternion(Vector3.RIGHT,-2.*flex))
