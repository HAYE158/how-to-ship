extends Node3D
var run
var clouds: Array[Dictionary] = []
var falls: Array[Dictionary] = []
var shake_age := 1.
var shake_gain := 0.
var dust_mat := ShaderMaterial.new()
var puff_mesh := QuadMesh.new()
var rng := RandomNumberGenerator.new()

func _ready() -> void:
	rng.seed = 2041
	dust_mat.shader = preload("dust.gdshader")
	dust_mat.set_shader_parameter("grain",preload("grain.res"))
	puff_mesh.material = dust_mat

func dust(at: Vector3, radius: float, height: float, count: int, duration: float) -> void:
	var night: bool = run.skiff.night
	var mat := dust_mat.duplicate() as ShaderMaterial
	if night:
		mat.set_shader_parameter("warm",Color("8a9396"))
		mat.set_shader_parameter("cool",Color("385166"))
	for i in count:
		var angle := i*2.39996
		var dir := Vector3(cos(angle),0,sin(angle))
		var high := i%4==0
		var puff := MeshInstance3D.new()
		puff.mesh = puff_mesh
		puff.material_override = mat
		puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		puff.position = at
		puff.transparency = 1.
		add_child(puff)
		var h := height*(rng.randf_range(.91,1.1) if high else rng.randf_range(.19,.47))
		var w := radius*rng.randf_range(.34,.56)
		var reach := radius*rng.randf_range(.58,.81) if not high else radius*rng.randf_range(.52,.73)
		clouds.append({"mesh":puff,"base":at,"offset":dir*reach,"size":Vector3(w,h,1.),
			"age":-rng.randf_range(0.,.06),"life":duration*rng.randf_range(.77,1.02),"tall":high})

func shake(at: Vector3, strength: float) -> void:
	shake_age = 0.
	shake_gain = strength*(1.-smoothstep(3.,32.,run.cam.position.distance_to(at)))

func chunks(at: Vector3, push: Vector3, tint: String, size: float, count: int, force: float) -> void:
	var burst := CPUParticles3D.new()
	burst.one_shot = true
	burst.amount = count
	burst.explosiveness = .96
	burst.lifetime = .74
	burst.direction = (Vector3.UP+push*.49).normalized()
	burst.spread = 84.
	burst.gravity = Vector3.DOWN*17.
	burst.initial_velocity_min = force*.34
	burst.initial_velocity_max = force
	burst.particle_flag_rotate_y = true
	burst.angle_min = -180.
	burst.angle_max = 180.
	burst.angular_velocity_min = -570.
	burst.angular_velocity_max = 570.
	burst.scale_amount_min = .28*size
	burst.scale_amount_max = size
	var curve := Curve.new()
	curve.add_point(Vector2(0,1))
	curve.add_point(Vector2(.61,.9))
	curve.add_point(Vector2(1,0))
	burst.scale_amount_curve = curve
	# Chipped facets with a narrow end. Three unequal rings avoid uniform prisms.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var rings := []
	var sides := 5 if count%2 else 6
	var width := .34 if tint in ["f0842f","603732","286e89"] else .68
	for j in 4:
		var ring := PackedVector3Array()
		for i in sides:
			var a := (i+.21*j)*TAU/sides
			var r := rng.randf_range(.31,.58) if j in [1,2] else 0.
			ring.append(Vector3(r*cos(a)+.07*j,(j-1.5)*width*.51,r*sin(a)*1.2))
		rings.append(ring)
	for j in 3:
		var low: PackedVector3Array = rings[j]
		var high: PackedVector3Array = rings[j+1]
		for i in sides:
			if j>0:
				for vertex in [low[i-1],low[i],high[i]]:
					st.add_vertex(vertex)
			if j<2:
				for vertex in [low[i-1],high[i],high[i-1]]:
					st.add_vertex(vertex)
	st.generate_normals()
	var piece := st.commit()
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color(tint)
	paint.roughness = .45
	piece.surface_set_material(0,paint)
	burst.mesh = piece
	burst.position = at
	burst.finished.connect(burst.queue_free)
	add_child(burst)
	burst.emitting = true

func landing(from: Vector3, delta: Vector3) -> Vector3:
	for fraction: float in [1.,.62,.32,0.]:
		var test := from+delta*fraction
		if not run.ray(from+Vector3.UP*.28,test+Vector3.UP*.28).is_empty():
			continue
		var ground: Dictionary = run.ray(test+Vector3.UP*.68,test-Vector3.UP*1.66)
		if ground and ground.normal.y>.52 and ground.position.y>=-.09:
			return ground.position+Vector3.UP*.018
	return from

func collapse(model: Node3D, items: PackedInt32Array, big: bool, done := Callable()) -> void:
	var start := model.global_position
	var push: Vector3 = (start-run.body.position).slide(Vector3.UP).normalized()
	var finish := landing(start,push*(.36 if big else .96))
	var copy := model.duplicate(0) as Node3D
	add_child(copy)
	copy.global_transform = model.global_transform
	copy.show()
	# Preserve the current stride. Front legs lose support before the hind legs.
	var joints := []
	for part: Node3D in copy.find_children("*","Node3D",true,false):
		var label := String(part.name)
		if label in ["FrontLeftLeg","FrontRightLeg","FrontLeftHip","FrontRightHip","HindLeftLeg","HindRightLeg","HindLeftHip","HindRightHip"]:
			var front := label.begins_with("Front")
			joints.append([part,part.rotation.x,1.02 if front else -.73,0. if front else .28])
		elif label in ["LeftForeleg","RightForeleg","LeftHindFoot","RightHindFoot","UprightEar","LeaningEar"]:
			joints.append([part,part.rotation.x,.52 if label.ends_with("Ear") else -.42,0.])
		elif label in ["Tail","ShortTail"]:
			joints.append([part,part.rotation.x,.38,.26])
	var mouth := model.find_child("MouthSocket",true,false) as Node3D
	var drops := []
	if not done.is_valid():
		for i in items.size():
			var pos := finish
			if i>0:
				pos = landing(start,(-model.global_basis.z.slide(Vector3.UP).normalized()*.66+push.cross(Vector3.UP)*.42)*i)
				if pos.distance_to(finish)<.53:
					pos = landing(finish,push.cross(Vector3.UP)*.78*i)
			var loot: Dictionary = run.bag.spawn(items[i],pos)
			loot.node.hide()
			drops.append(loot.node)
			if i>0 and mouth:
				# The save contains only the final pickup. The arc is cosmetic.
				var released := loot.node.duplicate(0) as Node3D
				add_child(released)
				released.show()
				var path := released.create_tween()
				path.tween_method(_release_prey.bind(released,mouth.global_position,loot.node.position),0.,1.,.39)
				path.tween_callback(released.queue_free)
				path.tween_callback(_reveal.bind(loot.node))
		run.bag.sync()
	falls.append({"node":copy,"from":start,"to":finish,"basis":copy.basis,"age":0.,
		"big":big,"impact":false,"drops":drops,"done":done,"joints":joints,"dir":push})


func _release_prey(t: float, prey: Node3D, mouth: Vector3, ground: Vector3) -> void:
	prey.position = mouth.lerp(ground,t*t)+Vector3.UP*(.43*t*(1.-t))
	prey.rotation.x = .45*sin(t*PI)


func _reveal(drop: Node3D) -> void:
	if is_instance_valid(drop):
		drop.show()

func _fall(f: Dictionary, dt: float) -> void:
	f.age += dt
	var u := minf(1.,f.age/(.5 if f.big else .37))
	var node: Node3D = f.node
	var roll := smoothstep(.15,.98,u) if f.big else u
	var jump := .045 if f.big else .46
	node.position = f.from.lerp(f.to,1.-pow(1.-u,1.5))+Vector3.UP*(jump*4.*u*(1.-u)+.12*roll)
	var after := maxf(0.,f.age-.37)
	if not f.big:
		node.position.y += .078*sin(PI*minf(1.,after/.14))
	var pitch := (-.21 if f.big else .32)*sin(u*PI)
	node.basis = f.basis*Basis(Vector3.BACK,roll*1.39)*Basis(Vector3.RIGHT,pitch)
	for joint in f.joints:
		var weight := smoothstep(joint[3],.82,u) if f.big else sin(PI*u)
		joint[0].rotation.x = joint[1]+joint[2]*weight
	if u>=1. and not f.impact:
		f.impact = true
		run.sound.play_at("thump",f.to,-6. if f.big else -10.)
		if f.big:
			dust(f.to,1.27,1.18,17,.72)
			chunks(f.to,f.dir,"b28761",.075,15,2.1)
	if f.big:
		var shrink := 1.-.96*smoothstep(.58,.87,f.age)
		node.scale *= shrink
	if f.age>=(.84 if f.big else .5):
		node.queue_free()
		for drop in f.drops:
			if is_instance_valid(drop):
				drop.show()
		if f.done.is_valid():
			f.done.call(f.to)
		falls.erase(f)

func tick(dt: float) -> void:
	for f in falls.duplicate():
		_fall(f,dt)
	for i in range(clouds.size()-1,-1,-1):
		var c := clouds[i]
		c.age += dt
		var t := clampf(c.age/c.life,0.,1.)
		var m: MeshInstance3D = c.mesh
		if t>=1.:
			m.queue_free()
			clouds.remove_at(i)
			continue
		var expand := 1.-pow(1.-minf(1.,t*2.72),3.)
		var rise := smoothstep(0.,.31 if c.tall else .19,t)
		m.scale = Vector3(c.size.x*(.3+expand*.72+t*.18),c.size.y*(.13+.87*rise),1.)
		m.position = c.base+c.offset*(.25+.75*expand)+Vector3(t*t*c.size.x*.41,m.scale.y*(.47+.17*t),0)
		var opacity := .67 if c.tall and c.life>1. else .94
		m.transparency = 1.-opacity*smoothstep(0.,.065,t)*(1.-smoothstep(.24,1.,t))
	if shake_age<.38 and run.revival<=0.:
		var k := shake_gain*pow(1.-shake_age/.38,2.)
		run.cam.v_offset = clampf(run.cam.v_offset-k*cos(57.*shake_age),-.16,.16)
		run.cam.h_offset = clampf(run.cam.h_offset+k*.43*sin(73.*shake_age),-.095,.095)
	shake_age += dt
