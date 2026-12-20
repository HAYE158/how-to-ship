extends RefCounted
## Models are authored facing -Z. Keep pivots independent of animation scale.
const Items := preload("res://scripts/prototype/shore_items.gd")
const BADGER := preload("res://assets/动物/honey_badger.tscn")
const CABIN := preload("res://assets/营地/respawn_cabin.tscn")
var paints := {}
var _splash_curve: Curve
var _splash_meshes := {}


func anchor(parent: Node, pos := Vector3.ZERO) -> Node3D:
	var n := Node3D.new()
	parent.add_child(n)
	n.position = pos
	return n


func item(parent: Node, id: int, height: float, source: PackedScene = null) -> Node3D:
	var pivot := anchor(parent)
	var model: Node3D = (source if source else Items.scene_for(id)).instantiate()
	pivot.add_child(model)
	var bounds := Items.model_bounds(model,pivot)
	var ratio := height/maxf(.001,bounds.size.y)
	model.scale *= ratio
	model.position = (model.position-Vector3(bounds.get_center().x,bounds.position.y,bounds.get_center().z))*ratio
	return pivot


func shape(parent: Node3D, pos: Vector3, size: Vector3, tint: String, form := 0, tilt := 0.) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	if form==0:
		var sphere := SphereMesh.new()
		sphere.radial_segments = 20
		sphere.rings = 10
		piece.mesh = sphere
	elif form==1:
		piece.mesh = BoxMesh.new()
	else:
		var tube := CylinderMesh.new()
		tube.top_radius = .03 if form==2 else .5
		tube.height = 1.
		tube.radial_segments = 12
		piece.mesh = tube
	if not paints.has(tint):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(tint)
		mat.roughness = .52
		mat.roughness_texture = preload("grain.res")
		mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
		if tint in ["ffca54","88fff3","fff7c1"]:
			mat.emission_enabled = true
			mat.emission = Color(tint)*.71
		paints[tint] = mat
	piece.material_override = paints[tint]
	piece.position = pos
	piece.scale = size
	piece.rotation.z = tilt
	parent.add_child(piece)
	return piece


func circle(parent: Node3D, pos: Vector3, radius: float, tint: String) -> MeshInstance3D:
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = radius*.96
	torus.outer_radius = radius
	torus.ring_segments = 6
	torus.rings = 48
	ring.mesh = torus
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(tint)*1.34
	ring.material_override = mat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(ring)
	ring.position = pos
	return ring


func splash(parent: Node3D, pos: Vector3, tint := "acecea", force := 4., drop_scale := 1.) -> void:
	if _splash_curve == null:
		_splash_curve = Curve.new()
		_splash_curve.add_point(Vector2(0,1))
		_splash_curve.add_point(Vector2(1,0))
	if not _splash_meshes.has(tint):
		var mesh := SphereMesh.new()
		mesh.radial_segments = 6
		mesh.rings = 3
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(tint)
		mesh.material = mat
		_splash_meshes[tint] = mesh
	var puff := CPUParticles3D.new()
	puff.one_shot = true
	puff.amount = 44
	puff.lifetime = .79
	puff.explosiveness = .93
	puff.direction = Vector3.UP
	puff.spread = 76.
	puff.gravity = Vector3.DOWN*10.
	puff.initial_velocity_min = force*.54
	puff.initial_velocity_max = force*1.25
	puff.scale_amount_min = .055*drop_scale
	puff.scale_amount_max = .24*drop_scale
	puff.scale_amount_curve = _splash_curve
	puff.mesh = _splash_meshes[tint]
	puff.position = pos
	puff.finished.connect(puff.queue_free)
	parent.add_child(puff)
	puff.emitting = true


func guide(parent: Node3D, pos: Vector3) -> Node3D:
	var bunny := item(parent,Items.Id.RABBIT,1.43)
	bunny.position = pos
	var eyes := StandardMaterial3D.new()
	eyes.albedo_color = Color("321b25")
	for part in ["LeftEyeRelief","RightEyeRelief"]:
		var eye := bunny.get_child(0).get_node("Sculpt/"+part) as MeshInstance3D
		eye.material_override = eyes
		eye.scale *= 1.71
	shape(bunny,Vector3(0,.61,-.071),Vector3(.68,.147,.71),"17877d")
	shape(bunny,Vector3(0,.56,-.432),Vector3(.14,.16,.09),"ffca54")
	shape(bunny,Vector3(.32,.57,.05),Vector3(.44,.096,.21),"31b9a4",0,-.41)
	return bunny


func smith(parent: Node3D, pos: Vector3) -> Node3D:
	var bear := anchor(parent,pos)
	shape(bear,Vector3(0,.86,0),Vector3(1.34,1.44,1.1),"743f2a")
	shape(bear,Vector3(0,.81,-.17),Vector3(1.26,1.16,1.08),"364e50")
	shape(bear,Vector3(0,1.67,0),Vector3(1.24,1.03,1.13),"a96139")
	shape(bear,Vector3(0,1.53,-.45),Vector3(.76,.49,.53),"f7c381")
	shape(bear,Vector3(0,1.6,-.69),Vector3(.31,.21,.17),"33202a")
	for i in [-1.,1.]:
		shape(bear,Vector3(.46*i,2.06,0),Vector3(.36,.39,.17),"633724")
		shape(bear,Vector3(.29*i,1.78,-.49),Vector3(.12,.15,.09),"251b26")
		shape(bear,Vector3(.37*i,.18,-.11),Vector3(.56,.45,.72),"65341e")
		shape(bear,Vector3(.64*i,.94,0),Vector3(.44,.91,.53),"864129",0,i*.27)
		shape(bear,Vector3(.36*i,1.17,-.54),Vector3(.14,.14,.12),"ffca54")
	return bear


func crab(parent: Node3D, articulated := false) -> Node3D:
	var shell := anchor(parent)
	shape(shell,Vector3(0,1.1,0),Vector3(3.25,1.55,2.31),"ca3725")
	shape(shell,Vector3(0,.93,-.16),Vector3(3.07,1.22,2.33),"ed7229")
	shape(shell,Vector3(0,.79,-.25),Vector3(2.69,.87,2.21),"ffbf6a")
	for j in range(-2,3):
		shape(shell,Vector3(j*.36,1.78-.046*j*j,-.19),Vector3(.32,.24,.51),"ffaf48")
	for i in [-1.,1.]:
		for j in 3:
			var joint := Vector3(i*(1.76+.14*j),.79,.63-j*.52)
			var knee := anchor(shell,joint) if articulated else shell
			if articulated:
				knee.name = "Leg%d_%d" % [int(i),j]
				joint = Vector3.ZERO
			shape(knee,joint,Vector3(1.68,.36,.43),"c23527",0,i*.21)
			shape(knee,joint+Vector3(.68*i,-.51,0),Vector3(.42,1.58,.43),"e85a22",2,.34*i).rotation.x = PI
		var base := Vector3(i*.51,1.42,-.76) if articulated else Vector3.ZERO
		var eye := anchor(shell,base) if articulated else shell
		if articulated:
			eye.name = "Eye%d" % int(i)
		shape(eye,Vector3(i*.51,1.56,-.76)-base,Vector3(.29,.92,.27),"f59133",0,-i*.28)
		shape(eye,Vector3(i*.64,1.98,-.83)-base,Vector3(.47,.53,.46),"412434")
		shape(eye,Vector3(i*.62,2.04,-1.02)-base,Vector3(.19,.18,.11),"fff7c1")
		shape(eye,Vector3(i*.61,2.21,-.87)-base,Vector3(.72,.2,.46),"a62919",0,.38*i)
		var arm := anchor(shell,Vector3(i*1.1,1.14,-.62))
		arm.name = "Port" if i<0 else "Starboard"
		shape(arm,Vector3(i*.45,-.11,-.29),Vector3(1.37,.45,.44),"a32f1d",0,-i*.3)
		shape(arm,Vector3(i*.86,-.17,-.56),Vector3(.55,.62,.62),"ffca54")
		shape(arm,Vector3(i*1.17,.04,-.97),Vector3(1.4,1.34,1.24),"ec4521")
		shape(arm,Vector3(i*1.34,.61,-1.15),Vector3(.81,1.49,.96),"db3222",2,i*.31)
		shape(arm,Vector3(i*.77,.41,-1.13),Vector3(.51,1.02,.74),"ff8d41",2,i*.38)
	return shell


func hydra(parent: Node3D) -> Node3D:
	var pack := anchor(parent)
	for i in [-1.,0.,1.]:
		var head := anchor(pack,Vector3(3.08*i,0,0))
		shape(head,Vector3(0,.31,1.07),Vector3(2.94,2.73,5.),"164261")
		shape(head,Vector3(0,1.81,1.14),Vector3(.39,2.25,2.1),"29587c",2).rotation.x = .36
		shape(head,Vector3(0,.32,-.64),Vector3(2.92,1.45,2.87),"c5ece1")
		shape(head,Vector3(0,.62,-1.02),Vector3(2.89,1.55,2.39),"64233b")
		shape(head,Vector3(0,1.38,-.44),Vector3(3.08,1.91,3.82),"30739a")
		shape(head,Vector3(0,1.18,-1.24),Vector3(2.98,.82,2.32),"8dd4d3")
		shape(head,Vector3(0,1.42,-1.28),Vector3(2.95,.94,2.32),"408bb2")
		for side in [-1.,1.]:
			shape(head,Vector3(side*1.58,.25,.66),Vector3(1.24,.26,1.83),"266185",0,side*.28)
			shape(head,Vector3(side*1.01,1.66,-1.62),Vector3(.68,.56,.54),"142c45",0,.32*side)
			shape(head,Vector3(side*.96,1.66,-1.81),Vector3(.38,.27,.24),"ffca54",0,.29*side)
			shape(head,Vector3(side*.4,1.53,-2.36),Vector3(.19,.071,.12),"19405c",0,-side*.28)
			for g in 3:
				shape(head,Vector3(side*1.46,1.03,.14+g*.32),Vector3(.09,.87,.16),"123750",0,-.2*side).rotation.x=.29
		for j in range(-4,5):
			var z := -2.18+.029*j*j
			shape(head,Vector3(j*.257,.71+.011*j*j,z),Vector3(.256,.48,.21),"fff2cc",2).rotation.x=PI
			shape(head,Vector3(j*.23,.32+.013*j*j,z+.126),Vector3(.184,.32,.18),"fff2cc",2)
		head.rotation.y = i*.22
	# One broad back, submerged shoulders and a shared dorsal ridge connect the heads.
	shape(pack,Vector3(0,-.22,1.64),Vector3(9.37,3.82,5.78),"1e5779")
	shape(pack,Vector3(0,1.67,2.03),Vector3(.64,3.92,2.95),"194466",2).rotation.x=.35
	for side in [-1.,1.]:
		shape(pack,Vector3(4.5*side,-.19,1.9),Vector3(3.88,.47,3.41),"276085",0,.17*side)
		shape(pack,Vector3(3.81*side,.65,1.84),Vector3(.58,2.83,2.04),"2a668d",2,-side*.43)
	return pack


func airlift(parent: Node3D) -> Node3D:
	var body := anchor(parent)
	shape(body,Vector3.ZERO,Vector3(2.2,2.07,4.3),"df5027")
	shape(body,Vector3(0,.09,-.89),Vector3(2.16,1.63,2.82),"254959")
	shape(body,Vector3(0,-.58,-.67),Vector3(2.21,.42,3.51),"f5b742")
	shape(body,Vector3(0,.24,2.76),Vector3(.42,.47,4.6),"e95b2e",1).rotation.x=-.13
	shape(body,Vector3(0,.79,4.78),Vector3(.21,1.66,.65),"ffc15b",1)
	for i in [-1.,1.]:
		shape(body,Vector3(i*.92,-1.,0),Vector3(.11,.99,.11),"30474b",3,i*.32)
		shape(body,Vector3(i*1.07,-1.43,0),Vector3(.15,.14,3.25),"263738",1)
		shape(body,Vector3(i*1.09,-.12,0),Vector3(.18,.27,.24),"fff7c1")
	shape(body,Vector3(0,1.,0),Vector3(.24,.81,.24),"394651",3)
	var rotor := anchor(body,Vector3(0,1.39,0))
	rotor.name = "Rotor"
	for i in 3:
		shape(rotor,Vector3.ZERO,Vector3(8.56,.07,.207),"283c44",1).rotation.y=i*PI/3
	return body
