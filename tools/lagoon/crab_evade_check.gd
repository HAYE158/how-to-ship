extends "res://tools/lagoon/boss_moves_check.gd"
## Investigation only (not part of verify.ps1): which inputs or positions let a target
## escape each crab attack, and whether a kiting or high-ground player is ever attacked.

const STRIKE := {"meteor":"falling","side":"dash","gun":"shot","cut":"blade","leap":"leap_air","hops":"hop"}
const WALK_FRAMES := 20
const WALK := ["out","side","outrun","siderun"]
# Whole-move inputs for the chasing meteor and hops.
const CHASE := ["allout","allside","allstop","allturn","allsprint","alllate"]
var baseline := {}
var losses: Array = []
var _watch = null
var early := false


# Every point of health the run takes, with the source the game itself reported.
func _watch_losses(live) -> void:
	_watch = live
	losses.clear()
	if not game.island_event.is_connected(_on_island_event):
		game.island_event.connect(_on_island_event)


func _on_island_event(kind: StringName, payload: Dictionary) -> void:
	if kind==&"health_lost" and _watch:
		losses.append({"at":_watch.elapsed,"source":payload.source,"before":payload.before,"after":payload.after,"mode":_watch.player.mode,"move":_watch.move_id})


func _fresh(attack: String, from_tell := false) -> Array:
	game.op.apply("op_live_crab")
	# Force the move during the approach, before a random attack has moved the crab or hurt the target.
	await _mode("track", 900)
	if not early:
		# Let the approach finish so the crab stands at its usual range, as in a real fight.
		for i in 120:
			if d.combat.player.mode != "track" or d.clock >= d.span-.05:
				break
			await physics_frame
	var live = d.combat
	game.life.health = 100.
	live.player.begin_move(attack)
	if not from_tell:
		await _mode(STRIKE[attack])
	return [live, live.player]


func _trial(attack: String, method: String, lead: int, from_tell := false) -> Dictionary:
	var pair: Array = await _fresh(attack, from_tell)
	var live = pair[0]
	var general = pair[1]
	var mark: int = live.events.size()
	var hit_at := -1
	var top := -INF
	var y_at_hit := 0.
	var ground_y: float = game.body.position.y
	var pressed := false
	var walk := method in WALK
	var chase := method in CHASE
	# A chase method moves from the first tick; jump and dash count down to the
	# landing measured in their own time base (from the strike, not the windup).
	var key := attack if from_tell else attack + "_strike"
	var start := 0 if chase else maxi(0, int(baseline.get(key, 0)) - lead)
	var speed := 7.75 if method.ends_with("run") or method=="allsprint" else 3.85
	var from_at: Vector3 = game.body.position
	var gap0: float = from_at.distance_to(d.actor.position)
	for i in 420:
		if not pressed and i == start:
			pressed = true
			if method == "jump":
				Input.action_press("jump")
			elif method == "dash":
				_press(KEY_CTRL)
		if chase and method=="alllate" and general.frozen:
			speed = 7.75
		if (walk and i >= start and i < start+WALK_FRAMES) or (chase and i >= start and not (method=="allstop" and general.frozen)):
			# One step of walking, or the whole move for the chase methods: away from
			# the crab, or across its line of attack.
			var from: Vector3 = game.body.position
			var radial: Vector3 = (from-d.actor.position).slide(Vector3.UP)
			radial = radial.normalized() if radial.length()>.01 else Vector3.FORWARD
			var outward := method.begins_with("out") or method in ["allsprint","allstop","alllate"]
			var axis: Vector3 = radial if outward else radial.cross(Vector3.UP)
			if method=="allturn" and i >= start+70:
				axis = -axis
			game.body.position = tide.stride(from, axis*speed/60.)
			game.body.velocity = Vector3.ZERO
		await physics_frame
		if pressed and method == "jump":
			Input.action_release("jump")
		top = maxf(top, game.body.position.y)
		if hit_at < 0 and game.life.health < 100.:
			hit_at = i
			y_at_hit = game.body.position.y
		if general.mode in ["rest","stuck"] or live.finished:
			break
	Input.action_release("jump")
	var after: Array = live.events.slice(mark)
	# Fish that settled on dry sand bite on their own account: counted apart.
	var hits: int = after.filter(func(e):return e.event=="命中" and e.detail!="小兵").size()
	var dodges: int = after.filter(func(e):return e.event=="闪避" and e.detail!="小兵").size()
	var brood: int = after.filter(func(e):return e.event=="命中" and e.detail=="小兵").size()
	return {"hp":game.life.health,"hit_at":hit_at,"top":top,"y":y_at_hit,"ground":ground_y,"hits":hits,"dodges":dodges,"brood":brood,"moved":game.body.position.distance_to(from_at),"gap0":gap0,"status":live.status,"off":game.body.position.distance_to(general.point),"dy":game.body.position.y-general.point.y}


func _kite(speed: float, seconds: float) -> void:
	game.op.apply("op_live_crab")
	for i in 900:
		await physics_frame
		if d.combat and d.combat.player.mode == "track":
			break
	var live = d.combat
	var min_gap := INF
	var max_gap := 0.
	var modes := {}
	for i in int(seconds*60.):
		var from: Vector3 = game.body.position
		var away: Vector3 = (from - d.actor.position).slide(Vector3.UP).normalized()
		if away.length_squared() < .01:
			away = Vector3.FORWARD
		var step: Vector3 = away * speed / 60.
		var moved: Vector3 = from
		for a in [0., .35, -.35, .7, -.7, 1.05, -1.05, 1.4, -1.4]:
			var next: Vector3 = tide.stride(from, step.rotated(Vector3.UP, a))
			if next.distance_to(from) > speed/60.*.5:
				moved = next
				break
		game.body.position = moved
		game.body.velocity = Vector3.ZERO
		var gap: float = from.distance_to(d.actor.position)
		min_gap = minf(min_gap, gap)
		max_gap = maxf(max_gap, gap)
		modes[live.player.mode] = int(modes.get(live.player.mode, 0)) + 1
		await physics_frame
	print("KITE speed=", speed, " attacks=", live.take, " hp=", game.life.health, " min_gap=", snappedf(min_gap, .01), " max_gap=", snappedf(max_gap, .01), " modes=", modes, " player=", game.body.position, " crab=", d.actor.position)


func _high() -> void:
	game.op.apply("op_live_crab")
	for i in 900:
		await physics_frame
		if d.combat and d.combat.player.mode == "track":
			break
	var live = d.combat
	_watch_losses(live)
	var base: Vector3 = d.actor.position
	var best := Vector3.INF
	for r in range(4, 34, 2):
		for k in 24:
			var p: Vector3 = base + Vector3.RIGHT.rotated(Vector3.UP, k*TAU/24.)*float(r)
			var hit: Dictionary = game.ray(Vector3(p.x, 40., p.z), Vector3(p.x, -3., p.z))
			if hit.is_empty() or hit.normal.y < .7 or hit.position.y - base.y < 2.4:
				continue
			if game.ray(base+Vector3.UP*1., hit.position+Vector3.UP*1.):
				continue
			best = hit.position
			break
		if best != Vector3.INF:
			break
	if best == Vector3.INF:
		print("HIGH no standable spot 2.4 m above the crab")
		return
	game.body.position = best + Vector3.UP*.05
	var start_take: int = live.take
	for i in 600:
		game.body.velocity = Vector3.ZERO
		await physics_frame
	print("HIGH at=", best, " rise=", snappedf(best.y-base.y, .01), " attacks=", live.take-start_take, " hp=", game.life.health, " mode=", live.player.mode, " crab=", d.actor.position)
	_log_events(live,start_take)


func _jump_probe() -> void:
	game.op.apply("op_live_crab")
	await _mode("meteor")
	var body = game.body
	print("JUMP script=", body.get_script().resource_path, " jump_velocity=", body.get("jump_velocity"), " gravity=", body.get("_gravity"), " ticks=", Engine.physics_ticks_per_second)
	var y0: float = body.position.y
	Input.action_press("jump")
	await physics_frame
	Input.action_release("jump")
	var ys := []
	var vy := []
	for i in 70:
		ys.append(snappedf(body.position.y-y0, .01))
		vy.append(snappedf(body.velocity.y, .01))
		await physics_frame
	print("JUMP rise=", ys)
	print("JUMP vy=", vy)


func _hold(distance: float, seconds: float) -> void:
	game.op.apply("op_live_crab")
	for i in 900:
		await physics_frame
		if d.combat and d.combat.player.mode == "track":
			break
	var live = d.combat
	var spot: Vector3 = _level_spot(d.actor.position, distance, 1.)
	if spot == Vector3.INF:
		print("HOLD no level spot at ", distance)
		return
	var start_take: int = live.take
	var min_gap := INF
	for i in int(seconds*60.):
		game.body.position = spot + Vector3.UP*.05
		game.body.velocity = Vector3.ZERO
		min_gap = minf(min_gap, game.body.position.distance_to(d.actor.position))
		await physics_frame
	print("HOLD distance=", distance, " attacks=", live.take-start_take, " hp=", game.life.health, " min_gap=", snappedf(min_gap, .01), " mode=", live.player.mode)


func _circle(radius: float, speed: float, seconds: float) -> void:
	game.op.apply("op_live_crab")
	for i in 900:
		await physics_frame
		if d.combat and d.combat.player.mode == "track":
			break
	var live = d.combat
	var spot: Vector3 = _level_spot(d.actor.position, radius, 1.)
	if spot == Vector3.INF:
		print("CIRCLE no level spot at ", radius)
		return
	game.body.position = spot + Vector3.UP*.05
	var start_take: int = live.take
	var min_gap := INF
	var max_gap := 0.
	var sign_dir := 1.
	var blocked := 0
	for i in int(seconds*60.):
		var from: Vector3 = game.body.position
		var radial: Vector3 = (from - d.actor.position).slide(Vector3.UP)
		var r: float = radial.length()
		radial = radial.normalized() if r > .01 else Vector3.RIGHT
		var step: Vector3 = radial.cross(Vector3.UP)*sign_dir*speed/60. + radial*(radius-r)*.05
		var next: Vector3 = tide.stride(from, step)
		if next.distance_to(from) < speed/60.*.5:
			sign_dir = -sign_dir
			blocked += 1
			next = tide.stride(from, -step)
		game.body.position = next
		game.body.velocity = Vector3.ZERO
		min_gap = minf(min_gap, next.distance_to(d.actor.position))
		max_gap = maxf(max_gap, next.distance_to(d.actor.position))
		await physics_frame
	print("CIRCLE radius=", radius, " speed=", speed, " attacks=", live.take-start_take, " hp=", game.life.health, " min_gap=", snappedf(min_gap, .01), " max_gap=", snappedf(max_gap, .01), " blocked=", blocked, " mode=", live.player.mode)


# Real movement input around the crab, so the crab reads a real heading.
func _circle_input(radius: float, seconds: float) -> void:
	game.op.apply("op_live_crab")
	for i in 900:
		await physics_frame
		if d.combat and d.combat.player.mode == "track":
			break
	var live = d.combat
	_watch_losses(live)
	var start_take: int = live.take
	var hits := 0
	var last: float = game.life.health
	var min_gap := INF
	var max_gap := 0.
	var top := 0.
	Input.action_press("move_forward")
	Input.action_press("sprint")
	for i in int(seconds*60.):
		var from: Vector3 = game.body.position
		var radial: Vector3 = (from-d.actor.position).slide(Vector3.UP)
		var r: float = radial.length()
		radial = radial.normalized() if r>.01 else Vector3.RIGHT
		var want: Vector3 = radial.cross(Vector3.UP)+radial*(radius-r)*.3
		game.cam.rotation = Vector3(0.,atan2(-want.x,-want.z),0.)
		await physics_frame
		var gap: float = game.body.position.distance_to(d.actor.position)
		min_gap = minf(min_gap,gap)
		max_gap = maxf(max_gap,gap)
		top = maxf(top,game.body.velocity.slide(Vector3.UP).length())
		if game.life.health<last:
			hits += 1
		last = game.life.health
		game.life.health = 100.
	Input.action_release("move_forward")
	Input.action_release("sprint")
	print("KITE-INPUT radius=",radius," seconds=",seconds," attacks=",live.take-start_take," hits=",hits," boss_losses=",losses.filter(func(l):return l.source==&"boss").size()," other_losses=",losses.filter(func(l):return l.source!=&"boss").size()," min_gap=",snappedf(min_gap,.01)," max_gap=",snappedf(max_gap,.01)," top_speed=",snappedf(top,.01)," mode=",live.player.mode)
	_log_events(live,start_take)


func _log_events(live, start_take: int) -> void:
	for e in live.events:
		if e.take>start_take and e.event in ["出招","锁定","接地","命中","闪避","变招","连招"]:
			print("  EVENT take=",e.take," ",e.event,"/",e.detail," at=",snappedf(e.at,.01)," pos=",e.position," player=",game.body.position)
	for l in losses:
		print("  LOSS at=",snappedf(l.at,.01)," source=",l.source," mode=",l.mode," move=",l.move," hp ",snappedf(l.before,.01),"->",snappedf(l.after,.01))


func _arg_value(prefix: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(prefix):
			return a.substr(prefix.length())
	return ""


func _run() -> void:
	await _open_world()
	if "--runway" in OS.get_cmdline_user_args():
		game.op.apply("op_live_crab")
		await _tell_mode()
		for from in [3., 6., 9.]:
			var lanes: Array = _runway(d.actor.position, from, 18.)
			print("RUNWAY from=", from, " lanes=", lanes.size(), " longest=", lanes[0] if lanes.size()>0 else [])
		print("RUNWAY sprint_enabled=", game.state.sprint_enabled)
		scene.queue_free()
		await _frames(10)
		print("CRAB-EVADE-CHECK runway done")
		quit(0)
		return
	if "--kite" in OS.get_cmdline_user_args():
		print("KITE sprint_enabled=", game.state.sprint_enabled)
		await _circle_input(13., 20.)
		await _circle_input(9., 20.)
		await _high()
		scene.queue_free()
		await _frames(10)
		print("CRAB-EVADE-CHECK kite done")
		quit(0)
		return
	if "--probe" in OS.get_cmdline_user_args():
		await _jump_probe()
		for dist in [9., 10.5, 11.5, 13., 20.]:
			await _hold(dist, 12.)
		await _circle(13., 7.75, 30.)
		scene.queue_free()
		await _frames(10)
		print("CRAB-EVADE-CHECK probe done")
		quit(0)
		return
	if "--ring-cost" in OS.get_cmdline_user_args():
		game.op.apply("op_live_crab")
		await _tell_mode()
		var cues = d.combat.cues
		var at: Vector3 = game.body.position
		var t0 := Time.get_ticks_usec()
		for i in 200:
			cues.boundary(at+Vector3.RIGHT*(i%7)*.1, 2.62)
		var t1 := Time.get_ticks_usec()
		for i in 200:
			cues.ground(at+Vector3.RIGHT*(i%7)*.1)
		var t2 := Time.get_ticks_usec()
		print("RING-COST boundary_usec=", snappedf((t1-t0)/200.,.1), " ground_usec=", snappedf((t2-t1)/200.,.1))
		scene.queue_free()
		await _frames(10)
		print("CRAB-EVADE-CHECK ring cost done")
		quit(0)
		return
	if "--chase" in OS.get_cmdline_user_args():
		var chase_attack := _arg_value("--chase-attack=")
		for attack in ["meteor","hops"]:
			if chase_attack != "" and attack != chase_attack:
				continue
			var base := await _trial(attack, "none", 0, true)
			baseline[attack] = base.hit_at
			print("CHASE attack=", attack, " method=none hp=", base.hp, " hit_at=", base.hit_at, " hits=", base.hits, " gap0=", snappedf(base.gap0,.01), " status=", base.status, " off=", snappedf(base.off,.01))
			for method in CHASE:
				var r := await _trial(attack, method, 0, true)
				print("CHASE attack=", attack, " method=", method, " hp=", r.hp, " hit_at=", r.hit_at, " hits=", r.hits, " dodges=", r.dodges, " brood=", r.brood, " moved=", snappedf(r.moved,.01), " gap0=", snappedf(r.gap0,.01), " status=", r.status, " off=", snappedf(r.off,.01), " dy=", snappedf(r.dy,.01))
			var strike := await _trial(attack, "none", 0)
			baseline[attack + "_strike"] = strike.hit_at
			for method in ["jump","dash"]:
				for lead in [0,8,16,24,28,32,40,48,56]:
					var r := await _trial(attack, method, lead)
					print("CHASE attack=", attack, " method=", method, " lead=", lead, " hp=", r.hp, " hits=", r.hits, " dodges=", r.dodges, " brood=", r.brood, " top=", snappedf(r.top,.01))
		scene.queue_free()
		await _frames(10)
		print("CRAB-EVADE-CHECK chase done")
		quit(0)
		return
	if "--walk" in OS.get_cmdline_user_args():
		early = "--walk-early" in OS.get_cmdline_user_args()
		var only_attack := _arg_value("--walk-attack=")
		var only_method := _arg_value("--walk-method=")
		print("WALK frames=", WALK_FRAMES, " dash_upgrade=", game.data.dash, " early=", early)
		for attack in ["meteor","side","gun","cut","leap","hops"]:
			if only_attack != "" and attack != only_attack:
				continue
			var base := await _trial(attack, "none", 0)
			baseline[attack] = base.hit_at
			print("WALK attack=", attack, " method=none hp=", base.hp, " hit_at=", base.hit_at)
			for method in WALK:
				if only_method != "" and method != only_method:
					continue
				for lead in [0,8,16,24,32,40,48,56]:
					var r := await _trial(attack, method, lead)
					print("WALK attack=", attack, " method=", method, " lead=", lead, " hp=", r.hp, " hit_at=", r.hit_at, " hits=", r.hits, " dodges=", r.dodges, " brood=", r.brood, " moved=", snappedf(r.moved, .01), " gap0=", snappedf(r.gap0, .01), " status=", r.status, " off=", snappedf(r.off, .01), " dy=", snappedf(r.dy, .01))
		scene.queue_free()
		await _frames(10)
		print("CRAB-EVADE-CHECK walk done")
		quit(0)
		return
	print("EVADE dash_upgrade=", game.data.dash, " gravity=", ProjectSettings.get_setting("physics/3d/default_gravity", 9.8))
	for attack in ["meteor","side","gun","cut","leap","hops"]:
		var base := await _trial(attack, "none", 0)
		baseline[attack] = base.hit_at
		print("EVADE attack=", attack, " method=none hp=", base.hp, " hit_at=", base.hit_at, " ground=", snappedf(base.ground, .01), " top=", snappedf(base.top, .01), " y_at_hit=", snappedf(base.y, .01))
		for method in ["jump","dash"]:
			for lead in [0,8,16,24,28,32,40,48,56]:
				var r := await _trial(attack, method, lead)
				print("EVADE attack=", attack, " method=", method, " lead=", lead, " hp=", r.hp, " hit_at=", r.hit_at, " top=", snappedf(r.top, .01), " y_at_hit=", snappedf(r.y, .01), " hits=", r.hits, " dodges=", r.dodges, " brood=", r.brood)
	await _kite(7.75, 20.)
	await _kite(3.85, 20.)
	await _high()
	scene.queue_free()
	await _frames(10)
	print("CRAB-EVADE-CHECK done")
	quit(0)