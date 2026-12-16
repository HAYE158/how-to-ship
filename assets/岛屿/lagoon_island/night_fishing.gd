extends Node3D
## The lagoon's local rowing and fishing activity.
const Items := preload("res://scripts/prototype/shore_items.gd")
const Ecology := preload("ecology.gd")
const MOOR := Vector3(32.9,0,18.75)
const SCHOOL := Vector3(-74,0,90)
const PIER := Vector3(33.7,1.22,13.68)
enum Mode { SHORE, DECK, ROW }
var mode := Mode.SHORE
var life: Ecology
var boat: RigidBody3D
var speed := 0.
var last_pos := MOOR
var trail := 0.
var found := false
var fish: Array[MeshInstance3D] = []
var motes: MultiMeshInstance3D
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
	dots.instance_count = 296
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


func leave() -> void:
	if mode==Mode.SHORE:
		return
	mode = Mode.SHORE
	speed = 0.
	boat.set_rower(0)
	boat.reset()
	last_pos = MOOR
	_finish()
	life.hud.show()
	if life.walking:
		life.player.position = PIER
		life.player.velocity = Vector3.ZERO
		life.cam.position = PIER+Vector3.UP*1.62
		life.cam.look_at(PIER+Vector3(6.,1.,-2.14))
		if life.hand:
			life.hand.show()


func action(event: InputEvent) -> bool:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode==KEY_E:
			if mode==Mode.SHORE:
				if life.target!=null and life.target.loose:
					return false
				if life.player.position.distance_to(PIER)>2.24 or (life.journey and not life.journey.data.boat):
					return false
				life.equip(-1)
				mode = Mode.DECK
			elif mode==Mode.DECK:
				if cast<0.:
					mode = Mode.ROW
			else:
				mode = Mode.DECK
				speed = 0.
			life.hud.visible = mode!=Mode.ROW
			return true
		if mode!=Mode.SHORE:
			if event.physical_keycode==KEY_Q and boat.position.distance_to(MOOR)<2.85:
				leave()
			return event.physical_keycode in [KEY_W,KEY_A,KEY_S,KEY_D,KEY_Q,KEY_1,KEY_2,KEY_3,KEY_4]
	if mode!=Mode.SHORE and event is InputEventMouseButton:
		if event.pressed and event.button_index==MOUSE_BUTTON_LEFT and mode==Mode.DECK:
			if cast<0. and found and night and boat.position.distance_to(SCHOOL)<5.7 and caught_day!=day:
				if life.slots.has(0):
					cast = 0.
				else:
					life.blocked = .52
			elif cast>1.6 and cast<4. and hooked:
				reeling = true
				cast = 4.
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


func update(delta: float, clock: float, dark: float, today: int) -> void:
	elapsed += delta
	day = today
	night = dark>.65
	if not night:
		found = false
		trail = 0.
	lamp.visible = night
	var near := life.cam.position.distance_to(SCHOOL)<79.
	motes.visible = night and near
	if motes.visible:
		for i in motes.multimesh.instance_count:
			var x := -58.-fmod(i*.121+elapsed*.28,19.)
			var z := 90.-sin(x*.62+clock*.48)*.92+(1.44+1.32*sin(clock*.89+x*.37))*(1 if i%2 else -1)+sin(i*4.1)*.63
			var s := .65+.46*sin(elapsed*2.4+i)
			motes.multimesh.set_instance_transform(i,Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*s),Vector3(x,.09+.078*sin(elapsed*2.+i),z)))
	for i in fish.size():
		var f := fish[i]
		f.visible = found and night and near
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
	var rowing := mode==Mode.ROW
	boat.set_rower(1 if rowing else 0)
	var fast := Input.is_action_pressed("sprint")
	var near_school := boat.position.distance_to(SCHOOL)<19.
	boat.cruise_speed = 9.2 if fast else (1.84 if night and near_school else 6.75)
	boat.drive = Vector2(Input.get_axis("move_left","move_right"),Input.get_axis("move_back","move_forward")) if rowing else Vector2.ZERO
	speed = boat.linear_velocity.slide(Vector3.UP).length()
	if rowing and night and near_school and speed<2.25 and absf(boat.drive.y)>.1:
		trail += (boat.position-last_pos).slide(Vector3.UP).length()
		found = trail>=6.
	last_pos = boat.position
	if mode!=Mode.SHORE and (not life.journey or mode==Mode.ROW):
		life.cam.position = boat.position+boat.basis.z*4.4+Vector3.UP*2.64
		life.cam.look_at(boat.position-boat.basis.z*2.94+Vector3.UP*.46)
		_fishing(delta)


func wave(p: Vector3) -> float:
	return .056*sin(.68*p.x+.28*p.z-elapsed*1.3)+.034*sin(.24*p.x-.89*p.z+elapsed*1.6)
