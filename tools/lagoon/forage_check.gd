extends SceneTree
## Drive the public inputs independently of the timed tour and its screenshots.
const Items := preload("res://scripts/prototype/shore_items.gd")
const Icons := preload("res://scripts/prototype/shore_hotbar.gd")
const OUT := "res://.checks/lagoon/"
var bad := false
var scene
var state


func _initialize() -> void:
	_run.call_deferred()


func _expect(ok: bool, title: String) -> void:
	print("FORAGE ",title," ", "PASS" if ok else "FAIL")
	bad = bad or not ok


func _key(code: Key) -> void:
	for down in [true,false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.pressed = down
		Input.parse_input_event(event)
		await process_frame


func _bite() -> void:
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		Input.parse_input_event(event)
		await process_frame


func _picture(label: String) -> void:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if image.save_png(OUT+label+".png")!=OK:
		bad = true
	image.resize(960,540,Image.INTERPOLATE_LANCZOS)
	image.save_jpg(OUT+label+".jpg",.94)


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	scene = load("res://assets/岛屿/lagoon_island/main.tscn").instantiate()
	scene.set_meta("forage_check",true)
	root.add_child(scene)
	state = scene.ecology
	await process_frame
	await _key(KEY_J)
	_expect(not scene.tour and scene.camera.position.z>15.,"waterfall view")
	await _key(KEY_K)
	_expect(scene.camera.position.y>10. and scene.camera.position.y<14.,"pool view")
	await _key(KEY_L)
	_expect(scene.camera.position.x>32.,"undergrowth view")
	var squirrels := 0
	for den in state.dens:
		if not den.rabbit:
			squirrels += 1
		state._path(den)
		_expect(den.path.size()>=5,"den exit "+str(den.home))
	_expect(squirrels==10,"squirrels")
	var squirrel = state.dens[1]
	squirrel.clock = 0.
	scene.camera.position = squirrel.home+Vector3.UP*1.6+Vector3(1.1,0,3.)
	scene.camera.look_at(squirrel.home+Vector3.UP*.55)
	for i in 109:
		await physics_frame
	_expect(squirrel.who.visible and not squirrel.rabbit,"squirrel emerges")
	scene.camera.position = squirrel.who.position+(squirrel.who.position-squirrel.home)*1.88+Vector3.UP*1.1
	scene.camera.look_at(squirrel.who.position+Vector3.UP*.39)
	await _picture("squirrel")
	await _key(KEY_C)
	for i in 32:
		await physics_frame
	_expect(scene.walker.is_on_floor() and scene.walker.position.y>10.04,"cave arrival")
	await _picture("bank")
	await _key(KEY_R)
	scene.playhead = 11.4*scene.SHOT_TIME
	for i in 119:
		await physics_frame
	_expect(state.dens[0].who.visible,"rabbit emerges")
	for j in 3:
		await _key([KEY_G,KEY_P,KEY_O][j])
		for i in 45:
			await physics_frame
		if j==0:
			_expect(not state.dens[0].who.visible,"rabbit returns")
		var item: int = state.FOOD[j]
		var img: Image = Icons.ICONS[item].get_image()
		_expect(img.get_size()==Vector2i(256,256) and img.get_pixel(0,0).a<.02 and img.get_pixel(128,128).a>.93, "orthographic %d"%item)
		print("VISIT ",scene.walker.position," aim ",state.target.item if state.target!=null else -1)
		_expect(scene.walker.is_on_floor() and state.target!=null and state.target.item==item,"plant %d"%item)
		await _picture(["bush","palm","orchard"][j])
		await _key(KEY_E)
		_expect(state.slots[j]==item and state.selected==0,"collect %d"%item)
	await _key(KEY_G)
	for i in 24:
		await physics_frame
	await _picture("inventory")
	await _key(KEY_E)
	var shrub = state.sites[0]
	var before: int = shrub.fruits.size()
	await _key(KEY_E)
	_expect(before>0 and shrub.fruits.size()==before and not state.slots.has(0),"full bar preserves harvest")
	await _bite()
	await _key(KEY_2)
	_expect(state.slots[0]==Items.Id.BERRY and state.eating<0. and state.selected==1,"switch interrupts bite")
	await _key(KEY_Q)
	_expect(state.slots[1]==0 and state.sites[-1].loose,"safe drop")
	await _key(KEY_E)
	_expect(state.slots[1]==Items.Id.COCONUT and not state.sites[-1].loose,"recover dropped fruit")
	state.health = 70.
	state.hunger = 32.
	for j in 3:
		if state.selected!=j:
			await _key([KEY_1,KEY_2,KEY_3][j])
		var old: float = state.hunger
		var hp: float = state.health
		var values: Dictionary = Items.FOOD[state.FOOD[j]]
		await _bite()
		for i in 36:
			await physics_frame
		_expect(state.slots[j]==0 and absf(state.hunger-old-values.satiety)<.65 and state.health==hp+values.health,"mouth frame %d"%j)
	await _key(KEY_4)
	state.hunger = 99.
	state.health = 99.
	await _bite()
	for i in 36:
		await physics_frame
	_expect(state.hunger>99.6 and state.hunger<=100. and state.health==100.,"cap")
	for i in before:
		await _key(KEY_E)
	_expect(shrub.fruits.is_empty() and shrub.cooldown>74.,"cooldown")
	shrub.cooldown = .02
	for i in 4:
		await physics_frame
	_expect(not shrub.fruits.is_empty(),"regrow")
	await _key(KEY_R)
	_expect(not state.hud.visible and scene.tour,"clean tour")
	print("FORAGE-CHECK ", "FAIL" if bad else "PASS")
	quit(1 if bad else 0)
