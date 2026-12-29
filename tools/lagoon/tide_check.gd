extends "res://tools/lagoon/island_check.gd"

func _run() -> void:
	await _boot()
	var inventory := ResourceLoader.get_dependencies("res://assets/水/测试场地.tscn")
	for id in [Items.Id.FIELD_KNIFE,Items.Id.WOODEN_STICK,Items.Id.BASEBALL_BAT,Items.Id.PISTOL]:
		var preset := Items.scene_for(id).resource_path
		_require(str(inventory).contains(preset),"shared visual preset "+str(id))
	_require(str(inventory).contains(game.skiff.boat.scene_file_path) and not game.skiff.boat.freeze,"shared canoe")
	var tide = game.tides
	var a = game.angling
	var place = game.map.trails
	await _key(KEY_E)
	await _go(2)
	await _slot(0)
	await _aim(Vector3(29.,0.,9.2))
	await _bite()
	await _frames(155)
	_require(a.phase==a.Phase.BITE and not a.deep,"inner water bite")
	await _show("lake")
	await _bite()
	await _frames(46)
	var live = a.creatures.front()
	await _aim(live.node.position+Vector3.UP*.18)
	await _key(KEY_E)
	await _go(0)
	await _slot(1)
	await _roast_held()
	await _slot(1)
	await _frames(45)
	await _show("meal")
	var hand_meshes: Array = game.body._hand_item.find_children("*", "GeometryInstance3D", true, false)
	if game.body._hand_item is GeometryInstance3D:
		hand_meshes.push_front(game.body._hand_item)
	var shadow_only := not hand_meshes.is_empty() and hand_meshes.all(func(g: GeometryInstance3D) -> bool: return g.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY)
	_require(shadow_only and game.body._view_item.visible,"one visible meal")
	var wildlife = game.fauna
	var foxes := 0
	var rabbits := 0
	for site in wildlife._sites:
		if site.item==Items.Id.FOX_MEAT:
			foxes += 1
			print("DEN ",site.home)
		elif site.item==Items.Id.RABBIT:
			rabbits += 1
	print("ECOLOGY fox=",foxes," rabbit=",rabbits," shell=",wildlife.shells," jelly=",wildlife.jellies)
	_require(foxes>=4 and rabbits>=12 and wildlife.shells>=24 and wildlife.jellies>=8,"four habitats and tide line")
	var fox = wildlife._sites[0]
	game.body.position = fox.home+Vector3(0,.42,4)
	await _frames(44)
	await _aim(fox.root.position+Vector3.UP*.39)
	await _show("fox")
	var jelly: Dictionary = wildlife.marine[1]
	await _slot(2)
	game.body.position = jelly.home+Vector3(0,.41,2.)
	await _frames(20)
	await _aim(jelly.node.position+Vector3.UP*.16)
	await _show("jelly")
	var health: float = game.life.health
	var start: Vector3 = jelly.node.position
	game.body.position = start+Vector3.UP*.04
	await _frames(4)
	_require(wildlife.poison>4.6 and wildlife.stun>.6,"jelly contact")
	await _frames(21)
	await _show("stun")
	await _frames(43)
	_require(wildlife.stun<=0. and game.life.health<health and game.body.position.distance_to(start)>.43,"slide and poison")
	await _aim(jelly.node.position+Vector3.UP*.14)
	await _key(KEY_E)
	_require(not jelly.node.visible and game.bag.slots.has(Items.Id.JELLYFISH),"take jelly")
	await _slot(0)
	game.body.position = Vector3(-23.6,10.89,-28.)
	await _frames(36)
	await _aim(Vector3(-30.4,10.03,-28.))
	await _bite()
	await _frames(156)
	print("CAVE body=",game.body.position," pos=",a.pos," water=",a.surface_y," phase=",a.phase)
	_require(a.surface_y>9.9 and a.phase==a.Phase.BITE and not a.deep,"grotto bite")
	await _show("grotto_cast")
	await _key(KEY_ESCAPE)
	await _go(4)
	await _aim(tide.LAKE+Vector3.UP*1.35)
	place.time = 650.
	await _frames(206)
	_require(tide.stage==tide.Stage.WARNING and tide.scatter>.3 and tide.shake>.0,"first night bubbles, retreat and shake")
	await _show("bubbles")
	await _frames(124)
	await _show("eruption")
	for i in 540:
		if tide.stage==tide.Stage.ROAM: break
		await physics_frame
	_require(tide.stage==tide.Stage.ROAM and game.duel.kind<0,"neutral landfall")
	await _aim(tide.crab.position+Vector3.UP)
	await _show("patrol")
	# A rod casts and an empty hand punches for 8. Use the 10-damage melee provocation.
	_require(game.bag.receive(Items.Id.FIELD_KNIFE),"equip a patrol weapon")
	await _slot(game.bag.slots.find(Items.Id.FIELD_KNIFE))
	await _walk(tide.crab.position,2.75)
	await _aim(tide.crab.position+Vector3.UP)
	await _bite()
	await _frames(5)
	_require(game.duel.kind==1 and game.duel.hp==game.duel.VITALITY[1]-10.,"provoke")
	game.body.position = Vector3(34.,2.,-14.)
	game.duel.remaining = -1.
	await _frames(10)
	_require(game.duel.kind==1,"inside pursuit radius ignores old beach boundary and timer")
	place.time = 1201.
	await _frames(5)
	_require(game.duel.kind<0 and tide.stage==tide.Stage.RETREAT and game.body.position.distance_to(game.HOME)>4.,"daybreak in place")
	_require(tide.crab.visible and not tide.can_call(),"retreat occupies the only general")
	for i in 750:
		if tide.stage==tide.Stage.ABSENT: break
		await physics_frame
	_require(tide.stage==tide.Stage.ABSENT and not tide.crab,"despawn only after submerging")
	game.bag.bait.add(Items.Id.TIDE_SEAL)
	await _go(2)
	await _slot(0)
	await _aim(Vector3(28.5,.07,15.3))
	await _bite()
	await _frames(150)
	_require(a.phase==a.Phase.BITE and game.bag.current_bait()==Items.Id.TIDE_SEAL,"seal reserved")
	await _bite()
	await _frames(49)
	await _show("paid_breach")
	_require(tide.manual and tide.stage==tide.Stage.FIGHT and game.duel.kind==1 and tide.passage and game.bag.current_bait()==0,"seal consumed at combat start during breach")
	place.time = 1850.
	await _frames(4)
	place.time = 2401.
	await _frames(4)
	_require(game.duel.kind==1 and not tide.can_call(),"summoned fight crosses dawn")
	var before_exit: Vector3 = game.body.position
	await _key(KEY_ESCAPE)
	_require(tide.stage==tide.Stage.RETREAT and game.duel.kind<0 and not tide.can_call() and
		game.body.position.distance_to(before_exit)<.5 and not game.bag.current_bait(),"abandon in place without refund")
	for i in 900:
		if tide.can_call(): break
		await physics_frame
	_require(tide.can_call() and not tide.crab and not game.state.crab_won,"paid departure frees encounter without a win")
	var state = game.state
	state.win(1)
	_require(state.crab_won and ledger.boat and not state.crab_services(),"early victory queues smith only")
	ledger.key = 3
	state.commit()
	await _boot(true)
	_require(game.state.crab_won and ledger.boat and game.state.crab_services(),"smith after upgrade persists")
	print("TIDE-CHECK ", "FAIL" if bad else "PASS")
	quit(1 if bad else 0)
