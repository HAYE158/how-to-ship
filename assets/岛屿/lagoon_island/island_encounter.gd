extends Node3D
const Art := preload("island_art.gd")
const Motion := preload("res://scripts/prototype/wildlife_motion.gd")
const Canoe := preload("res://scripts/vehicles/canoe.gd")
const WaterZone := preload("res://assets/水/water_zone.gd")
const NAMES := ["山巅蜜獾","钳将军","夺命三头鲨"]
const VITALITY := [100.,132.,182.]
const MOUNTAIN := Vector3(-30.4,23.48,-30.4)
const BEACH := Vector3(38.6,0,3.45)
const BODY_CONTACT_CD := 0.95
const SHARK_SHALLOW_Z := 50.0
const SHARK_SHALLOW_REACH_SCALE := 0.58
const SHARK_SHALLOW_DMG_SCALE := 0.5
enum Phase { ARRIVAL, TRACK, TELL, STRIKE, OPEN, RECOVER, DEFEATED }
var preview: Node3D
var model_rest: Transform3D
var run
var art: Art
var actor: Node3D
var gait := Motion.new()
var area: MeshInstance3D
var ring: MeshInstance3D
var origin: Vector3
var start: Vector3
var lock: Vector3
var phase := Phase.ARRIVAL
var clock := 0.
var span := 1.
var remaining := 0.
var kind := -1
var hp := 0.
var pattern := 0
var spin := false
var dodged := false
var strike_hit_player := false
var strike_hit_boat := false
var strike_dodged := false
var body_contact_cd := 0.
var yaw_rate := 0.
var strafe_dir := 1.
var lead_claw := 0
var active_head := 0
var threatened_side := 0
var shark_orbit_angle := 0.
var shark_orbit_dir := 1.
var shark_radius := 10.4
var lunge_origin := Vector3.ZERO
var lunge_target := Vector3.ZERO
var jet_origin := Vector3.ZERO
var jet_dir := Vector3.FORWARD
var jet_length := 13.5
var shallow_lunge := false
var strike_splash_done := false
var grace := 0.
var cooldown := 0.
var reload := 0.
var flash := 0.
var hurt := 0.
var lurch := 0.
var turn := 1.
var combo := 0
var text := ""
var strike_mark := 0.
var last_head := 0
var last_hit_crit := false
var last_hit_armored := false
var death_pose: Transform3D
var death_push: Vector3
var first_win := false
var jet: Node3D
var wash: Array[MeshInstance3D] = []
var fill: OmniLight3D


func start_fight(owner_run, which: int) -> void:
	run = owner_run
	art = run.art
	kind = which
	hp = VITALITY[which]
	pattern = 0
	spin = false
	dodged = false
	strike_hit_player = false
	strike_hit_boat = false
	strike_dodged = false
	body_contact_cd = 0.
	yaw_rate = 0.
	strafe_dir = 1.
	lead_claw = 0
	active_head = 0
	threatened_side = 0
	shark_orbit_dir = 1.
	shark_radius = 10.4
	lunge_origin = Vector3.ZERO
	lunge_target = Vector3.ZERO
	jet_origin = Vector3.ZERO
	jet_dir = Vector3.FORWARD
	jet_length = 13.5
	shallow_lunge = false
	strike_splash_done = false
	grace = 0.
	cooldown = 0.
	reload = 0.
	flash = 0.
	hurt = 0.
	lurch = 0.
	combo = 0
	strike_mark = 0.
	last_hit_crit = false
	last_hit_armored = false
	remaining = [86.,94.,112.][which]
	match kind:
		0:
			origin = MOUNTAIN
			actor = run.tides.transfer(0,self)
			gait.bind(actor,Art.Items.Id.BADGER_MEAT,1.2,true)
			model_rest = actor.get_child(0).transform
		1:
			actor = run.tides.transfer(1,self)
			origin = actor.position
		2:
			var boat: Node3D = run.skiff.boat
			origin = boat.position-boat.basis.z*10.4
			origin.y = 0.
			actor = art.hydra(self)
			var off := (origin - boat.position).slide(Vector3.UP)
			shark_orbit_angle = atan2(off.x, off.z) if off.length_squared() > 0.01 else 0.0
			for i in 3:
				var foam := art.circle(self,origin+Vector3.UP*.12,1.,"a6f2e9")
				wash.append(foam)
			jet = art.anchor(self)
			for i in 9:
				art.shape(jet,Vector3(0,0,i*.86),Vector3(.36+.06*i,.35+.05*i,1.55),"88fff3")
			jet.hide()
	if which==2:
		actor.position = origin
	fill = OmniLight3D.new()
	fill.omni_range = 6. if kind==0 else 8.
	fill.light_color = Color("ffe9cd")
	fill.light_energy = 1.87 if kind==0 else .91
	fill.light_specular = .16
	add_child(fill)
	actor.look_at(_flat_player(actor.position))
	area = art.circle(self,Vector3.ZERO,1.,"fe7443")
	ring = art.circle(self,origin,1.,"88fff3")
	area.hide()
	ring.hide()
	_next(Phase.ARRIVAL,3.7 if kind==2 else 1.26,"海下巨影" if kind==2 else "领地警戒")
	run.tone(157, .6)


func _shark_target_pos() -> Vector3:
	if not run.skiff.boat.sunk:
		var p: Vector3 = run.skiff.boat.global_position
		return Vector3(p.x, 0.0, p.z)
	return Vector3(run.body.position.x, 0.0, run.body.position.z)


func _flat_player(from: Vector3) -> Vector3:
	var target: Vector3 = _shark_target_pos() if kind==2 else run.body.position
	target.y = from.y
	if target.distance_to(from)<.05:
		target.z += .08
	return target


func _is_shark_shallow(pos: Vector3) -> bool:
	var depth: int = run.map.water_zones.depth_at(pos)
	return depth != WaterZone.Depth.DEEP or pos.z < SHARK_SHALLOW_Z


func _steer_yaw(target: Vector3, max_rate: float, dt: float) -> float:
	var delta := (target - actor.position).slide(Vector3.UP)
	if delta.length_squared() < 0.0004:
		yaw_rate = move_toward(yaw_rate, 0.0, dt * 8.0)
		return 0.0
	var desired := atan2(-delta.x, -delta.z)
	var diff := angle_difference(actor.rotation.y, desired)
	var next_yaw := rotate_toward(actor.rotation.y, desired, max_rate * dt)
	var applied := angle_difference(actor.rotation.y, next_yaw)
	actor.rotation.y = next_yaw
	yaw_rate = applied / maxf(dt, 0.0001)
	return diff


func _next(p: Phase, length: float, label: String) -> void:
	phase = p
	span = length
	clock = 0.
	text = label


func clear() -> void:
	if preview:
		preview.close()
		preview = null
	wash.clear()
	run._end_cast()
	for child in get_children():
		child.queue_free()
	actor = null
	kind = -1
	gait = Motion.new()


func dodge() -> void:
	if cooldown>0. or phase in [Phase.ARRIVAL,Phase.DEFEATED]:
		return
	cooldown = 1.48
	grace = .49
	lurch = .48
	turn = -1. if Input.is_action_pressed("move_left") else 1.
	run.tone(337,.11)


func hit() -> Vector3:
	last_hit_crit = false
	last_hit_armored = false
	if reload>0. or phase in [Phase.ARRIVAL,Phase.DEFEATED] or (preview and preview.finished):
		return Vector3.INF
	# Align pistol boss hit cadence (0.20s <= 0.222s pistol fire interval) so rapid shots are never swallowed.
	reload = .20 if kind!=0 else [.31,.41,.51][maxi(0,run.data.melee)]
	strike_mark = .22
	var contact := actor.position+Vector3.UP*(.79 if kind==0 else 1.06)
	var hit_target: bool = run.in_sight(contact,4.18 if kind==0 else 36.,1.06 if kind==0 else 1.82)
	if kind==2:
		for i in 3:
			var head := actor.get_child(i) as Node3D
			var weak := head.to_global(Vector3(0.0, 1.42, -1.62))
			var center := head.global_position+Vector3.UP
			if (i == active_head or phase == Phase.OPEN) and run.in_sight(weak, 36., 0.96):
				hit_target = true
				contact = weak
				last_head = i
				last_hit_crit = true
				break
			elif run.in_sight(center,36.,1.85):
				hit_target = true
				contact = center
				last_head = i
	if kind==1:
		var crab_weak := actor.to_global(Vector3(0.0, 1.56, -0.78))
		if phase == Phase.OPEN and run.in_sight(crab_weak, 32., 0.92):
			hit_target = true
			contact = crab_weak
			last_hit_crit = true
		else:
			for arm in ["Port","Starboard"]:
				var point := actor.get_node(arm).to_global(Vector3(-1. if arm=="Port" else 1.,.15,-.96)) as Vector3
				if run.in_sight(point,28.,1.18):
					hit_target = true
					contact = point
	if not hit_target:
		return Vector3.INF
	var power: float = ([12.,16.,21.][run.data.melee] if run.data.melee>=0 else 8.) if kind==0 else (11.5 if kind==1 else 8.0)
	return _resolve_hit(contact,power)


func claw_hit(contact: Vector3,power: float) -> void:
	if phase in [Phase.ARRIVAL,Phase.DEFEATED] or (preview and preview.finished):
		return
	last_hit_crit = false
	last_hit_armored = false
	strike_mark = .22
	_resolve_hit(contact,power,false)


func _resolve_hit(contact: Vector3,power: float,can_charge := true) -> Vector3:
	if preview:
		preview.counter(contact)
		return contact
	if kind==1 and phase!=Phase.OPEN:
		last_hit_armored = true
		run.sound.play_at("shell",contact,-4.,11.)
		return contact
	if last_hit_crit:
		power *= 1.28 if kind == 1 else 1.30
	if can_charge and kind==2 and run.data.charm and run.tide_charge>0.:
		power *= 1.8
		run.tide_charge = 0.
	if kind==0 and phase!=Phase.OPEN:
		power *= .42
	hp = maxf(0.,hp-power)
	combo += 1
	flash = .21
	run.sound.play_at(["badger","crab","shark"][kind],contact,-3.,13.)
	art.splash(self,contact,"ffe066" if last_hit_crit else "ffca54",3.1 if last_hit_crit else 2.4)
	if hp<=0.:
		_next(Phase.DEFEATED,1.43,"击败")
		run._end_cast()
		area.hide()
		ring.hide()
		for foam in wash:
			foam.hide()
		if is_instance_valid(jet):
			jet.hide()
		death_pose = actor.transform
		death_push = -run.cam.basis.z.slide(Vector3.UP).normalized()
		first_win = not run.state.crab_won
		if kind==1 and first_win:
			run.state.proof_position = actor.position+Vector3.UP
			run.token.position = run.state.proof_position
		run.state.win(kind)
		run.island_event.emit(&"victory",{"boss":kind})
		run.life.health = 100.
		hurt = 0.
		lurch = 0.
	return contact


func _hurt_player(amount: float, push_dir: Vector3, heavy := true) -> bool:
	var body: CharacterBody3D = run.body
	hurt = 0.42 if heavy else 0.28
	run.life.hurt()
	run.life.health -= amount
	if push_dir.length_squared() > 0.01 and run.skiff.mode == 0:
		var flat := push_dir.slide(Vector3.UP).normalized()
		body.velocity += flat * (4.8 if heavy else 3.8)
	run.sound.play_at("player",body.position+Vector3.UP)
	if run.life.health <= 0.0:
		run.die(push_dir if push_dir.length_squared() > 0.01 else actor.position.direction_to(body.position))
		return true
	return false


func _consume_dodge() -> void:
	strike_dodged = true
	strike_hit_player = true
	dodged = true
	run.notice("闪避", 0.48)


func _dist_point_to_segment_xz(p: Vector3, a: Vector3, b: Vector3) -> float:
	var pa := Vector2(p.x - a.x, p.z - a.z)
	var ba := Vector2(b.x - a.x, b.z - a.z)
	var denom := ba.length_squared()
	if denom < 0.0001:
		return pa.length()
	var h := clampf(pa.dot(ba) / denom, 0.0, 1.0)
	return (pa - ba * h).length()


func _check_land_body_contact() -> bool:
	# Same rule as the fox (Ticket 07 §08/§09): while the boss is fighting the player, touching its body hurts
	# whatever telegraph is on screen. The arrival show, the OPEN window (player-chosen safe output window) and a
	# defeated boss never hurt, and a strike resolves through the strike contact only.
	if phase not in [Phase.TRACK, Phase.TELL, Phase.RECOVER]:
		return false
	if body_contact_cd > 0.0 or grace > 0.0:
		return false
	# Same exemptions as the fox contact: reviving, dashing, on the boat, riding or resting on a log.
	if run.revival > 0.0 or run.burst > 0.0 or run.skiff.mode != 0 or run.ride or run.rest >= 0:
		return false
	var body: CharacterBody3D = run.body
	var diff := body.position - actor.position
	if absf(diff.y) > 1.7:
		return false
	var dist_xz := diff.slide(Vector3.UP).length()
	var touch_r := 1.12 if kind == 0 else 1.78
	if dist_xz <= touch_r:
		body_contact_cd = BODY_CONTACT_CD
		var away := diff.slide(Vector3.UP).normalized() if dist_xz > 0.05 else -actor.basis.z.slide(Vector3.UP).normalized()
		return _hurt_player(10.0 if kind == 0 else 12.0, away, false)
	return false


func _check_land_strike_contact(t: float) -> bool:
	if strike_hit_player or strike_dodged or t < 0.16 or t > 0.88:
		return false
	var body: CharacterBody3D = run.body
	var p_pos := body.position
	var hit := false
	var impact_point := lock
	if kind == 0:
		var dy := absf(p_pos.y - actor.position.y)
		if spin:
			if dy <= 1.85 and (p_pos - actor.position).slide(Vector3.UP).length() <= 3.35:
				hit = true
				impact_point = p_pos + Vector3.UP * 0.6
		else:
			var jaw := actor.position - actor.basis.z.slide(Vector3.UP).normalized() * 0.85
			var dist_jaw := (p_pos - jaw).slide(Vector3.UP).length()
			var dist_body := (p_pos - actor.position).slide(Vector3.UP).length()
			if dy <= 1.7 and (dist_jaw <= 1.48 or dist_body <= 1.18):
				hit = true
				impact_point = jaw
	elif kind == 1:
		if absf(p_pos.y - actor.position.y) <= 2.15 and run.ray(actor.position + Vector3.UP, p_pos + Vector3.UP).is_empty():
			var check_arms: Array[String] = []
			if lead_claw <= 0:
				check_arms.append("Port")
			if lead_claw >= 0:
				check_arms.append("Starboard")
			for arm_name in check_arms:
				var arm_node := actor.get_node(arm_name) as Node3D
				var s_sign := -1.0 if arm_name == "Port" else 1.0
				var tip := arm_node.to_global(Vector3(s_sign * 1.18, 0.32, -1.12))
				if (p_pos - tip).slide(Vector3.UP).length() <= 1.85:
					hit = true
					impact_point = tip
					break
			if not hit and (p_pos - actor.position).slide(Vector3.UP).length() <= 1.82:
				hit = true
				impact_point = actor.position + Vector3.UP * 0.8
	if not hit:
		return false
	if grace > 0.0:
		_consume_dodge()
		return false
	strike_hit_player = true
	dodged = true
	body_contact_cd = BODY_CONTACT_CD
	art.splash(self, impact_point, "f2c580" if kind == 0 else "88fff3", 4.5)
	return _hurt_player(25.0 if kind == 0 else 28.0, (p_pos - actor.position).slide(Vector3.UP).normalized(), true)


func _check_shark_contact(t: float) -> bool:
	if t < 0.16 or t > 0.88:
		return false
	var boat: Canoe = run.skiff.boat
	var body: CharacterBody3D = run.body
	if active_head == 1:
		if t < 0.24:
			return false
		var cur_len := jet_length * smoothstep(0.0, 0.30, t)
		var jet_end := jet_origin + jet_dir * cur_len
		# Boat hull jet impact (once per strike).
		if not strike_hit_boat and not boat.sunk:
			var hit_hull := false
			for probe_z in [-1.55, 0.0, 1.45]:
				var probe := boat.to_global(Vector3(0.0, 0.2, probe_z))
				if _dist_point_to_segment_xz(probe, jet_origin, jet_end) <= 1.38:
					hit_hull = true
					break
			if hit_hull:
				strike_hit_boat = true
				var dmg := Canoe.JET_HULL_DAMAGE * (SHARK_SHALLOW_DMG_SCALE if shallow_lunge else 1.0)
				art.splash(self, boat.global_position + Vector3.UP * 0.35, "88fff3", 5.2)
				var sank: bool = run.damage_boat(dmg, "shark_jet")
				if sank:
					strike_hit_player = true
					body_contact_cd = 1.2
					return false
				boat.apply_central_impulse(jet_dir * boat.mass * 1.45)
		# Player jet contact (once per strike).
		if not strike_hit_player and not strike_dodged:
			if absf(body.position.y - 0.3) <= 2.2 and _dist_point_to_segment_xz(body.position, jet_origin, jet_end) <= 1.12:
				if grace > 0.0:
					_consume_dodge()
				else:
					strike_hit_player = true
					dodged = true
					body_contact_cd = BODY_CONTACT_CD
					var p_dmg := 18.0 * (SHARK_SHALLOW_DMG_SCALE if shallow_lunge else 1.0)
					return _hurt_player(p_dmg, jet_dir, true)
		return false

	# Head 0 (port bite) or Head 2 (starboard heavy ram-bite).
	var head := actor.get_child(active_head) as Node3D
	var jaw_pos := head.to_global(Vector3(0.0, 0.85, -2.1))
	# Boat hull jaw contact (strictly once per strike).
	if not strike_hit_boat and not boat.sunk:
		var jl := boat.to_local(jaw_pos)
		if absf(jl.x) <= 1.75 and jl.z >= -3.05 and jl.z <= 2.95 and jl.y >= -1.5 and jl.y <= 2.2:
			strike_hit_boat = true
			var base_dmg := Canoe.BITE_LIGHT_DAMAGE if active_head == 0 else Canoe.BITE_HEAVY_DAMAGE
			var dmg := base_dmg * (SHARK_SHALLOW_DMG_SCALE if shallow_lunge else 1.0)
			var push_dir := (boat.global_position - actor.position).slide(Vector3.UP).normalized()
			var kick := 1.75 if active_head == 0 else 2.55
			if shallow_lunge:
				kick *= 0.65
			var roll_sign := 1.0 if jl.x < 0.0 else -1.0
			art.splash(self, jaw_pos, "b5fafa", 6.5)
			var sank: bool = run.damage_boat(dmg, "shark_head_%d" % active_head)
			if sank:
				strike_hit_player = true
				body_contact_cd = 1.2
				return false
			boat.apply_central_impulse(push_dir * boat.mass * kick)
			boat.apply_torque_impulse(boat.basis.z * roll_sign * boat.mass * (0.35 if active_head == 0 else 0.55))
	# Player jaw contact (opposite side of deck stays safe).
	if not strike_hit_player and not strike_dodged:
		var p_dist_xz := (body.position - jaw_pos).slide(Vector3.UP).length()
		var p_dy := absf(body.position.y - 0.25)
		var hit_r := 1.28 if run.skiff.mode != 0 else 2.05
		if p_dy <= 2.1 and p_dist_xz <= hit_r:
			if grace > 0.0:
				_consume_dodge()
			else:
				strike_hit_player = true
				dodged = true
				body_contact_cd = BODY_CONTACT_CD
				var p_dmg := (18.0 if run.skiff.mode != 0 else 24.0) * (SHARK_SHALLOW_DMG_SCALE if shallow_lunge else 1.0)
				return _hurt_player(p_dmg, (body.position - jaw_pos).slide(Vector3.UP).normalized(), true)
	return false


func _select_shark_attack() -> void:
	var boat: Canoe = run.skiff.boat
	var target_pos := _shark_target_pos()
	shallow_lunge = _is_shark_shallow(target_pos)
	# Default rotation hits all three heads (0 -> 1 -> 2), while reacting to boat speed / deck positioning when moving.
	active_head = pattern % 3
	if not boat.sunk and pattern > 0:
		var speed_xz := boat.linear_velocity.slide(Vector3.UP).length()
		var p_local := boat.to_local(run.body.position)
		if speed_xz > 2.4 and active_head == 0:
			active_head = 2
		elif absf(p_local.x) > 0.42 and run.skiff.mode == 1 and active_head != 1:
			active_head = 0 if p_local.x < 0.0 else 2
	if active_head == 0:
		threatened_side = -1
		if not boat.sunk:
			lunge_target = boat.to_global(Vector3(-1.18, 0.0, -0.45))
		else:
			lunge_target = target_pos
	elif active_head == 2:
		threatened_side = 1
		if not boat.sunk:
			lunge_target = boat.to_global(Vector3(1.18, 0.0, 0.15))
		else:
			lunge_target = target_pos
	else:
		threatened_side = 0
		if not boat.sunk:
			var p_z := clampf(boat.to_local(run.body.position).z, -1.2, 0.65)
			lunge_target = boat.to_global(Vector3(0.0, 0.0, p_z))
		else:
			lunge_target = target_pos
	lunge_target.y = 0.0
	lock = lunge_target
	start = actor.position
	lunge_origin = actor.position


func _prepare_shark_strike() -> void:
	lunge_origin = actor.position
	shallow_lunge = _is_shark_shallow(_shark_target_pos())
	strike_splash_done = false
	if active_head == 1:
		var head := actor.get_child(1) as Node3D
		jet_origin = head.to_global(Vector3(0.0, 0.72, -2.1))
		jet_origin.y = 0.85
		var to_aim := (lunge_target - jet_origin).slide(Vector3.UP)
		jet_dir = to_aim.normalized() if to_aim.length_squared() > 0.01 else -actor.basis.z.slide(Vector3.UP).normalized()
		jet_length = 7.6 if shallow_lunge else 13.5


func tick(dt: float) -> void:
	if kind<0:
		return
	if preview:
		preview.tick(dt)
		grace = maxf(0.,grace-dt)
		cooldown = maxf(0.,cooldown-dt)
		reload = maxf(0.,reload-dt)
		flash = maxf(0.,flash-dt)
		strike_mark = maxf(0.,strike_mark-dt)
		return
	clock += dt
	if phase==Phase.DEFEATED:
		_defeat(dt)
		return
	if kind!=1:
		remaining -= dt
	flash = maxf(0.,flash-dt)
	hurt = maxf(0.,hurt-dt)
	grace = maxf(0.,grace-dt)
	cooldown = maxf(0.,cooldown-dt)
	reload = maxf(0.,reload-dt)
	lurch = maxf(0.,lurch-dt)
	strike_mark = maxf(0.,strike_mark-dt)
	body_contact_cd = maxf(0.,body_contact_cd-dt)
	var body: CharacterBody3D = run.body
	if kind!=1 and (remaining<=0. or (kind==0 and body.position.distance_to(origin)>11.8)):
		run.withdraw()
		return
	var t := clampf(clock/span,0.,1.)
	var old := actor.position
	var player := _flat_player(actor.position)
	var dir := actor.position.direction_to(player)
	var ground := origin.y
	var radius := 3.35 if spin else (1.55 if kind==0 else (2.15 if kind==1 else (1.45 if active_head==1 else 2.15)))
	area.visible = phase==Phase.TELL or phase==Phase.STRIKE
	ring.visible = phase==Phase.OPEN or (phase==Phase.ARRIVAL and kind==2)
	if phase==Phase.TRACK:
		if kind<2:
			var yaw_diff := _steer_yaw(player, 5.8 if kind==0 else 3.6, dt)
			var dist := actor.position.distance_to(player)
			var stop_dist := 3.15 if kind==0 else 4.75
			var approach := maxf(0., dist - stop_dist)
			var base_spd := (5.0 if dist > 5.0 else 4.0) if kind==0 else (4.4 if dist > 6.2 else 3.45)
			var align := clampf(cos(yaw_diff), 0.25, 1.0)
			var move_vec := dir * minf(approach, dt * base_spd * align)
			# Subtle How-to-Fish lateral weaving while closing or holding range.
			if dist < 6.4 and dist > 2.2:
				var tangent := Vector3(-dir.z, 0.0, dir.x) * strafe_dir
				move_vec += tangent * dt * (1.15 if kind == 0 else 1.25)
			actor.position = run.tides.stride(actor.position,move_vec) if kind==1 else actor.position+move_vec
			# Reactive early transition when badger is already in pounce range and aligned.
			if kind==0 and clock>=0.78 and dist<=3.55 and absf(yaw_diff)<0.45:
				clock = span
				t = 1.0
		else:
			_shark_track(dt)
	elif phase==Phase.TELL:
		if kind<2:
			# Track player for the first 62% of TELL, then lock firmly for clean sidestep/dodge counterplay.
			if t < 0.62 and not spin:
				_steer_yaw(player, 3.6 if kind==0 else 2.3, dt)
				lock = lock.lerp(player, minf(1.0, dt * (4.5 if kind==0 else 3.2)))
			else:
				_steer_yaw(lock, 2.2, dt)
		else:
			_steer_yaw(lunge_target, 2.8 if shallow_lunge else 4.0, dt)
	if area.visible:
		area.position = lock
		area.position.y = maxf(ground,run.floor_at(lock) if kind==1 else ground)+.14
		area.scale = Vector3.ONE*radius*(1. if phase==Phase.STRIKE else 1.24-.24*t)
	if ring.visible:
		ring.position = actor.position
		ring.position.y = maxf(ground,actor.position.y)+.13
		ring.scale = Vector3.ONE*((1.6 if kind==0 else 2.74)+.15*sin(11.*clock))
	if phase==Phase.STRIKE and kind<2:
		if spin:
			# Close slightly during spin so player must step outside spin radius or dodge.
			var spin_goal := start.lerp(lock, minf(0.42, smoothstep(0.0, 0.55, t) * 0.42))
			actor.position = spin_goal
		else:
			var lunge_dist := start.distance_to(lock)
			var stop_short := 0.92 if kind == 0 else 1.92
			var aim := start.lerp(lock - start.direction_to(lock) * minf(lunge_dist, stop_short), smoothstep(0., .58, t))
			actor.position = run.tides.stride(actor.position,(aim-actor.position).slide(Vector3.UP).limit_length(dt*15.)) if kind==1 else aim
	if phase==Phase.RECOVER and kind==0:
		actor.position = start.lerp(origin,.52*smoothstep(0.,1.,t))
		_steer_yaw(player, 4.2, dt)
	if phase==Phase.RECOVER and kind==1:
		_steer_yaw(player, 2.8, dt)
	if kind==1:
		ground = actor.position.y
	actor.position.y = ground
	var raise := 0.
	if phase==Phase.TELL:
		raise = smoothstep(0.,.74,t)
	elif phase==Phase.STRIKE:
		raise = 1.-smoothstep(0.,.54,t)
	elif phase==Phase.OPEN:
		raise = -.32*sin(PI*t)
	actor.scale = Vector3.ONE*(1.+flash*.32)
	if kind==0:
		var v := old.distance_to(actor.position)/maxf(dt, 0.0001)
		gait.step(dt,Motion.State.CHASE if v>.1 else Motion.State.IDLE,v,0.,run.elapsed,clampf(yaw_rate * 0.25, -1.0, 1.0))
		actor.rotation.x = .092*raise
		actor.rotation.z = lerpf(actor.rotation.z, clampf(-yaw_rate * 0.03, -0.12, 0.12), minf(1.0, dt * 8.0))
		actor.position.y -= .1*raise
		if spin and phase==Phase.STRIKE:
			actor.rotation.y += dt*TAU*3.2
	elif kind==1:
		var port_arm := actor.get_node("Port") as Node3D
		var star_arm := actor.get_node("Starboard") as Node3D
		var port_mul := 1.0 if lead_claw <= 0 else 0.35
		var star_mul := 1.0 if lead_claw >= 0 else 0.35
		var pinch := (0.62 * sin(t * PI)) if phase == Phase.STRIKE else 0.0
		var slam_dip := (-0.28 * sin(t * PI)) if phase == Phase.STRIKE else 0.0
		port_arm.rotation.x = raise * 1.38 * port_mul + slam_dip * port_mul
		star_arm.rotation.x = raise * 1.50 * star_mul + slam_dip * star_mul
		port_arm.rotation.y = -pinch * port_mul
		star_arm.rotation.y = pinch * star_mul
		port_arm.position.y = 1.14 + .045 * sin(run.elapsed * 5.) - .12 * raise * port_mul
		star_arm.position.y = 1.14 + .045 * cos(run.elapsed * 5.) - .12 * raise * star_mul
		actor.rotation.z = lerpf(actor.rotation.z, clampf(-yaw_rate * 0.025, -0.09, 0.09), minf(1.0, dt * 7.0))
	else:
		_sea(t, raise, dt)
	# True contact resolution (strictly deduplicated; passive body contact disabled in ARRIVAL/OPEN/DEFEATED).
	if kind < 2:
		if phase == Phase.STRIKE:
			if _check_land_strike_contact(t):
				return
		elif _check_land_body_contact():
			return
	else:
		if phase == Phase.STRIKE:
			if _check_shark_contact(t):
				return
		if run.skiff.mode == 0 and body.position.y > 0.45 and body.position.z < 24.0:
			run._finish()
			run.notice("已登岸脱离三头鲨海域", 2.2)
			return
	fill.position = actor.position+dir*(2.32 if kind==0 else 3.6)+Vector3.UP*1.94
	if t<1.:
		return
	match phase:
		Phase.ARRIVAL, Phase.RECOVER:
			strafe_dir = -strafe_dir if pattern % 2 == 1 else strafe_dir
			_next(Phase.TRACK,1.15 if kind==0 else (1.24 if kind==1 else 1.56),"逼近" if kind!=2 else "巡弋")
		Phase.TRACK:
			if kind==1 and (actor.position.distance_to(body.position)>6.1 or absf(body.position.y-actor.position.y)>2.35):
				_next(Phase.TRACK,.48,"追逐")
				return
			if kind==0:
				spin = hp<=50.
				lock = actor.position if spin else _flat_player(actor.position)
				start = actor.position
				_next(Phase.TELL,1.36 if spin else 1.12,"回旋" if spin else "扑咬")
			elif kind==1:
				spin = false
				var local_p := actor.to_local(body.position)
				if local_p.x < -0.95:
					lead_claw = -1
				elif local_p.x > 0.95:
					lead_claw = 1
				else:
					lead_claw = 0
				lock = _flat_player(actor.position)
				start = actor.position
				var crab_label := "左钳横扫" if lead_claw < 0 else ("右钳横扫" if lead_claw > 0 else "双钳重砸")
				_next(Phase.TELL,1.12,crab_label)
			else:
				spin = false
				_select_shark_attack()
				var shark_base: String = ["左侧咬袭","激流冲刷","右侧重撞"][active_head]
				var shark_label := shark_base + (" · 浅水" if shallow_lunge else "")
				_next(Phase.TELL,1.12,shark_label)
			run.tone(228,.34)
		Phase.TELL:
			dodged = false
			strike_hit_player = false
			strike_hit_boat = false
			strike_dodged = false
			start = actor.position
			if kind == 2:
				_prepare_shark_strike()
				_next(Phase.STRIKE, 0.54 if active_head != 1 else 0.62, text)
			else:
				_next(Phase.STRIKE, 0.48, text)
		Phase.STRIKE:
			if kind == 2 and not strike_hit_boat and not strike_hit_player and not strike_dodged and not run.skiff.boat.sunk:
				run.notice("避开激流" if active_head == 1 else "避开咬击", 0.95)
			elif kind < 2 and not strike_hit_player and not strike_dodged:
				art.splash(self, lock, "f2c580" if kind == 0 else "88fff3", 3.4)
			_next(Phase.OPEN, 1.89 if kind == 0 else (1.73 if kind == 1 else 1.98), "破绽")
		Phase.OPEN:
			pattern += 1
			if kind == 2:
				shark_orbit_dir = -shark_orbit_dir if pattern % 2 == 0 else shark_orbit_dir
			start = actor.position
			_next(Phase.RECOVER,.75,"回撤")


func _shark_track(dt: float) -> void:
	var target := _shark_target_pos()
	shallow_lunge = _is_shark_shallow(target)
	var orbit_spd := 0.25 if shallow_lunge else 0.42
	shark_orbit_angle += shark_orbit_dir * orbit_spd * dt
	shark_radius = move_toward(shark_radius, 9.6 if shallow_lunge else 10.4, dt * 3.0)
	var desired := target + Vector3(sin(shark_orbit_angle), 0.0, cos(shark_orbit_angle)) * shark_radius
	desired.y = 0.0
	var max_spd := 5.8 if shallow_lunge else 10.5
	actor.position = actor.position.move_toward(desired, max_spd * dt)
	_steer_yaw(target, 2.6 if shallow_lunge else 3.8, dt)
	origin = actor.position


func _sea(t: float, rise: float, dt: float) -> void:
	if phase==Phase.ARRIVAL:
		if t<.61:
			var boat: Node3D = run.skiff.boat
			var base := boat.to_global(Vector3(.44,.49,-.55))
			var tip := base+boat.basis*Vector3(.48,2.34-.51*sin(PI*t*3.),-2.2)
			var cork := tip.lerp(origin,smoothstep(0.,.27,t))+Vector3.UP*(.1+sin(PI*smoothstep(0.,.27,t))*1.5)
			run.skiff._stretch(run.rod,base,tip)
			run.skiff._stretch(run.line,tip,cork)
			run.bobber.position = cork
			run.bobber.show()
			run.rod.show()
			run.line.show()
		elif run.bobber.visible:
			run._end_cast()
			run.tone(79,.64)
			art.splash(self,origin,"88fff3",8.1)
	var emerge := smoothstep(.48,1.,t) if phase==Phase.ARRIVAL else 1.
	var lunge_curve := 0.0
	var body_surge := 0.0
	var head_surge := 0.0
	if phase == Phase.STRIKE and active_head != 1:
		lunge_curve = sin(clampf(t / 0.94, 0.0, 1.0) * PI)
		var to_aim := (lunge_target - lunge_origin).slide(Vector3.UP)
		var dist_to_aim := to_aim.length()
		var dir_aim := to_aim.normalized() if dist_to_aim > 0.05 else -actor.basis.z.slide(Vector3.UP).normalized()
		# Snout reaches ~2.1m ahead of head origin, so full lunge brings jaws onto lunge_target.
		var full_reach := maxf(0.0, dist_to_aim - 2.05)
		var cap_reach := full_reach * SHARK_SHALLOW_REACH_SCALE if shallow_lunge else minf(full_reach, 11.4)
		body_surge = cap_reach * 0.42 * lunge_curve
		head_surge = cap_reach * 0.58 * lunge_curve
		actor.position.x = lunge_origin.x + dir_aim.x * body_surge
		actor.position.z = lunge_origin.z + dir_aim.z * body_surge
	elif phase == Phase.TELL:
		# Coil slightly backward while telegraphing.
		var back := actor.basis.z.slide(Vector3.UP).normalized()
		actor.position.x = start.x + back.x * (0.65 * rise)
		actor.position.z = start.z + back.z * (0.65 * rise)
	elif phase == Phase.RECOVER:
		var target := _shark_target_pos()
		var off := (actor.position - target).slide(Vector3.UP)
		if off.length_squared() > 0.01:
			shark_orbit_angle = atan2(off.x, off.z)
		var desired := target + Vector3(sin(shark_orbit_angle), 0.0, cos(shark_orbit_angle)) * shark_radius
		actor.position.x = lerpf(actor.position.x, desired.x, minf(1.0, dt * 3.5))
		actor.position.z = lerpf(actor.position.z, desired.z, minf(1.0, dt * 3.5))
		_steer_yaw(target, 3.2, dt)
	actor.position.y = -4.4*(1.-emerge)-.23+.084*sin(run.elapsed*4.) + (0.28 * lunge_curve if active_head != 1 else 0.0)
	actor.rotation.z = lerpf(actor.rotation.z, clampf(-yaw_rate * 0.025, -0.1, 0.1), minf(1.0, dt * 6.0))
	jet.visible = active_head==1 and phase==Phase.STRIKE
	if jet.visible:
		jet.position = jet_origin
		jet.look_at(jet_origin + jet_dir * 5.0, Vector3.UP, true)
		jet.scale.z = (jet_length / 7.65) * smoothstep(0., .30, t)
	for i in 3:
		var head := actor.get_child(i) as Node3D
		var is_active := (i == active_head)
		var attack := lunge_curve if (is_active and phase == Phase.STRIKE and active_head != 1) else 0.0
		var head_lift := (0.58 * rise if (is_active and phase == Phase.TELL) else (0.45 * smoothstep(0.0, 0.3, t) if (is_active and active_head == 1 and phase == Phase.STRIKE) else 0.0))
		head.position.y = .12*sin(run.elapsed*3.+i)+(.29 if i==1 else .04) + head_lift
		head.position.x = (i-1)*3.08*(1. - attack * 0.88)
		head.position.z = -head_surge if (is_active and phase == Phase.STRIKE and active_head != 1) else 0.0
		head.rotation.x = .045*sin(run.elapsed*3.+i) + (.22 * rise if is_active else 0.0) - 0.16 * attack
		wash[i].position = Vector3(head.global_position.x,.092,head.global_position.z)
		wash[i].scale = Vector3(1.66,.24,2.12)*(1.+.13*sin(run.elapsed*6.+i))
		if attack > 0.92 and not strike_splash_done:
			strike_splash_done = true
			art.splash(self, head.to_global(Vector3(0.0, 0.4, -1.9)), "b5fafa", 5.8)
		wash[i].visible = attack <= 0.92


func _defeat(dt: float) -> void:
	var p := death_pose.origin
	var lift := smoothstep(.105,.64,clock)
	var jitter := sin(clock*(64.+clock*73.))*lift
	var up := Vector3.UP
	actor.transform = death_pose
	actor.position += up*(lift*[.21,.31,.66][kind]+jitter*.035)+death_push*lift*.21
	actor.rotate_object_local(Vector3.BACK,jitter*.045)
	match kind:
		0:
			actor.rotate_object_local(Vector3.RIGHT,-.28*lift)
			if clock-dt<.16 and clock>=.16:
				for side in [-1.,1.]:
					run.effects.dust(p+death_pose.basis*Vector3(.37*side,0,.56),1.1,.53,7,.64)
		1:
			for side in ["Port","Starboard"]:
				var claw := actor.get_node(side) as Node3D
				claw.rotation.x = lerpf(claw.rotation.x,1.7+jitter*.11,lift)
				var beat := .29 if side=="Port" else .49
				if clock-dt<beat and clock>=beat:
					run.sound.play_at("crack",claw.global_position,-3.,11.)
					run.effects.chunks(claw.global_position,death_push,"ee8f39",.23,13,3.)
		2:
			for i in 3:
				var head := actor.get_child(i) as Node3D
				var start_time := .08+.139*posmod(i-last_head,3)
				head.rotation.x = -.49*smoothstep(start_time,start_time+.23,clock)
				head.position.y = .26+head.rotation.x
				if clock-dt<start_time and clock>=start_time:
					art.splash(self,head.global_position,"85e7df",3.7)
	if clock-dt<.65 and clock>=.65:
		var center: Vector3 = actor.position+up*[.7,1.17,1.3][kind]
		actor.hide()
		fill.hide()
		run.sound.play_at("break",center,-2.,18.)
		run.effects.shake(p,.087)
		for i in (3 if kind==2 else 1):
			var at: Vector3 = center if kind!=2 else actor.get_child(i).global_position+up
			run.effects.chunks(at,death_push,"ab2432",.33,29,6.8)
			run.effects.chunks(at,death_push,"d93f40",.094,52,7.3)
			run.effects.chunks(at,death_push,"ea7760",.21,24,5.)
			run.effects.chunks(at,death_push,["603732","f0842f","286e89"][kind],.5,14,5.9)
			if kind>0:
				art.splash(run,at,"b0eee8",7.1)
				if kind==2:
					art.splash(run,Vector3(at.x,.15,at.z),"dbffff",8.2)
		if kind<2:
			run.effects.dust(p,3.5,1.32,24,.85)
		if kind==2 or (kind==1 and p.y<.6):
			var ring_at := Vector3(p.x,.13,p.z)
			var wave := art.circle(run,ring_at,1.,"b0f6ed")
			var swell := wave.create_tween()
			swell.tween_property(wave,"scale",Vector3(11.,.15,11.),1.04).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			swell.parallel().tween_property(wave,"transparency",1.,.98)
			swell.tween_callback(wave.queue_free)
	if clock>=span:
		run.victory(kind,first_win)
