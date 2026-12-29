extends Node3D
## F5 input and follow camera. Keep orbit rotation and translation on the same render frame.
const Canoe := preload("res://scripts/vehicles/canoe.gd")
const BUTTONS := {
	JOY_BUTTON_A:KEY_E, JOY_BUTTON_B:KEY_Q, JOY_BUTTON_Y:KEY_M,
	JOY_BUTTON_LEFT_SHOULDER:KEY_CTRL,
	JOY_BUTTON_DPAD_UP:KEY_UP, JOY_BUTTON_DPAD_DOWN:KEY_DOWN,
	JOY_BUTTON_DPAD_LEFT:KEY_H, JOY_BUTTON_DPAD_RIGHT:KEY_R,
	JOY_BUTTON_START:KEY_ESCAPE, JOY_BUTTON_BACK:KEY_V, JOY_BUTTON_RIGHT_STICK:KEY_SPACE
}
const AXES := ["move_left","move_right","move_forward","move_back"]
var run
var avatar: DockhandAvatar
var third := false
var move_direction := Vector3.ZERO
var vehicle_third := true
var look := Vector2.ZERO
var pull := 0.
var seated := 0.
var aboard := 0.
var arm_length := 0.
var last_mode := -1
var anchor_mode := -1
var transition := Vector3.ZERO
var arm_query := PhysicsShapeQueryParameters3D.new()
var pad := false
var axis_bindings := {}
var pad_id := 0
var veil := 0.
var occluders: Array[Node] = []


func setup(controller) -> void:
	run = controller
	avatar = run.body.avatar
	# Lagoon sets the tree policy before its children enter. Opt in only the
	# moving canoe and (while aboard) the rider. The camera is render-driven.
	run.cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	run.skiff.boat.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	# Compose the final orbit after the frame's input and impact rotation.
	process_priority = 50
	var shape := SphereShape3D.new()
	shape.radius = .17
	arm_query.shape = shape
	arm_query.collision_mask = 1 | Canoe.HULL_LAYER
	arm_query.exclude = [run.body.get_rid()]
	for i in 4:
		var ev := InputEventJoypadMotion.new()
		ev.device = -1
		ev.axis = JOY_AXIS_LEFT_X if i<2 else JOY_AXIS_LEFT_Y
		ev.axis_value = -1. if i%2==0 else 1.
		_bind(AXES[i],ev)
		var arrow := InputEventKey.new()
		arrow.keycode = [KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN][i]
		_bind(AXES[i],arrow)
	for action: String in ["sprint","jump"]:
		var button := InputEventJoypadButton.new()
		button.device = -1
		button.button_index = JOY_BUTTON_LEFT_STICK if action=="sprint" else JOY_BUTTON_RIGHT_STICK
		_bind(action,button)


func _bind(action: String, event: InputEvent) -> void:
	if not InputMap.action_has_event(action,event):
		InputMap.action_add_event(action,event)
		axis_bindings[event] = action


func _exit_tree() -> void:
	for event in axis_bindings:
		InputMap.action_erase_event(axis_bindings[event],event)


func adapt_event(event: InputEvent) -> InputEvent:
	if event is InputEventKey or (event is InputEventMouseButton and event.pressed):
		pad = false
	if event is InputEventJoypadMotion:
		if event.axis==JOY_AXIS_RIGHT_X:
			look.x = event.axis_value
		elif event.axis==JOY_AXIS_RIGHT_Y:
			look.y = event.axis_value
		if absf(event.axis_value)>.22:
			pad_id = event.device
			pad = true
	if event is not InputEventJoypadButton:
		return event
	pad_id = event.device
	pad = true
	var b: int = event.button_index
	if b in [JOY_BUTTON_X,JOY_BUTTON_RIGHT_SHOULDER]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = event.pressed
		return click
	if b in BUTTONS:
		var mapped: int = BUTTONS[b]
		if b==JOY_BUTTON_BACK and run.map.voyage.book.visible:
			mapped = KEY_TAB
		if run.page=="" and not run.map.voyage.book.visible:
			match b:
				JOY_BUTTON_DPAD_LEFT,JOY_BUTTON_DPAD_RIGHT:
					var slot := posmod(run.life.selected+(-1 if b==JOY_BUTTON_DPAD_LEFT else 1),run.life.slots.size())
					mapped = KEY_1+slot
				JOY_BUTTON_DPAD_UP: mapped = KEY_B
				JOY_BUTTON_DPAD_DOWN: mapped = KEY_F
		var key := InputEventKey.new()
		key.pressed = event.pressed
		key.physical_keycode = mapped
		key.keycode = mapped
		if mapped==KEY_Q and run.skiff.mode!=0:
			key.shift_pressed = Input.is_action_pressed("sprint")
		return key
	return event


func _mode() -> int:
	return 3 if run.ride or run.vehicles.mounted else run.skiff.mode


func _driving() -> bool:
	return run.skiff.mode==2 or run.ride or run.vehicles.mounted


func toggle() -> void:
	if _driving():
		vehicle_third = not vehicle_third
	else:
		third = not third
	run.angling.line._reset_line = true


func turn(motion: Vector2) -> void:
	var camera: Camera3D = run.cam
	camera.rotation.y -= motion.x
	camera.rotation.x = clampf(camera.rotation.x-motion.y,-1.5,1.5)


func eye() -> Vector3:
	return run.body.position+Vector3.UP*(1.355 if run.rest>=0 else 1.62-.265*seated)


# The crosshair picks a point in the rendered view. Check that the actual
# player can reach it as well, including while the spring arm is moving.
func reachable(at: Vector3, reach: float, tolerance := .12) -> bool:
	if run.body.position.distance_squared_to(at)>reach*reach:
		return false
	if pull<.001:
		return true
	var hit: Dictionary = run.ray(eye(),at,1 | Canoe.HULL_LAYER)
	return not hit or hit.position.distance_squared_to(at)<=tolerance*tolerance


func shoulder_offset(right: Vector3) -> Vector3:
	return right*.45 + Vector3.UP*lerpf(.38,.42,aboard)


func _follow(dt: float, external: bool, rowing: bool, speed: float) -> void:
	var camera: Camera3D = run.cam
	var body: Player = run.body
	seated = move_toward(seated,1. if rowing else 0.,dt*5.)
	pull = move_toward(pull,1. if external else 0.,dt*3.6)
	aboard = move_toward(aboard,1. if run.skiff.mode!=0 or run.ride or run.vehicles.mounted else 0.,dt*3.6)
	var pivot := eye()
	if run.skiff.mode!=0:
		# Stay attached to the rendered rider instead of the next physics pose.
		pivot += body.get_global_transform_interpolated().origin-body.global_position
	var mix_view := smoothstep(0.,1.,pull)
	var stride := minf(speed/3.85,1.) if not _driving() and body.is_on_floor() else 0.
	pivot.y += .026*stride*sin(run.map.elapsed*11.)*(1.-mix_view)
	if run.skiff.mode==1 and run.duel.kind>=0:
		pivot += camera.basis.x*run.duel.turn*sin(run.duel.lurch*PI/.48)*1.05
	var distance := lerpf(3.46,5.4,aboard)
	var arm := (camera.basis.z*distance + shoulder_offset(camera.basis.x))*mix_view
	# Boarding and taking a seat move the character instantly. Start the new
	# arm at the actual previous view, then follow the moving deck without lag.
	var mode := _mode()
	if last_mode!=mode:
		transition = Vector3.ZERO
		if last_mode>=0 and camera.position.distance_to(pivot+arm)<9.:
			transition = camera.position-pivot-arm
			arm_length = camera.position.distance_to(pivot)
		last_mode = mode
	transition *= exp(-dt*13.)
	if transition.length_squared()<.000001:
		transition = Vector3.ZERO
	arm += transition
	var allowed := arm.length()
	if allowed>.01:
		arm_query.transform = Transform3D(Basis.IDENTITY,pivot)
		arm_query.motion = arm
		var fractions := get_world_3d().direct_space_state.cast_motion(arm_query)
		if not fractions.is_empty():
			allowed *= fractions[0]
	# Obstructions shorten immediately, but clearing a rock never snaps outward.
	arm_length = minf(allowed,arm_length+dt*18.)
	camera.position = pivot+arm.normalized()*arm_length
	avatar.visible = body.first_person or (camera.position-pivot).dot(camera.basis.z)>=.86


func _process(dt: float) -> void:
	if not run or (run.busy() and run.rest<0) or run.map.voyage.book.visible or run.map.voyage.focus>=0:
		return
	# A seat command can arrive between simulation ticks. Wait for the new
	# rider anchor so the transition isn't calculated from the previous seat.
	if anchor_mode!=_mode():
		return
	if pad and look.length()>.18:
		turn(look.limit_length()*Vector2(2.55,1.84)*dt)
	var speed := Vector2(run.body.velocity.x,run.body.velocity.z).length()
	_follow(dt,vehicle_third if _driving() else third,run.skiff.mode==2,speed)


func aiming() -> bool:
	return run.elapsed<run.last_strike or run.sidearm.ads_held or run.angling.phase!=0 or run.claw.owner_id!=0 or run.claw.sweep_left>0.


func _physics_process(dt: float) -> void:
	if run.revival>0.:
		return
	var body: Player = run.body
	var camera: Camera3D = run.cam
	var rowing: bool = run.skiff.mode==2
	var external := vehicle_third if _driving() else third
	var focus: bool = run.map.voyage.focus>=0
	if focus:
		external = false
	var show_body := external or (not focus and arm_length>.92 and not body.first_person)
	if show_body==body.first_person:
		body.first_person = not show_body
		body.apply_view_mode()
	if run.life.hand:
		run.life.hand.visible = body.first_person and not rowing and run.rest<0 and not run.vehicles.boosting
	if rowing:
		var boat: Canoe = run.skiff.boat
		body.set_rowing(boat.seat,boat.right_grip,boat.left_grip)
		body.global_position = boat.seat.global_position
		body.velocity = Vector3.ZERO
		var forward := -boat.global_basis.z
		avatar.rotation.y = atan2(-forward.x,-forward.z)
		body._rowing_pose.set_stroke(boat.rowing_motion())
	else:
		body.set_rowing(null)
	if anchor_mode!=_mode():
		anchor_mode = _mode()
		body.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON if run.skiff.mode!=0 else Node.PHYSICS_INTERPOLATION_MODE_INHERIT
		# The camera already eases the seat change. Never interpolate the same
		# displacement a second time over one physics tick.
		body.reset_physics_interpolation()
	if run.page!="" or run.bag.panel.visible or run.map.voyage.book.visible:
		return
	if run.rest>=0:
		# Body faces the fire while the camera orbits independently.
		body.camera_rig.rotation.y = camera.rotation.y
		body.pitch_pivot.rotation.x = camera.rotation.x
		return
	if run.busy():
		return
	if focus:
		camera.position = eye()
		transition = Vector3.ZERO
		pull = 0.
		arm_length = 0.
		return
	var speed := Vector2(body.velocity.x,body.velocity.z).length()
	if not rowing:
		var facing := camera.rotation.y
		body.camera_rig.rotation.y = camera.rotation.y
		body.pitch_pivot.rotation.x = camera.rotation.x
		body._update_locomotion_animation(0. if _driving() else speed,body.velocity.y,_driving() or body.is_on_floor() or run.camp.on_crown or (run.skiff.mode==1 and run.skiff.boat.is_over_deck(body.position)))
		if run.vehicles.mounted:
			facing = run.vehicles.bike.rotation.y
		var attacking := aiming()
		if external and not run.vehicles.mounted and not attacking:
			# Same movement-facing and idle hold as the shore player.
			if not (run.ride and run.water.beached):
				body._update_avatar_facing(move_direction,dt)
		else:
			avatar.rotation.y = lerp_angle(avatar.rotation.y,facing,1.-exp(-dt*20.))
	var fade := 0.
	if external and camera.rotation.x<-.41:
		for den in run.life.dens:
			if den.who.visible:
				var dist: float = body.position.distance_to(den.who.position)
				fade = maxf(fade,.85*(1.-smoothstep(1.16,1.94,dist))*smoothstep(.41,.95,-camera.rotation.x))
	if fade>.001 or veil>0.:
		if occluders.is_empty():
			occluders = avatar.find_children("*","MeshInstance3D",true,false)
		veil = lerpf(veil,fade,1.-exp(-dt*14.))
		if veil<.001:
			veil = 0.
		for mesh in occluders:
			if is_instance_valid(mesh):
				mesh.transparency = veil
