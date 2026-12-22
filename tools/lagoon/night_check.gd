extends "res://tools/lagoon/island_check.gd"
## Time the full lake event from shore in the campaign with native rendering.
## The camera stays under player control. No captures or fast-forward in the sample.


func _run() -> void:
	if DisplayServer.get_name()=="headless" or root.size!=Vector2i(1920,1080) or DisplayServer.window_get_vsync_mode()!=DisplayServer.VSYNC_DISABLED:
		print("NIGHT-CHECK FAIL requires 1920x1080 and VSync off")
		quit(1)
		return
	await _boot()
	await _key(KEY_E)
	await _go(4)
	var tide = game.tides
	var rod = game.angling
	var world = game.map.trails
	await _aim(tide.LAKE+Vector3.UP*1.35)
	for i in 2:
		await _key(KEY_T)
	await _frames(20)
	await _key(KEY_T)
	var begin := Time.get_ticks_usec()
	var last := begin
	var times := PackedFloat32Array()
	var phases := {}
	var count := 0
	for site in game.fauna._sites:
		if site.root.visible and site.health>0:
			count += 1
	while Time.get_ticks_usec()-begin<14000000:
		await process_frame
		var now := Time.get_ticks_usec()
		times.append((now-last)*.001)
		last = now
		phases[tide.stage] = true
	times.sort()
	var fps := 1000000.*times.size()/float(last-begin)
	print("NIGHT viewport=",root.size," vsync=",DisplayServer.window_get_vsync_mode()," active animals=",count," particles=",tide.lake.instance_count)
	print("NIGHT frames=%d average=%.2f FPS p95=%.3f ms" % [times.size(),fps,times[int(times.size()*.95)]])
	_require(count>0 and phases.has(tide.Stage.WARNING) and phases.has(tide.Stage.SURGE) and phases.has(tide.Stage.ROAM) and fps>=60.,"lake performance")
	_require(tide.shake==0. and game.cam.h_offset==0. and game.cam.v_offset==0. and not tide.plume.visible,"camera settles")
	var first: Node3D = tide.crab
	game.bag.bait.add(Items.Id.TIDE_SEAL)
	game.bag.sync()
	await _go(2)
	await _slot(0)
	await _aim(Vector3(28.5,.07,15.3))
	await _bite()
	await _frames(158)
	_require(rod.phase==rod.Phase.IDLE and game.bag.current_bait()==Items.Id.TIDE_SEAL and first==tide.crab and game.duel.kind<0,"incompatible cast keeps seal and natural actor")
	await _go(4)
	await _walk(tide.crab.position,2.75)
	await _aim(tide.crab.position+Vector3.UP)
	await _bite()
	await _frames(6)
	_require(game.duel.kind==1,"provoke during same night")
	game.damage(200.)
	await _frames(236)
	_require(game.revival>0. and game.life.health==0.,"not back before four seconds")
	await _frames(6)
	_require(game.life.health==100. and game.duel.kind<0 and tide.stage==tide.Stage.ABSENT,"death clears natural encounter")
	await _boot(true)
	tide = game.tides
	world = game.map.trails
	await _frames(31)
	_require(game.skiff.night and game.state.last_night==world.day and tide.stage==tide.Stage.ABSENT and game.bag.current_bait()==Items.Id.TIDE_SEAL,"reload retains seal without repeating arrival")
	await _go(2)
	await _slot(0)
	await _aim(Vector3(28.5,.07,15.3))
	await _bite()
	await _frames(154)
	await _bite()
	await _frames(109)
	_require(game.duel.kind==1 and tide.manual and game.skiff.night and game.bag.current_bait()==0,"active night challenge")
	game.damage(200.)
	await _frames(236)
	_require(game.revival>0. and game.life.health==0.,"not back before four seconds")
	await _frames(6)
	_require(game.duel.kind<0 and tide.stage==tide.Stage.ABSENT and game.bag.current_bait()==0,"active death clears without refund")
	await _go(5)
	var view: Vector3 = -game.cam.basis.z
	for i in 4:
		await _key(KEY_T)
	await _frames(194)
	_require(tide.stage==tide.Stage.WARNING and tide.shake>.01 and game.body.position.y>9. and view.dot(-game.cam.basis.z)>.999,"next night reaches cave without turning camera")
	print("NIGHT-CHECK ", "FAIL" if bad else "PASS")
	quit(1 if bad else 0)
