extends "res://tools/lagoon/camp_heat_check.gd"
## Work order 08 D. Real crosshair, inventory and versioned save round trips.
const SPECS := [
	[3,0,0,I.MEAL_FRUIT_FEAST], [0,3,0,I.MEAL_MEAT_BBQ], [0,0,3,I.MEAL_SEA_FEAST],
	[1,2,0,I.MEAL_FRUIT_BBQ], [2,1,0,I.MEAL_FRUIT_BBQ],
	[1,0,2,I.MEAL_FRUIT_SEAFOOD], [2,0,1,I.MEAL_FRUIT_SEAFOOD],
	[0,1,2,I.MEAL_SURF_TURF], [0,2,1,I.MEAL_SURF_TURF], [1,1,1,I.MEAL_ISLAND],
]


func _pack(ids: Array) -> void:
	b.overflow = 0
	b.heat.clear()
	b.meal_needs.clear()
	b.slots.assign(ids)
	b.sync(false)
	g.life.equip(0)


func _put(index: int, slot := -1) -> bool:
	g.life.equip(index)
	return c.stage_held_ingredient(slot)


func _recipes() -> void:
	g.op.apply("op_free_grill")
	for spec in SPECS:
		var ids := []
		var need := {}
		for i in 3:
			if spec[i]:
				need[c.CATEGORY_ORDER[i]] = spec[i]
				for n in spec[i]:
					ids.append([I.BERRY,I.RABBIT,I.CRAB][i])
		for order in [[0,1,2],[2,1,0],[1,2,0],[0,2,1],[2,0,1],[1,0,2]]:
			c.reset_state(false)
			c.refill_timers.fill(20.)
			_pack([ids[order[0]],ids[order[1]],ids[order[2]],0])
			var staged := _put(0,2) and _put(1,0) and _put(2,1)
			c.tick(9.99)
			var display = g.camp.grill_display
			var before := int(g.data.points)
			var rev := int(c.stage_revision)
			var only_raw: bool = display.pieces.size()==3 and not display.box and not c.is_ready()
			c.tick(.02)
			var locked: bool = not c.take_ingredient(1,rev) and not c.claim_ready_meal() and c.ready_meal_id==spec[3]
			c.tick(.9)
			var got: bool = c.claim_ready_meal() and not c.claim_ready_meal() and b.held_need()==need
			c.spawn_order(0,spec[3],need)
			var paid: bool = c.deliver_to_ticket(0) and not c.deliver_to_ticket(0) and g.data.points==before+c.order_price_for(spec[3])
			check(staged and only_raw and locked and got and paid,"no orders / one plate / pay once "+str(spec)+" "+str(order))
	var pool := {}
	var distinct := true
	for n in 100:
		c.reset_state()
		for ticket in c.orders:
			pool[c.format_need(ticket.need)] = true
			if c.total_required(ticket)!=3 or ticket.meal_id!=c.meal_for(ticket.need):
				distinct = false
		if c._same_spec(c.orders[0],c.orders[1]):
			distinct = false
	check(distinct and pool.size()==10,"100 order pairs cover all 10 ratios without repeated pairs")
	for id in [I.MEAL_SEA_FEAST,I.MEAL_SURF_TURF,I.MEAL_ISLAND,I.MEAL_ODD]:
		var drop: Dictionary = b.spawn(id,g.body.position+Vector3.RIGHT)
		b.pick(drop)
		var before: int = g.data.points
		var sold: bool = g.deliver_guide_slot(b.slots.find(id))
		check((sold==(id!=I.MEAL_ODD)) and g.data.points==before+c.base_price_for(id) and not g.deliver_guide_slot(0),"ground, pickup and coach "+str(id))


func _paper() -> void:
	g.op.apply("op_free_grill")
	var card: Node3D = g.camp.tickets[0]
	var grill: Node3D = g.camp.grill_node
	var before: int = g.data.points
	_pack([I.MEAL_ISLAND,I.MEAL_ISLAND,0,0])
	b.meal_needs = {"0":{"fruit":1,"meat":1,"seafood":1},"1":{"fruit":1,"meat":1,"seafood":1}}
	a.position = grill.to_global(Vector3(0,0,-1.6))
	a.position.y = g.floor_at(a.position)+.04
	a.velocity = Vector3.ZERO
	await frames(15)
	await aim(card.global_position)
	var back: Dictionary = g.camp.focus.duplicate()
	a.position = grill.to_global(Vector3(0,0,1.6))
	a.position.y = g.floor_at(a.position)+.04
	a.velocity = Vector3.ZERO
	await frames(15)
	await aim(card.global_position)
	check(back.get("uid",-1)==g.camp.focus.get("uid") and back.get("key")=="order0","paper faces target one uid")
	g._interact()
	g.life.equip(1)
	g.camp.focus = back
	g.camp.use()
	check(g.data.points==before+48 and b.slots.count(I.MEAL_ISLAND)==1,"second face cannot repeat sale")
	c.spawn_order(0,I.MEAL_ISLAND,{"fruit":1,"meat":1,"seafood":1})
	g.camp.focus = back
	g.camp.use()
	check(g.data.points==before+48 and b.slots.count(I.MEAL_ISLAND)==1,"stale face cannot settle replacement")


func _versions() -> void:
	# Immutable input shapes, one isolated file. Include untagged and tagged meals.
	for version in range(1,12):
		var raw := State._default_data()
		raw.schema_version = version
		raw.points = 14
		if version>=5:
			raw.inventory = {"slots":[I.MIX_BOX,0,0,0],"bait":[0,0,0,0,0,0],"counts":[0,0,0,0,0,0],"active":-1}
		if version>=6:
			raw.inventory.slots[1] = I.MEAL_FRUIT_FEAST
			raw.cooking = {"ready_meal_id":I.MEAL_FRUIT_BBQ}
		if version>=7:
			raw.inventory.meal_needs = {"1":{"fruit":2}}
			raw.inventory.dropped = [[I.MEAL_FRUIT_BBQ,1.,2.,3.,{"fruit":1,"meat":1}]]
			raw.cooking = {"cooking_meal_id":I.MEAL_FRUIT_BBQ,"cook_elapsed":3.25,"batch_need":{"fruit":1,"meat":1}}
		if version>=8:
			raw.inventory.slots[2] = I.TIDE_CLAW
			raw.inventory.claw_serial = 1
			raw.inventory.claws = {"2":1}
		if version>=9:
			raw.lore = ["camp_bill"]
		if version>=10:
			raw.inventory.slots[3] = I.ROAST_BERRY
			raw.inventory.heat = {"3":3}
		State.Store.delete_save_files(file)
		State.Store.atomic_write_json(file,raw)
		var disk := State.new()
		disk.load_save(file,"")
		var ok: bool = not disk.write_locked and not disk.using_backup and disk.schema_version==version and disk.data.points==14
		if version>=5:
			ok = ok and disk.inventory.slots[0]==I.MIX_BOX
		if version>=6:
			c.deserialize(disk.cooking)
			ok = ok and c.staged_items.is_empty() and (c.is_ready() if version==6 else c.cook_elapsed==3.25)
			disk.cooking = c.serialize()
		ok = ok and disk.commit()
		var upgraded := State.new()
		upgraded.load_save(file,"")
		check(ok and not upgraded.write_locked and not upgraded.using_backup and upgraded.schema_version==State.SCHEMA_VERSION and upgraded.inventory==disk.inventory and upgraded.lore==disk.lore,"save fixture v%d to v%d"%[version,State.SCHEMA_VERSION])


func _crosshair() -> void:
	check(g.op.last_preset=="op_free_grill" and g.state.path=="","detached OP free cooking")
	for i in 3:
		g.life.equip(i)
		await frames(4)
		g._interact()
		await frames(4)
	check(c.is_cooking() and c.staged_items==[I.BERRY,I.RABBIT,I.CRAB],"bare grate fills three different slots")
	var display = g.camp.grill_display
	if c.staged_items.size()!=3:
		return
	var slots: Array = c.staged_slots.duplicate()
	var rev: int = c.stage_revision
	c.select_order(1,false)
	c.cancel_order(1)
	c.tick(4.)
	await roundtrip()
	check(c.staged_slots==slots and c.staged_items.size()==3 and c.cook_elapsed>4. and c.cook_elapsed<5.,"cancel and reload keep positions and clock")
	await frames(18)
	for idx in [0,1,2]:
		var target: Node3D = display.pieces[idx]
		await aim(target.to_global(Items.model_bounds(target,target).get_center()))
		check(g.camp.focus.get("piece")==idx,"aim at individual item "+str(idx))
	var old: int = c.stage_revision
	var start: float = c.cook_elapsed
	_pack([I.BERRY,I.RABBIT,I.CRAB,I.LOBSTER])
	b.insert_item(I.BERRY)
	check(not c.take_ingredient(2,old) and not c.cancel_staging() and c.stage_revision==old and c.cook_elapsed==start,"full pack stops withdrawal without changes")
	_pack([0,0,0,I.LOBSTER])
	g._interact()
	await frames(4)
	check(c.staged_items==[I.BERRY,I.RABBIT] and c.staged_slots==slots.slice(0,2) and b.carries(I.CRAB) and c.cook_elapsed==0. and not display.flames.visible,"E only removes aimed crab and cools")
	check(not c.take_ingredient(0,rev) and _put(3) and c.cooking_meal_id==I.MEAL_ISLAND,"new seafood restarts same recipe")
	c.tick(9.999)
	check(c.take_ingredient(0,c.stage_revision) and not c.is_cooking(),"last instant withdrawal wins")
	c.tick(.1)
	check(not c.is_ready() and c.staged_items.size()==2 and c.cancel_staging(),"no late dish after withdrawal")


func _gear() -> void:
	g.op.apply("op_gear_grill")
	g.sidearm.mag = 5
	check(_put(0) and _put(1) and _put(2),"only equipment")
	b.recall()
	check(not b.carries(I.ROD) and not b.carries(I.PISTOL) and not b.carries(I.FIELD_KNIFE),"no recall during cooking")
	await roundtrip()
	c.tick(10.01)
	check(not c.is_ready() and b.carries(I.ROD) and b.carries(I.PISTOL) and b.carries(I.FIELD_KNIFE) and g.sidearm.mag==5,"black smoke no meal, same mag")
	g.op.apply("op_gear_grill")
	_pack([I.TIDE_CLAW,I.PISTOL,I.BERRY,I.ROD])
	b.claw_serial = 1
	b.claws["0"] = 1
	g.sidearm.mag = 3
	check(_put(0) and _put(1) and _put(2) and c.staged_uid==[1,0,0],"claw and pistol deposited")
	await roundtrip()
	check(g.sidearm.mag==3 and c.staged_uid==[1,0,0],"claw and pistol persisted")
	var bad_grill: Dictionary = c.serialize().duplicate(true)
	bad_grill.staged_slots[0] = bad_grill.staged_slots[1]
	check(not State._valid_equipment(g.state.inventory,bad_grill),"reject overlapping slot")
	bad_grill = c.serialize().duplicate(true)
	bad_grill.pending.append({"id":I.TIDE_CLAW,"uid":1})
	check(not State._valid_equipment(g.state.inventory,bad_grill),"reject cloned claw")
	for i in 4:
		b.insert_item(I.BERRY)
	c.tick(10.1)
	check(c.pending.size()==2 and c.ready_meal_id==I.MEAL_ODD and not c.claim_ready_meal(),"steam lock with pending gear")
	await roundtrip()
	check(c.serving==0. and not c.reclaim() and not c.claim_ready_meal() and c.pending.size()==2,"steam reload and full hands")
	_pack([0,0,I.FIELD_KNIFE,I.ROD])
	b.recall()
	check(not b.carries(I.PISTOL) and c.reclaim() and c.reclaim() and not c.reclaim() and b.claws.values()==[1] and g.sidearm.mag==3,"same equipment returns exactly once")
	check(c.claim_ready_meal() and b.held()==I.MEAL_ODD and not Items.is_feast(b.held()),"odd meal is not a ticket")
	g.life.health = 80.
	g.life.hunger = 50.
	g.life.eat()
	await frames(65)
	check(g.life.hunger>55. and g.life.health<=80. and g.food.poisoned() and not g.food.nauseous() and g.food.status.get("weak",false),"odd meal gives hunger and weak poison")
	g.food.consume(4)
	g.food.consume_odd()
	check(not g.food.status.get("weak",false) and g.food.nauseous(),"weak poison cannot mask strong poison")


func _legacy() -> void:
	for invalid in [I.CAMP_KEY,I.MIX_BOX,I.MEAL_ISLAND,I.MEAL_ODD,I.TIDE_SEAL]:
		g.op.apply("op_free_grill")
		_pack([invalid,0,0,0])
		check(not _put(0) and b.held()==invalid and c.staged_items.is_empty(),"exclude key, seals and finished food "+str(invalid))
	for n in [2,4]:
		g.op.apply("op_free_grill")
		c.reset_state(false)
		var meal := I.MEAL_FRUIT_FEAST if n==2 else I.MEAL_FRUIT_SEAFOOD
		var need := {"fruit":2} if n==2 else {"fruit":2,"seafood":2}
		c.spawn_order(0,meal,need)
		var raw: Dictionary = c.serialize()
		for key in ["staged_slots","staged_uid","pending"]:
			raw.erase(key)
		raw.orders[0].order_price = 81
		raw.staged_items = [I.ROAST_BERRY]
		raw.staged_heat = [3]
		c.deserialize(raw)
		await roundtrip()
		check(c.legacy(c.orders[0]) and c.staged_items.is_empty() and c.orders[0].old.size()==1 and c.orders[0].order_price==81,"legacy paper deposits preserved "+str(n))
		_pack([I.BERRY,I.CRAB,I.CRAB,0])
		for i in n-1:
			g.life.equip(i)
			c.interact_ticket(0)
		check(c.is_cooking() and c.staged_items.is_empty() and c.batch_heat==3,"old recipe completes outside three slots")
		c.tick(10.1)
		c.tick(1.)
		var before := int(g.data.points)
		check(c.claim_ready_meal() and c.deliver_to_ticket(0) and g.data.points==before+81,"legacy exact payout")
		c.tick(20.1)
		check(c.total_required(c.order_at(0))==3,"legacy replaced by triple")
	c.deserialize({"cooking_meal_id":I.MEAL_FRUIT_FEAST,"cook_elapsed":8.5,"batch_need":{"fruit":2}})
	check(c.is_cooking() and c.staged_items.is_empty() and not c.cancel_staging() and c.cook_remaining()==1.5,"pre-v11 ignition has no invented ingredients")
	c.tick(1.6)
	c.tick(1.)
	_pack([0,0,0,0])
	check(c.claim_ready_meal() and not c.claim_ready_meal() and b.held_need()=={"fruit":2},"old meal finishes once")


func _run() -> void:
	if "--op" not in OS.get_cmdline_user_args():
		quit(2)
		return
	file = "user://grill_check_%d.json"%OS.get_process_id()
	var stage := load("res://assets/岛屿/lagoon_island/main.tscn").instantiate() as Node
	root.add_child(stage)
	stage.set_process_unhandled_input(false)
	g = stage.campaign
	g.test = true
	c = g.camp.cooking
	b = g.bag
	a = g.body
	await frames(15)
	await _crosshair()
	_recipes()
	await _paper()
	_versions()
	await _gear()
	await _legacy()
	stage.queue_free()
	await frames(14)
	State.Store.delete_save_files(file)
	print("GRILL-CHECK ","FAIL" if bad else "PASS")
	quit(1 if bad else 0)
