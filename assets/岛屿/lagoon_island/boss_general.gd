extends RefCounted
## All phase boundaries are clock crossings. VFX refer to the locked world
## coordinates, never a second target sampled at impact.
const Canoe := preload("res://scripts/vehicles/canoe.gd")
const Breakwater := preload("boss_breakwater.gd")
const UP := Vector3.UP
var splash: Breakwater
const BREAKER_HEIGHT := 1.80 # Between the mounted tap (.875) and held jump (2.626).
const BREAKER_SPEED := 9.6
const BREAKER_SPAN := 1.37
const BREAKER_SETTLE := .24
var breaker: MeshInstance3D
const SLAM := 5.
const DROP := 2.62
const METEOR_RISE := .50
const METEOR_HEIGHT := 4.15
const BREACH_RISE := .55
const BREACH_HEIGHT := 4.59
const JET_SPAN := 1.65
const BANK := Vector3(42.4,0.,3.5)
const SEA := Vector3(34.,.12,7.5)
const FAR := Vector3(24.,.12,62.)
var gravity := float(ProjectSettings.get_setting("physics/3d/default_gravity",9.8))
var show
var d
var actor: Node3D
var art
var fx
var arms: Array[Node3D] = []
var eyes: Array[Node3D] = []
var feet: Array[Node3D] = []
var mode := ""
var origin := Vector3.ZERO
var dir := Vector3.FORWARD
var bank := BANK
var water := SEA
var far := false
var water_move := false
var paid := false
var retreat := false
var returning_to_bank := false
var point := Vector3.ZERO
var warning: Node3D
var shade: MeshInstance3D
const FISH_FLIGHT := 1.39
const INTERVAL := .15
const FISH_SPEED := 14.8
# Airborne slams. The leap answers a target that keeps away or climbs; the hops
# are the second-phase chase. Neither lands in a punish window.
const LEAP_REACH := 22.
const LEAP_DROP := 3.1
const LEAP_TELL := .74
const LEAP_RISE := .30
const LEAP_HEIGHT := 5.4
const LEAP_CROUCH := .5
const HOP_REACH := 8.5
const HOP_DROP := 2.3
const HOP_TELL := .36
const HOP_RISE := .32
const HOP_HEIGHT := 2.6
const HOP_CROUCH := .3
const HOPS := 3
const LEAD := .85
# Meteor and hops keep ring and shadow on the target until shortly before
# impact, then commit. The cap stops a sprinting target from dragging the crab
# across the whole beach while still covering everything a walker can reach.
const CHASE_REACH := 20.
const METEOR_FREEZE := .55
const HOP_FREEZE := .5
const RING_EVERY := 3
# Phase two charge: every later segment gets this short windup to turn round.
const CHARGE_TELL := .30
const Seal := preload("boss_seal.gd")
const LIFT_SPAN := 2.82
# A fish that comes down on dry sand keeps hopping after the target.
const MINION_OVERSHOOT := 3.
const MINION_MAX := 5
const MINION_LIFE := 8.
const MINION_DROP_MIN := .1
const MINION_FLOP := .32
const MINION_AIR := .44
const MINION_REST := .16
const MINION_HOP := 1.5
const MINION_HEIGHT := .62
const MINION_BITE_R := .95
const MINION_BITE_CD := 1.5
const MINION_BITE := 5.
const MINION_DRY := .3
const MINION_HIT_R := .7
var shots: Array[Dictionary] = []
var minions: Array[Dictionary] = []
var brood: Node3D
var brood_rng := RandomNumberGenerator.new()
var brood_next := 0
var fired := 0
var muzzle := Vector3.ZERO
var lanes: Array[Vector3] = []
var rain: Array[Node3D] = []
var rain_time := 0.
var projectile: Node3D
var veil: MeshInstance3D
var fish: Array[Node3D] = []
var dunes: Array[Node3D] = []
var silt := ShaderMaterial.new()
var cooldown := 0.
var vfx: Node3D
var lifted := false
var armed := false
var streams: Array[Node3D] = []
var opening: MeshInstance3D
var tick_dt := 1./60.
var fresh := true
var cur := Vector4.ZERO
var shiver := 0.
var calm := 0.
var gaze := 0.
var shell: Array[Node3D] = []
var shell_home: Array[Vector3] = []
var feet_home: Array[Vector3] = []
var parts: Array[MeshInstance3D] = []
var ghost := 0.
var ghost_set := 0.
var glow: StandardMaterial3D
var rest_span := .91
var hops_left := 0
var frozen := false
var ring_at := Vector3.INF
var ring_age := 0
var fallback := ""
var charge_left := 0
var charge_next := ""
var air_rise := LEAP_RISE
var air_peak := LEAP_HEIGHT
var air_crouch := LEAP_CROUCH
var rng := RandomNumberGenerator.new()
var ringed := false
var stamp: Seal


func bind(owner) -> void:
	show = owner
	d = show.duel
	actor = d.actor
	fx = show.cues
	art = show.run.art
	# The brood outlives the per-move effect anchor, so it hangs off the cue node.
	if brood==null or not is_instance_valid(brood):
		brood = art.anchor(fx)
	if show.run.test:
		brood_rng.seed = 20261227
	else:
		brood_rng.randomize()
	for side in [-1,1]:
		arms.append(actor.get_node("Port" if side==-1 else "Starboard"))
		eyes.append(actor.get_node("Eye%d" % side))
		for j in 3:
			feet.append(actor.get_node("Leg%d_%d" % [side,j]))
	# Shell, claws and eye stalks ride the breathing offset; the legs stay planted.
	for node in actor.get_children():
		if node is MeshInstance3D or node in arms or node in eyes:
			shell.append(node)
			shell_home.append(node.position)
	for foot in feet:
		feet_home.append(foot.position)
	for part in actor.find_children("*","MeshInstance3D",true,false):
		parts.append(part)
	silt.shader = preload("boss_silt.gdshader")
	silt.set_shader_parameter("grain",fx.GRAIN)
	if show.run.test:
		rng.seed = 20261226
	else:
		rng.randomize()


func start(owner, id: String) -> void:
	bind(owner)
	far = id in ["sea","pool"]
	paid = far
	water = FAR if far else SEA
	actor.position = water if far else fx.ground(bank)
	begin_move(id)


func on_water() -> bool:
	return far or fx.ground(actor.position,_top(actor.position)).y<=.15


func begin_move(id: String) -> void:
	_clean()
	water_move = on_water()
	lifted = false
	cooldown = 0.
	actor.rotation.z = 0.
	actor.rotation.x = 0.
	origin = actor.position
	dir = actor.position.direction_to(d._flat_player(actor.position))
	_face(dir)
	fresh = true
	_pose(.12,.12,0.,0.)
	match id:
		"rise","sea":
			actor.position = water-UP*2.85
			var target: Vector3 = show.run.body.position if paid else bank
			dir = (target-water).slide(UP).normalized()
			if dir.is_zero_approx():
				dir = Vector3.BACK
			_face(dir)
			actor.hide()
			splash = Breakwater.new()
			vfx.add_child(splash)
			splash.prepare_sea(fx,water)
			if paid:
				_breach()
			else:
				_go("tide",d.Phase.ARRIVAL,2.63,"气泡涌动")
				show.record("气泡","起涌",water)
		"ebb": dawn()
		"side":
			_face(dir.rotated(UP,PI*.5))
			_go(id,d.Phase.TELL,.65,"横行霸道")
		"meteor","pool": _go("meteor",d.Phase.TELL,1.36,"蟹壳陨石")
		"gun":
			projectile = _fish(.61)
			_go(id,d.Phase.TELL,.75,"海鲜炮台")
		"cut": _go(id,d.Phase.TELL,1.61,"潮汐剪刀")
		"leap": _go(id,d.Phase.TELL,LEAP_TELL,"跃身砸落")
		"hops": _go(id,d.Phase.TELL,HOP_TELL,"连环蹦砸")
		"seal": transition()


func _clear_breaker() -> void:
	if breaker:
		fx.clear_breaker()
		breaker = null


func _clean() -> void:
	_clear_breaker()
	if vfx:
		vfx.hide()
		vfx.queue_free()
	vfx = art.anchor(fx)
	splash = null
	for mesh in actor.find_children("*","MeshInstance3D",true,false):
		mesh.material_overlay = null
	dunes.clear()
	fish.clear()
	streams.clear()
	opening = null
	warning = null
	shade = null
	shots.clear()
	lanes.clear()
	fired = 0
	projectile = null
	veil = null
	armed = false
	hops_left = 0
	frozen = false
	ring_at = Vector3.INF
	ring_age = 0
	fallback = ""
	charge_left = 0
	charge_next = ""
	ringed = false
	_clear_stamp()


func _go(next: String,phase: int,span: float,label: String) -> void:
	mode = next
	show.stage(phase,span,label)


func _face(axis: Vector3) -> void:
	actor.rotation.y = atan2(-axis.x,-axis.z)


func _pose(left: float,right: float,squeeze: float,stride: float,panic := 0.) -> void:
	# States hand over a target pose; the body eases into it so nothing snaps between phases.
	var k := 1. if fresh else 1.-exp(-tick_dt*14.)
	fresh = false
	var want := Vector4(left,right,squeeze,stride)
	cur = cur.lerp(want,k)
	if cur.distance_to(want)<.004:
		cur = want
	shiver = lerpf(shiver,panic,k)
	calm = lerpf(calm,_calm_for(mode),1.-exp(-tick_dt*5.))
	var e: float = show.elapsed
	var glance := 0.
	if _watching(mode):
		var aim: Vector3 = d._flat_player(actor.position)-actor.position
		glance = clampf(angle_difference(actor.rotation.y,atan2(-aim.x,-aim.z)),-.62,.62)
	gaze = lerpf(gaze,glance,1.-exp(-tick_dt*9.))
	for i in 2:
		var side := i*2.-1.
		arms[i].rotation = Vector3((cur.x if i==0 else cur.y)+calm*.12*sin(e*2.3+i*1.7),side*(cur.z+calm*.1*sin(e*3.1+i)),-side*(.058+.1*calm)*sin(e*6.))
		eyes[i].rotation.z = .12*cur.w*sin(e*9.) + shiver*.32*sin(e*14.+i) - side*.11*cur.z + calm*.13*sin(e*3.3+i*2.1) + gaze*.45
		eyes[i].rotation.y = .57*shiver*cos(e*9.) + gaze
		for j in 3:
			var n := i*3+j
			var gait: float = e*14.+(i+j)*PI+j*.37
			feet[n].rotation.z = side*(cur.w*.47*sin(gait) - cur.z*.74 + shiver*.69*sin(gait*1.34))
			feet[n].position.y = .79 + cur.w*.23*maxf(0.,cos(gait))
			feet[n].position.x = side*(1.76+.14*j-.49*cur.z+.18*cur.w*sin(gait))
	var lift := UP*calm*.055*sin(e*2.6)
	for i in shell.size():
		shell[i].position = shell_home[i]+lift


# Idle weight. Airborne, hidden or buried states already carry their own motion.
func _calm_for(m: String) -> float:
	if m in ["tide","jump","land","sink","down","falling","leap_air","hop","stuck"]:
		return 0.
	if m in ["wash","pull"]:
		return .4
	if m in ["meteor","side","gun","cut","dash","shot","blade","lift","leap","hops"]:
		return .25
	return 1.


func _watching(m: String) -> bool:
	return not (m in ["tide","jump","land","sink","down","falling","leap_air","hop"])


# Camera clearance from the nearest crab part, each mesh fitted with its inscribed ellipsoid.
func _clearance() -> float:
	if not actor.visible:
		return INF
	var eye: Vector3 = show.run.cam.global_position
	var best := INF
	for part in parts:
		var xf := part.global_transform
		var half := part.get_aabb().size*.5
		if half.x<=0. or half.y<=0. or half.z<=0.:
			continue
		var q := (xf.affine_inverse()*eye-part.get_aabb().get_center())/half
		var k := q.length()
		if k<=1.:
			return 0.
		var slope := Vector3(q.x/half.x,q.y/half.y,q.z/half.z).length()
		var size := xf.basis.get_scale()
		best = minf(best,(k-1.)*k/maxf(slope,.0001)*minf(size.x,minf(size.y,size.z)))
	return best


# Presentation only: the crab ghosts out while the camera is inside it. Hit rules are untouched.
func tick_ghost(dt: float) -> void:
	var want := 1.-smoothstep(.1,.5,_clearance())
	ghost = lerpf(ghost,want,1.-exp(-dt*18.))
	var value := ghost*.8
	if value<.004:
		value = 0.
	if absf(value-ghost_set)<.003:
		return
	ghost_set = value
	for part in parts:
		part.transparency = value


# Hand the shared model back the way the reef crab expects to find it.
func _clear_stamp() -> void:
	if is_instance_valid(stamp):
		if show.run.note==Seal.NOTICE:
			show.run.duration = 0.
		stamp.dismiss()
		stamp.queue_free()
	stamp = null


func release() -> void:
	_clear_breaker()
	_clear_stamp()
	for i in shell.size():
		shell[i].position = shell_home[i]
	for i in feet.size():
		feet[i].position = feet_home[i]
		feet[i].rotation = Vector3.ZERO
	for i in 2:
		arms[i].rotation.y = 0.
		arms[i].rotation.z = 0.
		eyes[i].rotation = Vector3.ZERO
	for part in parts:
		part.transparency = 0.
	ghost = 0.
	ghost_set = 0.


func _fish(size: float) -> Node3D:
	return art.item(vfx,art.Items.Id.FISH_SILVER,size)


# A warm tail behind each shot, so a silver fish still reads against blue water.
func _streak(node: Node3D) -> void:
	if glow == null:
		glow = StandardMaterial3D.new()
		glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		glow.cull_mode = BaseMaterial3D.CULL_DISABLED
		glow.albedo_color = Color("ffd45e",.8)
	var tail: MeshInstance3D = art.shape(node,Vector3(0.,0.,1.4),Vector3(.2,2.4,.2),"fff7c1",2)
	tail.material_override = glow
	tail.rotation.x = PI/2
	tail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tail.set_meta("streak",true)


func _pin(node: Node3D) -> Node3D:
	node.reparent(vfx)
	return node


func _burst(pos: Vector3,force: float) -> void:
	show.run.sound.play_at("pop_tide",pos,-1.,14.,true)
	if not splash:
		fx.ripple(pos,3.04)
		fx.ripple(pos,4.55,"d6fff9",1.32)
	fx.grains(pos,.93,force,true,380)
	art.splash(fx,pos,"9cfff7",force*.72)


func _cancel(reason: String) -> void:
	show.stop_impact()
	_clear_rain()
	_clean()
	clear_minions()
	actor.scale = Vector3.ONE
	actor.rotation.x = 0.
	show.pending = false
	show.record("取消",reason)
	show.status = reason
	if d.ring:
		d.ring.hide()
	# An airborne slam is already over its landing spot: come down there, not back at the take-off.
	if mode in ["leap_air","hop"]:
		origin = point
	lifted = mode in ["falling","jump","leap_air","hop"]


func dawn() -> void:
	if paid:
		show.status = "潮印召唤 · 天亮不退"
		return
	disengage(false)


func disengage(to_bank: bool) -> void:
	if retreat or mode=="down" or show.finished:
		return
	retreat = true
	returning_to_bank = to_bank
	if mode=="tide":
		_cancel("黎明 · 预警消退")
		actor.hide()
		show.finish()
		return
	_cancel("脱战 · 返回巡游" if to_bank else "无害归海")
	if show==show.run.duel.preview:
		show.run.map.voyage.preview = 6.
	origin = actor.position
	if lifted:
		_go("land",d.Phase.ARRIVAL,.61,"无害回落")
	else:
		_walk_back()


func _walk_back() -> void:
	origin = actor.position
	if returning_to_bank:
		# Reuse the approach route from the actual landing point, without a new breach.
		water = origin
		_go("wade",d.Phase.ARRIVAL,1.2,"返回湖岸")
	else:
		_go("ebb",d.Phase.ARRIVAL,3.98,"退回水中")


func defeat() -> void:
	if retreat:
		return
	_cancel("模拟击败")
	origin = actor.position
	_go("down",d.Phase.DEFEATED,1.55,"模拟击败")


# Measure height from the locked landing point. The extra launch term fades
# cubically, so height, speed and acceleration match free fall at the apex.
func _flight_height(start: float, peak: float, rise: float) -> float:
	var t: float = minf(d.clock,d.span)-rise
	var u := maxf(0.,-t/rise)
	var launch := peak-start-.5*gravity*rise*rise
	return peak-.5*gravity*t*t-launch*u*u*u


func _breach() -> void:
	actor.position = water-UP*1.37
	actor.show()
	splash.surge(0.,0.,false)
	show.record("水柱","破水",water)
	_burst(water,7.1)
	_go("jump",d.Phase.ARRIVAL,BREACH_RISE+sqrt(2.*BREACH_HEIGHT/gravity),"破水跃起")


func _tides(t: float) -> void:
	var wave := sin(show.elapsed*9.)
	match mode:
		"tide":
			splash.boil(t,show.run.sound)
			if t>.6:
				d.text = "水面隆起"
			actor.position.y = water.y - 2.86 + t*1.49
			if t>=1.:
				_breach()
		"jump":
			var height := _flight_height(-1.37,BREACH_HEIGHT,BREACH_RISE)
			var jet_time := clampf(d.clock/JET_SPAN,0.,1.)
			actor.position = water+UP*height
			splash.surge(jet_time,actor.position.y-water.y+.4,false)
			actor.rotation.z = -.22*sin(TAU*t)
			_pose(.24+sin(PI*t),.35+sin(PI*t),.52*sin(PI*t),.55)
			if t>=1.:
				actor.position = water
				show.impact(water,.72)
				splash.surge(0.,0.,true)
				show.record("水柱","回落",water)
				_burst(water,6.6)
				_go("wash",d.Phase.ARRIVAL,1.08,"回落压浪")
		"wash":
			splash.surge(t,0.,true)
			actor.position.y = water.y - 1.09*sin(PI*pow(t,.61))*(1.-t)
			_pose(.15,.31,0.,.47)
			if t>=1.:
				if paid:
					actor.position = water
					show.status = "潮印 · 水面就位"
					show.finish()
				else:
					_go("wade",d.Phase.ARRIVAL,3.79,"涉水登岸")
		"wade","ebb":
			var end := bank if mode=="wade" else water
			var from := water if mode=="wade" else origin
			var q: Vector3 = show.route_point(from,end,smoothstep(0.,1.,t))
			var walk := (q-actor.position).slide(UP).normalized()
			if walk.length_squared()>.1:
				var yaw := atan2(-walk.x,-walk.z)+1.16
				actor.rotation.y = lerp_angle(actor.rotation.y,yaw,.081)
			var landing: Vector3 = fx.ground(q,_top(q))
			var want: Vector3 = landing+UP*(.052*wave - .34*(1.-smoothstep(.11,.52,landing.y)))
			if actor.position.y-want.y>.6:
				# Stepping off a ledge after a slam: drop instead of snapping to the lower floor.
				want.y = actor.position.y-tick_dt*14.
			actor.position = want
			actor.rotation.z = .052*wave
			_pose(.19+.22*wave,.54-.31*wave,0.,1.)
			if cooldown<=0.:
				cooldown = .31
				fx.grains(landing,1.56,1.87,true,53)
				if actor.position.y<.15:
					fx.ripple(landing,2.45)
			if t>=1.:
				if mode=="wade":
					show.status = "登岸 · 中立"
					show.finish()
				else:
					_go("sink",d.Phase.ARRIVAL,1.97,"没入水中")
		"land":
			actor.position = origin.lerp(fx.ground(origin,_top(origin)),t*t)
			if t>=1.:
				_walk_back()
		"sink":
			actor.position = water-UP*(.34+2.71*t)
			_pose(-.43,-.43,.38,0.,.33)
			if cooldown<=0.:
				cooldown = .35
				fx.ripple(water,2.04*(1.-.52*t))
				fx.grains(water,.6,1.51,true,18)
			if t>=1.:
				actor.hide()
				show.finish()
		"down":
			actor.rotation.z = sin(t*PI*6.)*.21
			actor.position = origin.lerp(fx.ground(origin)-UP*2.5,t*t)
			if t>=1.:
				actor.hide()
				show.finish()


func _lock() -> void:
	armed = true
	var aim: Vector3 = d._flat_player(origin)
	dir = origin.direction_to(aim)
	_face(dir.rotated(UP,PI*.5) if mode=="side" else dir)
	match mode:
		"meteor":
			# Chasing moves report one lock when the ring commits, not here.
			frozen = false
			_follow_meteor()
			return
		"leap":
			_aim_air(LEAP_REACH,LEAP_DROP,LEAP_HEIGHT,LEAP_RISE,LEAP_CROUCH)
		"hops":
			frozen = false
			_follow_hop(false)
			return
		"side","cut":
			# No ground lane: the sideways stance or the closing claws are the tell.
			point = origin+dir*(11.9 if mode=="side" else 15.)
		"gun":
			_aim_gun()
	d.lock = point
	show.record("锁定",mode,point)


func _tell(t: float) -> void:
	# The leap commits at take-off, so its landing ring appears with the jump.
	if not armed and t>=.23 and mode!="leap":
		_lock()
	elif armed and mode=="meteor":
		_follow_meteor()
	elif armed and mode=="hops":
		_follow_hop(false)
	var prep := smoothstep(0.,.81,t)
	match mode:
		"meteor":
			_pose(-.54*prep,-.54*prep,prep,.16)
			actor.position = origin-UP*.43*prep
			actor.scale.y = 1.-.14*prep
			if shade:
				shade.transparency = 1.-.39*prep
			if t>=1.:
				_go("falling",d.Phase.STRIKE,METEOR_RISE+sqrt(2.*METEOR_HEIGHT/gravity),"落影锁定")
				show.run.sound.play_at("pop",origin)
				fx.grains(origin,1.3,3.2,origin.y<.18)
		"side":
			if not armed:
				# Until the lock the stance keeps turning to the target; the sideways body is the whole tell.
				var want: Vector3 = actor.position.direction_to(d._flat_player(origin)).rotated(UP,PI*.5)
				actor.rotation.y = lerp_angle(actor.rotation.y,atan2(-want.x,-want.z),minf(1.,tick_dt*26.))
			actor.rotation.z = -.19*prep
			_pose(.47,.12,.6*prep,.28)
			for j in 6:
				feet[j].rotation.z -= .48*smoothstep(j*.091,j*.091+.38,t)
			if t>=1.:
				_go("dash",d.Phase.STRIKE,1.03,"横向冲锋")
				show.run.sound.play_at("crab",origin)
		"gun":
			_pose(-.52+.99*prep,.18+.91*prep,.51*prep,.08)
			var caught := arms[0].to_global(Vector3(-1.,.66,-1.27))
			projectile.position = caught.lerp(origin+UP*1.54+dir*1.96,smoothstep(.32,.86,t))
			projectile.rotation.y = actor.rotation.y + .26*sin(t*PI*8.)
			projectile.rotation.z = .21*sin(t*PI*6.)
			if t>=1.:
				_go("shot",d.Phase.STRIKE,FISH_FLIGHT+2.*INTERVAL,"弹射")
				_fire_wave()
		"cut":
			if water_move:
				var raise := smoothstep(0.,.62,t)
				var slam := smoothstep(.78,.98,t)
				var claws := 1.55*raise-2.35*slam
				_pose(claws,claws,.12+.4*slam,.08)
				if t>=1.:
					point = origin
					point.y = show.run.angling.water_level(origin)+.08
					breaker = fx.breaker(point)
					_set_breaker(1.,0.)
					fx.grains(point,1.65,3.6,true,74)
					show.run.sound.play_at("crack",point)
					_go("blade",d.Phase.STRIKE,BREAKER_SPAN,"潮汐剪刀 · 环浪")
				return
			_pose(-.66*prep,1.46*prep,.32*prep,.14)
			if t>=1.:
				projectile = _pin(fx.water(true))
				# Start the blade at the claws, or closer when the target stands inside that reach.
				projectile.position = fx.ground(origin+dir*minf(1.84,maxf(0.,d._flat_player(origin).distance_to(origin)-.9)))
				if _muzzle_blocked(.56):
					return
				projectile.rotation.y = actor.rotation.y
				show.run.sound.play_at("crack",projectile.position)
				_go("blade",d.Phase.STRIKE,1.37,"水刃前推")
		"leap":
			_pose(-.54*prep,-.54*prep,prep,.16)
			actor.position = origin-UP*LEAP_CROUCH*prep
			if t>=1.:
				_lock()
				show.run.sound.play_at("pop",origin)
				fx.grains(origin,1.3,3.2,origin.y<.18)
				_go("leap_air",d.Phase.STRIKE,air_rise+sqrt(2.*air_peak/gravity),"跃身砸落")
		"hops":
			_pose(-.5*prep,-.5*prep,prep,.16)
			actor.position = origin-UP*HOP_CROUCH*prep
			if t>=1.:
				hops_left = HOPS
				show.run.sound.play_at("pop",origin)
				fx.grains(origin,1.3,3.2,origin.y<.18)
				_go("hop",d.Phase.STRIKE,air_rise+sqrt(2.*air_peak/gravity),"连环蹦砸")


# The animation releases the projectile in front of the claws. Include that
# first stretch in the obstruction test, before the flying segment starts.
func _muzzle_blocked(height: float) -> bool:
	var tip := projectile.position
	if mode=="cut":
		tip += UP*height
	var hit: Dictionary = show.run.ray(origin+UP*height,tip)
	if hit.is_empty():
		return false
	fx.grains(hit.position,.42,3.41,true)
	show.record("阻挡",mode,hit.position)
	_recover()
	return true


# The fish aim at where the target stands right now. _lock() commits the first
# wave; every later wave calls this again, so a sidestep that ends in a stop is
# still followed. No lead: a target that keeps walking sideways stays clear.
func _aim_gun() -> void:
	var aim: Vector3 = d._flat_player(origin)
	point = aim+UP*.96
	var feet: Vector3 = show.run.body.position
	if water_move:
		point = feet+UP*.93
	elif absf(feet.y-origin.y)>1.2:
		# A target on another level needs the real body, not the crab's own floor height.
		point = feet+UP*.93
	# A target inside the usual muzzle offset still needs the fish to pass through it.
	muzzle = origin+UP*1.54+dir*minf(1.96,maxf(0.,aim.distance_to(origin)-.6))
	var axis := muzzle.direction_to(point) if aim.distance_to(origin)>1.96 else dir
	var spread := 2 if show.half else 0
	lanes.clear()
	for i in range(-spread,spread+1):
		lanes.append(axis.rotated(UP,deg_to_rad(15.*i)))


func _fire_wave() -> void:
	fired += 1
	_aim_gun()
	show.record("发射",str(fired),muzzle)
	show.run.sound.play_at("shell",muzzle)
	var reach: float = (point-muzzle).slide(UP).length()
	var centre := (lanes.size()-1)/2.
	for li in lanes.size():
		var lane := lanes[li]
		var node := projectile if fired==1 and li==0 else _fish(.61)
		var wall: Dictionary = show.run.ray(origin+UP*1.54,muzzle)
		if wall:
			fx.grains(wall.position,.42,3.41,true)
			show.record("阻挡","鱼弹",wall.position)
			node.hide()
			node.queue_free()
			continue
		node.position = muzzle
		node.rotation.y = atan2(-lane.x,-lane.z)
		_streak(node)
		shots.append({"node":node,"wave":fired,"axis":lane,"muzzle":muzzle,"drop":reach+MINION_OVERSHOOT+.6*(fired-1),"pri":fired*10.+absi(li-centre),"landed":false})


func _volley(t: float) -> void:
	_pose(.86,.98-1.32*smoothstep(0.,.21,t),.78*(1.-t),.18)
	while fired<3 and d.clock+.00001>=INTERVAL*fired:
		_fire_wave()
	var landed: Array = []
	for i in range(shots.size()-1,-1,-1):
		var shot := shots[i]
		var age := clampf(d.clock-(shot.wave-1)*INTERVAL,0.,FISH_FLIGHT)
		if shot.landed:
			# Already on the ground: the volley still waits out the old flight time.
			if age>=FISH_FLIGHT:
				shots.remove_at(i)
			continue
		var a: Vector3 = shot.node.position
		var b: Vector3 = shot.muzzle+shot.axis*age*FISH_SPEED
		if age<=0.:
			continue
		var hit: Dictionary = show.run.ray(a,b)
		if hit:
			b = hit.position
		shot.node.position = b
		shot.node.rotation.z = age*9.
		if show.run.ray(a,show.run.body.position+UP*.93).is_empty():
			show.swept(a,b,.61,"鱼弹",shot.wave)
			if show.finished:
				return
		if age>=FISH_FLIGHT or hit or age*FISH_SPEED>=shot.drop:
			shot.landed = true
			landed.append(shot)
	# Centre lanes first, so a capped brood gathers round the target instead of on one flank.
	landed.sort_custom(func(x: Dictionary,y: Dictionary) -> bool: return x.pri<y.pri)
	for shot in landed:
		_land(shot)
	if fired==3 and shots.is_empty():
		_recover()


# A fish that comes down on dry sand keeps hopping after the target; anywhere
# else it is only a splash. The volley keeps the entry until its old flight
# time runs out, so the crab's cadence does not change.
func _land(shot: Dictionary) -> void:
	var node: Node3D = shot.node
	shot.node = null
	for child in node.get_children():
		if child.has_meta("streak"):
			child.queue_free()
	var at: Vector3 = node.position
	var seat: Vector3 = fx.ground(at,_top(at))
	var dry: bool = seat.y>MINION_DRY
	fx.grains(seat,.42,3.41,not dry)
	if not dry or water_move or show.channel()!=&"boss_combat" or minions.size()>=MINION_MAX:
		node.hide()
		node.queue_free()
		return
	show.record("落地","鱼弹",seat,shot.wave)
	var spin: float = node.rotation.z
	node.reparent(brood)
	node.rotation.x = 0.
	node.rotation.z = 0.
	brood_next += 1
	minions.append({"node":node,"id":brood_next,"state":"drop","t":0.,"age":0.,"bite":.4,"from":at,"to":seat,
		"side":1. if brood_rng.randf()<.5 else -1.,"spin":spin})


func tick_minions(dt: float) -> void:
	if minions.is_empty():
		return
	var feet: Vector3 = show.run.body.position
	for i in range(minions.size()-1,-1,-1):
		var m := minions[i]
		var node: Node3D = m.node
		m.age += dt
		m.t += dt
		if m.age>=MINION_LIFE:
			_pop_minion(i)
			continue
		match m.state:
			"drop":
				var fall: float = maxf(0.,m.from.y-m.to.y)
				var u := clampf(m.t/clampf(sqrt(2.*fall/gravity),MINION_DROP_MIN,.5),0.,1.)
				node.position = Vector3(lerpf(m.from.x,m.to.x,u),m.from.y-fall*u*u,lerpf(m.from.z,m.to.z,u))
				node.rotation.z = m.spin*(1.-u)
				if u>=1.:
					m.state = "flop"
					m.t = 0.
					fx.grains(m.to,.3,2.2,false,40)
					show.run.sound.play_at("thump",m.to,-10.,9.,true)
			"flop":
				node.position = m.to+UP*.1
				node.rotation.z = m.side*(1.4+.2*sin(m.t*34.))
				if m.t>=MINION_FLOP:
					m.from = m.to
					m.to = _hop_seat(m)
					m.state = "hop"
					m.t = 0.
			"hop":
				var u := clampf(m.t/MINION_AIR,0.,1.)
				node.position = m.from.lerp(m.to,u)+UP*(.1+MINION_HEIGHT*4.*u*(1.-u))
				var flat: Vector3 = (m.to-m.from).slide(UP)
				if flat.length()>.05:
					node.rotation.y = atan2(-flat.x,-flat.z)
				node.rotation.x = lerpf(.55,-.55,u)
				node.rotation.z = m.side*.25
				if u>=1.:
					m.state = "rest"
					m.t = 0.
			"rest":
				var u := clampf(m.t/MINION_REST,0.,1.)
				node.position = m.to+UP*.1
				node.rotation.z = m.side*lerpf(.25,1.4,u)
				node.scale = Vector3(1.12,.8,1.12).lerp(Vector3.ONE,u)
				if u>=1.:
					m.from = m.to
					m.to = _hop_seat(m)
					m.state = "hop"
					m.t = 0.
		m.bite -= dt
		if m.bite<=0. and m.state!="drop" and absf(feet.y-node.position.y)<=1.3 and (feet-node.position).slide(UP).length()<=MINION_BITE_R:
			m.bite = MINION_BITE_CD
			_bite_player(node.position+UP*.3,m.id)
			if show.finished:
				return


# Next landing spot: one hop toward the target, or a sidestep when that ground
# is wet, too high or blocked.
func _hop_seat(m: Dictionary) -> Vector3:
	var here: Vector3 = m.to
	var want: Vector3 = (show.run.body.position-here).slide(UP)
	var dist := want.length()
	if dist<.3:
		return here
	var step := minf(MINION_HOP,maxf(0.,dist-.55))
	var base := want/dist
	for turn: float in [0.,.9,-.9,1.8,-1.8,PI]:
		var p: Vector3 = here+base.rotated(UP,turn+m.side*.22)*step
		var g: Vector3 = fx.ground(p,_top(p))
		if g.y<=MINION_DRY or absf(g.y-here.y)>1.2:
			continue
		if not show.run.ray(here+UP*.5,g+UP*.5).is_empty():
			continue
		return g
	return here


func _bite_player(at: Vector3, id: int) -> void:
	if show.finished or d.kind<0 or d.phase==d.Phase.DEFEATED:
		return
	if d.grace>0. or show.run.burst>0.:
		show.record("闪避","小兵",at,id)
		return
	show.record("命中","小兵",at,id)
	var push: Vector3 = show.run.body.position-at
	if push.slide(UP).length_squared()<.01:
		push = dir
	d._hurt_player(MINION_BITE,push,false)


func _pop_minion(i: int) -> void:
	var node: Node3D = minions[i].node
	var at: Vector3 = node.position+UP*.2
	show.record("清除","小兵",at)
	fx.grains(at,.3,2.6,false,36)
	show.run.sound.play_at("pop",at,-9.,9.,true)
	node.queue_free()
	minions.remove_at(i)


func clear_minions() -> void:
	for m in minions:
		if is_instance_valid(m.node):
			m.node.queue_free()
	minions.clear()


# The HUD and the hit resolver use the same visible, nearest fish.
func aimed_fish(ranged: bool) -> Dictionary:
	if minions.is_empty() and shots.is_empty():
		return {}
	var eye: Vector3 = show.run.cam.global_position
	var dir: Vector3 = -show.run.cam.global_basis.z
	var reach := 36. if ranged else 3.6
	var best := INF
	var result := {}
	for group in [minions,shots] if ranged else [minions]:
		for i in group.size():
			var m: Dictionary = group[i]
			if m.get("landed",false) or not is_instance_valid(m.node):
				continue
			var flying := m.has("wave")
			var c: Vector3 = m.node.global_position+UP*(0. if flying else .3)
			var along := (c-eye).dot(dir)
			if along<=0. or along>=best or show.run.body.position.distance_to(c)>reach:
				continue
			if (eye+dir*along).distance_to(c)>MINION_HIT_R:
				continue
			var chest: Vector3 = show.run.body.global_position+UP*1.1
			if not show.run.ray(eye,c).is_empty() or not show.run.ray(chest,c,1|Canoe.HULL_LAYER).is_empty():
				continue
			var shell: Vector3 = actor.global_position+UP*1.06
			if (shell-eye).dot(dir)+.5<along and show.run.in_sight(shell,36.,1.82):
				continue
			best = along
			result = {"at":c,"index":i,"flying":flying}
	return result


func swat_minion(ranged: bool) -> Vector3:
	var hit := aimed_fish(ranged)
	if hit.is_empty():
		return Vector3.INF
	if hit.flying:
		# Preserve the volley clock, but never let an intercepted fish land or bite.
		var shot := shots[hit.index]
		shot.landed = true
		shot.node.hide()
		shot.node.queue_free()
		shot.node = null
		fx.grains(hit.at,.3,2.6,true,32)
		show.run.sound.play_at("pop",hit.at,-9.,9.,true)
		show.record("清除","鱼弹",hit.at)
	else:
		_pop_minion(hit.index)
	return hit.at


func _attack(dt: float,t: float) -> void:
	match mode:
		"dash":
			var before := actor.position
			var after: Vector3 = fx.ground(origin.lerp(point,smoothstep(0.,1.,t)))
			if water_move and (after.y-before.y>.5 or not show.run.ray(before+UP*.36,after+dir*1.05+UP*.36,1|Canoe.HULL_LAYER).is_empty()):
				_recover()
				return
			if not show.run.ray(before+UP*.78,after+UP*.78).is_empty():
				_recover()
				return
			actor.position = after+UP*.067*sin(t*PI*12.)
			_pose(.51,.19,.14,1.)
			actor.rotation.z = .21*sin(t*PI)
			show.swept(before,after,1.31,"横行")
			if show.finished:
				return
			if cooldown<=0.:
				cooldown = .11
				fx.grains(after-dir*.6,.86,3.28,after.y<.15,71)
				if water_move or after.y<=.15:
					fx.ripple(after-dir*.6,1.37,"bcffff",.42)
				else:
					var chip: Node3D = art.item(vfx,art.Items.Id.SCALLOP_SHELL,.17)
					chip.position = after+UP*.19
					chip.rotation.z = t*11.
			if t>=1.:
				if charge_left>0:
					# Next segment at once: no recovery, and the windup re-aims.
					charge_left -= 1
					origin = actor.position
					armed = false
					_go("side",d.Phase.TELL,CHARGE_TELL,"横行霸道")
				elif charge_next!="" and show.has_method("hand_over"):
					show.hand_over(charge_next)
				else:
					_recover()
		"shot": _volley(t)
		"blade":
			if water_move:
				_wave_cut(dt,t)
				return
			_pose(-.51,.98-1.32*smoothstep(0.,.21,t),.78*(1.-t),.18)
			var a := projectile.position
			var offset := UP*.56
			var hit: Dictionary = show.run.ray(a+offset,a+dir*dt*9.6+offset)
			var b: Vector3 = hit.position-offset if hit else fx.ground(a+dir*dt*9.6)
			projectile.material_override.set_shader_parameter("progress",t)
			if cooldown<=0.:
				cooldown = .092
				fx.grains(b,.93,1.77,true,36)
			projectile.position = b
			if show.run.ray(a+offset,show.run.body.position+UP*.93).is_empty():
				show.swept(a,b,1.69,"水刃")
				if show.finished:
					return
			if t>=1. or hit:
				fx.grains(b,.42,3.41,true)
				_recover()
		"falling":
			if not frozen:
				_follow_meteor()
				if d.span-d.clock <= METEOR_FREEZE:
					_freeze(DROP,"meteor")
			_prepare_deposit(t)
			var height := _flight_height(origin.y-.43-point.y,METEOR_HEIGHT,METEOR_RISE)
			actor.position = origin.lerp(point,smoothstep(0.,.8,t))
			actor.position.y = point.y+height
			var tuck := sin(PI*smoothstep(.0,.86,t))
			actor.scale.y = .86+.14*smoothstep(0.,.16,d.clock)-.062*tuck
			actor.rotation.x = .23*sin(TAU*t)
			_pose(-.54-.24*tuck,-.54-.24*tuck,1.+.07*tuck,.18)
			shade.transparency = .61*(1.-t)
			if t>=1.:
				actor.scale = Vector3.ONE
				actor.position = point
				_impact(false)
		"leap_air","hop":
			if mode=="hop" and not frozen:
				_follow_hop(true)
				if d.span-d.clock <= HOP_FREEZE:
					_freeze(HOP_DROP,"hops")
			var tuck := sin(PI*smoothstep(.0,.86,t))
			actor.position = _arc(d.clock,d.span,origin,point,air_crouch,air_peak,air_rise)
			actor.rotation.x = .27*sin(TAU*t)
			actor.scale.y = 1.-.062*tuck
			_pose(-.54-.24*tuck,-.54-.24*tuck,1.+.07*tuck,.18)
			if shade:
				shade.transparency = .61*(1.-t)
			if t>=1.:
				actor.scale = Vector3.ONE
				actor.rotation.x = 0.
				actor.position = point
				_slam("跃砸" if mode=="leap_air" else "蹦砸",LEAP_DROP if mode=="leap_air" else HOP_DROP)


func _set_breaker(radius: float,height: float) -> void:
	breaker.set_instance_shader_parameter("breaker_front",Vector4(point.x,point.z,radius,height))


func _wave_cut(dt: float,t: float) -> void:
	var claws := -.8+.98*smoothstep(.05,.53,t)
	_pose(claws,claws,.52*(1.-t),.15)
	var radius := 1.+BREAKER_SPEED*BREAKER_SPAN*t
	var height := BREAKER_HEIGHT*lerpf(.64,1.,smoothstep(0.,.12,t))
	_set_breaker(radius,height)
	var foot: Vector3 = show.run.body.position
	var distance := (foot-point).slide(UP).length()
	# Only the crest strikes. Use actual height, so a late hold or a low ceiling
	# cannot grant immunity. Preserve the existing swimmer and deck hit envelope.
	if distance>=radius-BREAKER_SPEED*dt-.48 and distance<=radius+.48:
		var exposed := absf(foot.y-point.y)<2.1
		if show.run.ride:
			exposed = foot.y-show.run.water.board_level(foot)<=height
		if exposed and show.run.ray(point+UP*.56,foot+UP*.74).is_empty():
			show.predict("水刃",point)
			if show.finished:
				return
	if t>=1.:
		# Let the last crest sink during recovery, without extending the hit window.
		_go("rest",d.Phase.RECOVER,rest_span,"收势")


func _recover() -> void:
	_clean()
	origin = actor.position
	_go("rest",d.Phase.RECOVER,rest_span,"收势")


# Leap and hop landings: the meteor's ground rule, without a punish window.
func _slam(tag: String, radius: float) -> void:
	if warning:
		warning.hide()
	if shade:
		shade.hide()
	show.record("接地",tag,point)
	if show.in_disc(point,radius,show.run.body.position):
		show.predict(tag,point,true,HOPS-hops_left+1)
		if show.finished:
			return
	else:
		show.status = "圈外或有遮挡"
	show.run.sound.play_at("land",point,-2.,16.,true)
	show.impact(point,1.)
	if point.y<=.15:
		_burst(point,5.7)
	else:
		fx.grains(point,1.71,5.58,false,666)
		fx.grains(point,2.02,3.25,false,382)
	if mode=="hop" and hops_left>1:
		# Re-aim here, not through _lock(): the airborne mode is "hop", and the old
		# tell-mode branch never matched it, so hops 2 and 3 repeated the first spot.
		hops_left -= 1
		origin = actor.position
		armed = true
		frozen = false
		dir = origin.direction_to(d._flat_player(origin))
		_face(dir)
		_follow_hop(false)
		_go("hop",d.Phase.STRIKE,air_rise+sqrt(2.*air_peak/gravity),"连环蹦砸")
		return
	_recover()


func _top(at: Vector3) -> float:
	return maxf(3.4,at.y+1.5)


# A higher landing needs a longer launch, or the first metres would be a teleport.
func _air_rise(base: float, floor_y: float) -> float:
	return base+clampf(floor_y-origin.y,0.,6.)*.09


# Position on a slam arc: eased horizontal travel, a launched rise, then free fall.
func _arc(clock: float, span: float, from: Vector3, to: Vector3, crouch: float, peak: float, rise: float) -> Vector3:
	var t := minf(clock,span)-rise
	var u := maxf(0.,-t/rise)
	var launch := peak-(from.y-crouch-to.y)-.5*gravity*rise*rise
	var at := from.lerp(to,smoothstep(0.,.85,clampf(clock/span,0.,1.)))
	at.y = to.y+peak-.5*gravity*t*t-launch*u*u*u
	return at


func _arc_clear(from: Vector3, to: Vector3, crouch: float, peak: float, rise: float) -> bool:
	var span := rise+sqrt(2.*peak/gravity)
	var prev := from+UP*.4
	for i in range(1,9):
		var next := _arc(span*i/8.,span,from,to,crouch,peak,rise)+UP*.4
		if not show.run.ray(prev,next).is_empty():
			return false
		prev = next
	return true


# Landing spot for a slam: probe from above so ledges over the beach ceiling resolve.
func _perch(at: Vector3, crouch: float, peak: float, rise: float, adjust := true) -> Vector3:
	var spot := Vector3(at.x,.13,at.z)
	var hit: Dictionary = show.run.ray(Vector3(at.x,origin.y+14.,at.z),Vector3(at.x,-2.,at.z))
	if not hit.is_empty():
		if hit.position.y>.13 and hit.normal.y<.45:
			return Vector3.INF
		spot.y = maxf(.13,hit.position.y)
	if not _arc_clear(origin,spot,crouch,peak,_air_rise(rise,spot.y) if adjust else rise):
		return Vector3.INF
	return spot


# Meteor and hops: ring and shadow follow the target until shortly before
# impact, then commit. Standing or walking never leaves the radius; a sprint does.
func _follow(reach: float, radius: float, crouch: float, peak: float, rise: float, adjust: bool) -> void:
	var aim: Vector3 = d._flat_player(origin)
	var flat: Vector3 = (aim-origin).slide(UP).limit_length(reach)
	var spot := _perch(origin+flat,crouch,peak,rise,adjust)
	var how := ""
	if spot == Vector3.INF:
		spot = _perch(origin+flat.limit_length(minf(reach,3.2)),crouch,peak,rise,adjust)
		how = "短跳"
	if spot == Vector3.INF:
		spot = origin
		how = "原地"
	if how != "" and how != fallback:
		show.record("降级",how,spot)
	fallback = how
	point = spot
	ring_age += 1
	if ring_age >= RING_EVERY or not warning or not shade:
		_ring(point,radius)
	else:
		var shift := point-ring_at
		warning.position = shift
		shade.position = shift


func _ring(at: Vector3, radius: float) -> void:
	if warning:
		warning.hide()
		warning.queue_free()
	if shade:
		shade.hide()
		shade.queue_free()
	warning = _pin(fx.boundary(at,radius,false,_top(at)))
	shade = _pin(fx.boundary(at,radius-.12,true,_top(at)))
	ring_at = at
	ring_age = 0


func _follow_meteor() -> void:
	_follow(CHASE_REACH,DROP,.43,METEOR_HEIGHT,METEOR_RISE,false)


func _follow_hop(airborne: bool) -> void:
	_follow(CHASE_REACH,HOP_DROP,HOP_CROUCH,HOP_HEIGHT,HOP_RISE,true)
	if not airborne:
		air_peak = HOP_HEIGHT
		air_crouch = HOP_CROUCH
		air_rise = _air_rise(HOP_RISE,point.y)


# The ring stops following: it turns red, sounds once and records the one lock.
func _freeze(radius: float, label: String) -> void:
	frozen = true
	_ring(point,radius)
	var ring := warning as MeshInstance3D
	ring.material_override.albedo_color = Color("ff4a36")
	d.lock = point
	show.record("锁定",label,point)
	show.run.sound.play_at("shell",point)


# Phase two only: a charge may run 2-3 segments, or hand over to a full windup.
func plan_charge(segments: int, follow: String) -> void:
	if not show.half:
		return
	charge_left = maxi(0,segments-1)
	charge_next = follow


# Aim where the target is heading. A blocked or unwalkable spot degrades into a
# short hop, and finally into a stomp on the spot, so the move always resolves.
func _aim_air(reach: float, radius: float, peak: float, rise: float, crouch: float) -> void:
	var body: CharacterBody3D = show.run.body
	# Sprint is 7.75 m/s; the 12.4 m/s dash burst must not be read as a heading.
	var drift: Vector3 = body.velocity.slide(UP).limit_length(8.)
	var lead := (rise+sqrt(2.*peak/gravity))*LEAD
	var flat: Vector3 = (d._flat_player(origin)+drift*lead-origin).slide(UP).limit_length(reach)
	var spot := _perch(origin+flat,crouch,peak,rise)
	if spot == Vector3.INF:
		spot = _perch(origin+flat.limit_length(minf(reach,3.2)),crouch,peak,rise)
	if spot == Vector3.INF:
		spot = origin
	point = spot
	air_peak = peak
	air_crouch = crouch
	air_rise = _air_rise(rise,spot.y)
	if warning:
		warning.hide()
		warning.queue_free()
	warning = _pin(fx.boundary(point,radius,false,_top(point)))
	shade = _pin(fx.boundary(point,radius-.12,true,_top(point)))


# Keep the initial aim when a short radial step can clear the water.
# At a wall or ledge, turn before the tell until the player has dry footing.
func _escape_open(at: Vector3) -> bool:
	var foot: Vector3 = show.run.body.position
	var flat := (foot-at).slide(UP)
	var radii := Seal.SEA_RADII if water_move else Seal.RADII
	if not Seal.touches(flat.length(),radii):
		return true
	for side in [-1.,1.]:
		var target: Vector3 = foot+flat.normalized()*side*1.45
		var floor_at: Vector3 = fx.ground(target,_top(foot))
		if Seal.touches((target-at).slide(UP).length(),radii) or (target-origin).slide(UP).length()<1.9:
			continue
		if (absf(floor_at.y-foot.y)<.65 or (water_move and floor_at.y<=.15)) and show.run.ray(foot+UP*.48,floor_at+UP*.48).is_empty():
			return true
	return false


func transition() -> void:
	_clean()
	origin = fx.ground(actor.position)
	actor.position = origin
	dir = origin.direction_to(d._flat_player(origin))
	_face(dir)
	water_move = on_water()
	ringed = true
	if ringed and not _escape_open(origin+dir*1.98):
		for angle in [.45,-.45,.9,-.9,1.57,-1.57,PI]:
			var aim := dir.rotated(UP,angle)
			if _escape_open(origin+aim*1.98):
				dir = aim
				_face(dir)
				break
	point = fx.ground(origin+dir*1.98)
	d.lock = point
	if water_move:
		point.y = show.run.angling.water_level(origin)+.05
		d.lock = point
	stamp = Seal.new()
	vfx.add_child(stamp)
	stamp.setup(fx,point,_top(point),water_move)
	show.run.notice("五重落印 · 躲到两环之间" if water_move else Seal.NOTICE,LIFT_SPAN)
	for i in 2:
		for j in 13:
			var jet: MeshInstance3D = art.shape(vfx,Vector3.ZERO,Vector3.ONE,"6bdada" if j%3 else "d4fff8")
			jet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			jet.transparency = .31
			streams.append(jet)
	for i in 9:
		fish.append(_fish(.27+.034*(i%4)))
	show.run.sound.play_at("pop_tide",origin)
	_go("lift",d.Phase.TELL,LIFT_SPAN,"借海落印 · 五环" if water_move else "借海落印 · 三环")
	show.record("锁定","落印",point)


func _lift(t: float) -> void:
	var h := Seal.lift(t)
	_pose(-.62+h*2.14,-.62+h*2.14,.45-.32*h,0.)
	var crown := point+UP*(.12+h*Seal.HEIGHT)
	stamp.animate(t)
	for i in 2:
		var palm := arms[i].to_global(Vector3(i*2.-1.,.23,-1.22))
		var rim := crown+actor.basis.x*(2.*i-1.)*2.63 + UP*.22
		for j in 13:
			var link := streams[i*13+j]
			var u := fmod(j/13.+t*3.,1.)
			link.visible = h>.08
			link.position = palm.lerp(rim,u)+actor.basis.x*(2*i-1)*.32*sin(PI*u)
			link.position += actor.basis.z*.14*sin(10.*u+17.*t)
			var radius := (.16+.19*sin(PI*u))*h
			link.scale = Vector3(radius,.46*h+.01,radius)
	if cooldown<=0. and t<.81:
		cooldown = .12
		for i in 2:
			var palm := arms[i].to_global(Vector3(i*2.-1.,.15,-1.12))
			fx.grains(palm,.53,3.36,true,42)
	for i in fish.size():
		var a := i*TAU/9.+t*3.4
		var axis := Vector3(cos(a),0,sin(a))
		fish[i].visible = t>.16
		var orbit: float = stamp.radii[i%stamp.radii.size()]
		fish[i].position = crown+axis*orbit+UP*(.35+.33*sin(3*a))
		fish[i].rotation = Vector3(.27*sin(a*3.),-a+PI,0.)
	if t>=.8 and not armed:
		armed = true
		show.run.sound.play_at("shell",point)
	if t>=1.:
		if veil:
			veil.hide()
		for jet in streams:
			jet.hide()
		_impact(true)


func _prepare_deposit(t: float) -> void:
	# Sand, dust and the opening ring belong to the committed spot, so nothing is
	# built while the ring is still following the target.
	if not frozen:
		return
	# Prepare one mesh at a time while the target is locked, before contact.
	if not opening and t>.08:
		opening = _pin(fx.boundary(point,3.12))
		opening.material_override.albedo_color = Color("77ffec")
		opening.hide()
	if far or point.y<=.15:
		return
	if not splash and t>.41:
		splash = Breakwater.new()
		vfx.add_child(splash)
		splash.prepare_dust(fx,point)
	if dunes.is_empty() and t>.23:
		dunes.append(_pin(fx.dune(point,actor.rotation.y)))
		for mesh in actor.find_children("*","MeshInstance3D",true,false):
			if mesh.get_parent()==actor or mesh.get_parent() in arms:
				mesh.material_overlay = silt


func _impact(seal: bool) -> void:
	if warning:
		warning.hide()
	if shade:
		shade.hide()
	var radius := DROP
	show.record("接地","落印" if seal else "陨石",point)
	var struck: bool = stamp.hits(show,show.run.body.position) if seal else show.in_disc(point,radius,show.run.body.position)
	if struck:
		show.predict("落印" if seal else "陨石",point)
		if show.finished:
			return
	else:
		show.status = "圈外或有遮挡"
	show.run.sound.play_at("hut_land" if seal else "land",point,-2.,16.,true)
	show.impact(point,1.18 if seal else (.83 if point.y<=.15 else 1.))
	if seal:
		for i in fish.size():
			fish[i].position.y = point.y+3.47+i*.31
			fish[i].set_meta("start",fish[i].position)
	if seal and ringed:
		# Keep impact spray independent of the number of rising droplets.
		for ring in stamp.radii.size():
			for j in 9:
				var at := stamp.sources[ring*Seal.COUNT+floori(j*Seal.COUNT/9.)]
				fx.grains(at,.32,5.4,true,28)
				if at.y>.16 and j%3==0:
					fx.grains(at,.48,3.2,false,16)
	elif far or point.y<=.15:
		_burst(point,5.7)
	else:
		if splash:
			splash.impact(0.)
			show.record("扬尘","触沙",point)
		else:
			fx.grains(point,1.71,5.58,false,666)
		fx.grains(point,2.02,3.25,false,382)
	if seal:
		rain_time = 0.
		for item in fish:
			item.reparent(fx)
			rain.append(item)
		fish.clear()
		_go("pull",d.Phase.STRIKE,.22,"拔钳")
		return
	_go("stuck",d.Phase.OPEN,3.42,"浪窝受困" if dunes.is_empty() else "卡沙 · 可反击")
	d.ring.visible = false
	opening.show()


func tick_rain(dt: float) -> void:
	if rain.is_empty():
		return
	rain_time += dt
	var t := rain_time/3.42
	for i in rain.size():
		var from: Vector3 = rain[i].get_meta("start")
		var v := clampf((t-.021*i)*3.16,0.,1.)
		var to: Vector3 = fx.ground(from)
		if i==8:
			to = actor.to_global(Vector3(.3,2.23,-.86))
		rain[i].position = from.lerp(to,v*v)+UP*.46*sin(v*PI)
		rain[i].rotation.z = 1.5*v+TAU*v
		if v>=1.:
			var slip := smoothstep(.36+.02*i,.61+.02*i,t)
			rain[i].position += Vector3(.27, -1.2 if i!=8 else -3., 1.8)*slip
			rain[i].visible = slip<.98
	if t>=.8:
		_clear_rain()


func _clear_rain() -> void:
	for item in rain:
		item.hide()
		item.queue_free()
	rain.clear()


func _open(t: float) -> void:
	if splash:
		splash.impact(d.clock)
	var press := smoothstep(0.,.087,t)*(1.-smoothstep(.78,.94,t))
	var squash := .125*sin(PI*sqrt(clampf(d.clock/.21,0.,1.)))
	actor.scale = Vector3(1.+squash*.42,1.-squash,1.+squash*.42)
	var pull := sin(PI*smoothstep(.83,1.,t))
	var struggle := sin(t*55.)*(.43+.57*smoothstep(.62,.83,t))
	actor.position = point+UP*(-press*.77+pull*.34+.05*struggle)
	actor.rotation.z = .067*struggle*press
	var arm_pitch := (-.18+.22*struggle)*press
	_pose(arm_pitch,arm_pitch,.22*press,.23,press)
	silt.set_shader_parameter("height", actor.position.y)
	silt.set_shader_parameter("deposit",press)
	for pile in dunes:
		pile.material_override.set_shader_parameter("raised",press-1.)
	if cooldown<=0. and t<.91:
		cooldown = .18 if t>.68 else .38
		fx.grains(point+UP*.43,1.48,2.27+pull*2.,dunes.is_empty(),83)
		if not dunes.is_empty():
			fx.grains(actor.position+UP*1.51,1.12,.61,false,115)
	if t>=.84 and not lifted:
		lifted = true
		show.run.sound.play_at("pop",point)
		fx.grains(point,1.4,3.31,dunes.is_empty())
	if t>=1.:
		_recover()


func step(dt: float,t: float) -> void:
	cooldown -= dt
	tick_dt = dt
	match mode:
		"tide","jump","wash","wade","land","ebb","sink","down": _tides(t)
		"meteor","side","gun","cut","leap","hops": _tell(t)
		"falling","dash","blade","shot","leap_air","hop": _attack(dt,t)
		"lift": _lift(t)
		"stuck": _open(t)
		"pull":
			if stamp:
				stamp.animate(1.,t)
			_pose(lerpf(-.91,.24,t),lerpf(-.91,.24,t),.22*(1.-t),.14)
			if t>=1.:
				_clean()
				show.finish()
		"rest":
			if breaker:
				var fade := smoothstep(0.,BREAKER_SETTLE,d.clock)
				_set_breaker(1.+BREAKER_SPEED*BREAKER_SPAN,BREAKER_HEIGHT*(1.-fade))
				if fade>=1.:
					_clear_breaker()
			_pose(.16,.22,0.,.14)
			if t>=1.:
				show.finish()
