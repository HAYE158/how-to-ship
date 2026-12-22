extends Node3D
var run
var clouds: Array[Dictionary] = []
var rolling_clouds: Array[Dictionary] = []
var falls: Array[Dictionary] = []
var _puff_pool: Array[MeshInstance3D] = []
var _chunk_meshes := {}
var _chunk_mats := {}
var _chunk_curve := Curve.new()
var _burst_rng := RandomNumberGenerator.new()
var _rolling_mesh := SphereMesh.new()
var _rolling_mat := ShaderMaterial.new()
var _rolling_mat_night: ShaderMaterial
var _burst_group: Node3D
var shake_age := 1.
var shake_gain := 0.
var dust_mat := ShaderMaterial.new()
var dust_mat_night: ShaderMaterial
var puff_mesh := QuadMesh.new()
var rng := RandomNumberGenerator.new()

func _ready() -> void:
	rng.seed = 2041
	dust_mat.shader = preload("dust.gdshader")
	dust_mat.set_shader_parameter("grain",preload("grain.res"))
	dust_mat_night = dust_mat.duplicate() as ShaderMaterial
	dust_mat_night.set_shader_parameter("warm",Color("8a9396"))
	dust_mat_night.set_shader_parameter("cool",Color("385166"))
	puff_mesh.material = dust_mat
	_rolling_mesh.radius = 0.5
	_rolling_mesh.height = 1.0
	_rolling_mesh.radial_segments = 14
	_rolling_mesh.rings = 8
	_rolling_mat.shader = preload("rolling_dust.gdshader")
	_rolling_mat.set_shader_parameter("grain",preload("grain.res"))
	_rolling_mat_night = _rolling_mat.duplicate() as ShaderMaterial
	_rolling_mat_night.set_shader_parameter("warm_top",Color("8d969a"))
	_rolling_mat_night.set_shader_parameter("dust_belly",Color("384b5c"))
	_chunk_curve.add_point(Vector2(0,1))
	_chunk_curve.add_point(Vector2(.61,.9))
	_chunk_curve.add_point(Vector2(1,0))


## Work Order 07 §03: non-particle ground-rolling spherical dust ring around the cabin base.
func ground_burst(at: Vector3, radius := 4.4, count := 22, duration := 2.9, door_dir := Vector3.ZERO) -> Node3D:
	if is_instance_valid(_burst_group):
		_burst_group.queue_free()
	rolling_clouds.clear()
	_burst_group = Node3D.new()
	_burst_group.name = "GroundBurst"
	add_child(_burst_group)
	_burst_rng.seed = 3070
	var mat: ShaderMaterial = _rolling_mat_night if run.skiff.night else _rolling_mat
	var flat_door := door_dir.slide(Vector3.UP)
	var has_door := flat_door.length_squared() > 0.01
	if has_door:
		flat_door = flat_door.normalized()
	for i in count:
		var base_angle := float(i) * TAU / float(count)
		var angle := base_angle + _burst_rng.randf_range(-0.11, 0.11)
		var dir := Vector3(cos(angle), 0.0, sin(angle))
		var in_door := has_door and dir.dot(flat_door) > 0.74
		var primary := i % 2 == 0
		var lobe := MeshInstance3D.new()
		lobe.mesh = _rolling_mesh
		lobe.material_override = mat
		lobe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var start_r := 2.25 if primary else 1.98
		if in_door:
			start_r += 0.55
		lobe.position = at + dir * start_r + Vector3.UP * 0.16
		_burst_group.add_child(lobe)
		var base_size: float = (_burst_rng.randf_range(1.42, 1.95) if primary else _burst_rng.randf_range(1.05, 1.44))
		if in_door:
			base_size *= 0.56
		var travel: float = radius * (_burst_rng.randf_range(0.84, 1.06) if primary else _burst_rng.randf_range(0.60, 0.82))
		if in_door:
			travel *= 0.72
		var life_dur: float = duration * (_burst_rng.randf_range(0.84, 1.02) if primary else _burst_rng.randf_range(0.68, 0.88))
		if in_door:
			life_dur *= 0.52
		rolling_clouds.append({
			"mesh": lobe,
			"base": at,
			"dir": dir,
			"start_r": start_r,
			"reach": maxf(travel, start_r + 1.2),
			"size": base_size,
			"age": -_burst_rng.randf_range(0.0, 0.06),
			"life": life_dur,
			"curl": _burst_rng.randf_range(0.28, 0.52) if primary else _burst_rng.randf_range(0.14, 0.28),
			"spin": _burst_rng.randf_range(0.6, 1.15) * (1.0 if i % 2 == 0 else -1.0),
			"in_door": in_door,
		})
	return _burst_group

func dust(at: Vector3, radius: float, height: float, count: int, duration: float) -> void:
	var mat: ShaderMaterial = dust_mat_night if run.skiff.night else dust_mat
	for i in count:
		var angle := i*2.39996
		var dir := Vector3(cos(angle),0,sin(angle))
		var high := i%4==0
		var puff: MeshInstance3D
		if not _puff_pool.is_empty():
			puff = _puff_pool.pop_back()
		else:
			puff = MeshInstance3D.new()
			puff.mesh = puff_mesh
			puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(puff)
		puff.material_override = mat
		puff.position = at
		puff.scale = Vector3.ONE
		puff.transparency = 1.
		puff.show()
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
	burst.scale_amount_curve = _chunk_curve
	# Cache chipped-facet mesh templates & materials to avoid rebuilding SurfaceTool meshes per burst.
	var sides := 5 if count%2 else 6
	var narrow := tint in ["f0842f","603732","286e89"]
	var mesh_key := (10 if narrow else 20) + sides
	if not _chunk_meshes.has(mesh_key):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_smooth_group(-1)
		var rings := []
		var width := .34 if narrow else .68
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
		_chunk_meshes[mesh_key] = st.commit()
	if not _chunk_mats.has(tint):
		var paint := StandardMaterial3D.new()
		paint.albedo_color = Color(tint)
		paint.roughness = .45
		_chunk_mats[tint] = paint
	burst.mesh = _chunk_meshes[mesh_key]
	burst.material_override = _chunk_mats[tint]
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
	# A fox shot while airborne keeps its falling pose, but its pickup lands on the floor.
	if big and items[0]==run.Items.Id.FOX_MEAT:
		var ground: Dictionary = run.ray(start+Vector3.UP*.12,start-Vector3.UP*6.)
		if ground and start.y-ground.position.y>.3:
			finish = ground.position+Vector3.UP*.018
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
				pos = landing(finish if start.y-finish.y>1. else start,(-model.global_basis.z.slide(Vector3.UP).normalized()*.66+push.cross(Vector3.UP)*.42)*i)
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
			if _puff_pool.size() < 64:
				m.hide()
				_puff_pool.append(m)
			else:
				m.queue_free()
			clouds.remove_at(i)
			continue
		var expand := 1.-pow(1.-minf(1.,t*2.72),3.)
		var rise := smoothstep(0.,.31 if c.tall else .19,t)
		m.scale = Vector3(c.size.x*(.3+expand*.72+t*.18),c.size.y*(.13+.87*rise),1.)
		m.position = c.base+c.offset*(.25+.75*expand)+Vector3(t*t*c.size.x*.41,m.scale.y*(.47+.17*t),0)
		var opacity := .67 if c.tall and c.life>1. else .94
		m.transparency = 1.-opacity*smoothstep(0.,.065,t)*(1.-smoothstep(.24,1.,t))
	for i in range(rolling_clouds.size()-1,-1,-1):
		var rc := rolling_clouds[i]
		rc.age += dt
		if not is_instance_valid(rc.mesh):
			rolling_clouds.remove_at(i)
			continue
		var rm: MeshInstance3D = rc.mesh
		if rc.age < 0.0:
			rm.hide()
			continue
		var u := clampf(rc.age / rc.life, 0.0, 1.0)
		if u >= 1.0:
			rm.queue_free()
			rolling_clouds.remove_at(i)
			continue
		rm.show()
		# Rapid ground-hugging outward roll, curling up slightly at rim, puffing wide then thinning away.
		var expand := 1.0 - pow(1.0 - u, 2.35)
		var radial: float = lerpf(rc.start_r, rc.reach, expand)
		var inflate := smoothstep(0.0, 0.16, u)
		var thin := 1.0 - 0.58 * smoothstep(0.32, 1.0, u)
		var sx: float = rc.size * (0.48 + inflate * 0.72 + u * 0.42)
		var sy: float = rc.size * (0.36 + inflate * 0.56) * thin
		var rim_lift: float = rc.curl * sin(PI * clampf((u - 0.12) / 0.88, 0.0, 1.0)) + sy * 0.30
		rm.position = rc.base + rc.dir * radial + Vector3.UP * rim_lift
		rm.scale = Vector3(sx, maxf(sy, 0.08), sx)
		rm.rotation.y += dt * rc.spin * 0.75
		rm.transparency = smoothstep(0.38, 1.0, u)
	if rolling_clouds.is_empty() and is_instance_valid(_burst_group):
		_burst_group.queue_free()
		_burst_group = null
	if shake_age<.38 and run.revival<=0.:
		var k := shake_gain*pow(1.-shake_age/.38,2.)
		run.cam.v_offset = clampf(run.cam.v_offset-k*cos(57.*shake_age),-.16,.16)
		run.cam.h_offset = clampf(run.cam.h_offset+k*.43*sin(73.*shake_age),-.095,.095)
	shake_age += dt
