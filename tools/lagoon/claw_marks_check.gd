extends "res://tools/lagoon/island_check.gd"

func _check_surfaces(crab: Node3D) -> void:
	var duel = game.duel
	var pose: Transform3D = game.cam.global_transform
	var hp: float = duel.hp
	var combo: int = duel.combo
	var targets := [["甲壳",crab.to_global(Vector3.UP),Vector3.BACK]]
	for side in [-1,1]:
		var label := "左" if side<0 else "右"
		var arm := crab.get_node("Port" if side<0 else "Starboard") as Node3D
		targets.append([label+"钳",arm.to_global(Vector3(side*1.17,.04,-.97)),Vector3.FORWARD+Vector3.UP*.5])
		var eye := crab.get_node("Eye%d"%side) as Node3D
		targets.append(["眼部",eye.get_child(1).global_position,Vector3.FORWARD])
		for j in 3:
			var leg := crab.get_node("Leg%d_%d"%[side,j]) as Node3D
			targets.append([label+"腿"+str(j+1),leg.to_global(Vector3(side*.56,0,0)),Vector3.UP+Vector3.RIGHT*side*.4])
	for t in targets:
		game.cam.global_position = t[1]+crab.global_basis*t[2]*5.
		game.cam.look_at(t[1])
		duel.reload = 0.
		var meta := {}
		var hit: Vector3 = duel.hit(true,meta)
		_require(hit.is_finite() and meta.get("surface",{}).get("part")==t[0] and duel.marks.latest==t[0],"visible surface "+t[0])
	_require(duel.marks.parts.size()==10 and duel.marks.parts.get("眼部",{}).get("level")==2,"eyes share one counter and limbs remain distinct")
	game.cam.global_transform = pose
	duel.hp = hp
	duel.combo = combo
	duel.reload = 0.
	duel.marks.clear()

func _run() -> void:
	var m := preload("res://assets/岛屿/lagoon_island/island_claw_marks.gd").new()
	_require(m.strike("左钳")==1. and m.strike("右钳")==1. and is_equal_approx(m.strike("左钳"),1.1),"separate claw counters")
	_require(m.advance(1.)==0 and is_equal_approx(m.strike("左钳"),1.2),"third hit reaches cap")
	_require(m.advance(.8)==0 and m.strike("左钳")==1.2 and m.advance(.2)==1,"refresh preserves next tick")
	_require(m.advance(1.)==1 and m.advance(1.)==1 and m.advance(.85)==0 and m.parts.size()==1,"independent expiry and fixed tick count")
	_require(m.advance(1.)==0 and m.parts.is_empty(),"all counters expire")
	await _boot()
	game.op.apply("op_crab")
	await _frames(6)
	game.state.crab_won = true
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
	duel._next(duel.Phase.OPEN,12.,"破绽")
	await _frames(18)
	_check_surfaces(crab)
	var arm := crab.get_node("Port") as Node3D
	await _aim(arm.to_global(Vector3(-1.17,.04,-.97)))
	var wall := StaticBody3D.new()
	var collider := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.,2.,.25)
	collider.shape = box
	wall.add_child(collider)
	game.add_child(wall)
	wall.global_transform = game.cam.global_transform.translated_local(Vector3(0,0,-3))
	await _frames(2)
	var initial: float = duel.hp
	game._strike()
	_require(duel.hp==initial and duel.marks.parts.is_empty() and game.volley.count(game)==0 and game.sidearm.mag==11,"blocked shot consumes ammo without marks")
	wall.queue_free()
	await _frames(15)
	await _aim(arm.to_global(Vector3(-1.17,.04,-.97)))
	var fish := Node3D.new()
	game.add_child(fish)
	fish.global_position = game.cam.global_position-game.cam.global_basis.z*3.
	var shots: Array = duel.combat.player.shots
	shots.append({"node":fish,"wave":1,"landed":false})
	game._strike()
	_require(shots.back().landed and duel.hp==initial and duel.marks.parts.is_empty() and game.volley.count(game)==0,"flying fish intercepts without leaving a live pin")
	shots.pop_back()
	await _frames(15)
	for i in 3:
		await _aim(arm.to_global(Vector3(-1.17,.04,-.97)))
		var hp: float = duel.hp
		game._strike()
		_require(is_equal_approx(hp-duel.hp,7.25*(1.+.1*i)) and duel.marks.latest=="左钳","rematch direct damage follows the embedded claw")
		await _frames(13)
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://.checks/marks.png")
	var after: float = duel.hp
	await _frames(235)
	_require(is_equal_approx(after-duel.hp,3.6) and duel.marks.parts.is_empty(),"three fixed ticks and four second expiry")
	_require(game.volley.count(game)==0,"expired pins cannot be detonated")
	for i in 2:
		await _aim(arm.to_global(Vector3(-1.17,.04,-.97)))
		game._strike()
		await _frames(14)
	after = duel.hp
	_require(game.volley.count(game)==2 and game.sidearm.crosshair.tide_charged,"two live pins illuminate the crosshair")
	await _key(KEY_Z)
	_require(game.tide_ready>7. and is_equal_approx(after-duel.hp,6.) and duel.marks.parts.is_empty() and game.volley.count(game)==0,"Z detonates both pins once and clears counters")
	if DisplayServer.get_name()!="headless":
		await _frames(3)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://.checks/tide_focus.png")
		await _frames(11)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://.checks/tide_burst.png")
	else:
		await _frames(20)
	for i in 3:
		await _aim(arm.to_global(Vector3(-1.17,.04,-.97)))
		game._strike()
		await _frames(14)
	_require(game.sidearm.mag==2 and duel.marks.parts["左钳"].level==3,"three new shots rebuild the counter during cooldown")
	duel._next(duel.Phase.TRACK,6.,"逼近")
	duel.hp = duel.VITALITY[1]*.5+.5
	await _frames(62)
	_require((duel.combat.pending or duel.combat.half) and is_equal_approx(duel.hp,duel.VITALITY[1]*.5-.7),"fixed damage bypasses armor and triggers half health")
	var before: int = game.data.points
	duel.hp = 1.
	await _frames(80)
	_require(duel.phase==duel.Phase.DEFEATED and game.data.points==before+30 and duel.marks.parts.is_empty(),"damage over time grants one victory and clears marks")
	await _frames(70)
	_require(game.data.points==before+30 and game.state.path=="","no repeat award or save binding")
	scene.queue_free()
	await _frames(6)
	print("CLAW-MARKS-CHECK ", "FAIL" if bad else "PASS")
	quit(1 if bad else 0)

