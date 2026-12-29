extends RefCounted

var run
var stance := preload("island_stance.gd").new()
var arms := preload("res://assets/角色/fishing_arms.gd").new()
var view := preload("res://assets/角色/fishing_viewmodel.gd").new()
var time := -1.
var rate := 1.
var last := -1.
var combo := -1
var closed: Array[Node3D] = []
var resolved := false
var queued := false
var aim := Vector3.FORWARD
var nearest := INF
var target: Callable
var point: Vector3


func setup(host) -> void:
	run = host
	run.body.avatar.skeleton.add_child(stance)
	run.body.avatar.skeleton.add_child(arms)
	run.cam.add_child(view)
	view.build(run.body.avatar.skin_color,run.body.avatar.outfit_color)
	for side in [1.,-1.]:
		closed.append(_make_fist(side))
	cancel()


func _make_fist(side: float) -> Node3D:
	var pivot := Node3D.new()
	view.add_child(pivot)
	# One continuous wrist-to-knuckle surface. The fingers curl underneath.
	var rings := []
	for r in [[-.079,.034,.031,.0],[-.042,.042,.035,.0],[-.016,.054,.043,-.004],[.029,.061,.049,-.009],[.052,.059,.046,-.011],[.068,.05,.034,-.012],[.075,.035,.018,-.013]]:
		rings.append({"y":r[0],"rx":r[1],"rz":r[2],"ox":0.,"oz":r[3]})
	view._attach_mesh(pivot,view._build_loft_mesh(rings,16,true,true,view._skin_mat))
	for i in 5:
		var bulb := SphereMesh.new()
		bulb.material = view._skin_mat
		var part := view._attach_mesh(pivot,bulb)
		if i==4:
			part.scale = Vector3(.047,.042,.087)
			part.position = Vector3(-side*.043,.009,-.034)
			part.rotation.y = -.48*side
		else:
			part.scale = Vector3(.032,.063,.048)
			part.position = Vector3(side*(i-1.5)*.025,.042-.003*i,-.039+.003*i)
	return pivot


func _show_fists(value: bool) -> void:
	for i in 2:
		closed[i].visible = value
		view._hands[i].visible = not value


func cancel() -> void:
	queued = false
	stance.crouch = 0.
	stance.roll = 0.
	arms.influence = 1.
	time = -1.
	stance.active = false
	arms.active = false
	view.hide()


func start(speed: float) -> void:
	queued = false
	combo = 0 if run.elapsed-last>=.8 else (combo+1)%3
	last = run.elapsed
	rate = speed
	time = 0.
	resolved = false
	aim = -run.cam.basis.z
	run.tone(172,.09)


func tick(dt: float) -> void:
	stance.surf = run.water.board_progress() if run.ride else -1.
	if run.ride and time<0.:
		stance.active = true
		var spread := sin(stance.surf*PI)
		arms.active = true
		arms.use_right_hand = not run.bag.held()
		arms.left_grip = run.body.avatar.to_global(Vector3(-.59-.18*spread,.94+.42*spread,-.19))
		arms.right_grip = run.body.avatar.to_global(Vector3(.58+.16*spread,.89+.32*spread,.14))
		view.hide()
		return
	var both: bool = not run.vehicles.mounted or not run.vehicles.can_use_item()
	arms.use_right_hand = both
	view._forearms[0].visible = both
	if run.vehicles.mounted:
		_show_fists(false)
		view._hands[0].visible = both
		var bike: Node3D = run.vehicles.bike
		stance.active = true
		stance.riding = true
		stance.turn = clampf(angle_difference(run.body.avatar.rotation.y,bike.rotation.y),-.3,.3)
		stance.flex = move_toward(stance.flex,.36 if not run.body.is_on_floor() else (.18 if run.vehicles.boosting else .08),dt*2.8)
		arms.active = true
		arms.right_grip = bike.to_global(Vector3(.26,1.21,-.335))
		arms.left_grip = bike.to_global(Vector3(-.26,1.21,-.335))
		view.visible = run.body.first_person
		if view.visible:
			if both:
				view.pose(run.cam.to_local(arms.right_grip),run.cam.to_local(arms.left_grip))
			else:
				view.pose_left_grip(run.cam.to_local(arms.left_grip))
		return
	if time<0. or run.busy() or run.bag.held() or run.skiff.mode==2 or run.life.health<=0. or run.life.eating>=0.:
		cancel()
		return
	if queued and run.elapsed>=run.last_strike:
		queued = false
		run._strike()
	time += dt*rate
	var age: float = run.elapsed-last
	if age>=.8:
		cancel()
		return
	var relax := smoothstep(.62,.8,age)
	arms.influence = 1.-relax
	if time>=.4:
		aim = -run.body.avatar.global_basis.z
	stance.crouch = 0.
	var reach := smoothstep(.06,.16,time)*(1.-smoothstep(.19,.39,time))
	_show_fists(true)
	var right := combo!=1  # Right straight, left straight, right uppercut.
	var side := 1. if right else -1.
	stance.active = true
	stance.riding = false
	stance.turn = side*(.28*reach-.10*sin(PI*minf(time/.4,1.)))
	var guard := Vector3(-side*.20,-.18-.32*relax,-.385)
	var hand := Vector3(-guard.x,guard.y,guard.z).lerp(Vector3(side*.068,-.115,-.78),reach)
	var elbow := Vector3(.69,-.72,-.24)
	var world_hand := hand
	stance.roll = 0.
	if combo==2:
		# Wind out beside the hip, sweep under the target and curl back over the shoulder.
		var load_up := smoothstep(0.,.095,time)
		var drive := smoothstep(.095,.222,time)
		var reset := smoothstep(.23,.398,time)
		var coil := load_up*(1.-drive)
		reach = drive*(1.-reset)
		var start := Vector3(.2,guard.y,-.385)
		var arc := clampf((time-.095)/.127,0.,1.)
		var low := Vector3(.41,-.35,-.65)
		hand = start.lerp(low,load_up)
		world_hand = start.lerp(Vector3(.55,-.53,-.06),load_up)
		if time>.095:
			hand = low.bezier_interpolate(Vector3(.48,-.49,-.96),Vector3(.12,.02,-.96),Vector3(.105,.205,-.57),arc)
			world_hand = Vector3(.55,-.53,-.06).bezier_interpolate(Vector3(.65,-.73,-.73),Vector3(.12,-.02,-1.04),Vector3(.06,.34,-.35),arc)
		var recover := Vector3(.32,-.015,-.43)
		hand = hand.bezier_interpolate(hand,recover,start,reset)
		world_hand = world_hand.bezier_interpolate(world_hand,recover,start,reset)
		elbow += Vector3(.105,-.075,-.14)*coil
		elbow = elbow.lerp(Vector3(.16,-.32,-.56),reach)
		stance.crouch = coil
		stance.roll = -.24*coil+.21*reach
		stance.turn = -.51*coil+.69*reach
	view.visible = run.body.first_person
	if view.visible:
		view.pose(hand if right else guard,guard if right else hand)
		if combo==2:
			# Bring the elbow under the fist instead of reaching from the far right.
			view._pose_arm(0,elbow,hand)
		for i in 2:
			closed[i].transform = view._hands[i].transform
			view._hands[i].hide()
		if combo==2:
			closed[0].rotate_object_local(Vector3.UP,-1.35*reach)
	arms.active = true
	var chest: Vector3 = run.body.position+Vector3.UP*1.21
	var basis := Basis.looking_at(aim)
	var fist := chest+basis*(world_hand+Vector3.UP*.26)
	var other := chest+basis*(guard+Vector3.UP*.26)
	arms.right_grip = fist if right else other
	arms.left_grip = other if right else fist
	if time>=(.14 if combo==2 else .10) and time<(.21 if combo==2 else .20) and not resolved:
		_sweep()


func _candidate(center: Vector3, radius: float, hit: Callable) -> void:
	var origin: Vector3 = run.body.position+Vector3.UP*1.1
	var delta := center-origin
	var distance := maxf(0.,delta.length()-radius)
	if distance>1.6 or distance>=nearest or delta.normalized().dot(aim)<cos(deg_to_rad(40.)):
		return
	var surface := origin+delta.normalized()*distance
	if distance>.001 and not run.ray(origin,surface).is_empty():
		return
	nearest = distance
	point = surface
	target = hit


func _sweep() -> void:
	nearest = INF
	target = Callable()
	var d = run.duel
	if d.kind in [0,1] and d._targetable():
		var at: Vector3 = d.actor.position+Vector3.UP*(.72 if d.kind==0 else 1.12)
		_candidate(at,.8 if d.kind==0 else 1.5,d.claw_hit.bind(at,8.))
		if d.kind==1 and d.combat and d.combat.player:
			var general = d.combat.player
			for i in general.minions.size():
				_candidate(general.minions[i].node.position+Vector3.UP*.2,.35,general._pop_minion.bind(i))
	for fish in run.angling.creatures:
		if fish.hp>0:
			_candidate(fish.node.position+Vector3.UP*.24,.42,run.angling.damage_catch.bind(fish,8))
	var tide = run.tides
	if tide.stage==tide.Stage.ROAM and d.kind<0:
		_candidate(tide.crab.position+Vector3.UP*1.12,1.5,tide.provoke_hit.bind(8.))
	for i in run.fauna._sites.size():
		var site = run.fauna._sites[i]
		if site.health>0 and site.root.is_visible_in_tree():
			_candidate(site.root.position+Vector3.UP*.32,.42,run.fauna.strike_animal.bind(i,8,false))
	for den in run.life.dens:
		if not den.guiding and den.who.is_visible_in_tree():
			_candidate(den.who.position+Vector3.UP*.31,.35,run._hit_wildlife.bind(den,-1,false))
	if target.is_valid():
		resolved = true
		target.call()
		target = Callable()
		run.art.splash(run,point,"ffcb82",.5)
		run.tone(96,.07)
