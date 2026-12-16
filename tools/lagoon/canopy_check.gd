extends "res://tools/lagoon/forage_check.gd"
## Walk and jump on the same capsule and collisions as the game. --fresh bypasses saves.
var run
var body: CharacterBody3D


func _run() -> void:
	if not OS.get_cmdline_user_args().has("--fresh"):
		print("CANOPY-CHECK FAIL requires --fresh")
		quit(1)
		return
	scene = load("res://assets/岛屿/lagoon_island/main.tscn").instantiate()
	root.add_child(scene)
	run = scene.campaign
	scene.set_physics_process(false)
	run.travel(9)
	body = run.body
	for i in 25:
		await physics_frame
		scene._step(body,Vector3.ZERO,1./60.,false)
	for i in 5:
		var a := i*1.1
		await _jump(Vector3(28.3,3.88+1.04*i,-28.7)+Vector3(cos(a),0,sin(a))*1.34)
		if bad:
			break
	if not bad:
		for landing: Vector3 in [Vector3(28.3,9.12,-28.7),Vector3(27.77,9.12,-27.82),
				Vector3(25.86,9.65,-23.72),Vector3(25.31,10.77,-22.51),Vector3(23.52,10.81,-27.32),
				Vector3(21.37,12.27,-28.91),Vector3(21.37,12.27,-30.27)]:
			await _jump(landing)
			if bad:
				break
		if not bad and DisplayServer.get_name()!="headless":
			scene.camera.position = body.position+Vector3.UP*1.62
			scene.camera.look_at(Vector3(29,7,-18))
			for i in 12:
				await process_frame
			await _picture("demo_canopy")
	if not bad:
		for i in 155:
			await physics_frame
			scene._step(body,Vector3.FORWARD*5.8 if i<70 else Vector3.ZERO,1./60.,false)
			if body.is_on_floor() and not run.camp.on_crown:
				break
		print("GROUND ",body.position)
		bad = not body.is_on_floor() or run.camp.on_crown
	print("CANOPY-CHECK ", "FAIL" if bad else "PASS")
	quit(1 if bad else 0)


func _jump(target: Vector3) -> void:
	for frame in 72:
		await physics_frame
		var dir: Vector3 = (target-body.position).slide(Vector3.UP)
		var speed := minf(7.75,sqrt(40.*dir.length()))
		scene._step(body,dir.normalized()*speed,1./60.,frame==0)
		if frame>10 and (run.camp.on_crown or body.is_on_floor()):
			for j in 15:
				await physics_frame
				scene._step(body,Vector3.ZERO,1./60.,false)
			break
	print("LAND ",body.position," target ",target)
	bad = bad or absf(body.position.y-target.y)>.22 or not run.camp.on_crown
