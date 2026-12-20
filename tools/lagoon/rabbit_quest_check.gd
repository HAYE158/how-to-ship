extends "res://tools/lagoon/island_check.gd"
## Work order 07: the killing blow earns credit, even if the corpse is never collected.
const State := preload("res://assets/岛屿/lagoon_island/island_state.gd")


func _saved() -> Dictionary:
	var snapshot := State.new()
	snapshot.load_save(game.state.path)
	return snapshot.data


func _run() -> void:
	await _boot()
	var fauna = game.fauna
	var rabbits := []
	var fox := -1
	for i in fauna._sites.size():
		var site = fauna._sites[i]
		if site.health <= 0:
			continue
		if site.item == Items.Id.RABBIT:
			rabbits.append(i)
		elif site.item == Items.Id.FOX_MEAT:
			fox = i
	_require(rabbits.size() >= 2 and fox >= 0, "roaming rabbits and fox available")
	ledger.rabbits = 9
	game.bag.sync()
	await _go(1)
	await _spot("guide")
	await _key(KEY_ESCAPE)
	_require(not ledger.gift and ledger.points == 0, "nine kills do not unlock a reward")
	fauna.damage(rabbits[1], 100, 0)
	fauna._sites[fox].carried_item = Items.Id.RABBIT
	fauna.damage(fox, 100, 1)
	await _frames(60)
	for drop in game.bag.drops.duplicate():
		if drop.item == Items.Id.RABBIT:
			game.bag.pick(drop)
	_require(game.bag.carries(Items.Id.RABBIT) and ledger.rabbits == 9, "non-player death and recovered fox prey give no credit")
	var idx := -1
	for cand in rabbits:
		if fauna._sites[cand].health > 0:
			idx = cand
			break
	_require(idx >= 0, "live rabbit available for tenth player kill")
	var rabbit = fauna._sites[idx]
	rabbit.root.position = game.HOME
	fauna.damage(idx, 1, 1)
	_require(ledger.rabbits == 9, "nonlethal damage gives no credit")
	fauna.tag_animal(idx)
	_require(ledger.rabbits == 10 and rabbit.token == 0, "tenth kill counts before loot appears")
	_require(_saved().rabbits == 10, "kill persists before the first pickup or conversation")
	fauna.tag_animal(idx)
	_require(ledger.rabbits == 10, "a repeated hit on the same corpse grants nothing")
	await _spot("guide")
	await _key(KEY_ESCAPE)
	_require(ledger.gift and ledger.points == 30 and ledger.earned == 30, "guide rewards ten kills before pickup")
	await _frames(36)
	_require(rabbit.token > 0 and rabbit.loot.size() == 1, "corpse available for delayed pickup")
	fauna.selected = {"site": rabbit}
	fauna.take()
	await _spot("guide")
	await _key(KEY_ESCAPE)
	_require(rabbit.token == 0 and game.bag.slots.count(Items.Id.RABBIT) == 2 and ledger.rabbits == 10, "delayed pickup does not increment the counter")
	_require(ledger.points == 30 and ledger.earned == 30, "a second conversation pays nothing")
	await _boot(true)
	await _go(1)
	await _spot("guide")
	await _key(KEY_ESCAPE)
	_require(ledger.rabbits == 10 and ledger.gift and ledger.points == 30 and ledger.earned == 30, "reward stays claimed after a cold reload")
	scene.queue_free()
	await _frames(6)
	print("RABBIT-QUEST-CHECK ", "FAIL" if bad else "PASS")
	quit(1 if bad else 0)
