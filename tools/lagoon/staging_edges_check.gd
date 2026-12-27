extends "res://tools/lagoon/island_check.gd"
## Boundary fixtures only. The full route still goes through island_check.gd.
const Flow := preload("res://assets/岛屿/lagoon_island/island_flow.gd")

func _run() -> void:
	scene = load("res://assets/岛屿/lagoon_island/main.tscn").instantiate()
	scene.set_meta("forage_check",true)
	scene.set_meta("demo_check",true)
	scene.set_meta("staging",true)
	root.add_child(scene)
	game = scene.campaign
	ledger = game.data
	await _frames(12)
	await _drops()
	await _water()
	await _deaths()
	scene.queue_free()
	await _frames(6)
	print("STAGING-EDGES-CHECK ", "FAIL" if bad else "PASS")
	quit(1 if bad else 0)

func _drops() -> void:
	var spot := Vector3(41.85,2.1,-4.94)
	spot.y = game.floor_at(spot)
	game.body.position = spot+Vector3(0,0,2.1)
	await _frames(12)
	var fox = game.fauna._sites[0]
	fox.root.position = spot
	fox.carried_item = Items.Id.RABBIT
	game.bag.slots.assign([Items.Id.ROD,Items.Id.RABBIT,Items.Id.SCALLOP_SHELL,Items.Id.BERRY])
	await _slot(2)
	await _aim(spot+Vector3.LEFT*1.1)
	await _key(KEY_Q)
	await _frames(4)
	_require(game.bag.slots.count(0)==1 and game.bag.drops.size()==1,"Q frees one slot")
	var old = game.bag.drops[0]
	fox.root.position = spot
	game.fauna.damage(0,100,1)
	await _frames(60)
	var meat = game.bag.drops[1]
	var prey = game.bag.drops[2]
	await _aim(meat.node.position+Vector3.UP*.15)
	await _key(KEY_E)
	_require(game.bag.slots.count(Items.Id.FOX_MEAT)==1 and game.bag.drops.has(prey) and game.bag.drops.has(old),"meat first preserves prey and discarded shell")
	_require(game.data.rabbits==0,"fox loot gives no quest credit")
	game.bag.slots[1] = 0
	game.bag.slots[2] = 0
	await _aim(prey.node.position+Vector3.UP*.15)
	await _key(KEY_E)
	_require(game.bag.drops.size()==1 and game.bag.slots.count(0)==1,"two free slots still take one")
	var next = game.bag.spawn(Items.Id.SQUIRREL,old.node.position)
	_require(next.node.position.distance_to(old.node.position)>=.52,"stacked drops settle apart")
	await _aim(next.node.position+Vector3.UP*.15)
	_require(game.focus.current==next.node,"aim selects separated item")
	await _key(KEY_B)
	await _frames(2)
	_require(game.focus.current==null and game.focus.saved.is_empty(),"bag clears white rim")
	await _key(KEY_B)
	await _frames(3)
	_require(game.focus.current==next.node,"white rim returns to same item")
	game.bag.pick(next)
	game.focus.use()
	_require(game.bag.drops==[old],"stale selection never grabs another item")

func _cross(downstream: bool) -> int:
	var n := 15.7 if downstream else 12.85
	var feet := Vector3(Flow.mid(n),1.7,-n)
	feet.y = game.floor_at(feet)+.04
	game.body.position = feet
	game.body.velocity = Vector3.ZERO
	game.cam.rotation = Vector3.ZERO
	var input := "move_back" if downstream else "move_forward"
	Input.action_press(input)
	var frames := 0
	while absf(game.body.position.z-feet.z)<2.85 and frames<150:
		await physics_frame
		frames += 1
	Input.action_release(input)
	return frames

func _water() -> void:
	var flow = scene.flow
	var down := await _cross(true)
	var up := await _cross(false)
	print("WADING 2.85m downstream=",down," upstream=",up," frames")
	_require(down<up and up<150,"current affects player travel")
	var baseline := Flow.Field.new(18,80,.2,true)
	var altered := Flow.Field.new(18,80,.2,true)
	for j in range(40,43):
		for i in range(9,12):
			var k := j*altered.w+i
			altered.bed[k] = 0.
			altered.base[k] = Vector2.ZERO
			altered.cells[k] = Vector4.ZERO
			altered.indices.erase(k)
	for n in 36:
		baseline.step(.4)
		altered.step(.4)
	var sample_a := baseline.sample(0.,8.6)
	var sample_b := altered.sample(0.,8.6)
	print("OBSTACLE downstream ",sample_a," -> ",sample_b)
	_require(absf(sample_a.z-sample_b.z)>.01,"bed obstruction changes downstream speed")
	for clock in [246.,250.,254.,258.,262.]:
		scene.trails.time = clock
		await _frames(6)
		print("DRIFT t=",clock," pos=",scene.voyage.branch.position)
	_require(scene.voyage.branch.position.z>-10.,"branch reaches outlet")

func _deaths() -> void:
	game.travel(0)
	await _frames(6)
	game.data.key = game.State.Key.HELD
	game.body.position = game.HUT
	game._upgrade()
	await _frames(219)
	_require(game.cut<3.5 and game.state.level()==0,"occupied foundation delays release")
	game.travel(0)
	game.life.health = 1.
	game.fauna.poison = .8
	game.fauna.poison_beat = .01
	await _frames(4)
	_require(game.revival>3.8 and game.fauna.poison==0.,"poison triggers one death during hoist")
	await _frames(240)
	_require(game.state.level()==1 and game.data.deaths==1 and game.life.health==100.,"one landing and one respawn")
	game.body.position = Vector3(10.,-1.86,62.)
	game.body.velocity = Vector3.ZERO
	game.life.health = .1
	game.breath = 0.
	await _frames(5)
	_require(game.revival>3.8 and not game.body.first_person,"drowning hands off to third person")
	await _frames(240)
	_require(game.ragdoll==null and game.data.deaths==2,"water death cleaned")
	game.data.boat = true
	game.travel(2)
	await _key(KEY_E)
	await _frames(8)
	_require(game.skiff.mode==1,"on deck")
	game.damage(200.)
	await _frames(92)
	_require(game.revival>2. and game.ragdoll.aim.distance_to(game.skiff.boat.position)<4.,"deck death stays by boat")
	await _frames(151)
	_require(game.data.deaths==3 and game.skiff.mode==0 and game.ragdoll==null and game.body.position.distance_to(game.HOME)<.5,"safe recovery from deck")
