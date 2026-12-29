extends "res://tools/lagoon/island_check.gd"
const RoundFX := preload("res://assets/岛屿/lagoon_island/island_claw_round.gd")

func _pins(parent: Node) -> Array:
	return parent.find_children("*","MeshInstance3D",true,false).filter(func(n):return n is RoundFX and not n.is_queued_for_deletion())

func _run() -> void:
	await _boot()
	game.op.apply("op_crab")
	await _frames(6)
	game.tides.call_seal(Vector3(28.5,.07,15.3))
	for i in 720:
		if game.duel.kind==1 and not game.tides.passage:
			break
		await physics_frame
	var duel = game.duel
	var crab: Node3D = duel.actor
	await _slot(game.bag.slots.find(Items.Id.PISTOL))
	game.sidearm.set_fitting("charm")
	game.body.position = Vector3(40.5,1.75,1.5)
	game.body.velocity = Vector3.ZERO
	duel._next(duel.Phase.OPEN,9.,"破绽")
	await _frames(18)
	var arm := crab.get_node("Port") as Node3D
	for i in 12:
		await _aim(arm.to_global(Vector3(-1.17,.04,-.97)))
		var hp: float = duel.hp
		game._strike()
		var pins := _pins(arm)
		_require(pins.size()==i+1,"physical claw retains every live round")
		if pins.is_empty():
			break
		var pin = pins.back()
		_require(not pin.embedded and is_equal_approx(hp-duel.hp,7.25),"single immediate hit before visual arrival")
		await _frames(13)
		_require(pin.embedded and pin.transform.is_equal_approx(pin.socket) and is_equal_approx(hp-duel.hp,7.25),"pinned into moving claw with no second hit")
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://.checks/claw_round.png")
		var camera := Camera3D.new()
		game.add_child(camera)
		var pin = _pins(arm).back()
		camera.global_position = pin.global_position+pin.global_basis*Vector3(1.35,.55,1.35)
		camera.look_at(pin.global_position+pin.global_basis.z*.12)
		camera.fov = 41
		camera.current = true
		game.hud.modulate.a = 0.
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://.checks/claw_detail.png")
		game.cam.current = true
		game.hud.modulate.a = 1.
		camera.queue_free()
	var after: float = duel.hp
	await _frames(250)
	_require(_pins(crab).is_empty() and is_equal_approx(after,duel.hp),"cosmetic pins expire without damage")
	game._finish()
	await _frames(4)
	scene.queue_free()
	await _frames(6)
	print("CLAW-ROUND-CHECK ", "FAIL" if bad else "PASS")
	quit(1 if bad else 0)

