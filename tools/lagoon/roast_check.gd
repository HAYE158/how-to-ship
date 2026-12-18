extends "res://tools/lagoon/island_check.gd"
## Work Order 07 §06 step one: one ingredient goes pick up -> hold E at the fire -> roasted in place -> eaten -> both numbers move.
## The old short-press bento path has to keep working next to the new long press.


func _key_state(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)
	# Injected events reach the input state at the end of the frame, so wait two physics ticks before reading it.
	await physics_frame
	await physics_frame


func _aim_spot(key: String) -> void:
	for item in game.camp.props:
		if item.key==key:
			await _aim(item.node.to_global(item.offset))
			return


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	await _boot()
	await _key(KEY_H)
	await _frames(8)
	var life = game.life
	_require(life.walking and game.rest<0 and game.revival<=0. and not game.busy(), "player at camp on foot")

	# Pick up: one raw berry in the hand.
	_require(game.bag.receive(Items.Id.BERRY), "berry in the bag")
	var berry_slot: int = game.bag.slots.find(Items.Id.BERRY)
	await _slot(berry_slot)
	await _aim_spot("cook")
	_require(game.camp.focus.get("key","")=="cook" and game.prompt=="按住烤熟", "fire prompt asks for a long press")

	# A short press must not roast anything.
	await _key(KEY_E)
	await _frames(4)
	_require(game.bag.held()==Items.Id.BERRY and game.camp.hold<0. and game.camp.roasting==0, "short press keeps the raw berry")

	# Looking away ends the hold and spends nothing.
	await _key_state(KEY_E, true)
	_require(Input.is_physical_key_pressed(KEY_E), "E reads as held after the press event")
	await _frames(12)
	_require(game.camp.hold>0., "hold is counting")
	game.cam.rotation.y += PI
	await _frames(3)
	_require(game.camp.hold<0. and game.bag.held()==Items.Id.BERRY, "looking away ends the hold without spending")
	await _key_state(KEY_E, false)
	_require(not Input.is_physical_key_pressed(KEY_E), "E reads as released after the release event")
	await _aim_spot("cook")

	# Hold through the whole bar: the berry is replaced in place.
	await _key_state(KEY_E, true)
	await _frames(40)
	_require(game.camp.hold>0. and game.camp.hold<game.camp.HOLD_SECONDS and game.bag.held()==Items.Id.BERRY, "hold in progress keeps the berry")
	await _show("roast_hold")
	await _frames(45)
	_require(game.bag.held()==Items.Id.ROAST_BERRY and game.bag.slots[berry_slot]==Items.Id.ROAST_BERRY and game.camp.hold<0., "hold completes and swaps in place")
	_require(game.note=="烤好了 · "+game.bag.label(Items.Id.ROAST_BERRY), "done notice names the roasted item")
	await _show("roast_done")
	await _key_state(KEY_E, false)
	await _frames(3)

	# Eat it: both numbers move by the roasted entry and by nothing else.
	life.health = 60.
	life.hunger = 20.
	life.hurt_clock = life.REGEN_DELAY
	var stats: Dictionary = Items.FOOD[Items.Id.ROAST_BERRY]
	_require(stats.satiety>Items.FOOD[Items.Id.BERRY].satiety and stats.health>Items.FOOD[Items.Id.BERRY].health, "roasting pays more than the raw berry")
	await _bite()
	await _frames(36)
	_require(game.bag.slots[berry_slot]==0 and game.bag.held()==0, "bite empties the slot")
	_require(is_equal_approx(life.health,60.+stats.health) and absf(life.hunger-(20.+stats.satiety))<.35, "bite moves both numbers")
	await _show("roast_eaten")

	# The old bento path is untouched: raw seafood still becomes a bento on a short press.
	_require(game.bag.receive(Items.Id.CRAB), "raw crab in the bag")
	await _slot(game.bag.slots.find(Items.Id.CRAB))
	await _aim_spot("cook")
	_require(game.prompt=="篝火加工", "raw seafood keeps the old prompt")
	await _key(KEY_E)
	await _frames(3)
	_require(game.bag.slots.has(Items.Id.SEA_BOX) and game.camp.hold<0., "short press still makes a bento")

	# Ingredients outside the roast table get neither the prompt nor the hold.
	_require(game.bag.receive(Items.Id.COCONUT), "coconut in the bag")
	await _slot(game.bag.slots.find(Items.Id.COCONUT))
	await _aim_spot("cook")
	_require(game.prompt=="篝火加工", "coconut keeps the old prompt")
	await _key_state(KEY_E, true)
	await _frames(90)
	await _key_state(KEY_E, false)
	_require(game.camp.hold<0. and game.bag.held()==Items.Id.COCONUT, "long press does nothing for a coconut")

	# A roasted berry in the bag survives a save and a reload under the new schema.
	_require(game.bag.receive(Items.Id.BERRY), "second berry in the bag")
	var second_slot: int = game.bag.slots.find(Items.Id.BERRY)
	await _slot(second_slot)
	await _aim_spot("cook")
	await _key_state(KEY_E, true)
	await _frames(80)
	await _key_state(KEY_E, false)
	_require(game.bag.slots[second_slot]==Items.Id.ROAST_BERRY, "second berry roasted")
	game.capture_live_state()
	game.state.commit()
	await _boot(true)
	_require(game.bag.slots[second_slot]==Items.Id.ROAST_BERRY and game.bag.label(Items.Id.ROAST_BERRY)=="烤浆果" and game.state.schema_version>=5, "roasted berry survives a reload")

	if is_instance_valid(scene):
		scene.queue_free()
		await _frames(6)
	print("ROAST-CHECK ", "FAIL" if bad else "PASS")
	quit(1 if bad else 0)
