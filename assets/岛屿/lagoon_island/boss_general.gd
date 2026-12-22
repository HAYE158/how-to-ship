extends RefCounted
## All phase boundaries are clock crossings. VFX refer to the locked world
## coordinates, never a second target sampled at impact.
const Breakwater := preload("boss_breakwater.gd")
const UP := Vector3.UP
var splash: Breakwater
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
var paid := false
var retreat := false
var point := Vector3.ZERO
var warning: Node3D
var shade: MeshInstance3D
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
var roll: Node3D
var opening: MeshInstance3D


func bind(owner) -> void:
	show = owner
	d = show.duel
	actor = d.actor
	fx = show.cues
	art = show.run.art
	for side in [-1,1]:
		arms.append(actor.get_node("Port" if side==-1 else "Starboard"))
		eyes.append(actor.get_node("Eye%d" % side))
		for j in 3:
			feet.append(actor.get_node("Leg%d_%d" % [side,j]))
	silt.shader = preload("boss_silt.gdshader")
	silt.set_shader_parameter("grain",fx.GRAIN)


func start(owner, id: String) -> void:
	bind(owner)
	far = id in ["sea","pool"]
	paid = far
	water = FAR if far else SEA
	actor.position = water if far else fx.ground(bank)
	begin_move(id)


func begin_move(id: String) -> void:
	_clean()
	lifted = false
	cooldown = 0.
	actor.rotation.z = 0.
	actor.rotation.x = 0.
	origin = actor.position
	dir = actor.position.direction_to(d._flat_player(actor.position))
	_face(dir)
	_pose(.12,.12,0.,0.)
	match id:
		"rise","sea":
			actor.position = water-UP*2.85
			dir = (bank-water).slide(UP).normalized() if not far else Vector3.BACK
			_face(dir)
			actor.hide()
			_go("tide",d.Phase.ARRIVAL,2.63,"气泡涌动")
			splash = Breakwater.new()
			vfx.add_child(splash)
			splash.prepare_sea(fx,water)
			show.record("气泡","起涌",water)
		"ebb": dawn()
		"side":
			_face(dir.rotated(UP,PI*.5))
			_go(id,d.Phase.TELL,1.55,"横行霸道")
		"meteor","pool": _go("meteor",d.Phase.TELL,1.36,"蟹壳陨石")
		"gun":
			projectile = _fish(.61)
			_go(id,d.Phase.TELL,1.91,"海鲜炮台")
		"cut": _go(id,d.Phase.TELL,1.61,"潮汐剪刀")
		"seal": transition()


func _clean() -> void:
	if vfx:
		vfx.hide()
		vfx.queue_free()
	vfx = art.anchor(fx)
	splash = null
	if is_instance_valid(roll):
		roll.hide()
		roll.queue_free()
	for mesh in actor.find_children("*","MeshInstance3D",true,false):
		mesh.material_overlay = null
	dunes.clear()
	fish.clear()
	streams.clear()
	opening = null
	warning = null
	shade = null
	projectile = null
	veil = null
	armed = false


func _go(next: String,phase: int,span: float,label: String) -> void:
	mode = next
	show.stage(phase,span,label)


func _face(axis: Vector3) -> void:
	actor.rotation.y = atan2(-axis.x,-axis.z)


func _pose(left: float,right: float,squeeze: float,stride: float,panic := 0.) -> void:
	for i in 2:
		var side := i*2.-1.
		arms[i].rotation = Vector3(left if i==0 else right,side*squeeze,-side*.058*sin(show.elapsed*6.))
		eyes[i].rotation.z = .12*stride*sin(show.elapsed*9.) + panic*.32*sin(show.elapsed*14.+i) - side*.11*squeeze
		eyes[i].rotation.y = .57*panic*cos(show.elapsed*9.)
		for j in 3:
			var k := i*3+j
			var gait: float = show.elapsed*14.+(i+j)*PI+j*.37
			feet[k].rotation.z = side*(stride*.47*sin(gait) - squeeze*.74 + panic*.69*sin(gait*1.34))
			feet[k].position.y = .79 + stride*.23*maxf(0.,cos(gait))
			feet[k].position.x = side*(1.76+.14*j-.49*squeeze+.18*stride*sin(gait))


func _fish(size: float) -> Node3D:
	return art.item(vfx,art.Items.Id.FISH_SILVER,size)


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
	_clean()
	actor.scale = Vector3.ONE
	show.pending = false
	show.record("取消",reason)
	show.status = reason
	if d.ring:
		d.ring.hide()
	lifted = mode in ["falling","jump"]


func dawn() -> void:
	if paid:
		show.status = "潮印召唤 · 天亮不退"
		return
	if retreat or mode=="down" or show.finished:
		return
	retreat = true
	if mode=="tide":
		_cancel("黎明 · 预警消退")
		actor.hide()
		show.finish()
		return
	_cancel("天亮 · 无害归海")
	if show==show.run.duel.preview:
		show.run.map.voyage.preview = 6.
	origin = actor.position
	_go("land" if lifted else "ebb",d.Phase.ARRIVAL,.61 if lifted else 3.98,"无害回落" if lifted else "天亮归海")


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


func _tides(t: float) -> void:
	var wave := sin(show.elapsed*9.)
	match mode:
		"tide":
			splash.boil(t,show.run.sound)
			if t>.6:
				d.text = "水面隆起"
			actor.position.y = water.y - 2.86 + t*1.49
			if t>=1.:
				actor.show()
				splash.surge(0.,0.,false)
				show.record("水柱","破水",water)
				_burst(water,7.1)
				_go("jump",d.Phase.ARRIVAL,BREACH_RISE+sqrt(2.*BREACH_HEIGHT/gravity),"破水跃起")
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
				_go("wade",d.Phase.ARRIVAL,3.79,"横行水面" if far else "涉水登岸")
		"wade","ebb":
			var end := bank if mode=="wade" else water
			if far and mode=="wade" and bank==BANK:
				end = water+Vector3(0,0,4.2)
			var from := water if mode=="wade" else origin
			var q: Vector3 = show.route_point(from,end,smoothstep(0.,1.,t))
			var walk := (q-actor.position).slide(UP).normalized()
			if walk.length_squared()>.1:
				var yaw := atan2(-walk.x,-walk.z)+1.16
				actor.rotation.y = lerp_angle(actor.rotation.y,yaw,.081)
			actor.position = fx.ground(q)+UP*(.052*wave - .34*(1.-smoothstep(.11,.52,fx.ground(q).y)))
			actor.rotation.z = .052*wave
			_pose(.19+.22*wave,.54-.31*wave,0.,1.)
			if cooldown<=0.:
				cooldown = .31
				fx.grains(fx.ground(q),1.56,1.87,true,53)
				if actor.position.y<.15:
					fx.ripple(fx.ground(q),2.45)
			if t>=1.:
				if mode=="wade":
					show.status = "潮印 · 水面就位" if far else "登岸 · 中立"
					show.finish()
				else:
					_go("sink",d.Phase.ARRIVAL,1.97,"没入水中")
		"land":
			actor.position = origin.lerp(fx.ground(origin),t*t)
			if t>=1.:
				origin = actor.position
				_go("ebb",d.Phase.ARRIVAL,3.98,"天亮归海")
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
			point = fx.ground(origin + (aim-origin).limit_length(4.67 if not far else 3.4))
			warning = _pin(fx.boundary(point,DROP))
			shade = _pin(fx.boundary(point,DROP-.12,true))
		"side","cut":
			point = origin+dir*(11.9 if mode=="side" else 15.)
			warning = _pin(fx.lane(origin,dir,origin.distance_to(point),1.31 if mode=="side" else 1.69,"ffad37" if mode=="side" else "81fcff"))
		"gun":
			point = aim+UP*.96
			warning = _pin(fx.lane(origin,dir,14.,.61,"ffbb49"))
	d.lock = point
	show.record("锁定",mode,point)


func _tell(t: float) -> void:
	if not armed and t>=.23:
		_lock()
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
				warning.hide()
				if _muzzle_blocked(1.54):
					return
				dir = projectile.position.direction_to(point)
				_go("shot",d.Phase.STRIKE,1.39,"弹射")
				show.run.sound.play_at("shell",projectile.position)
		"cut":
			_pose(-.66*prep,1.46*prep,.32*prep,.14)
			if t>=1.:
				projectile = _pin(fx.water(true))
				projectile.position = fx.ground(origin+dir*1.84)
				if _muzzle_blocked(.56):
					return
				projectile.rotation.y = actor.rotation.y
				show.run.sound.play_at("crack",projectile.position)
				_go("blade",d.Phase.STRIKE,1.37,"水刃前推")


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


func _attack(dt: float,t: float) -> void:
	match mode:
		"dash":
			var before := actor.position
			var after: Vector3 = fx.ground(origin.lerp(point,smoothstep(0.,1.,t)))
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
				var chip: Node3D = art.item(vfx,art.Items.Id.SCALLOP_SHELL,.17)
				chip.position = after+UP*.19
				chip.rotation.z = t*11.
			if t>=1.:
				_recover()
		"shot","blade":
			var blade := mode=="blade"
			_pose(-.51 if blade else .86,.98-1.32*smoothstep(0.,.21,t),.78*(1.-t),.18)
			var a := projectile.position
			var b := a+dir*dt*(9.6 if blade else 14.8)
			var offset := UP*.56 if blade else Vector3.ZERO
			var hit: Dictionary = show.run.ray(a+offset,b+offset)
			if blade:
				b = fx.ground(b)
				projectile.material_override.set_shader_parameter("progress",t)
				if cooldown<=0.:
					cooldown = .092
					fx.grains(b,.93,1.77,true,36)
			else:
				projectile.rotation.z += dt*9.
			if hit:
				b = hit.position-offset
			projectile.position = b
			if show.run.ray(a+offset,show.run.body.position+UP*.93).is_empty():
				show.swept(a,b,1.69 if blade else .61,"水刃" if blade else "鱼弹")
				if show.finished:
					return
			if t>=1. or hit:
				fx.grains(b,.42,3.41,true)
				_recover()
		"falling":
			_prepare_deposit(false,t)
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


func _recover() -> void:
	_clean()
	origin = actor.position
	_go("rest",d.Phase.RECOVER,.91,"收势")


func transition() -> void:
	_clean()
	origin = fx.ground(actor.position)
	actor.position = origin
	dir = origin.direction_to(d._flat_player(origin))
	_face(dir)
	point = fx.ground(origin+dir*1.98)
	d.lock = point
	warning = _pin(fx.boundary(point,SLAM))
	veil = _pin(fx.water(false))
	for i in 2:
		for j in 13:
			var jet: MeshInstance3D = art.shape(vfx,Vector3.ZERO,Vector3.ONE,"6bdada" if j%3 else "d4fff8")
			jet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			jet.transparency = .31
			streams.append(jet)
	for i in 9:
		fish.append(_fish(.27+.034*(i%4)))
	show.run.sound.play_at("pop_tide",origin)
	_go("lift",d.Phase.TELL,2.82,"借海落印 · 五米")
	show.record("锁定","落印",point)


func _lift(t: float) -> void:
	_prepare_deposit(true,t)
	var gather := smoothstep(.06,.71,t)
	var drop := smoothstep(.86,1.,t)
	var h := gather*(1.-drop)
	_pose(-.62+h*2.14,-.62+h*2.14,.45-.32*h,0.)
	veil.position = point+UP*(.12+h*4.41)
	veil.scale = Vector3.ONE*(.12+.88*gather)
	veil.material_override.set_shader_parameter("progress",t)
	for i in 2:
		var palm := arms[i].to_global(Vector3(i*2.-1.,.23,-1.22))
		var rim := veil.position+actor.basis.x*(2.*i-1.)*2.63 + UP*.22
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
		fish[i].position = veil.position+axis*(3.22+.43*sin(i))*gather+UP*(.35+.33*sin(3*a))
		fish[i].rotation = Vector3(.27*sin(a*3.),-a+PI,0.)
	if t>=.8 and not armed:
		armed = true
		show.run.sound.play_at("shell",point)
	if t>=1.:
		veil.hide()
		for jet in streams:
			jet.hide()
		_impact(true)


func _prepare_deposit(seal: bool,t: float) -> void:
	# Prepare one mesh at a time while the target is locked, before contact.
	if not opening and t>.08:
		opening = _pin(fx.boundary(point,3.12))
		opening.material_override.albedo_color = Color("77ffec")
		opening.hide()
	if far or point.y<=.15:
		return
	if not seal and not splash and t>.41:
		splash = Breakwater.new()
		vfx.add_child(splash)
		splash.prepare_dust(fx,point)
	if seal:
		if dunes.size()<2 and t>.23+.24*dunes.size():
			var side := 2.*dunes.size()-1.
			var palm: Vector3 = fx.ground(point + actor.basis.x*side*1.72)
			dunes.append(_pin(fx.dune(palm,actor.rotation.y,.59)))
	elif dunes.is_empty() and t>.23:
		dunes.append(_pin(fx.dune(point,actor.rotation.y)))
		for mesh in actor.find_children("*","MeshInstance3D",true,false):
			if mesh.get_parent()==actor or mesh.get_parent() in arms:
				mesh.material_overlay = silt


func _impact(seal: bool) -> void:
	warning.hide()
	if shade:
		shade.hide()
	var radius := SLAM if seal else DROP
	show.record("接地","落印" if seal else "陨石",point)
	if show.in_disc(point,radius,show.run.body.position):
		show.predict("落印" if seal else "陨石",point)
		if show.finished:
			return
	else:
		show.status = "圈外或有遮挡"
	show.run.sound.play_at("hut_land" if seal else "land",point,-2.,16.,true)
	show.impact(point,1.18 if seal else (.83 if point.y<=.15 else 1.))
	if seal:
		roll = show.run.effects.ground_burst(point,4.9,22,1.26)
		roll.reparent(vfx)
		for cloud in show.run.effects.rolling_clouds:
			var p: Vector3 = fx.ground(point+cloud.dir*3.9)
			if p.y<=.15:
				cloud.mesh.hide()
				cloud.mesh.scale = Vector3.ONE*.01
				cloud.life = .001
				fx.grains(p,1.,5.,true,82)
			elif p.distance_to(show.run.cam.position)<2.23:
				cloud.size *= .34
		for i in fish.size():
			fish[i].position.y = point.y+3.47+i*.31
			fish[i].set_meta("start",fish[i].position)
	if far or point.y<=.15:
		_burst(point,5.7)
	else:
		if splash:
			splash.impact(0.)
			show.record("扬尘","触沙",point)
		else:
			fx.grains(point,1.71,5.58,false,666)
		fx.grains(point,2.02,3.25,false,382)
	_go("stamp" if seal else "stuck",d.Phase.OPEN,3.42,"双钳陷地" if seal else ("浪窝受困" if dunes.is_empty() else "卡沙 · 可反击"))
	d.ring.visible = false
	opening.show()


func _open(t: float) -> void:
	var stamp := mode=="stamp"
	if splash:
		splash.impact(d.clock)
	var press := smoothstep(0.,.087,t)*(1.-smoothstep(.78,.94,t))
	if not stamp:
		# Compress on contact, settle into the sand and release without a second hit.
		var squash := .125*sin(PI*sqrt(clampf(d.clock/.21,0.,1.)))
		actor.scale = Vector3(1.+squash*.42,1.-squash,1.+squash*.42)
	var pull := sin(PI*smoothstep(.83,1.,t))
	var struggle := sin(t*55.)*(.43+.57*smoothstep(.62,.83,t))
	var base := origin if stamp else point
	actor.position = base+UP*(-press*(.17 if stamp else .77)+pull*.34+.05*struggle)
	actor.rotation.z = .067*struggle*press
	var arm_pitch := (-.91 if stamp else -.18+.22*struggle)*press
	_pose(arm_pitch,arm_pitch,.22*press,.23,press)
	silt.set_shader_parameter("height", actor.position.y)
	silt.set_shader_parameter("deposit",press)
	for pile in dunes:
		pile.material_override.set_shader_parameter("raised",press-1.)
	if cooldown<=0. and t<.91:
		cooldown = .18 if t>.68 else .38
		fx.grains(point+UP*.43,1.48,2.27+pull*2.,dunes.is_empty(),83)
		if not stamp and not dunes.is_empty():
			fx.grains(actor.position+UP*1.51,1.12,.61,false,115)
	for i in fish.size():
		var from: Vector3 = fish[i].get_meta("start")
		var v := clampf((t-.021*i)*3.16,0.,1.)
		var to: Vector3 = fx.ground(from)
		if i==8:
			to = actor.to_global(Vector3(.3,2.23,-.86))
		fish[i].position = from.lerp(to,v*v)+UP*.46*sin(v*PI)
		fish[i].rotation.z = 1.5*v+TAU*v
		if v>=1.:
			var slip := smoothstep(.36+.02*i,.61+.02*i,t)
			fish[i].position += Vector3(.27, -1.2 if i!=8 else -3., 1.8)*slip
			fish[i].visible = slip<.98
	if t>=.84 and not lifted:
		lifted = true
		show.run.sound.play_at("pop",point)
		fx.grains(point,1.4,3.31,dunes.is_empty())
	if t>=1.:
		_recover()


func step(dt: float,t: float) -> void:
	cooldown -= dt
	match mode:
		"tide","jump","wash","wade","land","ebb","sink","down": _tides(t)
		"meteor","side","gun","cut": _tell(t)
		"falling","dash","blade","shot": _attack(dt,t)
		"lift": _lift(t)
		"stamp","stuck": _open(t)
		"rest":
			_pose(.16,.22,0.,.14)
			if t>=1.:
				show.finish()
