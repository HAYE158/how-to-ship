extends "res://tools/lagoon/boss_moves_check.gd"


func _advance(mode: String, frames := 250) -> bool:
	for step in frames:
		if d.combat.player.mode==mode:
			return true
		d.tick(1./60.)
	return false


func _run() -> void:
	await _open_world()
	game.op.apply("op_live_badger")
	await _frames(3)
	if "--three-hits" in OS.get_cmdline_user_args():
		scene.set_process_unhandled_input(true)
		await _battle(0,3)
	else:
		await _approach()
		game.op.apply("op_live_badger")
		await _frames(3)
		_paw_and_chain()
		_heights()
		_rolls()
		_hits()
		_interrupt()
	scene.queue_free()
	await _frames(4)
	print("SUMMIT-CHECK ","FAIL" if bad else "PASS")
	quit(int(bad))


func _approach() -> void:
	# Start from the actual preset, without forcing the attack or placing the boss.
	await _mode("paw",150)
	_require(game.life.health==100. and d.actor.position.distance_to(game.body.position)<=d.combat.player.PAW_REACH,"walk into paw range from default spawn")
	var b = d.combat.player
	for hit in 3:
		await _mode("paw",30)
		var windup := .30 if hit==0 else .10
		_require(b.left_paw==(hit%2==1) and d.span==windup,"alternate paw windup "+str(hit))
		await _frames(roundi(windup*60)-1)
		_require(b.mode=="paw" and game.life.health==100.-20.*hit,"no early swipe "+str(hit))
		await _mode("swipe",3)
		_require(game.life.health==100.-20.*(hit+1),"twenty per swipe "+str(hit))
	await _mode("paw_rest",30)
	_require(d.span==.8 and game.life.health==40.,"rest after three swipes")
	game.body.position = d.actor.position+Vector3.RIGHT*1.2
	await _frames(45)
	_require(b.mode=="paw_rest" and game.life.health==40.,"rest has no contact damage")
	await _mode("paw",6)
	_require(b.left_paw and d.span==.30,"resume with opposite paw after rest")
	game.body.position = d.actor.position+Vector3.RIGHT*3.2
	await _mode("swipe",24)
	await _mode("tell",30)
	_require(game.life.health==40.,"leaving melee ends the chain")
	game.op.apply("op_live_badger")
	await _mode("paw_rest",300)
	game.body.position = d.actor.position+Vector3.RIGHT*3.2
	await _mode("tell",52)
	_require(game.life.health==40.,"retreat during rest leads to charge")
	game.op.apply("op_live_badger")
	await _mode("track",120)
	await _frames(24)
	game.body.position.x += 3.1
	await _mode("tell",60)
	_require(game.life.health==100. and d.actor.position.distance_to(game.body.position)>d.combat.player.PAW_REACH,"out of reach goes straight to charge")


func _paw_and_chain() -> void:
	var b = d.combat.player
	var center: Vector3 = d.MOUNTAIN
	for case in ["hit","dodge","side","high","far"]:
		game.life.health = 100.
		game.body.position = center+Vector3.RIGHT*(2.85 if case=="hit" else .95)
		d.actor.position = center
		d.body_contact_cd = 0.
		d.grace = 0.
		d.combat._next_attack()
		_require(b.mode=="paw" and d.span==.30,"first phase paw windup "+case)
		for i in 17:
			d.tick(1./60.)
		_require(game.life.health==100. and b.mode=="paw","no early contact "+case)
		match case:
			"dodge": d.grace = .2
			"side": game.body.position = center+Vector3.FORWARD*1.8
			"high": game.body.position.y += 2.
			"far": game.body.position = center+Vector3.RIGHT*3.
		_require(_advance("swipe",4),"release front paw "+case)
		game.body.position = center+Vector3.RIGHT*3.1
		_require(_advance("tell",28) and game.life.health==(80. if case=="hit" else 100.),"single directional hit then charge "+case)
	d.grace = 0.
	game.body.position = center+Vector3.RIGHT*2.
	d.combat._next_attack()
	d.combat.pending = true
	_require(_advance("swipe",22) and _advance("tell",28) and d.combat.half,"half health breaks the swipe chain after the active paw")
	_require(b.mode=="tell" and b.rolling,"second phase skips paw")
	d.combat.half = false
	game.body.position = center+Vector3.RIGHT*5.
	d.actor.position = center
	b.begin_chain()
	_require(_advance("run"),"start long dash")
	for leg in 4:
		d.actor.position = center
		b.heading = Vector3.RIGHT
		d.clock = d.span
		b._run(.001)
		if leg%2==1:
			_require(b.mode=="short" and d.span<.4,"oblique dash on repeated miss")
			_require(_advance("tell",30),"short dash reacquires player")
		_require(b.mode=="tell" and d.phase==d.Phase.TELL and d.span==.3,"miss keeps chain active")
		_require(_advance("run",26) and b.legs==leg+2 and d.span>1.5,"relock starts long dash beyond three legs")
		b.clear_spikes()
	for dash in ["run","short"]:
		d.actor.position = center
		b.mode = dash
		b.heading = Vector3.RIGHT
		b._drop(center+Vector3.RIGHT*1.1,true)
		var before: float = d.hp
		d.tick(1./60.)
		_require(d.hp==before-2. and b.mode=="stun" and d.phase==d.Phase.OPEN and d.span==2.86,"first phase thorn stops "+dash+" on impact")
		d._next(d.Phase.STRIKE,1.65,"直冲")
	b.clear_spikes()
	d.combat.poison_left = 0
	game.life.health = 100.
	game.body.velocity = Vector3.ZERO


func _heights() -> void:
	var b = d.combat.player
	var arena = d.combat.arena
	b.rng.seed = 10
	for site: Vector3 in arena.targets:
		for offset in [0.,1.9]:
			var spot: Vector3 = site + (site-d.MOUNTAIN).normalized().cross(Vector3.UP)*offset
			var hit: Dictionary = game.ray(spot+Vector3.UP*7.,spot-Vector3.UP,arena.ROCK_LAYER)
			_require(not hit.is_empty() and not arena.support(hit.position).is_empty(),"rock support "+str(spot))
			b.clear_spikes()
			d.combat.poison_left = 0
			game.body.position = hit.position
			game.life.health = 100.
			d.actor.position = d.MOUNTAIN
			b.begin_chain()
			_require(_advance("bank") and game.life.health==84. and b.bumps==0 and b.wall_hits==0,"ascent hits player without a wall impact "+str(spot))
			var target: Vector3 = d.lock
			game.body.position = d.MOUNTAIN
			_require(_advance("tell") and d.actor.position.is_equal_approx(target) and d.span==.30 and b.wall_hits==0 and b.bumps==0,"reacquire on landing without a wall impact")
	var events: Array = d.combat.events
	_require(_count(events,"回滚","场内")>0 and _count(events,"回滚","瞄准")>0,"seed covers both returns")
	var rock: Vector3 = arena.summit(arena.targets[0])
	b.clear_spikes()
	d.combat.poison_left = 0
	game.body.position = rock
	d.actor.position = d.MOUNTAIN
	game.life.health = 100.
	b.begin_chain()
	_require(_advance("climb"),"chase locked ledge")
	game.body.position = d.MOUNTAIN+Vector3.RIGHT*3.
	_require(_advance("bank") and game.life.health==100.,"jump down clears locked arc")
	_require(_advance("tell") and _advance("run",24) and b.legs==2,"continue charging after jumping down")
	b.clear_spikes()
	d.actor.position = d.MOUNTAIN
	b.heading = (arena.targets[0]-d.MOUNTAIN).slide(Vector3.UP).normalized()
	_require(_advance("stun",90) and b.wall_hits==1 and d.span==2.86,"real wall after landing still stuns")
	# Interpose a thin solid and keep both capsules within contact distance.
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(.1,2.,2.)
	shape.shape = box
	wall.add_child(shape)
	scene.add_child(wall)
	wall.position = d.MOUNTAIN+Vector3.UP
	b.begin_chain()
	game.body.position = d.MOUNTAIN+Vector3.RIGHT*.5
	var near: Vector3 = d.MOUNTAIN-Vector3.RIGHT*.5
	var hp: float = game.life.health
	b._contact(near,near)
	_require(game.life.health==hp and b.hits==0,"solid cover blocks contact")
	wall.collision_layer = 0
	wall.queue_free()


func _rolls() -> void:
	var b = d.combat.player
	b.clear_spikes()
	d.combat.poison_left = 0
	d.combat.half = true
	game.body.position = d.MOUNTAIN+Vector3.RIGHT*4.
	d.actor.position = d.MOUNTAIN
	b.begin_chain()
	b.bumps = 11
	b.roll_time = 9.99
	_require(not b._ready_to_stun(),"eleven points before timeout keep rolling")
	_require(_advance("run"),"start timeout test")
	b.bumps = 0
	b.roll_time = 10.-1./60.
	d.tick(1./60.)
	_require(b.mode=="stun" and b.bumps==0 and d.phase==d.Phase.OPEN and d.span==4.29,"ten seconds opens even without impacts")
	for thorn in [false,true]:
		b.clear_spikes()
		d.actor.position = d.MOUNTAIN
		b.begin_chain()
		_require(b.bumps==0 and b.roll_time==0.,"fresh roll resets progress")
		_require(_advance("run"),"reach rolling phase")
		b.clear_spikes()
		b.heading = d.MOUNTAIN.direction_to(d.combat.arena.targets[0])
		b.bumps = 10 if thorn else 11
		if thorn:
			b._drop(d.actor.position+b.heading*1.5,true)
		for frame in 90:
			d.tick(1./60.)
			if b.bumps>=12:
				break
		print("IMPACT thorn=",thorn," score=",b.bumps," time=",b.roll_time," mode=",b.mode)
		_require(b.bumps==12 and b.roll_time<10. and b.mode=="stun" and d.phase==d.Phase.OPEN and d.span==4.29,"threshold impact immediately opens second phase")
	d.actor.position = d.MOUNTAIN
	b.clear_spikes()
	b.begin_chain()
	game.life.health = 100.
	_require(_advance("run") and b.spikes.size()==1 and b.spikes[0].node.position.is_equal_approx(d.actor.position),"one thorn at takeoff")
	var origin: Vector3 = d.actor.position
	d.tick(1./60.)
	_require(absf(origin.distance_to(d.actor.position)*60.-16.)<.002,"second phase speed")
	_require(_advance("return",750) and b.wall_hits==2 and d.combat.cues.lanes_made==0 and not b.mark and b.spikes.size()<=1,"second rock immediately returns without cues")
	var landing: Vector3 = d.lock
	var drops: int = b.sequence
	var score: int = b.bumps
	var prior_hits: int = b.hits
	b.roll_time = 9.99
	d.tick(1./60.)
	_require(b.mode=="stun" and d.phase==d.Phase.OPEN and b.roll_time==10.,"airborne timeout opens immediately")
	for frame in 120:
		d.tick(1./60.)
		if b.stun_arc_time<0.:
			break
	_require(d.actor.position.is_equal_approx(landing) and b.bumps==score and b.hits==prior_hits and b.sequence==drops,"inactive arc lands with no attack or extra thorn")
	b.clear_spikes()
	d.combat.poison_left = 0
	game.body.position = d.combat.arena.summit(d.combat.arena.targets[1])
	d.actor.position = d.MOUNTAIN
	b.begin_chain()
	game.life.health = 100.
	_require(_advance("return") and b.wall_hits==1 and game.life.health==72.5,"second phase tracks high player first")
	b.clear_spikes()
	d.actor.position = d.MOUNTAIN
	game.life.health = 100.
	b.begin_chain()
	b.bumps = 11
	_require(_advance("stun") and b.bumps==12 and d.actor.position.y>d.MOUNTAIN.y+.5,"summit contact opens immediately before return")
	var contacts: int = b.hits
	_require(_advance("descend",300) and _advance("track") and absf(d.actor.position.y-d.MOUNTAIN.y)<.1 and b.hits==contacts,"recover to platform without a second attack")
	# Hold the same target position over multiple cycles to measure opportunity frequency.
	d.actor.position = d.MOUNTAIN
	game.body.position = d.MOUNTAIN+Vector3.RIGHT*5.
	b.rng.seed = 10
	b.begin_chain()
	var openings := []
	for frame in 3600:
		game.life.health = 100.
		var prior: String = b.mode
		d.tick(1./60.)
		if b.mode=="stun" and prior!="stun":
			openings.append(frame/60.)
			print("STUN t=",frame/60.," wall=",b.wall_hits," roll=",b.roll_time)
			_require((b.bumps>=12 or b.roll_time==10.) and b.bumps<=13 and b.roll_time<=10.,"first threshold ends each roll")
	_require(openings.size()>=3,"repeated rolling openings in 60 seconds")


func _hits() -> void:
	var b = d.combat.player
	b.begin_chain()
	var at: Vector3 = d.MOUNTAIN
	game.body.position = at
	game.life.health = 100.
	d.grace = .2
	b._contact(at,at)
	_require(game.life.health==100. and b.hits==0,"dodge preserves both hits")
	d.grace = 0.
	for i in 3:
		b._contact(at+Vector3.RIGHT*3.,at+Vector3.RIGHT*3.)
		for j in 4:
			b._contact(at,at)
		_require(game.life.health==maxf(45.,100.-27.5*(i+1)),"overlap and independent roll hit "+str(i))
	d.combat.half = false
	game.life.health = 100.
	for i in 6:
		b.begin_chain()
		b._contact(at,at)
	_require(game.life.health==4.,"six ordinary charges leave four")


func _interrupt() -> void:
	var b = d.combat.player
	game.life.health = 100.
	b.clear_spikes()
	d.combat.poison_left = 0
	game.body.position = d.combat.arena.summit(d.combat.arena.targets[1])
	d.actor.position = d.MOUNTAIN
	b.begin_chain()
	_require(_advance("climb"),"airborne withdrawal setup")
	var at: Vector3 = game.body.position
	game.withdraw("测试")
	_require(d.kind<0 and game.body.position==at and b.arc.is_empty() and b.hits==0,"midair exit clears flight and counters")
	game.op.apply("op_live_badger")
	d._next(d.Phase.STRIKE,1.,"冲锋")
	game.life.health = 4.
	d.combat.predict("冲锋",d.actor.position,false)
	_require(game.life.health==0. and game.revival>0.,"seventh charge knocks down")
