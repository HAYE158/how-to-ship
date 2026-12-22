extends "boss_director.gd"
## Live adapter. This node belongs to one IslandEncounter and owns no rewards.
## Damage is provisional for the first F playtest. HP and weapon power stay in IslandEncounter.
const POWER := {"冲锋":25., "弹球":29., "毒刺 · 中毒":6., "横行":22., "鱼弹":16., "陨石":28., "落印":32., "水刃":22.}
const FIRST := ["meteor","side","gun"]
const SECOND := ["cut","side","meteor","gun"]
const POISON_TICKS := 3
var poison_left := 0
var poison_at := 0.
var cycle := 0
var half_count := 0
var moving := false


func channel() -> StringName:
	return &"boss_combat"


func attach(host) -> void:
	run = host
	duel = run.duel
	looping = false
	cues = Signals.new()
	add_child(cues)
	cues.setup(run)
	if duel.kind==0:
		arena = Summit.new()
		add_child(arena)
		arena.build(run.map.get_node("Island"))
		player = Badger.new()
		player.start(self,"live")
	else:
		player = General.new()
		player.bind(self)
		player.far = run.tides.offshore
		player.paid = run.tides.manual
		player.water = run.tides.start
	move_id = "arrival"
	record("入场",duel.NAMES[duel.kind])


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
	duel.pattern = take
	duel.ring.hide()
	if pending:
		pending = false
		half = true
		half_count += 1
		cycle = 0
		move_id = "ball" if duel.kind==0 else "seal"
		record("半血","执行")
		if duel.kind==0:
			player.transition()
		else:
			player.begin_move("seal")
	elif duel.kind==0:
		move_id = "ball" if half else "charge"
		player.begin_chain()
	else:
		var deck := SECOND if half else FIRST
		move_id = deck[cycle%deck.size()]
		cycle += 1
		player.begin_move(move_id)
	record("出招",duel.text)


func _approach() -> void:
	move_id = "track"
	player.mode = "track"
	stage(duel.Phase.TRACK,1.12 if duel.kind==0 else .87,"逼近")


func finish() -> void:
	if finished:
		return
	if pending:
		_next_attack()
	else:
		_approach()


func stage(phase: int, seconds: float, title: String) -> void:
	super.stage(phase,seconds,title)
	if phase==duel.Phase.STRIKE:
		duel.strike_hit_player = false
		duel.strike_dodged = false
		duel.dodged = false
	if phase==duel.Phase.OPEN:
		duel.body_contact_cd = 0.


func predict(tag: String, at: Vector3, once := true) -> void:
	if finished or duel.kind<0 or duel.phase==duel.Phase.DEFEATED or not POWER.has(tag):
		return
	var key := "%d/%s"%[segment,tag]
	if once and seen.has(key):
		return
	seen[key] = true
	var thorn := tag=="毒刺 · 中毒"
	if duel.grace>0. or run.burst>0.:
		record("闪避",tag,at)
		if not thorn:
			duel._consume_dodge()
		return
	if thorn:
		poison_left = POISON_TICKS
		poison_at = elapsed+1.
	else:
		duel.strike_hit_player = true
		duel.body_contact_cd = duel.BODY_CONTACT_CD
	record("命中",tag,at)
	var push: Vector3 = run.body.position-at
	if push.slide(Vector3.UP).length_squared()<.01:
		push = player.heading if duel.kind==0 else player.dir
	duel._hurt_player(POWER[tag],push,not thorn)


func _track(dt: float) -> void:
	var actor: Node3D = duel.actor
	var before := actor.position
	var target: Vector3 = duel._flat_player(before)
	var dist := before.distance_to(target)
	var badger: bool = duel.kind==0
	var turn: float = duel._steer_yaw(target,5.8 if badger else 3.6,dt)
	var gap := maxf(0.,dist-(3.15 if badger else 4.75))
	var step := before.direction_to(target)*minf(gap,dt*(4.9 if badger else 4.1)*clampf(cos(turn),.25,1.))
	if badger:
		if not step.is_zero_approx() and arena.sweep(before,step,false).is_empty():
			actor.position += step
		player._pose(dt,1.,before.distance_to(actor.position)/maxf(dt,.001))
		player._poison(dt)
	else:
		actor.position = run.tides.stride(before,step)
		player._pose(.14,.22,0.,clampf(step.length()/dt*.3,0.,1.))
	if finished or duel.clock<duel.span:
		return
	if not badger and (dist>10.8 or absf(run.body.position.y-before.y)>2.35):
		duel.clock = 0.
		return
	_next_attack()


func tick(dt: float) -> void:
	if finished:
		return
	elapsed += dt
	cues.tick(dt)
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
		if duel.clock>=duel.span:
			_approach()
		return
	if player.mode=="track":
		_track(dt)
		return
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
		player._clean()
		duel.actor.scale = Vector3.ONE
		duel.actor.rotation.x = 0.
		duel.actor.rotation.z = 0.
	else:
		player.clear_spikes()
	cues.hide()
	duel.ring.hide()
	if arena:
		for rock in arena.get_children():
			rock.collision_layer = 0
	hide()


func close() -> void:
	cancel("撤离")
