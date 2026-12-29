extends "res://tools/lagoon/island_check.gd"
## Campaign path, including the actual rod, deck, live catch, pickup and return trip.
## Start with a licensed canoe. After dusk only steering and player inputs advance the run.
const Rowing := preload("res://tools/lagoon/rowing_inputs.gd")
const Route := preload("res://tools/lagoon/voyage_check.gd")


func _run() -> void:
	await _boot()
	await _key(KEY_E)
	ledger.key = game.state.Key.USED
	game.state.crab_won = true
	ledger.rod = true
	var skiff = game.skiff
	var water = game.angling
	var clock = game.map.trails
	await _key(KEY_F3)
	for i in 3:
		await _key(KEY_T)
	await _key(KEY_E)
	await _key(KEY_E)
	_require(skiff.night and skiff.mode==2,"dusk departure")
	_require(skiff.fish[0].visible and not skiff.found and skiff.motes.multimesh.instance_count>skiff.REEF_DOTS,"visible school and route before discovery")
	var departure: float = clock.time
	_require(await Rowing.steer(self,skiff,Route.MOUTH+Route.REEF.slice(0,1)),"night crossing to mouth")
	_require(game.duel.kind==2,"automatic offshore encounter at night")
	await _key(KEY_ESCAPE)
	await _show("reef_route")
	_require(await Rowing.steer(self,skiff,Route.REEF.slice(1,4)),"night crossing")
	await _show("reef_wake")
	_require(await Rowing.steer(self,skiff,[Route.REEF.back()]),"slow approach")
	await _key(KEY_E)
	await _frames(8)
	print("REEF arrival=", clock.time, " elapsed=", clock.time-departure, " night=", skiff.night, " school=", skiff.found)
	_require(skiff.found and skiff.night and skiff.mode==1,"school before dawn")
	_require(skiff.motes.visible and clock.sea.get_shader_parameter("moon_school")==1.0,"luminous reef before catch")
	await _slot(game.bag.slots.find(Items.Id.ROD))
	await _aim(skiff.boat.position-skiff.boat.basis.z*6.)
	await _bite()
	for i in 220:
		if water.phase==water.Phase.BITE or game.duel.kind>=0:
			break
		await physics_frame
	_require(water.moon and water.deep and water.phase==water.Phase.BITE and water.catch_id==Items.Id.MOONFIN,"night bite takes priority over deep event")
	await _show("reef_float")
	await _bite()
	await _frames(45)
	_require(water.creatures.size()==1 and not game.bag.slots.has(Items.Id.MOONFIN),"one live catch on deck")
	_require(not skiff.found and not skiff.motes.visible and clock.sea.get_shader_parameter("moon_school")==0.0,"school disperses before pickup")
	if water.creatures.is_empty():
		return
	var fish = water.creatures[0]
	await _key(KEY_1)
	await _aim(fish.node.position+Vector3.UP*.24)
	await _key(KEY_E)
	_require(skiff.mode==1 and fish.hp>0 and not game.bag.slots.has(Items.Id.MOONFIN),"cannot pocket a live moonfin")
	for i in 3: # 18 HP, 8 per punch
		await _aim(fish.node.position+Vector3.UP*.24)
		await _bite()
		await _frames(25)
		print("REEF punch ",i," hp=",fish.hp," distance=",game.body.position.distance_to(fish.node.position))
	_require(fish.hp==0,"moonfin ready to pick up")
	await _aim(fish.node.position+Vector3.UP*.24)
	await _key(KEY_E)
	print("REEF landed=",clock.time," day=",skiff.caught_day," inventory=",game.bag.slots)
	_require(skiff.caught_day==clock.day and skiff.night and game.bag.slots.count(Items.Id.MOONFIN)==1 and water.creatures.is_empty(),"one pickup before dawn")
	await _show("reef_landed")
	await _slot(game.bag.slots.find(Items.Id.MOONFIN))
	await _aim(skiff.boat.to_global(Vector3(0.,1.,-3.)))
	await _key(KEY_Q)
	_require(game.bag.drops.size()==1 and game.bag.drops[0].has("deck"),"moonfin placed on deck")
	await _aim(skiff.boat.position+Vector3.UP*8.)
	await _key(KEY_E)
	Input.action_press("sprint")
	var back := await Rowing.steer(self,skiff,[Vector2(-55,90),Vector2(-26,85),Vector2(-1,73),Vector2(16,59),
		Vector2(19.55,47),Vector2(19.55,38),Vector2(23,29),Vector2(32.9,18.75)],true)
	Input.action_release("sprint")
	_require(back,"return through inlet")
	if not game.bag.drops.is_empty():
		var cargo: Dictionary = game.bag.drops[0]
		_require(skiff.boat.to_local(cargo.node.position).distance_to(cargo.deck)<.12,"moonfin follows the canoe home")
		await _key(KEY_E)
		await _frames(24)
		await _aim(cargo.node.position+Vector3.UP*.15)
		print("DECK pickup ",game.prompt," cargo=",cargo.node.position," player=",game.body.position)
		await _show("reef_cargo")
		await _key(KEY_E)
		_require(game.bag.drops.is_empty(),"pick up transported moonfin")
	await _shift_q()
	await _frames(10)
	_require(skiff.mode==0 and game.body.position.distance_to(skiff.PIER)<2. and game.bag.slots.count(Items.Id.MOONFIN)==1,"disembark with one moonfin")
	await _show("reef_home")
	await _boot(true)
	_require(game.bag.slots.count(Items.Id.MOONFIN)==1 and game.skiff.caught_day==game.map.trails.day and game.skiff.night,"moonfin and nightly limit survive reload")
	_require(game.map.trails.sea.get_shader_parameter("moon_school")==0.0,"school remains absent after reload")
	print("REEF-CHECK ", "FAIL" if bad else "PASS")
	quit(1 if bad else 0)
