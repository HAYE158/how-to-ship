extends "res://tools/lagoon/island_check.gd"
## §07 satiety regen: floor at 50, hurt delay, rest and ragdoll freezes, feeding stays separate, save snapshot.


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	await _boot()
	var life = game.life
	_require(life.walking and game.rest<0 and game.revival<=0., "player on foot and idle")

	# Around the floor: 49 and 50 buy nothing, 51 buys health.
	life.health = 60.
	life.hunger = 49.
	life.hurt_clock = life.REGEN_DELAY
	await _frames(120)
	_require(is_equal_approx(life.health,60.), "satiety 49 buys nothing")
	life.hunger = 50.
	await _frames(60)
	_require(is_equal_approx(life.health,60.), "satiety 50 buys nothing")
	life.hunger = 51.
	await _frames(60)
	_require(absf(life.health-61.5)<.15, "satiety 51 buys health")

	# Rate and cost on top of the walking decay.
	life.health = 50.
	life.hunger = 90.
	life.hurt_clock = life.REGEN_DELAY
	await _frames(60)
	_require(absf(life.health-51.5)<.08 and absf(life.hunger-89.575)<.08, "regen rate and satiety cost")

	# The floor: regen may spend satiety down to 50, never below it.
	life.health = 50.
	life.hunger = 50.3
	life.hurt_clock = life.REGEN_DELAY
	var floor_ok := true
	var active := 0
	for i in 600:
		await physics_frame
		if life.regen_active:
			active += 1
			if life.hunger < life.SATIETY_FLOOR-.0001:
				floor_ok = false
	_require(floor_ok and active>0, "regen never spends satiety below the floor")
	_require(life.health>50.2 and life.health<52.2 and not life.regen_active, "regen stops once the floor is reached")

	# Full health spends nothing beyond the walking decay.
	life.health = 100.
	life.hunger = 90.
	life.hurt_clock = life.REGEN_DELAY
	await _frames(60)
	_require(is_equal_approx(life.health,100.) and absf(life.hunger-89.8)<.08 and not life.regen_active, "full health spends no extra satiety")

	# An injury restarts the delay.
	life.health = 60.
	life.hunger = 90.
	life.hurt_clock = 0.
	await _frames(2)
	game.damage(10.)
	_require(is_equal_approx(life.health,50.), "injury lands")
	await _frames(150)
	_require(is_equal_approx(life.health,50.), "no regen inside the delay")
	await _frames(60)
	_require(life.health>50.3, "regen resumes after the delay")

	# Log rest: free healing, no satiety loss at all, no stacking.
	life.health = 50.
	life.hunger = 90.
	life.hurt_clock = life.REGEN_DELAY
	game.rest = 0
	await _frames(60)
	_require(absf(life.health-62.)<.35 and is_equal_approx(life.hunger,90.) and not life.regen_active, "rest heals without touching satiety")
	game.rest = -1
	await _frames(60)
	_require(life.regen_active and life.health>62.5, "regen resumes after standing up")

	# Ragdoll: nothing recovers while the player is down.
	life.health = 20.
	life.hunger = 90.
	life.hurt_clock = life.REGEN_DELAY
	game.damage(100.)
	_require(game.revival>0. and is_equal_approx(life.health,0.), "injury ends in ragdoll")
	await _frames(60)
	_require(game.revival>0. and is_equal_approx(life.health,0.) and not life.regen_active, "ragdoll freezes regen")
	await _frames(240)
	_require(game.revival<=0. and is_equal_approx(life.health,100.), "respawn restores full health")

	# Feeding stays separate: below the floor only the bite moves the numbers.
	life.health = 60.
	life.hunger = 20.
	life.hurt_clock = life.REGEN_DELAY
	_require(game.bag.receive(Items.Id.BERRY), "berry in the bag")
	var berry_slot: int = game.bag.slots.find(Items.Id.BERRY)
	_require(berry_slot>=0, "berry slot found")
	await _slot(berry_slot)
	var stats: Dictionary = Items.FOOD[Items.Id.BERRY]
	await _bite()
	await _frames(36)
	_require(is_equal_approx(life.health,60.+stats.health) and absf(life.hunger-(20.+stats.satiety))<.35, "bite settles on its own")

	# Snapshot and reload keep both numbers and restart the delay.
	life.health = 73.
	life.hunger = 68.
	life.hurt_clock = 0.
	game.capture_live_state()
	_require(is_equal_approx(game.state.player_health,73.) and absf(game.state.player_hunger-68.)<.01, "snapshot mirrors survival stats")
	game.state.player_health = 41.
	game.state.player_hunger = 66.
	game._apply_loaded_state(false)
	_require(is_equal_approx(life.health,41.) and absf(life.hunger-66.)<.01 and life.hurt_clock<.2, "reload restores stats and restarts the delay")
	await _frames(60)
	_require(is_equal_approx(life.health,41.), "reload waits out the delay")
	await _frames(180)
	_require(life.health>41.3, "regen resumes after a reload")

	if is_instance_valid(scene):
		scene.queue_free()
		await _frames(6)
	print("VITALS-CHECK ", "FAIL" if bad else "PASS")
	quit(1 if bad else 0)
