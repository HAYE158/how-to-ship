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


const TELLS := ["meteor","side","gun","cut","leap","hops"]


func _mode(mode: String, limit := 600) -> void:
	for i in limit:
		if d.combat and d.combat.player.mode==mode:
			return
		await physics_frame
	_require(false,"reach "+mode+" from "+d.text)


# The crab now picks its own opener, so fixtures wait for any windup and then
# commit the move they need.
func _tell_mode(limit := 600) -> void:
	for i in limit:
		if d.combat and d.combat.player.mode in TELLS:
			return
		await physics_frame
	_require(false,"reach a windup from "+d.text)


func _meteor() -> void:
	await _tell_mode()
	d.combat.player.begin_move("meteor")


func _level_spot(base: Vector3, distance: float, level: float) -> Vector3:
	for k in 48:
		var p: Vector3 = base + Vector3.RIGHT.rotated(Vector3.UP, k*TAU/48.)*distance
		var hit: Dictionary = game.ray(Vector3(p.x, 40., p.z), Vector3(p.x, -3., p.z))
		if hit.is_empty() or hit.normal.y < .7 or hit.position.y < .3 or absf(hit.position.y - base.y) > level:
			continue
		if game.ray(base+Vector3.UP*1., hit.position+Vector3.UP*1.):
			continue
		return hit.position
	return Vector3.INF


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
	# Keep the poison and charge fixtures outside the opening swipe.
	game.body.position.x += 3.1
	await _mode("tell")
	var live = d.combat
	var b = live.player
	_require(not b.locked and live.cues.lanes_made==0,"badger windup shows no ground lane")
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
	live = d.combat
	b = live.player
	game.body.position.x += 3.1
	await _mode("tell")
	for i in 200:
		if b.locked or b.mode!="tell":
			break
		await physics_frame
	_require(b.locked and live.cues.lanes_made==0 and _count(live.events,"锁定","冲锋")==1,"badger commits once with no ground lane")
	await _mode("run")
	_require(b.legs==1,"the windup runs out before the charge and counts its leg")
	d.grace = .48
	await _frames(12)
	_require(game.life.health==100. and _count(d.combat.events,"闪避","冲锋")==1,"one dodge consumes the charge")
	b._drop(d.actor.position+b.heading*1.1,true)
	await physics_frame
	await physics_frame
	_require(b.mode=="stun" and b.wall_hits==0 and _count(live.events,"碎刺","1")==1,"a thorn immediately stops the first phase charge")
	_require(d.hp==d.VITALITY[0]-2. and d.span==2.86 and d.phase==d.Phase.OPEN,"one planted thorn costs exactly two and opens the full stun")
	var half: float = d.VITALITY[0]*.5
	d._resolve_hit(d.actor.position,d.hp-half-1.)
	_require(d.hp==half+1. and not d.combat.pending,"above half continues")
	d._resolve_hit(d.actor.position,1.)
	_require(d.hp==half and d.combat.pending and d.phase==d.Phase.OPEN,"exact half preserves stun")
	await _mode("tell")
	_require(d.combat.half_count==1 and d.combat.player.rolling,"half queues exactly one roll")
	_press(KEY_BRACKETRIGHT)
	_require(game.op.last_preset=="op_live_ball" and d.hp==half and d.combat.pending,"next hotkey selects isolated half-health arena")
	_press(KEY_BRACKETLEFT)
	_require(game.op.last_preset=="op_live_badger" and d.hp==d.VITALITY[0] and not d.combat.pending,"previous hotkey restores full health")
	_press(KEY_BRACKETRIGHT)
	d.combat.player.rng.seed = 10
	await _mode("stun",2200)
	live = d.combat
	_require(live.cues.lanes_made==0,"rolling badger never builds a lane")
	_require((live.player.bumps>=12 or live.player.roll_time==10.) and live.player.sequence>=2 and live.player.bumps==live.player.wall_hits+2*live.events.filter(func(e):return e.event=="碎刺").size(),"empty start stops on score or timeout")
	var last := Vector3.INF
	for e in live.events:
		if e.event=="撞岩":
			_require(last.distance_to(e.position)>.8,"must leave rock before another impact")
			last = e.position
	game.op.apply("op_live_ball")
	await _mode("tell")
	b = d.combat.player
	b.rng.seed = 10
	for i in 2:
		b._drop(b.actor.position+Vector3.RIGHT*(2.6+i*2.3),true)
	await _mode("stun",2200)
	_require((b.bumps>=12 or b.roll_time==10.) and b.bumps>=b.wall_hits+4 and b.bumps==b.wall_hits+2*d.combat.events.filter(func(e):return e.event=="碎刺").size(),"each broken spike adds two points")
	d._resolve_hit(d.actor.position,d.hp)
	_require(d.phase==d.Phase.DEFEATED and d.combat.finished and d.combat.poison_left==0,"lethal hit cancels all remaining actions")
	await _frames(97)
	_require(d.kind<0 and game.data.key==game.State.Key.GROUND,"one summit key through normal settlement")


func _general() -> void:
	game.op.apply("op_live_crab")
	await _meteor()
	var live = d.combat
	var c = live.player
	d._resolve_hit(d.actor.position,100.)
	_require(d.hp==d.VITALITY[1]-58. and d.combo==1,"meteor windup takes reduced damage")
	await _mode("stuck")
	var opening: float = d.span
	_require(game.life.health==72. and _count(live.events,"命中","陨石")==1 and c.opening.visible,"meteor impact once then green opening")
	var half: float = d.VITALITY[1]*.5
	d._resolve_hit(d.actor.position,d.hp-half)
	_require(d.hp==half and live.pending and not live.half,"cross-half queued during sand trap")
	await _frames(144)
	_require(c.mode=="stuck" and d.span==opening and game.life.health>=72. and live.half_count==0,"full safe punish time paid first")
	await _mode("lift")
	_require(live.half_count==1 and _count(live.events,"半血","执行")==1 and not c.shade,"only one transition without meteor shadow")
	var p := Vector3(0,60,0)
	for r in [4.99,5.,5.01]:
		_require(live.in_disc(p,5.,p+Vector3.RIGHT*r)==(r<=5.),"inclusive stamp radius %.2f"%r)
	_require(not live.in_disc(p,5.,p+Vector3.UP*2.11),"stamp respects vertical separation")
	game.body.position = c.point+Vector3.RIGHT*3.+Vector3.UP*.1
	game.body.velocity = Vector3.ZERO
	await _mode("pull")
	_require(_count(live.events,"命中","落印")==1 and not c.warning and c.rain.size()==9 and d.phase!=d.Phase.OPEN and not d.ring.visible and not c.opening,"stamp hits once and rain begins")
	var hp: float = game.life.health
	await _frames(42)
	_require(game.life.health>=hp and _count(live.events,"命中","落印")==1 and game.bag.drops.is_empty(),"rain and sand have no extra hits or loot")
	await _tell_mode()
	live.feinted = true
	c.begin_move("cut")
	_require(live.half_count==1 and c.fish.is_empty() and not c.veil,"cut follows cleared stamp")
	await _mode("blade")
	var blade = c.projectile
	game.op.apply("op_reset")
	await _frames(4)
	_require(not is_instance_valid(blade) and d.hp==d.VITALITY[1] and not d.combat.half,"retry removes travelling blade")
	await _meteor()
	await _mode("stuck")
	live = d.combat
	d._resolve_hit(d.actor.position,d.hp)
	_require(d.phase==d.Phase.DEFEATED and not live.pending and live.half_count==0,"full-to-zero skips transition")
	await _frames(100)
	_require(d.kind<0 and game.state.crab_won and game.data.boat and game.data.receipt,"first win grants persistent proof inside OP only")
	game.op.apply("op_play_meteor")
	await _frames(202)
	_require(d.preview and not d.combat and game.life.health==100. and not game.state.crab_won and d.preview.cues.lanes_made==0,"original rehearsal stays nonlethal")


func _side() -> void:
	for evade in [false,true]:
		game.op.apply("op_live_crab")
		await _tell_mode()
		var live = d.combat
		var general = live.player
		general.begin_move("side")
		await _frames(13)
		var locked: Vector3 = d.lock
		_require(general.armed and general.warning==null and live.cues.lanes_made==0,"lateral charge locks with no ground lane")
		if evade:
			Input.action_press("move_left")
			await _frames(24)
			Input.action_release("move_left")
		await _mode("dash")
		_require(d.lock==locked,"lateral charge keeps the announced lane")
		await _mode("rest")
		_require(_count(live.events,"命中","横行")==int(not evade) and game.life.health==(100. if evade else 78.),
			"step outside lateral charge" if evade else "lateral sweep hits once")
		_require(live.cues.lanes_made==0,"lateral charge never builds a lane")


func _cover() -> void:
	for attack in ["gun","cut"]:
		for portion in [.6,.22]:
			game.op.apply("op_live_crab")
			await _tell_mode()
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
			_require(game.life.health==100. and not general.projectile and d.combat.cues.lanes_made==0,"solid cover at %.2f absorbs %s"%[portion,attack])
			obstacle.queue_free()
			await _frames(3)
		game.op.apply("op_live_crab")
		await _tell_mode()
		var general = d.combat.player
		general.begin_move(attack)
		await _mode("rest")
		# Fish that settle on dry sand bite on their own account, apart from the shots.
		var shot_hits: int = _count(d.combat.events,"命中","鱼弹")
		var bites: int = _count(d.combat.events,"命中","小兵")
		var total := 100.-5.*shot_hits-5.*bites if attack=="gun" else 78.
		_require((shot_hits==3 or attack!="gun") and game.life.health==total and d.combat.cues.lanes_made==0,"unobstructed projectile total "+attack)


# Straight, level, unobstructed runs that start `from` metres out from the crab,
# longest first. A static lane can still hide a kerb the controller cannot cross,
# so callers confirm a candidate with the real controller.
func _runway(base: Vector3, from: float, need: float) -> Array:
	var lanes: Array = []
	for k in 48:
		var axis: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, k*TAU/48.)
		var p: Vector3 = base+axis*from
		var hit: Dictionary = game.ray(Vector3(p.x, 40., p.z), Vector3(p.x, -3., p.z))
		if hit.is_empty() or hit.normal.y < .7 or hit.position.y < .3 or absf(hit.position.y - base.y) > 1.:
			continue
		var start: Vector3 = hit.position
		var length := 0.
		for step in range(1, int(need/1.5)+1):
			var q: Vector3 = start+axis*step*1.5
			var floor: Dictionary = game.ray(Vector3(q.x, 40., q.z), Vector3(q.x, -3., q.z))
			if floor.is_empty() or floor.normal.y < .7 or floor.position.y < .3 or absf(floor.position.y - start.y) > 1.2:
				break
			if not game.ray(q+Vector3.UP*.5, q+axis*1.5+Vector3.UP*.5).is_empty():
				break
			length = step*1.5
		if length >= need:
			lanes.append([start, axis, length])
	lanes.sort_custom(func(a: Array, b: Array) -> bool: return a[2] > b[2])
	return lanes


# Sprint along a candidate lane with the real controller. The pending windup is
# frozen meanwhile so it cannot interfere.
func _dry_run(start: Vector3, axis: Vector3, frames: int) -> float:
	for i in frames:
		d.span = 9999.
		d.clock = 0.
		if i==0:
			game.body.position = start+Vector3.UP*.05
			game.body.velocity = Vector3.ZERO
			game.cam.position = game.controls.eye()
			game.cam.look_at(game.cam.position+axis)
			Input.action_press("move_forward")
			Input.action_press("sprint")
		await physics_frame
	var moved: float = game.body.position.distance_to(start)
	Input.action_release("move_forward")
	Input.action_release("sprint")
	return moved


func _lead() -> void:
	game.op.apply("op_live_crab")
	await _tell_mode()
	var lanes: Array = _runway(d.combat.player.origin, 6., 18.)
	var lane: Array = []
	for candidate: Array in lanes.slice(0, 8):
		if await _dry_run(candidate[0], candidate[1], 126) > 14.:
			lane = candidate
			break
	_require(not lane.is_empty(),"runway a runner can actually sprint")
	var caught: float = await _lead_trial(lane, false)
	var escaped: float = await _lead_trial(lane, true)
	_require(caught==76.,"straight-line runner is caught by the leap")
	_require(escaped==100.,"runner who stops at the ring escapes the leap")


# Sprint away along the lane with real input, so the crab reads a real heading.
# `stop` releases the keys the moment the landing ring appears.
func _lead_trial(lane: Array, stop: bool) -> float:
	game.op.apply("op_live_crab")
	await _tell_mode()
	var live = d.combat
	var general = live.player
	var start: Vector3 = lane[0]
	var axis: Vector3 = lane[1]
	game.life.health = 100.
	game.body.position = start+Vector3.UP*.05
	game.body.velocity = Vector3.ZERO
	game.cam.position = game.controls.eye()
	game.cam.look_at(game.cam.position+axis)
	Input.action_press("move_forward")
	Input.action_press("sprint")
	general.begin_move("leap")
	await _mode("leap_air")
	var ahead: float = general.point.distance_to(game.body.position)
	var speed: float = game.body.velocity.slide(Vector3.UP).length()
	if stop:
		Input.action_release("move_forward")
		Input.action_release("sprint")
	else:
		_require(ahead>3. and speed>3.,"leap aims ahead of a runner")
	var before := _count(live.events,"接地","跃砸")
	var waited := 0
	for i in 600:
		await physics_frame
		waited = i
		if _count(live.events,"接地","跃砸")>before:
			break
	print("LEAD stop=", stop, " ahead=", snappedf(ahead,.01), " speed=", snappedf(speed,.01), " gap=", snappedf(game.body.position.distance_to(general.point),.01), " hp=", game.life.health, " frames=", waited)
	Input.action_release("move_forward")
	Input.action_release("sprint")
	return game.life.health


func _leap() -> void:
	game.op.apply("op_live_crab")
	await _tell_mode()
	var live = d.combat
	var general = live.player
	var spot: Vector3 = _level_spot(general.origin, 18., 1.)
	_require(spot != Vector3.INF,"level spot 18 m from the bank")
	game.body.position = spot+Vector3.UP*.05
	game.body.velocity = Vector3.ZERO
	general.begin_move("leap")
	await _mode("leap_air")
	_require(general.point.distance_to(spot)<.6 and general.warning.visible and general.shade.visible,"leap locks the distant target and shows its landing ring")
	var landed := false
	for i in 600:
		await physics_frame
		if _count(live.events,"接地","跃砸")>0:
			landed = true
			break
	_require(landed and game.life.health==76. and _count(live.events,"命中","跃砸")==1 and general.mode=="rest","leap lands on the announced spot for 24")


func _hops() -> void:
	game.op.apply("op_live_crab")
	await _tell_mode()
	var live = d.combat
	var general = live.player
	live.half = true
	live.feinted = true
	general.begin_move("hops")
	await _mode("hop")
	_require(general.warning.visible and general.point.distance_to(game.body.position)<general.HOP_DROP,"first hop aims at a standing target")
	var landings := 0
	for i in 900:
		await physics_frame
		game.body.velocity = Vector3.ZERO
		landings = _count(live.events,"接地","蹦砸")
		if general.mode=="rest":
			break
	_require(landings==3 and general.mode=="rest" and _count(live.events,"命中","蹦砸")==3 and game.life.health==52.,"three hops each land for 16")


func _feint() -> void:
	game.op.apply("op_live_crab")
	await _tell_mode()
	var live = d.combat
	var general = live.player
	live.half = true
	general.begin_move("meteor")
	var probe := RandomNumberGenerator.new()
	var seed := 1
	for s in range(1, 500):
		probe.seed = s
		if probe.randf()<.2:
			seed = s
			break
	live.rng.seed = seed
	var opened: String = live.move_id
	var switched := false
	for i in 90:
		await physics_frame
		if live.move_id!=opened:
			switched = true
			break
	_require(switched and general.mode in ["side","gun","cut"] and live.move_id==general.mode and _count(live.events,"变招",general.mode)==1 and d.phase==d.Phase.TELL and general.shade==null,"second windup replaces the committed one")


func _no_lanes() -> void:
	for path in ["res://assets/岛屿/lagoon_island/boss_general.gd","res://assets/岛屿/lagoon_island/boss_badger.gd"]:
		_require(not FileAccess.get_file_as_string(path).contains(".lane("),"no lane call left in "+path.get_file())


# Most perpendicular clear run from `start`, for a target that walks across.
func _across(start: Vector3, axis: Vector3) -> Vector3:
	var best: Vector3 = axis.cross(Vector3.UP)
	var best_dot := 2.
	for candidate: Array in _runway(start, 0., 14.):
		var along: float = absf(candidate[1].dot(axis))
		if along < best_dot:
			best_dot = along
			best = candidate[1]
	return best


# Chase rules for the meteor and the hops, driven by real key input: standing or
# walking never leaves the ring, a sprint does, and stopping once the ring has
# committed is still a hit. `late` walks until the ring turns red, then sprints.
func _chase_trial(attack: String, method: String) -> Dictionary:
	game.op.apply("op_live_crab")
	await _tell_mode()
	var live = d.combat
	var general = live.player
	live.feinted = true
	live.half = attack=="hops"
	# Reversing costs 0.7 s of the half second that decides the hit, so a sprinter
	# turns only as a hop lands, and the lane must stay dry for 21 m of sprinting.
	var sprinting := method in ["sprint","late"]
	var lanes: Array = _runway(general.origin, 4.8, 15.)
	_require(not lanes.is_empty(),"flat runway for "+attack+" "+method)
	var lane: Array = []
	for candidate: Array in lanes.slice(0, 6):
		var moved: float = await _dry_run(candidate[0], candidate[1], 193 if sprinting else 170)
		if moved > (21. if sprinting else 13.):
			lane = candidate
			break
	_require(not lane.is_empty(),"chase runway a runner can follow "+attack+" "+method)
	if lane.is_empty():
		return {"hp":0.,"hits":-1,"drops":0,"locks":0,"landings":0,"degraded":0,"lanes":0}
	var start: Vector3 = lane[0]
	var axis: Vector3 = lane[1]
	var tag := "陨石" if attack=="meteor" else "蹦砸"
	game.life.health = 100.
	game.body.position = start+Vector3.UP*.05
	game.body.velocity = Vector3.ZERO
	var heading := _across(start, axis) if method=="side" else axis
	var limit := 12. if method=="side" else 13.
	if sprinting:
		limit = minf(limit, lane[2]-5.5)
	game.cam.position = game.controls.eye()
	game.cam.look_at(game.cam.position+heading)
	general.begin_move(attack)
	var lane_axis := heading
	var frozen_at := -1
	var locks := 0
	var drops := 0
	var was_frozen := false
	var last_hp: float = game.life.health
	var offs: Array = []
	for i in 700:
		# Walkers turn back at the far end of the lane and head out again near the
		# start; `turn` doubles back twice on the way.
		var along: float = (game.body.position-start).slide(Vector3.UP).dot(lane_axis)
		if (not sprinting and ((along>limit and heading.dot(lane_axis)>0.) or (along<1. and heading.dot(lane_axis)<0.))) or (method=="turn" and (i==70 or i==110)):
			heading = -heading
			game.cam.look_at(game.cam.position+heading)
		if (method=="sprint" or (method=="late" and frozen_at>=0)):
			Input.action_press("sprint")
		if method!="stand" and not (method=="stop" and frozen_at>=0):
			Input.action_press("move_forward")
		else:
			Input.action_release("move_forward")
		await physics_frame
		# Where the body stood and how fast it moved at every landing.
		var grounds: Array = live.events.filter(func(e):return e.event=="接地" and e.detail==tag)
		var landed := grounds.size()>offs.size()
		if landed:
			var spot: Vector3 = grounds.back().position
			offs.append({"off":snappedf(game.body.position.distance_to(spot),.01),"speed":snappedf(game.body.velocity.slide(Vector3.UP).length(),.01),"along":snappedf(along,.01)})
		# A sprinter past the mark turns back only on the frame a hop lands: a hop
		# is too short to finish a reversal before its own ring commits.
		if landed and sprinting and attack=="hops" and along>limit:
			heading = -heading
			game.cam.look_at(game.cam.position+heading)
		# Count the ring commits and the health drops as they happen.
		if general.frozen and not was_frozen:
			locks += 1
			if frozen_at<0:
				frozen_at = i
		was_frozen = general.frozen
		if game.life.health<last_hp:
			drops += 1
		last_hp = game.life.health
		if general.mode in ["rest","stuck"] or live.finished:
			break
	Input.action_release("move_forward")
	Input.action_release("sprint")
	var tail: Array = live.events
	var result := {"hp":game.life.health, "hits":_count(tail,"命中",tag), "drops":drops, "locks":locks,
		"landings":_count(tail,"接地",tag), "degraded":tail.filter(func(e):return e.event=="降级").size(), "lanes":live.cues.lanes_made,
		"lane":snappedf(lane[2],.01), "limit":snappedf(limit,.01), "offs":offs, "off":snappedf(game.body.position.distance_to(general.point),.01)}
	print("CHASE ",attack," ",method," ",result)
	return result


func _chase() -> void:
	for attack in ["meteor","hops"]:
		var want := 1 if attack=="meteor" else 3
		for method in ["stand","out","side","stop","turn"]:
			var r := await _chase_trial(attack, method)
			_require(r.hits==want and r.drops==want and r.landings==want and r.locks==want and r.degraded==0 and r.lanes==0,"%s %s: standing or walking stays inside the ring"%[attack,method])
		for method in ["sprint","late"]:
			var r := await _chase_trial(attack, method)
			var how := "a held sprint clears the ring" if method=="sprint" else "sprinting from the red ring still clears it"
			_require(r.hits==0 and r.drops==0 and r.landings==want and r.locks==want and r.degraded==0 and r.lanes==0,"%s %s: %s"%[attack,method,how])


# Phase two charge: 2-3 segments with a fresh lock each and no recovery in
# between, or one segment that hands over to a full meteor or hop windup.
func _chain_trial(segments: int, follow: String, half: bool, queued := false) -> Dictionary:
	game.op.apply("op_live_crab")
	await _tell_mode()
	var live = d.combat
	var general = live.player
	live.half = half
	live.feinted = true
	game.life.health = 100.
	general.begin_move("side")
	general.plan_charge(segments, follow)
	live.pending = queued
	var mark: int = live.events.size()
	var spans: Array[float] = []
	var last := ""
	for i in 900:
		await physics_frame
		if general.mode!=last:
			last = general.mode
			if last in ["side","meteor","hops"]:
				spans.append(d.span)
		if (follow!="" and live.move_id==follow and general.mode in ["falling","hop"]) or general.mode in ["rest","stuck","lift"] or live.finished:
			break
	var tail: Array = live.events.slice(mark)
	return {"locks":_count(tail,"锁定","side"), "dashes":_count(tail,"分段","横向冲锋"), "rests":_count(tail,"分段","收势"),
		"hand":_count(tail,"连招",follow), "half":_count(tail,"半血","执行"), "spans":spans, "move":live.move_id, "lanes":live.cues.lanes_made}


func _chain() -> void:
	for segments in [2,3]:
		var r := await _chain_trial(segments, "", true)
		_require(r.locks==segments and r.dashes==segments and r.rests==1 and r.spans.size()==segments and is_equal_approx(r.spans[0],.65) and is_equal_approx(r.spans[1],.30) and r.lanes==0,"phase two charge runs %d segments without a recovery"%segments)
	for follow in ["meteor","hops"]:
		var r := await _chain_trial(1, follow, true)
		var full: float = 1.36 if follow=="meteor" else .36
		_require(r.locks==1 and r.dashes==1 and r.rests==0 and r.hand==1 and r.move==follow and r.spans.size()==2 and is_equal_approx(r.spans[1],full) and r.lanes==0,"single charge hands over to a full "+follow+" windup")
	var first := await _chain_trial(3, "meteor", false)
	_require(first.locks==1 and first.dashes==1 and first.rests==1 and first.hand==0 and first.spans.size()==1,"phase one stays a single charge")
	var queued := await _chain_trial(1, "meteor", true, true)
	_require(queued.dashes==1 and queued.hand==0 and queued.half==1 and queued.move=="seal","queued half-health transition wins over a handover")
	game.op.apply("op_live_crab")
	await _tell_mode()
	var live = d.combat
	live.half = true
	live.rng.seed = 20261226
	var counts := {"2":0,"3":0,"meteor":0,"hops":0}
	for i in 800:
		var plan: Array = live._charge_plan()
		if plan[0]==2:
			counts["2"] += 1
		elif plan[0]==3:
			counts["3"] += 1
		else:
			counts[plan[1]] += 1
	print("CHAIN plan counts=",counts)
	_require(absf(counts["2"]-240.)<48. and absf(counts["3"]-200.)<40. and absf(counts["meteor"]-200.)<40. and absf(counts["hops"]-160.)<32. and counts["2"]+counts["3"]+counts["meteor"]+counts["hops"]==800,"phase two charge endings stay near 30/25/25/20")


func _crab_weapons() -> void:
	game.op.apply("op_live_crab")
	d.actor.position = Vector3(40.,45.,0.)
	d.actor.rotation = Vector3.ZERO
	game.body.position = d.actor.position+Vector3.FORWARD*3.8
	game.cam.position = game.body.position+Vector3.UP*1.4
	game.cam.look_at(d.actor.position+Vector3.UP*.22)
	for phase in [d.Phase.ARRIVAL,d.Phase.TRACK,d.Phase.TELL,d.Phase.STRIKE,d.Phase.RECOVER,d.Phase.OPEN]:
		d._next(phase,3.42,"probe")
		var scale := 1. if phase==d.Phase.OPEN else .58
		var before: float = d.hp
		d.reload = 0.
		d.hit(true)
		_require(is_equal_approx(before-d.hp,7.25*scale) and not d.last_hit_crit,"pistol body phase %d"%phase)
		before = d.hp
		d.reload = 0.
		d.hit(false)
		_require(is_equal_approx(before-d.hp,11.5*scale),"ordinary melee phase %d"%phase)
		before = d.hp
		d.claw_hit(d.actor.position,game.claw.SWEEP_POWER)
		_require(is_equal_approx(before-d.hp,28.*scale),"sweep phase %d"%phase)
		before = d.hp
		d.claw_hit(d.actor.position,game.claw.BUBBLE_POWER)
		_require(is_equal_approx(before-d.hp,6.*scale),"bubble phase %d"%phase)


func _continuous_damage() -> void:
	for which in [0,1]:
		game.op.apply("op_live_badger" if which==0 else "op_live_crab")
		game.body.position = d.actor.position+Vector3.RIGHT*3.
		game.cam.position = game.controls.eye()
		game.cam.look_at(d.actor.position+Vector3.UP*.79)
		if which==0:
			d.hit(false)
			_require(is_equal_approx(d.VITALITY[0]-d.hp,6.96),"knife in live arrival")
			d._next(d.Phase.OPEN,2.86,"眩晕")
			d.reload = 0.
			var prior: float = d.hp
			d.hit(false)
			_require(is_equal_approx(prior-d.hp,12.),"knife during stun")
		d._next(d.Phase.STRIKE,1.,"probe")
		d.hp = d.VITALITY[which]*.5+1.
		d.claw_hit(d.actor.position,6.)
		_require(d.combat.pending and d.phase==d.Phase.STRIKE,"cross half without interrupting strike")
		d.hp = 1.
		d.claw_hit(d.actor.position,6.)
		var hits: int = d.combo
		d.claw_hit(d.actor.position,6.)
		_require(d.hp==0. and d.phase==d.Phase.DEFEATED and not d.combat.pending and d.combo==hits,"lethal followup cancels transition and rejects late hits")


func _ranged_transition() -> void:
	game.op.apply("op_live_crab")
	for frame in 78:
		d.tick(1./60.)
	_require(d.combat.player.mode=="track","live approach before distant hit")
	game.body.position = d.actor.position+Vector3.RIGHT*16.
	d.hp = d.VITALITY[1]*.5+1.
	game.cam.position = game.controls.eye()
	game.cam.look_at(d.actor.position+Vector3.UP)
	_require(d.hit(true).is_finite() and d.combat.pending,"clear distant shot crosses half")
	for frame in 60:
		d.tick(1./60.)
	_require(d.combat.half_count==1 and d.combat.player.mode=="lift","distant pistol hit queues stamp outside melee range")


func _pier_swimmer() -> void:
	game.op.apply("op_live_crab")
	d.actor.position = game.PIER
	game.body.position = Vector3(35.78854,-1.15406,12.58125)
	for i in 150:
		d.tick(1./60.)
	_require(d.combat.take==1 and d.combat.player.mode!="track","jetty approach can target nearby swimmer")


func _volley() -> void:
	# Isolate shot geometry above terrain. Cover tests use the real shore.
	for sample in ["straight","fan","gap","step","early","late","cancel"]:
		game.op.apply("op_live_crab")
		await _tell_mode()
		var live = d.combat
		var c = live.player
		d.actor.position = Vector3(40.,45.,0.)
		game.body.position = d.actor.position+Vector3.FORWARD*(9.96 if sample=="gap" else 3.7)
		live.half = sample!="straight" and sample!="step"
		live.feinted = true
		c.begin_move("gun")
		for i in 46:
			d.tick(1./60.)
			if c.mode=="shot":
				break
		var lanes := 5 if live.half else 1
		_require(c.shots.size()==lanes and c.lanes.size()==lanes and live.cues.lanes_made==0 and absf(live.events.back().at-live.events.filter(func(e):return e.detail=="海鲜炮台").back().at-.75)<.018,"first volley timing "+sample)
		if live.half:
			var left: Vector3 = c.lanes[0].slide(Vector3.UP)
			var right: Vector3 = c.lanes[4].slide(Vector3.UP)
			_require(absf(rad_to_deg(left.angle_to(right))-60.)<.01,"five lanes span sixty degrees")
		var followed: bool = sample in ["gap","step"]
		if followed:
			game.body.position.x += 1.05
		if sample=="cancel":
			game.withdraw("测试")
			_require(live.finished and c.shots.is_empty() and c.fired==0,"retreat clears first wave")
			continue
		d.grace = .49 if sample=="early" else (.30 if sample=="late" else 0.)
		var last := 100.
		var impacts := 0
		for i in 110:
			d.tick(1./60.)
			if i==9 and followed:
				var want: Vector3 = (game.body.position+Vector3.UP*.96-c.muzzle).normalized()
				_require(c.lanes[c.lanes.size()/2].angle_to(want)<.01,"later waves follow the moved target "+sample)
			if game.life.health<last:
				impacts += 1
				_require(game.body.velocity.length()>.1 and last-game.life.health==(8. if live.half else 5.),"one push and damage per wave")
				game.body.velocity = Vector3.ZERO
				last = game.life.health
			if i==87:
				_require(c.shots.size()==lanes*2,"last two waves outlive first")
		# A sidestep that ends in a stop is followed by waves two and three; wave one was already away.
		var expected := 2 if followed else (0 if sample=="early" else (1 if sample=="late" else 3))
		var contacts: Array = live.events.filter(func(e):return e.detail=="鱼弹" and e.event in ["命中","闪避"])
		_require(contacts.map(func(e):return e.wave)==([2,3] if followed else [1,2,3]),"one contact per wave "+sample)
		var events: Array = live.events.filter(func(e):return e.event=="发射")
		_require(events.size()==3 and absf(events[2].at-events[0].at-.30)<.001 and impacts==expected and c.mode=="rest","all waves and independent dodges "+sample)


# A fish that comes down on dry sand keeps hopping after the target: three in
# phase one, five at most in phase two, one shot each, five a bite, gone after
# eight seconds, and taken away when the fight is left.
func _minions() -> void:
	game.op.apply("op_live_crab")
	await _tell_mode()
	var cannon = d.combat.player
	d.combat.feinted = true
	cannon.begin_move("gun")
	await _mode("shot")
	await _frames(3)
	var missile: Dictionary = cannon.shots[0]
	var previous_hp: float = d.hp
	game.cam.position = game.controls.eye()
	game.cam.look_at(missile.node.global_position)
	_require(cannon.aimed_fish(true).get("flying",false),"airborne fish can be targeted")
	_require(d.swat(true).is_finite() and missile.landed and missile.node==null and d.hp==previous_hp,"interception spends one fish and leaves boss intact")
	_require(not d.swat(true).is_finite(),"intercepted fish cannot be hit twice")
	for half in [false,true]:
		game.op.apply("op_live_crab")
		await _tell_mode()
		var live = d.combat
		var c = live.player
		live.feinted = true
		live.half = half
		var spot: Vector3 = _brood_lane(c.origin)
		_require(spot != Vector3.INF,"dry landing ground for the whole fan")
		if spot == Vector3.INF:
			return
		game.body.position = spot+Vector3.UP*.05
		game.body.velocity = Vector3.ZERO
		game.life.health = 100.
		c.begin_move("gun")
		for i in 200:
			d.tick(1./60.)
			if c.mode=="rest":
				break
		var want := 5 if half else 3
		_require(c.mode=="rest" and c.minions.size()==want,"%d fish settle on dry sand in phase %s"%[want,"two" if half else "one"])
		# They flop, then hop at the target and bite for five each time they arrive.
		# The crab stays in its recovery meanwhile, so no other hit can land.
		game.life.health = 100.
		var last := 100.
		var bites := 0
		var closest := INF
		for i in 180:
			d.span = 9999.
			d.clock = 0.
			d.tick(1./60.)
			if game.life.health<last:
				_require(is_equal_approx(last-game.life.health,5.),"one bite costs five")
				last = game.life.health
				bites += 1
			for m in c.minions:
				closest = minf(closest,(m.node.position-game.body.position).slide(Vector3.UP).length())
		_require(bites>=1 and closest<=.95,"the brood hops up to a standing target and bites")
		# One shot pops the fish on the aim line; a shot that misses it pops nothing.
		game.cam.position = game.controls.eye()
		game.cam.rotation = Vector3(1.4,0.,0.)
		_require(not live.swat_minion(true).is_finite(),"a shot above the fish pops nothing")
		var before: int = c.minions.size()
		var fish: Node3D = c.minions[0].node
		_look(fish.position+Vector3.UP*.3)
		_require(live.swat_minion(true).is_finite() and c.minions.size()==before-1,"one shot pops the fish on the aim line")
		# The rest dry out after eight seconds.
		for i in 600:
			d.span = 9999.
			d.clock = 0.
			game.life.health = 100.
			d.tick(1./60.)
			if c.minions.is_empty():
				break
		_require(c.minions.is_empty(),"every fish is gone after eight seconds")
	# A fish that comes down in the water is only a splash.
	game.op.apply("op_live_crab")
	await _tell_mode()
	var wet_live = d.combat
	var w = wet_live.player
	wet_live.feinted = true
	var wet := Vector3.INF
	for k in 48:
		var axis: Vector3 = Vector3.RIGHT.rotated(Vector3.UP,k*TAU/48.)
		var open := true
		for reach in [8.5,9.,9.6,10.2]:
			var p: Vector3 = w.origin+axis*reach
			var floor: Dictionary = game.ray(Vector3(p.x,40.,p.z),Vector3(p.x,-3.,p.z))
			if not floor.is_empty() and floor.position.y>=.3:
				open = false
				break
		if open:
			wet = w.origin+axis*6.
			break
	_require(wet != Vector3.INF,"open water behind a standing spot")
	if wet != Vector3.INF:
		game.body.position = wet+Vector3.UP*.05
		game.body.velocity = Vector3.ZERO
		game.life.health = 100.
		w.begin_move("gun")
		for i in 200:
			d.tick(1./60.)
			if w.mode=="rest":
				break
		_require(w.mode=="rest" and w.minions.is_empty(),"a fish that comes down in the water is only a splash")
	# Leaving the fight takes the brood with it.
	game.op.apply("op_live_crab")
	await _tell_mode()
	var leaving = d.combat
	var g = leaving.player
	leaving.feinted = true
	var seat: Vector3 = _brood_lane(g.origin)
	_require(seat != Vector3.INF,"dry landing ground for the retreat trial")
	if seat != Vector3.INF:
		game.body.position = seat+Vector3.UP*.05
		game.body.velocity = Vector3.ZERO
		game.life.health = 100.
		g.begin_move("gun")
		for i in 200:
			d.tick(1./60.)
			if g.mode=="rest":
				break
		_require(g.minions.size()==3,"fish settle before the retreat")
		game.withdraw("测试")
		_require(g.minions.is_empty(),"retreat clears the brood")


# A standing spot six metres from the crab with dry sand under every landing
# point of the five-lane fan, waves one to three.
func _brood_lane(origin: Vector3) -> Vector3:
	for candidate: Array in _runway(origin,6.,12.):
		var axis: Vector3 = candidate[1]
		var dry := true
		for lane in [-2,-1,0,1,2]:
			for reach in [8.5,9.,9.6,10.2]:
				var p: Vector3 = origin+axis.rotated(Vector3.UP,deg_to_rad(15.*lane))*reach
				var floor: Dictionary = game.ray(Vector3(p.x,40.,p.z),Vector3(p.x,-3.,p.z))
				if floor.is_empty() or floor.normal.y<.7 or floor.position.y<.3:
					dry = false
					break
			if not dry:
				break
		if dry:
			return candidate[0]
	return Vector3.INF


func _rings() -> void:
	for radius in [3.,5.,7.,9.,11.]:
		game.op.apply("op_live_crab")
		await _tell_mode()
		var live = d.combat
		var c = live.player
		live.feinted = true
		c.begin_move("seal")
		var stamp = c.stamp
		_require(c.mode=="lift" and c.ringed and stamp.beads.instance_count==216 and stamp.bands.size()==3 and stamp.bands.all(func(b): return not b.visible),"no painted strips before the water rises")
		for r in [1.85,4.15,5.85,8.15,9.85,12.15]:
			_require(stamp.touches(r),"body tangent at %.2f"%r)
		for r in [0.,1.84,4.16,5.84,8.16,9.84,12.16]:
			_require(not stamp.touches(r),"clear at %.2f"%r)
		var seat := _level_spot(c.point,radius,1.)
		_require(seat.is_finite(),"dry standing position %.1f"%radius)
		game.body.position = seat
		game.body.velocity = Vector3.ZERO
		_require(not stamp.hits(live,seat+Vector3.UP*4.),"no contact through another floor")
		if radius==7.:
			var cover := StaticBody3D.new()
			var shape := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = Vector3(1.,4.,1.)
			shape.shape = box
			cover.add_child(shape)
			game.add_child(cover)
			cover.position = seat.lerp(c.point,.5)+Vector3.UP
			await _frames(3)
			_require(not stamp.hits(live,seat),"rock between centre and foot blocks the seal")
			cover.queue_free()
		await _frames(100)
		_require(stamp.screen.visible and stamp.bands.all(func(b): return b.visible) and stamp.water.get_shader_parameter("level")>2. and _count(live.events,"命中","落印")==0,"raised water harmless")
		var hp: float = game.life.health
		await _mode("pull")
		var hit := int(radius in [3.,7.,11.])
		_require(_count(live.events,"命中","落印")==hit and _count(live.events,"潮环","外推")==0 and game.life.health==hp-hit*32,"single impact or safe lane at %.1f"%radius)
		await _frames(16)
		_require(not is_instance_valid(stamp) and game.drag_scale()==1.,"water and tint released")


	# Offshore has five simultaneous bands with no shore slow.
	game.op.apply("op_live_sea")
	await _tell_mode(1100)
	var offshore = d.combat.player
	var fight = d.combat
	fight.half = true
	fight.feinted = true
	var picks := 0
	for i in 150:
		var previous: String = fight.last_move
		if fight._pick()=="seal":
			_require(previous!="seal","ultimate separated by another attack")
			picks += 1
	_require(picks>0 and fight.half_count==0,"random seal leaves threshold count alone")
	var before_cut: float = game.life.health
	offshore.begin_move("cut")
	await _frames(68)
	_require(offshore.cur.x>1. and offshore.cur.y>1.,"both claws raised")
	await _mode("blade")
	_require(offshore.cur.x<0. and offshore.cur.y<0.,"claws strike together")
	await _frames(20)
	var bay: MeshInstance3D = game.map.get_node("Water")
	var patch: MeshInstance3D = offshore.breaker
	var grid: Vector4 = patch.get_instance_shader_parameter("breaker_grid")
	var cutout: Vector4 = bay.get_instance_shader_parameter("breaker_grid")
	_require(patch.mesh.material==bay.mesh.material and grid.z==-cutout.z and grid.z>=18. and grid.x==cutout.x and grid.y==cutout.y,"local ocean subdivision matches bay bounds and material")
	var front: Vector4 = patch.get_instance_shader_parameter("breaker_front")
	_require(front.z>3. and front.z<5. and Vector2(front.x,front.y).distance_to(Vector2(offshore.point.x,offshore.point.z))<.001,"swell stays centred on claw impact")
	await _frames(20)
	var later: Vector4 = patch.get_instance_shader_parameter("breaker_front")
	_require(absf(later.z-front.z-3.2)<.17 and is_equal_approx(later.w,offshore.BREAKER_HEIGHT),"swell follows the moving damage crest")
	await _frames(35)
	_require(is_equal_approx(before_cut-game.life.health,22.),"one water blade hit across the whole crest")
	await _mode("rest")
	await _frames(17)
	_require(not offshore.breaker and bay.get_instance_shader_parameter("breaker_grid")==Vector4.ZERO,"natural recovery restores uninterrupted water")
	offshore.begin_move("cut")
	await _mode("blade")
	d.grace = 1.37
	await _frames(80)
	_require(_count(fight.events,"闪避","水刃")==1 and _count(fight.events,"命中","水刃")==1,"dodge leaves the passing wave harmless")
	d.grace = 0.
	offshore.begin_move("seal")
	_require(not offshore.breaker and bay.get_instance_shader_parameter("breaker_grid")==Vector4.ZERO,"interrupting the wave restores the whole bay")
	_require(offshore.far and offshore.water_move and offshore.stamp.bands.size()==5 and not offshore.veil and game.drag_scale()==1.,"five raised offshore bands without speed penalty")
	var seal = offshore.stamp
	_require(not seal.bands[0].visible,"no surface stamp at start")
	await _frames(90)
	_require(seal.bands.all(func(b):return b.visible),"all five airborne bands visible")
	for r in [3.,7.,11.,15.,19.,20.15]:
		_require(seal.touches(r,seal.radii),"offshore wave at %.2f"%r)
	for r in [0.,5.,9.,13.,17.,20.16]:
		_require(not seal.touches(r,seal.radii),"offshore escape at %.2f"%r)
	_require(seal.hits(d.combat,seal.centre+Vector3.RIGHT*19.) and not seal.hits(d.combat,seal.centre+Vector3.RIGHT*17.),"outer band and safe lane use same geometry")
	await _mode("pull")
	_require(not seal.bands[0].visible,"no surface stamp on impact")
	_require(game.drag_scale()==1.,"offshore remains free to move")


# Cross the same shallow-water crest at the apex of each actual board jump.
func _surf_jump() -> void:
	for hold in [0,3,20]:
		game.op.apply("op_live_lake_cut")
		var live = d.combat
		await _mode("blade")
		_require(game.ride and live.player.water_move,"board ready for the crest")
		var hp: float = game.life.health
		var lift := 0.
		var start := 26 if hold==3 else 4
		for i in 84:
			if hold and i==start:
				Input.action_press("jump")
			if i==start+hold:
				Input.action_release("jump")
			await physics_frame
			if i==46:
				lift = game.body.position.y-game.water.board_level(game.body.position)
		var damage: float = hp-game.life.health
		print("SURF hold=",hold," height=",lift," damage=",damage)
		_require(game.ride and (lift>2.5 if hold==20 else (lift>.82 and lift<.91 if hold==3 else lift<.05)),"board height at crossing %d"%hold)
		_require(is_equal_approx(damage,0. if hold==20 else 22.),"only held jump clears crest %d"%hold)


func _slow() -> void:
	game.op.apply("op_live_crab")
	await _tell_mode()
	var live = d.combat
	var c = live.player
	var lanes: Array = _runway(c.origin, 9., 9.)
	_require(not lanes.is_empty(),"level runway for the speed trial")
	var lane: Array = lanes[0]
	game.body.position = lane[0]+Vector3.UP*.05
	game.body.velocity = Vector3.ZERO
	live.feinted = true
	c.begin_move("seal")
	await _frames(2)
	_require(c.mode=="lift" and game.drag_scale()==.4,"windup presses the target")
	game.cam.position = game.controls.eye()
	game.cam.look_at(game.cam.position+lane[1])
	var start: Vector3 = game.body.position
	Input.action_press("move_forward")
	await _frames(60)
	var pressed: float = game.body.position.distance_to(start)
	Input.action_release("move_forward")
	_require(c.mode=="lift" and pressed>1.15 and pressed<1.8,"forty percent speed through the windup")
	await _mode("pull")
	_require(game.drag_scale()==1.,"press ends at contact")
	await _frames(8)
	start = game.body.position
	Input.action_press("move_forward")
	await _frames(60)
	var freed: float = game.body.position.distance_to(start)
	Input.action_release("move_forward")
	_require(freed>3.2 and freed<3.95,"full speed after the ultimate")


func _run() -> void:
	await _open_world()
	await _mountain()
	await _general()
	await _side()
	await _cover()
	await _volley()
	await _minions()
	await _rings()
	await _surf_jump()
	await _slow()
	await _leap()
	await _lead()
	await _hops()
	await _feint()
	await _chase()
	await _chain()
	_no_lanes()
	_crab_weapons()
	_continuous_damage()
	_ranged_transition()
	_pier_swimmer()
	scene.queue_free()
	await _frames(10)
	print("BOSS-MOVES-CHECK ","FAIL" if bad else "PASS")
	quit(1 if bad else 0)
