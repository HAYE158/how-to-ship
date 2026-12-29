extends SceneTree
## Work order 08 B. Exercise actual F5 inputs, water levels, collision shapes and canoe.
const Canoe := preload("res://scripts/vehicles/canoe.gd")
const State := preload("res://assets/岛屿/lagoon_island/island_state.gd")
const Zone := preload("res://assets/水/water_zone.gd")
const Flow := preload("res://assets/岛屿/lagoon_island/island_flow.gd")
var g
var s
var boat: Canoe
var a: Player
var bad := false
var kicks := 0
var braces := 0


func _initialize() -> void:
	call_deferred("_run")


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func check(ok: bool, label: String) -> void:
	print("SURVIVAL ",label," ", "PASS" if ok else "FAIL")
	if not ok:
		bad = true
		print("feet=",a.position," speed=",a.velocity," depth=",g.water.depth," stamina=",g.water.stamina," mode=",s.mode," page=",g.page," hull=",boat.hull)


func key(k: Key, shift := false) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = k
	e.shift_pressed = shift
	e.pressed = true
	g.map._unhandled_input(e)


func pad_axis(axis: JoyAxis, value: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.axis = axis
	e.axis_value = value
	g.map._unhandled_input(e)


func wall(at: Vector3, size: Vector3) -> StaticBody3D:
	var block := StaticBody3D.new()
	var node := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	node.shape = box
	block.add_child(node)
	block.position = at
	root.add_child(block)
	return block


func _camera() -> void:
	var c = g.controls
	g.op.apply("op_boat")
	await frames(28)
	check(a.first_person and c.vehicle_third,"land and canoe defaults")
	key(KEY_V)
	await frames(6)
	check(c.pull>0. and c.pull<1. and not a.first_person,"partial orbit while holding rod")
	var back := InputEventJoypadButton.new()
	back.button_index = JOY_BUTTON_BACK
	back.pressed = true
	g.map._unhandled_input(back)
	await frames(25)
	check(a.first_person and not c.third,"Back restores land view")
	g.map.voyage.book.unlock(0)
	g.map.voyage.book.unlock(1)
	key(KEY_TAB)
	check(g.map.voyage.book.visible and g.map.voyage.book.page==0 and not c.third,"book takes Tab priority")
	key(KEY_N)
	g.op.apply("op_water")
	await frames(30)
	check(s.mode==1 and a.first_person and c.arm_length<.01 and boat.hull==70.,"idle deck defaults to on-foot view")
	key(KEY_4)
	key(KEY_V)
	await frames(24)
	check(not a.first_person and c.third and c.vehicle_third,"V on deck with fruit")
	key(KEY_3)
	key(KEY_V)
	await frames(24)
	check(a.first_person and not c.third and c.vehicle_third,"V on deck with pistol")
	g.life.equip(-1)
	a.position = boat.seat_exit_position()
	await frames(5)
	var initial: Vector3 = g.cam.position
	key(KEY_E)
	await frames(1)
	check(s.mode==2 and g.cam.position.distance_to(initial)<.55,"smooth seat entry")
	var before: Vector3 = g.cam.rotation
	var mouse := InputEventMouseMotion.new()
	mouse.relative = Vector2(230,120)
	g.map._unhandled_input(mouse)
	await frames(20)
	check(not a.first_person and c.arm_length>4.,"taking the oars defaults to third person")
	var yaw: float = angle_difference(before.y,g.cam.rotation.y)
	check(absf(yaw+.5405)<.01 and absf(g.cam.rotation.x-before.x+.282)<.01,"mouse yaw and pitch persist at oars")
	before = g.cam.rotation
	pad_axis(JOY_AXIS_RIGHT_X,-.8)
	pad_axis(JOY_AXIS_RIGHT_Y,.5)
	Input.action_press("move_forward")
	await frames(10)
	check(boat.drive.y>.9 and is_zero_approx(boat.drive.x) and g.cam.rotation.x<before.x-.08 and angle_difference(before.y,g.cam.rotation.y)>.19,"stick pans independently of steering")
	Input.action_release("move_forward")
	pad_axis(JOY_AXIS_RIGHT_X,0.)
	pad_axis(JOY_AXIS_RIGHT_Y,0.)
	key(KEY_V)
	g.water.stamina = 3.
	await frames(22)
	check(a.first_person and g.water.stamina==3.,"seat does not refill")
	key(KEY_V)
	await frames(24)
	check(not a.first_person and c.vehicle_third,"V restores third person at oars")
	key(KEY_E)
	await frames(24)
	check(s.mode==1 and a.first_person and g.water.stamina==10.,"standing restores walking view and deck support")
	g.op.apply("op_boat")
	await frames(26)
	check(a.first_person and c.vehicle_third,"land preference independent of boat")
	# Keep a controllable wall behind a stationary avatar, then remove it.
	a.position = Vector3(10.,5.,62.)
	g.cam.rotation = Vector3.ZERO
	var platform := wall(a.position-Vector3.UP*.15,Vector3(5.,.3,6.))
	key(KEY_V)
	await frames(30)
	var fully_out: float = c.arm_length
	var block := wall(c.eye()+Vector3.BACK*1.65,Vector3(4.,6.,.16))
	await frames(3)
	var near: float = c.arm_length
	check(fully_out>3. and near<1.6 and not c.reachable(c.eye()+Vector3.BACK*2.4,5.),"wall retracts camera and blocks interaction")
	block.queue_free()
	await frames(3)
	check(c.arm_length>near and c.arm_length<fully_out,"gradual arm recovery")
	await frames(16)
	check(absf(c.arm_length-fully_out)<.05 and not c.reachable(c.eye()+Vector3.FORWARD*6.,3.),"full recovery without extending reach")
	platform.queue_free()
	key(KEY_V)


func _swim() -> void:
	g.op.apply("op_water")
	s.step_off_deck()
	a.position = Vector3(10.,.04,62.)
	a.velocity = Vector3.ZERO
	var water = g.water
	g.life.health = 95.
	g.life.hurt()
	await frames(55)
	check(a.position.y<-.8 and not water.submerged and g.life.health==95. and water.stamina==10.,"idle sinking before crown submerges")
	Input.action_press("move_left")
	var start: Vector3 = a.position
	await frames(55)
	Input.action_release("move_left")
	check(a.position.distance_to(start)>2. and water.stamina==10. and water.submerged and g.life.health<95. and g.life.hurt_clock<.05,"horizontal swim costs nothing and drowning stalls regen")
	key(KEY_V)
	g.menu("pause")
	var hp: float = g.life.health
	await frames(25)
	check(water.submerged and is_equal_approx(g.life.health,hp),"pause preserves immersion")
	g._close()
	await frames(26)
	check(absf(water.depth-water.SINK_LIMIT)<.02 and g.life.health<hp,"deepest position stable after view change")
	for i in 10:
		Input.action_press("jump")
		await frames(8)
		Input.action_release("jump")
		var dry_hp: float = g.life.health
		await frames(27)
		check(not water.submerged and a.position.y>.46 and water.stamina==9-i and kicks==i+1 and g.life.health==dry_hp,"single kick clears surface %d"%(i+1))
		for j in 165:
			if water.submerged:
				break
			await physics_frame
	check(water.stamina==0. and water.submerged and g.move_velocity(Vector3.RIGHT).length()<2.,"exhausted slow swim")
	Input.action_press("jump")
	await frames(6)
	Input.action_release("jump")
	check(a.position.y<-1.72 and kicks==10 and water.stamina==0.,"no midwater refill")
	var floor_block := wall(a.position-Vector3.UP*.08,Vector3(2.,.2,2.))
	await frames(15)
	check(a.is_on_floor() and water.stamina==0.,"submerged floor is not dry ground")
	floor_block.queue_free()
	key(KEY_V)
	g.travel(2)
	await frames(12)
	check(water.stamina==10. and not water.submerged,"dry pier restores stamina")
	var spring := Vector3(-30.,8.18,-25.)
	var brook := Vector3(Flow.mid(19.),1.,-19.)
	check(absf(g.angling.water_level(spring)-10.04)<.02 and g.angling.water_level(brook)>1. and absf(g.angling.water_level(Vector3(10.,0.,62.))-.08)<.01,"cave stream and sea have independent surfaces")
	a.position = spring
	g.water.tick(.016)
	check(water.submerged,"cave crown uses local surface")
	a.position.y += .1
	g.water.tick(.016)
	check(not water.submerged,"cave crown clears local surface")


func _rescue() -> void:
	g.op.apply("op_rescue")
	await frames(12)
	check(g.water.stamina==0. and s.is_water_climb(a.position) and g.state.path.is_empty(),"isolated rescue preset")
	for offset: Vector3 in [Vector3.RIGHT*1.48,Vector3.LEFT*1.48,Vector3.FORWARD*2.86,Vector3.BACK*2.86]:
		s.step_off_deck()
		a.position = boat.to_global(offset)
		a.position.y = -1.86
		a.velocity = Vector3.ZERO
		g.life.health = 98.
		g.water.stamina = 0.
		await frames(36)
		var prior := braces
		Input.action_press("jump")
		await frames(2)
		Input.action_release("jump")
		check(braces==prior+1 and not a.try_boat_brace(g.water.depth,boat),"one use per launch "+str(offset))
		await frames(36)
		check(a.position.y>.45 and g.water.stamina==0.,"free kick from depth "+str(offset))
		for i in 174:
			if g.water.submerged:
				break
			await physics_frame
		check(s.is_water_climb(a.position) and g.water.stamina==0.,"climb in waves "+str(offset))
		key(KEY_E)
		await frames(8)
		check(s.mode==1 and g.water.stamina==10.,"supported deck restores "+str(offset))
	s.step_off_deck()
	a.position = boat.to_global(Vector3(1.54,-1.,0.))
	a.velocity = Vector3.ZERO
	g.water.stamina = 0.
	var block := wall(boat.to_global(Vector3(1.16,0.,0.)),Vector3(.045,5.,1.7))
	await frames(9)
	check(not a.try_boat_brace(g.water.depth,boat),"no brace through a wall")
	block.queue_free()
	await frames(3)
	check(a.try_boat_brace(g.water.depth,boat),"brace after clearing wall")
	g.life.health = .1
	g.damage_boat(120.)
	a.position = Vector3(10.,-1.86,62.)
	a.velocity = Vector3.ZERO
	await frames(6)
	check(g.revival>3.8 and g.ragdoll!=null and boat.sunk and not a.try_boat_brace(1.9,boat),"sunk canoe and one drowning knockout")
	await frames(242)
	check(g.revival==0. and g.life.health==100. and g.ragdoll==null and a.first_person,"four second recovery restores land view")


func _equipment_and_escape() -> void:
	g.op.apply("op_boat")
	await frames(12)
	var c = g.controls
	a.position = Vector3(18.,.1,24.)
	a.velocity = Vector3.ZERO
	g.data.board = true
	key(KEY_R)
	await frames(25)
	check(g.ride and not a.first_person,"surfboard uses vehicle view")
	Input.action_press("jump")
	await frames(3)
	Input.action_release("jump")
	await frames(17)
	check(g.ride and a.position.y>.81 and g.board.basis.y.y<-.8,"board rolls under airborne rider")
	var vy: float = a.velocity.y
	Input.action_press("jump")
	await frames(3)
	Input.action_release("jump")
	check(a.velocity.y<vy and g.water.air>.3,"no air jump")
	await frames(24)
	check(g.ride and g.water.air<0. and g.board.basis.y.y>.99 and absf(a.position.y-.06)<.01,"level board after landing")
	key(KEY_V)
	await frames(20)
	check(g.ride and a.first_person,"surfboard toggles")
	key(KEY_R)
	await frames(12)
	check(not g.ride and a.first_person and not c.vehicle_third,"surfboard exit preserves both")
	c.vehicle_third = true
	g.op.apply("op_boat")
	await frames(9)
	key(KEY_V)
	await frames(24)
	g.map.voyage.book.owned[1] = true
	a.position = g.map.voyage.LEDGE
	a.velocity = Vector3.ZERO
	key(KEY_TAB)
	await frames(4)
	check(g.map.voyage.focus>=0 and c.third and a.first_person and g.cam.fov<25.,"landmark priority")
	key(KEY_V)
	await frames(24)
	check(g.map.voyage.focus<0 and a.first_person and not c.third and g.cam.fov>66.,"V releases lookout and switches view")
	key(KEY_V)
	await frames(24)
	check(g.map.voyage.focus<0 and not a.first_person and c.third,"V at lookout still changes perspective")
	g.op.apply("op_shark")
	await frames(3)
	check(g.duel.kind==2,"offshore entry before deck tests")
	g.withdraw()
	g.life.equip(0)
	await frames(24)
	g.angling.press(true)
	key(KEY_V)
	await frames(18)
	check(g.angling.phase!=0 and a.first_person,"windup survives V")
	g.angling.reset()
	g.life.equip(2)
	key(KEY_V)
	var ads := InputEventMouseButton.new()
	ads.button_index = MOUSE_BUTTON_RIGHT
	ads.pressed = true
	Input.parse_input_event(ads)
	await frames(22)
	check(g.sidearm.ads_held and not a.first_person and g.cam.fov<66.,"ADS with deck preference")
	key(KEY_E)
	await frames(25)
	ads.pressed = false
	Input.parse_input_event(ads)
	check(s.mode==2 and not g.sidearm.ads_held and g.cam.fov>66.,"seat releases zoom")
	key(KEY_E)
	await frames(15)
	g._begin(2)
	boat.damage_hull(10.,"test")
	g.repair_wait = 0.
	await frames(6)
	check(boat.hull==90. and g.repair_wait>=7.9,"shark interrupts deck repair")
	key(KEY_E)
	await frames(6)
	check(s.mode==2 and boat.hull==90. and g.repair_wait>=7.9,"shark interrupts paused rowing")
	g.damage_boat(120.)
	g.cam.rotation = Vector3.ZERO
	g.water.stamina = 0.
	Input.action_press("move_forward")
	for i in 470:
		await physics_frame
		if g.duel.kind<0 or g.revival>0.:
			break
	Input.action_release("move_forward")
	print("SURVIVAL escaped at ",a.position," HP ",g.life.health)
	check(boat.sunk and g.duel.kind<0 and g.revival==0. and g.life.health>0. and a.position.z<g.op.DEEP_START.z-8.
		and g.map.water_zones.depth_at(a.position)!=Zone.Depth.DEEP,"swim clear of shark after sinking")
	await frames(42)
	check(not g.water.submerged and g.water.stamina==0.,"head clears at shoal without a free kick")


func _repair() -> void:
	g.op.apply("op_boat")
	await frames(10)
	key(KEY_E)
	await frames(8)
	g.damage_boat(30.,"test")
	key(KEY_Q,true)
	await frames(20)
	check(s.mode==0 and boat.hull==70.,"mooring no longer restores hull")
	var wait: float = g.repair_wait
	g.menu("pause")
	await frames(10)
	check(is_equal_approx(g.repair_wait,wait),"pause stops repair clock")
	g._close()
	g.repair_wait = 0.
	g.duel.kind = 2
	g._repair_boat(2.)
	g.duel.kind = -1
	check(g.repair_wait==g.REPAIR_DELAY and boat.hull==70.,"combat resets wait ashore")
	await frames(475)
	check(boat.hull==70.,"no early repair")
	await frames(44)
	check(boat.hull>71. and boat.hull<72. and g.repairing and boat.hull==g.state.boat_hull,"gradual repair ashore and live snapshot")
	var saved := State.new()
	var path := "user://lagoon_survival_%d.json"%OS.get_process_id()
	saved.load_save(path,"")
	g.capture_live_state()
	saved.boat_hull = g.state.boat_hull
	saved.data.boat = true
	var ok := saved.commit()
	var loaded := State.new()
	loaded.load_save(path,"")
	State.Store.delete_save_files(path)
	check(ok and loaded.data.boat and is_equal_approx(loaded.boat_hull,boat.hull),"fractional durability survives isolated disk roundtrip")
	g.state.boat_hull = loaded.boat_hull
	g._apply_loaded_state(false)
	await frames(25)
	check(g.repair_wait>7. and is_equal_approx(boat.hull,loaded.boat_hull) and g.state.path.is_empty(),"reload restarts wait without offline bonus")
	g.op.apply("op_water")
	await frames(20)
	g.repair_wait = 0.
	await frames(15)
	check(boat.hull>70. and g.repairing,"repairs afloat on deck")
	boat.damage_hull(4.,"shark")
	var hp := boat.hull
	await frames(5)
	check(boat.hull==hp and not g.repairing and g.repair_wait>7.,"new damage interrupts repair")
	g.data.boat = false
	g.repair_wait = 0.
	g._repair_boat(15.)
	check(boat.hull==hp,"locked canoe cannot repair")
	g.data.boat = true
	g._repair_boat(40.)
	check(boat.hull==100. and boat.repair_hull(1.)==0.,"clamp at full hull")
	g.damage_boat(120.)
	g.repair_wait = 0.
	g._repair_boat(75.)
	check(boat.sunk and boat.repair_hull(100.)==0. and boat.hull==0.,"no repair resurrection")


func _event(id: StringName, values: Dictionary) -> void:
	if id==&"water_kick":
		kicks += 1
		if values.boat:
			braces += 1


func _run() -> void:
	if "--op" not in OS.get_cmdline_user_args():
		quit(2)
		return
	var stage := load("res://assets/岛屿/lagoon_island/main.tscn").instantiate() as Node
	root.add_child(stage)
	g = stage.campaign
	g.test = true
	g.island_event.connect(_event)
	s = g.skiff
	boat = s.boat
	a = g.body
	check(g.op.active and g.state.path.is_empty() and g.op.last_preset=="op_water","OP water start")
	await _camera()
	await _swim()
	await _rescue()
	await _equipment_and_escape()
	await _repair()
	stage.queue_free()
	await frames(16)
	print("SURVIVAL-CHECK ", "FAIL" if bad else "PASS")
	quit(1 if bad else 0)
