extends "res://tools/lagoon/island_check.gd"

func _summit_rematch() -> void:
	game.op.apply("op_live_badger")
	await _frames(16)
	var d = game.duel
	var state = game.state
	var start: int = ledger.points
	d._apply_power(d.actor.position,d.hp,false)
	_require(ledger.key==state.Key.GROUND and state.summit_remaining==180. and ledger.points==start+20,"first kill drops key and starts timer immediately")
	await _frames(100)
	_require(game.key_model.visible and d.kind<0 and not is_instance_valid(game.tides.idle_badger),"first corpse clears before respawn")
	var file := "user://summit_check_%d.json"%Time.get_ticks_usec()
	game.capture_live_state()
	_require(state._write_snapshot(file,0,false),"isolated summit snapshot")
	var copy = state.get_script().new()
	copy.load_save(file)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	_require(not copy.write_locked and is_equal_approx(copy.summit_remaining,state.summit_remaining),"remaining summit time survives reload")
	ledger.key = state.Key.USED
	game.key_model.hide()
	ledger.sidearm = true
	state.crab_won = true
	game.sidearm.set_fitting("charm")
	game.op._set_hotbar([Items.Id.FIELD_KNIFE,Items.Id.PISTOL,0,0],1)
	game.tides._mountain(state.summit_remaining-.2)
	_require(not is_instance_valid(game.tides.idle_badger) and d.kind<0,"no early spawn")
	await _frames(18)
	_require(d.kind==0 and d.hp==d.VITALITY[0] and game.bag.held()==Items.Id.PISTOL,"full health rematch keeps pistol equipped")
	if d.kind!=0:
		return
	await _aim(d.actor.position+Vector3.UP*.79)
	game._strike()
	await _frames(8)
	_require(d.hp<d.VITALITY[0] and d.marks.latest!="" and game.volley.count(game)==1,"pistol pins summit boss")
	d.hp = 2.
	await _key(KEY_Z)
	await _frames(100)
	_require(ledger.points==start+40 and ledger.key==state.Key.USED and not game.key_model.visible and state.summit_remaining>177.,"burst kill pays once and starts next timer without another key")


func _wildlife() -> void:
	game.op.apply("op_elite")
	await _frames(8)
	game.state.crab_won = true
	game.sidearm.set_fitting("charm")
	var dens = game.fauna.elites.dens
	var a = dens.west.site
	var b = dens.west_ridge.site
	for i in 3:
		await _aim(a.root.global_position+Vector3.UP*.32)
		game._strike()
		await _frames(14)
	_require(a.health==16 and game.volley.count(game)==3,"three hits use one whole animal counter")
	var meta := {}
	var point: Vector3 = b.root.global_position+Vector3.UP*.32
	game.volley.strike(game,meta,b.model,point,game.fauna._sites.find(b))
	game.sidearm.play(point,meta)
	await _frames(6)
	var hp: int = b.health
	_require(game.volley.count(game)==4,"two live targets retain four pins")
	await _key(KEY_Z)
	_require(a.health==7 and b.health==hp-3 and game.volley.targets.is_empty(),"one Z bursts all animals by their own pin counts")
	await _frames(70)
	_require(a.health==7 and b.health==hp-3,"no delayed tick after clearing")


func _fish() -> void:
	game.op.apply("op_boat")
	await _frames(8)
	await _slot(game.bag.slots.find(Items.Id.PISTOL))
	var point: Vector3 = game.body.position-game.cam.global_basis.z.slide(Vector3.UP).normalized()*2.
	game.angling.spawn(Items.Id.FISH_GOLD,point)
	var fish: Dictionary = game.angling.creatures.back()
	var hp: int = fish.hp
	game.sidearm.mag = 1
	game.cam.look_at(point+Vector3.UP*.24)
	game.angling.target = fish
	game._strike()
	await _frames(9)
	_require(fish.hp==hp-14 and game.sidearm.reloading and game.volley.count(game)==1,"last round sticks to a moving catch during reload")
	await _key(KEY_Z)
	_require(fish.hp==hp-17 and game.sidearm.reloading and game.tide_ready>7.,"empty magazine can detonate without interrupting reload")
	await _frames(20)


func _heads() -> void:
	game.op.apply("op_shark")
	await _frames(6)
	var d = game.duel
	d._next(d.Phase.OPEN,6.,"破绽")
	await _slot(game.bag.slots.find(Items.Id.PISTOL))
	for i in 3:
		var head := d.actor.get_child(i) as Node3D
		game.cam.look_at(head.to_global(Vector3(0,1.42,-1.62)))
		game._strike()
		await _frames(14)
	_require(d.marks.parts.has("左头") and d.marks.parts.has("中头") and d.marks.parts.has("右头"),"three heads track separate hits")
	var hp: float = d.hp
	await _key(KEY_Z)
	_require(is_equal_approx(hp-d.hp,9.) and d.marks.parts.is_empty(),"three heads burst once without crit scaling")


func _downhill() -> void:
	game.op.apply("op_ridge")
	await _frames(8)
	var fauna = game.fauna
	var e = fauna.elites
	var s = e.dens.west_ridge.site
	var home: Vector3 = s.home
	var found := false
	# Follow a player moving down the western slope without starting a roll.
	var dir := Vector3.BACK.rotated(Vector3.UP,TAU*39./48.)
	fauna.snap_facing(s,fauna._heading_of(dir))
	s.aggressor = 1
	s.attack_ready_at = fauna.now_ms+30000
	for frame in 720:
		var p: Vector3 = s.root.global_position
		var player := p+dir*6.5
		e.tick(s,1./60.,player,{1:[player]})
		if not s.habitat.contains(p) and home.y-p.y>1.6:
			found = true
			print("RIDGE ",home," to ",p)
			_require(s.aggressor==1 and not e.dens.west_ridge.back,"pursuit continues on lower ground outside the den")
			fauna.damage(fauna._sites.find(s),s.health,1)
			e.tick(s,e.RESPAWN+.1,p,{1:[p]})
			_require(s.health==e.HP and s.root.global_position.distance_to(home)<.1,"downhill kill respawns at original den")
			break
	_require(found,"dry downhill route crosses the original boundary")


func _run() -> void:
	await _boot()
	await _summit_rematch()
	await _wildlife()
	await _fish()
	await _heads()
	await _downhill()
	scene.queue_free()
	await _frames(5)
	print("VOLLEY-CHECK ","FAIL" if bad else "PASS")
	quit(int(bad))
