extends "boss_director.gd"
## Live adapter. This node belongs to one IslandEncounter and owns no rewards.
## Damage is provisional for the first F playtest. HP and weapon power stay in IslandEncounter.
const POWER := {"前爪横扫":20., "冲锋":16., "弹球":27.5, "毒刺 · 中毒":6., "横行":22., "鱼弹":5., "陨石":28., "落印":32., "水刃":22., "跃砸":24., "蹦砸":16.}
const TELLS := ["meteor","side","gun","cut"]
const STRAFE_SPEED := 3.4
const SEED := 20261225
const POISON_TICKS := 3
var poison_left := 0
var poison_at := 0.
var cycle := 0
var half_count := 0
var moving := false
var rng := RandomNumberGenerator.new()
var last_move := ""
var feinted := false
var strafe := 1.
var strafe_clock := 0.


func channel() -> StringName:
	return &"boss_combat"


func attach(host) -> void:
	run = host
	duel = run.duel
	if run.test:
		rng.seed = SEED
	else:
		rng.randomize()
	looping = false
	cues = Signals.new()
	add_child(cues)
	cues.setup(run)
	if duel.kind==0:
		arena = run.summit
		player = Badger.new()
		player.start(self,"live")
	else:
		player = General.new()
		player.bind(self)
		player.far = run.tides.offshore
		player.paid = run.tides.manual
		player.water = run.tides.start
	move_id = "arrival"
	if duel.kind==1 and run.tides.passage:
		_sync_arrival()
	record("入场",duel.NAMES[duel.kind])


func _sync_arrival() -> void:
	var passage = run.tides.passage
	duel.text = passage.text
	duel.clock = passage.clock
	duel.span = passage.span


func threshold(before: float) -> void:
	var total: float = duel.VITALITY[duel.kind]
	if half or pending or duel.hp<=0. or before*2.<=total or duel.hp*2.>total:
		return
	pending = true
	record("半血","排队")


func _next_attack() -> void:
	take += 1
	segment = 0
	seen.clear()
	feinted = false
	duel.pattern = take
	duel.ring.hide()
	if pending:
		pending = false
		half = true
		half_count += 1
		cycle = 0
		last_move = "" if duel.kind==0 else "seal"
		move_id = "ball" if duel.kind==0 else "seal"
		record("半血","执行")
		if duel.kind==0:
			player.transition()
		else:
			player.begin_move("seal")
	elif duel.kind==0:
		move_id = "ball" if half else "charge"
		player.begin_chain(true)
	else:
		move_id = _pick()
		player.begin_move(move_id)
		if half and move_id=="side":
			var plan: Array = _charge_plan()
			player.plan_charge(plan[0],plan[1])
			feinted = true
	record("出招",duel.text)


# Weighted pick by range and footing. The same move twice in a row is rare, and a
# target that keeps away or climbs gets the leap instead of a polite walk.
func _pick() -> String:
	var here: Vector3 = duel.actor.position
	var feet: Vector3 = run.body.position
	var dist := here.distance_to(duel._flat_player(here))
	var weights := {}
	if player.on_water():
		weights = {"side":3.,"meteor":4. if half else 3.5,"gun":2.5}
		if half:
			weights["cut"] = 2.5
	elif dist>10.8 or absf(feet.y-here.y)>2.35:
		weights = {"leap":5.,"gun":3.}
	elif half:
		weights = {"side":3.,"meteor":4.,"gun":2.5,"cut":2.5,"hops":3. if dist<6.5 else 2.,"leap":1.}
	else:
		weights = {"side":3.,"meteor":3.5,"gun":2.5,"leap":1.}
	if half and last_move!="seal":
		weights["seal"] = 1.5
	if weights.has(last_move):
		weights[last_move] *= .12
	var total := 0.
	for id: String in weights:
		total += weights[id]
	var roll := rng.randf()*total
	for id: String in weights:
		roll -= weights[id]
		if roll<=0.:
			last_move = id
			return id
	last_move = "meteor"
	return "meteor"


# Phase two charge endings: two or three segments, or one segment that hands
# over to a full meteor or hop windup. Phase one never plans either.
func _charge_plan() -> Array:
	var roll := rng.randf()
	if roll<.30:
		return [2,""]
	if roll<.55:
		return [3,""]
	if roll<.80:
		return [1,"meteor"]
	return [1,"hops"]


# Phase two: a single charge hands straight over to a full windup, with no
# recovery or approach in between. A queued half-health transition still wins.
func hand_over(id: String) -> void:
	if finished:
		return
	if pending:
		_next_attack()
		return
	take += 1
	segment = 0
	seen.clear()
	duel.pattern = take
	duel.ring.hide()
	move_id = id
	last_move = id
	record("连招",id)
	player.begin_move(id)
	record("出招",duel.text)


# A committed windup can be swapped once its cue is on screen. The replacement
# gets its own full windup, so the switch reads as a trick, not a skipped tell.
func _feint(t: float) -> void:
	if not half or feinted or t<.5 or not (player.mode in TELLS):
		return
	feinted = true
	if rng.randf()>=.2:
		return
	var options: Array = TELLS.duplicate()
	options.erase(player.mode)
	take += 1
	segment = 0
	seen.clear()
	duel.pattern = take
	move_id = options[rng.randi()%options.size()]
	last_move = move_id
	record("变招",move_id)
	player.begin_move(move_id)


func _approach() -> void:
	move_id = "track"
	player.mode = "track"
	if duel.kind==1:
		player.rest_span = rng.randf_range(.42,.62)
		stage(duel.Phase.TRACK,rng.randf_range(.34,.6)*(.8 if half else 1.),"逼近")
	else:
		stage(duel.Phase.TRACK,1.12,"逼近")


func finish() -> void:
	if finished:
		return
	if pending:
		_next_attack()
		return
	if duel.kind==1 and move_id!="arrival" and rng.randf()<(.34 if half else .22):
		record("连招",move_id)
		_next_attack()
		return
	_approach()


func stage(phase: int, seconds: float, title: String) -> void:
	super.stage(phase,seconds,title)
	if phase==duel.Phase.STRIKE:
		duel.strike_hit_player = false
		duel.strike_dodged = false
		duel.dodged = false
	if phase==duel.Phase.OPEN:
		duel.body_contact_cd = 0.


func predict(tag: String, at: Vector3, once := true, wave := 0) -> void:
	if finished or duel.kind<0 or duel.phase==duel.Phase.DEFEATED or not POWER.has(tag):
		return
	var key := "%d/%s/%d"%[segment,tag,wave]
	if once and seen.has(key):
		return
	seen[key] = true
	var thorn := tag=="毒刺 · 中毒"
	if duel.grace>0. or run.burst>0.:
		record("闪避",tag,at,wave)
		if not thorn:
			duel._consume_dodge()
		return
	if thorn:
		poison_left = POISON_TICKS
		poison_at = elapsed+1.
	else:
		duel.strike_hit_player = true
		duel.body_contact_cd = duel.BODY_CONTACT_CD
	record("命中",tag,at,wave)
	var push: Vector3 = run.body.position-at
	if push.slide(Vector3.UP).length_squared()<.01:
		push = player.heading if duel.kind==0 else player.dir
	duel._hurt_player(8. if tag=="鱼弹" and half else POWER[tag],push,not thorn)


func _track(dt: float) -> void:
	var actor: Node3D = duel.actor
	var before := actor.position
	var target: Vector3 = duel._flat_player(before)
	var dist := before.distance_to(target)
	var badger: bool = duel.kind==0
	var turn: float = duel._steer_yaw(target,5.8 if badger else 3.6,dt)
	# The crab backs off at walking pace after a slam lands on top of the target,
	# instead of snapping back to its preferred range in one frame.
	# Keep the approach close enough for follow-up swipes after knockback.
	var stop_distance: float = player.PAW_STOP if badger and not half and not pending else 3.15
	var gap := maxf(0.,dist-stop_distance) if badger else maxf(dist-4.75,-dt*3.2)
	var step := before.direction_to(target)*minf(gap,dt*(4.9 if badger else 4.1)*clampf(cos(turn),.25,1.))
	if badger:
		if not step.is_zero_approx() and arena.sweep(before,step,false).is_empty():
			actor.position += step
		player._pose(dt,1.,before.distance_to(actor.position)/maxf(dt,.001))
		player._poison(dt)
	else:
		# Close in while scuttling sideways, the way a crab does; turn round when the shore blocks it.
		strafe_clock -= dt
		if strafe_clock<=0.:
			strafe = -strafe if rng.randf()<.5 else strafe
			strafe_clock = rng.randf_range(1.3,2.8)
		step += before.direction_to(target).cross(Vector3.UP)*strafe*dt*STRAFE_SPEED
		var next: Vector3 = run.tides.stride(before,step)
		if next.distance_to(before)<step.length()*.35:
			strafe = -strafe
			strafe_clock = rng.randf_range(1.3,2.8)
		actor.position = next
		player._pose(.14,.22,0.,clampf(next.distance_to(before)/dt*.3,0.,1.))
	if finished or duel.clock<duel.span:
		return
	# A ranged hit can cross half health while the crab is still out of reach.
	# The stamp is anchored to the crab and needs no melee target.
	if pending:
		_next_attack()
		return
	_next_attack()


func tick(dt: float) -> void:
	if finished:
		return
	elapsed += dt
	cues.tick(dt)
	if duel.kind==1:
		player.tick_minions(dt)
	if poison_left>0 and elapsed>=poison_at:
		poison_at += 1.
		poison_left -= 1
		record("持续伤害","毒刺",run.body.position)
		run.damage(2.,Vector3.ZERO,&"thorn_poison")
		if finished:
			return
	if duel._check_land_body_contact():
		return
	var pos: Vector3 = duel.actor.position
	duel.fill.position = pos+Vector3.UP*2.8-duel.actor.basis.z*1.8
	duel.fill.light_energy = 1.65+duel.flash*11.
	duel.ring.visible = duel.phase==duel.Phase.OPEN and (duel.kind==0 or not player.opening)
	if duel.phase==duel.Phase.ARRIVAL:
		if duel.kind==1 and run.tides.passage:
			_sync_arrival()
		elif duel.clock>=duel.span:
			_approach()
		return
	if duel.kind==1:
		player.tick_rain(dt)
		player.tick_ghost(dt)
	if player.mode=="track":
		_track(dt)
		return
	if duel.kind==1:
		_feint(clampf(duel.clock/duel.span,0.,1.))
	trace_clock -= dt
	if trace_clock<=0. and duel.phase==duel.Phase.STRIKE:
		trace_clock = .2
		record("轨迹",duel.text)
	player.step(dt,clampf(duel.clock/duel.span,0.,1.))


func cancel(reason: String) -> void:
	if finished:
		return
	finished = true
	stop_impact()
	record("取消",reason)
	pending = false
	poison_left = 0
	if duel.kind==1:
		if run.tides.stage==run.tides.Stage.FIGHT:
			run.tides.close_passage()
		player._clean()
		player.clear_minions()
		player.release()
		duel.actor.scale = Vector3.ONE
		duel.actor.rotation.x = 0.
		duel.actor.rotation.z = 0.
	else:
		player.cancel_attack()
		player.clear_spikes()
	cues.hide()
	duel.ring.hide()
	hide()


# One shot or swing pops a hopping fish in the line of fire. Returns the contact, or INF.
func swat_minion(ranged: bool) -> Vector3:
	return player.swat_minion(ranged) if duel.kind==1 else Vector3.INF


func close() -> void:
	cancel("撤离")
