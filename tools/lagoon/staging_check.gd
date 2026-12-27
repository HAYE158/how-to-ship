extends "res://tools/lagoon/island_check.gd"
## Fixed conditions for visual comparisons, deliberately separate from the input-driven run.
var prefix := "after_"

func photo(label: String, eye: Vector3, at: Vector3) -> void:
	game.body.position = eye-Vector3.UP*1.62
	game.cam.position = eye
	game.cam.look_at(at)
	await _frames(4)
	if DisplayServer.get_name()!="headless":
		await _picture(prefix+label)

func _run() -> void:
	scene = load("res://assets/岛屿/lagoon_island/main.tscn").instantiate()
	scene.set_meta("forage_check",true)
	scene.set_meta("demo_check",true)
	scene.set_meta("staging",true)
	root.add_child(scene)
	game = scene.campaign
	ledger = game.data
	await _frames(10)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	_require(scene.get_node("Island").has_node("SpringVent_Body"),"sculpted source collider")
	var stream = scene.flow
	var point := Vector3(stream.mid(14.),0.,-14.)
	var along: Vector3 = stream.current(point)
	var dry: float = stream.surface(point)
	var side: Vector3 = stream.current(Vector3(stream.mid(15.2)+.17,0.,-15.2))
	print("FLOW dry ",dry," along ",along," stone ",side)
	_require(along.z>0. and absf(side.x)>.001,"downhill flow and deflection")
	var near: float = stream.stream.sample(0.,8.4).x
	stream.stream.splash(0.,8.4,.19)
	_require(stream.stream.sample(0.,8.4).x<near,"foot depression")
	game.data.pole = true
	game.camp.refresh()
	game.lodge.show()
	await photo("camp",Vector3(30.72,3.12,-5.8),game.HUT+Vector3.UP*1.9)
	await photo("outlet",Vector3(14.32,2.41,-6.2),Vector3(15.66,.86,-12.1))
	await _frames(65)
	await photo("source",Vector3(16.49,3.69,-17.15),Vector3(16.92,2.02,-20.96))
	await _frames(44)
	scene.trails.time = 275.
	await _frames(24)
	print("FLOW rain ",stream.surface(point)," wet current ",stream.current(point))
	_require(stream.surface(point)>dry+.04 and stream.current(point).z>along.z,"rain changes depth and drift")
	scene.trails.time = 2.
	await photo("falls",Vector3(-30.4,3.39,15.6),Vector3(-30.4,4.89,2.3))
	await _frames(69)
	scene.trails.time = 650.
	await photo("night_falls",Vector3(-30.4,3.39,15.6),Vector3(-30.4,4.89,2.3))
	await _frames(60)
	scene.trails.time = 2.
	var fox = game.fauna._sites[0]
	var spot := Vector3(41.85,2.1,-4.94)
	spot.y = game.floor_at(spot)
	fox.root.position = spot
	fox.carried_item = Items.Id.RABBIT
	fox.animator.set_carried_rabbit(true)
	fox.root.rotation.y = PI*.57
	game.body.position = spot+Vector3(0,.1,2.05)
	game.cam.position = game.body.position+Vector3.UP*1.62
	game.cam.look_at(spot+Vector3.UP*.35)
	game.bag.slots.assign([Items.Id.ROD,Items.Id.RABBIT,0,Items.Id.SCALLOP_SHELL])
	fox.root.show()
	fox.model.show()
	game.fauna.damage(0,100,1)
	await photo("fox",spot+Vector3(0,1.64,2.05),spot+Vector3.UP*.21)
	await _frames(23)
	await _show("fox_down")
	await _frames(40)
	_require(game.bag.drops.size()==2,"fox split")
	var meat = game.bag.drops[0]
	var prey = game.bag.drops[1]
	for obj in [meat,prey]:
		await _aim(obj.node.position+Vector3.UP*.15)
		_require(game.focus.current==obj.node and not game.focus.saved.is_empty(),"matching outline "+str(obj.item))
		await _show("focus_"+str(obj.item))
		await _frames(21)
	await _key(KEY_E)
	_require(game.bag.slots.count(Items.Id.RABBIT)==2 and game.bag.drops.size()==1 and game.bag.drops[0].item==Items.Id.FOX_MEAT,"one empty slot, prey first")
	game.bag.sync()
	var save = game.State.new()
	save.load_save(game.state.path)
	_require(save.inventory.dropped.size()==1 and int(save.inventory.dropped[0][0])==Items.Id.FOX_MEAT,"save retains only unclaimed meat")
	game.bag.overflow = Items.Id.BERRY
	await _aim(meat.node.position+Vector3.UP*.15)
	await _key(KEY_E)
	_require(game.bag.drops.size()==1,"full with overflow leaves item")
	game.bag.overflow = 0
	game.bag.slots[2] = 0
	await _key(KEY_E)
	await _frames(4)
	_require(game.bag.slots.count(Items.Id.FOX_MEAT)==1 and game.bag.drops.is_empty(),"remaining meat once")
	game.bag.slots[1] = 0
	game.bag.slots[2] = 0
	game.life.equip(-1)
	var rabbit = game.fauna._sites[1]
	await _aim(spot+Vector3.UP*.25)
	game.fauna._spawn_site(rabbit,game.fauna.now_ms)
	rabbit.root.position = spot
	rabbit.model.show()
	rabbit.root.show()
	game.fauna.damage(1,100,1)
	await _frames(10)
	await _show("rabbit_flight")
	await _frames(26)
	print("RABBIT ",spot," -> ",rabbit.root.position," token ",rabbit.token," health ",rabbit.health)
	_require(rabbit.token>0 and rabbit.root.position.distance_to(spot)>.35,"small animal landed away from impact")
	await _aim(rabbit.root.position+Vector3.UP*.2)
	await _frames(20)
	await _show("rabbit_down")
	game.lodge.hide()
	game.travel(0)
	await _frames(10)
	game.data.key = game.State.Key.HELD
	game._upgrade()
	await photo("approach",Vector3(33.18,3.33,-5.27),game.HUT+Vector3.UP*11.)
	await _frames(184)
	await _show("high_lift")
	_require(game.lodge.position.y-game.HUT.y>=10.,"high hover")
	await _frames(35)
	for n in 74:
		game.cam.look_at(game.HUT+Vector3.UP*lerpf(11.,1.85,smoothstep(0.,73.,n)))
		await physics_frame
	await _frames(26)
	await _show("impact")
	_require(game.state.level()==1 and game.effects.clouds.size()>30,"impact and dust")
	await _frames(30)
	await _show("dust")
	await _frames(118)
	_require(game.effects.clouds.is_empty() and game.cut<0.,"dust and rotor collected")
	for which in 3:
		game.data.key = game.State.Key.NONE if which==0 else game.State.Key.USED
		game.travel([3,4,2][which])
		if which==1:
			game.tides._trigger(game.tides.LAKE,game.Duel.BEACH,true)
			await _frames(65)
		elif which==2:
			game.skiff.mode=1
			game._begin(2)
		await _frames(8)
		if game.duel.kind<0:
			game._begin(which)
		var fight = game.duel
		var actor: Node3D = fight.actor
		fight.phase = fight.Phase.OPEN
		fight.span = 3.
		fight.clock = 0.
		fight.hp = 1.
		if which!=2:
			game.body.position = actor.position+Vector3.BACK*(3.62 if which==0 else 6.8)
			game.cam.position = game.body.position+Vector3.UP*1.62
		await _frames(2)
		await _aim(actor.position+Vector3.UP)
		await _frames(18)
		fight.hit()
		_require(fight.hp==0. and fight.phase==fight.Phase.DEFEATED,"defeated "+str(which))
		await _frames(27)
		await _show("rise_"+str(which))
		await _frames(19)
		await _show("burst_"+str(which))
		await _frames(49)
		_require(game.duel.kind<0,"cleanup "+str(which))
	game.travel(0)
	await _frames(18)
	for i in 2:
		if i:
			game.body.position = Vector3(.5,-.65,12.)
			game.controls.third = true
			await _frames(3)
		var frame := Engine.get_physics_frames()
		game.die(Vector3.ZERO if i else Vector3(-.5,0.,-.75))
		game.die()
		await _frames(34)
		await _show("rag_hit"+str(i))
		await _frames(70)
		await _show("rag_down"+str(i))
		var chest: Vector3 = game.ragdoll.links[3].position
		print("RAGDOLL chest ",chest)
		_require(chest.is_finite() and chest.distance_to(game.body.position)<8.,"limited body motion")
		while game.revival>0. and Engine.get_physics_frames()-frame<244:
			await physics_frame
		var steps := Engine.get_physics_frames()-frame
		print("REVIVAL physics frames ",steps)
		_require(absi(steps-240)<=1 and game.life.health==100. and game.body.position.distance_to(game.HOME)<.5 and game.ragdoll==null and game.data.deaths==i+1,"4 seconds, one respawn")
		await _frames(8)
		_require(game.body.first_person==(i==0),"camera restored")
	scene.queue_free()
	await _frames(9)
	print("STAGING-CHECK ", "FAIL" if bad else "PASS")
	quit(1 if bad else 0)
