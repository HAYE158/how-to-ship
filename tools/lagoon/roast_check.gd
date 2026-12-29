extends "res://tools/lagoon/island_check.gd"
## Work Order 07 §06: unified campfire single-roast for all raw ingredients (fruit, meat, seafood).
## Holding E roasts the held item in place; short press, looking away, or non-roastables do not roast.


func _aim_spot(key: String) -> void:
	for item in game.camp.props:
		if item.key == key:
			await _aim(item.node.to_global(item.offset))
			return


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	await _boot()
	var cooked_moon: int = Items.ROAST[Items.Id.MOONFIN]
	_require(cooked_moon!=Items.Id.ROAST_FISH and Items.scene_for(cooked_moon)==Items.scene_for(Items.Id.MOONFIN) and Items.is_cooked(cooked_moon),"moonfin retains its own mesh after roasting")
	await _key(KEY_H)
	await _frames(8)
	var life = game.life
	_require(life.walking and game.rest < 0 and game.revival <= 0. and not game.busy(), "player at camp on foot")

	# 1. Raw berry: prompt, short press ignored, looking away interrupts, full hold roasts in place.
	_require(game.bag.receive(Items.Id.BERRY), "berry in the bag")
	var berry_slot: int = game.bag.slots.find(Items.Id.BERRY)
	await _slot(berry_slot)
	await _aim_spot("cook")
	_require(game.camp.focus.get("key", "") == "cook" and game.prompt == "按住烤熟", "fire prompt asks for a long press")

	await _key(KEY_E)
	await _frames(4)
	_require(game.bag.held() == Items.Id.BERRY and game.camp.hold < 0. and game.camp.roasting == 0, "short press keeps the raw berry")

	await _key_hold_state(KEY_E, true)
	_require(Input.is_physical_key_pressed(KEY_E), "E reads as held after the press event")
	await _frames(12)
	_require(game.camp.hold > 0., "hold is counting")
	game.cam.rotation.y += PI
	await _frames(3)
	_require(game.camp.hold < 0. and game.bag.held() == Items.Id.BERRY, "looking away ends the hold without spending")
	await _key_hold_state(KEY_E, false)
	await _aim_spot("cook")

	await _key_hold_state(KEY_E, true)
	await _frames(40)
	_require(game.camp.hold > 0. and game.camp.hold < game.camp.HOLD_SECONDS and game.bag.held() == Items.Id.BERRY, "hold in progress keeps the berry")
	await _show("roast_hold")
	await _frames(45)
	_require(game.bag.held() == Items.Id.ROAST_BERRY and game.bag.slots[berry_slot] == Items.Id.ROAST_BERRY and game.camp.hold < 0., "hold completes and swaps in place")
	_require(game.note == "熟了 · " + game.bag.label(Items.Id.ROAST_BERRY), "done notice names the roasted item")
	await _key_hold_state(KEY_E, false)
	await _frames(3)

	# 2. Roasted berry cannot be turned into fruit bait and a short reheat cannot advance the grade.
	await _walk(Vector3(39.4, 1.69, -6.24), 2.02)
	await _spot("bait")
	_require(game.bag.held() == Items.Id.ROAST_BERRY and game.bag.current_bait() == 0, "fruit bait pot rejects cooked berry")
	await _key(KEY_H)
	await _frames(6)
	await _slot(berry_slot)
	await _aim_spot("cook")
	_require(game.prompt.contains("续烤"), "cooked berry can be heated further")
	await _key_hold_state(KEY_E, true)
	await _frames(30)
	await _key_hold_state(KEY_E, false)
	_require(game.camp.hold < 0. and game.bag.held() == Items.Id.ROAST_BERRY and game.bag.held_heat()==1, "short reheat preserves first grade")

	# 3. Eat roasted berry: both satiety and health increase more than raw berry.
	life.health = 60.
	life.hunger = 20.
	life.hurt_clock = life.REGEN_DELAY
	var stats: Dictionary = Items.FOOD[Items.Id.ROAST_BERRY]
	_require(stats.satiety > Items.FOOD[Items.Id.BERRY].satiety and stats.health > Items.FOOD[Items.Id.BERRY].health, "roasting pays more than the raw berry")
	await _bite()
	await _frames(36)
	_require(game.bag.slots[berry_slot] == 0 and game.bag.held() == 0, "bite empties the slot")
	_require(is_equal_approx(life.health, 60. + stats.health) and absf(life.hunger - (20. + stats.satiety)) < .35, "bite moves both numbers")

	# 4. Unified campfire roast: raw crab now roasts to GOOD_CRAB on long press (short press no longer makes SEA_BOX).
	_require(game.bag.receive(Items.Id.CRAB), "raw crab in the bag")
	var crab_slot: int = game.bag.slots.find(Items.Id.CRAB)
	await _slot(crab_slot)
	await _aim_spot("cook")
	_require(game.prompt == "按住烤熟", "raw crab prompts for long press roast")
	await _key(KEY_E)
	await _frames(4)
	_require(game.bag.held() == Items.Id.CRAB and not game.bag.slots.has(Items.Id.SEA_BOX), "short press keeps raw crab instead of making bento")
	await _roast_held()
	_require(game.bag.slots[crab_slot] == Items.Id.GOOD_CRAB and game.bag.held() == Items.Id.GOOD_CRAB, "long press roasts crab into GOOD_CRAB")
	# Eat cooked crab via carried-item path (no cam hand needed); hold hurt_clock at 0 so §07 regen doesn't add extra HP after hunger crosses 50.
	life.health = 50.
	life.hunger = 20.
	life.hurt_clock = 0.
	await _bite()
	await _frames(36)
	var crab_stats: Dictionary = Items.FOOD[Items.Id.GOOD_CRAB]
	_require(game.bag.slots[crab_slot] == 0 and is_equal_approx(life.health, 50. + crab_stats.health) and absf(life.hunger - (20. + crab_stats.satiety)) < .35, "cooked crab restores medium satiety and health")

	# 5. Raw meat/rabbit eaten raw restores satiety only (+0 health), while roasted rabbit restores both.
	_require(game.bag.receive(Items.Id.RABBIT), "raw rabbit for raw eat")
	var raw_r_slot: int = game.bag.slots.find(Items.Id.RABBIT)
	await _slot(raw_r_slot)
	life.health = 50.
	life.hunger = 20.
	life.hurt_clock = life.REGEN_DELAY
	await _bite()
	await _frames(36)
	var raw_r_stats: Dictionary = Items.FOOD[Items.Id.RABBIT]
	_require(raw_r_stats.health == 0 and is_equal_approx(life.health, 50.) and absf(life.hunger - (20. + raw_r_stats.satiety)) < .35, "raw rabbit restores satiety only with zero direct health")

	# 6. Roast coconut & rabbit and verify both survive a save/reload under the current schema.
	_require(game.bag.receive(Items.Id.COCONUT), "coconut in the bag")
	var coco_slot: int = game.bag.slots.find(Items.Id.COCONUT)
	await _slot(coco_slot)
	await _roast_held()
	_require(game.bag.slots[coco_slot] == Items.Id.ROAST_COCONUT, "coconut roasts in place")

	_require(game.bag.receive(Items.Id.RABBIT), "second rabbit in the bag")
	var roast_r_slot: int = game.bag.slots.find(Items.Id.RABBIT)
	await _slot(roast_r_slot)
	await _roast_held()
	_require(game.bag.slots[roast_r_slot] == Items.Id.ROAST_RABBIT, "rabbit roasts in place")
	await _slot(coco_slot)
	game.bag.swap_held(Items.Id.MOONFIN,0)
	await _roast_held()
	_require(game.bag.held()==cooked_moon and game.bag.held_heat()==1,"moonfin first grade")
	await _roast_held()
	_require(game.bag.held()==cooked_moon and game.bag.held_heat()==2,"moonfin second grade")
	game.bag.swap_held(Items.Id.ROAST_COCONUT,1)

	game.capture_live_state()
	game.state.commit()
	await _boot(true)
	_require(
		game.bag.slots[coco_slot] == Items.Id.ROAST_COCONUT
		and game.bag.slots[roast_r_slot] == Items.Id.ROAST_RABBIT
		and game.bag.label(Items.Id.ROAST_COCONUT) == "烤椰子"
		and game.bag.label(Items.Id.ROAST_RABBIT) == "烤野兔"
		and game.state.schema_version == game.State.SCHEMA_VERSION,
		"roasted foods survive save reload under the current schema"
	)

	if is_instance_valid(scene):
		scene.queue_free()
		await _frames(6)
	print("ROAST-CHECK ", "FAIL" if bad else "PASS")
	quit(1 if bad else 0)
