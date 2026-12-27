extends "boss_director.gd"
## A tide can run while another encounter owns the HUD. Its clock and actor
## therefore live under IslandTides, independent of the player's duel.
var Phase: Dictionary
var actor: Node3D
var clock := 0.
var span := 1.
var text := ""
var lock := Vector3.ZERO
var ring: Node3D
var route := PackedVector3Array()
var travel := PackedFloat32Array()


func channel() -> StringName:
	return &"crab_passage"


func _flat_player(at: Vector3) -> Vector3:
	return at+Vector3.FORWARD


func stage(_phase: int, seconds: float, title: String) -> void:
	clock = 0.
	span = seconds
	text = title
	segment += 1
	if player.mode in ["wade","ebb"]:
		var from: Vector3 = player.water if player.mode=="wade" else player.origin
		var to: Vector3 = player.bank if player.mode=="wade" else player.water
		_route(from,to)
		span = maxf(seconds,travel[-1]/3.75)
	record("分段",title)


func begin(host, exiting: bool) -> void:
	run = host
	duel = self
	Phase = run.Duel.Phase
	var tide = run.tides
	actor = tide.crab
	move_id = "ebb" if exiting else ("sea" if tide.offshore else "rise")
	cues = Signals.new()
	add_child(cues)
	cues.setup(run)
	player = General.new()
	player.bind(self)
	player.paid = tide.manual
	player.far = tide.offshore
	player.water = tide.start
	player.bank = tide.bank
	if exiting:
		var here := actor.position
		var ground: Vector3 = cues.ground(here)
		player.mode = "falling" if here.y>ground.y+.2 else "rest"
		if player.mode=="rest":
			actor.position = ground
		player.disengage(tide.stage==tide.Stage.RETURNING)
	else:
		player.begin_move(move_id)
		if not player.paid:
			span = 5.


func _clear_line(a: Vector3, b: Vector3) -> bool:
	var arm := (b-a).slide(Vector3.UP).normalized().cross(Vector3.UP)*.75
	for side in [Vector3.ZERO,arm,-arm]:
		var delta: Vector3 = side+Vector3.UP*.85
		if run.ray(a+delta,b+delta):
			return false
	return true


func _route(a: Vector3, b: Vector3) -> void:
	# Search around solid obstacles before committing to the next shore segment.
	# Route length is measured along the path so detours do not change walking speed.
	route = PackedVector3Array([a])
	travel = PackedFloat32Array([0.])
	var step_count := ceili(a.distance_to(b)/.65)
	var axis := (b-a).slide(Vector3.UP).normalized()
	var lateral := axis.cross(Vector3.UP)
	for i in range(1,step_count):
		var goal := a.lerp(b,float(i)/step_count)
		var last := route[-1]
		var best := Vector3.INF
		var cost := INF
		for offset in [0.,.74,-.74,1.48,-1.48,2.22,-2.22,3.,-3.,4.,-4.]:
			var candidate: Vector3 = cues.ground(goal+lateral*offset)
			if absf(candidate.y-last.y)>.59 or not _clear_line(last,candidate):
				continue
			var score := last.distance_to(candidate)+absf(offset)*.26
			if score<cost:
				best = candidate
				cost = score
			if offset==0. and score<.81:
				break
		if best.is_finite():
			travel.append(travel[-1]+last.distance_to(best))
			route.append(best)
	travel.append(travel[-1]+b.distance_to(route[-1]))
	route.append(b)


func route_point(_a: Vector3, _b: Vector3, t: float) -> Vector3:
	var distance := travel[-1]*t
	var i := clampi(travel.bsearch(distance),1,travel.size()-1)
	return route[i-1].lerp(route[i],(distance-travel[i-1])/maxf(.0001,travel[i]-travel[i-1]))


func tick(dt: float) -> void:
	if finished:
		return
	elapsed += dt
	clock += dt
	cues.tick(dt)
	player.tick_ghost(dt)
	player.step(dt,clampf(clock/span,0.,1.))


func finish() -> void:
	finished = true


func close() -> void:
	stop_impact()
	player.release()
	hide()
	queue_free()
