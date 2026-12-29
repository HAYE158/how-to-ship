extends "res://tools/lagoon/island_check.gd"
## Alternate fresh starts, stock transactions and interrupted file replacement.
const State := preload("res://assets/岛屿/lagoon_island/island_state.gd")
const SCRATCH := "user://island_options_check_v1.json"


func _run() -> void:
	await _boot()
	var store := State.new()
	store.path = SCRATCH
	store.data.key = State.Key.USED
	store.data.points = 50
	store.buy(5)
	store.buy(5)
	_require(store.data.board and store.data.points==20,"single board charge")
	store.commit()
	var file := FileAccess.open(SCRATCH,FileAccess.WRITE)
	file.store_string("{")
	file.close()
	var recovered := State.new()
	recovered.load_save(SCRATCH)
	_require(recovered.data.board and recovered.data.points==20,"prior complete save fallback")
	recovered.commit()
	var reread := State.new()
	reread.load_save(SCRATCH)
	_require(not recovered.io_issue and reread.data.board and not reread.using_backup,"recovered file committed")
	for suffix in ["",".previous"]:
		if FileAccess.file_exists(SCRATCH+suffix):
			DirAccess.remove_absolute(SCRATCH+suffix)
	var legacy := SCRATCH+".legacy"
	file = FileAccess.open(legacy,FileAccess.WRITE)
	file.store_string(JSON.stringify(store.data))
	file.close()
	var before := FileAccess.get_sha256(legacy)
	var converted := State.new()
	converted.load_save(SCRATCH,legacy)
	converted.commit()
	_require(converted.data.board and converted.data.points==20 and FileAccess.file_exists(SCRATCH) and FileAccess.get_sha256(legacy)==before,"legacy retained on v3 migration")
	DirAccess.remove_absolute(SCRATCH)
	store.data.key = State.Key.NONE
	store.data.lure = true
	store.data.retry = true
	file = FileAccess.open(legacy,FileAccess.WRITE)
	file.store_string(JSON.stringify(store.data))
	file.close()
	var refund := State.new()
	refund.load_save(SCRATCH,legacy)
	refund.commit()
	var loaded := State.new()
	loaded.load_save(SCRATCH,legacy)
	_require(loaded.data.points==40 and not loaded.data.lure and not loaded.data.retry and loaded.data.earned==store.data.earned,"legacy refund once")
	DirAccess.remove_absolute(legacy)
	DirAccess.remove_absolute(SCRATCH)
	await _key(KEY_K)
	await _key(KEY_ENTER)
	_require(game.page=="abilities" and not game.state.sprint_enabled and ledger.dash,"camp skills independent")
	await _key(KEY_ENTER)
	await _key(KEY_ESCAPE)
	await _key(KEY_E)
	await _key(KEY_Q)
	await _frames(3)
	_require(not game.bag.slots.has(Items.Id.ROD) and game.bag.drops.size()==1,"dropped rod")
	await _key(KEY_K)
	await _pick(2)
	_require(game.bag.drops.is_empty() and game.bag.slots.count(Items.Id.ROD)==1,"single camp recovery")
	await _catch(1)
	await _slot(1)
	var bait: int = game.bag.held()
	await _key(KEY_F)
	_require(game.bag.current_bait()==bait and game.bag.slots[1]==0,"transfer shellfish to bait")
	await _catch(1)
	var fish = game.angling.creatures[0]
	var id: int = fish.item
	_require(Items.fish_tier(id)>0 and fish.hp>0,"shallow bait catches only live fish")
	await _key(KEY_E)
	_require(not game.bag.slots.has(id),"live fish cannot enter inventory")
	await _show("live")
	await _slot(0)
	await _key(KEY_1)
	for i in 7:
		await _aim(fish.node.position+Vector3.UP*.26)
		await _bite()
		await _frames(24)
		if fish.hp==0:
			break
	await _aim(fish.node.position+Vector3.UP*.24)
	await _key(KEY_E)
	_require(game.bag.slots.has(id) and game.angling.creatures.is_empty(),"defeated fish picked once")
	await _go(1)
	await _slot(game.bag.slots.find(id))
	await _throw()
	_require(ledger.points==game.bag.value(id),"direct fish delivery")
	await _go(4)
	var mark: Vector3 = game.body.position+Vector3(0,0,1.85)
	mark.y = game.floor_at(mark)+.06
	# §07 regen would move health inside these exact-value windows; keep satiety under the floor.
	game.life.hunger = 40.
	for variant in [Items.Id.FISH_SILVER,Items.Id.FISH_BLUE]:
		var hp: float = game.life.health
		game.angling.spawn(variant,mark)
		await _frames(330)
		_require(game.angling.creatures.is_empty() and hp==game.life.health,"harmless escape "+str(variant))
	for variant in [Items.Id.FISH_RED,Items.Id.FISH_GOLD]:
		var hp: float = game.life.health
		game.angling.spawn(variant,mark)
		var active = game.angling.creatures[0]
		await _aim(mark+Vector3.UP*.24)
		await _frames(118)
		await _show("ring" if variant==Items.Id.FISH_RED else "marks")
		await _frames(68)
		_require(is_equal_approx(hp-game.life.health,9. if variant==Items.Id.FISH_RED else 13.),"one damage per pulse "+str(variant))
		game.angling._remove(active)
	await _go(0)
	game.bag.receive(Items.Id.TREE_FRUIT)
	await _slot(game.bag.slots.find(Items.Id.TREE_FRUIT))
	await _walk(Vector3(39.4,1.69,-6.24),2.02)
	await _spot("bait")
	_require(game.bag.current_bait()==Items.Id.BAIT_BEGINNER,"fruit makes island bait")
	game.bag.receive(Items.Id.RABBIT)
	game.bag.receive(Items.Id.CRAB)
	var old: int = ledger.points
	game.bag.cook(true)
	_require(ledger.points==old and game.bag.held()==Items.Id.MIX_BOX,"cooking never credits points")
	await _go(1)
	await _slot(game.bag.slots.find(Items.Id.MIX_BOX))
	await _throw()
	await _frames(30)
	_require(ledger.points==old+28,"mixed meal one payment")
	await _key(KEY_G)
	await _frames(45)
	var leafy := 0
	var fruiting := 0
	var all_local := true
	for batch in scene.get_node("Island").get_children():
		if batch.name.begins_with("WildHedge_"):
			leafy += batch.multimesh.instance_count
		elif batch.name.begins_with("BerryHedge_"):
			fruiting += batch.multimesh.instance_count
		else:
			continue
		all_local = all_local and batch.material_override==game.camp.hedge_shader
	_require(all_local and leafy==60 and fruiting==30,"all 90 hedges share the local walker")
	var terrain_mat: ShaderMaterial = scene.voyage.ground
	var hedge_mat: ShaderMaterial = game.camp.hedge_shader
	_require(hedge_mat.shader!=terrain_mat.shader and terrain_mat.get_shader_parameter("grain")!=null
		and hedge_mat.get_shader_parameter("grain")==terrain_mat.get_shader_parameter("grain"),
		"hedges use a separate shader and share the island grain texture")
	await _show("grove")
	var den = game.life.dens[0]
	for other in game.life.dens:
		if other.home.distance_to(game.body.position)<den.home.distance_to(game.body.position):
			den = other
	await _walk(den.home,.64)
	await _frames(61)
	var center: Vector3 = game.camp.hedge_shader.get_shader_parameter("walker_center")
	_require(center.distance_to(game.body.position+Vector3.UP*.74)<.1 and center.distance_to(den.home)<1.38 and den.who.visible,"animal remains inside faded hedge")
	await _aim(den.who.position+Vector3.UP*.23)
	await _frames(26)
	await _show("den")
	await _key(KEY_TAB)
	await _frames(18)
	await _show("den_third")
	_require(den.who.visible and not game.body.first_person,"third-person animal remains visible")
	await _key(KEY_TAB)
	await _go(9)
	await _show("steps")
	for equipment in [1,2]:
		await _boot(true)
		game.data.points = 50
		game.data.melee = -1
		game.data.key = 0
		game.data.retry = false
		game.data.lure = false
		game.bag.slots.fill(0)
		game.camp.refresh()
		await _walk(game.SEATS[game.SHOP_SEAT],2.1)
		await _spot("buy"+str(equipment))
		_require(ledger.melee==equipment,"alternate paid display "+str(equipment))
		await _go(3)
		var summit: Vector3 = game.body.position
		await _key(KEY_ESCAPE)
		_require(not ledger.retry and not ledger.lure,"withdraw requires no summons")
		_require(game.duel.kind<0 and game.body.position.distance_to(summit)<.5,"summit withdrawal stays on the mountain")
		await _go(0)
		await _go(3)
		await _battle(0)
		_require(ledger.key==State.Key.GROUND and not ledger.retry,"alternate summit clear")
	scene.queue_free()
	await process_frame
	await _bench_shop()
	scene.queue_free()
	await create_timer(.45,true,false,true).timeout
	print("ISLAND-OPTIONS-CHECK PASS")
	quit(0)


func _bench_shop() -> void:
	await _boot()
	await _walk(game.SEATS[game.SHOP_SEAT],2.1)
	var bag = game.bag
	ledger.points = 9
	await _spot("buy1")
	_require(ledger.points==9 and not bag.carries(Items.Id.WOODEN_STICK),"short funds keep balance")
	ledger.points = 90
	var expected := [Items.Id.FIELD_KNIFE,Items.Id.FIELD_KNIFE,Items.Id.WOODEN_STICK,Items.Id.BASEBALL_BAT]
	for i in [0,0,1,2,2]:
		await _spot("buy"+str(i))
	_require(ledger.points==20 and bag.slots==expected and bag.overflow==Items.Id.BASEBALL_BAT,"repeat and mix bench gear through temporary hand")
	await _spot("buy1")
	_require(ledger.points==20 and bag.slots==expected and bag.overflow==Items.Id.BASEBALL_BAT,"full hands keep points and gear")
	var count := 0
	for entry in game.camp.props:
		if entry.key in ["buy0","buy1","buy2"]:
			var model: Node3D = entry.node
			var tilt := model.basis.y.normalized().y
			_require(model.is_visible_in_tree() and model.position.distance_to(game.SEATS[game.SHOP_SEAT])<1.0
				and tilt>.7 and tilt<.98,"leaning permanent "+entry.key)
			count += 1
	_require(count==3,"one display per bench product")
	await _boot(true)
	_require(ledger.points==20 and game.bag.slots==expected and game.bag.overflow==Items.Id.BASEBALL_BAT,"copies survive isolated reload")
	game.body.position=Vector3(38.66,1.65,-5.27)
	await _frames(12)
	await _spot("seat"+str(game.SHOP_SEAT))
	_require(game.rest==game.SHOP_SEAT and ledger.points==20,"rest beside stocked bench")
