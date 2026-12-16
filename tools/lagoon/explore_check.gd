extends "res://tools/lagoon/forage_check.gd"
## Run controls and traverse the three actual collision routes outside the FPS test.
var trails
var body: CharacterBody3D


func _enter(key: Key) -> void:
	await _key(key)
	body = scene.walker
	for i in 30:
		await physics_frame
		scene._step(body,Vector3.ZERO,1./60.,false)
	_expect(body.is_on_floor(),"spawn "+str(body.position))


func _walk(route: Array, label: String) -> void:
	for goal: Vector2 in route:
		var arrived := false
		for i in 279:
			await physics_frame
			var offset := goal-Vector2(body.position.x,body.position.z)
			var v := Vector3(offset.x,0,offset.y).limit_length()
			scene._step(body,v*4.,1./60.,false)
			scene.camera.position = body.position+Vector3.UP*1.62
			if offset.length()<.24:
				arrived = true
				break
			scene.camera.look_at(scene.camera.position+v)
		if not arrived:
			_expect(false,label+" blocked at "+str(body.position)+" -> "+str(goal))
			return
	_expect(true,label+" "+str(body.position))


func _look(pos: Vector3) -> void:
	scene.camera.position = body.position+Vector3.UP*1.62
	scene.camera.look_at(pos)
	for i in 4:
		await physics_frame


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	scene = load("res://assets/岛屿/lagoon_island/main.tscn").instantiate()
	scene.set_meta("forage_check",true)
	root.add_child(scene)
	scene.set_physics_process(false)
	state = scene.ecology
	trails = scene.trails
	await process_frame
	await _enter(KEY_U)
	await _look(Vector3(-118.3,.64,1.))
	_expect(trails.tide>.94 and not trails.shell.available,"high water")
	await _picture("high")
	body.position = Vector3(-99,7.7,4.7)
	trails.time = 21.
	await _walk([Vector2(-105,5),Vector2(-112,4),Vector2(-115,2.7),Vector2(-121,2.4),
		Vector2(-124,1),Vector2(-125,-4),Vector2(-124,-9),Vector2(-123.67,-10.42)],"A low shelf")
	await _look(trails.SHELL)
	_expect(trails.shell.available and state.target==trails.shell,"opal exposed")
	await _picture("tidepool")
	trails.time = 55.
	await _look(trails.SHELL)
	_expect(not state.collect() and trails.shell.fruits.size()==1,"submerged opal protected")
	trails.time = 82.
	await _look(trails.SHELL)
	state.slots.fill(Items.Id.BERRY)
	await _key(KEY_E)
	_expect(trails.shell.fruits.size()==1 and not state.slots.has(0),"full bar keeps opal")
	state.slots.fill(0)
	await _key(KEY_E)
	_expect(state.slots[0]==Items.Id.TIDE_OPAL,"opal pickup")
	await _bite()
	_expect(state.eating<0.,"opal not edible")
	trails.time = 110.
	await _walk([Vector2(-124,-13.4),Vector2(-124,-15.9),Vector2(-114,-16),Vector2(-108,-16),
		Vector2(-100,-16),Vector2(-96,-16)],"A high return")
	_expect(trails.shell.fruits.is_empty(),"no duplicate across tides")
	await _look(body.position+Vector3(2,.6,-2))
	await _key(KEY_Q)
	_expect(state.slots[0]==0 and state.sites[-1].loose,"opal placed")
	await _key(KEY_E)
	_expect(state.slots[0]==Items.Id.TIDE_OPAL and not state.sites[-1].loose,"opal recovered")
	await _enter(KEY_I)
	await _key(KEY_1)
	await _look(Vector3(-29.8,10.7,-36.2))
	trails.pulse = 3.61
	for i in 18:
		await physics_frame
	_expect(trails.sound[0].playing and trails.rings[0].get_shader_parameter("age")<.4,"audio and wave")
	await _picture("echo")
	_expect(not trails.opened and trails.gate.collision_layer!=0,"shortcut starts locked")
	await _walk([Vector2(-26,-34.6),Vector2(-29.6,-37.6),Vector2(-29.4,-40),
		Vector2(-29.2,-43),Vector2(-29.74,-45.4)],"B passage")
	await _look(Vector3(-30.22,12.73,-47))
	await _picture("briar")
	await _walk([Vector2(-30.47,-48),Vector2(-30.6,-52),Vector2(-29.34,-55.48)],"B ridge")
	_expect(trails.opened and trails.gate.collision_layer==0,"vines opened")
	await _look(Vector3(-12.6,10.,-58.7))
	await _picture("ridge")
	await _walk([Vector2(-30.6,-52),Vector2(-30.47,-48),Vector2(-29.5,-44),
		Vector2(-29.45,-40),Vector2(-30.4,-37.4)],"B return")
	await _enter(KEY_Y)
	await _look(trails.guide.home+Vector3.UP*.3)
	for i in 120:
		await physics_frame
	_expect(trails.guide.who.visible and trails.carried.visible and trails.distance>1.,"C guide carries fruit")
	await _look(trails.guide.who.position+Vector3.UP*.36)
	await _picture("guide")
	var length: float = trails.track.get_baked_length()
	_expect(length>13. and length<16.,"guide track "+str(length))
	for i in 376:
		await physics_frame
	_expect(not trails.guide.who.visible and trails.rest>0.,"guide reached cache")
	await _walk([Vector2(65.46,32.4),Vector2(69.6,33.54),Vector2(73.2,33.69),
		Vector2(75.58,33.75),Vector2(76.78,32.97)],"C peel path")
	await _look(trails.HOLLOW)
	_expect(state.target==trails.cache,"hollow target")
	await _picture("hollow")
	var old_item: int = trails.cache.item
	await _key(KEY_E)
	_expect(state.slots[1]==old_item and trails.cache.fruits.is_empty(),"C one portion")
	await _key(KEY_R)
	await _enter(KEY_Y)
	_expect(trails.cache.fruits.is_empty(),"same-day persistence")
	trails.time = (trails.day+1)*trails.DAY
	for i in 5:
		await physics_frame
	_expect(trails.cache.fruits.size()==1 and trails.cache.item!=old_item and trails.shell.fruits.size()==1,"next day replacement")
	_expect(trails.opened and trails.gate.collision_layer==0,"shortcut remains unlocked")
	for i in 144:
		await physics_frame
	body.position = trails.guide.who.position+Vector3(0,0,1.)
	for i in 6:
		await physics_frame
	_expect(trails.retreat and not trails.carried.visible,"close pursuit startles guide")
	print("EXPLORE-CHECK ","FAIL" if bad else "PASS")
	quit(1 if bad else 0)
