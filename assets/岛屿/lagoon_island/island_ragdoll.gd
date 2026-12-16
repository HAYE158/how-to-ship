extends Node3D
## Physical links drive the existing clothed avatar only during the death interval.
# Bone, distal joint, parent link, radius, mass, swing in degrees.
const LINKS := [
	["pelvis","spine","",.155,7.,0.],
	["spine","chest","pelvis",.152,5.,27.],
	["chest","neck","spine",.18,7.,27.],
	["head","","chest",.181,3.,39.],
	["upper_arm_l","forearm_l","chest",.084,2.,97.],
	["forearm_l","hand_l","upper_arm_l",.072,1.6,74.],
	["upper_arm_r","forearm_r","chest",.084,2.,97.],
	["forearm_r","hand_r","upper_arm_r",.072,1.6,74.],
	["thigh_l","shin_l","pelvis",.104,4.,61.],
	["shin_l","foot_l","thigh_l",.09,2.,60.],
	["thigh_r","shin_r","pelvis",.104,4.,61.],
	["shin_r","foot_r","thigh_r",.09,2.,60.]
]
var run
var bones: Skeleton3D
var links := {}
var offsets := {}
var physics_was_active: bool
var process_was_active: bool
var saved_layer: int
var eye: Vector3
var back: Vector3
var aim: Vector3
var age := 0.
var wet := false

func start(host, push: Vector3) -> void:
	run = host
	var body: Player = run.body
	var avatar := body.avatar
	bones = avatar.skeleton
	eye = run.cam.position
	back = run.cam.basis.z.slide(Vector3.UP).normalized()
	if back.length_squared()<.8:
		back = Vector3.BACK
	saved_layer = body.collision_layer
	body.collision_layer = 0
	body.set_rowing(null)
	body.first_person = false
	body.apply_view_mode()
	body.show_held_item("",true)
	physics_was_active = body.is_physics_processing()
	process_was_active = body.is_processing()
	body.set_process(false)
	body.set_physics_process(false)
	avatar.show()
	for mesh in avatar.find_children("*","MeshInstance3D",true,false):
		mesh.transparency = 0.
	avatar.animations.active = false
	var drift := body.velocity.limit_length(6.)
	if run.skiff.mode!=0:
		drift = run.skiff.boat.linear_velocity
		run.skiff.boat.set_rower(0)
	body.velocity = Vector3.ZERO
	for spec in LINKS:
		var id := bones.find_bone(spec[0])
		var pose := bones.global_transform*bones.get_bone_global_pose(id)
		var a := pose.origin
		var b := a+pose.basis.y.normalized()*.12
		if spec[1]!="":
			b = bones.global_transform*bones.get_bone_global_pose(bones.find_bone(spec[1])).origin
		var part := RigidBody3D.new()
		part.name = spec[0]
		part.collision_layer = 0
		part.collision_mask = 1|128
		part.mass = spec[4]
		part.angular_damp = 2.8
		part.linear_damp = .27
		part.continuous_cd = true
		part.transform = Transform3D(Basis(Quaternion(Vector3.UP,a.direction_to(b))),a.lerp(b,.5))
		var shape := CapsuleShape3D.new()
		shape.radius = spec[3]
		shape.height = maxf(2.*shape.radius+.001,a.distance_to(b)+shape.radius*.97)
		var collision := CollisionShape3D.new()
		collision.shape = shape
		part.add_child(collision)
		add_child(part)
		links[id] = part
		offsets[id] = part.global_transform.affine_inverse()*pose
		var upper := clampf(a.y-body.position.y,.2,1.55)
		part.linear_velocity = drift+push.limit_length(1.)*(1.3+upper*1.45)
		part.angular_velocity = Vector3(.55*upper,.17,sin(id*4.)*.8)
		if spec[2]!="":
			var parent: RigidBody3D = links[bones.find_bone(spec[2])]
			var joint := ConeTwistJoint3D.new()
			joint.transform = Transform3D(Basis(Quaternion(Vector3.RIGHT,a.direction_to(b))),a)
			joint.node_a = NodePath("../"+str(parent.name))
			joint.node_b = NodePath("../"+str(part.name))
			joint.set_param(ConeTwistJoint3D.PARAM_SWING_SPAN,deg_to_rad(spec[5]))
			joint.set_param(ConeTwistJoint3D.PARAM_TWIST_SPAN,deg_to_rad(21.))
			add_child(joint)
	aim = links[bones.find_bone("chest")].position
	step(0.)

func step(dt: float) -> void:
	age += dt
	var inverse := bones.global_transform.affine_inverse()
	for id: int in links:
		var part: RigidBody3D = links[id]
		var depth := maxf(.04,run.map.flow.surface(part.position))-part.position.y
		if depth>0.:
			var f := smoothstep(0.,.38,depth)
			var flow: Vector3 = run.map.flow.current(part.position)
			part.apply_central_force((Vector3.UP*14.6+(flow-part.linear_velocity)*4.8)*part.mass*f)
			if not wet:
				wet = true
				run.art.splash(run,part.position,"c0eee6",3.5)
		bones.set_bone_global_pose(id,inverse*part.global_transform*offsets[id])
	var center: Vector3 = links[bones.find_bone("chest")].position.lerp(links[bones.find_bone("pelvis")].position,.37)
	aim = aim.lerp(center,1.-exp(-dt*14.))
	var anchor := aim+Vector3.UP*.18
	var desired := anchor+back*3.18+Vector3.UP*1.58+back.cross(Vector3.UP)*.55
	desired = eye.lerp(desired,.25+.75*smoothstep(0.,.26,age))
	desired.y = maxf(.54,desired.y)
	var hit: Dictionary = run.ray(anchor,desired)
	if hit:
		desired = hit.position+hit.normal*.21
	run.cam.position = desired
	if (desired-aim).slide(Vector3.UP).length()>.01:
		run.cam.look_at(aim)
	run.cam.h_offset = 0.
	run.cam.v_offset = 0.

func finish() -> void:
	var body: Player = run.body
	body.collision_layer = saved_layer
	bones.reset_bone_poses()
	body.avatar.animations.active = true
	body.set_physics_process(physics_was_active)
	body.set_process(process_was_active)
	body.first_person = not run.controls.third
	body.apply_view_mode()
	run.bag.selected_id = -1
	queue_free()
