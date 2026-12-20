extends "res://tools/lagoon/island_check.gd"
## Ticket 07 §08: touching an animal that is hunting the player costs one hit per shared cooldown and
## restarts the §07 hurt delay; calm foxes, rabbits and corpses are harmless.


func _pin(site, offset: Vector3, frames: int) -> void:
	for i in frames:
		site.root.position = game.body.position+offset
		await physics_frame


func _hold(site, offset: Vector3, frames: int) -> void:
	for i in frames:
		game.body.position = site.root.position+offset
		await physics_frame


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	await _boot()
	var life = game.life
	var fauna = game.fauna
	var fox = null
	var rabbit = null
	var homes := []
	for site in fauna._sites:
		if site.item==Items.Id.FOX_MEAT:
			homes.append(site.home)
		if site.health<=0:
			continue
		if site.item==Items.Id.FOX_MEAT and fox==null:
			fox = site
		elif site.item==Items.Id.RABBIT and rabbit==null:
			rabbit = site
	print("FAUNA fox homes=",homes)
	_require(fox!=null and rabbit!=null,"fox and rabbit are alive")
	_require(life.walking and game.rest<0 and game.revival<=0. and game.skiff.mode==0,"player on foot and idle")
	life.hunger = 80.
	life.hurt_clock = life.REGEN_DELAY
	life.health = 100.

	# Standing apart costs nothing.
	await _frames(30)
	_require(is_equal_approx(life.health,100.),"standing apart costs nothing")

	# Inside its own ground a provoked fox hunts the player: the touch hurts first, once.
	game.body.position = fox.home+Vector3(.5,.1,0)
	game.body.velocity = Vector3.ZERO
	await _frames(2)
	while fauna.now_ms<fox.attack_ready_at:
		await physics_frame
	fox.aggressor = 1
	await _hold(fox,Vector3(.5,0,0),2)
	_require(is_equal_approx(life.health,100.-fauna.CONTACT_DAMAGE) and life.hurt_clock<.2,"hunting fox contact costs one hit and restarts the delay")
	await _hold(fox,Vector3(.5,0,0),53)
	_require(is_equal_approx(life.health,100.-fauna.CONTACT_DAMAGE),"cooldown blocks a second hit")
	await _hold(fox,Vector3(.5,0,0),20)
	_require(is_equal_approx(life.health,100.-2.*fauna.CONTACT_DAMAGE),"second contact after the cooldown")

	# §07: the last injury still delays regen, then regen resumes.
	fox.aggressor = 0
	# Six metres east of the first den is deep water. Isolate bite regen on dry land.
	game.body.position = game.HOME
	game.body.velocity = Vector3.ZERO
	await _frames(30)
	_require(is_equal_approx(life.health,90.),"no regen inside the hurt delay")
	await _frames(180)
	_require(not game.water.submerged and game.body.is_on_floor(),"dry recovery after fox contact")
	_require(life.regen_active and life.health>90.3 and life.health<91.5,"regen resumes after the delay")

	# The bite keeps its own reach: just outside the touch radius it lands alone, once.
	life.health = 100.
	life.hurt_clock = life.REGEN_DELAY
	fox.root.position = fox.home
	game.body.velocity = Vector3.ZERO
	fox.aggressor = 1
	fox.attack_ready_at = 0
	await _hold(fox,Vector3(.9,0,0),30)
	_require(is_equal_approx(life.health,99.),"bite lands alone outside the touch radius")

	# Back at camp a calm fox, a rabbit and a corpse are all harmless to touch.
	fox.aggressor = 0
	game.body.position = game.HOME
	await _frames(2)
	life.health = 100.
	life.hurt_clock = life.REGEN_DELAY
	await _pin(fox,Vector3(.5,0,0),75)
	_require(fox.aggressor==0 and is_equal_approx(life.health,100.),"calm fox contact is harmless")
	fox.root.position = game.body.position+Vector3(40,0,0)
	await _pin(rabbit,Vector3(.5,0,0),30)
	_require(is_equal_approx(life.health,100.),"rabbit contact is harmless")
	fauna.damage(fauna._sites.find(fox),100,0)
	_require(fox.health==0,"fox is down")
	await _pin(fox,Vector3(.5,0,0),30)
	_require(is_equal_approx(life.health,100.),"dead fox is harmless")

	if is_instance_valid(scene):
		scene.queue_free()
		await _frames(6)
	print("FAUNA-CONTACT-CHECK ", "FAIL" if bad else "PASS")
	quit(1 if bad else 0)
