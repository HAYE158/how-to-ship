extends RefCounted
## One physical path for practice and live play. The director resolves hits.
const UP := Vector3.UP
const GOAL := 12
const ROLL_LIMIT := 10.
var stun_arc_time := -1.
const MAX_HITS := 2
var roll_time := 0.
var wall_hits := 0
var hits := 0
var overlapping := false
var high := {}
var score_on_top := false
var fallback := {}
var arc := {}
var mark: Node3D
var rng := RandomNumberGenerator.new()
const PAW_REACH := 2.9
const PAW_STOP := 1.85
const PAW_WINDUP := .30
const PAW_FOLLOWUP_WINDUP := .10
const PAW_LIMIT := 3
const PAW_REST := .8
var paw_count := 0
var left_paw := false
const SPEED := 12.8
const BALL_SPEED := 16.0
var show
var d
var actor: Node3D
var fx
var form: Node3D
var quills: Array[Node3D] = []
var stars: Array[Node3D] = []
var spikes: Array[Dictionary] = []
var heading := Vector3.RIGHT
var rolling := false
var bumps := 0
var legs := 0
var spin := 0.
var free_travel := 20.
const SHORT_DASH := .32
const LONG_DASH := 1.65
var dust_delay := 0.
var locked := false
var wall_lock := false
var mode := ""
var sequence := 0


func start(owner, id: String) -> void:
	show = owner
	d = show.duel
	fx = show.cues
	actor = d.actor
	form = actor.get_child(0).get_node("Form")
	if id!="live":
		actor.position = d.MOUNTAIN - Vector3.RIGHT*3.9
	if id in ["wall","bare","ball"]:
		heading = (show.arena.targets[0]-d.MOUNTAIN).normalized()
		actor.position = d.MOUNTAIN - heading*3.9
	if id!="live":
		actor.rotation.y = atan2(-heading.x,-heading.z)
	for i in 11:
		var quill: Node3D = show.run.art.anchor(fx)
		show.run.art.shape(quill,UP*.32,Vector3(.17,.72,.17),"382637",2)
		show.run.art.shape(quill,UP*.62,Vector3(.084,.34,.084),"ffca54",2)
		quills.append(quill)
	for i in 5:
		var star: Node3D = show.run.art.anchor(fx)
		for j in 5:
			var angle := j*TAU/5.
			show.run.art.shape(star,UP.rotated(Vector3.BACK,angle)*.085,Vector3(.112,.2,.065),"ffca54",2,angle)
		star.hide()
		stars.append(star)
	if id in ["spike","ball"]:
		_drop(d.MOUNTAIN+heading*1.22,true)
	if id == "ball":
		_drop(d.MOUNTAIN+Vector3(1.,0,3.3),true)
	rolling = show.half
	if id!="live":
		_tell()


func cancel_attack() -> void:
	for cue in [mark]:
		if is_instance_valid(cue):
			cue.hide()
			cue.queue_free()
	mark = null
	locked = false
	arc = {}
	fallback = {}
	score_on_top = false
	high = {}
	roll_time = 0.
	stun_arc_time = -1.
	wall_hits = 0
	hits = 0
	overlapping = false
	bumps = 0


func begin_chain(allow_paw := false) -> void:
	cancel_attack()
	paw_count = 0
	legs = 0
	spin = 0.
	free_travel = 20.
	rolling = show.half
	if rolling or not allow_paw or not try_paw():
		_tell()


func _paw_reaches() -> bool:
	var at: Vector3 = actor.position
	var foot: Vector3 = show.run.body.position
	var offset := (foot-at).slide(UP)
	return offset.length()<=PAW_REACH and absf(foot.y-at.y)<1.1 and (offset.length()<.1 or heading.dot(offset.normalized())>=.45) and show.run.ray(at+UP*.78,foot+UP*.78).is_empty()


func try_paw(left := false) -> bool:
	heading = actor.position.direction_to(d._flat_player(actor.position))
	if not _paw_reaches():
		return false
	left_paw = left
	actor.rotation.y = atan2(-heading.x,-heading.z)
	mode = "paw"
	var windup := PAW_WINDUP if paw_count==0 else PAW_FOLLOWUP_WINDUP
	show.stage(d.Phase.TELL,windup,"抬左爪 · 横扫" if left_paw else "抬右爪 · 横扫")
	return true


func _swipe() -> void:
	paw_count += 1
	mode = "swipe"
	show.stage(d.Phase.STRIKE,.38,"前爪横扫")
	var center := actor.position+UP*.8
	var right := heading.cross(UP)
	for i in 3:
		var pts := PackedVector3Array()
		var uv := PackedVector2Array()
		for row in 2:
			for j in 17:
				var a := lerpf(-1.1,1.1,j/16.)
				var width := .004+.055*sin(PI*j/16.)
				var tilt := sin(a)*(-.1 if left_paw else .1)
				pts.append(Vector3(sin(a),cos(a),tilt)*(PAW_REACH*.89-(2-i)*.13-row*width))
				uv.append(Vector2(j/16.,row))
		var trail: MeshInstance3D = fx._grid(1,16,pts,uv,fx._light("ffdb86",.8))
		trail.transform = Transform3D(Basis(right,heading,UP),center+UP*(i-1)*.13)
		var sweep := trail.create_tween()
		sweep.tween_property(trail,"scale",Vector3.ONE*1.12,.19)
		sweep.parallel().tween_property(trail,"transparency",1.,.19)
		sweep.tween_callback(trail.queue_free)
	if _paw_reaches():
		show.predict("前爪横扫",actor.position)


func _tell() -> void:
	mode = "tell"
	locked = false
	show.stage(d.Phase.TELL,1.56 if legs==0 else .30,"蜷成一团" if rolling else "刨土 · 瞄准")
	show.run.sound.play_at("badger",actor.position)


func transition() -> void:
	begin_chain()


func _drop(pos: Vector3, planted: bool) -> void:
	sequence += 1
	if not planted:
		show.record("掉刺",str(sequence),pos)
	if spikes.size()>=12:
		var oldest: Dictionary = spikes.pop_front()
		oldest.node.hide()
		oldest.node.queue_free()
	var root: Node3D = show.run.art.anchor(fx,pos)
	var art = show.run.art
	var tip: Node3D = art.anchor(root)
	art.shape(tip,UP*.58,Vector3(.39,1.34,.39),"402452",2)
	art.shape(tip,UP*1.09,Vector3(.151,.58,.151),"d5ff68",2)
	for i in [-1.,1.]:
		art.shape(tip,Vector3(.155*i,.37,0),Vector3(.146,.63,.146),"9857af",2,-.45*i)
	var ring: Node3D = art.circle(root,UP*.08,.52,"c8ef62")
	var bubbles: Array[Node3D] = []
	for i in 6:
		bubbles.append(art.shape(root,Vector3.ZERO,Vector3.ONE*.092,"b6e85e"))
	spikes.append({"id":sequence,"node":root,"tip":tip,"ring":ring,"bubbles":bubbles,
		"start":actor.position+UP,"age":1. if planted else 0.,"active":planted,"armed":planted,"inside":false})


func _poison(dt: float) -> void:
	for s in spikes:
		s.age += dt
		var p: Vector3 = s.node.position
		var t := clampf(s.age/.45,0.,1.)
		s.tip.position = (s.start-p)*(1.-t)+UP*sin(t*PI)*1.23
		s.tip.rotation.x = TAU*t
		if t>=1. and not s.active:
			s.active = true
			show.run.sound.play_at("crack",p)
			show.record("落刺",str(s.id),p)
		s.ring.visible = s.active
		for i in s.bubbles.size():
			var v := fmod(s.age*1.32+i*.37,1.)
			s.bubbles[i].visible = s.active
			s.bubbles[i].position = Vector3(.34*cos(i*2.),v*.86,.34*sin(i*2.))
			s.bubbles[i].scale = Vector3.ONE*(.11-.086*v)
		if not s.active:
			continue
		if actor.position.distance_to(p)>2.25:
			s.armed = true
		var inside: bool = show.in_disc(p,.52,show.run.body.position)
		if inside and not s.inside:
			show.predict("毒刺 · 中毒",p,false)
		s.inside = inside


func clear_spikes() -> void:
	for s in spikes:
		s.node.hide()
		s.node.queue_free()
	spikes.clear()
	show.record("清刺","OP")


func defeat() -> void:
	clear_spikes()
	cancel_attack()
	mode = "down"
	show.record("取消","击败")
	show.stage(d.Phase.DEFEATED,1.24,"模拟击败")


func _sweep(travel: Vector3) -> Dictionary:
	var result: Dictionary = show.arena.sweep(actor.position,travel,rolling)
	var distance := travel.length()
	var front: float = 0. if rolling else show.arena.NOSE
	var reach := 1.12 if rolling else .79
	for s in spikes:
		if not s.active or not s.armed:
			continue
		var delta: Vector3 = (s.node.position-actor.position).slide(UP)
		var along := delta.dot(heading)
		var h2 := reach*reach - (delta-heading*along).length_squared()
		if h2<0. or along<0.:
			continue
		var hit := maxf(0.,along-sqrt(h2)-front)/distance
		if hit <= 1. and hit < result.get("fraction",2.):
			result = {"fraction":hit, "spike":s, "point":s.node.position}
	return result


func _ready_to_stun() -> bool:
	return bumps>=GOAL or roll_time>=ROLL_LIMIT


func _stun() -> void:
	# An airborne timeout opens the weak window now. Finish only the motion.
	stun_arc_time = d.clock if mode in ["climb","return"] and d.clock<d.span else -1.
	mode = "stun"
	show.stage(d.Phase.OPEN,4.29 if show.half else 2.86,"晕头转向")
	d.ring.position = actor.position+UP*.09
	d.ring.scale = Vector3.ONE*1.89


func _contact(a: Vector3, b: Vector3) -> void:
	# Test the moving ball against the player's upright capsule, including on the arc.
	var foot: Vector3 = show.run.body.position
	var lift := UP*.90
	var centre := Geometry3D.get_closest_point_to_segment(foot+lift,a+lift,b+lift) if not a.is_equal_approx(b) else b+lift
	var nearest := foot+UP*clampf(centre.y-foot.y,.34,1.43)
	var radius := 1.12 if rolling else .98
	var touching: bool = centre.distance_to(nearest)<=radius and show.run.ray(centre,nearest).is_empty()
	if touching and not overlapping and hits<(MAX_HITS if rolling else 1):
		if d.grace<=0. and show.run.burst<=0.:
			hits += 1
		show.predict("弹球" if rolling else "冲锋",b,false)
	overlapping = touching


func _score(thorn: bool, point: Vector3) -> void:
	bumps += 2 if thorn and rolling else 1
	if not thorn:
		wall_hits += 1
	wall_lock = not thorn
	var label := "碎刺" if thorn else "撞岩"
	show.record(label,str(bumps),point)
	show.status = label + (" · %d / %d" % [bumps,GOAL] if rolling else " · 眩晕")
	fx.grains(point+UP*.12,.22,3.5,false,96)
	show.run.art.splash(fx,point+UP*.26,"ceff78" if thorn else "ffe9a4",3.6)
	show.run.sound.play_at("crack" if thorn else "thump",point,-1.,14.)


func _launch(at: Vector3) -> bool:
	var top: Vector3 = show.arena.summit(at)
	if not top.is_finite():
		return false
	arc = show.arena.plan_arc(actor.position,top,show.run.body)
	if arc.is_empty():
		return false
	# An ascent is only legal if there is a clear return to the platform.
	fallback = _landing(top,d.MOUNTAIN)
	if fallback.is_empty():
		arc = {}
		return false
	mode = "climb"
	d.lock = top
	high = {}
	show.stage(d.Phase.STRIKE,arc.duration,"卷身跃岩")
	show.record("跃岩","起跳",top)
	return true


func _landing(start: Vector3, goal: Vector3) -> Dictionary:
	var floor_hit: Dictionary = show.run.ray(goal+UP,goal-UP)
	if floor_hit.is_empty() or floor_hit.normal.y<.7:
		return {}
	return show.arena.plan_arc(start,floor_hit.position,show.run.body)


func _return_tell() -> void:
	var target: Vector3 = show.run.body.position
	var aim := rng.randf()<.7
	var offset: Vector3 = (target-d.MOUNTAIN).slide(UP).limit_length(6.25)
	if not aim:
		offset = Vector3.RIGHT.rotated(UP,rng.randf_range(0.,TAU))*rng.randf_range(2.,6.)
	# Try the chosen point, then shorter offsets toward the clear central platform.
	arc = fallback
	for scale in [1.,.65,.3]:
		var candidate := _landing(actor.position,d.MOUNTAIN+offset*scale)
		if not candidate.is_empty():
			arc = candidate
			break
	d.lock = arc.points[-1]
	heading = (d.lock-actor.position).slide(UP).normalized()
	actor.rotation.y = atan2(-heading.x,-heading.z)
	show.record("回滚", "瞄准" if aim else "场内",d.lock)
	if rolling:
		mode = "return"
		show.stage(d.Phase.STRIKE,arc.duration,"回滚")
		return
	mode = "bank"
	show.stage(d.Phase.STRIKE,.62,"蓄力回滚")
	mark = show.run.art.circle(fx,d.lock+UP*.09,1.12,"ffad37")


func _fly(t: float) -> void:
	var points: PackedVector3Array = arc.points
	var index := t*(points.size()-1)
	var start := actor.position
	var end := points[floori(index)].lerp(points[ceili(index)],fmod(index,1.))
	actor.position = end
	if mode=="stun":
		d.ring.position = end+UP*.09
		if t>=1.:
			stun_arc_time = -1.
		return
	spin -= start.distance_to(end)
	if mode=="descend":
		if t>=1.:
			show.finish()
		return
	_contact(start,end)
	if show.finished or t<1.:
		return
	if mode=="climb":
		if score_on_top:
			score_on_top = false
			_score(false,end)
		show.record("跃岩","触顶")
		if rolling and _ready_to_stun():
			_stun()
			return
		_return_tell()
		return
	if rolling:
		_drop(end,false)
	elif mark:
		mark.queue_free()
		mark = null
	free_travel = 20.
	show.record("回滚","落地")
	fx.grains(end,.5,2.,false,56)
	if not rolling:
		# A planned return lands on the platform, not against a wall.
		if show.pending:
			show.finish()
		else:
			_tell()
	elif _ready_to_stun():
		_stun()
	else:
		mode = "run"
		show.stage(d.Phase.STRIKE,8.,"疯狂弹球")


func _run(dt: float) -> void:
	if rolling and _ready_to_stun():
		_stun()
		return
	if not high.is_empty() and (actor.position-high.position).slide(UP).length()<3.85:
		if _launch(high.position):
			score_on_top = rolling
			return
	var distance := (BALL_SPEED if rolling else SPEED)*dt
	for n in 5:
		if distance<.0001:
			break
		var a := actor.position
		var hit := _sweep(heading*distance)
		var step_len: float = distance*hit.get("fraction",1.)
		actor.position += heading*step_len
		distance -= step_len
		free_travel += step_len
		spin -= step_len
		_contact(a,actor.position)
		if show.finished:
			return
		if hit.is_empty():
			break
		var thorn := hit.has("spike")
		if thorn:
			hit.spike.node.hide()
			hit.spike.node.queue_free()
			spikes.erase(hit.spike)
		else:
			var normal: Vector3 = hit.normal.slide(UP).normalized()
			actor.position += normal*.064
			heading = heading.bounce(normal).normalized()
			if free_travel < .9:
				continue
			free_travel = 0.
		# A close takeoff can reach the rock face before the proximity check.
		if not rolling and not thorn and not high.is_empty() and _launch(high.position):
			return
		_score(thorn,hit.point)
		if thorn and d.combat==show:
			d.badger_self_hit(hit.point)
			if show.finished:
				return
		if rolling and _ready_to_stun():
			_stun()
			return
		if thorn:
			if not rolling:
				_stun()
				return
			continue
		if not rolling:
			_stun()
			return
		if not high.is_empty() and _launch(high.position):
			return
		if wall_hits%2==0:
			var rock := instance_from_id(hit.id) as Node3D
			if rock and _launch(rock.global_position):
				return
	var rel: Vector3 = actor.position-d.MOUNTAIN
	if rolling:
		# A gap has no impact. Bank toward an opposite outcrop and roll on.
		if (rel.length()>7.4 and heading.dot(rel)>0. and show.arena.sweep(actor.position,heading*3.,true).is_empty()) or d.clock>=d.span:
			var next: Vector3 = show.arena.targets[0]
			for goal: Vector3 in show.arena.targets:
				if goal.distance_squared_to(actor.position)>next.distance_squared_to(actor.position):
					next = goal
			heading = actor.position.direction_to(next)
			d.clock = 0.
			show.record("转向","缺口")
		actor.rotation.y = atan2(-heading.x,-heading.z)
	elif mode=="short":
		if d.clock>=d.span:
			_tell()
	elif (rel.length()>8.6 and heading.dot(rel)>0.) or d.clock>=d.span:
		# Alternate a direct reacquisition and an oblique dash to break gap-to-gap loops.
		if legs%2==1:
			show.record("转向","再冲")
			_tell()
		else:
			var inward := -rel.slide(UP).normalized()
			if inward.is_zero_approx():
				inward = -heading
			heading = inward.rotated(UP,.85 if rng.randf()<.5 else -.85)
			actor.rotation.y = atan2(-heading.x,-heading.z)
			high = {}
			hits = 0
			mode = "short"
			show.stage(d.Phase.STRIKE,SHORT_DASH,"斜向短冲")
			show.record("转向","短冲")


func _pose(dt: float, t: float, approach_speed := 0.) -> void:
	var gait = d.gait
	var moving := mode in ["run","short","climb","return"]
	var speed := (BALL_SPEED if rolling else SPEED) if moving else approach_speed
	gait.step(dt,gait.State.CHASE if speed>.1 else gait.State.IDLE,speed,0.,show.elapsed)
	var curl := 0.
	if rolling and mode not in ["paw","swipe"]:
		curl = smoothstep(.1,.87,t) if mode=="tell" else (1. if moving else 1.-smoothstep(0.,.23,t))
	var sink := smoothstep(0.,.21,t) if mode in ["stun","down"] else 0.
	var press := sin(t*PI)*.14 if mode=="tell" else 0.
	var pitch := spin if moving else lerp_angle(spin,0.,1.-curl)
	if mode in ["climb","bank","return"]:
		curl = 1.
		pitch = spin
		if mode=="bank":
			pitch = lerp_angle(spin,0.,smoothstep(0.,.55,t))
			press = sin(t*PI)*.19
	elif not rolling:
		pitch = -.18*press/.14
	var scale := Vector3(1.+curl*.32,1.+curl*.29-sink*.31-press,1.-curl*.48)
	var basis := Basis(Vector3.RIGHT,pitch)*Basis.from_scale(scale)
	var pivot := UP*.76
	var base: Transform3D = d.model_rest
	actor.get_child(0).transform = Transform3D(basis,pivot+UP*(curl*.24-sink*.36-press*.37)-basis*pivot)*base
	form.get_node("ShortTail").rotation.x += .62*press/.14+curl
	form.get_node("HeadGroup").rotation.x -= curl*1.2 + sink*.36
	for hip in form.get_node("ShortLegsAndPaws").get_children():
		var front := "Front" in hip.name
		var sign_dir := 1. if "Left" in hip.name else -1.
		hip.rotation.x += (1. if front else -1.)*(curl*1.15-sink*.84)
		if mode=="tell" and front:
			hip.rotation.x += sign_dir*.73*sin(show.elapsed*18.)
		if mode=="stun" and wall_lock and not front:
			hip.rotation.x += sign_dir*sin(t*48.)*.84*(1.-t)
	if mode in ["paw","swipe"]:
		var raise := smoothstep(0.,.8,t) if mode=="paw" else 1.-smoothstep(.15,.9,t)
		var sweep := -raise if mode=="paw" else lerpf(-1.,1.,smoothstep(0.,.38,t))*raise
		if left_paw:
			sweep = -sweep
		var paw := form.get_node("ShortLegsAndPaws/FrontLeftHip" if left_paw else "ShortLegsAndPaws/FrontRightHip") as Node3D
		paw.rotation.x += raise*1.28
		paw.rotation.y += sweep*.93
		actor.get_child(0).rotate_y(-sweep*.43)
		form.get_node("HeadGroup").rotation.x -= raise*.2
	for i in quills.size():
		var q := quills[i]
		var k := i/10.
		var x := sin(i*2.4)*.38
		q.position = actor.to_global(basis*(Vector3(x,1.13-.19*curl,.87-k*1.22)-pivot)+pivot+UP*(.24*curl-sink*.36-press*.37))
		q.basis = actor.basis * Basis(Vector3.RIGHT,pitch+.67)*Basis(Vector3.BACK,-x)
		var grow := smoothstep(k*.58,k*.58+.32,t) if mode=="tell" else 1.
		q.visible = sink<.89
		q.scale = Vector3.ONE*(.05+.89*grow*(1.-sink)*(1.-.61*curl))
	for i in stars.size():
		var star := stars[i]
		star.visible = mode=="stun" or (moving and rolling and i<bumps)
		var a: float = show.elapsed*4.2+i*TAU/stars.size()
		star.position = actor.position+Vector3(cos(a)*.91,1.72+.13*sin(3*a)+curl*.78,sin(a)*.91)
		star.quaternion = show.run.cam.quaternion


func step(dt: float,t: float) -> void:
	if rolling and mode in ["run","climb","bank","return"]:
		roll_time += dt
		if roll_time>=ROLL_LIMIT-.000001:
			roll_time = ROLL_LIMIT
			if mode in ["climb","return"] and t>=1.:
				actor.position = arc.points[-1]
			_stun()
			t = 0.
	dust_delay -= dt
	if mode in ["run","short","tell"] and dust_delay<=0.:
		fx.grains(actor.position-heading*.78+UP*.13,.35,1.67,false,27)
		dust_delay = .13
	match mode:
		"paw":
			if t>=1.:
				_swipe()
		"swipe","paw_rest":
			if t>=1.:
				if show.pending:
					show.finish()
				elif paw_count>=PAW_LIMIT:
					paw_count = 0
					mode = "paw_rest"
					show.stage(d.Phase.RECOVER,PAW_REST,"收爪 · 喘息")
				elif not try_paw(not left_paw):
					_tell()
		"tell":
			var aim: Vector3 = d._flat_player(actor.position)
			if t<.72:
				heading = actor.position.direction_to(aim)
				actor.rotation.y = lerp_angle(actor.rotation.y,atan2(-heading.x,-heading.z),minf(1.,dt*(8. if legs==0 else 20.)))
				d.lock = aim
			elif not locked:
				# The commit stays at the same moment; only the ground lane is gone.
				locked = true
				high = show.arena.support(show.run.body.position)
				if not high.is_empty():
					d.lock = high.position
					heading = (d.lock-actor.position).slide(UP).normalized()
				show.record("锁定","弹球" if rolling else "冲锋",d.lock)
				_drop(actor.position,false)
				hits = 0
				overlapping = false
			if t>=1.:
				legs += 1
				mode = "run"
				show.stage(d.Phase.STRIKE,8. if rolling else LONG_DASH,"疯狂弹球" if rolling else "直冲")
		"run","short": _run(dt)
		"climb","return","descend": _fly(t)
		"bank":
			if t>=1.:
				spin = 0.
				mode = "return"
				show.stage(d.Phase.STRIKE,arc.duration,"回滚")
		"stun","down":
			if stun_arc_time>=0.:
				_fly(minf(1.,(stun_arc_time+d.clock)/arc.duration))
			if mode=="down":
				actor.rotation.z = smoothstep(0.,.77,t)*1.53
			if t>=1. and mode=="stun" and rolling and not fallback.is_empty() and actor.position.is_equal_approx(fallback.points[0]):
				# Recover from a summit stun along the validated path without a new attack.
				arc = fallback
				mode = "descend"
				show.stage(d.Phase.RECOVER,arc.duration,"返回平台")
			elif t>=1.:
				show.finish()
	if show.finished:
		return
	if mode!="down":
		_poison(dt)
	_pose(dt,clampf(d.clock/d.span,0.,1.))
