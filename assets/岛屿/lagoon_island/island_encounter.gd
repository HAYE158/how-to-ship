extends Node3D
const Art := preload("island_art.gd")
const Motion := preload("res://scripts/prototype/wildlife_motion.gd")
const NAMES := ["山巅蜜獾","钳将军","夺命三头鲨"]
const VITALITY := [100.,132.,182.]
const MOUNTAIN := Vector3(-30.4,23.48,-30.4)
const BEACH := Vector3(38.6,0,3.45)
enum Phase { ARRIVAL, TRACK, TELL, STRIKE, OPEN, RECOVER, DEFEATED }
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
	grace = 0.
	cooldown = 0.
	reload = 0.
	flash = 0.
	hurt = 0.
	lurch = 0.
	combo = 0
	strike_mark = 0.
	remaining = [86.,94.,112.][which]
	match kind:
		0:
			origin = MOUNTAIN
			actor = run.tides.transfer(0,self)
			gait.bind(actor,Art.Items.Id.BADGER_MEAT,1.2,true)
		1:
			actor = run.tides.transfer(1,self)
			origin = actor.position
		2:
			var boat: Node3D = run.skiff.boat
			origin = boat.position-boat.basis.z*10.4
			origin.y = 0.
			actor = art.hydra(self)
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


func _flat_player(from: Vector3) -> Vector3:
	var target: Vector3 = run.skiff.boat.position if kind==2 else run.body.position
	target.y = from.y
	if target.distance_to(from)<.05:
		target.z += .08
	return target


func _next(p: Phase, length: float, label: String) -> void:
	phase = p
	span = length
	clock = 0.
	text = label


func clear() -> void:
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
	if reload>0. or phase in [Phase.ARRIVAL,Phase.DEFEATED]:
		return Vector3.INF
	reload = .34 if kind!=0 else [.31,.41,.51][maxi(0,run.data.melee)]
	strike_mark = .22
	var contact := actor.position+Vector3.UP*(.79 if kind==0 else 1.06)
	var hit_target: bool = run.in_sight(contact,4.18 if kind==0 else 32.,1.06 if kind==0 else 1.62)
	if kind==2:
		for i in 3:
			var head := actor.get_child(i) as Node3D
			var center := head.global_position+Vector3.UP
			if run.in_sight(center,34.,1.74):
				hit_target = true
				contact = center
				last_head = i
	if kind==1:
		for arm in ["Port","Starboard"]:
			var point := actor.get_node(arm).to_global(Vector3(-1. if arm=="Port" else 1.,.15,-.96)) as Vector3
			if run.in_sight(point,26.,1.06):
				hit_target = true
				contact = point
	if not hit_target:
		return Vector3.INF
	if kind==1 and phase!=Phase.OPEN:
		run.sound.play_at("shell",contact,-4.,11.)
		return contact
	var power: float = ([12.,16.,21.][run.data.melee] if run.data.melee>=0 else 8.) if kind==0 else (14. if kind==1 else 9.)
	if kind==2 and run.data.charm and run.tide_charge>0.:
		power *= 1.8
		run.tide_charge = 0.
	if kind==0 and phase!=Phase.OPEN:
		power *= .42
	hp = maxf(0.,hp-power)
	combo += 1
	flash = .21
	run.sound.play_at(["badger","crab","shark"][kind],contact,-3.,13.)
	art.splash(self,contact,"ffca54",2.4)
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


func tick(dt: float) -> void:
	if kind<0:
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
	var body: CharacterBody3D = run.body
	if kind!=1 and (remaining<=0. or (kind==0 and body.position.distance_to(origin)>11.8)):
		run.withdraw()
		return
	var t := clampf(clock/span,0.,1.)
	var old := actor.position
	var player := _flat_player(actor.position)
	var dir := actor.position.direction_to(player)
	var ground := origin.y
	var radius := 3.65 if spin else (1.85 if kind==0 else 2.28)
	area.visible = phase==Phase.TELL or phase==Phase.STRIKE
	ring.visible = phase==Phase.OPEN or (phase==Phase.ARRIVAL and kind==2)
	if phase==Phase.TRACK:
		actor.look_at(player)
		if kind<2:
			var approach := maxf(0.,actor.position.distance_to(player)-(3.48 if kind==0 else 5.7))
			var step := dir*minf(approach,dt*(4.1 if kind==0 else 3.48))
			actor.position = run.tides.stride(actor.position,step) if kind==1 else actor.position+step
	if area.visible:
		area.position = lock
		area.position.y = maxf(ground,run.floor_at(lock) if kind==1 else ground)+.14
		area.scale = Vector3.ONE*radius*(1. if phase==Phase.STRIKE else 1.24-.24*t)
	if ring.visible:
		ring.position = actor.position
		ring.position.y = maxf(ground,actor.position.y)+.13
		ring.scale = Vector3.ONE*((1.6 if kind==0 else 2.74)+.15*sin(11.*clock))
	if phase==Phase.STRIKE and kind<2 and not spin:
		var aim := start.lerp(lock-start.direction_to(lock)*minf(start.distance_to(lock),2.77 if kind==0 else 3.35),smoothstep(0.,.64,t))
		actor.position = run.tides.stride(actor.position,(aim-actor.position).slide(Vector3.UP).limit_length(dt*14.)) if kind==1 else aim
	if phase==Phase.RECOVER and kind==0:
		actor.position = start.lerp(origin,.57*smoothstep(0.,1.,t))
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
		var v := old.distance_to(actor.position)/dt
		gait.step(dt,Motion.State.CHASE if v>.1 else Motion.State.IDLE,v,0.,run.elapsed)
		actor.rotation.x = .092*raise
		actor.position.y -= .1*raise
		if spin and phase==Phase.STRIKE:
			actor.rotation.y += dt*TAU*3.2
	elif kind==1:
		actor.get_node("Port").rotation.x = raise*1.34
		actor.get_node("Starboard").rotation.x = raise*1.54
		actor.get_node("Port").position.y = 1.14+.045*sin(run.elapsed*5.)-.12*raise
	else:
		_sea(t,raise)
	if phase==Phase.STRIKE and t>=.49 and not dodged:
		dodged = true
		var distance := lock.distance_to(_flat_player(lock))
		var reachable: bool = kind!=1 or (actor.position.distance_to(body.position)<6.5 and absf(body.position.y-actor.position.y)<2.1 and run.ray(actor.position+Vector3.UP,body.position+Vector3.UP).is_empty())
		if reachable and grace<=0. and (kind==2 or distance<radius):
			hurt = .42
			run.life.health -= [25.,28.,24.][kind]
			run.sound.play_at("player",body.position+Vector3.UP)
			if run.life.health<=0.:
				run.die(actor.position.direction_to(body.position))
				return
		else:
			run.notice("闪避",.48)
		art.splash(self,lock,"f2c580" if kind==0 else "88fff3",5.)
	fill.position = actor.position+dir*(2.32 if kind==0 else 3.6)+Vector3.UP*1.94
	if t<1.:
		return
	match phase:
		Phase.ARRIVAL, Phase.RECOVER:
			_next(Phase.TRACK,1.24 if kind!=2 else 1.66,"逼近" if kind!=2 else "巡弋")
		Phase.TRACK:
			if kind==1 and (actor.position.distance_to(body.position)>6.1 or absf(body.position.y-actor.position.y)>2.35):
				_next(Phase.TRACK,.48,"追逐")
				return
			spin = kind==0 and hp<=50.
			lock = actor.position if spin else _flat_player(actor.position)
			start = actor.position
			var label: String = ["回旋" if spin else "扑咬","砸钳",["左侧突袭","激流","右侧冲撞"][pattern%3]][kind]
			_next(Phase.TELL,1.36 if spin else 1.12,label)
			run.tone(228,.34)
		Phase.TELL:
			dodged = false
			_next(Phase.STRIKE,.44,text)
		Phase.STRIKE:
			_next(Phase.OPEN,1.73 if kind!=0 else 1.89,"破绽")
		Phase.OPEN:
			pattern += 1
			start = actor.position
			_next(Phase.RECOVER,.75,"回撤")


func _sea(t: float, rise: float) -> void:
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
	actor.position.y = -4.4*(1.-emerge)-.23+.084*sin(run.elapsed*4.)
	jet.visible = pattern%3==1 and phase==Phase.STRIKE
	if jet.visible:
		jet.position = origin+Vector3.UP*.88
		jet.look_at(run.skiff.boat.position,Vector3.UP,true)
		jet.scale.z = 1.22*smoothstep(0.,.45,t)
	for i in 3:
		var head := actor.get_child(i) as Node3D
		var attack := 0.
		if i==pattern%3 and phase==Phase.STRIKE and i!=1:
			attack = sin(t*PI)
		head.position.y = .12*sin(run.elapsed*3.+i)+(.29 if i==1 else .04)+(.48*rise if i==pattern%3 else 0.)
		head.position.x = (i-1)*3.08*(1.-attack*.6)
		head.position.z = -6.6*attack
		head.rotation.x = .045*sin(run.elapsed*3.+i)+.17*rise*float(i==pattern%3)
		wash[i].position = Vector3(head.global_position.x,.092,head.global_position.z)
		wash[i].scale = Vector3(1.66,.24,2.12)*(1.+.13*sin(run.elapsed*6.+i))
		if attack>.92 and wash[i].visible:
			art.splash(self,wash[i].position,"b5fafa",5.8)
		wash[i].visible = attack<=.92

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
