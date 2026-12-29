extends "res://tools/lagoon/cooking_check.gd"

const Food := Items.Id


func _mount_scooter() -> void:
	game.state.scooter_owned = true
	await _frames(22)
	await _key(KEY_R)
	await _frames(38)
	_require(game.vehicles.mounted,"ride to cooking station")


func _click_bin(index: int) -> void:
	await _frames(2)
	var button: Button = game.vehicles.bins[index]
	for down in [true,false]:
		var click := InputEventMouseButton.new()
		click.position = button.get_global_rect().get_center()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = down
		root.push_input(click,true)
		await physics_frame


func _run() -> void:
	await _boot()
	var bag = game.bag
	var v = game.vehicles
	var state = game.state
	game.op.apply("op_campfire")
	game.body.position = game.HOME
	game.op._set_hotbar([Food.PISTOL,Food.FIELD_KNIFE,Food.ROD,0],0)
	_require(bag.receive(Food.BADGER_MEAT) and bag.receive(Food.BADGER_MEAT) and not bag.receive(Food.BERRY),"foot route stops at extra hand")
	var walk_value: int = bag.value(bag.slots[3])+bag.value(bag.overflow)
	_require(walk_value==16 and bag.take()==Food.BADGER_MEAT,"two meat raw value on foot")
	game.op._set_hotbar([Food.PISTOL,Food.FIELD_KNIFE,Food.ROD,0],0)
	await _mount_scooter()
	for i in 2:
		var drop: Dictionary = bag.spawn(Food.BADGER_MEAT,game.body.position+Vector3.RIGHT*1.7)
		await _aim(drop.node.position+Vector3.UP*.15)
		await _key(KEY_E)
		_require(not bag.drops.has(drop) and v.mounted,"mounted ground pickup %d"%i)
	_require(bag.held()==Food.PISTOL and bag.slots[3]==Food.BADGER_MEAT and state.cargo==[Food.BADGER_MEAT,0],"carry both without changing weapon")
	_require(bag.receive(Food.BERRY) and state.cargo[1]==Food.BERRY,"third ingredient completes one load")
	var ride_value: int = bag.value(bag.slots[3])+bag.value(state.cargo[0])+bag.value(state.cargo[1])
	_require(ride_value==17,"same route on scooter yields one more raw point")
	await _key(KEY_B)
	await _frames(6)
	_require(v.bins[0].is_visible_in_tree() and not v.bins[1].disabled,"cargo controls available")
	await _show("scooter_cargo")
	await _click_bin(1)
	_require(bag.overflow==Food.BERRY and state.cargo[1]==0,"retrieve to extra hand")
	await _click_bin(1)
	_require(not bag.overflow and state.cargo[1]==Food.BERRY,"return extra hand to box")
	await _key(KEY_B)
	await _slot(3)
	await _key(KEY_B)
	await _click_bin(1)
	_require(bag.held()==Food.BERRY and state.cargo==[Food.BADGER_MEAT,Food.BADGER_MEAT],"full belt swaps one raw item")
	await _key(KEY_B)
	await _aim_camp("cook")
	await _key_hold_state(KEY_E,true)
	await _frames(82)
	await _key_hold_state(KEY_E,false)
	_require(v.mounted and bag.held()==Food.ROAST_BERRY,"single roast without dismounting")
	await _key(KEY_R)
	_require(not v.mounted and state.cargo.count(Food.BADGER_MEAT)==2,"cargo stays with parked scooter")
	await _key(KEY_B)
	_require(v.bins[0].disabled,"read only on foot")
	await _key(KEY_B)
	game.op.apply("op_grill")
	await _mount_scooter()
	var ck = game.camp.cooking
	var ticket: int = ck.order_at(0).uid
	for item in [Food.BERRY,Food.CRAB,Food.LOBSTER]:
		await _slot(bag.slots.find(item))
		await _aim_camp("mixed")
		await _key(KEY_E)
		await _frames(3)
	_require(v.mounted and ck.is_cooking(),"three mounted transfers start cooking")
	await _frames(ceili((ck.COOK_SECONDS+ck.SERVE_SECONDS)*60.)+3)
	await _aim_camp("mixed")
	await _key(KEY_E)
	await _frames(4)
	_require(bag.carries(Food.MEAL_FRUIT_SEAFOOD) and v.mounted,"mounted meal pickup")
	await _slot(bag.slots.find(Food.MEAL_FRUIT_SEAFOOD))
	await _aim_camp("order0")
	var before: int = state.data.points
	await _key(KEY_E)
	await _frames(3)
	var card = game.camp.order_cards[0]
	_require(v.mounted and state.data.points==before+42 and card.root.visible and card.label.text.contains("20 秒"),"mounted payout and countdown")
	await _show("mounted_refill")
	await _frames(70)
	_require(card.label.text.contains("19 秒") and ck.order_at(0).is_empty(),"ticket counts down")
	await _frames(1130)
	_require(not ck.order_at(0).is_empty() and ck.order_at(0).uid!=ticket and state.data.points==before+42 and state.path.is_empty(),"new ticket without duplicate income or slot writes")
	scene.queue_free()
	await _frames(6)
	print("CARGO-CHECK ","FAIL" if bad else "PASS")
	quit(int(bad))
