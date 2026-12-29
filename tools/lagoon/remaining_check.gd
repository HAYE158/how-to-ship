extends "res://tools/lagoon/boss_moves_check.gd"


func _run() -> void:
	await _open_world()
	var arena = game.summit
	var ids := []
	for group in arena.get_children():
		ids.append(group.get_instance_id())
	_require(ids.size()==6,"six permanent outcrops at boot")
	_posts()
	game.op.apply("op_live_badger")
	await _frames(6)
	_require(d.combat.arena==arena,"fight borrows existing rocks")
	game.withdraw()
	await _frames(4)
	game.op.apply("op_live_ball")
	await _frames(5)
	d._next(d.Phase.OPEN,2.,"test")
	d._resolve_hit(d.actor.position,d.hp)
	await _frames(95)
	_require(d.kind<0 and game.data.key==game.State.Key.GROUND,"victory reached")
	var same := []
	for group in arena.get_children():
		same.append(group.get_instance_id())
		_require(group.collision_layer!=0 and group.is_visible_in_tree(),"rock survives settlement")
	_require(same==ids and arena.sweep(d.MOUNTAIN,Vector3.RIGHT*11.8,false).is_empty(),"stable rocks and open east path")
	game.op.apply("op_shark")
	game.data.rod = false
	game.life.equip(1)
	await _frames(5)
	_require(d.kind==2 and game.angling.phase==0,"automatic encounter without rod")
	game.withdraw()
	await _frames(25)
	_require(d.kind<0 and game.state.shark_seen,"withdrawal stays quiet")
	game.skiff.boat.set_saved_pose(Vector3(19.55,.1,43.),PI)
	await _frames(4)
	_require(not game.state.shark_seen,"leave deep water to rearm")
	game.skiff.boat.set_saved_pose(game.op.DEEP_START,PI)
	await _frames(5)
	_require(d.kind==2,"second deep entry starts one fight")
	game.withdraw()
	game.data.pass = true
	game.state.shark_seen = false
	await _frames(5)
	_require(d.kind<0,"graduation disables automatic encounter")
	_food()
	scene.queue_free()
	await _frames(6)
	print("REMAINING-CHECK ","FAIL" if bad else "PASS")
	quit(int(bad))


func _posts() -> void:
	var pier := scene.get_node("Island/P_Pier_i_Body") as StaticBody3D
	var count := 0
	for shape in pier.get_children():
		if not shape.name.begins_with("Pile"):
			continue
		count += 1
		var head := pier.to_global(Vector3(shape.position.x,.6,shape.position.z))
		var top: Dictionary = game.ray(head+Vector3.UP*.08,head-Vector3.UP*.15)
		_require(top.get("collider")==pier and top.position.distance_to(head)<.01,"solid pile cap "+str(count))
		for y in [0.,-1.35,pier.global_position.y+.4]:
			var at: Vector3 = shape.global_position
			at.y = y
			var axis := pier.global_basis.x
			var hit: Dictionary = game.ray(at-axis*.55,at+axis*.55)
			if hit.get("collider")!=pier:
				print("opposite approach for pile ",count," because of ",hit.get("collider"))
				hit = game.ray(at+axis*.55,at-axis*.55)
			_require(hit.get("collider")==pier and absf(hit.position.distance_to(at)-.2)<.02,"individual pile "+str(count)+" at "+str(y))
			if count<=12:
				var gap := at+axis*1.5
				var cross := pier.global_basis.z*.7
				var passage: Dictionary = game.ray(gap-cross,gap+cross)
				_require(passage.get("collider")!=pier,"gap stays clear")
	_require(count==14,"all fourteen piles")
	# At -1.5 the capsule starts inside the seabed. Test at swimming height.
	for x in [18.3,16.8]:
		var start := pier.to_global(Vector3(x,0.,-2.55))
		start.y = -.85
		var hit := KinematicCollision3D.new()
		var blocked: bool = game.body.test_move(Transform3D(Basis.IDENTITY,start),pier.global_basis.z*1.8,hit)
		if x==18.3:
			_require(blocked and hit.get_collider()==pier,"swimmer blocked by pile")
		else:
			_require(not blocked,"swimmer fits between piles")


func _food() -> void:
	var bag = game.bag
	var fish = game.angling
	var berry := Items.Id.BERRY
	var meal := Items.Id.MEAL_FRUIT_FEAST
	bag.slots.assign([berry,meal,berry,0])
	bag._set_need(1,{"fruit":3})
	bag._set_heat(1,4)
	game.life.equip(0)
	_press(KEY_F)
	_require(bag.current_bait()==berry and bag.slots[0]==0,"F loads fruit")
	bag.toggle()
	var cell = bag.panel._bait_bar._slots[1]
	var drag := {"shore_slot":Vector2i(0,1),"item":meal}
	_require(cell._can_drop_data(Vector2.ZERO,drag),"food accepted by live drag target")
	cell._drop_data(Vector2.ZERO,drag)
	_require(bag.bait.items[1]==meal and bag.slots[1]==0,"meal transferred")
	bag._swap(Vector2i(1,1),Vector2i(1,2),Vector2i(meal,0))
	var snapshot := "user://remaining_bait_fixture.json"
	game.State.Store.delete_save_files(snapshot)
	var st = game.State.new()
	st.load_save(snapshot)
	_require(not game.State._valid_heat({},{"bait_food":{"0":{}}}),"reject orphan food metadata")
	st.inventory = game.state.inventory.duplicate(true)
	st.shark_seen = true
	_require(st.commit(),"save bait to isolated fixture")
	st.shark_seen = false
	st.load_save(snapshot)
	_require(st.shark_seen,"withdrawal survives reload")
	_require(not st.write_locked and st.inventory.bait_food.has("2"),"read bait metadata")
	game.state.inventory = st.inventory
	bag.reload_from_state(false)
	game.State.Store.delete_save_files(snapshot)
	bag._swap(Vector2i(1,2),Vector2i(0,1),Vector2i(meal,0))
	_require(bag.slots[1]==meal and bag.heat_at(1)==4 and bag.meal_needs["1"].fruit==3,"return restores heat and recipe")
	bag.toggle()
	fish.press(true)
	fish.reset()
	_require(bag.current_bait()==berry,"cancel preserves fruit")
	fish.pos = game.body.position
	fish._bite()
	_require(bag.current_bait()==0 and bag.bait_food.is_empty() and Items.fish_tier(fish.catch_id)>0,"bite consumes one fruit")
	fish.reset()
	for i in 6:
		bag.bait.add(Items.Id.TIDE_SEAL)
	game.life.equip(2)
	bag.load_bait()
	_require(bag.slots[2]==berry,"full box preserves held fruit")
