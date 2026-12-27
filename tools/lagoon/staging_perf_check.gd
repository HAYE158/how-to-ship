extends "res://tools/lagoon/island_check.gd"
## Rendered stress shots. No screenshot readback or fixed frame rate in these samples.

func _run() -> void:
	scene = load("res://assets/岛屿/lagoon_island/main.tscn").instantiate()
	scene.set_meta("forage_check",true)
	scene.set_meta("demo_check",true)
	scene.set_meta("staging",true)
	root.add_child(scene)
	# The scene applies the requested offscreen window in _enter_tree.
	if DisplayServer.get_name()=="headless" or root.size!=Vector2i(1920,1080) or DisplayServer.window_get_vsync_mode()!=DisplayServer.VSYNC_DISABLED:
		printerr("Use the 1920x1080 window without VSync, got ", root.size, " vsync=", DisplayServer.window_get_vsync_mode())
		quit(1)
		return
	game = scene.campaign
	ledger = game.data
	await _frames(24)
	game.body.position = Vector3(33.18,2.32,-5.27)
	await _frames(28)
	await _aim(game.HUT+Vector3.UP*2.6)
	game.data.key = game.State.Key.HELD
	scene.trails.time = 650.
	game._upgrade()
	await _sample("landing+night",7.9)
	# Keep the sample fixed. The current landfall animation can outlast it.
	for tick in 396: # 14.5 s total, matching tide_check.gd
		if game.tides.stage==game.tides.Stage.ROAM:
			break
		await physics_frame
	_require(game.cut<0. and game.state.level()==1 and game.tides.stage==game.tides.Stage.ROAM,"both events completed")
	scene.trails.time = 220.
	game.body.position = Vector3(-30.4,-.38,10.)
	await _frames(12)
	await _aim(Vector3(-30.4,4.,2.3))
	await _sample("rain+falls",4.)
	_require(scene.voyage.storm>.85,"rain was active")
	game.damage(200.)
	await _sample("water+ragdoll",4.2)
	_require(game.revival==0. and game.ragdoll==null and game.life.health==100.,"water recovery")
	scene.queue_free()
	await _frames(6)
	print("STAGING-PERF-CHECK ","FAIL" if bad else "PASS")
	quit(int(bad))

func _sample(label: String, seconds: float) -> void:
	var start := Time.get_ticks_usec()
	var last := start
	var spans := PackedFloat32Array()
	var peak := 0.
	var radius := 0.
	var overlap := false
	while Time.get_ticks_usec()-start<seconds*1000000.:
		await process_frame
		var now := Time.get_ticks_usec()
		spans.append((now-last)*.001)
		last = now
		if game.effects.clouds and game.tides.shake>0.:
			overlap = true
		for puff in game.effects.clouds:
			var mesh: MeshInstance3D = puff.mesh
			if mesh.transparency<.6:
				peak = maxf(peak,mesh.position.y+.5*mesh.scale.y-game.HUT.y)
				radius = maxf(radius,(mesh.position-game.HUT).slide(Vector3.UP).length()+.5*mesh.scale.x)
	spans.sort()
	var fps := 1000000.*spans.size()/(last-start)
	print("STRESS ",label," frames=%d average=%.2f FPS p95=%.3f ms"%[spans.size(),fps,spans[int(spans.size()*.95)]])
	if label=="landing+night":
		print("DUST billboard envelope height=%.2f radius=%.2f"%[peak,radius])
		_require(overlap,"clouds overlapped tide shake")
	_require(fps>=60.,label)
