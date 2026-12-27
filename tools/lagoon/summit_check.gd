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
		_heights()
		_rolls()
		_hits()
		_interrupt()
	scene.queue_free()
	await _frames(4)
	print("SUMMIT-CHECK ","FAIL" if bad else "PASS")
	quit(int(bad))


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
			_require(_advance("bank") and game.life.health==84. and b.bumps==1,"real contact on ascent "+str(spot))
			var target: Vector3 = d.lock
			game.body.position = d.MOUNTAIN
			_require(_advance("stun") and d.actor.position.is_equal_approx(target) and d.span==2.86,"fixed landing before stun")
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
	_require(_advance("stun"),"first phase landing")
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
	b.bumps = 8
	b.roll_time = 9.99
	_require(not b._ready_to_stun(),"eight points too soon")
	b.roll_time = 10.
	b.bumps = 7
	_require(not b._ready_to_stun(),"ten seconds short a point")
	b.begin_chain()
	game.life.health = 100.
	_require(_advance("run") and b.spikes.size()==1 and b.spikes[0].node.position.is_equal_approx(d.actor.position),"one thorn at takeoff")
	var origin: Vector3 = d.actor.position
	d.tick(1./60.)
	_require(absf(origin.distance_to(d.actor.position)*60.-16.)<.002,"second phase speed")
	_require(_advance("return",750) and b.wall_hits==2 and d.combat.cues.lanes_made==0 and not b.mark and b.spikes.size()<=1,"second rock immediately returns without cues")
	var landing: Vector3 = d.lock
	var drops: int = b.sequence
	b.bumps = 8
	b.roll_time = 10.
	_require(_advance("return") and d.phase==d.Phase.STRIKE,"no midair opening")
	_require(_advance("stun") and b.bumps==8,"landing gives no extra point")
	_require(b.sequence==drops+1 and b.spikes[-1].node.position.is_equal_approx(landing),"one landing thorn even on stun")
	b.clear_spikes()
	d.combat.poison_left = 0
	game.body.position = d.combat.arena.summit(d.combat.arena.targets[1])
	d.actor.position = d.MOUNTAIN
	b.begin_chain()
	game.life.health = 100.
	_require(_advance("return") and b.wall_hits==1 and game.life.health==72.5,"second phase tracks high player first")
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
			_require(b.bumps>=8 and b.roll_time>=10.,"only grounded dual threshold")
	_require(openings.size() in [3,4],"repeated rolling openings in 60 seconds")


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
