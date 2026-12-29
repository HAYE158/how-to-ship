extends Node3D
## E1. Input belongs to a specific claw, even when both slots hold the same type.
const HOLD := .32
const INTERVAL := .15
const RANGE := 13.
const ARC := 4.25
const SWEEP_POWER := 28
const BUBBLE_POWER := 6
const Melee := preload("res://scripts/prototype/melee_attack.gd")
var run
var owner_id := 0
var held_time := 0.
var spraying := false
var next_bubble := 0.
var sweep_left := 0.
var aim := Vector3.FORWARD
var shots: Array[Dictionary] = []
var bubble_mesh := SphereMesh.new()


func setup(host) -> void:
	run = host
	var mat := ShaderMaterial.new()
	mat.shader = preload("boss_bubble.gdshader")
	bubble_mesh.radial_segments = 16
	bubble_mesh.rings = 8
	bubble_mesh.material = mat


func _notification(what: int) -> void:
	if what in [NOTIFICATION_WM_WINDOW_FOCUS_OUT,NOTIFICATION_APPLICATION_FOCUS_OUT]:
		cancel()


func _bubble(parent: Node3D) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = bubble_mesh
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node


func boil(parent: Node3D, at: Vector3) -> Node3D:
	var foam: Node3D = run.art.anchor(parent,at)
	for i in 22:
		_bubble(foam)
	bubbles(foam,run.elapsed)
	return foam


func bubbles(foam: Node3D, time: float) -> void:
	for i in foam.get_child_count():
		var dot := foam.get_child(i) as Node3D
		var u := fposmod(time*(1.4+.27*(i%4))+.37*i,1.)
		var r := (.05+.024*(i%5))*sin(PI*u)
		var around := Vector2.from_angle(i*2.4+u*.43)*(.1+(i%6)*.065)
		dot.scale = Vector3.ONE*maxf(.001,r)
		dot.position = Vector3(around.x,.34*u-.048,around.y)


func cancel() -> void:
	if spraying:
		run.body.claw_stream = false
	spraying = false
	owner_id = 0
	sweep_left = 0.


func clear() -> void:
	cancel()
	for shot in shots:
		shot.node.queue_free()
	shots.clear()


func _available() -> bool:
	return not run.vehicles.boosting and not run.busy() and not run.map.voyage.book.visible and run.skiff.mode!=2 and run.fauna.stun<=0. and run.bag.throwing<0.


func press(down: bool) -> void:
	var uid: int = run.bag.held_claw()
	if not _available() or not uid or (owner_id and uid!=owner_id):
		cancel()
		return
	if down:
		if not owner_id and run.elapsed>=run.last_strike:
			owner_id = uid
			held_time = 0.
			next_bubble = 0.
	elif owner_id and sweep_left<=0.:
		if spraying:
			cancel()
		else:
			aim = -run.cam.basis.z
			var rate: float = run.food.attack_speed()
			run.body.play_melee_attack(&"tide_claw",aim,rate)
			run.last_strike = run.elapsed+Melee.SWING_TIME/rate
			sweep_left = Melee.SWING_TIME*.45/rate
			run.sound.play_at("shell",run.body.position,-6.)


func tick(dt: float) -> void:
	if owner_id and (owner_id!=run.bag.held_claw() or not _available()):
		cancel()
	if run.busy():
		return
	if sweep_left>0.:
		sweep_left -= dt
		if sweep_left<=0.:
			_sweep()
			cancel()
	elif owner_id:
		held_time += dt
		if held_time>=HOLD:
			if not spraying:
				spraying = true
				run.body.claw_stream = true
			next_bubble -= dt
			if next_bubble<=0.:
				next_bubble += INTERVAL
				_fire()
	for i in range(shots.size()-1,-1,-1):
		var shot := shots[i]
		var p: Vector3 = shot.node.position
		var step := minf(dt*12.,shot.left)
		var q: Vector3 = p+shot.dir*step
		var wall: Dictionary = run.ray(p,q)
		if wall: q = wall.position
		var struck := _targets(p,q,shot.dir,false)
		shot.left -= step
		shot.node.position = q
		if wall or struck or shot.left<=.001:
			run.art.splash(self,q,"94fff6",.46)
			shot.node.queue_free()
			shots.remove_at(i)


func _fire() -> void:
	if shots.size()>=10:
		return
	var eye: Vector3 = run.body.position+Vector3.UP*1.33
	var origin: Vector3 = run.body.claw_tip()
	if not run.ray(eye,origin).is_empty():
		return
	var target: Vector3 = run.cam.position-run.cam.basis.z*RANGE
	var dir := origin.direction_to(target)
	var node := _bubble(self)
	node.position = origin
	node.scale = Vector3.ONE*(.32+.055*sin(run.elapsed*25.))
	node.look_at(target,Vector3.UP if absf(dir.y)<.98 else Vector3.RIGHT)
	for i in 3:
		var bead := _bubble(node)
		var angle: float = run.elapsed*17.+i*2.4
		bead.position = Vector3(cos(angle)*.58,sin(angle)*.58,.28+i*.34)
		bead.scale = Vector3.ONE*(.28-.054*i)
	shots.append({"node":node,"dir":dir,"left":RANGE})
	run.sound.play_at("splash_small",origin,-10.)
	run.island_event.emit(&"claw_bubble",{"uid":owner_id,"from":origin})


func _sweep() -> void:
	var at := Melee.origin(run.body.position,aim)
	if _targets(at,at+aim*ARC,aim,true):
		run.body.trigger_melee_hitstop(true)
		run.art.splash(self,at+aim*1.1,"ffca54",1.4)
	run.island_event.emit(&"claw_sweep",{"uid":owner_id,"from":at})


func _touches(p: Vector3,q: Vector3,dir: Vector3,at: Vector3,r: float,sweep: bool) -> bool:
	if sweep:
		var delta := at-p
		if delta.length()>ARC+r or absf(delta.y)>2.3 or delta.normalized().dot(dir)<.36:
			return false
	elif Geometry3D.get_closest_point_to_segment(at,p,q).distance_to(at)>r+.18:
		return false
	return run.ray(p,at).is_empty()


func _targets(p: Vector3,q: Vector3,dir: Vector3,sweep: bool) -> bool:
	var power := SWEEP_POWER if sweep else BUBBLE_POWER
	var d = run.duel
	if d.kind>=0:
		var at: Vector3 = d.actor.position+Vector3.UP*(.72 if d.kind==0 else 1.12)
		if not _touches(p,q,dir,at,.8 if d.kind==0 else 1.5,sweep):
			return false
		d.claw_hit(at,power)
		return true
	var touched := false
	for f in run.angling.creatures:
		if f.hp>0 and _touches(p,q,dir,f.node.position+Vector3.UP*.24,.42,sweep):
			run.angling.damage_catch(f,power)
			touched = true
			if not sweep: return true
	var tide = run.tides
	if tide.stage==tide.Stage.ROAM:
		var center: Vector3 = tide.crab.position+Vector3.UP*1.12
		if _touches(p,q,dir,center,1.5,sweep) and tide.provoke_hit():
			# The shared opening hit already dealt damage. Do not hit the
			# newly transferred actor again with this sweep or bubble.
			touched = true
			if not sweep: return true
	for i in run.fauna._sites.size():
		var site = run.fauna._sites[i]
		if site.health>0 and site.root.is_visible_in_tree() and _touches(p,q,dir,site.root.position+Vector3.UP*.32,.42,sweep):
			run.fauna.strike_animal(i,power,not sweep)
			touched = true
			if not sweep: return true
	for den in run.life.dens:
		if not den.guiding and den.who.is_visible_in_tree() and _touches(p,q,dir,den.who.position+Vector3.UP*.31,.35,sweep):
			run._hit_wildlife(den,-1)
			touched = true
			if not sweep: return true
	return touched

