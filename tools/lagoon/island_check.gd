extends "res://tools/lagoon/forage_check.gd"
## Isolated local save. No cheats, boss damage calls, reward injection or position writes.
var game
var ledger: Dictionary
var start_time: int
var first_frame: int
var shots := {}


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _show(label: String) -> void:
	if shots.has(label) or DisplayServer.get_name()=="headless":
		return
	shots[label] = true
	await _picture("demo_"+label)


func _boot(resume := false) -> void:
	if resume:
		scene.queue_free()
		await process_frame
		await process_frame
	scene = load("res://assets/岛屿/lagoon_island/main.tscn").instantiate()
	scene.set_meta("forage_check",true)
	scene.set_meta("demo_check",true)
	if resume:
		scene.set_meta("resume_test",true)
	root.add_child(scene)
	game = scene.campaign
	ledger = game.data
	await _frames(10)


func _require(condition: bool, title: String) -> void:
	print("ISLAND ",title," ", "PASS" if condition else "FAIL")
	if not condition:
		print("at ",game.body.position," context=",game.prompt," page=",game.page," goal=",game.goal," data=",ledger)
		bad = true
		quit(1)


func _pick(row: int) -> void:
	var count := 0
	while game.index!=row and count<9:
		await _key(KEY_DOWN)
		count += 1
	await _key(KEY_ENTER)


func _pad(button: JoyButton) -> void:
	for down in [true,false]:
		var event := InputEventJoypadButton.new()
		event.button_index = button
		event.pressed = down
		Input.parse_input_event(event)
		await process_frame


func _aim(p: Vector3) -> void:
	# A shoulder camera rotates around the player. Aim the ray from the new
	# shoulder, not from where the camera was before the turn.
	if game.controls.pull>.99:
		var pivot: Vector3 = game.controls.eye()
		for i in 3:
			game.cam.basis = Basis.looking_at(p-pivot-game.controls.shoulder_offset(game.cam.basis.x))
		game.cam.rotation.x = clampf(game.cam.rotation.x,-1.5,1.5)
	else:
		game.cam.look_at(p)
	await _frames(3)


func _go(row: int) -> void:
	await _key(KEY_M)
	await _pick(row)
	await _frames(8)


func _spot(key: String) -> void:
	for item in game.camp.props:
		if item.key==key:
			await _aim(item.node.to_global(item.offset))
			if game.camp.focus.get("key","")!=key:
				print("focus mismatch ",key," ",game.prompt," body ",game.body.position," prop ",item.node.to_global(item.offset))
			await _key(KEY_E)
			await _frames(3)
			return


func _slot(pos: int) -> void:
	if game.life.selected!=pos:
		await _key(KEY_1+pos)
		await _frames(3)


func _throw() -> void:
	for down in [true,false]:
		var ev := InputEventKey.new()
		ev.physical_keycode = KEY_Q
		ev.keycode = KEY_Q
		ev.pressed = down
		Input.parse_input_event(ev)
		await _frames(21 if down else 59)
		if down:
			await _show("arc")


func _catch(n: int) -> void:
	await _go(2)
	await _slot(0)
	for i in n:
		await _aim(Vector3(28.5,.07,15.3))
		await _bite()
		for j in 167:
			if game.angling.phase==game.angling.Phase.BITE:
				break
			await physics_frame
		_require(game.angling.phase==game.angling.Phase.BITE,"water bite")
		await _show("fish")
		await _bite()
		await _frames(46)
		_require(game.angling.creatures.size()==1,"landed in world")
		if bad:
			return
		var catch_obj = game.angling.creatures.front()
		await _aim(catch_obj.node.position+Vector3.UP*.22)
		await _show("catch")
		if catch_obj.hp>0:
			return
		await _key(KEY_E)
		await _frames(3)
		_require(game.angling.creatures.is_empty(),"direct pickup")


func _key_hold_state(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)
	await physics_frame
	await physics_frame


func _roast_held() -> void:
	for item in game.camp.props:
		if item.key=="cook":
			await _aim(item.node.to_global(item.offset))
			break
	await _key_hold_state(KEY_E, true)
	await _frames(82)
	await _key_hold_state(KEY_E, false)
	await _frames(4)


func _process_sale(n: int) -> void:
	for i in n:
		await _key(KEY_H)
		await _frames(7)
		var index: int = game.bag.slots.find(Items.Id.CRAB)
		if index<0:
			index = game.bag.slots.find(Items.Id.LOBSTER)
		_require(index>=0,"raw material")
		var cooked_id: int = Items.ROAST[game.bag.slots[index]]
		await _slot(index)
		await _roast_held()
		_require(game.bag.slots.has(cooked_id),"cooked item")
		await _go(1)
		await _slot(game.bag.slots.find(cooked_id))
		var before: int = ledger.points
		await _throw()
		_require(ledger.points==before+10 and game.bag.drops.is_empty(),"rabbit only pays on receipt")
		await _show("bunny")


func _battle(which: int) -> void:
	var fight = game.duel
	_require(fight.kind==which,"boss %d entrance"%which)
	for i in 2460:
		if fight.kind<0:
			break
		var dodge_now: bool = which==2 and fight.phase==fight.Phase.TELL and fight.clock>.95
		if which<2 and fight.combat:
			var mode: String = fight.combat.player.mode
			dodge_now = mode in ["tell","side","falling","lift"] and fight.span-fight.clock<.12
			var gap: float = (fight.actor.position-game.body.position).slide(Vector3.UP).length()
			if fight.phase==fight.Phase.OPEN:
				var target: Vector3 = fight.actor.position+Vector3.UP*(.8 if which==0 else 1.27)
				game.cam.look_at(target)
				if which==0 and gap>2.8:
					Input.action_press("move_forward")
				else:
					Input.action_release("move_forward")
				if which==1 and gap<2.3:
					Input.action_press("move_back")
				else:
					Input.action_release("move_back")
			else:
				Input.action_release("move_forward")
				Input.action_release("move_back")
		if dodge_now and fight.cooldown<=0.:
			await _key(KEY_CTRL)
		if fight.phase==fight.Phase.OPEN and fight.reload<=0. and game.elapsed>game.last_strike:
			game.cam.look_at(fight.actor.position+Vector3.UP*(.8 if which==0 else 1.1))
			await _bite()
		if fight.phase==fight.Phase.TELL and fight.clock>.78:
			await _show(["summit","crab","shark"][which])
		await physics_frame
	Input.action_release("move_forward")
	Input.action_release("move_back")
	_require(fight.kind<0 and game.revival==0.,"boss %d victory"%which)


func _walk(target: Vector3,reach: float) -> void:
	for i in 220:
		var v: Vector3 = (target-game.body.position).slide(Vector3.UP)
		if v.length()<reach:
			break
		game.cam.rotation.y = atan2(-v.x,-v.z)
		Input.action_press("move_forward")
		await physics_frame
	Input.action_release("move_forward")
	await _frames(14)


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	await _boot()
	start_time = Time.get_ticks_msec()
	first_frame = Engine.get_process_frames()
	print("ISLAND viewport=",root.size," vsync=",DisplayServer.window_get_vsync_mode()," GPU=",RenderingServer.get_video_adapter_name())
	await _show("start")
	await _pad(JOY_BUTTON_BACK)
	await _frames(12)
	_require(not game.body.first_person,"controller view toggle")
	await _show("third")
	await _key(KEY_TAB)
	await _pad(JOY_BUTTON_Y)
	await _pad(JOY_BUTTON_DPAD_DOWN)
	_require(game.page=="map" and game.index==1,"controller navigation")
	await _pad(JOY_BUTTON_B)
	await _key(KEY_F3)
	await _key(KEY_E)
	_require(game.skiff.mode==0 and not ledger.pole,"first boat locked")
	_require(is_instance_valid(game.tides.idle_badger),"natural summit spawn")
	await _key(KEY_H)
	await _frames(8)
	await _key(KEY_E)
	_require(ledger.pole and game.bag.held()==Items.Id.ROD,"free pole")
	await _catch(3)
	await _key(KEY_B)
	await _frames(12)
	await _show("bag")
	_require(game.bag.panel.visible and not game.bag.slots.has(0),"full bag")
	await _key(KEY_B)
	await _process_sale(3)
	await _go(1)
	await _spot("guide")
	_require(game.page == "guide", "guide opens chat panel")
	await _key(KEY_ESCAPE)
	await _spot("guide")
	await _key(KEY_ESCAPE)
	_require(not ledger.lure and ledger.points==30,"guide no longer charges")
	await _walk(game.SEATS[0],2.21)
	await _spot("buy0")
	_require(ledger.melee==0 and ledger.points==20,"paid bench item")
	await _go(3)
	_require(game.duel.kind==0 and not ledger.lure,"territory encounter")
	for i in 1840:
		if game.revival>0.:
			break
		await physics_frame
	_require(game.revival>0. and ledger.deaths==1,"solo defeat")
	await _frames(230)
	_require(game.revival>0. and not game.body.first_person and game.ragdoll.links.size()==12,"death view until four seconds")
	await _frames(12)
	_require(game.life.health==100. and is_instance_valid(game.tides.idle_badger),"respawn retains free retry")
	await _go(3)
	await _battle(0)
	_require(ledger.key==1 and not game.state.level(),"key dropped without upgrade")
	await _boot(true)
	_require(game.key_model.visible and ledger.key==1,"physical key persists")
	await _go(3)
	await _walk(game.key_model.position,2.82)
	await _aim(game.key_model.position)
	await _show("key")
	await _key(KEY_E)
	_require(ledger.key==2,"picked up at summit")
	await _key(KEY_H)
	await _frames(8)
	await _spot("cook")
	await _aim(game.HUT+Vector3.UP*5.8)
	Input.action_press("move_back")
	await _frames(15)
	Input.action_release("move_back")
	await _frames(88)
	await _show("inbound")
	await _frames(102)
	await _show("drop")
	_require(game.cut>0. and not game.busy() and game.body.position.distance_to(game.HOME)>.22,"live delivery")
	await _frames(100)
	await _show("landed")
	await _frames(132)
	_require(game.state.level()==1 and game.lodge.visible,"cabin landed")
	await _catch(2)
	await _process_sale(2)
	await _go(8)
	await _show("hut")
	var pole: Vector3 = game.camp.fixtures.to_global(Vector3(1.67,.1,-1.28))
	await _walk(pole,2.14)
	await _spot("buy4")
	var seal_pos: Vector3 = game.camp.fixtures.to_global(Vector3(-1.46,.03,-2.11))
	await _walk(seal_pos,2.27)
	await _show("booth")
	await _spot("seal")
	_require(game.bag.current_bait()==Items.Id.TIDE_SEAL and ledger.points==0,"pre-victory seal 20")
	await _go(8)
	await _walk(game.HUT,1.29)
	await _aim(game.camp.wall.global_position)
	await _show("wall")
	await _spot("buy3")
	_require(ledger.sidearm and ledger.rod and ledger.points==0,"one free claim and formal rod")
	await _go(2)
	await _slot(0)
	await _aim(Vector3(28.5,.07,15.3))
	await _bite()
	await _frames(151)
	await _bite()
	await _frames(77)
	await _show("summoned")
	for i in 720:
		if game.duel.kind==1: break
		await physics_frame
	_require(not game.bag.current_bait(),"consumed on success")
	await _battle(1)
	_require(ledger.boat and ledger.receipt and not ledger.pass,"first boat and proof")
	await _go(8)
	await _walk(game.HUT,1.29)
	await _spot("smith")
	_require(game.page=="smith","interior smith open")
	await _key(KEY_ENTER)
	await _show("smith")
	await _key(KEY_ESCAPE)
	await _slot(game.bag.slots.find(Items.Id.PISTOL))
	await _key(KEY_R)
	_require(ledger.charm and game.tide_charge>0. and game.tide_ready>7.,"tide skill independent cooldown")
	await _key(KEY_F3)
	await _key(KEY_E)
	await _key(KEY_E)
	var sailed: bool = await preload("res://tools/lagoon/rowing_inputs.gd").steer(self,game.skiff,[Vector2(23,29),Vector2(19.55,38),Vector2(19.55,47),Vector2(16,61)])
	await _show("rowing")
	_require(sailed and game.body._rowing_seat==game.skiff.boat.seat and not game.skiff.boat.freeze,"player turns through mouth")
	await _key(KEY_E)
	await _frames(8)
	await _show("sea")
	_require(game.skiff.mode==1 and game.skiff.boat.position.z>54.,"single mouth -> deep water")
	await _slot(0)
	await _aim(Vector3(13.,.02,70.))
	await _bite()
	await _frames(94)
	_require(game.duel.kind==2 and game.duel.phase==0,"surface signal")
	await _battle(2)
	await _frames(14)
	await _show("end")
	_require(ledger.pass and game.page=="end" and not game.state.io_issue,"departure settlement")
	await _pick(4)
	await _boot(true)
	_require(ledger.pass and ledger.key==3 and ledger.caught==5 and ledger.boat,"completed save reload")
	var seconds := .001*(Time.get_ticks_msec()-start_time)
	if DisplayServer.get_name()!="headless":
		var fps := (Engine.get_process_frames()-first_frame)/seconds
		print("ISLAND elapsed=%.2f rendered=%.2f FPS" % [seconds,fps])
		_require(root.size==Vector2i(1920,1080) and DisplayServer.window_get_vsync_mode()==DisplayServer.VSYNC_DISABLED and fps>=60.,"render budget")
	print("ISLAND-CHECK ", "FAIL" if bad else "PASS")
	quit(1 if bad else 0)
