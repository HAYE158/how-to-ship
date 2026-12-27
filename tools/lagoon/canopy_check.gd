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
	_probe_caps()
	var path := [
		"Mushroom1","Mushroom2","Mushroom3","Mushroom4","Mushroom5",
		Vector3(28.3,9.12,-28.7),Vector3(27.77,9.12,-27.82),
		Vector3(25.86,9.65,-23.72),Vector3(25.31,10.77,-22.51),"Mushroom6",
		Vector3(21.37,12.27,-28.91),Vector3(21.37,12.27,-30.27),
	]
	for waypoint in path:
		if bad:
			break
		if waypoint is String:
			var cap: StaticBody3D = run.camp.get_node(waypoint)
			await _jump(cap.global_position+Vector3.UP*.104,cap)
		else:
			await _jump(waypoint)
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
	if not bad:
		await _head_bump(run.camp.get_node("Mushroom6"))
	print("CANOPY-CHECK ", "FAIL" if bad else "PASS")
	quit(1 if bad else 0)


func _head_bump(cap: StaticBody3D) -> void:
	# Start mid-jump in the open space under the last cap.
	body.global_position = cap.global_position-Vector3.UP*2.35
	body.velocity = Vector3.UP*6.
	var bumped := false
	var peak := body.global_position.y
	for i in 18:
		await physics_frame
		scene._step(body,Vector3.ZERO,1./60.,false)
		peak = maxf(peak,body.global_position.y)
		if body.is_on_ceiling() and body.get_last_slide_collision().get_collider()==cap:
			bumped = true
	_expect(bumped and peak<cap.global_position.y-1.5 and body.global_position.y<peak-.05,"cap stops ascent then player drops")


func _blocked(at: Vector3, motion: Vector3, shelf: StaticBody3D) -> bool:
	var from := body.global_transform
	from.origin = at
	var hit := KinematicCollision3D.new()
	if not body.test_move(from,motion,hit):
		return false
	if hit.get_collider()!=shelf:
		print("Blocked at ",at," by ",hit.get_collider())
	return hit.get_collider()==shelf


func _probe_caps() -> void:
	var count := 0
	for shelf in run.camp.get_children():
		if not shelf is StaticBody3D or not shelf.name.begins_with("Mushroom"):
			continue
		count += 1
		var p: Vector3 = shelf.global_position
		var trunk := Vector3(21.37,0,-28.91) if shelf.name=="Mushroom6" else Vector3(28.3,0,-28.7)
		var out := (p-trunk).slide(Vector3.UP).normalized()
		_expect(_blocked(p+Vector3.UP*.4,Vector3.DOWN*.6,shelf),"cap top "+shelf.name)
		_expect(not _blocked(p+out*1.32+Vector3.UP*.35,Vector3.DOWN*.70,shelf),"clear beyond rim "+shelf.name)
		_expect(_blocked(p+out*.68+Vector3.UP*.35,Vector3.DOWN*.70,shelf),"cap rim "+shelf.name)
		_expect(_blocked(p+out*1.48-Vector3.UP*.9,-out*.9+Vector3.UP*.65,shelf),"cap diagonal "+shelf.name)
		_expect(_blocked(p+out*1.48-Vector3.UP*.9,-out*.9,shelf),"cap side "+shelf.name)
		_expect(_blocked(p+out*.42-Vector3.UP*2.09,Vector3.UP*.85,shelf),"cap underside "+shelf.name)
	_expect(count==6,"six solid caps")


func _jump(target: Vector3, cap: StaticBody3D = null) -> void:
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
	var landed: bool = run.camp.on_crown
	if cap:
		landed = body.is_on_floor() and not run.camp.on_crown and _blocked(body.position+Vector3.UP*.05,Vector3.DOWN*.1,cap)
	bad = bad or absf(body.position.y-target.y)>.22 or not landed
