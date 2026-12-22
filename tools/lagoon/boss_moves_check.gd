extends "res://tools/lagoon/island_check.gd"
## Live OP boundary fixtures. Full player-input progression lives in island_check.
var d
var tide


func _open_world() -> void:
	scene = load("res://assets/岛屿/lagoon_island/main.tscn").instantiate()
	root.add_child(scene)
	scene.set_process_unhandled_input(false)
	game = scene.campaign
	game.test = true
	ledger = game.data
	d = game.duel
	tide = game.tides
	await _frames(10)
	_require(game.op.active and game.state.path=="" and game.page=="op_grp_combat","detached live menu")


func _mode(mode: String, limit := 600) -> void:
	for i in limit:
		if d.combat and d.combat.player.mode==mode:
			return
		await physics_frame
	_require(false,"reach "+mode+" from "+d.text)


func _count(events: Array, key: String, detail: String) -> int:
	return events.filter(func(e):return e.event==key and e.detail==detail).size()


func _press(code: Key) -> void:
	var event := InputEventKey.new()
	event.pressed = true
	event.physical_keycode = code
	event.keycode = code
	game.action(event)


func _mountain() -> void:
	game.op.apply("op_live_badger")
	await _mode("tell")
	var live = d.combat
	var b = live.player
	var foot: Vector3 = game.body.position
	b._drop(foot,false)
	await _frames(18)
	_require(not b.spikes[0].active and game.life.health==100.,"airborne thorn is harmless")
	await _frames(15)
	_require(b.spikes[0].active and game.life.health==94. and live.poison_left==3,"one thorn entry starts poison")
	await _frames(56)
	_require(game.life.health==92. and live.poison_left==2,"standing still takes only the poison beat")
	_press(KEY_J)
	await _frames(10)
	_require(d.combat!=live and d.combat.poison_left==0 and game.life.health==100.,"retry clears poison and counters")
	await _mode("run")
	d.grace = .48
	await _frames(23)
	_require(game.life.health==100. and _count(d.combat.events,"闪避","冲锋")==1,"one dodge consumes the charge")
	await _mode("skid")
	_require(d.phase==d.Phase.RECOVER and not d.ring.visible,"empty skid gives no stun")
	await _mode("stun")
	_require(d.combat.player.bumps==1 and _count(d.combat.events,"碎刺","1")==1,"turnback hits planted thorn")
	d._resolve_hit(d.actor.position,49.)
	_require(d.hp==51. and not d.combat.pending,"above half continues")
	d._resolve_hit(d.actor.position,1.)
	_require(d.hp==50. and d.combat.pending and d.phase==d.Phase.OPEN,"exact half preserves stun")
	await _mode("tell")
	_require(d.combat.half_count==1 and d.combat.player.rolling,"half queues exactly one roll")
	_press(KEY_BRACKETRIGHT)
	_require(game.op.last_preset=="op_live_ball" and d.hp==50. and d.combat.pending,"next hotkey selects isolated half-health arena")
	_press(KEY_BRACKETLEFT)
	_require(game.op.last_preset=="op_live_badger" and d.hp==100. and not d.combat.pending,"previous hotkey restores full health")
	_press(KEY_BRACKETRIGHT)
	await _mode("stun",900)
	live = d.combat
	_require(live.player.bumps==3 and live.player.spikes.is_empty() and _count(live.events,"撞岩","3")==1,"empty arena needs three solid impacts")
	var last := Vector3.INF
	for e in live.events:
		if e.event=="撞岩":
			_require(last.distance_to(e.position)>.8,"must leave rock before another impact")
			last = e.position
	game.op.apply("op_live_ball")
	await _mode("tell")
	b = d.combat.player
	for i in 2:
		b._drop(b.actor.position+Vector3.RIGHT*(2.6+i*2.3),true)
	await _mode("stun",820)
	_require(b.bumps==3 and b.spikes.is_empty() and _count(d.combat.events,"撞岩","3")==1,"two broken spikes and one wall share the counter")
	d._resolve_hit(d.actor.position,99.)
	_require(d.phase==d.Phase.DEFEATED and d.combat.finished and d.combat.poison_left==0,"lethal hit cancels all remaining actions")
	await _frames(97)
	_require(d.kind<0 and game.data.key==game.State.Key.GROUND,"one summit key through normal settlement")


func _general() -> void:
	game.op.apply("op_live_crab")
	await _mode("meteor")
	var live = d.combat
	var c = live.player
	d._resolve_hit(d.actor.position,100.)
	_require(d.hp==132. and d.last_hit_armored,"shell deflects before landing")
	await _mode("stuck")
	var opening: float = d.span
	_require(game.life.health==72. and _count(live.events,"命中","陨石")==1 and c.opening.visible,"meteor impact once then green opening")
	d._resolve_hit(d.actor.position,67.)
	_require(d.hp==65. and live.pending and not live.half,"cross-half queued during sand trap")
	await _frames(144)
	_require(c.mode=="stuck" and d.span==opening and game.life.health>=72. and live.half_count==0,"full safe punish time paid first")
	await _mode("lift")
	_require(live.half_count==1 and _count(live.events,"半血","执行")==1 and not c.shade,"only one transition without meteor shadow")
	var p := Vector3(0,60,0)
	for r in [4.99,5.,5.01]:
		_require(live.in_disc(p,5.,p+Vector3.RIGHT*r)==(r<=5.),"inclusive stamp radius %.2f"%r)
	_require(not live.in_disc(p,5.,p+Vector3.UP*2.11),"stamp respects vertical separation")
	game.body.position = c.point+Vector3.RIGHT*2.+Vector3.UP*.1
	game.body.velocity = Vector3.ZERO
	await _mode("stamp")
	_require(_count(live.events,"命中","落印")==1 and not c.warning.visible and c.fish.size()==9,"stamp hits once and rain begins")
	var hp: float = game.life.health
	await _frames(146)
	_require(game.life.health>=hp and _count(live.events,"命中","落印")==1 and game.bag.drops.is_empty(),"rain and sand have no extra hits or loot")
	await _mode("cut")
	_require(live.half_count==1 and c.fish.is_empty() and not c.veil,"cut follows cleared stamp")
	await _mode("blade")
	var blade = c.projectile
	game.op.apply("op_reset")
	await _frames(4)
	_require(not is_instance_valid(blade) and d.hp==132. and not d.combat.half,"retry removes travelling blade")
	await _mode("stuck")
	live = d.combat
	d._resolve_hit(d.actor.position,140.)
	_require(d.phase==d.Phase.DEFEATED and not live.pending and live.half_count==0,"full-to-zero skips transition")
	await _frames(100)
	_require(d.kind<0 and game.state.crab_won and game.data.boat and game.data.receipt,"first win grants persistent proof inside OP only")
	game.op.apply("op_play_meteor")
	await _frames(202)
	_require(d.preview and not d.combat and game.life.health==100. and not game.state.crab_won,"original rehearsal stays nonlethal")


func _side() -> void:
	for evade in [false,true]:
		game.op.apply("op_live_crab")
		await _mode("meteor")
		var live = d.combat
		var general = live.player
		general.begin_move("side")
		await _frames(30)
		var locked: Vector3 = d.lock
		_require(general.armed and general.warning.visible,"lateral charge telegraphs before moving")
		if evade:
			Input.action_press("move_left")
			await _frames(42)
			Input.action_release("move_left")
		await _mode("dash")
		_require(d.lock==locked,"lateral charge keeps the announced lane")
		await _mode("rest")
		_require(_count(live.events,"命中","横行")==int(not evade) and game.life.health==(100. if evade else 78.),
			"step outside lateral charge" if evade else "lateral sweep hits once")


func _cover() -> void:
	for attack in ["gun","cut"]:
		for portion in [.6,.22]:
			game.op.apply("op_live_crab")
			await _mode("meteor")
			var general = d.combat.player
			general.begin_move(attack)
			var obstacle := StaticBody3D.new()
			var shape := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = Vector3(5.,5.,.35)
			shape.shape = box
			obstacle.add_child(shape)
			game.add_child(obstacle)
			obstacle.position = general.origin.lerp(game.body.position,portion)+Vector3.UP
			obstacle.look_at(Vector3(game.body.position.x,obstacle.position.y,game.body.position.z))
			await _frames(5)
			_require(not d.combat.in_disc(general.origin,6.,game.body.position),"solid wall occludes ground wave")
			await _mode("rest")
			_require(game.life.health==100. and not general.projectile,"solid cover at %.2f absorbs %s"%[portion,attack])
			obstacle.queue_free()
			await _frames(3)
		game.op.apply("op_live_crab")
		await _mode("meteor")
		var general = d.combat.player
		general.begin_move(attack)
		await _mode("rest")
		_require(game.life.health==(84. if attack=="gun" else 78.),"unobstructed projectile hits once "+attack)


func _run() -> void:
	await _open_world()
	await _mountain()
	await _general()
	await _side()
	await _cover()
	scene.queue_free()
	await _frames(10)
	print("BOSS-MOVES-CHECK ","FAIL" if bad else "PASS")
	quit(1 if bad else 0)
