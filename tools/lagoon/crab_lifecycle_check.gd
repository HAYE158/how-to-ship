extends "res://tools/lagoon/boss_moves_check.gd"
## Use real night, source and actor ownership. No inventory or save injection.


func _natural() -> void:
	game.op.apply("op_live_night")
	await _frames(15)
	_require(tide.stage==tide.Stage.WARNING and not tide.can_call() and not tide.crab.visible,"night reserves one general")
	var original = tide.crab
	var water: Vector3 = tide.start
	var highest := 0.
	var returned := false
	var previous := water
	var max_step := 0.
	for i in 910:
		await physics_frame
		if tide.stage==tide.Stage.ROAM:
			break
		var mode: String = tide.passage.player.mode
		var at: Vector3 = original.position
		highest = maxf(highest,at.y-water.y)
		if mode=="wash":
			returned = returned or (at-water).slide(Vector3.UP).length()<.01 and at.y<=water.y+.01
		if mode=="wade":
			max_step = maxf(max_step,(at-previous).slide(Vector3.UP).length())
		previous = at
	_require(highest>=4. and highest<=5. and returned,"rise %.2fm then plunge in the same water"%highest)
	_require(tide.stage==tide.Stage.ROAM and tide.crab==original and d.kind<0 and max_step<.27 and game.life.health==100.,"continuous harmless approach to neutral patrol")
	await aim_crab()
	_require(tide.provoke(26.) and original==d.actor and tide.crab==null,"one model passes to duel")
	await _mode("falling")
	await _frames(32)
	_require(original.position.y>3.,"meteor is airborne at dawn")
	var live = d.combat
	var hp: float = game.life.health
	game.op.combat_input(KEY_BACKSLASH)
	await _frames(5)
	_require(tide.stage==tide.Stage.RETREAT and original==tide.crab and d.kind<0 and not tide.can_call(),"dawn immediately detaches duel and keeps actor")
	_require(tide.passage.player.mode=="land" and not tide.provoke(28.) and not game.state.crab_won,"airborne retreat cannot be attacked or rewarded")
	var sunk := false
	for i in 900:
		await physics_frame
		if not is_instance_valid(original) or tide.stage==tide.Stage.ABSENT: break
		sunk = sunk or original.position.y<water.y-2.6
	_require(sunk and tide.stage==tide.Stage.ABSENT and tide.can_call() and game.life.health>=hp,"no damage before complete submersion")
	await _frames(3)
	_require(not is_instance_valid(original) and not is_instance_valid(live),"both owners released")


func aim_crab() -> void:
	await _aim(tide.crab.position+Vector3.UP*1.05)


func _interruptions() -> void:
	game.op.apply("op_live_night")
	await _frames(45)
	game.op.combat_input(KEY_BACKSLASH)
	await _frames(10)
	_require(tide.stage==tide.Stage.ABSENT and not tide.crab and not tide.passage,"dawn before launch cancels bubbles")
	game.op.apply("op_live_night")
	await _frames(12)
	var bubbles = tide.passage
	game.op.apply("op_live_crab")
	await _frames(5)
	_require(not is_instance_valid(bubbles) and d.kind==1 and d.combat and not d.preview,"reset during rise removes previous actor")
	await _mode("meteor")
	d.combat.player.begin_move("gun")
	await _mode("shot")
	var fish = d.combat.player.projectile
	tide.manual = false
	game.op.combat_input(KEY_BACKSLASH)
	await _frames(8)
	_require(not is_instance_valid(fish) and d.kind<0 and not game.state.crab_won and game.life.health==100.,"dawn revokes projectile before contact")
	game.op.apply("op_live_crab")
	await _mode("stuck")
	tide.manual = false
	game.op.combat_input(KEY_BACKSLASH)
	var remaining: float = d.hp
	_require(d._resolve_hit(d.actor.position,200.)==Vector3.INF and d.hp==remaining,"sunrise blocks late hits even before tide tick")
	await _frames(5)
	game.op.apply("op_live_crab")
	await _mode("stuck")
	d._resolve_hit(d.actor.position,200.)
	tide.manual = false
	game.op.combat_input(KEY_BACKSLASH)
	await _frames(94)
	_require(game.state.crab_won and game.data.receipt and not tide.passage,"confirmed win takes priority over dawn")


func _offshore() -> void:
	game.op.apply("op_shark")
	await _frames(12)
	var ocean := Vector3(24.,.13,65.)
	_require(tide.call_seal(ocean) and tide.manual and tide.offshore,"deep cast finds no false beach")
	var one = tide.crab
	_require(not tide.call_seal(ocean) and tide.crab==one,"cannot reserve a second general")
	game.map.trails.time = 181.
	game.map.trails._update_day()
	for i in 800:
		if d.kind==1: break
		await physics_frame
	_require(d.kind==1 and d.actor==one and tide.manual and d.combat.player.far,"offshore arrival hands off the same model")
	await _mode("stuck")
	_require(d.combat.player.dunes.is_empty() and d.phase==d.Phase.OPEN and d.text.contains("浪窝"),"water opening without sand")
	game.die()
	await _frames(6)
	_require(d.kind<0 and not tide.crab and not tide.passage and not is_instance_valid(one),"death clears actions and model")


func _run() -> void:
	await _open_world()
	await _natural()
	await _interruptions()
	await _offshore()
	scene.queue_free()
	await _frames(10)
	print("CRAB-LIFECYCLE-CHECK ","FAIL" if bad else "PASS")
	quit(1 if bad else 0)
