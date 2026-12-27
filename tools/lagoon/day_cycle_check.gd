extends "res://tools/lagoon/island_check.gd"


func _run() -> void:
	scene = load("res://assets/岛屿/lagoon_island/main.tscn").instantiate()
	scene.set_meta("demo_check",true)
	scene.set_meta("staging",true)
	root.add_child(scene)
	game = scene.campaign
	ledger = game.data
	await _frames(10)
	await _key(KEY_E)
	var world = game.map.trails
	var tide = game.tides
	var fish = game.skiff
	for day in 2:
		for second in [599,600,1199,1200]:
			world.time = day*1200.+second-.025
			await _frames(3)
			var dark: bool = second in [600,1199]
			var today := day+int(second==1200)
			_require(world.day==today and fish.day==today and fish.night==dark and fish.lamp.visible==dark,"clock boundary "+str(world.time))
			_require(game.state.last_night==(day-1 if second==599 else day),"night identity")
			if second==600:
				_require(tide.stage==tide.Stage.WARNING,"one arrival on crossing")
				tide._finish()
			else:
				_require(tide.stage==tide.Stage.ABSENT,"no repeat arrival")
	var start: float = world.time
	for i in 3:
		await _key(KEY_T)
	_require(world.time>start+600. and fish.night and game.state.last_night==2,"weather skip reaches night")
	tide._finish()
	_require(world.shell.available and game.life.collect(world.shell) and game.life.collect(world.cache),"pick both daily rewards at low tide")
	game.state.moonfin_day = world.day
	game.capture_live_state()
	_require(game.state.commit(),"save collected rewards in isolated slot")
	game.state.load_save(game.state.path)
	game._apply_loaded_state(false)
	await _frames(4)
	_require(fish.caught_day==world.day and world.shell.fruits.is_empty() and world.cache.fruits.is_empty() and tide.stage==tide.Stage.ABSENT,"same night reload retains collected items and crab identity")
	game.op._cycle_time()
	await _frames(3)
	_require(world.day==3 and not fish.night and world.shell.fruits.size()==1 and world.cache.fruits.size()==1 and fish.caught_day<world.day,"OP advances into fresh day once")
	for i in 3:
		game.op._cycle_time()
		await _frames(3)
	_require(world.day==3 and fish.night and game.state.last_night==3,"OP reaches next night")
	var before: float = world.tide
	world.time += 55.
	world._update_tide()
	_require(is_equal_approx(world.tide,before),"independent 55 second tide")
	scene.queue_free()
	await _frames(6)
	print("DAY-CYCLE-CHECK ","FAIL" if bad else "PASS")
	quit(int(bad))
