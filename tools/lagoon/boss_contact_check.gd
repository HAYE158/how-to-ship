extends "res://tools/lagoon/island_check.gd"
## Ticket 07 §09: a boss that is fighting the player hurts on touch in every phase except the arrival show,
## the OPEN window and after defeat; one hit per cooldown; same exemptions as the fox contact.


func _reset(duel, offset: Vector3) -> void:
	game.life.health = 100.0
	duel.body_contact_cd = 0.0
	duel.grace = 0.0
	duel.spin = false
	duel.strike_hit_player = false
	duel.strike_dodged = false
	duel.dodged = false
	duel.start = duel.actor.position
	duel.lock = duel.actor.position + offset


func _hold(duel, offset: Vector3, frames: int) -> void:
	for i in frames:
		duel.clock = 0.0
		game.body.position = duel.actor.position + offset
		game.body.velocity = Vector3.ZERO
		await physics_frame


func _phase(duel, phase: int, offset: Vector3, frames := 18) -> void:
	duel._next(phase, 0.5, "probe")
	await _hold(duel, offset, frames)


func _run() -> void:
	await _boot()
	game.op.apply("op_cabin")
	await _frames(6)
	game.data.key = game.State.Key.NONE
	game.travel(3)
	await _frames(8)
	var duel = game.duel
	_require(duel.kind == 0, "badger encounter active")
	var near := Vector3(0.45, 0.0, 0.0)

	_reset(duel, near)
	await _phase(duel, duel.Phase.ARRIVAL, near)
	_require(is_equal_approx(game.life.health, 100.0), "badger arrival show never hurts on touch")

	_reset(duel, near)
	await _phase(duel, duel.Phase.TRACK, near)
	_require(is_equal_approx(game.life.health, 90.0) and duel.body_contact_cd > 0.4, "badger body contact hits once (10) with cooldown while closing in")
	_require(not duel.area.visible and not duel.ring.visible, "closing-in contact lands with no telegraph ring on screen")
	await _hold(duel, near, 20)
	_require(is_equal_approx(game.life.health, 90.0), "cooldown blocks a second hit")
	await _hold(duel, near, 40)
	_require(is_equal_approx(game.life.health, 80.0), "second contact after the cooldown")

	_reset(duel, near)
	await _phase(duel, duel.Phase.TELL, near)
	_require(is_equal_approx(game.life.health, 90.0), "badger body contact hurts while winding up")

	_reset(duel, near)
	await _phase(duel, duel.Phase.OPEN, near, 30)
	_require(is_equal_approx(game.life.health, 100.0) and duel.ring.visible, "badger OPEN window keeps the touch harmless")

	_reset(duel, near)
	await _phase(duel, duel.Phase.RECOVER, near)
	_require(is_equal_approx(game.life.health, 90.0), "badger body contact hurts while it pulls back")

	_reset(duel, near)
	duel._next(duel.Phase.TRACK, 0.5, "probe")
	game.burst = 1.0
	await _hold(duel, near, 12)
	_require(is_equal_approx(game.life.health, 100.0) and duel.grace <= 0.0, "no body contact while dashing")
	game.burst = 0.0
	await _hold(duel, near, 4)
	_require(is_equal_approx(game.life.health, 90.0), "body contact resumes after the dash")

	_reset(duel, near)
	duel.death_pose = duel.actor.transform
	duel._next(duel.Phase.DEFEATED, 1.43, "击败")
	await _hold(duel, near, 20)
	_require(is_equal_approx(game.life.health, 100.0), "defeated badger never hurts on touch")
	game._finish()
	await _frames(4)

	game.op.apply("op_crab")
	await _frames(6)
	game.tides.call_seal(Vector3(28.5, 0.07, 15.3))
	for i in 720:
		if game.duel.kind == 1 and not game.tides.passage:
			break
		await physics_frame
	duel = game.duel
	_require(duel.kind == 1, "crab encounter active")
	var flank := Vector3(1.2, 0.0, 0.0)

	_reset(duel, flank)
	await _phase(duel, duel.Phase.ARRIVAL, flank)
	_require(is_equal_approx(game.life.health, 100.0), "crab breach never hurts on touch")

	_reset(duel, flank)
	await _phase(duel, duel.Phase.TRACK, flank)
	_require(is_equal_approx(game.life.health, 88.0), "crab body contact hits once (12) while closing in")

	_reset(duel, flank)
	await _phase(duel, duel.Phase.TELL, flank)
	_require(is_equal_approx(game.life.health, 88.0), "crab body contact hurts while winding up")

	_reset(duel, flank)
	await _phase(duel, duel.Phase.OPEN, flank, 30)
	_require(is_equal_approx(game.life.health, 100.0) and duel.ring.visible, "crab OPEN window keeps the touch harmless")

	_reset(duel, flank)
	await _phase(duel, duel.Phase.RECOVER, flank)
	_require(is_equal_approx(game.life.health, 88.0), "crab body contact hurts while it pulls back")

	if is_instance_valid(scene):
		scene.queue_free()
		await _frames(6)
	print("BOSS-CONTACT-CHECK ", "FAIL" if bad else "PASS")
	quit(1 if bad else 0)
