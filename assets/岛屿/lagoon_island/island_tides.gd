extends Node3D
## The crab lives in the world. Only an engaged actor is owned by IslandEncounter.
const Items := preload("res://scripts/prototype/shore_items.gd")
const Motion := preload("res://scripts/prototype/wildlife_motion.gd")
enum Stage { ABSENT, WARNING, SURGE, ROAM, FIGHT }
const LAKE := Vector3(28.6,.08,10.2)
const BANK := Vector3(38.6,0,3.45)
var host
var stage := Stage.ABSENT
var manual := false
var age := 0.
var idle_badger: Node3D
var badger_motion := Motion.new()
var badger_home := Vector3.ZERO
var crab: Node3D
var start := LAKE
var bank := BANK
var plume: Node3D
var dome: MeshInstance3D
var spouts: Array[Node3D] = []
var spout_meta: Array[Dictionary] = []
var ripples: Array[Node3D] = []
var foam: MultiMesh
var lake: MultiMesh
var wake: MultiMesh
var seeds := PackedVector3Array()
var light: OmniLight3D
var scatter := 0.
var shake := 0.
var aftermath := 0.
var night_was := false
var beat := -1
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
	foam = _particles(112,.09,Color("ddfff9"),plume)
	dome = host.art.shape(plume,Vector3.ZERO,Vector3(1.4,.12,1.4),"80e7ef",0)
	dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dome.hide()
	for i in 6:
		ripples.append(host.art.circle(plume,Vector3.ZERO,1.,"88fff3" if i%2 else "cffff5"))
	var breach_rng := RandomNumberGenerator.new()
	breach_rng.seed = 4219
	for i in 15:
		var jet: Node3D = host.art.shape(plume,Vector3.ZERO,Vector3.ONE,"80e7ef" if i%3 else "ddfff6",0)
		jet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		spouts.append(jet)
		var theta := TAU * float(i) / 15.0 + breach_rng.randf_range(-0.18, 0.18)
		spout_meta.append({
			"angle": theta,
			"delay": breach_rng.randf_range(0.03, 0.24),
			"life": breach_rng.randf_range(0.56, 0.78),
			"peak_h": breach_rng.randf_range(2.6, 5.2),
			"reach": breach_rng.randf_range(2.2, 4.9),
			"width": breach_rng.randf_range(0.45, 0.92),
			"spin": breach_rng.randf_range(-1.8, 1.8),
		})
	light = OmniLight3D.new()
	light.omni_range = 9.
	light.light_color = Color("7cdff5")
	light.light_specular = .09
	plume.add_child(light)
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
	if host.data.key or host.duel.kind==0 or is_instance_valid(idle_badger):
		return
	idle_badger = host.art.item(self,Items.Id.BADGER_MEAT,1.46,host.Art.BADGER)
	idle_badger.position = badger_home
	badger_motion = Motion.new()
	badger_motion.bind(idle_badger,Items.Id.BADGER_MEAT,1.2,true)


func _mountain(dt: float) -> void:
	_idle_badger()
	if not is_instance_valid(idle_badger):
		return
	if host.data.key:
		idle_badger.queue_free()
		idle_badger = null
		return
	var t: float = host.elapsed*.43
	var walk := smoothstep(-.46,.3,cos(t*.9))
	patrol_clock += dt*.54*walk
	var p := badger_home+Vector3(1.94*cos(patrol_clock),0,1.41*sin(patrol_clock))
	var dir := idle_badger.position.direction_to(p)
	idle_badger.position = idle_badger.position.move_toward(p,dt*1.19)
	if dir.length_squared()>.3:
		idle_badger.rotation.y = lerp_angle(idle_badger.rotation.y,atan2(-dir.x,-dir.z),minf(1.,dt*4.))
	idle_badger.rotation.x = (1.-walk)*(.14+.07*sin(t*7.))
	badger_motion.step(dt,Motion.State.WANDER if walk>.12 else Motion.State.IDLE,walk,0.,host.elapsed)
	var player: Vector3 = host.body.position
	if host.duel.kind<0 and not host.busy() and host.skiff.mode==0 and stage!=Stage.SURGE and player.distance_to(badger_home)<9.6:
		if host.ray(idle_badger.position+Vector3.UP,player+Vector3.UP).is_empty():
			host._begin(0)


func can_call() -> bool:
	return stage==Stage.ABSENT and host.duel.kind<0 and host.revival<=0.


func call_seal(at: Vector3) -> bool:
	if not can_call():
		return false
	var landing := at
	var best := INF
	var toward: Vector3 = (host.body.position-at).slide(Vector3.UP).normalized()
	if toward.length_squared()<.3:
		toward = Vector3.FORWARD
	for i in 16:
		var d := toward.rotated(Vector3.UP,TAU*i/16.)
		for r in [2.5,4.5,7.,10.,14.,19.,24.]:
			var pos: Vector3 = at+d*r
			var hit: Dictionary = host.ray(pos+Vector3.UP*2.6,pos-Vector3.UP*.6)
			if hit and hit.normal.y>.62 and hit.position.y>at.y+.03:
				var score: float = r+hit.position.distance_to(host.body.position)*1.3
				if score<best:
					best = score
					landing = hit.position
				break
	# On the open sea the crab can swim alongside the boat.
	if best==INF:
		landing = at+toward*minf(3.,at.distance_to(host.body.position)*.4)
	_trigger(at,landing,true)
	return true


func _trigger(at: Vector3,dest: Vector3,paid: bool) -> void:
	manual = paid
	start = at
	bank = dest
	age = 0.
	beat = -1
	stage = Stage.SURGE if manual else Stage.WARNING
	plume.position = start
	plume.show()
	if manual:
		_breach()
	host.island_event.emit(&"crab_arrival",{"paid":paid,"at":at})


func _breach() -> void:
	stage = Stage.SURGE
	age = 0.
	crab = host.art.crab(self)
	var glow := OmniLight3D.new()
	glow.light_color = Color("ffcfa1")
	glow.light_energy = 2.06
	glow.light_specular = .08
	glow.omni_range = 7.
	crab.add_child(glow)
	glow.position = Vector3(.76,3.15,-3.26)
	crab.position = start-Vector3.UP*1.5
	host.art.splash(self,start,"88fff3",8.)
	host.tone(92,.86)


func _finish() -> void:
	if is_instance_valid(crab):
		crab.queue_free()
	crab = null
	plume.hide()
	if is_instance_valid(dome):
		dome.hide()
	stage = Stage.ABSENT
	manual = false
	shake = 0.
	aftermath = 0.
	age = 0.


func forget(which: int) -> void:
	if which==1:
		_finish()


func provoke(reach: float) -> bool:
	if stage!=Stage.ROAM or host.duel.kind>=0:
		return false
	if not host.in_sight(crab.position+Vector3.UP*1.04,reach,1.67):
		return false
	stage = Stage.FIGHT
	host._begin(1)
	host.duel.hp -= 10.
	host.sound.play_at("crab",host.duel.actor.position,-4.,9.)
	host.duel.flash = .21
	host.art.splash(self,host.duel.actor.position+Vector3.UP,"ffca54",2.6)
	return true


func transfer(which: int,parent: Node3D) -> Node3D:
	var model := idle_badger if which==0 else crab
	model.reparent(parent)
	if which==0:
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


func _display() -> void:
	var surfacing := stage==Stage.SURGE
	var u := minf(age,1.) if surfacing else age/5.
	var force := sin(PI*u) if surfacing else smoothstep(0.,1.,u)
	var size := .32+.68*force
	var swell := smoothstep(0.62, 1.0, u) if not surfacing else (1.0 - smoothstep(0.18, 0.52, u)) * smoothstep(0.0, 0.16, u)
	shake = (.018+.067*force)*(1.-smoothstep(.7,1.,u)) if surfacing else .035*force
	light.light_energy = force*(6. if surfacing else .92)
	if not surfacing:
		var pulse := int(age*1.2+age*age*.36)
		if pulse!=beat:
			beat = pulse
			host.tone(139-pulse*3,.21)
	# Stage 1: Water dome swells upward before Crab splits it outward.
	dome.visible = swell > 0.01
	if dome.visible:
		var dome_r := lerpf(1.45, 3.65, smoothstep(0.0, 0.45, u)) if surfacing else lerpf(1.1, 2.5, swell)
		var dome_h := (1.42 * swell) if surfacing else (0.72 * swell)
		dome.position = Vector3(0.0, dome_h * 0.34 - 0.12, 0.0)
		dome.scale = Vector3(dome_r, maxf(0.08, dome_h), dome_r)
		dome.transparency = clampf(0.18 + 0.65 * (1.0 - swell), 0.15, 0.92)
	# Concentric ripples push outward from the breach origin.
	for i in ripples.size():
		var f := fmod(age*(1.35 if surfacing else .62)+float(i)/float(ripples.size()),1.)
		var r := (.28+f*(7.8 if surfacing else 5.2))*maxf(size, 0.45)
		ripples[i].position.y = .036+.03*sin(i+age*6.)
		ripples[i].scale = Vector3(r,.43,r)
		ripples[i].transparency = clampf(smoothstep(0.45, 0.98, f), 0.0, 1.0)
		ripples[i].visible = f<.96
	# Stage 2: Staggered ballistic plumes displaced away from the emerging shell, fracturing as they fall.
	var lunge_dir := (bank - start).slide(Vector3.UP)
	lunge_dir = lunge_dir.normalized() if lunge_dir.length_squared() > 0.01 else Vector3.FORWARD
	for i in spouts.size():
		var spout := spouts[i]
		if not surfacing:
			spout.visible = false
			continue
		var meta: Dictionary = spout_meta[i]
		var lu := clampf((u - float(meta.delay)) / float(meta.life), 0.0, 1.0)
		spout.visible = lu > 0.0 and lu < 1.0
		if not spout.visible:
			continue
		var radial := Vector3(cos(float(meta.angle)), 0.0, sin(float(meta.angle)))
		# Push plumes outward around the emerging body, skewed slightly ahead/side of the crab's lunge.
		var push_dir := (radial + lunge_dir * 0.28).normalized()
		var arc_h := 4.0 * lu * (1.0 - lu) * float(meta.peak_h)
		var horiz := 1.28 + float(meta.reach) * pow(lu, 0.78)
		var stretch := lerpf(1.65, 0.42, smoothstep(0.25, 0.95, lu))
		var spread_w := float(meta.width) * lerpf(0.62, 1.38, lu) * (1.0 - 0.55 * smoothstep(0.65, 1.0, lu))
		spout.position = push_dir * horiz + Vector3.UP * (arc_h - 0.18)
		spout.scale = Vector3(spread_w, maxf(0.18, float(meta.width) * stretch * (1.0 + 0.65 * (1.0 - lu))), spread_w)
		var lean := 0.22 + 0.95 * lu
		spout.rotation = Vector3(lean * push_dir.z, float(meta.angle) + float(meta.spin) * lu, -lean * push_dir.x)
		spout.transparency = clampf(0.08 + 0.88 * smoothstep(0.55, 1.0, lu), 0.08, 0.96)
	# Fine spray droplets arcing and raining down.
	foam.visible_instance_count = int(112*size)
	for i in foam.visible_instance_count:
		var a := i*2.4
		var f := fmod(age*1.52+i*.61,1.)
		var x := Vector3(cos(a),0,sin(a))
		var p := x*(.17+size*3.3*absf(sin(i*14.6)))
		p.y = sin(f*PI)*(.12+.38*size)
		if surfacing:
			var d_delay := fmod(float(i) * 0.037, 0.24)
			var du := clampf((u - d_delay) / 0.76, 0.0, 1.0)
			var out_dir := (x + lunge_dir * 0.22).normalized()
			p = out_dir * (0.45 + du * (2.8 + 3.4 * absf(sin(i * 0.74))))
			p.y = maxf(0.03, 4.0 * du * (1.0 - du) * (2.6 + 3.1 * absf(sin(i * 2.28))))
		foam.set_instance_transform(i,Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*(.21+size*1.15*sin(f*PI))),p))
	if surfacing:
		var peak := 1.7 if start.y>7. else 3.6
		crab.position = start.lerp(bank,smoothstep(.18,1.,u))+Vector3.UP*(peak*sin(PI*smoothstep(.08,1.,u))-1.6*(1.-smoothstep(0.,.28,u)))
		crab.rotation.y = atan2(start.x-bank.x,start.z-bank.z)
		crab.rotation.x = -.42*sin(PI*smoothstep(.05,.85,u))


func _display_aftermath(dt: float) -> void:
	aftermath = maxf(0.0, aftermath - dt)
	var fade := aftermath / 1.35
	if fade <= 0.001:
		plume.hide()
		return
	dome.visible = false
	for spout in spouts:
		spout.visible = false
	light.light_energy = 1.2 * fade * fade
	var elapsed_after := 1.35 - aftermath
	for i in ripples.size():
		var f := clampf(elapsed_after * 0.72 + float(i) * 0.14, 0.0, 1.0)
		var r := 2.4 + f * 8.6
		ripples[i].position.y = 0.036
		ripples[i].scale = Vector3(r, 0.38, r)
		ripples[i].transparency = clampf(1.0 - fade * (1.0 - f * 0.65), 0.12, 1.0)
		ripples[i].visible = fade > 0.05
	foam.visible_instance_count = int(48.0 * fade)
	for i in foam.visible_instance_count:
		var a := i * 2.4
		var rad := 2.2 + elapsed_after * (2.4 + 1.6 * absf(sin(i * 0.7)))
		var drop_y := maxf(0.03, (1.4 * fade * fade) * absf(sin(i * 1.9 + elapsed_after * 3.0)))
		foam.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * (0.28 * fade)), Vector3(cos(a) * rad, drop_y, sin(a) * rad)))


func tick(dt: float) -> void:
	var trails = host.map.trails
	host.state.world_time = trails.time
	var night: bool = host.skiff.night
	if night and host.state.last_night!=trails.day:
		host.state.last_night = trails.day
		host.state.commit()
		if stage==Stage.ABSENT:
			var p := BANK
			p.y = maxf(.12,host.floor_at(p))
			_trigger(LAKE,p,false)
	if (not night or host.revival>0.) and stage!=Stage.ABSENT and not manual and not (host.duel.kind==1 and host.duel.phase==host.Duel.Phase.DEFEATED):
		if host.duel.kind==1:
			host._finish()
			host.notice("天亮了 · 钳将军退潮")
		_finish()
	_mountain(dt)
	_lights(dt)
	trails.sea.set_shader_parameter("tide_hollow",Vector3(LAKE.x,LAKE.z,scatter))
	age += dt
	if stage in [Stage.WARNING,Stage.SURGE]:
		_display()
		if stage==Stage.WARNING and age>=5.:
			_breach()
		elif stage==Stage.SURGE and age>=1.:
			aftermath = 1.35
			shake = 0.
			age = 0.
			recover = 0.
			if manual:
				stage = Stage.FIGHT
				host._begin(1)
			else:
				stage = Stage.ROAM
	elif aftermath > 0.0:
		_display_aftermath(dt)
	if stage==Stage.ROAM:
		_roam(dt)
	host.cam.h_offset = shake*sin(host.elapsed*64.)
	host.cam.v_offset = shake*cos(host.elapsed*48.)
