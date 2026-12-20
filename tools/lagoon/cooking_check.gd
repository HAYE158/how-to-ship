extends "res://tools/lagoon/island_check.gd"
## Work Order 07 §06 full grill order verification:
## same-name different-ratio orders, fruit swapping, missing-category feedback, cancel refund,
## 10s unattended cook, no refund after cook starts, full-bag hold on grill, mid-cook save/reload,
## 1.5x clothesline ticket delivery + 20s refill, White Ears base-price sale + 3 random quotes
## without closing clothesline orders, eat/sell exclusivity, and legacy bento compatibility.

const Cooking := preload("res://assets/岛屿/lagoon_island/island_cooking.gd")


func _aim_camp(key: String) -> void:
	for item in game.camp.props:
		if item.key == key:
			await _aim(item.node.to_global(item.offset))
			return


func _stand_at_grill() -> void:
	var grill_pos: Vector3 = game.camp.fixtures.to_global(Vector3(-2.46, 0.08, -0.68))
	var stand_pos: Vector3 = game.camp.fixtures.to_global(Vector3(-2.46, 0.10, 1.05))
	stand_pos.y = game.floor_at(stand_pos) + 0.05
	game.body.position = stand_pos
	game.body.velocity = Vector3.ZERO
	game.cam.position = stand_pos + Vector3.UP * 1.62
	game.cam.look_at(grill_pos + Vector3.UP * 0.95)
	await _frames(4)


func _check_portions_after_transfers() -> void:
	var bag = game.bag
	var meal := Items.Id.MEAL_FRUIT_SEAFOOD
	var ck = game.camp.cooking
	bag._swap(Vector2i(0, 3), Vector2i(0, 1), Vector2i(meal, Items.Id.FIELD_KNIFE))
	await _slot(1)
	_require(not ck.deliver_to_ticket(1) and bag.held() == meal, "hotbar swap preserves portions")
	bag.throwing = 0.05
	bag.release()
	_require(bag.drops.any(func(d): return d.item == meal), "dish placed on ground")
	game.state.load_save(game.state.path)
	game._apply_loaded_state(false, false)
	await _frames(4)
	await _stand_at_grill()
	for drop in bag.drops.duplicate():
		if drop.item == meal:
			bag.pick(drop)
	await _slot(1)
	_require(bag.held() == meal and not ck.deliver_to_ticket(1), "ground pickup after reload preserves portions")
	bag._swap(Vector2i(0, 1), Vector2i(0, 3), Vector2i(meal, Items.Id.FIELD_KNIFE))
	game.state.load_save(game.state.path)
	game._apply_loaded_state(false, false)
	await _frames(4)
	await _stand_at_grill()
	await _slot(3)
	_require(bag.held() == meal and not ck.deliver_to_ticket(1), "bag reload preserves portions")


func _check_refund_and_legacy() -> void:
	var ck = game.camp.cooking
	var bag = game.bag
	var meal := Items.Id.MEAL_FRUIT_SEAFOOD
	ck.reset_state(false)
	ck.spawn_order(0, meal, {"fruit": 1, "seafood": 2})
	ck.spawn_order(1, meal, {"fruit": 2, "seafood": 1})
	bag.slots.assign([Items.Id.BERRY, Items.Id.CRAB, Items.Id.ROD, Items.Id.PISTOL])
	bag.overflow = 0
	for i in [0, 1]:
		game.life.equip(i)
		_require(ck.stage_held_ingredient(), "stage partial order for refund")
	var before: int = game.state.revision
	_require(ck.cancel_staging() and game.state.revision == before + 1, "multi-item refund commits exactly once")
	var snapshot: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(game.state.Store.backup_path(game.state.path)))
	_require(snapshot.cooking.staged_items.size() == 2 and snapshot.inventory.slots[0] == 0 and snapshot.inventory.slots[1] == 0, "refund backup contains only the staged ingredients")
	game.state.load_save(game.state.path)
	game._apply_loaded_state(false, false)
	_require(ck.staged_items.is_empty() and bag.slots.count(Items.Id.BERRY) == 1 and bag.slots.count(Items.Id.CRAB) == 1, "refund survives reload exactly once")
	_require(bag.receive(meal, ck.order_at(0).need) and bag.overflow == meal, "extra hand accepts a tagged dish")
	game.state.load_save(game.state.path)
	game._apply_loaded_state(false, false)
	_require(bag.held() == meal and not ck.deliver_to_ticket(1), "extra hand retains portions after reload")
	bag.slots[0] = 0
	bag.sync()
	await _slot(0)
	_require(bag.overflow == 0 and not ck.deliver_to_ticket(1) and ck.deliver_to_ticket(0), "automatic move to a freed slot retains portions")
	_require(bag.receive(meal) and ck.deliver_to_ticket(1), "legacy dish without portions remains deliverable by name")


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	await _boot()
	var ck = game.camp.cooking

	# 1. OP op_grill preset sets up level-1 camp with two same-name different-ratio orders.
	game.op.apply("op_grill")
	await _frames(6)
	await _show("grill_orders")
	var o0: Dictionary = ck.order_at(0)
	var o1: Dictionary = ck.order_at(1)
	_require(game.state.level() == 1 and not o0.is_empty() and not o1.is_empty(), "op_grill boots two active orders")
	_require(
		int(o0.meal_id) == Items.Id.MEAL_FRUIT_SEAFOOD
		and int(o1.meal_id) == Items.Id.MEAL_FRUIT_SEAFOOD
		and o0.need == {"fruit": 1, "seafood": 2}
		and o1.need == {"fruit": 2, "seafood": 1},
		"same meal name carries two distinct category ratios"
	)
	_require(int(o0.base_price) == 28 and int(o0.order_price) == 42, "order price equals 1.5x base price")

	# 2. Wrong category rejected with missing-category feedback and zero consumption.
	await _slot(game.bag.slots.find(Items.Id.RABBIT))
	await _aim_camp("mixed")
	await _key(KEY_E)
	await _frames(3)
	_require(game.bag.held() == Items.Id.RABBIT and ck.staged_items.is_empty() and game.note.contains("不需要肉类"), "wrong category rejected without spending item")

	# 3. Staging & cancel before cook starts refunds exact items cleanly.
	await _slot(game.bag.slots.find(Items.Id.BERRY))
	await _aim_camp("mixed")
	await _key(KEY_E)
	await _frames(3)
	_require(ck.staged_items == [Items.Id.BERRY] and not game.bag.slots.has(Items.Id.BERRY), "staging consumes first ingredient onto grill")
	# Extra fruit beyond ratio (need fruit=1) must be declined and keep the extra fruit.
	_require(game.bag.receive(Items.Id.COCONUT), "receive coconut for quota check")
	await _slot(game.bag.slots.find(Items.Id.COCONUT))
	await _aim_camp("mixed")
	await _key(KEY_E)
	await _frames(3)
	_require(game.bag.held() == Items.Id.COCONUT and ck.staged_items.size() == 1 and game.note.contains("水果已放够"), "excess category declined with clear notice")
	_require(ck.cancel_staging(false) and ck.staged_items.is_empty() and game.bag.carries(Items.Id.BERRY), "cancel staging refunds exact ingredient")

	# 4. Fruit variety substitution (use COCONUT instead of BERRY) + CRAB + LOBSTER starts 10s cook.
	await _slot(game.bag.slots.find(Items.Id.COCONUT))
	await _aim_camp("mixed")
	await _key(KEY_E)
	await _frames(2)
	await _slot(game.bag.slots.find(Items.Id.CRAB))
	await _aim_camp("mixed")
	await _key(KEY_E)
	await _frames(2)
	await _slot(game.bag.slots.find(Items.Id.LOBSTER))
	await _aim_camp("mixed")
	await _key(KEY_E)
	await _frames(3)
	_require(ck.is_cooking() and ck.cooking_meal_id == Items.Id.MEAL_FRUIT_SEAFOOD and ck.staged_items.is_empty(), "meeting ratio starts 10s grill cook")
	_require(not ck.cancel_staging(false) and ck.is_cooking(), "cannot refund ingredients once cooking starts")

	# 5. Walk away while cooking continues, then test mid-cook save & reload persistence on a formal test save.
	game.op.active = false
	game.state.path = "user://cooking_check_v6.json"
	await _key(KEY_H)
	await _frames(240) # 4.0 seconds away at the campfire
	var mid_elapsed: float = ck.cook_elapsed
	_require(ck.is_cooking() and mid_elapsed >= 3.5 and mid_elapsed < 6.0, "10s cook continues while player walks away")
	game.capture_live_state()
	_require(game.state.commit(), "mid-cook state commits cleanly")
	# Reload from disk into the same runtime to verify exact restoration without duplication.
	game.state.load_save("user://cooking_check_v6.json")
	game._apply_loaded_state(false, false)
	await _frames(3)
	_require(
		ck.is_cooking()
		and ck.cooking_meal_id == Items.Id.MEAL_FRUIT_SEAFOOD
		and absf(ck.cook_elapsed - mid_elapsed) < 0.25
		and ck.order_at(0).need == {"fruit": 1, "seafood": 2}
		and ck.order_at(1).need == {"fruit": 2, "seafood": 1},
		"reload restores active orders and mid-cook timer"
	)

	# 6. Finish remaining ~6s -> READY state; full inventory + hands must keep meal on grill safely.
	await _frames(390)
	_require(not ck.is_cooking() and ck.is_ready() and ck.ready_meal_id == Items.Id.MEAL_FRUIT_SEAFOOD, "cook completes into READY meal on grill")
	game.bag.slots.assign([Items.Id.ROD, Items.Id.FIELD_KNIFE, Items.Id.PISTOL, Items.Id.BERRY])
	game.bag.overflow = Items.Id.RABBIT
	game.bag.sync(false)
	await _stand_at_grill()
	await _show("grill_ready")
	await _aim_camp("mixed")
	await _key(KEY_E)
	await _frames(3)
	_require(ck.ready_meal_id == Items.Id.MEAL_FRUIT_SEAFOOD, "full bag and hands keeps ready meal on grill")

	# 7. Free a slot, claim meal, then deliver directly to clothesline ticket order0 for 1.5x points (+42).
	game.bag.overflow = 0
	game.bag.slots[3] = 0
	game.bag.sync(false)
	await _aim_camp("mixed")
	await _key(KEY_E)
	await _frames(3)
	_require(ck.ready_meal_id == 0 and game.bag.slots[3] == Items.Id.MEAL_FRUIT_SEAFOOD, "claiming moves meal from grill into inventory")
	var backup: String = game.state.Store.backup_path(game.state.path)
	var before_claim: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(backup))
	_require(before_claim.cooking.ready_meal_id == Items.Id.MEAL_FRUIT_SEAFOOD and not before_claim.inventory.slots.has(float(Items.Id.MEAL_FRUIT_SEAFOOD)), "backup never records one meal both on grill and in bag")
	await _slot(3)
	var pts_before: int = game.data.points
	await _check_portions_after_transfers()
	await _aim_camp("order1")
	_require(game.prompt.begins_with("份数不符"), "ticket displays quantity mismatch before delivery")
	await _key(KEY_E)
	_require(game.bag.held() == Items.Id.MEAL_FRUIT_SEAFOOD and game.data.points == pts_before and not ck.order_at(1).is_empty(), "same name with different quantities cannot settle the wrong ticket")
	await _aim_camp("order0")
	_require(game.prompt.begins_with("交付订单"), "clothesline ticket prompts direct delivery when holding matching feast")
	await _key(KEY_E)
	await _frames(3)
	_require(
		game.data.points == pts_before + 42
		and game.bag.slots[3] == 0
		and ck.order_at(0).is_empty()
		and ck.refill_timers[0] > 18.0
		and not ck.order_at(1).is_empty(),
		"clothesline delivery pays 1.5x, starts 20s refill, leaves second order intact"
	)

	# 8. Order #2 (same meal name, DIFFERENT ratio: fruit=2 seafood=1): select order1 and verify ratio!
	await _aim_camp("order1")
	await _key(KEY_E)
	await _frames(2)
	_require(ck.selected_uid == int(ck.order_at(1).uid), "interacting with ticket selects that order")
	game.bag.slots.assign([Items.Id.BERRY, Items.Id.TREE_FRUIT, Items.Id.CRAB, 0])
	game.bag.sync(false)
	# Put 1 fruit + 1 seafood: for order #2 (fruit 2, seafood 1), must NOT start yet — needs 1 more fruit!
	await _slot(0)
	await _aim_camp("mixed")
	await _key(KEY_E)
	await _frames(2)
	await _slot(2)
	await _aim_camp("mixed")
	await _key(KEY_E)
	await _frames(2)
	_require(not ck.is_cooking() and ck.staged_items.size() == 2 and ck.missing_for(ck.order_at(1)) == {"fruit": 1}, "second same-name order enforces its own 2-fruit 1-seafood ratio")
	await _slot(1)
	await _aim_camp("mixed")
	await _key(KEY_E)
	await _frames(3)
	_require(ck.is_cooking() and ck.cooking_meal_id == Items.Id.MEAL_FRUIT_SEAFOOD, "second ratio starts cooking once 2nd fruit added")
	await _frames(620)
	_require(ck.ready_meal_id == Items.Id.MEAL_FRUIT_SEAFOOD, "second meal ready on grill")
	await _aim_camp("mixed")
	await _key(KEY_E)
	await _frames(3)
	var meal_slot: int = game.bag.slots.find(Items.Id.MEAL_FRUIT_SEAFOOD)
	_require(meal_slot >= 0, "second feast claimed")

	# 9. Sell feast to White Ears: pays base price (+28), triggers one of 3 quotes, does NOT close order1!
	var uid1_before: int = int(ck.order_at(1).uid)
	await _go(1)
	await _slot(meal_slot)
	var pts_guide_before: int = game.data.points
	await _throw()
	_require(
		game.data.points == pts_guide_before + 28
		and game.bag.slots[meal_slot] == 0
		and game.speech in Cooking.GUIDE_FEAST_QUOTES
		and int(ck.order_at(1).uid) == uid1_before,
		"White Ears pays base price with feast quote and keeps clothesline order open"
	)
	var seen_quotes := {}
	for _k in 24:
		seen_quotes[ck.next_guide_feast_quote()] = true
	_require(seen_quotes.size() == 3, "White Ears feast quotes cover all 3 lines")

	# 10. Eat vs sell exclusivity: eating a feast removes it and grants large satiety + health.
	game.bag.slots[0] = Items.Id.MEAL_FRUIT_FEAST
	game.bag.sync(false)
	await _slot(0)
	game.life.health = 40.
	game.life.hunger = 20.
	game.life.hurt_clock = 0.
	await _bite()
	await _frames(36)
	var feast_stats: Dictionary = Items.FOOD[Items.Id.MEAL_FRUIT_FEAST]
	_require(
		game.bag.slots[0] == 0
		and game.bag.held() == 0
		and is_equal_approx(game.life.health, 40. + feast_stats.health)
		and absf(game.life.hunger - (20. + feast_stats.satiety)) < .35,
		"eating feast consumes item once and restores large satiety and health"
	)

	var eaten: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(game.state.path))
	_require(eaten.inventory.slots[0] == 0 and is_equal_approx(eaten.player_health, game.life.health) and absf(eaten.player_hunger - game.life.hunger) < .35, "consumption and immediate recovery persist together")

	# 11. 20s refill completes empty slot0, and manual order cancel starts 20s cooldown.
	ck.tick(21.0)
	_require(not ck.order_at(0).is_empty() and ck.refill_timers[0] == 0.0, "empty order slot refills after 20s")
	_require(ck.cancel_order(1) and ck.order_at(1).is_empty() and is_equal_approx(ck.refill_timers[1], Cooking.REFILL_SECONDS), "manual order cancel starts 20s refill cooldown")

	# 12. Legacy bento items remain readable, edible, and sellable.
	_require(
		Items.is_edible(Items.Id.SEA_BOX)
		and Items.is_edible(Items.Id.LAND_BOX)
		and Items.is_edible(Items.Id.MIX_BOX)
		and game.bag.value(Items.Id.SEA_BOX) == 10
		and game.bag.value(Items.Id.LAND_BOX) == 12
		and game.bag.value(Items.Id.MIX_BOX) == 28,
		"legacy bentos remain edible and sellable"
	)

	await _check_refund_and_legacy()
	# Detach before scene teardown so _exit_tree cannot recreate the fixture.
	var test_path: String = game.state.path
	game.state.path = ""
	game.state.Store.delete_save_files(test_path)

	if is_instance_valid(scene):
		scene.queue_free()
		await _frames(6)
	print("COOKING-CHECK ", "FAIL" if bad else "PASS")
	quit(1 if bad else 0)
