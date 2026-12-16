extends RefCounted
## Closed-loop virtual stick used only by regression tests. No transform writes.
static func steer(tree: SceneTree,skiff,goals: Array,reverse := false) -> bool:
	var boat: RigidBody3D = skiff.boat
	var throttle := "move_back" if reverse else "move_forward"
	var ok := true
	for goal: Vector2 in goals:
		var reached := false
		for i in 1050:
			var to := goal-Vector2(boat.position.x,boat.position.z)
			var face := -to if reverse else to
			var nose := -boat.basis.z
			var diff := angle_difference(atan2(-nose.x,-nose.z),atan2(-face.x,-face.y))
			var turn := clampf(-diff*2.3+boat.angular_velocity.y*1.14,-1.,1.)
			Input.action_release("move_left")
			Input.action_release("move_right")
			if absf(turn)>.02:
				Input.action_press("move_right" if turn>0 else "move_left",absf(turn))
			var stop: bool = goal==goals.back()
			var speed := 1. if not stop else clampf(to.length()*.18,.24,1.)
			if absf(diff)<.8:
				Input.action_press(throttle,speed*clampf(1.2-absf(diff),.28,1.))
			else:
				Input.action_release(throttle)
			if to.length()<(1.14 if stop else 2.48):
				reached = true
				break
			await tree.physics_frame
		print("ROW ",goal," boat=",boat.position," reached=",reached)
		if not reached:
			ok = false
			break
	for action in [throttle,"move_left","move_right"]:
		Input.action_release(action)
	for frame in 32:
		await tree.physics_frame
	return ok
