extends Node3D
## A cast has one physical float. Its impact determines the pool, not the player's position.
const Items := preload("res://scripts/prototype/shore_items.gd")
const I := Items.Id
const Phase := preload("res://scripts/prototype/fishing_phases.gd")
const Rules := preload("res://scripts/prototype/shore_fishing_rules.gd")
const Line := preload("res://scripts/prototype/fishing_line.gd")
const Motion := preload("res://scripts/prototype/wildlife_motion.gd")
const Wildlife := preload("res://scripts/prototype/shore_wildlife.gd")
const FISH := [I.FISH_SILVER,I.FISH_BLUE,I.FISH_RED,I.FISH_GOLD]
var run
var actor: Player
var line := Line.new()
var phase := Phase.IDLE
var clock := 0.
var power := 0.
var released := false
var velocity := Vector3.ZERO
var pos := Vector3.ZERO
var reel_start := Vector3.ZERO
var catch_id := 0
var caught: Node3D
var hooked_den
var rng := RandomNumberGenerator.new()
var creatures: Array[Dictionary] = []
var target := {}
var selected := {}
var bite_delay := 1.2
var moon := false
var deep := false
var surface_y := .08
var seal_slot := -1
var launched_on_shore := true
var wet_point := Vector3.ZERO
var cast_id := 0
var cave_cast := false
var seal_count := 0
var foam: Node3D


func setup(host) -> void:
	run = host
	actor = host.body
	add_child(line)
	if run.test:
		rng.seed = 1064
	else:
		rng.randomize()


func reset() -> void:
	if foam:
		foam.queue_free()
		foam = null
	cave_cast = false
	seal_count = 0
	if caught:
		caught.queue_free()
		caught = null
	if hooked_den:
		hooked_den.guiding = false
		hooked_den = null
	line._line.clear_surfaces()
	line.bobber.hide()
	line._reset_line = true
	phase = Phase.IDLE
	catch_id = 0
	moon = false
	deep = false
	seal_slot = -1
	clock = 0.


func press(down: bool) -> void:
	if not down:
		released = true
	elif phase==Phase.IDLE:
		phase = Phase.WINDUP
		released = false
		power = 0.
		clock = 0.
	elif phase in [Phase.WAITING,Phase.BITE]:
		_reel(phase==Phase.BITE)


func _launch() -> void:
	cast_id += 1
	seal_slot = run.bag.bait.active if run.bag.current_bait()==I.TIDE_SEAL else -1
	if seal_slot>=0:
		seal_count = run.bag.bait.counts[seal_slot]
	launched_on_shore = run.skiff.mode==0
	var aim := -run.cam.global_basis.z as Vector3
	pos = actor.position+Vector3.UP*1.47+aim*.48
	velocity = aim*(7.7+power*8.7)+Vector3.UP*2.75+actor.velocity*.22
	phase = Phase.FLIGHT
	clock = 0.
	run.tone(364,.14)


# Same local heights and shoreline width as tools/lagoon/grotto.py.
func _spring_level(p: Vector3) -> float:
	var y := -p.z
	if y>=2. and y<36.7 and p.y>7.:
		var mid := -30.4+.44*sin((y-2.)*.24)
		var half := (1.43+.18*sin(.55*y))*(1.-smoothstep(35.,36.7,y))+4.58*smoothstep(15.,25.,y)*(1.-smoothstep(31.,37.,y))
		if absf(p.x-mid)<=half:
			return 10.04-.019*maxf(0.,24.-y)
	return -INF


func water_level(p: Vector3) -> float:
	var local: float = run.map.flow.surface(p)
	if local>.08:
		return local
	var spring := _spring_level(p)
	if is_finite(spring):
		return spring
	var coast := Vector2((p.x+121.)/12.,(p.z+5.)/16.).length()
	var arch := 1.-smoothstep(.72,1.45,coast)
	var pool := 1.-smoothstep(2.,5.,Vector2(p.x+122.72,p.z+11.64).length())
	return arch*maxf(run.map.trails.tide,lerpf(-.2,.04,pool))+.08


# Restrict the reward to the first island spring under the carved ceiling.
func cave_water(p: Vector3) -> bool:
	if run.map.scene_file_path!="res://assets/岛屿/lagoon_island/main.tscn" or run.map.get_meta("island_id",1)!=1:
		return false
	if not p.is_finite() or p.z> -10. or absf(p.y-_spring_level(p))>.06:
		return false
	var roof: Dictionary = run.ray(p+Vector3.UP*1.4,p+Vector3.UP*13.)
	return not roof.is_empty() and roof.normal.y<-.2


func _seal_valid() -> bool:
	var bait = run.bag.bait
	return seal_slot>=0 and bait.active==seal_slot and bait.items[seal_slot]==I.TIDE_SEAL and seal_count>0 and bait.counts[seal_slot]==seal_count


func _impact() -> void:
	wet_point = pos
	surface_y = pos.y
	run.art.splash(self,pos,"a9e5e6",1.9)
	var bait: int = run.bag.current_bait()
	deep = not launched_on_shore and surface_y<2. and run.map.water_zones.depth_at(pos)==WaterZone.Depth.DEEP
	moon = run.skiff.mode==1 and run.skiff.found and run.skiff.night and run.skiff.boat.position.distance_to(run.skiff.SCHOOL)<5.7 and run.skiff.caught_day!=run.skiff.day
	if seal_slot>=0 or bait==I.TIDE_SEAL:
		cave_cast = cave_water(wet_point)
		if not _seal_valid():
			run.notice("饵格已变化 · 请重新抛竿")
			reset()
			return
		if not cave_cast and not run.tides.can_call():
			run.notice("钳将军已现身 · 保留潮汐之印")
			_reel(false)
			return
		if cave_cast:
			foam = run.claw.boil(self,wet_point)
			run.sound.play_at("splash_small",wet_point)
		moon = false
	clock = 0.
	phase = Phase.WAITING
	bite_delay = rng.randf_range(1.02,1.46)


func _bite() -> void:
	clock = 0.
	phase = Phase.BITE
	var bait: int = run.bag.current_bait()
	if seal_slot>=0:
		catch_id = 0
		if cave_cast:
			caught = run.art.item(self,I.TIDE_CLAW,.74)
			caught.position = pos-Vector3.UP*.74
			var eye := Vector3(actor.position.x,caught.position.y,actor.position.z)
			if caught.position.distance_squared_to(eye)>.001:
				caught.look_at(eye)
	elif moon:
		catch_id = I.MOONFIN
	elif bait==0:
		catch_id = I.CRAB if rng.randf()<.64 else I.LOBSTER
	else:
		var rolled := rng.randf()
		var tier := 0 if rolled<.4 else (1 if rolled<.7 else (2 if rolled<.89 else 3))
		catch_id = FISH[maxi(tier,Rules.guaranteed_tier(bait)-1)]+(4 if deep else 0)
		if (Items.is_edible(bait) and not Items.is_bait(bait)) or Rules.consume_on_bite(bait,rng):
			run.bag.consume_bait()
			run.bag.sync()
	run.tone(868,.32)
	run.art.splash(self,pos,"a9ffff",2.5)


func _reel(success: bool) -> void:
	clock = 0.
	phase = Phase.REELING if success else Phase.MISSED
	reel_start = pos
	if not success and caught:
		caught.queue_free()
		caught = null
	if success and not hooked_den and seal_slot<0:
		caught = run.art.item(self,catch_id,.33)
		caught.position = pos
		Items.tint_fish(caught.get_child(0),catch_id)
		run.tone(657)


func _flight(dt: float) -> void:
	var next := pos+velocity*dt+Vector3.DOWN*4.9*dt*dt
	velocity.y -= dt*9.8
	var hit: Dictionary = run.ray(pos,next,129 if launched_on_shore else 1)
	if hit:
		next = hit.position
	for den in run.life.dens:
		# A seal can only resolve on water. Do not enter the wildlife reel
		# path with the wet point left over from a previous cast.
		if seal_slot>=0:
			break
		if den.guiding or not den.who.visible:
			continue
		var center: Vector3 = den.who.position+Vector3.UP*.24
		if Geometry3D.get_closest_point_to_segment(center,pos,next).distance_to(center)<.47:
			hooked_den = den
			den.guiding = true
			pos = center
			phase = Phase.BITE
			clock = 0.
			return
	var level := water_level(next)
	if pos.y>=level and next.y<=level and velocity.y<0.:
		pos = pos.lerp(next,(pos.y-level)/maxf(.00001,pos.y-next.y))
		pos.y = level
		_impact()
		return
	pos = next
	if hit or clock>3. or actor.position.distance_to(pos)>29.:
		_reel(false)


func _land(expected: int) -> void:
	if expected!=cast_id or phase!=Phase.REELING:
		return
	# Close this cast before emitting events or changing the active bait slot.
	phase = Phase.IDLE
	var p: Vector3 = run.safe_ground(1.8) if seal_slot<0 else Vector3.INF
	if seal_slot>=0:
		# A successful summon equips the combat weapon and resets this cast immediately.
		var reserved_slot := seal_slot
		if not _seal_valid() or run.state.write_locked:
			run.notice("收竿未结算 · 保留潮汐之印")
		elif cave_cast:
			if not run.bag.catch_claw(seal_slot):
				run.notice("无法安放或保存蟹钳 · 已保留潮汐之印")
		elif run.tides.call_seal(wet_point):
			run.bag.bait.consume(reserved_slot)
			run.bag.sync()
		else:
			run.notice("未能引潮 · 已保留潮汐之印")
	elif hooked_den:
		if p.is_finite() and run.skiff.mode==0:
			hooked_den.who.position = p
			run.life.hiding.erase(hooked_den)
			hooked_den.who.set_meta("pulled",run.elapsed+3.2)
	elif catch_id:
		if p.is_finite():
			spawn(catch_id,p)
			run.data.caught += 1
			if moon:
				run.skiff.caught_day = run.skiff.day
				run.state.moonfin_day = run.skiff.day
				run.notice("月鳍鱼上船了 · 击倒后按 E 拾取",2.4)
			run.state.commit()
		else:
			run.notice("没有落脚处，渔获回到了水里")
	reset()


func update(dt: float) -> void:
	_living(dt)
	if run.bag.held()!=I.ROD or run.skiff.mode==2 or run.duel.kind>=0:
		if phase!=Phase.IDLE:
			reset()
		return
	clock += dt
	if phase in [Phase.WAITING,Phase.BITE] and not hooked_den:
		var candidate: Vector3 = pos+run.map.flow.current(pos)*dt*.54
		var height := water_level(candidate)
		if absf(height-surface_y)<.24 and actor.position.distance_to(candidate)<actor.position.distance_to(wet_point)+1.62:
			pos = candidate
			surface_y = height
	if foam:
		run.claw.bubbles(foam,run.elapsed)
	var u := 0.
	var pull := 0.
	match phase:
		Phase.WINDUP:
			if not released:
				power = minf(1.,clock/.85)
			u = minf(.68,clock/.28) if not released else minf(1.,clock/.24)
			if released and clock>=.24:
				_launch()
		Phase.FLIGHT:
			u = minf(1.,clock/.71)
			_flight(dt)
		Phase.WAITING:
			pos.y = surface_y+.017+.037*sin(run.elapsed*4.6)
			if clock>=bite_delay:
				_bite()
		Phase.BITE:
			pull = .68+.3*sin(clock*22.)
			if not hooked_den:
				pos.y = surface_y-.04+sin(clock*16.)*.12
			if cave_cast and caught:
				var lift := smoothstep(0.,.34,clock)
				caught.position = pos-Vector3.UP*(.74-.54*lift)
				caught.get_child(0).pinch(smoothstep(.13,.4,clock))
			if clock>=2.8:
				_reel(false)
		Phase.REELING,Phase.MISSED:
			u = clampf(clock/(.61 if phase==Phase.REELING else .34),0.,1.)
			var destination: Vector3 = actor.position+Vector3.UP*1.17-run.cam.basis.z*1.41
			pos = reel_start.lerp(destination,smoothstep(0.,1.,u))+Vector3.UP*sin(u*PI)*1.32
			if caught:
				caught.position = pos-Vector3.UP*(.20 if cave_cast else 0.)
				caught.rotation.z = sin(clock*23.)*.3
			if u>=1.:
				if phase==Phase.REELING:
					_land(cast_id)
				else:
					reset()
	if run.duel.kind>=0:
		return
	var tip := actor.fishing_pose(phase,u,pos if phase!=Phase.IDLE else actor.position-run.cam.basis.z*6.,pull)
	if phase in [Phase.IDLE,Phase.WINDUP]:
		return
	line.phase = phase
	line.bobber.visible = not caught and not hooked_den
	line.bobber.position = pos
	var hook := caught.to_global(Vector3(.015,.55,0)) if cave_cast and caught else pos
	line._solve_line(tip,hook,dt,u,pull)
	line._draw_line()
	if actor.position.distance_to(pos)>33.:
		reset()


func spawn(id: int, p: Vector3) -> void:
	var tier := 1 if id==I.MOONFIN else Items.fish_tier(id)
	var model: Node3D = run.art.item(self,id,.36 if tier==0 else .42+tier*.048)
	var bounds := Items.model_bounds(model,model)
	model.scale *= minf(1.,(1.35 if tier else .78)/bounds.get_longest_axis_size())
	Items.tint_fish(model.get_child(0),id)
	model.position = p
	if id==I.LOBSTER:
		var forward: Vector3 = run.skiff.boat.basis.x if run.skiff.mode else wet_point-p
		model.rotation.y = Wildlife._heading_of(forward.slide(Vector3.UP))
	var motion := Motion.new()
	motion.bind(model,id,.33)
	var meter: int = [0,18,25,38,52][tier]
	creatures.append({"node":model,"tier":tier,"item":id,"hp":meter,"max":meter,"motion":motion,
		"sea":wet_point,"clock":0.,"round":0,"wind":false,"from":p,"to":p,"marks":[],"ship":run.skiff.mode!=0,"hit":false})


func pickup() -> void:
	if selected.is_empty():
		return
	if selected.hp>0:
		run.notice("它还在挣扎")
		return
	if run.bag.receive(selected.item):
		run.notice(run.bag.label(selected.item)+("  ·  临时手持" if run.bag.overflow else "  ·  已入栏"))
		_remove(selected)
		selected = {}
		target = {}
		run.tone(834)


func _clear_marks(f: Dictionary) -> void:
	for mark in f.marks:
		mark.queue_free()
	f.marks.clear()


func _remove(f: Dictionary) -> void:
	_clear_marks(f)
	f.node.queue_free()
	creatures.erase(f)


func strike(power: int,reach: float,meta := {}) -> bool:
	if target.is_empty() or target.hp<=0 or not run.in_sight(target.node.position+Vector3.UP*.24,reach,.56):
		return false
	if meta.get("claw",false):
		power = roundi(power*run.volley.strike(run,meta,target.node,target.node.position+Vector3.UP*.24,-1,target))
	damage_catch(target,power)
	return true


func damage_catch(target: Dictionary,power: int) -> void:
	target.hp = maxi(0,target.hp-power)
	run.art.splash(self,target.node.position+Vector3.UP*.34,"ffce71",1.9)
	run.sound.play_at(target.item,target.node.position)
	if target.hp==0:
		_clear_marks(target)
		target.falling = true
		target.start_pos = target.node.position
		target.start_roll = target.node.rotation.z
		target.end_pos = target.start_pos if target.ship else run.effects.landing(target.start_pos,-run.cam.basis.z.slide(Vector3.UP).normalized()*.53)
		target.clock = 0.


func _living(dt: float) -> void:
	selected = {}
	target = {}
	for f in creatures.duplicate():
		var model: Node3D = f.node
		if f.ship and (run.skiff.mode==2 or run.skiff.boat.sunk):
			# A landed catch that can already be picked up becomes ordinary
			# deck cargo when the player takes the oars. Live fish can escape.
			if not run.skiff.boat.sunk and f.hp<=0:
				var point: Vector3 = run.skiff.boat.clamp_deck_point(model.position,.10)
				run.bag.spawn(f.item,point)
				run.bag.sync()
			_remove(f)
			continue
		f.clock += dt
		if f.get("falling",false):
			var u := minf(1.,f.clock/.34)
			model.position = f.start_pos.lerp(f.end_pos,u)+Vector3.UP*(1.16*u*(1.-u)+.065*u)
			model.rotation.z = lerpf(f.start_roll,1.35,u)
			if u<1.:
				continue
			f.falling = false
			run.sound.play_at("thump",model.position,-9.)
			if f.ship:
				f.deck = run.skiff.boat.to_local(model.position)
		if f.has("deck"):
			model.position = run.skiff.boat.to_global(f.deck)
		if f.hp>0:
			if f.tier<=2:
				if _flee(f):
					continue
			else:
				_hazard(f)
		var pace := .59
		if not f.tier:
			pace = _scuttle(f,dt)
			if pace<0.:
				continue
		if f.hp>0 or not f.tier:
			f.motion.step(dt,Motion.State.FLEE if pace>.65 else Motion.State.WANDER,pace,0.,run.elapsed)
			if f.item!=I.LOBSTER:
				model.rotation.z = sin(run.elapsed*11.)*.12
		var focus := model.position+Vector3.UP*.24
		if run.in_sight(focus,18.,.57):
			target = f
			if run.body.position.distance_to(model.position)<3.05:
				selected = f


func _scuttle(f: Dictionary,dt: float) -> float:
	var m: Node3D = f.node
	var crab: bool = f.item==I.CRAB
	if crab and f.clock<2.5:
		m.rotation.y = .26*sin(f.clock*4.)
		return .09
	if not crab and f.clock<.25:
		return 0.
	var arrival: Vector3 = f.sea
	var heading := (arrival-m.position).slide(Vector3.UP).normalized()
	var beat := fmod(float(f.clock)-2.5,1.48)
	var speed := (.95 if beat<.92 else .06) if crab else Wildlife.LOBSTER_WALK_SPEED
	if f.ship:
		heading = run.skiff.boat.basis.x
	elif heading.is_zero_approx():
		heading = Vector3.FORWARD
	if crab:
		heading = heading.rotated(Vector3.UP,.36*sin(f.clock*3.))
		m.rotation.y = lerp_angle(m.rotation.y,atan2(-heading.x,-heading.z)+PI*.5,minf(1.,dt*8.))
	else:
		# The shared model already looks down local -Z. Match the stride to its path.
		m.rotation.y = Wildlife._heading_of(heading)
	var next := m.position+heading*dt*speed
	if f.ship:
		if next.distance_to(f.from)>1.12:
			run.art.splash(self,next)
			_remove(f)
			return -1.
	else:
		var hit: Dictionary = run.ray(next+Vector3.UP*.36,next-Vector3.UP*1.28)
		if not hit or hit.normal.y<.62 or hit.position.y-m.position.y>.24:
			f.sea = m.position+heading.rotated(Vector3.UP,1.37)*2.8
			return .04
		next.y = hit.position.y
		if next.y<water_level(next)-.09:
			run.art.splash(self,next)
			_remove(f)
			return -1.
	m.position = next
	return speed


func _flee(f: Dictionary) -> bool:
	var m: Node3D = f.node
	var wait := 2.45 if f.tier==1 else 3.1
	if f.clock<wait:
		m.rotation.y = sin(f.clock*5.)*.36
		return false
	if not f.wind:
		f.wind = true
		f.from = m.position
		var best := INF
		var dir := Vector3.FORWARD
		if f.ship:
			dir = run.skiff.boat.basis.x
		else:
			for i in 16:
				var step := Vector3.FORWARD.rotated(Vector3.UP,i*TAU/16.)
				for j in range(1,17):
					var p := m.position+step*j
					var y: float = run.floor_at(p)
					if y<water_level(p):
						if j<best:
							best = j
							dir = step
						break
		f.to = m.position+dir*(1.6 if f.tier==1 else 3.1)
		f.to.y = maxf(.025,run.floor_at(f.to))
		m.rotation.y = atan2(-dir.x,-dir.z)
	var u := clampf((f.clock-wait)/(.54 if f.tier==1 else .86),0.,1.)
	m.position = f.from.lerp(f.to,u)+Vector3.UP*sin(u*PI)*(.51 if f.tier==1 else 1.17)
	if u>=1.:
		if m.position.y<water_level(m.position)+.01 or f.ship:
			run.art.splash(self,m.position)
			_remove(f)
			return true
		f.wind = false
		f.clock = wait-.7
	return false


func _hazard(f: Dictionary) -> void:
	var fish: Node3D = f.node
	if run.body.position.distance_to(fish.position)>12.:
		_clear_marks(f)
		f.clock = 0.
		return
	if f.clock<1.17:
		return
	var t: float = f.clock-1.17
	if f.marks.is_empty():
		run.tone(238,.32)
		if f.tier==3:
			f.marks.append(run.art.circle(self,fish.position+Vector3.UP*.13,.92,"ff8e54"))
		else:
			for i in 3:
				var p: Vector3 = run.body.position+run.cam.basis.x*(i-1)*1.29
				p.y = maxf(.1,run.floor_at(p))+.08
				f.marks.append(run.art.circle(self,p,.74,"ffca54"))
	var here: Vector3 = actor.position
	if f.tier==3:
		var r := .92+3.54*smoothstep(.85,1.98,t)
		f.marks[0].scale = Vector3(r/.92,1.,r/.92)
		var dist := Vector2(here.x-fish.position.x,here.z-fish.position.z).length()
		if t>.85 and absf(dist-r)<.27 and here.y-fish.position.y<.57 and not f.hit:
			run.damage(9.,Vector3.ZERO,&"catch")
			f.hit = true
	else:
		for i in 3:
			if t>1.02+.31*i and not f.marks[i].has_meta("burst"):
				var p: Vector3 = f.marks[i].position
				f.marks[i].set_meta("burst",true)
				run.art.splash(self,p,"88fff3",6.2)
				f.marks[i].hide()
				if here.distance_to(p)<.85 and not f.hit:
					run.damage(13.,Vector3.ZERO,&"catch")
					f.hit = true
	if t>2.06:
		_clear_marks(f)
		f.clock = 0.
		f.hit = false
