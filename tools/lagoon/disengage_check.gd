extends "res://tools/lagoon/boss_moves_check.gd"
## Real encounters in isolated OP. Compare the exit itself before regeneration,
## walking or boat physics can move the participant on the next tick.


func _snapshot() -> Array:
	return [game.body.global_position,game.life.health,game.life.hunger,game.life.selected,
		game.bag.slots.duplicate(),game.sidearm.mag,game.skiff.mode,game.skiff.boat.global_transform,
		game.skiff.boat.hull,game.skiff.boat.sunk,ledger.points,ledger.deaths,ledger.key,
		ledger.boat,ledger.pass,game.state.crab_won,ledger.receipt]


func _exit_in_place(button: bool, label: String) -> void:
	var before := _snapshot()
	if button:
		_press(KEY_ESCAPE)
	else:
		d.tick(1./60.)
	_require(d.kind<0 and not d.actor and not d.combat and _snapshot()==before,label)


func _summit() -> void:
	game.op.apply("op_live_badger")
	await _mode("tell")
	var badger = d.actor
	var old = d.combat
	old.player._drop(game.body.position,true)
	old.poison_left = 2
	game.life.health = 61.
	game.life.hunger = 32.
	var pose: Transform3D = badger.get_child(0).transform
	_exit_in_place(true,"Esc leaves summit with health and loadout intact")
	_require(old.finished and not old.poison_left and tide.idle_badger==badger,"patrol takes the same badger and combat stops")
	_require(tide.return_time>0. and badger.get_child(0).transform.is_equal_approx(pose),"withdrawal starts at last combat pose")
	await _frames(85)
	_require(tide.return_pose.is_empty() and tide.return_time<=0.,"settled into patrol")
	_require(not is_instance_valid(old) and d.kind<0 and game.life.health==61.,"no lingering spikes, poison or immediate second fight")
	# Rebuild the world from the in-memory OP snapshot without touching a save slot.
	game.capture_live_state()
	tide.wait_for_summit_exit = false
	game._apply_loaded_state(false)
	await _frames(10)
	_require(game.body.position.distance_to(d.MOUNTAIN)<9.6 and d.kind<0 and tide.wait_for_summit_exit,
		"restoring an in-arena withdrawal still waits for exit")
	game.body.position = d.MOUNTAIN+Vector3.RIGHT*10.
	await _frames(4)
	game.body.position = d.MOUNTAIN+Vector3.RIGHT*5.
	await _frames(4)
	_require(d.kind<0,"inner edge does not rearm summit")
	game.body.position = d.MOUNTAIN+Vector3.RIGHT*(d.SUMMIT_EXIT+.5)
	await _frames(5)
	game.body.position = d.MOUNTAIN+Vector3.RIGHT*5.
	await _frames(5)
	_require(d.kind==0 and d.hp==d.VITALITY[0],"leave then re-enter for fresh summit fight")
	d.remaining = 0.
	_exit_in_place(false,"summit timeout keeps player on the mountain")
	await _frames(16)
	_require(d.kind<0,"timeout also waits for a full exit")
	game.op.apply("op_live_badger")
	game.body.position = d.MOUNTAIN+Vector3.RIGHT*(d.SUMMIT_EXIT+.5)
	d.tick(.1)
	_require(d.kind==0 and d.outside_time>0.,"brief excursion keeps duel")
	game.body.position = d.MOUNTAIN+Vector3.RIGHT*13.
	d.tick(.1)
	_require(d.kind==0 and d.outside_time==0.,"return inside expanded arena clears timer")
	game.body.position = d.MOUNTAIN+Vector3.RIGHT*(d.SUMMIT_EXIT+.5)
	for i in 89:
		d.tick(1./60.)
	_require(d.kind==0,"full grace period before leaving")
	_exit_in_place(false,"crossing summit boundary preserves position")
	game.body.position = d.MOUNTAIN+Vector3.RIGHT*5.
	await _frames(5)
	_require(d.kind==0,"boundary exit rearms without a second trip")


func _natural_crab() -> void:
	game.op.apply("op_live_night")
	for i in 950:
		await physics_frame
		if tide.stage==tide.Stage.ROAM: break
	_require(tide.provoke_hit(),"night patrol provoked")
	var crab = d.actor
	var night: int = game.state.last_night
	# Move the actor, not the starting anchor. Height never sets the leash.
	crab.position += Vector3.RIGHT*4.
	game.life.health = 63.
	for gap in [49.9,50.0]:
		game.body.position = crab.position+Vector3(gap,9.,0.)
		d.tick(1./60.)
		_require(d.kind==1,"horizontal distance %.1f remains engaged"%gap)
	game.body.position = crab.position+Vector3.RIGHT*50.1
	_exit_in_place(false,"50.1m releases natural crab on that tick")
	_require(tide.stage==tide.Stage.RETURNING and tide.crab==crab and not tide.provoke_hit() and not tide.can_call(),
		"one untargetable crab returns to the bank")
	game.body.position = game.POSES[4][0]
	for i in 500:
		await physics_frame
		if tide.stage==tide.Stage.ROAM: break
	_require(tide.crab==crab and tide.stage==tide.Stage.ROAM and crab.position.distance_to(tide.bank)<.5,
		"original crab resumes neutral patrol")
	_require(game.state.last_night==night and tide.provoke_hit() and d.hp==d.VITALITY[1]-10. and d.actor==crab,
		"same night re-engagement starts at full minus one opening hit")
	await _meteor()
	await _mode("falling")
	await _frames(28)
	_exit_in_place(true,"Esc during meteor returns control immediately")
	_require(tide.stage==tide.Stage.RETURNING and tide.passage.player.mode=="land","airborne crab falls harmlessly")
	game.op.combat_input(KEY_BACKSLASH)
	await _frames(5)
	_require(tide.stage==tide.Stage.RETREAT and tide.crab==crab and not tide.provoke_hit(),"dawn overrides the return to patrol")
	await _frames(550)
	_require(tide.can_call() and not is_instance_valid(crab) and not game.state.crab_won,"no extra night spawn or reward")


func _offshore_crab() -> void:
	game.op.apply("op_live_sea")
	for i in 900:
		await physics_frame
		if d.kind==1: break
	_require(d.kind==1 and tide.manual and tide.offshore,"paid crab arrives at sea")
	var boat = game.skiff.boat
	game.body.position = boat.to_global(Vector3(0,boat.DECK_HEIGHT+.1,.55))
	_press(KEY_E)
	await _frames(5)
	_require(game.skiff.mode==2,"rowing during offshore fight")
	var crab = d.actor
	# Offset toward the origin so float32 rounding at z > 100 cannot add distance.
	crab.global_position = boat.seat.global_position+Vector3(0,-1.,-50.)
	_require((crab.global_position-boat.seat.global_position).slide(Vector3.UP).length_squared()==2500.,"exact rower boundary fixture")
	d.tick(1./60.)
	_require(d.kind==1,"rower counts at 50m")
	crab.position.z -= .1
	_exit_in_place(false,"rowing past 50m ends paid fight in the seat")
	_require(not game.life.hud.visible,"rower keeps rowing interface")
	_require(tide.stage==tide.Stage.RETREAT and tide.crab==crab and not tide.can_call(),"paid crab goes to sea instead of returning to patrol")
	for i in 1600:
		await physics_frame
		if tide.can_call(): break
	_require(tide.can_call() and not tide.crab and not game.state.crab_won,"paid crab submerges without victory")
	game.op.apply("op_live_crab")
	await _tell_mode()
	_require(tide.start==tide.LAKE,"shore preset resets the offshore retreat point")
	d.combat.player.begin_move("gun")
	await _mode("shot")
	var missile = d.combat.player.projectile
	_exit_in_place(true,"Esc during a shot clears paid fight")
	await _frames(4)
	_require(not is_instance_valid(missile) and not tide.provoke_hit(),"no stray fish after withdrawal")
	game.op.apply("op_live_badger")
	await _frames(3)
	_require(not tide.crab and not tide.passage and d.kind==0,"preset change clears departing crab")


func _shark() -> void:
	for button in [true,false]:
		game.op.apply("op_water")
		await _frames(10)
		game._begin(2)
		game.life.health = 47.
		game.sidearm.mag = 5
		if not button:
			d.remaining = 0.
		_exit_in_place(button,"shark "+("Esc" if button else "timeout")+" preserves damaged boat and ammo")
		await _frames(6)
		_require(game.skiff.mode==1 and game.skiff.boat.hull==70. and not ledger.pass,"deck remains attached without instant repair")
	game._begin(2)
	game.skiff.step_off_deck()
	game.body.position = game.POSES[4][0]
	_exit_in_place(false,"shark landing does not move the swimmer")
	var hull: Vector3 = game.skiff.boat.global_position
	game.body.position = hull+Vector3.RIGHT*51.
	_require(not game.has_living_player_near(hull,50.),"empty hull does not count as a player")


func _shipwreck() -> void:
	game.op.apply("op_shark")
	await _frames(12)
	_require(d.kind==2,"automatic encounter on deck")
	game.life.health = 61.
	game.life.hunger = 30.
	game.damage_boat(100.,"test")
	await _frames(4)
	_require(d.kind==2 and game.skiff.mode==0 and game.skiff.boat.sunk,"swimming in deep water still in combat")
	var shore: Vector3 = tide.LAKE-Vector3.UP*.45
	game.body.position = shore
	await _frames(3)
	_require(d.kind<0 and game.body.position.distance_to(shore)<1. and game.life.health==61. and
		game.skiff.mode==0 and game.skiff.boat.sunk and not ledger.pass,"swimming out of deep water keeps health and wreck")


func _outcomes() -> void:
	game.op.apply("op_live_crab")
	await _meteor()
	await _mode("stuck")
	d._resolve_hit(d.actor.position,d.hp)
	_press(KEY_ESCAPE)
	game.body.position = d.actor.position+Vector3.RIGHT*51.
	d.tick(1./60.)
	_require(d.phase==d.Phase.DEFEATED and game.state.crab_won and not tide.passage,"victory survives Esc and distance")
	await _frames(96)
	_require(d.kind<0 and ledger.receipt,"first victory still pays out")
	game.op.apply("op_live_badger")
	await _mode("tell")
	var deaths: int = ledger.deaths
	game.die()
	game.withdraw()
	_require(game.revival>0. and game.life.health==0. and ledger.deaths==deaths+1,"death starts a single revival")
	await _frames(250)
	_require(game.revival==0. and game.life.health==100. and game.body.position.distance_to(game.HOME)<1.,
		"only death returns the player to camp at full health")


func _run() -> void:
	await _open_world()
	await _summit()
	await _natural_crab()
	await _offshore_crab()
	await _shark()
	await _shipwreck()
	await _outcomes()
	_require(game.state.path=="","OP remains isolated")
	scene.queue_free()
	await _frames(8)
	print("DISENGAGE-CHECK ","FAIL" if bad else "PASS")
	quit(int(bad))
