extends SceneTree
## Rotate the camera three times per simulation tick. A physics-only arm
## briefly leaves the player behind even if the yaw and final pose are correct.
class AfterCamera extends Node:
	signal composed
	func _process(_dt: float) -> void:
		composed.emit()


var g
var probe := AfterCamera.new()
var bad := false


func _initialize() -> void:
	call_deferred("_run")


func check(ok: bool, label: String) -> void:
	print("VIEW ",label," ", "PASS" if ok else "FAIL")
	bad = bad or not ok


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func key(code: Key, echo := false) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = true
	event.echo = echo
	g.map._unhandled_input(event)


func sweep(pad: bool) -> void:
	var stick := InputEventJoypadMotion.new()
	stick.axis = JOY_AXIS_RIGHT_X
	stick.axis_value = .8
	var mouse := InputEventMouseMotion.new()
	mouse.relative = Vector2(5.,0.)
	if pad:
		g.map._unhandled_input(stick)
	var drift := 0.
	var missed := 0
	var step_error := 0.
	var last: float = g.cam.rotation.y
	var expected := -.8*2.55/180. if pad else -5.*.00235
	for i in 190:
		await process_frame
		if not pad:
			g.map._unhandled_input(mouse)
		await probe.composed
		var eye: Vector3 = g.body.get_global_transform_interpolated().origin + Vector3.UP*(1.62-.265*g.controls.seated)
		var offset: float = g.cam.to_local(eye).x
		var yaw: float = g.cam.rotation.y
		if i>=9:
			var step := angle_difference(last,yaw)
			missed += int(absf(step)<.0001)
			step_error = maxf(step_error,absf(step-expected))
			drift = maxf(drift,absf(offset+(.0 if g.body.first_person else .45)))
		last = yaw
	if pad:
		stick.axis_value = 0.
		g.map._unhandled_input(stick)
	var device := "stick" if pad else "mouse"
	print("VIEW mode=",g.skiff.mode," first=",g.body.first_person," input=",device," skipped=",missed," drift_m=",drift," step_error_rad=",step_error)
	check(missed==0 and step_error<.0001 and drift<.001,"uniform "+device+" orbit")


func change_seat() -> void:
	var previous: Vector3 = g.cam.position
	var largest := 0.
	key(KEY_E)
	for i in 60:
		await probe.composed
		largest = maxf(largest,previous.distance_to(g.cam.position))
		previous = g.cam.position
	print("VIEW seat largest_step_m=",largest)
	check(largest<.2,"no single-tick seat snap")


func _run() -> void:
	if "--op" not in OS.get_cmdline_user_args():
		quit(2)
		return
	var stage := load("res://assets/岛屿/lagoon_island/main.tscn").instantiate() as Node
	var previous := physics_interpolation
	root.add_child(stage)
	g = stage.campaign
	g.test = true
	probe.process_priority = 100
	stage.add_child(probe)
	await frames(35)
	check(g.op.active and g.state.path.is_empty() and g.skiff.mode==1 and g.body.first_person,"standing on the deck")
	key(KEY_V)
	key(KEY_V,true)
	await frames(32)
	check(not g.body.first_person,"one V per press")
	await sweep(false)
	await sweep(true)
	key(KEY_V)
	await frames(30)
	check(g.body.first_person,"deck first person")
	await change_seat()
	await frames(16)
	check(g.skiff.mode==2 and not g.body.first_person,"rowing defaults to third person")
	Input.action_press("move_forward")
	await frames(38)
	await sweep(false)
	await sweep(true)
	key(KEY_V)
	await frames(34)
	check(g.body.first_person and g.skiff.mode==2,"first person while driving")
	await sweep(false)
	await sweep(true)
	Input.action_release("move_forward")
	key(KEY_V)
	await frames(35)
	await change_seat()
	await frames(20)
	check(g.skiff.mode==1 and g.body.first_person,"standing restores first person")
	key(KEY_E)
	await frames(30)
	key(KEY_V)
	await frames(30)
	key(KEY_E)
	await frames(32)
	key(KEY_V)
	await frames(26)
	check(g.skiff.mode==1 and not g.body.first_person,"deck choice is independent")
	key(KEY_E)
	await frames(32)
	check(g.skiff.mode==2 and g.body.first_person,"driving choice restored")
	stage.queue_free()
	await frames(10)
	check(physics_interpolation==previous,"scene releases interpolation")
	print("VIEW-CHECK ", "FAIL" if bad else "PASS")
	quit(1 if bad else 0)
