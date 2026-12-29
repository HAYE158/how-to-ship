extends "res://tools/lagoon/island_check.gd"

const I := Items.Id


func _run() -> void:
	await _boot()
	var v = game.vehicles
	var b = game.bag
	var s = game.state
	_require(ledger.boat and not s.crab_won and not s.crab_services(),"free canoe independent of smith")
	_require(game.fauna.elites.dens.size()==5,"three cave and two ridge elites at level zero")
	for raw in Items.ROAST:
		var cooked = Items.ROAST[raw]
		var price: int = b.value(raw)
		_require(price>0 and b.value(cooked,1)==roundi(price*1.25) and b.value(cooked,2)==roundi(price*1.5),"two sale grades "+str(raw))
	_require(b.receive(I.ROAST_MOONFIN,{},0,1) and b.receive(I.ROAST_MOONFIN,{},0,2),"two differently cooked portions")
	_require(game.guide_sellable_entries()[1].gain==24 and game.deliver_guide_slot(0) and ledger.points==20,"single sale and other preview")
	_require(game.deliver_guide_all()==24 and ledger.points==44,"bulk sale")
	game.duration = 0.
	await _bite()
	var fists = game.fists
	_require(fists.time>=0. and fists.combo==0,"right straight")
	await _frames(8)
	_require(fists.closed[0].position.z<fists.closed[1].position.z and fists.stance.turn>0. and fists.aim.dot(fists.arms.right_grip-fists.arms.left_grip)>0.,"right fist leads in both views")
	await _show("boxing_right")
	await _frames(8)
	await _bite()
	_require(fists.queued and fists.combo==0,"early second click buffered without extra strike")
	for i in 10:
		await physics_frame
		if not fists.view.visible or not fists.arms.active:
			_require(false,"continuous guard across combo")
			return
	_require(fists.combo==1,"left straight")
	await _frames(7)
	_require(fists.closed[1].position.z<fists.closed[0].position.z and fists.stance.turn<0. and fists.aim.dot(fists.arms.left_grip-fists.arms.right_grip)>0.,"left fist leads in both views")
	await _show("boxing_cross")
	await _frames(18)
	_require(fists.view.visible and fists.arms.active,"hold guard after straight")
	await _bite()
	_require(fists.combo==2,"right uppercut")
	await _frames(3)
	var dip: float = fists.closed[0].position.y
	_require(fists.stance.crouch>.65 and game.cam.is_position_in_frustum(fists.closed[0].global_position),"load knees with right fist in frame")
	var low_z: float = fists.closed[0].position.z
	var low_grip: Vector3 = fists.arms.right_grip
	_require(fists.closed[0].position.x>.32 and fists.stance.roll<-.15,"right shoulder loads wide")
	await _show("boxing_dip")
	while fists.time<.133 and fists.time>=0.:
		await physics_frame
	_require(fists.closed[0].position.z<low_z-.09 and fists.closed[0].position.y<-.30 and not fists.resolved,"low scoop before uppercut hit")
	_require(fists.aim.dot(fists.arms.right_grip-low_grip)>.25,"right arm swings forward from hip")
	await _show("boxing_scoop")
	while fists.time<.21:
		await physics_frame
		if fists.time<0.:
			_require(false,"uppercut reaches lift peak")
			return
	_require(fists.closed[0].position.x>0. and fists.closed[0].position.y>dip+.37 and fists.stance.turn>0. and fists.arms.right_grip.y>fists.arms.left_grip.y,"right fist rises from dip")
	_require(fists.view._forearms[0].basis.y.normalized().dot(Vector3.UP)>.95,"uppercut drives vertically from elbow")
	_require(fists.stance.roll>.16 and fists.arms.right_grip.y-low_grip.y>.62 and game.cam.is_position_in_frustum(fists.closed[0].global_position),"shoulder follows through and fist stays in frame")
	await _show("boxing_upper")
	await _frames(14)
	await _bite()
	_require(fists.combo==0,"repeat right straight")
	await _frames(50)
	await _bite()
	_require(fists.combo==0,"pause restarts with right straight")
	await _frames(25)
	game.controls.third = true
	await _frames(30)
	var avatar = game.body.avatar
	var idle_heading: float = avatar.rotation.y
	game.controls.turn(Vector2(1.8,0.))
	await _frames(16)
	_require(absf(angle_difference(idle_heading,avatar.rotation.y))<.01,"orbit while idle holds facing")
	_require(b.receive(I.PISTOL),"equip for third person orbit")
	Input.action_press("move_right")
	await _frames(15)
	Input.action_release("move_right")
	_require((-avatar.basis.z).dot(game.cam.basis.x)>.98,"held item follows movement direction")
	idle_heading = avatar.rotation.y
	game.controls.turn(Vector2(.8,0.))
	await _frames(12)
	_require(absf(angle_difference(idle_heading,avatar.rotation.y))<.01,"idle pistol does not steer body")
	var ads := InputEventMouseButton.new()
	ads.button_index = MOUSE_BUTTON_RIGHT
	ads.pressed = true
	Input.parse_input_event(ads)
	await _frames(15)
	_require(game.sidearm.ads_held and absf(angle_difference(game.cam.rotation.y,avatar.rotation.y))<.05,"aiming turns toward crosshair")
	ads = ads.duplicate()
	ads.pressed = false
	Input.parse_input_event(ads)
	await _frames(2)
	b.take()
	game.rest = 2
	game.cam.position = game.controls.eye()
	game.cam.look_at(game.FIRE+Vector3.UP*.6)
	game.cam.rotation.y += 1.9
	game.cam.rotation.x = -.36
	await _frames(38)
	_require(not game.body.first_person and game.body._rowing_pose.active and game.cam.position.distance_to(game.body.position)>2.,"seated third person")
	await _show("log_seat")
	await _key(KEY_V)
	await _frames(32)
	_require(game.body.first_person and game.body._rowing_pose.active,"seated shadow pose")
	game.cam.rotation.x = -1.25
	await _frames(3)
	await _show("log_shadow")
	await _key(KEY_E)
	_require(game.rest<0 and not game.body._rowing_pose.active,"stand up")
	var stand: Dictionary
	for prop in game.camp.props:
		if prop.key=="scooter":
			stand = prop
	var foot: Vector3 = stand.node.position
	var island: Node3D = scene.get_node("Island")
	for suffix in ["","_001","_002","_004"]:
		var crate := island.get_node("P_Crate_i"+suffix) as MeshInstance3D
		var solid := island.get_node("P_Crate_i"+suffix+"_Body") as StaticBody3D
		_require(crate.transform.is_equal_approx(solid.transform),"crate collision "+suffix)
	game.duration = 0.
	game.body.position = Vector3(40.5,1.7,4.)
	game.body.position.y = game.floor_at(game.body.position)+.05
	await _frames(22)
	await _aim(Vector3(41.9,2.85,-6.))
	await _frames(12)
	await _show("camp_arrival")
	game.body.position = game.FIRE+Vector3(-.8,.24,-.66)
	await _frames(24)
	await _aim(stand.node.to_global(stand.offset))
	await _frames(5)
	await _show("scooter_fire")
	game.body.position = game.HOME
	await _frames(16)
	await _aim(stand.node.to_global(stand.offset))
	await _frames(6)
	await _show("camp_scooter")
	var here := foot+foot.direction_to(game.FIRE).slide(Vector3.UP).normalized()*1.95
	here.y = game.floor_at(here)+.05
	game.body.position = here
	game.body.velocity = Vector3.ZERO
	await _frames(25)
	await _aim(stand.node.to_global(stand.offset))
	await _frames(8)
	await _show("scooter_shop")
	_require(game.camp.focus.get("key","")=="scooter","shop focus")
	ledger.points = 19
	await _key(KEY_E)
	_require(not s.scooter_owned and ledger.points==19,"no debit on rejection")
	ledger.points = 20
	await _key(KEY_E)
	_require(v.mounted and ledger.points==0 and s.scooter_owned,"purchase and mount")
	await _frames(40)
	await _show("scooter")
	var yaw: float = game.cam.rotation.y
	game.cam.rotation.y += PI*.5
	await _frames(40)
	await _show("scooter_side")
	game.cam.rotation.y = yaw
	await _key(KEY_B)
	_require(b.panel.visible and v.slots.size()==2 and v.slots[0].text.contains("100"),"two equipment slots")
	await _show("vehicle_slots")
	await _key(KEY_B)
	game.cam.rotation = Vector3(-.26,PI,0)
	game.life.health = 52.
	for id in [I.PISTOL,I.WOODEN_STICK,I.ROAST_MOONFIN]:
		_require(b.receive(id,{},0,1 if id==I.ROAST_MOONFIN else 0),"rider item "+str(id))
	await _slot(0)
	await _frames(25)
	var bullets: int = game.sidearm.mag
	await _bite()
	_require(v.mounted and game.sidearm.mag==bullets-1 and not game.fists.arms.use_right_hand,"riding pistol shot")
	await _show("ride_gun")
	await _slot(1)
	await _frames(25)
	await _bite()
	_require(v.mounted and game.last_strike>game.elapsed and game.body._attack_elapsed>=0.,"riding melee")
	await _frames(26)
	await _slot(2)
	await _bite()
	_require(game.life.eating>=0.,"start meal on bike")
	game.cam.rotation = Vector3(0,PI,0)
	Input.action_press("move_forward")
	Input.action_press("sprint")
	await _frames(9)
	_require(v.boosting and s.fuel<100. and game.move_velocity(Vector3.FORWARD).length()==13.,"paid sprint")
	_require(game.life.eating<0. and b.held()==I.ROAST_MOONFIN and s.moon_seconds==0.,"sprint interrupts without consuming")
	await _bite()
	_require(v.boosting and game.life.eating<0. and b.held()==I.ROAST_MOONFIN,"no eating on boost")
	b.select_slot(0)
	await _bite()
	_require(v.boosting and game.sidearm.mag==bullets-1,"no firing on boost")
	b.select_slot(1)
	await _bite()
	_require(v.boosting and game.last_strike<game.elapsed,"no melee on boost")
	var hp: float = game.life.health
	game.lose_health(10.,&"boss")
	_require(game.life.health==hp-5.,"rider takes half contact")
	Input.action_release("move_forward")
	Input.action_release("sprint")
	await _frames(3)
	_require(not v.boosting and game.move_velocity(Vector3.FORWARD).length()==6.,"normal ride")
	await _slot(2)
	await _bite()
	await _frames(38)
	_require(v.mounted and game.life.health>hp-5. and s.moon_seconds>0. and not b.slots.has(I.ROAST_MOONFIN),"normal ride eats once and heals")
	for i in [0,1]:
		await _slot(i)
		b.take()
	s.moon_seconds = 0.
	Input.action_press("jump")
	await _frames(4)
	Input.action_release("jump")
	_require(game.body.velocity.y>0. and not v.boosting,"rider jump")
	await _key(KEY_R)
	_require(not v.mounted,"dismount in air")
	var speed_y: float = game.body.velocity.y
	await _key(KEY_R)
	_require(v.mounted and not v.boosting and game.body.velocity.y<speed_y,"air mount without jump reset")
	await _key(KEY_R)
	await _frames(54)
	for grade in [1,2]:
		_require(b.receive(I.ROAST_MOONFIN,{},0,grade),"cooked moonfin")
		await _slot(b.slots.find(I.ROAST_MOONFIN))
		await _bite()
		await _frames(38)
		_require(game.food.attack_speed()==1.2 and absf(s.moon_seconds-(15. if grade==1 else 20.))<.6,"meal attack speed "+str(grade))
	for item in [I.WOODEN_STICK,I.PISTOL]:
		_require(b.receive(item),"speed fixture weapon")
		await _slot(b.slots.find(item))
		game._strike()
		var base: float = .39 if item==I.WOODEN_STICK else game.sidearm.config.shot_interval_sec()
		_require(is_equal_approx(game.last_strike-game.elapsed,base/1.2),"attack period "+str(item))
		await _frames(32)
	# Simulate a continuous flat route, avoiding obstacles on the actual island.
	v.mounted = true
	s.fuel = 100.
	Input.action_press("sprint")
	for tick in 600:
		v.before_step(Vector3.FORWARD,false)
		v.after_step(game.body.position+Vector3.BACK*.2,1./60.)
		if tick==598:
			_require(s.fuel>0. and v.boosting,"still boosting before ten seconds")
	v.before_step(Vector3.FORWARD,false)
	_require(s.fuel==0. and not v.boosting,"empty at ten seconds")
	Input.action_release("sprint")
	v.clear()
	s.fuel = 34.
	s.fuel_delay = 2.
	game.capture_live_state()
	_require(s.commit(),"save equipment")
	await _boot(true)
	_require(game.state.scooter_owned and absf(game.state.fuel-34.)<.01 and game.state.moon_seconds>0.,"load equipment and meal")
	var skiff = game.skiff
	skiff.boat.set_saved_pose(game.op.DEEP_START,PI)
	skiff.board_onto_deck(skiff.boat.boarding.global_position)
	game._outer_sea()
	_require(game.duel.kind<0 and game.state.shark_seen,"early offshore travel")
	ledger.key = game.State.Key.USED
	game.state.crab_won = true
	game._outer_sea()
	_require(game.duel.kind<0,"no encounter until reentry")
	game.travel(0)
	game.state.win(2)
	_require(ledger.pass and not ledger.rod,"graduation without rod")
	game._begin(0)
	var d = game.duel
	var boss = d.combat.player
	var at: Vector3 = game.body.position
	d.actor.position = at+Vector3.FORWARD
	d.phase = d.Phase.TRACK
	d.grace = 0.
	game.vehicles.mounted = true
	game.vehicles.boosting = true
	hp = game.life.health
	d._check_land_body_contact()
	_require(game.life.health==hp-5.,"real badger body contact through boost")
	boss._drop(at,true)
	game.vehicles.ram(at+Vector3.BACK*.1,at,Vector3.FORWARD)
	_require(boss.spikes.is_empty() and is_equal_approx(d.hp,1400.-17.4),"ram clears thorn and hits armor")
	game.vehicles.ram(at+Vector3.BACK*.1,at,Vector3.FORWARD)
	_require(is_equal_approx(d.hp,1400.-17.4),"no repeated overlap hit")
	d.combat.half = true
	boss._stun()
	_require(is_equal_approx(d.span,4.29),"phase two stun")
	game.vehicles.clear()
	game.fists.aim = Vector3.FORWARD
	game.fists._sweep()
	_require(is_equal_approx(d.hp,1400.-17.4-8.),"single punch on open boss")
	d.actor.position = d.MOUNTAIN
	d.phase = d.Phase.STRIKE
	boss.rolling = true
	boss.heading = Vector3.RIGHT
	boss.bumps = 0
	d.last_hit_crit = true
	var prior_combo: int = d.combo
	d.hp = 701.
	d.combat.half = false
	boss._drop(d.actor.position+Vector3.RIGHT,true)
	boss._run(1./60.)
	_require(d.hp==699. and d.combat.pending and boss.bumps==2 and boss.spikes.is_empty() and d.combo==prior_combo,"self thorn fixed damage and half threshold")
	d.hp = 2.
	boss._drop(d.actor.position+Vector3.RIGHT,true)
	boss._run(1./60.)
	_require(d.hp==0. and d.phase==d.Phase.DEFEATED and d.combat.finished,"lethal thorn ends roll")
	scene.queue_free()
	await process_frame
	await process_frame
	await _boot()
	game.body.position = Vector3(18.,.1,24.)
	game.body.velocity = Vector3.ZERO
	ledger.board = true
	game.cam.rotation = Vector3(-.32,-.6,0.)
	await _key(KEY_R)
	await _frames(36)
	_require(game.ride,"shallow board start")
	Input.action_press("jump")
	await _frames(3)
	Input.action_release("jump")
	await _frames(13)
	await _show("board_flip")
	await _frames(36)
	_require(game.ride and game.water.air<0. and game.board.basis.y.y>.99,"board lands upright")
	await _show("board_landed")
	scene.queue_free()
	await _frames(5)
	print("VEHICLE-CHECK ", "FAIL" if bad else "PASS")
	quit(1 if bad else 0)
