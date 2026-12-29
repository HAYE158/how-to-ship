extends Node3D
## The crab lives in the world. Only an engaged actor is owned by IslandEncounter.
const Items := preload("res://scripts/prototype/shore_items.gd")
const WaterZone := preload("res://assets/水/water_zone.gd")
const Motion := preload("res://scripts/prototype/wildlife_motion.gd")
enum Stage { ABSENT, WARNING, SURGE, ROAM, FIGHT, RETREAT, RETURNING }
var passage: Node3D
var offshore := false
const LAKE := Vector3(28.6,.08,10.2)
const BANK := Vector3(38.6,0,3.45)
var host
var stage := Stage.ABSENT
var manual := false
var age := 0.
var idle_badger: Node3D
var badger_motion := Motion.new()
var badger_home := Vector3.ZERO
var wait_for_summit_exit := false
var return_pose := {}
var return_time := 0.
var return_height := 0.
const UNWIND := .48
var crab: Node3D
var start := LAKE
var bank := BANK
var plume: Node3D
var lake: MultiMesh
var wake: MultiMesh
var seeds := PackedVector3Array()
var scatter := 0.
var reef_hint := ""
var shake := 0.
var neutral_goal := BANK
var recover := 0.
var patrol_clock := 0.


func setup(owner_run) -> void:
	host = owner_run
	badger_home = host.Duel.MOUNTAIN
	_idle_badger()
	lake = _particles(1260,.039,Color("83fff2"))
	wake = _particles(148,.052,Color("7af2ff"))
	var rng := RandomNumberGenerator.new()
	rng.seed = 81432
	for i in lake.instance_count:
		var center: Vector3 = [LAKE,Vector3(28,0,14),Vector3(33,0,7),Vector3(10,0,12),Vector3(-17,0,16),Vector3(0,0,27),Vector3(18,0,22)][i%7]
		var spread := Vector3(7.2,0,5.7) if i%7<3 else Vector3(18,0,11)
		seeds.append(center+Vector3(cos(i*2.4),0,sin(i*2.4))*spread*sqrt(rng.randf()))
	plume = host.art.anchor(self)
	plume.hide()


func _particles(count: int, size: float, tint: Color, parent: Node = self) -> MultiMesh:
	var mesh := SphereMesh.new()
	mesh.radial_segments = 6
	mesh.rings = 3
	mesh.radius = size
	mesh.height = size*2.
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.albedo_color = tint
	mesh.material = paint
	var particles := MultiMesh.new()
	particles.transform_format = MultiMesh.TRANSFORM_3D
	particles.use_colors = true
	paint.vertex_color_use_as_albedo = true
	particles.instance_count = count
	for i in count:
		particles.set_instance_color(i,Color.WHITE)
	particles.mesh = mesh
	var inst := MultiMeshInstance3D.new()
	inst.multimesh = particles
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(inst)
	return particles


func _idle_badger() -> void:
	# A campaign reset restores the first fight even if the old timer was active.
	if not host.data.key:
		host.state.summit_remaining = 0.
	if host.state.summit_remaining>0. or host.duel.kind==0 or is_instance_valid(idle_badger):
		return
	return_pose.clear()
	return_time = 0.
	idle_badger = host.art.item(self,Items.Id.BADGER_MEAT,1.46,host.Art.BADGER)
	idle_badger.position = badger_home
	badger_motion = Motion.new()
	badger_motion.bind(idle_badger,Items.Id.BADGER_MEAT,1.2,true)


func resume_summit_patrol() -> void:
	idle_badger = host.duel.actor
	idle_badger.reparent(self)
	# Blend out of the actual roll, crouch or stun before turning home.
	return_pose.clear()
	return_height = idle_badger.position.y
	return_time = UNWIND
	for node in idle_badger.find_children("*","Node3D",true,false):
		return_pose[node] = node.transform
	idle_badger.get_child(0).transform = host.duel.model_rest
	badger_motion.reset_pose()
	for node: Node3D in return_pose.keys():
		var rest: Transform3D = node.transform
		if rest.is_equal_approx(return_pose[node]):
			return_pose.erase(node)
		else:
			node.transform = return_pose[node]
			return_pose[node] = [node.transform,rest]
	wait_for_summit_exit = host.body.position.distance_to(badger_home)<=host.Duel.SUMMIT_EXIT


func _mountain(dt: float) -> void:
	if host.state.summit_remaining>0. and host.page not in ["pause","saves","slot_detail","slot_confirm"]:
		host.state.summit_remaining = maxf(0.,host.state.summit_remaining-dt)
	_idle_badger()
	if not is_instance_valid(idle_badger):
		return
	if host.state.summit_remaining>0.:
		idle_badger.queue_free()
		idle_badger = null
		return
	if return_time>0.:
		return_time = maxf(0.,return_time-dt)
		var weight := 1.-smoothstep(0.,UNWIND,return_time)
		for node: Node3D in return_pose:
			var pair: Array = return_pose[node]
			node.transform = pair[0].interpolate_with(pair[1],weight)
		idle_badger.position.y = lerpf(return_height,badger_home.y,weight)
		if return_time>0.:
			_check_summit_entry()
			return
		return_pose.clear()
	var t: float = host.elapsed*.43
	var walk := smoothstep(-.46,.3,cos(t*.9))
	patrol_clock += dt*.54*walk
	var p := badger_home+Vector3(1.94*cos(patrol_clock),0,1.41*sin(patrol_clock))
	var dir := idle_badger.position.direction_to(p)
	if dir.length_squared()>.3:
		idle_badger.rotation.y = rotate_toward(idle_badger.rotation.y,atan2(-dir.x,-dir.z),dt*4.)
		var aligned := maxf(0.,dir.dot(-idle_badger.basis.z))
		walk = maxf(walk,smoothstep(.2,1.,idle_badger.position.distance_to(p)))*aligned
		idle_badger.position = idle_badger.position.move_toward(p,dt*1.19*walk)
	idle_badger.rotation.x = lerpf(idle_badger.rotation.x,(1.-walk)*(.14+.07*sin(t*7.)),1.-exp(-dt*9.))
	badger_motion.step(dt,Motion.State.WANDER if walk>.12 else Motion.State.IDLE,walk,0.,host.elapsed)
	_check_summit_entry()


func _check_summit_entry() -> void:
	var player: Vector3 = host.body.position
	if wait_for_summit_exit:
		if player.distance_to(badger_home)<=host.Duel.SUMMIT_EXIT:
			return
		wait_for_summit_exit = false
	if host.duel.kind<0 and not host.busy() and host.skiff.mode==0 and player.distance_to(badger_home)<9.6:
		if host.ray(idle_badger.position+Vector3.UP,player+Vector3.UP).is_empty():
			host._begin(0)


func can_call() -> bool:
	return stage==Stage.ABSENT and host.duel.kind<0 and host.revival<=0.


func call_seal(at: Vector3) -> bool:
	if not can_call():
		return false
	var surface := _clear_water(at)
	if not surface.is_finite():
		return false
	# A seal starts combat at the clear breach point. Only natural night visits march ashore.
	_trigger(surface,surface,true,host.map.water_zones.depth_at(surface)==WaterZone.Depth.DEEP)
	return true


func _clear_water(at: Vector3) -> Vector3:
	# Check the shell and both claws above the same patch of water.
	for i in 25:
		var p := at+Vector3.RIGHT.rotated(Vector3.UP,i*TAU/8.)*(ceilf(i/8.)*1.55)
		var ground: Dictionary = host.ray(p+Vector3.UP*.42,p-Vector3.UP*.22)
		if ground and ground.position.y>p.y+.04:
			continue
		var clear := true
		for side in [Vector3.ZERO,Vector3.LEFT,Vector3.RIGHT,Vector3.FORWARD,Vector3.BACK]:
			var low: Vector3 = p+side*1.65+Vector3.UP*.27
			if host.ray(low,low+Vector3.UP*6.65):
				clear = false
				break
		if clear:
			return p
	return Vector3.INF


func _trigger(at: Vector3,dest: Vector3,paid: bool,open_water := false) -> void:
	manual = paid
	offshore = open_water
	start = at
	bank = dest
	age = 0.
	stage = Stage.FIGHT if manual else Stage.WARNING
	crab = host.art.crab(self,true)
	crab.position = start-Vector3.UP*1.5
	_play(false)
	if manual:
		# Passage still animates this same model. The duel owns hits from breach onward.
		host._begin(1)
	host.island_event.emit(&"crab_arrival",{"paid":paid,"at":at})


func _play(exiting: bool) -> void:
	if passage:
		passage.close()
	passage = preload("boss_passage.gd").new()
	plume.show()
	plume.add_child(passage)
	passage.begin(host,exiting)


func _dawn() -> void:
	if stage==Stage.WARNING or (passage and passage.player.mode=="tide"):
		_finish()
		return
	if host.duel.kind==1:
		host.withdraw("天亮了 · 钳将军归海")
		return
	stage = Stage.RETREAT
	age = 0.
	_play(true)


func release_crab(to_bank: bool) -> void:
	# Hand the same model back before the encounter frees its children.
	stage = Stage.RETURNING if to_bank else Stage.RETREAT
	age = 0.
	crab = host.duel.actor
	crab.reparent(self)
	_play(true)


func close_passage() -> void:
	if passage:
		passage.close()
		passage = null
	plume.hide()


func _finish() -> void:
	close_passage()
	if is_instance_valid(crab):
		crab.hide()
		crab.queue_free()
	crab = null
	stage = Stage.ABSENT
	manual = false
	offshore = false
	shake = 0.
	age = 0.


func forget(which: int) -> void:
	if which==1 and stage not in [Stage.RETREAT,Stage.RETURNING]:
		_finish()


func provoke(reach: float) -> bool:
	return stage==Stage.ROAM and host.in_sight(crab.position+Vector3.UP*1.04,reach,1.67) and provoke_hit()


# Call after confirming contact. A moving bubble can land after the player
# turns away, so only instant attacks use the current crosshair above.
func provoke_hit(power := 10.) -> bool:
	if stage!=Stage.ROAM or host.duel.kind>=0 or not host.skiff.night:
		return false
	stage = Stage.FIGHT
	host._begin(1)
	host.duel.hp -= power
	host.sound.play_at("crab",host.duel.actor.position,-4.,9.)
	host.duel.flash = .21
	host.art.splash(self,host.duel.actor.position+Vector3.UP,"ffca54",2.6)
	return true


func transfer(which: int,parent: Node3D) -> Node3D:
	var model := idle_badger if which==0 else crab
	model.reparent(parent)
	if which==0:
		for node: Node3D in return_pose:
			node.transform = return_pose[node][1]
		return_pose.clear()
		return_time = 0.
		idle_badger = null
	else:
		crab = null
	model.rotation.x = 0.
	return model


func _roam(dt: float) -> void:
	if age>=recover:
		recover = age+4.3
		neutral_goal = bank+Vector3(cos(age*1.7)*3.7,0,sin(age*1.7)*3.35)
	var d := (neutral_goal-crab.position).slide(Vector3.UP)
	if d.length()>.4:
		var delta := d.normalized()*dt*1.21
		crab.rotation.y = lerp_angle(crab.rotation.y,atan2(-d.x,-d.z),minf(1.,dt*2.7))
		crab.position = stride(crab.position,delta)
	crab.get_node("Port").rotation.x = .21+.17*sin(age*3.4)
	crab.get_node("Starboard").rotation.x = .31+.16*cos(age*3.1)


func stride(from: Vector3,step: Vector3) -> Vector3:
	if step.length_squared()<.0000001:
		return from
	for a in [0.,.75,-.75,1.35,-1.35]:
		var v := step.rotated(Vector3.UP,a)
		var next := from+v
		var hit: Dictionary = host.ray(next+Vector3.UP*.69,next-Vector3.UP*1.08)
		var y := maxf(-.16,from.y) if not hit else maxf(-.16,hit.position.y)
		if not hit and from.y>.48 and start.y<7.:
			continue
		if start.y>7.:
			y = maxf(start.y-.24,y)
		if absf(y-from.y)>.51 or (hit and hit.normal.y<.56):
			continue
		if not host.ray(from+Vector3.UP*.85,next+v.normalized()*.98+Vector3.UP*.85).is_empty():
			continue
		next.y = y
		return next
	return from


func _lights(dt: float) -> void:
	var skiff = host.skiff
	var t: float = host.elapsed
	var night: float = host.map.voyage.night
	var front := 0.
	if stage==Stage.WARNING:
		front = smoothstep(.28,4.82,age)
	elif stage==Stage.SURGE and not manual:
		front = 1.
	scatter = move_toward(scatter,front,dt*.51)
	if Engine.get_physics_frames()%2==0:
		for i in seeds.size():
			var p := seeds[i]+Vector3(.63*sin(t*.41+i),.133+.049*sin(i*7.+t*2.5),.64*cos(t*.34+i*1.4))
			var v := (p-LAKE).slide(Vector3.UP)
			var radius := v.length()
			if scatter>0. and radius<9.:
				p += v.normalized()*scatter*maxf(0.,6.7-radius)*(1.-smoothstep(6.,9.,radius))
			var s := (.64+.29*sin(i*4.+t*1.79)+.24*cos(i+t*2.1))*(.74+night*.69)
			lake.set_instance_transform(i,Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*s),p))
			lake.set_instance_color(i,Color(1.,1.+night*.84,1.+night*1.68))
	var moving: bool = skiff.mode!=0 and skiff.speed>.25 and skiff.boat.position.z>35.
	wake.visible_instance_count = wake.instance_count if moving else 0
	if moving:
		for i in wake.instance_count:
			var a := fmod(i*.41+t*2.7,6.)
			var p: Vector3 = skiff.boat.to_global(Vector3((1.06+.41*a+.32*sin(i*5.))*(1. if i%2 else -1.),0,a-1.82))
			p.y = .12+.056*cos(i+t*4.8)
			wake.set_instance_transform(i,Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*(1.-a/6.)),p))


func _guide_reef() -> void:
	var boat = host.skiff
	if not boat.night or boat.caught_day==boat.day or boat.mode==0:
		reef_hint = ""
		return
	if host.duel.kind>=0 or host.busy() or host.duration>0. or host.angling.phase:
		return
	var pos: Vector3 = boat.boat.position
	var distance := pos.distance_to(boat.SCHOOL)
	var next := ""
	if distance<19.:
		if not boat.found:
			next = "松开 Shift，沿蓝光慢划引出月鳍鱼"
		elif distance>=5.7:
			next = "靠近跃出水面的月鳍鱼"
		else:
			next = "停桨按 E 起身，持竿抛钩" if boat.mode==2 else "用空钩钓月鳍鱼 · 每晚一尾"
	elif pos.z>26. and pos.z<48. and absf(pos.x-20.)<6.:
		next = "沿蓝光去西南外礁，慢划找月鳍鱼"
	if next!=reef_hint:
		reef_hint = next
		if not next.is_empty():
			host.notice(next,2.4)


func tick(dt: float) -> void:
	_guide_reef()
	var trails = host.map.trails
	host.state.world_time = trails.time
	var night: bool = fmod(trails.time,trails.DAY)>=trails.SUNSET
	if night and host.state.last_night!=trails.day:
		host.state.last_night = trails.day
		host.state.commit()
		if stage==Stage.ABSENT and host.revival<=0.:
			var p := BANK
			p.y = maxf(.12,host.floor_at(p))
			var water := _clear_water(LAKE)
			if water.is_finite():
				_trigger(water,p,false)
	if host.revival>0. and stage!=Stage.ABSENT:
		_finish()
	elif not night and not manual and stage not in [Stage.ABSENT,Stage.RETREAT]:
		if not (host.duel.kind==1 and host.duel.phase==host.Duel.Phase.DEFEATED):
			_dawn()
	_mountain(dt)
	_lights(dt)
	trails.sea.set_shader_parameter("tide_hollow",Vector3(LAKE.x,LAKE.z,scatter))
	age += dt
	shake = .023*smoothstep(.45,3.,age)*(1.-smoothstep(4.,5.,age)) if stage==Stage.WARNING else 0.
	if passage:
		passage.tick(dt)
		if stage==Stage.WARNING and passage.player.mode!="tide":
			stage = Stage.SURGE
			age = 0.
		if passage.finished:
			close_passage()
			age = 0.
			recover = 0.
			if stage==Stage.RETREAT:
				_finish()
			elif stage!=Stage.FIGHT:
				stage = Stage.ROAM
	if stage==Stage.ROAM:
		_roam(dt)
	host.cam.h_offset = shake*sin(host.elapsed*22.)
	host.cam.v_offset = shake*cos(host.elapsed*18.)
