extends Node3D
## Local exploration camera and input adapter. Fishing and encounters own their cameras.
const BUTTONS := {
	JOY_BUTTON_A:KEY_E, JOY_BUTTON_B:KEY_Q, JOY_BUTTON_Y:KEY_M,
	JOY_BUTTON_LEFT_SHOULDER:KEY_CTRL,
	JOY_BUTTON_DPAD_UP:KEY_UP, JOY_BUTTON_DPAD_DOWN:KEY_DOWN,
	JOY_BUTTON_DPAD_LEFT:KEY_H, JOY_BUTTON_DPAD_RIGHT:KEY_Z,
	JOY_BUTTON_START:KEY_ESCAPE, JOY_BUTTON_BACK:KEY_TAB, JOY_BUTTON_RIGHT_STICK:KEY_SPACE
}
const AXES := ["move_left","move_right","move_forward","move_back"]
var run
var avatar: DockhandAvatar
var third := false
var pose := &""
var pad := false
var axis_bindings := {}
var pad_id := 0
var veil := 0.
var occluders: Array[Node] = []


func setup(controller) -> void:
	run = controller
	avatar = run.body.avatar
	for i in 4:
		var ev := InputEventJoypadMotion.new()
		ev.device = -1
		ev.axis = JOY_AXIS_LEFT_X if i<2 else JOY_AXIS_LEFT_Y
		ev.axis_value = -1. if i%2==0 else 1.
		_bind(AXES[i],ev)
	for action: String in ["sprint","jump"]:
		var button := InputEventJoypadButton.new()
		button.device = -1
		button.button_index = JOY_BUTTON_LEFT_STICK if action=="sprint" else JOY_BUTTON_RIGHT_STICK
		_bind(action,button)


func _bind(action: String, event: InputEvent) -> void:
	if not InputMap.action_has_event(action,event):
		InputMap.action_add_event(action,event)
		axis_bindings[action] = event


func _exit_tree() -> void:
	for action in axis_bindings:
		InputMap.action_erase_event(action,axis_bindings[action])


func adapt_event(event: InputEvent) -> InputEvent:
	if event is InputEventKey or (event is InputEventMouseButton and event.pressed):
		pad = false
	if event is InputEventJoypadMotion:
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
		return key
	return event


func _physics_process(dt: float) -> void:
	if run.revival>0.:
		return
	var body: Player = run.body
	if run.skiff.mode==2:
		var boat = run.skiff.boat
		body.first_person = false
		body.set_rowing(boat.seat,boat.right_grip,boat.left_grip)
		body.global_position = boat.seat.global_position
		body.velocity = Vector3.ZERO
		var forward: Vector3 = -boat.seat.global_basis.z
		avatar.rotation.y = atan2(-forward.x,-forward.z)
		body._rowing_pose.set_stroke(boat.rowing_motion())
		avatar.show()
		return
	body.set_rowing(null)
	var external: bool = third and run.duel.kind<0 and not run.skiff.mode and not run.life.hand and run.rest<0
	if external==body.first_person:
		body.first_person = not external
		body.apply_view_mode()
	avatar.show()
	if run.busy() or run.map.voyage.book.visible or run.map.voyage.focus>=0 or run.skiff.mode==2:
		return
	var camera: Camera3D = run.cam
	if pad:
		var vec := Vector2(Input.get_joy_axis(pad_id,JOY_AXIS_RIGHT_X),Input.get_joy_axis(pad_id,JOY_AXIS_RIGHT_Y))
		if vec.length()>.18:
			camera.rotation.y -= vec.x*dt*2.55
			camera.rotation.x = clampf(camera.rotation.x-vec.y*dt*1.84,-1.45,1.45)
	var speed := Vector2(body.velocity.x,body.velocity.z).length()
	var facing := camera.rotation.y
	if speed>.25 and external:
		facing = atan2(-body.velocity.x,-body.velocity.z)
	body.camera_rig.rotation.y = camera.rotation.y
	body.pitch_pivot.rotation.x = camera.rotation.x
	body.swimming = body.position.y<-.48 and run.skiff.mode==0 and body.velocity.y<=.8
	body._update_locomotion_animation(speed,body.velocity.y,body.is_on_floor() or run.camp.on_crown or (run.skiff.mode==1 and run.skiff.boat.is_over_deck(body.position)))
	avatar.rotation.y = lerp_angle(avatar.rotation.y,facing,1.-exp(-dt*14.))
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
	if not external:
		return
	var eye := body.position+Vector3.UP*1.55
	var desired := eye+camera.basis.z*3.46+camera.basis.x*.45+Vector3.UP*.46
	var query := PhysicsRayQueryParameters3D.create(eye,desired)
	query.exclude = [body.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		desired = hit.position+hit.normal*.21
	if desired.distance_to(eye)<1.08:
		avatar.hide()
	else:
		camera.position = desired
