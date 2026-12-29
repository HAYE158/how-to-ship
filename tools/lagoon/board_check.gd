extends "res://tools/lagoon/island_check.gd"


func _jump(hold: int, re_press := false) -> float:
	var base: float = game.body.position.y
	var high := 0.
	var landings := 0
	var prior := -1.
	Input.action_press("jump")
	for i in 84:
		if i==hold:
			Input.action_release("jump")
		if re_press and i==hold+2:
			Input.action_press("jump")
		await physics_frame
		high = maxf(high,game.body.position.y-base)
		if game.water.air<0. and prior>=0.:
			landings += 1
		prior = game.water.air
	Input.action_release("jump")
	await _frames(2)
	print("BOARD peak=",high," hold ticks=",hold," landings=",landings)
	_require(game.ride and landings==1 and game.water.air<0. and game.board.basis.y.y>.99,"one upright landing")
	return high


func _mount(at: Vector3) -> void:
	if game.ride:
		await _key(KEY_R)
	game.body.position = at
	game.body.velocity = Vector3.ZERO
	await _key(KEY_R)
	await _frames(4)
	_require(game.ride and absf(game.body.position.y-game.water.board_level(at))<.04,"mount at "+str(at))


func _run() -> void:
	await _boot()
	ledger.board = true
	await _mount(Vector3(18,.1,24))
	var short := await _jump(3)
	var long_jump := await _jump(90)
	_require(absf(short-.875)<.02 and absf(long_jump/short-3.)<.05,"hold triples short height")
	_require(absf(await _jump(9,true)-short)<.02,"release and re-press stays short")
	_require(absf(await _jump(12)-long_jump)<.02,"hold locks in")
	await _mount(Vector3(-30.4,10.04,-26))
	_require(absf(await _jump(20)-long_jump)<.02,"cave landing on local water")
	# A local low section prevents an uncapped boost through the cave ceiling.
	var roof := StaticBody3D.new()
	var collider := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(4.,.2,4.)
	collider.shape = box
	roof.add_child(collider)
	scene.add_child(roof)
	roof.global_position = game.body.global_position+Vector3.UP*3.2
	await _frames(3)
	var capped := await _jump(24)
	_require(capped>.5 and capped<1.7,"low ceiling interrupts lift and board lands once")
	roof.queue_free()
	await _frames(2)
	for point in [Vector3(114,.08,2),Vector3(-15,.08,70),Vector3(-130,.08,2),Vector3(-15,.08,-73)]:
		await _mount(point)
	var deep := Vector3(-74,.08,90)
	game.body.position = deep
	await _frames(4)
	_require(not game.ride and ledger.board,"deep water returns board")
	await _key(KEY_R)
	_require(not game.ride,"cannot summon at reef")
	await _mount(Vector3(18,.1,24))
	Input.action_press("jump")
	await _frames(38)
	Input.action_release("jump")
	_require(game.ride and game.body.position.y>2.5,"big jump stays mounted at peak")
	game.body.position = Vector3(deep.x,game.body.position.y,deep.z)
	await _frames(2)
	_require(not game.ride and game.water.air<0.,"entering deep water cancels even during flip")
	await _mount(Vector3(18,.1,24))
	game.state.scooter_owned = true
	game.cam.rotation.y = -PI*.5
	Input.action_press("move_forward")
	for i in 200:
		await physics_frame
		if game.water.beached:
			break
	var edge: Vector3 = game.body.position
	await _frames(45)
	var stop: Vector3 = game.body.position
	print("BOARD beach edge=",edge," stopped=",stop)
	_require(game.ride and game.water.beached and edge.distance_to(stop)>.2,"coast onto land")
	Input.action_release("move_forward")
	Input.action_press("move_back")
	Input.action_press("jump")
	await _key(KEY_CTRL)
	await _frames(30)
	Input.action_release("jump")
	Input.action_release("move_back")
	_require(game.ride and game.body.position.distance_to(stop)<.06,"board stays parked on land")
	await _key(KEY_R)
	_require(not game.ride and not game.vehicles.mounted,"first R dismounts")
	await _key(KEY_R)
	_require(game.vehicles.mounted,"second R summons owned scooter")
	await _key(KEY_R)
	await _mount(Vector3(35,.1,24))
	Input.action_press("move_forward")
	Input.action_press("jump")
	await _frames(30)
	Input.action_release("jump")
	await _frames(90)
	Input.action_release("move_forward")
	_require(game.ride and game.water.beached and game.water.air<0. and game.board.basis.y.y>.99,"land big flip upright on beach")
	await _key(KEY_R)
	var hud = game.hud
	var state = game.state
	state.win(0)
	await _frames(8)
	_require(ledger.points==20 and hud.shown_points>0 and hud.shown_points<20 and hud.point_scale>1.2,"early pulse")
	var shown: int = hud.shown_points
	state.win(0)
	state.win(1)
	ledger.receipt = false
	state.win(1)
	state.win(2)
	_require(ledger.points==100 and ledger.earned==100 and not ledger.receipt and ledger.pass,"repeat rewards and single proof")
	for i in 42:
		await physics_frame
		if hud.shown_points<shown or hud.shown_points>100:
			_require(false,"count direction")
		shown = hud.shown_points
	_require(shown==100 and hud.point_scale==1.,"exact balance and scale")
	await _boot(true)
	_require(ledger.points==100 and game.hud.shown_points==100 and game.hud.point_scale==1.,"load without pulse")
	game.state.credit(1)
	await _frames(8)
	_require(game.hud.point_scale>1.2,"single point pulse")
	ledger.points -= 20
	await _frames(3)
	_require(game.hud.shown_points==81 and game.hud.point_scale==1.,"debit during pulse")
	scene.queue_free()
	await _frames(4)
	print("BOARD-CHECK ","FAIL" if bad else "PASS")
	quit(int(bad))
