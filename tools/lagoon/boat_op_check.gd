extends "res://tools/lagoon/island_check.gd"
## Work Order 07 Batch 1 verification:
## - Isolated OP test mode (04)
## - Free deck walk, bow walk, off-berth Q protection, water jump & swim-climb, shark-fight boarding (01)
## - Wood canoe hull durability, sinking, no ghost climb, save persistence, camp resummon without duplication (02)
const Canoe := preload("res://scripts/vehicles/canoe.gd")
const PROBE_SAVE := "user://op_isolation_probe_v1.json"


func _run() -> void:
	await _test_op_isolation_and_presets()
	await _test_deck_walk_swim_climb_and_q()
	await _test_shark_fight_boarding()
	await _test_hull_sink_reload_and_resummon()
	game.op.apply("op_boat")
	await _frames(8)
	await _key(KEY_E)
	await _frames(12)
	await _slot(3)
	await _key(KEY_Q)
	_require(game.skiff.mode==1 and game.bag.drops.size()==1,"moored Q places cargo without disembarking")
	var landing: Vector3 = game.skiff.boat.to_global(Vector3(.5,Canoe.DECK_HEIGHT+.10,-1.))
	game.angling.spawn(Items.Id.MOONFIN,landing)
	game.angling.damage_catch(game.angling.creatures.back(),99)
	await _frames(24)
	game.skiff.sit_to_row()
	await _frames(5)
	_require(game.skiff.mode==2 and game.angling.creatures.is_empty() and game.bag.drops.size()==2 and game.bag.drops.back().has("deck"),"uncollected defeated moonfin stays on board")
	if is_instance_valid(scene):
		scene.queue_free()
		await _frames(6)
	for suffix in ["", ".previous", ".pending"]:
		if FileAccess.file_exists(PROBE_SAVE + suffix):
			DirAccess.remove_absolute(PROBE_SAVE + suffix)
	print("BOAT-OP-CHECK ", "FAIL" if bad else "PASS")
	quit(1 if bad else 0)


func _test_op_isolation_and_presets() -> void:
	# Write a known normal save snapshot and prove OP never alters it.
	var probe = game_state_sample()
	probe.path = PROBE_SAVE
	probe.data.points = 17
	probe.data.boat = false
	probe.commit()
	var before_sha := FileAccess.get_sha256(PROBE_SAVE)

	await _boot()
	game.state.path = PROBE_SAVE
	await _key(KEY_KP_MULTIPLY)
	await _frames(3)
	_require(game.page == "op" and game.op.active and game.state.path == "", "Numpad * opens OP and detaches save path")

	await _test_lake_combat()
	await _test_lake_pistol()

	# Other presets, HP/hunger cycles and reset.
	game.op.apply("op_crab")
	await _frames(6)
	_require(game.state.level() == 1 and game.data.boat and not game.state.crab_won and game.bag.current_bait() == Items.Id.TIDE_SEAL, "OP preset 2 crab ready")

	game.data.gift = true
	game.data.rabbits = 10
	game.op.apply("op_cabin")
	await _frames(6)
	_require(game.state.level() == 0 and game.data.key == game.State.Key.HELD and not game.lodge.visible, "OP preset 4 cabin drop ready")

	_require(game.bag.current_bait() == 0 and not game.data.gift and game.data.rabbits == 0 and game.state.path.is_empty(), "switching preset clears seal and test rewards")
	game.op.apply("op_grill")
	await _frames(6)
	_require(game.state.level() == 1 and game.lodge.visible and game.bag.slots.has(Items.Id.CRAB) and game.bag.slots.has(Items.Id.RABBIT), "OP preset 5 grill ingredients ready")

	game.op.apply("op_hp")
	_require(is_equal_approx(game.life.health, 70.0), "OP HP adjustment works")
	game.op.apply("op_hunger")
	var hunger_after_1: float = game.life.hunger
	game.op.apply("op_hunger")
	_require(not is_equal_approx(hunger_after_1, game.life.hunger), "OP hunger adjustment cycles cleanly")

	game.op.apply("op_boat")
	await _frames(6)
	_require(game.data.boat and not game.skiff.boat.sunk and is_equal_approx(game.skiff.boat.hull, 100.0), "OP preset 1 boat unlocked at pier")

	game.bag.receive(Items.Id.MEAL_FRUIT_SEAFOOD, {"fruit": 1, "seafood": 2})
	game.data.points = 9999
	game.op.apply("op_reset")
	await _frames(6)
	_require(game.op.last_preset == "op_boat" and game.data.boat, "OP reset restores active preset")
	_require(game.bag.overflow == 0 and game.bag.meal_needs.is_empty() and game.data.points == 40, "reset clears extra hand and restores preset points")
	game.state.commit()
	var after_sha := FileAccess.get_sha256(PROBE_SAVE)
	_require(before_sha == after_sha, "OP mode never writes or pollutes normal save")


func _test_lake_combat() -> void:
	var row: int = game.choices.map(func(entry): return entry[2]).find("op_live_lake")
	_require(row>=0, "lake fight available on OP home")
	if row<0:
		return
	await _pick(row)
	await _frames(6)
	var duel = game.duel
	_require(game.page=="" and duel.kind==1 and duel.hp==duel.VITALITY[1] and game.life.health==100., "full health lake fight from OP shortcut")
	if duel.kind!=1:
		return
	_require(game.ride and game.board.visible and not game.water.beached and game.skiff.mode==0 and duel.combat.player.on_water(), "player on board facing a water encounter")
	var delta: Vector3 = duel.actor.position-game.body.position
	_require(absf(delta.length()-8.5)<.1 and -game.cam.basis.z.dot(delta.normalized())>.95, "lake opener in view at 8.5 metres")
	_require(game.bag.held_claw()==1 and game.life.selected==3 and game.bag.current_bait()==0, "numbered claw ready without casting")
	await _bite()
	_require(game.claw.sweep_left>0., "equipped claw can swing on first click")
	await _key(KEY_J)
	await _frames(4)
	_require(game.ride and game.bag.held_claw()==1 and game.bag.claws.size()==1 and game.claw.owner_id==0 and duel.hp==duel.VITALITY[1], "J restores full lake fight with one fresh claw")
	var button := InputEventMouseButton.new()
	button.button_index = MOUSE_BUTTON_LEFT
	button.pressed = true
	_send(button)
	await _frames(68)
	_require(game.claw.spraying and duel.hp<duel.VITALITY[1], "holding attack hits the general from the starting position")
	button.pressed = false
	_send(button)
	await _key(KEY_BRACKETRIGHT)
	_require(game.claw.shots.is_empty() and not game.claw.spraying, "changing preset clears claw bubbles")
	await _frames(110)
	_require(game.ride and game.bag.held_claw()==1 and duel.combat.half and duel.combat.player.mode=="blade" and duel.combat.player.breaker!=null, "next scenario opens with lake wave")
	await _key(KEY_J)
	await _frames(4)
	var bay: MeshInstance3D = game.map.get_node("Water")
	_require(duel.combat.player.mode=="cut" and bay.get_instance_shader_parameter("breaker_grid")==Vector4.ZERO and game.bag.held_claw()==1, "restart clears old wave before new windup")
	await _key(KEY_BRACKETLEFT)
	await _frames(4)
	_require(game.op.last_preset=="op_live_lake" and duel.hp==duel.VITALITY[1] and game.ride and game.bag.held_claw()==1 and game.state.path=="", "previous scenario restores detached full fight")


func _test_lake_pistol() -> void:
	await _key(KEY_KP_MULTIPLY)
	var rows: Array = game.choices.map(func(entry): return entry[2])
	var row := rows.find("op_live_lake_pistol")
	_require(game.page=="op" and row>=0,"separate pistol rematch shortcut")
	if row<0:
		return
	for i in posmod(game.index-row,rows.size()):
		await _key(KEY_UP)
	await _key(KEY_ENTER)
	await _frames(6)
	var duel = game.duel
	_require(game.ride and game.board.visible and duel.kind==1 and duel.hp==duel.VITALITY[1] and game.life.health==100., "full lake rematch on surfboard")
	_require(game.state.path=="" and game.state.crab_services() and game.sidearm.equipped()=="charm" and game.bag.held()==Items.Id.PISTOL and game.sidearm.mag==12,"detached pistol rematch starts equipped")
	await _key(KEY_Z)
	await _bite()
	await _frames(6)
	_require(game.sidearm.mag==11 and game.tide_ready==0. and duel.marks.latest!="" and duel.marks.parts[duel.marks.latest].level==1,"first shot pins one round")
	var before_z: float = duel.hp
	await _key(KEY_Z)
	_require(duel.hp==before_z-3. and game.tide_ready>7. and duel.marks.parts.is_empty(),"surfboard detonation deals fixed damage")
	await _key(KEY_J)
	await _frames(5)
	_require(game.op.last_preset=="op_live_lake_pistol" and game.ride and game.bag.held()==Items.Id.PISTOL and game.sidearm.mag==12 and game.tide_ready==0. and duel.marks.parts.is_empty() and duel.hp==duel.VITALITY[1],"J restores magazine and tide without stale marks")
	await _key(KEY_Z)
	game.op.apply("op_live_lake")
	await _frames(5)
	_require(game.bag.held_claw()==1 and not game.state.crab_won and not game.data.charm and game.state.path=="","original claw scenario remains independent")


func _test_deck_walk_swim_climb_and_q() -> void:
	game.op.apply("op_boat")
	await _frames(8)
	var skiff = game.skiff
	var boat: Canoe = skiff.boat

	# Board from pier onto free deck (must NOT snap into seat).
	await _key(KEY_E)
	await _frames(8)
	_require(skiff.mode == 1 and boat.rower_id == 0 and boat.is_over_deck(game.body.position), "board from pier onto free deck")
	var start_local := boat.to_local(game.body.position)

	# Walk forward toward the bow (-Z in boat local space).
	var bow_world := boat.to_global(Vector3(0.0, Canoe.DECK_HEIGHT + 0.1, -1.9))
	await _walk_deck_toward(bow_world, 55)
	var bow_local := boat.to_local(game.body.position)
	_require(skiff.mode == 1 and boat.is_over_deck(game.body.position) and bow_local.z < start_local.z - 0.85, "walk freely to bow on deck (z %.2f -> %.2f)" % [start_local.z, bow_local.z])

	# Pressing E at bow must NOT suck player into stern seat.
	await _key(KEY_E)
	await _frames(5)
	_require(skiff.mode == 1 and boat.rower_id == 0, "E at bow does not grab rowing seat")

	# Walk back to rowing seat and press E -> sit in rowing mode.
	var seat_near := boat.to_global(Vector3(0.0, Canoe.DECK_HEIGHT + 0.1, 0.55))
	await _walk_deck_toward(seat_near, 60)
	await _key(KEY_E)
	await _frames(6)
	_require(skiff.mode == 2 and boat.rower_id == 1, "walk back near seat and sit to row")

	# Row out into open lagoon water (toward inlet) away from MOOR.
	const Rowing := preload("res://tools/lagoon/rowing_inputs.gd")
	_require(await Rowing.steer(self, skiff, [Vector2(23.0, 29.0)]), "rowed out into open lagoon water")
	_require(boat.global_position.distance_to(skiff.MOOR) > 6.0, "rowed away from pier berth")
	# Give a gentle forward push so the boat is actively drifting when we stand up.
	Input.action_press("move_forward")
	await _frames(18)
	Input.action_release("move_forward")

	# While still in ROW off-berth, Shift+Q must refuse disembark with reason and NOT drop anything.
	await _shift_q()
	await _frames(4)
	_require(skiff.mode == 2 and game.bag.drops.is_empty() and game.note.contains("未靠泊"), "off-berth Shift+Q in ROW explains reason without dropping")

	# Stand up while boat is still drifting -> player stays on deck and rides the drift!
	await _key(KEY_E)
	await _frames(22)
	_require(skiff.mode == 1 and boat.rower_id == 0 and boat.is_over_deck(game.body.position), "stand up during drift stays safely on deck")

	# Deck Q places the crab on the moving hull without throwing it overboard.
	await _slot(3)
	_require(game.bag.held() == Items.Id.CRAB, "holding crab on deck")
	await _key(KEY_Q)
	await _frames(6)
	_require(skiff.mode==1 and game.bag.drops.size()==1 and game.bag.drops[0].has("deck"),"Q stows crab on deck")
	if not game.bag.drops.is_empty():
		var cargo: Dictionary = game.bag.drops[0]
		await _frames(20)
		_require(boat.to_local(cargo.node.position).distance_to(cargo.deck)<.06,"cargo follows hull")
		game.bag.pick(cargo)

	# Cast rod from opposite (port) side of deck; pressing Q while casting cancels line without dropping rod.
	await _slot(0)
	var port_deck := boat.to_global(Vector3(-0.55, Canoe.DECK_HEIGHT + 0.1, -0.3))
	await _walk_deck_toward(port_deck, 35)
	await _aim(boat.to_global(Vector3(-6.0, 0.0, -0.3)))
	await _bite()
	await _frames(25)
	_require(game.angling.phase != game.angling.Phase.IDLE, "cast rod from port side of deck")
	await _key(KEY_Q)
	await _frames(5)
	_require(game.angling.phase == game.angling.Phase.IDLE and skiff.mode == 1 and game.bag.held() == Items.Id.ROD and game.bag.drops.is_empty(), "Q during cast cancels line without disembarking or dropping rod")

	# Jump off the gunwale into open lagoon water -> boat must NOT reset to MOOR!
	var boat_before_jump := boat.global_position
	var side_water := boat.to_global(Vector3(-3.2, 0.2, 0.0))
	var jump_dir: Vector3 = (side_water - game.body.position).slide(Vector3.UP).normalized()
	game.cam.rotation.y = atan2(-jump_dir.x, -jump_dir.z)
	Input.action_press("move_forward")
	Input.action_press("jump")
	await _frames(6)
	Input.action_release("jump")
	await _frames(55)
	Input.action_release("move_forward")
	_require(skiff.mode == 0 and game.body.position.y < -0.15, "jumped freely off deck into water")
	_require(boat.global_position.distance_to(skiff.MOOR) > 3.5 and boat.global_position.distance_to(boat_before_jump) < 5.0, "jumping into water never resets boat to pier")

	# Verify jumping cleanly out of the water surface (e.g. onto rocks/shore) and no mid-air double jump.
	await _frames(20)
	var pre_jump_y: float = game.body.position.y
	var peak_y := pre_jump_y
	var exited_swim := false
	Input.action_press("jump")
	await physics_frame
	Input.action_release("jump")
	for i in 48:
		await physics_frame
		peak_y = maxf(peak_y, game.body.position.y)
		if game.body.position.y > 0.1 and not game.body.swimming:
			exited_swim = true
		if i == 12:
			# Mid-air jump press above water must NOT double-jump.
			var vy_before: float = game.body.velocity.y
			Input.action_press("jump")
			await physics_frame
			Input.action_release("jump")
			_require(game.body.velocity.y <= vy_before + 0.1, "no mid-air double jump above water")
	_require(peak_y > 0.50 and exited_swim, "water surface jump clears rocks/shore (y %.2f -> peak %.2f)" % [pre_jump_y, peak_y])
	await _frames(20)

	# Swim back alongside the floating canoe and climb back aboard without any pier!
	for i in 120:
		if skiff.is_water_climb(game.body.position):
			break
		var to_boat: Vector3 = (boat.global_position - game.body.position).slide(Vector3.UP)
		game.cam.rotation.y = atan2(-to_boat.x, -to_boat.z)
		Input.action_press("move_forward")
		await physics_frame
	Input.action_release("move_forward")
	await _frames(6)
	_require(skiff.is_water_climb(game.body.position) and game.prompt == "爬回木舟", "water climb prompt available alongside unsunk boat")
	await _key(KEY_E)
	await _frames(8)
	_require(skiff.mode == 1 and boat.rower_id == 0 and boat.is_over_deck(game.body.position), "climbed from water onto free deck (not sucked into seat)")

	# Verify water climb works cleanly from ALL 4 sides (stern transom, bow, port, starboard) even at -0.70 swim depth!
	for side_case in [
		["stern", Vector3(0.0, -0.70, 3.35)],
		["bow", Vector3(0.0, -0.70, -3.35)],
		["port", Vector3(-2.35, -0.70, 0.0)],
		["starboard", Vector3(2.35, -0.70, 0.0)],
	]:
		skiff.step_off_deck()
		game.body.position = boat.to_global(side_case[1])
		game.body.velocity = Vector3.ZERO
		game.breath = 2.0
		await _frames(4)
		_require(skiff.mode == 0 and skiff.is_water_climb(game.body.position) and game.prompt == "爬回木舟", "water climb available from " + side_case[0])
		await _key(KEY_E)
		await _frames(5)
		_require(skiff.mode == 1 and boat.is_over_deck(game.body.position) and is_equal_approx(game.breath, 10.0), "climbed onto deck from " + side_case[0])

	# Verify locked boat in water gives clear feedback instead of silent failure.
	skiff.step_off_deck()
	game.data.boat = false
	game.body.position = boat.to_global(Vector3(0.0, -0.70, 3.2))
	game.body.velocity = Vector3.ZERO
	await _frames(4)
	_require(game.prompt == "未解锁木舟", "locked boat in water shows prompt")
	await _key(KEY_E)
	await _frames(3)
	_require(skiff.mode == 0 and game.note.contains("钳将军"), "locked boat in water gives unlock notice")
	game.data.boat = true

	# Dock back near pier while holding an item and press Shift+Q -> disembark cleanly keeping item.
	boat.global_position = skiff.MOOR + Vector3.UP * 0.16
	boat.linear_velocity = Vector3.ZERO
	boat.angular_velocity = Vector3.ZERO
	game.body.position = boat.boarding.global_position
	await _frames(8)
	await _slot(3)
	await _shift_q()
	await _frames(6)
	_require(skiff.mode == 0 and game.body.position.distance_to(skiff.PIER) < 1.2 and game.bag.slots.has(Items.Id.CRAB) and game.bag.drops.is_empty(), "moored Shift+Q disembarks cleanly while keeping held item")


func _test_shark_fight_boarding() -> void:
	game.op.apply("op_shark")
	await _frames(8)
	var skiff = game.skiff
	var boat: Canoe = skiff.boat
	_require(skiff.mode == 1 and boat.global_position.z >= 54.0, "OP preset 3 starts on deep-sea deck")
	for i in 140:
		if game.duel.kind == 2:
			break
		await physics_frame
	_require(game.duel.kind == 2, "shark fight active on deck")

	# Sit to row and stand up mid-shark-fight.
	await _key(KEY_E)
	await _frames(5)
	_require(skiff.mode == 2, "sit to row during shark fight")
	await _key(KEY_E)
	await _frames(6)
	_require(skiff.mode == 1 and boat.rower_id == 0, "stand up during shark fight")

	# Fall into water mid-fight and climb right back onto the boat.
	game.body.position = boat.to_global(Vector3(-1.75, -0.60, 0.0))
	game.body.velocity = Vector3.ZERO
	await _frames(6)
	_require(skiff.mode == 0 and skiff.is_water_climb(game.body.position), "in water next to boat during shark fight")
	await _key(KEY_E)
	await _frames(6)
	_require(skiff.mode == 1 and boat.is_over_deck(game.body.position) and game.duel.kind == 2, "climbed back aboard during active shark fight")
	game.duel.clear()


func _test_hull_sink_reload_and_resummon() -> void:
	# Test full hull -> miss (0) -> hit (-30) -> critical (10) -> sink (0) -> reload persistence -> resummon.
	await _boot()
	var skiff = game.skiff
	var boat: Canoe = skiff.boat
	ledger.key = game.State.Key.USED
	game.state.crab_won = true
	ledger.rod = true
	ledger.sidearm = true
	ledger.points = 35
	game.bag.slots.assign([Items.Id.ROD, Items.Id.PISTOL, Items.Id.CRAB, Items.Id.BERRY])
	game.bag.sync()
	game.state.commit()

	# Place boat offshore with player aboard.
	boat.global_position = Vector3(24.0, 0.16, 30.0)
	boat.linear_velocity = Vector3.ZERO
	skiff.board_onto_deck(boat.boarding.global_position)
	await _frames(6)
	_require(is_equal_approx(boat.hull, 100.0) and not boat.sunk, "initial hull 100")

	# Miss (0 damage) never reduces hull.
	_require(not game.damage_boat(0.0, "miss") and is_equal_approx(boat.hull, 100.0), "bite miss deals 0 hull damage")

	# Three heavy bites: 100 -> 70 -> 40 -> 10 (critical).
	_require(not game.damage_boat(30.0, "bite1") and is_equal_approx(boat.hull, 70.0), "1st heavy bite -> 70 hull")
	_require(not game.damage_boat(30.0, "bite2") and is_equal_approx(boat.hull, 40.0), "2nd heavy bite -> 40 hull")
	_require(not game.damage_boat(30.0, "bite3") and is_equal_approx(boat.hull, 10.0) and boat.is_critical_hull(), "3rd heavy bite -> 10 critical hull")

	# 4th heavy bite sinks boat!
	_require(game.damage_boat(30.0, "bite4"), "4th heavy bite sinks canoe")
	await _frames(6)
	_require(boat.sunk and is_equal_approx(boat.hull, 0.0) and not boat.visible and boat.collision_layer == 0, "sunk canoe hidden and collision disabled")
	_require(skiff.mode == 0 and game.body.position.y < -0.15 and not boat.is_over_deck(game.body.position), "player dropped into water (cannot stand on air)")
	_require(not skiff.can_board_now(game.body.position) and not skiff.is_water_climb(game.body.position), "cannot climb onto sunk canoe")
	_require(not game.damage_boat(30.0, "overkill"), "extra bite on sunk canoe ignored")
	_require(ledger.boat and game.state.crab_won and ledger.points == 35 and game.bag.slots.has(Items.Id.PISTOL) and game.bag.slots.has(Items.Id.CRAB), "sinking keeps unlock, points and Island-1 personal inventory")

	# Reload save while sunk -> boat stays sunk (not magically revived, no duplicate).
	await _boot(true)
	skiff = game.skiff
	boat = skiff.boat
	_require(ledger.boat and game.state.boat_sunk and boat.sunk and not boat.visible, "sunk state persists across save reload")

	# Go to pier, resummon boat with E (no Crab re-fight, no duplicate boat, no re-awarded receipt).
	game.data.receipt = false
	await _go(2)
	await _frames(4)
	_require(game.prompt == "重新召出木舟", "pier shows resummon prompt when sunk")
	var canoes_before := _count_canoes(scene)
	await _key(KEY_E)
	await _frames(8)
	_require(not boat.sunk and is_equal_approx(boat.hull, 100.0) and boat.visible and boat.collision_layer == Canoe.HULL_LAYER, "pier E resummons intact canoe")
	_require(_count_canoes(scene) == canoes_before and not game.data.receipt and not game.state.boat_sunk, "resummon does not duplicate boat or re-issue first-win proof")

	# Immediately board & row out again to confirm resummoned canoe is fully playable.
	await _key(KEY_E)
	await _frames(5)
	await _key(KEY_E)
	await _frames(5)
	_require(skiff.mode == 2 and boat.rower_id == 1, "resummoned canoe immediately drivable")
	Input.action_press("move_forward")
	await _frames(35)
	Input.action_release("move_forward")
	_require(boat.global_position.distance_to(skiff.MOOR) > 1.5, "resummoned canoe sails away cleanly")


func _walk_deck_toward(target: Vector3, max_frames: int) -> void:
	for i in max_frames:
		var delta: Vector3 = (target - game.body.position).slide(Vector3.UP)
		if delta.length() < 0.28:
			break
		game.cam.rotation.y = atan2(-delta.x, -delta.z)
		Input.action_press("move_forward")
		await physics_frame
	Input.action_release("move_forward")
	await _frames(6)


func _count_canoes(node: Node) -> int:
	var n := 1 if node is Canoe else 0
	for c in node.get_children():
		n += _count_canoes(c)
	return n


func game_state_sample():
	var s = preload("res://assets/岛屿/lagoon_island/island_state.gd").new()
	return s
