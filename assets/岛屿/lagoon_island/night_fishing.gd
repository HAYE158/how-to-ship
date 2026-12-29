extends Node3D
## The lagoon's local rowing and fishing activity.
const Items := preload("res://scripts/prototype/shore_items.gd")
const Canoe := preload("res://scripts/vehicles/canoe.gd")
const Ecology := preload("ecology.gd")
const MOOR := Vector3(32.9,0,18.75)
const SCHOOL := Vector3(-74,0,90)
const PIER := Vector3(33.7,1.22,13.68)
enum Mode { SHORE, DECK, ROW }
var mode := Mode.SHORE
var life: Ecology
var boat: Canoe
var speed := 0.
var last_pos := MOOR
var _on_deck_phys := false
var trail := 0.
var found := false
var fish: Array[MeshInstance3D] = []
var motes: MultiMeshInstance3D
const REEF_DOTS := 296
const ROUTE_DOTS := 800
var route_points := PackedVector3Array()
var line: MeshInstance3D
var cork: MeshInstance3D
var rod: MeshInstance3D
var cast := -1.
var hooked := false
var reeling := false
var caught_day := -1
var night := false
var day := 0
var elapsed := 0.
var lamp: OmniLight3D


func setup(world: Ecology) -> void:
	life = world
	boat = preload("res://assets/船/木舟/canoe.tscn").instantiate()
	boat.position = MOOR+Vector3.UP*.16
	boat.rotation.y = 2.51
	boat.process_physics_priority = -20
	# The prototype's 26 m training radius is not a boundary of this island.
	boat.shore_range = INF
	add_child(boat)
	boat.configure(wave)
	var mat := ShaderMaterial.new()
	mat.shader = preload("shoal.gdshader")
	for i in 24:
		var model: MeshInstance3D = Items.scene_for(Items.Id.MOONFIN).instantiate()
		model.material_override = mat
		model.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(model)
		model.scale = Vector3.ONE*(.55+.21*sin(i*2.4))
		model.hide()
		fish.append(model)
	var dots := MultiMesh.new()
	dots.transform_format = MultiMesh.TRANSFORM_3D
	dots.instance_count = REEF_DOTS+ROUTE_DOTS
	# Sample the mouth, bend and coast from lagoon_water.gdshader once.
	for i in ROUTE_DOTS:
		var d := (i+.5)*112./ROUTE_DOTS
		var point: Vector3
		var normal: Vector3
		if d<26.:
			var z := 30.+d
			point = Vector3(19.55+3.*(1.-smoothstep(28.,38.,z))-3.55*smoothstep(46.,59.,z),0,z)
			normal = Vector3.RIGHT
		elif d<53.:
			var angle := (d-26.)*PI/54.
			normal = Vector3(cos(angle),0,sin(angle))
			point = Vector3(-1.,0,56.)+normal*17.
		else:
			var west := d-52.
			point = Vector3(-west,0,73.+12.*smoothstep(1.,26.,west)+5.*smoothstep(26.,55.,west))
			normal = Vector3.BACK
		route_points.append(point+normal*((1.17 if i%2 else -1.17)+.66*sin(i*37.1)))
	var point := SphereMesh.new()
	point.radius = .042
	point.height = .085
	point.radial_segments = 6
	point.rings = 3
	var luminous := StandardMaterial3D.new()
	luminous.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	luminous.albedo_color = Color(.17,1.64,2.4)
	point.material = luminous
	dots.mesh = point
	motes = MultiMeshInstance3D.new()
	motes.multimesh = dots
	motes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(motes)
	lamp = OmniLight3D.new()
	lamp.light_color = Color("9eeafa")
	lamp.omni_range = 5.3
	lamp.light_energy = 1.64
	boat.add_child(lamp)
	lamp.position = Vector3(0,1.71,0)
	rod = _pole(.037,Color("9a6139"))
	line = _pole(.009,Color("f1ffcc"))
	cork = MeshInstance3D.new()
	var float_mesh := SphereMesh.new()
	float_mesh.radius = .123
	float_mesh.height = .37
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.albedo_color = Color(2.1,.54,.046)
	float_mesh.material = paint
	cork.mesh = float_mesh
	add_child(cork)
	_finish()


func _pole(radius: float,tint: Color) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	var tube := CylinderMesh.new()
	tube.top_radius = radius*.63
	tube.bottom_radius = radius
	tube.height = 1.
	tube.radial_segments = 7
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.emission_enabled = true
	mat.emission = tint*.36
	tube.material = mat
	part.mesh = tube
	add_child(part)
	return part


func _stretch(part: MeshInstance3D,a: Vector3,b: Vector3) -> void:
	var v := b-a
	part.transform = Transform3D(Basis(Quaternion(Vector3.UP,v.normalized())).scaled_local(Vector3(1,v.length(),1)),(a+b)*.5)


func is_player_in_water(feet: Vector3) -> bool:
	return feet.y < 0.05 and not boat.is_over_deck(feet)


func is_moored_at_pier() -> bool:
	return not boat.sunk and (boat.is_moored_near(MOOR, 3.2) or boat.is_moored_near(PIER, 5.8))


func is_water_climb(feet: Vector3) -> bool:
	if boat.sunk or mode!=Mode.SHORE or not is_player_in_water(feet):
		return false
	# Keep the horizontal footprint, but don't let wave pitch bury the bow/stern
	# interaction below the shared local-space threshold.
	var probe := feet
	if life.journey:
		var surface: float = life.journey.angling.water_level(feet)
		if surface-feet.y>life.journey.water.SINK_LIMIT+.25:
			return false
		probe.y = maxf(feet.y,surface-1.5)
	return boat.can_climb_from_water(probe,true)


func is_near_boat_hull(feet: Vector3) -> bool:
	if boat.sunk or mode != Mode.SHORE:
		return false
	if is_water_climb(feet):
		return true
	if is_moored_at_pier() and feet.distance_to(PIER) <= 2.6:
		return true
	var local := boat.to_local(feet)
	return (
		absf(local.x) <= Canoe.CLIMB_HALF_WIDTH and local.z >= Canoe.CLIMB_BOW_Z and local.z <= Canoe.CLIMB_STERN_Z
		and local.y >= Canoe.CLIMB_MIN_Y and local.y <= Canoe.CLIMB_MAX_Y + 0.6
	)


func can_board_now(feet: Vector3) -> bool:
	if boat.sunk or mode != Mode.SHORE:
		return false
	if life.journey and not life.journey.data.boat:
		return false
	return is_near_boat_hull(feet)


func board_onto_deck(feet: Vector3) -> bool:
	if boat.sunk or mode != Mode.SHORE:
		return false
	if life.journey and not life.journey.data.boat:
		return false
	var entry := boat.board_entry_position(feet)
	if life.walking and life.journey:
		life.player.position = entry
		life.player.velocity = Vector3.ZERO
	if not life.journey:
		life.equip(-1)
	mode = Mode.DECK
	_on_deck_phys = life.journey != null
	if life.journey:
		life.journey.ride = false
		life.journey.board.hide()
	life.hud.show()
	return true


func sit_to_row() -> bool:
	if boat.sunk or mode != Mode.DECK or cast >= 0.0:
		return false
	if life.journey and life.walking and not boat.can_sit_rower(life.player.position):
		return false
	mode = Mode.ROW
	_on_deck_phys = true
	life.hud.visible = false
	return true


func stand_from_row() -> void:
	if mode != Mode.ROW:
		return
	mode = Mode.DECK
	speed = 0.0
	boat.set_rower(0)
	_on_deck_phys = true
	if life.walking and not boat.sunk:
		var exit_pos := boat.seat_exit_position()
		if exit_pos.is_finite():
			life.player.position = exit_pos
			life.player.velocity = Vector3.ZERO
	life.hud.show()


func step_off_deck() -> void:
	if mode != Mode.DECK:
		return
	mode = Mode.SHORE
	_on_deck_phys = false
	_finish()
	if life.journey:
		life.journey.angling.reset()
	life.hud.show()


func handle_sink(body: CharacterBody3D) -> void:
	var drop_pos := boat.global_position
	var was_aboard := mode != Mode.SHORE
	mode = Mode.SHORE
	speed = 0.0
	_on_deck_phys = false
	boat.set_rower(0)
	_finish()
	life.hud.show()
	if was_aboard and is_instance_valid(body):
		body.position = Vector3(drop_pos.x, -0.58, drop_pos.z)
		body.velocity = Vector3(0.0, -1.2, 0.0)


func try_disembark_at_pier() -> String:
	if mode == Mode.SHORE:
		return "当前不在船上"
	if boat.sunk:
		return "木舟已沉没"
	if not is_moored_at_pier():
		var dist := boat.global_position.distance_to(MOOR)
		return "未靠泊栈桥（距泊位 %.1f 米），划回泊位按 Shift+Q 上岸或走到船边跳水" % dist
	if speed > 1.8:
		return "木舟尚未停稳，请先减速再离船"
	mode = Mode.SHORE
	speed = 0.0
	_on_deck_phys = false
	boat.set_rower(0)
	if not life.journey and not boat.sunk:
		boat.reset()
		last_pos = MOOR
	_finish()
	life.hud.show()
	if life.walking:
		life.player.position = PIER
		life.player.velocity = Vector3.ZERO
		if not life.journey:
			life.cam.position = PIER + Vector3.UP * 1.62
			life.cam.look_at(PIER + Vector3(6.0, 1.0, -2.14))
			if life.hand:
				life.hand.show()
	return ""


func leave(reset_boat := true) -> void:
	if mode == Mode.SHORE and not reset_boat:
		return
	var was_aboard := mode != Mode.SHORE
	mode = Mode.SHORE
	speed = 0.0
	_on_deck_phys = false
	boat.set_rower(0)
	if reset_boat and not boat.sunk:
		boat.reset()
		last_pos = MOOR
	_finish()
	life.hud.show()
	if was_aboard and life.walking:
		life.player.position = PIER
		life.player.velocity = Vector3.ZERO
		life.cam.position = PIER + Vector3.UP * 1.62
		life.cam.look_at(PIER + Vector3(6.0, 1.0, -2.14))
		if life.hand:
			life.hand.show()


func action(event: InputEvent) -> bool:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_E:
			if mode == Mode.SHORE:
				if life.target != null and life.target.loose:
					return false
				if not can_board_now(life.player.position):
					return false
				return board_onto_deck(life.player.position)
			elif mode == Mode.DECK:
				if cast < 0.0:
					return sit_to_row()
				return true
			else:
				stand_from_row()
				return true
		if mode != Mode.SHORE:
			if event.physical_keycode == KEY_Q:
				if is_moored_at_pier():
					try_disembark_at_pier()
				return true
			if not life.journey or mode == Mode.ROW:
				return event.physical_keycode in [KEY_W, KEY_A, KEY_S, KEY_D, KEY_Q, KEY_1, KEY_2, KEY_3, KEY_4]
			return false
	if mode != Mode.SHORE and not life.journey and event is InputEventMouseButton:
		if event.pressed and event.button_index == MOUSE_BUTTON_LEFT and mode == Mode.DECK:
			if cast < 0.0 and found and night and boat.position.distance_to(SCHOOL) < 5.7 and caught_day != day:
				if life.slots.has(0):
					cast = 0.0
				else:
					life.blocked = 0.52
			elif cast > 1.6 and cast < 4.0 and hooked:
				reeling = true
				cast = 4.0
		return true
	return false


func _finish() -> void:
	cast = -1.
	hooked = false
	reeling = false
	cork.hide()
	rod.hide()
	line.hide()


func _fishing(delta: float) -> void:
	if cast<0.:
		return
	if not night:
		_finish()
		return
	cast += delta
	var base := boat.position+boat.basis*Vector3(.43,.52,-.73)
	var tip := base+boat.basis*Vector3(.38,1.81-.28*sin(minf(cast,.7)*4.4),-1.81)
	var strike := boat.position+boat.basis.x*2.21-boat.basis.z*3.38
	strike.y = .16+.057*sin(elapsed*5.)
	var t := smoothstep(0.,.75,cast)
	var float_pos := tip.lerp(strike,t)+Vector3.UP*sin(PI*t)*1.18
	if cast>=1.6 and cast<4.:
		hooked = true
		float_pos.y -= .235+.155*sin(cast*14.)
	elif cast>=4.:
		if not reeling:
			_finish()
			return
		var reel := smoothstep(4.,4.83,cast)
		float_pos = strike.lerp(base,reel)+Vector3.UP*1.1*sin(PI*reel)
		fish[0].position = float_pos
		if cast>=4.83:
			if life.receive(Items.Id.MOONFIN):
				caught_day = day
				life.equip(-1)
			_finish()
			return
	cork.visible = true
	cork.position = float_pos
	_stretch(rod,base,tip)
	_stretch(line,tip,float_pos)
	line.show()
	rod.show()


func update(delta: float, clock: float, is_night: bool, today: int) -> void:
	elapsed += delta
	day = today
	night = is_night
	var available := night and caught_day != day
	if not available:
		found = false
		trail = 0.
	lamp.visible = night
	motes.visible = available
	if motes.visible:
		for i in ROUTE_DOTS:
			var q := route_points[i]
			var drift := .65*sin((q.z-q.x)*.58-elapsed*.9)
			q.x -= drift*(1.-smoothstep(55.,73.,q.z))
			q.z -= drift*smoothstep(55.,73.,q.z)
			q.y = wave(q)+.105+.051*sin(elapsed*2.+i)
			var size := .72+.48*sin(i*2.37+elapsed*2.4)
			motes.multimesh.set_instance_transform(REEF_DOTS+i,Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*size),q))
		for i in REEF_DOTS:
			var x := -58.-fmod(i*.121+elapsed*.28,19.)
			var z := 90.-sin(x*.62+clock*.48)*.92+(1.44+1.32*sin(clock*.89+x*.37))*(1 if i%2 else -1)+sin(i*4.1)*.63
			var s := .65+.46*sin(elapsed*2.4+i)
			motes.multimesh.set_instance_transform(i,Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*s),Vector3(x,.09+.078*sin(elapsed*2.+i),z)))
	for i in fish.size():
		var f := fish[i]
		f.visible = available
		if f.visible:
			var a := i*2.4+elapsed*(.84+.12*cos(i))
			var p := SCHOOL+Vector3(cos(a)*(2.62+.62*sin(i)),.036+.12*cos(a*2.7)+.47*pow(maxf(0.,sin(2.*a)),12.),sin(a)*(2.2+.89*cos(i*4.)))
			var local := boat.to_local(p)
			var clear := Vector2(local.x/1.57,local.z/2.96).length()
			if clear<1.:
				p = boat.to_global(Vector3(local.x/maxf(clear,.01),local.y,local.z/maxf(clear,.01)))
			f.position = p
			f.rotation.y = atan2(-cos(a),-sin(a))
			f.rotation.z = .22*sin(2.*a)
	var rowing := mode==Mode.ROW and not boat.sunk
	boat.set_rower(1 if rowing else 0)
	var fast := Input.is_action_pressed("sprint")
	var near_school := boat.position.distance_to(SCHOOL)<19.
	boat.cruise_speed = 9.2 if fast else (1.84 if available and near_school else 6.75)
	var steering: bool = rowing and not (life.journey and life.journey.busy())
	boat.drive = Vector2(Input.get_axis("move_left","move_right"),Input.get_axis("move_back","move_forward")) if steering else Vector2.ZERO
	speed = 0.0 if boat.sunk else boat.linear_velocity.slide(Vector3.UP).length()
	if life.journey and life.walking:
		var p: Vector3 = life.player.position
		if boat.sunk:
			if mode != Mode.SHORE:
				handle_sink(life.player)
		elif mode == Mode.DECK and _on_deck_phys:
			if not boat.is_near_deck_surface(p):
				step_off_deck()
		elif mode == Mode.SHORE and life.player.is_on_floor() and boat.is_over_deck(p):
			mode = Mode.DECK
			_on_deck_phys = true
	if rowing and available and near_school and speed<2.25 and absf(boat.drive.y)>.1:
		trail += (boat.position-last_pos).slide(Vector3.UP).length()
		found = trail>=6.
	last_pos = boat.position
	if mode!=Mode.SHORE and not life.journey:
		life.cam.position = boat.position+boat.basis.z*4.4+Vector3.UP*2.64
		life.cam.look_at(boat.position-boat.basis.z*2.94+Vector3.UP*.46)
		_fishing(delta)


func wave(p: Vector3) -> float:
	return .056*sin(.68*p.x+.28*p.z-elapsed*1.3)+.034*sin(.24*p.x-.89*p.z+elapsed*1.6)
