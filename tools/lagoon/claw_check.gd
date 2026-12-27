extends SceneTree
## Work order 08 A2. No player slot paths. Cast at the real grotto spring first.
const Items := preload("res://scripts/prototype/shore_items.gd")
const I := Items.Id
const State := preload("res://assets/岛屿/lagoon_island/island_state.gd")
const STORE := "user://a2_claw_check.json"
const POOL := Vector3(-30.4,10.04,-26.)
var g
var a
var b
var failed := false
var events := {}


func _initialize() -> void:
	call_deferred("_run")


func check(ok: bool, label: String) -> void:
	print("E1 ",label," ","PASS" if ok else "FAIL")
	failed = failed or not ok


func _frames(n: int) -> void:
	for i in n: await physics_frame


func press(down: bool, pad := false) -> void:
	var button := InputEventJoypadButton.new()
	button.button_index = JOY_BUTTON_X
	button.pressed = down
	var mouse := InputEventMouseButton.new()
	mouse.button_index = MOUSE_BUTTON_LEFT
	mouse.pressed = down
	g.action(g.controls.adapt_event(button if pad else mouse))


func start_at(at: Vector3) -> void:
	a.reset()
	g.life.equip(0)
	a._launch()
	a.pos = at
	a._impact()


func finish() -> void:
	a._bite()
	a.press(true)
	a.update(.62)


func reload_pack() -> void:
	b.sync(false)
	var state := State.new()
	state.inventory = g.state.inventory.duplicate(true)
	state.path = STORE
	check(state.commit(),"isolated inventory write")
	var saved := State.new()
	saved.load_save(STORE,"")
	check(not saved.write_locked and saved.schema_version==State.SCHEMA_VERSION,"read equipment schema")
	g.state.inventory = saved.inventory
	b.reload_from_state(false)


func legacy_round_trips() -> void:
	# Keep the pre-A2 IDs literal so the fixture also catches accidental renumbering.
	var base := {"pole":true,"points":17,"earned":20,"melee":1,"lure":false,"retry":false,
		"key":3,"sidearm":false,"rod":false,"board":false,"boat":false,"pass":false,
		"sea":0,"land":0,"creel":0,"game":0,"caught":1,"rabbits":0,"gift":false,
		"deaths":0,"receipt":false,"charm":false,"dash":true,"seconds":3}
	for version in range(1,9):
		var old := base.duplicate(true)
		old.schema_version = version
		if version>=2:
			old.inventory = {"slots":[1,8,41,0],"bait":[44,0,0,0,0,0],"counts":[2,0,0,0,0,0],
				"active":0,"dropped":[[43,4.,1.,9.]],"overflow":0}
		if version>=6:
			old.inventory.slots[3] = 54
			old.cooking = {"cooking_meal_id":54,"cook_elapsed":4.5,"staged_items":[],
				"orders":[{"uid":12,"meal_id":54,"need":{"fruit":1,"meat":1}},
				{"uid":13,"meal_id":55,"need":{"fruit":2,"seafood":2}}]}
		if version>=7:
			old.inventory.meal_needs = {"3":{"fruit":1,"meat":1}}
			old.cooking.batch_need = {"fruit":1,"meat":1}
		State.Store.atomic_write_json(STORE,old)
		var data := State.new()
		data.load_save(STORE,"")
		var valid: bool = not data.write_locked and data.schema_version==version and data.data.points==17
		var saved_inventory: Dictionary = JSON.parse_string(JSON.stringify(old.get("inventory",{})))
		var saved_cooking: Dictionary = JSON.parse_string(JSON.stringify(old.get("cooking",{})))
		valid = valid and data.commit()
		data.load_save(STORE,"")
		valid = valid and data.schema_version==State.SCHEMA_VERSION and data.inventory==saved_inventory and data.cooking==saved_cooking
		check(valid,"legacy round trip v%d"%version)


func exercise_cast() -> void:
	check(g.op.active and g.state.path=="" and b.current_bait()==I.TIDE_SEAL,"isolated OP start")
	check(a.cave_water(POOL) and a.cave_water(Vector3(-30.4,9.812,-12.)),"vault and inner stream")
	check(not a.cave_water(Vector3(-30.4,9.736,-8.)) and not a.cave_water(POOL+Vector3.UP*20.),"outside pool and summit")
	check(not a.cave_water(Vector3.ZERO) and not a.cave_water(Vector3(24.,.08,62.)),"lake and open sea excluded")
	g.map.set_meta("island_id",2)
	check(not a.cave_water(POOL),"second island excluded")
	g.map.remove_meta("island_id")
	var shore: Vector3 = g.body.position
	a._launch()
	a.pos = Vector3(0,72.,0)
	a.clock = 3.5
	a.update(.02)
	a.update(.4)
	check(a.phase==a.Phase.IDLE and b.bait.counts[0]==3 and g.tides.can_call(),"dry cast spends nothing")
	start_at(POOL)
	a.reset()
	check(a.foam==null and b.bait.counts[0]==3 and b.claw_serial==0,"withdrawn cast preserves equipment")
	g.body.position = g.HOME
	start_at(POOL)
	check(a.cave_cast,"outside angler casts inside")
	g.body.position = shore
	start_at(Vector3(28.5,.08,15.3))
	check(not a.cave_cast and a.phase==a.Phase.WAITING,"inside angler casts outside")
	a.press(true)
	a.update(.36)
	check(b.bait.counts[0]==3 and g.tides.can_call(),"early reel preserves seal and no summon")
	start_at(POOL)
	a._bite()
	a.update(2.9)
	a.update(.4)
	check(b.bait.counts[0]==3 and b.claw_serial==0,"miss preserves seal")
	start_at(POOL)
	b.bait.active = -1
	finish()
	check(b.bait.counts[0]==3 and b.claw_serial==0,"changed bait cancels")
	a.reset()
	start_at(POOL)
	a._bite()
	check(not a.cave_cast and a.seal_slot<0 and a.catch_id!=0,"standard cave fishing")
	a.reset()
	b.bait.active = 0
	start_at(POOL)
	g.state.write_locked = true
	finish()
	g.state.write_locked = false
	check(b.claw_serial==0 and b.bait.counts[0]==3,"read only state protects seal")
	g.tides.stage = g.tides.Stage.ROAM
	start_at(POOL)
	check(a.cave_cast and a.phase==a.Phase.WAITING,"cave bypasses active general")
	a.reset()
	g.tides.stage = g.tides.Stage.ABSENT
	press(true)
	await _frames(3)
	press(false)
	for i in 180:
		if a.phase==a.Phase.BITE: break
		await physics_frame
	check(a.phase==a.Phase.BITE and a.cave_cast and a.caught!=null and a.foam!=null,"live cast hooks the claw")
	press(true)
	press(false)
	await _frames(42)
	check(b.held_claw()==1 and b.bait.counts[0]==2 and a.creatures.is_empty(),"one seal one claw and no fish")
	var previous: int = a.cast_id
	a._land(previous)
	start_at(POOL)
	a._bite()
	a.press(true)
	a._land(previous)
	check(b.claw_serial==1 and b.bait.counts[0]==2,"duplicate and stale callbacks ignored")
	a.update(.62)
	check(b.claw_serial==2 and b.held_claw()==2 and b.bait.counts[0]==1,"repeat catch")
	reload_pack()
	check(b.saved_claw_slot==2 and b.claws["2"]==2,"held serial recorded")
	start_at(POOL)
	finish()
	check(b.claw_serial==3 and b.held_claw()==3 and b.claws.size()==3 and b.current_bait()==0,"third catch after reload")
	check(not g.state.crab_won and not g.data.boat and not g.data.charm and not g.data.receipt and not g.data.sidearm and g.data.melee<0,"no progression grants")
	b.bait.add(I.TIDE_SEAL,2)
	start_at(POOL)
	g.body.position = Vector3(197.,82.,191.)
	finish()
	check(b.bait.counts[0]==2 and b.drops.is_empty(),"no safe ground keeps seal")
	g.body.position = shore
	start_at(POOL)
	finish()
	check(b.bait.counts[0]==1 and b.drops.size()==1 and b.drops[0].uid==4,"full bar lands on safe ground")
	reload_pack()
	check(b.drops.size()==1 and b.drops[0].uid==4,"ground serial survives reload")
	b.recall()
	check(b.drops.is_empty() and b.held_claw()==4,"recall only one instance")
	b.throwing = 0.
	b.release()
	check(b.drops.size()==1 and b.drops[0].uid==4,"dropped hand keeps serial")
	b.pick(b.drops[0])
	check(b.held_claw()==4 and b.drops.is_empty(),"retrieve same claw")
	b.store_claw() # Legacy hook. New grill slots are covered by grill_check.
	check(b.claw_rack==[4] and b.claws.size()==3,"rack owns only staged claw")
	b.recall()
	check(b.claw_rack==[4] and b.overflow==0,"recall skips rack")
	reload_pack()
	check(b.return_claw(4) and not b.return_claw(4) and b.held_claw()==4,"rack return once across reload")
	b._swap(Vector2i(0,1),Vector2i(0,3),Vector2i(I.TIDE_CLAW,I.TIDE_CLAW))
	check(b.claws["1"]==3 and b.claws["3"]==1,"swap identical weapons by serial")
	b.sync(false)
	var broken: Dictionary = g.state.inventory.duplicate(true)
	broken.claw_rack = [1]
	check(not State._valid_equipment(broken),"duplicate serial refused")
	broken.claw_rack = []
	broken.claw_serial += 1
	check(not State._valid_equipment(broken),"lost serial refused")
	b.store_claw()
	b.insert_item(I.BERRY)
	var cooking = g.camp.cooking
	cooking.cooking_meal_id = I.MEAL_FRUIT_BBQ
	cooking.cook_elapsed = cooking.COOK_SECONDS-.05
	cooking.tick(.1)
	check(b.claw_rack==[4] and cooking.is_ready(),"unclaimed equipment retained beside full pack")
	b.take()
	b.sync()
	cooking.apply_menu("grill_claw_4")
	check(b.held_claw()==4 and b.claw_rack.is_empty(),"retrieve through grill menu")
	b.store_claw()
	cooking.ready_meal_id = 0
	cooking.cooking_meal_id = I.MEAL_FRUIT_BBQ
	cooking.cook_elapsed = cooking.COOK_SECONDS-.05
	cooking.tick(.1)
	check(b.held_claw()==4 and b.claw_rack.is_empty(),"automatic return at completion")


func exercise_targets() -> void:
	var center := Vector3(-29.,13.,-26.)
	for offset in [Vector3(-2.,0,-2.),Vector3(2.,0,-2.),Vector3.BACK*2.,Vector3.FORWARD*6.]:
		a.spawn(I.FISH_GOLD,center+offset-Vector3.UP*.24)
	var before: int = a.creatures[0].hp
	var dir := Vector3.FORWARD
	g.claw._targets(center,center+dir*4.,dir,true)
	check(a.creatures[0].hp<before and a.creatures[1].hp<before and a.creatures[2].hp==before and a.creatures[3].hp==before,"wide sweep only hits forward targets in reach")
	var prev: int = a.creatures[3].hp
	g.claw._targets(center,center+dir*7.,dir,false)
	check(a.creatures[3].hp==prev-g.claw.BUBBLE_POWER,"bubble segment hits once")
	for catch_item in a.creatures.duplicate():
		a._remove(catch_item)
	var block := StaticBody3D.new()
	g.add_child(block)
	block.position = center+dir
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	block.add_child(shape)
	await _frames(2)
	check(not g.claw._touches(center,center+dir*3.,dir,center+dir*2.,.2,true),"rock blocks sweep")
	check(not g.claw._touches(center,center+dir*3.,dir,center+dir*2.,.2,false),"rock blocks bubble")
	block.queue_free()


func exercise_combat() -> void:
	await _frames(8)
	press(true)
	await _frames(5)
	press(false)
	await _frames(48)
	check(events.get(&"claw_sweep",0)==1 and not events.has(&"claw_bubble"),"tap performs one sweep")
	press(true,true)
	await _frames(100)
	press(false,true)
	var fired: int = events.get(&"claw_bubble",0)
	check(fired>=6 and g.claw.shots.size()<=10 and not g.claw.spraying,"held pad sprays bounded bubbles")
	await _frames(80)
	check(events.get(&"claw_bubble",0)==fired and events.get(&"claw_sweep",0)==1 and g.claw.shots.is_empty(),"release stops fire without swing")
	press(true)
	await _frames(25)
	g.menu("pause")
	check(not g.claw.spraying,"menu ends stream")
	g._close()
	press(false)
	press(true)
	await _frames(25)
	b.select_slot(1)
	check(not g.claw.spraying and b.held_claw()==3,"swap cancels even with same type")
	press(true)
	await _frames(25)
	g.claw._notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(not g.claw.spraying,"focus loss ends stream")
	press(true,true)
	await _frames(22)
	check(g.claw.spraying,"held pad enters stream before knockout")
	g.die()
	check(not g.claw.spraying and g.claw.shots.is_empty(),"knockout clears spray")
	g.op.apply("op_boat")
	check(b.claws.is_empty() and b.claw_rack.is_empty() and g.state.path=="","clean preset change")


func exercise_patrol(spray: bool) -> void:
	g.op.apply("op_live_night")
	b.slots[3] = 0
	b.bait.add(I.TIDE_SEAL)
	b.bait.active = b.bait.items.find(I.TIDE_SEAL)
	check(b.catch_claw(b.bait.active) and b.held_claw()==1,"claw equipped for night patrol")
	var tide = g.tides
	await _frames(15)
	var crab: Node3D = tide.crab
	for i in 910:
		if tide.stage==tide.Stage.ROAM:
			break
		await physics_frame
	check(tide.stage==tide.Stage.ROAM and g.duel.kind<0,"natural crab available for first contact")
	var center := crab.position+Vector3.UP*1.12
	tide.neutral_goal = crab.position
	tide.recover = tide.age+5.
	var at := crab.position+Vector3.FORWARD*(7. if spray else 3.4)
	at.y = g.floor_at(at)+.04
	g.body.position = at
	await _frames(8)
	g.cam.look_at(center)
	var eye: Vector3 = g.controls.eye()
	var dir := eye.direction_to(center)
	check(not g.claw._targets(eye,eye+dir,dir,false) and g.duel.kind<0,"short bubble segment cannot start combat")
	press(true)
	await _frames(31 if spray else 4)
	press(false)
	if spray:
		check(g.duel.kind<0 and g.claw.shots.size()==2,"two bubbles travel before engagement")
		g.cam.rotate_y(PI)
	for frame in 42:
		if g.duel.kind==1:
			break
		await physics_frame
	check(g.duel.kind==1 and tide.stage==tide.Stage.FIGHT and g.duel.actor==crab and tide.crab==null,
		("bubble" if spray else "sweep")+" starts combat with the patrol actor")
	check(g.duel.hp==g.Duel.VITALITY[1]-10. and b.held_claw()==1 and not g.state.crab_won,
		"one opening hit with claw retained and no reward")
	if spray:
		await _frames(18)
		check(g.duel.combo==1 and is_equal_approx(g.Duel.VITALITY[1]-g.duel.hp,10.+3.48),
			"second travelling bubble deals reduced damage after provocation")


func _run() -> void:
	if not OS.get_cmdline_user_args().has("--op"):
		quit(1)
		return
	var stage = load("res://assets/岛屿/lagoon_island/main.tscn").instantiate()
	root.add_child(stage)
	await _frames(12)
	g = stage.campaign
	g.test = true
	a = g.angling
	b = g.bag
	g.island_event.connect(func(key, _info): events[key] = int(events.get(key,0))+1)
	legacy_round_trips()
	await exercise_cast()
	await exercise_targets()
	await exercise_combat()
	await exercise_patrol(false)
	await exercise_patrol(true)
	State.Store.delete_save_files(STORE)
	stage.queue_free()
	await _frames(20)
	if not failed: print("CLAW-CHECK PASS")
	quit(int(failed))
