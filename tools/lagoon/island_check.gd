extends "res://tools/lagoon/forage_check.gd"
## Isolated local save. No cheats, boss damage calls, reward injection or position writes.
var game
var ledger: Dictionary
var start_time: int
var first_frame: int
var shots := {}


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


# This check runs in real time, so one rendered frame can hold zero, one or
# several physics ticks, and a parsed event is held back until the frame ends.
# Sending on a tick and handing the event over on that same tick keeps the same
# script playing out the same way from run to run.
func _send(event: InputEvent) -> void:
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _shift_q() -> void:
	for down in [true,false]:
		var event := InputEventKey.new()
		event.physical_keycode = KEY_Q
		event.keycode = KEY_Q
		event.shift_pressed = true
		event.pressed = down
		_send(event)
		await physics_frame


func _key(code: Key) -> void:
	for down in [true,false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.pressed = down
		_send(event)
		await physics_frame


func _bite() -> void:
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		_send(event)
		await physics_frame


func _show(label: String) -> void:
	if shots.has(label) or DisplayServer.get_name()=="headless":
		return
	shots[label] = true
	# Saving a 1080p frame blocks the main thread, and the engine replays that
	# stall as physics ticks over the next iterations. Stay frozen until the
	# replay is over, so a picture never costs the fight a tick.
	paused = true
	await _picture("demo_"+label)
	for i in 3:
		await process_frame
	paused = false


func _boot(resume := false) -> void:
	if resume:
		scene.queue_free()
		await process_frame
		await process_frame
	scene = load("res://assets/岛屿/lagoon_island/main.tscn").instantiate()
	scene.set_meta("forage_check",true)
	scene.set_meta("demo_check",true)
	if resume:
		scene.set_meta("resume_test",true)
	root.add_child(scene)
	game = scene.campaign
	ledger = game.data
	await _frames(10)


func _require(condition: bool, title: String) -> void:
	print("ISLAND ",title," ", "PASS" if condition else "FAIL")
	if not condition:
		print("at ",game.body.position," context=",game.prompt," page=",game.page," goal=",game.goal," data=",ledger)
		bad = true
		quit(1)


func _pick(row: int) -> void:
	var count := 0
	while game.index!=row and count<9:
		await _key(KEY_DOWN)
		count += 1
	await _key(KEY_ENTER)


func _pad(button: JoyButton) -> void:
	for down in [true,false]:
		var event := InputEventJoypadButton.new()
		event.button_index = button
		event.pressed = down
		_send(event)
		await physics_frame


# Turn the camera toward a point from where it stands, without asking it to
# look straight down its own axis.
func _look(p: Vector3) -> void:
	var v: Vector3 = p-game.cam.position
	if v.length()<.2:
		return
	game.cam.rotation = Vector3(clampf(asin(clampf(v.normalized().y,-1.,1.)),-1.5,1.5),atan2(-v.x,-v.z),0.)


func _aim(p: Vector3) -> void:
	# A shoulder camera rotates around the player. Aim the ray from the new
	# shoulder, not from where the camera was before the turn.
	if game.controls.pull>.99:
		var pivot: Vector3 = game.controls.eye()
		for i in 3:
			game.cam.basis = Basis.looking_at(p-pivot-game.controls.shoulder_offset(game.cam.basis.x))
		game.cam.rotation.x = clampf(game.cam.rotation.x,-1.5,1.5)
	else:
		game.cam.look_at(p)
	await _frames(3)


func _go(row: int) -> void:
	await _key(KEY_M)
	await _pick(row)
	await _frames(8)


func _spot(key: String) -> void:
	for item in game.camp.props:
		if item.key==key:
			await _aim(item.node.to_global(item.offset))
			if game.camp.focus.get("key","")!=key:
				print("focus mismatch ",key," ",game.prompt," body ",game.body.position," prop ",item.node.to_global(item.offset))
			await _key(KEY_E)
			await _frames(3)
			return


func _slot(pos: int) -> void:
	if game.life.selected!=pos:
		await _key(KEY_1+pos)
		await _frames(3)


func _throw() -> void:
	for down in [true,false]:
		var ev := InputEventKey.new()
		ev.physical_keycode = KEY_Q
		ev.keycode = KEY_Q
		ev.pressed = down
		_send(ev)
		await _frames(21 if down else 59)
		if down:
			await _show("arc")


func _catch(n: int) -> void:
	await _go(2)
	await _slot(0)
	for i in n:
		await _aim(Vector3(28.5,.07,15.3))
		await _bite()
		for j in 167:
			if game.angling.phase==game.angling.Phase.BITE:
				break
			await physics_frame
		_require(game.angling.phase==game.angling.Phase.BITE,"water bite")
		await _show("fish")
		await _bite()
		await _frames(46)
		_require(game.angling.creatures.size()==1,"landed in world")
		if bad:
			return
		var catch_obj = game.angling.creatures.front()
		await _aim(catch_obj.node.position+Vector3.UP*.22)
		await _show("catch")
		if catch_obj.hp>0:
			return
		await _key(KEY_E)
		await _frames(3)
		_require(game.angling.creatures.is_empty(),"direct pickup")


func _key_hold_state(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = pressed
	_send(event)
	await physics_frame
	await physics_frame


func _roast_held() -> void:
	for item in game.camp.props:
		if item.key=="cook":
			await _aim(item.node.to_global(item.offset))
			break
	await _key_hold_state(KEY_E, true)
	await _frames(82)
	await _key_hold_state(KEY_E, false)
	await _frames(4)


func _process_sale(n: int) -> void:
	for i in n:
		await _key(KEY_H)
		await _frames(7)
		var index: int = game.bag.slots.find(Items.Id.CRAB)
		if index<0:
			index = game.bag.slots.find(Items.Id.LOBSTER)
		_require(index>=0,"raw material")
		var cooked_id: int = Items.ROAST[game.bag.slots[index]]
		await _slot(index)
		await _roast_held()
		_require(game.bag.slots.has(cooked_id),"cooked item")
		await _go(1)
		await _slot(game.bag.slots.find(cooked_id))
		var before: int = ledger.points
		# Single roast: round(6 x 1.25) = 8. No second heating here.
		await _throw()
		_require(ledger.points==before+8 and game.bag.drops.is_empty(),"rabbit only pays on receipt")
		await _show("bunny")


# Sprinting is off in water, so an escape only counts on dry, level ground.
func _dry_ahead(dir: Vector3, need: float) -> bool:
	var from: Vector3 = game.body.position
	for reach in [need*.5, need]:
		var p: Vector3 = from+dir*reach
		var hit: Dictionary = game.ray(Vector3(p.x, from.y+4., p.z), Vector3(p.x, -4., p.z))
		if hit.is_empty() or hit.normal.y<.7 or hit.position.y<.2 or absf(hit.position.y-from.y)>.9:
			return false
		if not game.ray(from+Vector3.UP*1., hit.position+Vector3.UP*1.).is_empty():
			return false
	return true


# Best dry escape direction: eight headings, preferring the one that leads away
# from the boss.
func _dry_dir(fight) -> Vector3:
	var from: Vector3 = game.body.position
	var want: Vector3 = (from-fight.actor.position).slide(Vector3.UP).normalized()
	var best := Vector3.ZERO
	var best_score := -INF
	for k in 8:
		var dir := Vector3.RIGHT.rotated(Vector3.UP, k*TAU/8.)
		if not _dry_ahead(dir,5.):
			continue
		var score: float = dir.dot(want)
		if score > best_score:
			best_score = score
			best = dir
	return best


var brood_count := {"landed":0,"popped":0,"bites":0}


# Fish that came down on dry sand: how many settled, were shot, and bit the target.
func _on_boss_event(kind: StringName, payload: Dictionary) -> void:
	if kind!=&"boss_combat":
		return
	var detail: String = payload.get("detail","")
	if detail=="小兵" and payload.get("event","")=="命中":
		brood_count.bites += 1
	elif detail=="小兵" and payload.get("event","")=="清除":
		brood_count.popped += 1
	elif detail=="鱼弹" and payload.get("event","")=="落地":
		brood_count.landed += 1


func _on_loss(kind: StringName, payload: Dictionary) -> void:
	if kind!=&"health_lost":
		return
	var mode := ""
	if game.duel.combat:
		mode = game.duel.combat.player.mode
	print("LOSS source=",payload.source," mode=",mode," hp ",snappedf(payload.before,.01),"->",snappedf(payload.after,.01)," y=",snappedf(game.body.position.y,.01))


func _battle(which: int, max_per_opening := 0) -> float:
	var fight = game.duel
	_require(fight.kind==which,"boss %d entrance"%which)
	var begin: float = game.elapsed
	var stance: Vector3 = game.body.position
	var last_phase := -1
	var last_hits := 0
	var outside := 0
	var outside_damage := 0.
	var opened := 0.
	var first_hit := false
	var half_at := -1.
	var flee := Vector3.ZERO
	var lane_from := Vector3.INF
	if which==1 and not game.island_event.is_connected(_on_loss):
		game.island_event.connect(_on_loss)
	if which==1 and not game.island_event.is_connected(_on_boss_event):
		game.island_event.connect(_on_boss_event)
	if which==1:
		brood_count = {"landed":0,"popped":0,"bites":0}
	if which==0:
		fight.combat.player.rng.seed = 10
	for i in (15000 if which==1 else 11100):
		if fight.kind<0:
			break
		if fight.combat and fight.combat.half and half_at<0.:
			half_at = game.elapsed-begin
		if last_phase!=fight.phase:
			if last_phase==fight.Phase.OPEN:
				print("COUNTER at=",opened," hits=",fight.combo-last_hits)
			if fight.phase==fight.Phase.OPEN:
				opened = game.elapsed-begin
				last_hits = fight.combo
				first_hit = false
			last_phase = fight.phase
		if fight.phase==fight.Phase.OPEN and not first_hit and fight.combo>last_hits:
			print("FIRST HIT after=",game.elapsed-begin-opened)
			first_hit = true
		var dodge_now: bool = which==2 and fight.phase==fight.Phase.TELL and fight.clock>.95
		if which<2 and fight.combat:
			var mode: String = fight.combat.player.mode
			if which==1 and i%600==0:
				print("CRAB ",mode," at ",fight.actor.position," player ",game.body.position," hp ",game.life.health)
			# The ringed transition is dodged on foot, so no roll before the stamp.
			var ringed_lift: bool = mode=="lift" and fight.combat.player.ringed
			dodge_now = mode in ["paw","tell","side","falling","leap_air","hop"] and fight.span-fight.clock<.12
			dodge_now = dodge_now or (mode=="lift" and not ringed_lift and fight.span-fight.clock<.12)
			var gap: float = (fight.actor.position-game.body.position).slide(Vector3.UP).length()
			if which==0 and mode in ["run","short","return"]:
				dodge_now = gap<3.6 and (game.body.position-fight.actor.position).dot(fight.combat.player.heading)>0.
			if which==1:
				# Keep a clear shot and move out of the locked meteor circle.
				var airborne := mode in ["falling","leap_air","hop"]
				# Once a meteor or hop ring turns red, only a sprint leaves it.
				if fight.combat.player.frozen and mode in ["falling","hop"]:
					Input.action_press("sprint")
				else:
					Input.action_release("sprint")
				# A meteor or hop ring follows the target until it commits, so the crab is
				# the only meaningful reference; a leap locks its spot at take-off.
				var chase := mode in ["falling","hop"]
				if chase:
					# The ring follows until it commits, so the escape only needs dry ground
					# ahead. Keep one heading while it stays clear.
					if flee == Vector3.ZERO or not _dry_ahead(flee,5.):
						flee = _dry_dir(fight)
				else:
					flee = Vector3.ZERO
				var goal: Vector3 = fight.lock if mode=="leap_air" else fight.actor.position
				var away: Vector3 = (game.body.position-goal).slide(Vector3.UP)
				if chase and flee != Vector3.ZERO:
					away = flee
				var back: Vector3 = (stance-game.body.position).slide(Vector3.UP)
				if mode in ["side","cut"]:
					lane_from = game.body.position
				elif mode not in ["dash","blade"]:
					lane_from = Vector3.INF
				Input.action_release("move_back")
				Input.action_release("move_forward")
				# Move radially to the nearest safe strip. No need to chase a distant ring.
				if ringed_lift:
					var centre: Vector3 = fight.combat.player.point
					var here: Vector3 = (game.body.position-centre).slide(Vector3.UP)
					var radius := 5. if here.length()<7. else 9.
					var seat: Vector3 = centre+here.normalized()*radius if here.length()<12.3 else game.body.position
					var walk: Vector3 = (seat-game.body.position).slide(Vector3.UP)
					if walk.length()>.3:
						game.cam.rotation.y = atan2(-walk.x,-walk.z)
						Input.action_press("move_forward")
						Input.action_press("sprint")
					else:
						Input.action_release("sprint")
				elif mode in ["side","dash","cut","blade"] and game.body.position.distance_to(lane_from)<6.:
					# Both the charging stance and the closing claws cue a sideways run.
					var axis: Vector3 = (game.body.position-fight.actor.position).slide(Vector3.UP).normalized()
					var step_dir: Vector3 = axis.cross(Vector3.UP)
					if not _dry_ahead(step_dir,5.) and _dry_ahead(-step_dir,5.):
						step_dir = -step_dir
					game.cam.rotation.y = atan2(-step_dir.x,-step_dir.z)
					Input.action_press("move_forward")
					Input.action_press("sprint")
				elif airborne or gap<(2.4 if mode=="stuck" else 3.):
					if away.length()<.1:
						away = Vector3.FORWARD
					game.cam.rotation.y = atan2(away.x,away.z)
					Input.action_press("move_back")
				elif mode=="track" and gap>8.:
					game.cam.rotation.y = atan2(away.x,away.z)
					Input.action_press("move_forward")
				elif mode!="stuck" and back.length()>1. and gap<7. and (gap>4. or away.dot(back.normalized())<0.):
					game.cam.rotation.y = atan2(-back.x,-back.z)
					Input.action_press("move_forward")
				if mode in ["shot","blade","dash"]:
					dodge_now = mode=="shot" and gap<5.
					if mode=="blade":
						var blade: Node3D = fight.combat.player.projectile
						dodge_now = is_instance_valid(blade) and (blade.position-game.body.position).slide(Vector3.UP).length()<2.55
					if mode=="shot":
						# Every wave re-aims at the current spot. Roll through the first fish that arrives.
						for shot in fight.combat.player.shots:
							var fish: Node3D = shot.node
							if is_instance_valid(fish) and fish.position.distance_to(game.body.position)<=2.4:
								dodge_now = true
					elif mode=="dash" and gap<=2.6:
						# Last resort when the lane could not be left: roll through the crab itself.
						dodge_now = true
			elif fight.phase==fight.Phase.OPEN:
				var target: Vector3 = fight.actor.position+Vector3.UP*.8
				game.cam.look_at(target)
				if gap>2.8:
					Input.action_press("move_forward")
				else:
					Input.action_release("move_forward")
			elif which==0 and game.body.position.distance_to(fight.MOUNTAIN)>5.:
				game.cam.look_at(fight.MOUNTAIN+Vector3.UP)
				Input.action_press("move_forward")
			else:
				Input.action_release("move_forward")
				Input.action_release("move_back")
		if dodge_now and fight.cooldown<=0.:
			if which==1:
				# Dodge along the beach, alternating sides rather than diving off the pier.
				Input.action_release("move_forward")
				Input.action_release("move_back")
				game.cam.rotation.y = PI*.5 if game.body.position.x>stance.x else -PI*.5
				Input.action_press("move_forward")
			await _key(KEY_CTRL)
			# The fight can end while the key is down: clear() drops the actor together with the kind.
			if fight.kind<0:
				break
		var exposed: bool = fight.phase==fight.Phase.OPEN
		var attack: bool = which!=2 or exposed
		if max_per_opening and exposed:
			attack = fight.combo-last_hits<max_per_opening
		if which==0:
			attack = attack and game.body.position.distance_to(fight.actor.position+Vector3.UP*.79)<=4.18
		if which==1:
			attack = attack and game.sidearm.can_fire() and not dodge_now
		if attack and fight.phase!=fight.Phase.DEFEATED and fight.reload<=0. and game.elapsed>game.last_strike:
			var aim_at: Vector3 = fight.actor.to_global(Vector3(0,1.56,-.78)) if which==1 else fight.actor.position+Vector3.UP*(.8 if which==0 else 1.1)
			var near := INF
			if which==1 and fight.combat:
				# A fish that settled near the target comes first: one shot pops one.
				for m in fight.combat.player.minions:
					var fish: Node3D = m.node
					if not is_instance_valid(fish):
						continue
					var to_fish: float = fish.position.distance_to(game.body.position)
					if to_fish<7. and to_fish<near:
						near = to_fish
						aim_at = fish.position+Vector3.UP*.3
			if near==INF:
				game.cam.look_at(aim_at)
			else:
				_look(aim_at)
			var prior: float = fight.hp
			await _bite()
			if not exposed and fight.hp<prior:
				outside += 1
				outside_damage += prior-fight.hp
		if fight.phase==fight.Phase.TELL and fight.clock>.78:
			await _show(["summit","crab","shark"][which])
		await physics_frame
	Input.action_release("move_forward")
	Input.action_release("move_back")
	var ended := "unfinished"
	if fight.kind<0:
		ended = "victory" if fight.hp<=0. else ("died" if game.revival>0. else "withdrawn")
	var brood := "" if which!=1 else " brood=%d/%d/%d"%[brood_count.landed,brood_count.popped,brood_count.bites]
	print("BATTLE kind=",which," ended=",ended," normal=",outside," damage=",outside_damage,brood," elapsed=",game.elapsed-begin," half=",half_at," hp=",game.life.health," hull=",game.skiff.boat.hull," hits=",fight.combo," remaining=",fight.hp," position=",game.body.position)
	_require(fight.kind<0 and fight.hp<=0. and game.revival==0.,"boss %d victory"%which)
	if which!=2 and not max_per_opening:
		_require(outside>0 and outside<fight.combo and half_at>0.,"damage inside and outside openings across both phases")
	return game.elapsed-begin


func _walk(target: Vector3,reach: float) -> void:
	for i in 220:
		var v: Vector3 = (target-game.body.position).slide(Vector3.UP)
		if v.length()<reach:
			break
		game.cam.rotation.y = atan2(-v.x,-v.z)
		Input.action_press("move_forward")
		await physics_frame
	Input.action_release("move_forward")
	await _frames(14)


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	await _boot()
	start_time = Time.get_ticks_msec()
	first_frame = Engine.get_process_frames()
	print("ISLAND viewport=",root.size," vsync=",DisplayServer.window_get_vsync_mode()," GPU=",RenderingServer.get_video_adapter_name())
	await _show("start")
	await _pad(JOY_BUTTON_BACK)
	await _frames(12)
	_require(not game.body.first_person,"controller view toggle")
	await _show("third")
	await _key(KEY_TAB)
	await _pad(JOY_BUTTON_Y)
	await _pad(JOY_BUTTON_DPAD_DOWN)
	_require(game.page=="map" and game.index==1,"controller navigation")
	await _pad(JOY_BUTTON_B)
	await _key(KEY_F3)
	await _key(KEY_E)
	_require(game.skiff.mode==1 and ledger.boat and not ledger.pole,"starter canoe available before pole")
	await _shift_q()
	_require(game.skiff.mode==0,"back to pier before collecting pole")
	_require(is_instance_valid(game.tides.idle_badger),"natural summit spawn")
	await _key(KEY_H)
	await _frames(8)
	await _key(KEY_E)
	_require(ledger.pole and game.bag.held()==Items.Id.ROD,"free pole")
	await _catch(3)
	await _key(KEY_B)
	await _frames(12)
	await _show("bag")
	_require(game.bag.panel.visible and not game.bag.slots.has(0),"full bag")
	await _key(KEY_B)
	await _process_sale(3)
	await _go(1)
	await _spot("guide")
	_require(game.page == "guide", "guide opens chat panel")
	await _key(KEY_ESCAPE)
	await _spot("guide")
	await _key(KEY_ESCAPE)
	_require(not ledger.lure and ledger.points==24,"guide no longer charges")
	await _walk(game.SEATS[game.SHOP_SEAT],2.21)
	await _spot("buy0")
	_require(ledger.melee==0 and ledger.points==12,"paid bench item")
	await _go(3)
	_require(game.duel.kind==0 and not ledger.lure,"territory encounter")
	for i in 6000:
		if game.revival>0.:
			break
		await physics_frame
	_require(game.revival>0. and ledger.deaths==1,"solo defeat")
	await _frames(230)
	_require(game.revival>0. and not game.body.first_person and game.ragdoll.links.size()==12,"death view until four seconds")
	await _frames(12)
	_require(game.life.health==100. and is_instance_valid(game.tides.idle_badger),"respawn retains free retry")
	await _go(3)
	await _battle(0)
	_require(ledger.key==1 and ledger.points==32 and not game.state.level(),"key dropped without upgrade")
	await _boot(true)
	_require(game.key_model.visible and ledger.key==1,"physical key persists")
	await _go(3)
	await _walk(game.key_model.position,2.82)
	await _aim(game.key_model.position)
	await _show("key")
	await _key(KEY_E)
	_require(ledger.key==2,"picked up at summit")
	await _key(KEY_H)
	await _frames(8)
	await _spot("cook")
	await _aim(game.HUT+Vector3.UP*5.8)
	Input.action_press("move_back")
	await _frames(15)
	Input.action_release("move_back")
	await _frames(88)
	await _show("inbound")
	await _frames(102)
	await _show("drop")
	_require(game.cut>0. and not game.busy() and game.body.position.distance_to(game.HOME)>.22,"live delivery")
	await _frames(100)
	await _show("landed")
	await _frames(132)
	_require(game.state.level()==1 and game.lodge.visible,"cabin landed")
	await _catch(2)
	await _process_sale(2)
	await _catch(1)
	await _process_sale(1)
	await _go(8)
	await _show("hut")
	var pole: Vector3 = game.camp.fixtures.to_global(Vector3(1.67,.1,-1.28))
	await _walk(pole,2.14)
	await _spot("buy4")
	var seal_pos: Vector3 = game.camp.fixtures.to_global(Vector3(-1.46,.03,-2.11))
	await _walk(seal_pos,2.27)
	await _show("booth")
	await _spot("seal")
	_require(game.bag.current_bait()==Items.Id.TIDE_SEAL and ledger.points==16,"pre-victory seal 20")
	await _go(8)
	await _walk(game.HUT,1.29)
	await _aim(game.camp.wall.global_position)
	await _show("wall")
	await _spot("buy3")
	_require(ledger.sidearm and ledger.rod and ledger.points==16,"one free claim and formal rod")
	await _go(4)
	await _slot(0)
	await _aim(game.tides.LAKE)
	await _bite()
	await _frames(151)
	await _bite()
	await _frames(77)
	await _show("summoned")
	for i in 720:
		if game.duel.kind==1: break
		await physics_frame
	_require(not game.bag.current_bait(),"consumed on success")
	await _battle(1)
	_require(ledger.boat and ledger.receipt and not ledger.pass and ledger.points==46,"first boat and proof")
	await _go(8)
	await _walk(game.HUT,1.29)
	await _spot("smith")
	_require(game.page=="smith","interior smith open")
	await _key(KEY_ENTER)
	await _show("smith")
	await _key(KEY_ESCAPE)
	await _slot(game.bag.slots.find(Items.Id.PISTOL))
	_require(game.bag.held()==Items.Id.PISTOL,"pistol equipped after smith")
	# The last shot can empty the magazine. Z then reloads before it can charge.
	print("SMITH mag=",game.sidearm.mag," reloading=",game.sidearm.is_reloading())
	if game.sidearm.mag==0:
		if not game.sidearm.is_reloading():
			await _key(KEY_Z)
		for tick in 120:
			if game.sidearm.mag>0:
				break
			await physics_frame
		_require(game.sidearm.mag>0 and game.tide_ready<=0.,"reload leaves tide available")
	await _key(KEY_Z)
	_require(ledger.charm and game.tide_ready<=0.,"no cooldown without a live pin")
	await _key(KEY_F3)
	await _key(KEY_E)
	await _key(KEY_E)
	var sailed: bool = await preload("res://tools/lagoon/rowing_inputs.gd").steer(self,game.skiff,[Vector2(23,29),Vector2(19.55,38),Vector2(19.55,47),Vector2(16,61)])
	await _show("rowing")
	_require(sailed and game.body._rowing_seat==game.skiff.boat.seat and not game.skiff.boat.freeze,"player turns through mouth")
	await _key(KEY_E)
	await _frames(8)
	await _show("sea")
	_require(game.skiff.mode==1 and game.skiff.boat.position.z>54.,"single mouth -> deep water")
	_require(game.duel.kind==2,"automatic shark encounter after crossing mouth")
	await _battle(2)
	await _frames(14)
	await _show("end")
	_require(ledger.pass and game.page=="end" and not game.state.io_issue,"departure settlement")
	await _pick(4)
	await _boot(true)
	_require(ledger.pass and ledger.key==3 and ledger.caught==6 and ledger.points==46 and ledger.boat,"completed save reload")
	var seconds := .001*(Time.get_ticks_msec()-start_time)
	if DisplayServer.get_name()!="headless":
		var fps := (Engine.get_process_frames()-first_frame)/seconds
		print("ISLAND elapsed=%.2f rendered=%.2f FPS" % [seconds,fps])
		_require(root.size==Vector2i(1920,1080) and DisplayServer.window_get_vsync_mode()==DisplayServer.VSYNC_DISABLED and fps>=60.,"render budget")
	print("ISLAND-CHECK ", "FAIL" if bad else "PASS")
	quit(1 if bad else 0)
