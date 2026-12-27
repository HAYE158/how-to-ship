extends "res://tools/lagoon/boss_moves_check.gd"
## Deterministic offensive ceiling. Fixed footing, no avatar physics or survival test.
## Actual actor, attack deck, claw travel, weapon cadence, reloads and settlement.
const DT := 1./60.


func _sample(natural: bool, claw: bool, gap: float) -> float:
	game.op.apply("op_live_night" if natural else "op_live_crab")
	game.skiff.night = natural
	if natural:
		for frame in 1100:
			tide.tick(DT)
			if tide.stage==tide.Stage.ROAM:
				break
		_require(tide.provoke_hit(),"natural opening")
	_require(d.hp==d.VITALITY[1]-(10. if natural else 0.),"starting health")
	game.last_strike = 0.
	game.sidearm.reset_mag()
	if claw:
		game.bag.slots[2] = Items.Id.TIDE_CLAW
		game.bag.claws["2"] = 1
		game.life.equip(2)
		game.claw.press(true)
	var anchor: Vector3 = game.body.position
	var opened := false
	var hits := []
	var normal_hits := 0
	var normal_damage := 0.
	var prev := 0
	var half := -1.
	var transition := -1.
	for i in 12000:
		if d.kind<0:
			break
		game.elapsed += DT
		game.life.health = 100.
		game.body.velocity = Vector3.ZERO
		# Place the target at a known range before the meteor is aimed, sidestep at lock.
		if d.combat.player.mode=="meteor" and not d.combat.player.armed:
			var toward: Vector3 = (anchor-d.actor.position).slide(Vector3.UP).normalized()
			if toward.is_zero_approx():
				toward = Vector3.FORWARD
			game.body.position = d.actor.position+toward*gap
		if d.combat.player.mode=="falling" and d.combat.player.frozen:
			game.body.position = d.lock+Vector3.FORWARD*3.2
		game.cam.position = game.controls.eye()
		var aim: Vector3 = d.actor.position+Vector3.UP*1.12 if claw else d.actor.to_global(Vector3(0,1.56,-.78))
		if (aim-game.cam.position).slide(Vector3.UP).length()>.03:
			game.cam.look_at(aim)
		if d.phase==d.Phase.OPEN and not opened:
			opened = true
			prev = d.combo
		elif d.phase!=d.Phase.OPEN and opened:
			opened = false
			hits.append(d.combo-prev)
		var before: float = d.hp
		var count: int = d.combo
		if claw:
			game.claw.tick(DT)
		else:
			game.sidearm.update(DT)
			game._strike()
		if not opened:
			normal_hits += d.combo-count
			normal_damage += before-d.hp
		if d.hp<=d.VITALITY[1]*.5 and half<0.:
			half = i*DT
		if d.combat.half and transition<0.:
			transition = i*DT
		d.tick(DT)
		if i%120==0:
			await process_frame
		if d.kind<0:
			var duration := (i+1)*DT
			if opened:
				hits.append(d.combo-prev)
			print("PACE normal=",normal_hits," damage=",normal_damage," total=",d.combo," natural=",natural," claw=",claw," gap=",gap," half=",half," transition=",transition," hits=",hits," seconds=",duration)
			_require(normal_hits>0 and normal_hits<d.combo and d.hp<=0. and transition>=half and half>0.,"two phases and settlement")
			return duration
	_require(false,"settlement within sample budget")
	return INF


func _run() -> void:
	await _open_world()
	scene.process_mode = Node.PROCESS_MODE_DISABLED
	for natural in [false,true]:
		for claw in [false,true]:
			var samples := []
			for gap in [4.5,5.,5.5]:
				samples.append(await _sample(natural,claw,gap))
				if bad or "--quick" in OS.get_cmdline_user_args():
					break
			if bad:
				break
			samples.sort()
			var median: float = samples[samples.size()>>1]
			print("MEDIAN natural=",natural," claw=",claw," seconds=",median)
			_require((median>=63. and median<=77.) if claw else (median>=108. and median<=132.),"controlled offensive timing range")
		if bad:
			break
	scene.queue_free()
	await _frames(5)
	print("CRAB-PACE-CHECK ","FAIL" if bad else "PASS")
	quit(int(bad))
