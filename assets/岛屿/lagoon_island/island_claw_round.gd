extends MeshInstance3D
## The surface and the damage mark share one location after the normal hit test.
const LIFETIME := 4.0
static var models := {}
var origin: Vector3
var destination: Vector3
var duration: float
var age := 0.
var anchor: Node3D
var socket: Transform3D
var embedded := false
var part := ""

# A hooked long finger with a ridged back, ivory teeth and a brass ferrule.
static func _model(charged: bool) -> ArrayMesh:
	if models.has(charged):
		return models[charged]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	st.set_material(mat)
	var rings := [
		Vector3(0,0,.001),Vector3(.075,.049,.022),Vector3(.16,.064,.041),
		Vector3(.26,.051,.057),Vector3(.325,.035,.048),Vector3(.332,.034,.053),
		Vector3(.367,.03,.051),Vector3(.372,.03,.039),Vector3(.40,.03,.039),Vector3(.404,.03,.001)]
	var colors := ["fff0c3","ffb558","f75223","c42c19","ffdb81","e9963e","743121","ffdb81","ffc252"]
	for i in rings.size()-1:
		var tint := Color("40fff2") if charged and i>=7 else Color(colors[i])
		for j in 8:
			for k in [0,1,2,2,1,3]:
				var r: Vector3 = rings[i+(k>>1)]
				var a: float = TAU*(j+(k&1))/8.
				st.set_color((tint.lightened(.18) if j in [1,2] else tint.darkened(.28 if j in [5,6] else .06)).srgb_to_linear())
				st.add_vertex(Vector3(cos(a)*r.z*.78,r.y+sin(a)*r.z,r.x))
	for i in 3:
		var z := .127+i*.047
		var y := .038-i*.012
		var tip := Vector3(0,y-.047,z-.01)
		for side in [-1.,1.]:
			st.set_color(Color("ffe0a1"))
			st.add_vertex(Vector3(side*.016,y,z-.016))
			st.add_vertex(Vector3(side*.018,y,z+.022))
			st.add_vertex(tip)
	st.generate_normals()
	var result := st.commit()
	models[charged] = result
	return result

# An exact hit can reach a leg outside the assisted aim volumes.
static func locate(actor: Node3D,cam: Camera3D,contact: Vector3) -> Dictionary:
	var eye := cam.global_position
	var result := _surface(actor,eye,-cam.global_basis.z)
	if result.is_empty() and contact.is_finite():
		result = _surface(actor,eye,eye.direction_to(contact))
	return result

static func creature(actor: Node3D,cam: Camera3D,contact: Vector3,part: String) -> Dictionary:
	var eye := cam.global_position
	var result := _surface(actor,eye,-cam.global_basis.z,false)
	if result.is_empty():
		result = _surface(actor,eye,eye.direction_to(contact),false)
	if result.is_empty():
		result = {"point":contact,"anchor":actor}
	result.part = part
	return result


static func _surface(actor: Node3D,eye: Vector3,dir: Vector3,crab := true) -> Dictionary:
	var piece_hit: MeshInstance3D
	var best := Vector3.INF
	var distance := 50.
	for piece in actor.find_children("*","MeshInstance3D",true,false):
		if not piece.mesh or piece.has_meta("claw_round") or not piece.is_visible_in_tree():
			continue
		if crab and not (piece.mesh is SphereMesh or piece.mesh is CylinderMesh):
			continue
		var a: Vector3 = piece.to_local(eye)
		var b: Vector3 = piece.to_local(eye+dir*distance)
		if piece.get_aabb().intersects_segment(a,b)==null:
			continue
		var faces: PackedVector3Array = piece.mesh.get_faces()
		for i in range(0,faces.size(),3):
			var point = Geometry3D.segment_intersects_triangle(a,b,faces[i],faces[i+1],faces[i+2])
			if point!=null:
				var hit: Vector3 = piece.to_global(point)
				if eye.distance_to(hit)<distance:
					distance = eye.distance_to(hit)
					best = hit
					piece_hit = piece
	if not piece_hit:
		return {}
	var group := piece_hit.get_parent()
	var part := "甲壳"
	if crab and group!=actor:
		var key := str(group.name)
		if key.begins_with("Eye"):
			part = "眼部"
		elif key in ["Port","Starboard"]:
			part = "左钳" if key=="Port" else "右钳"
		elif key.begins_with("Leg"):
			part = ("左腿" if key.begins_with("Leg-") else "右腿")+str(int(key.get_slice("_",1))+1)
	return {"anchor":piece_hit,"point":best,"part":part}

func launch(run,start: Vector3,end: Vector3,charged: bool,surface: Dictionary) -> Vector3:
	set_meta("claw_round",true)
	mesh = _model(charged)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	origin = start
	destination = surface.get("point",end)
	anchor = surface.get("anchor")
	part = surface.get("part","")
	var dir := start.direction_to(destination)
	if dir.is_zero_approx():
		dir = Vector3.FORWARD
	var facing := Basis.looking_at(dir,Vector3.UP if absf(dir.y)<.99 else Vector3.RIGHT)
	if anchor:
		var group: Node3D = anchor if anchor is not MeshInstance3D else anchor.get_parent()
		# Golden-angle spacing keeps successive tails apart even on a stationary target.
		var slot: int = group.get_meta("claw_slot",0)
		group.set_meta("claw_slot",slot+1)
		var angle := slot*PI*(3.-sqrt(5.))
		var spread := .32+.48*fposmod(slot*.41421356+.5,1.)
		var fan := Basis(Vector3(cos(angle),sin(angle),0.),spread)
		var small := .55 if surface.get("part") in ["眼部","全身"] else 1.
		var pose := Transform3D(facing*fan*small,destination+dir*.065*small)
		socket = anchor.global_transform.affine_inverse()*pose
		anchor.add_child(self)
	else:
		run.add_child(self)
	duration = clampf(start.distance_to(destination)/220.,.045,.095)
	global_transform = Transform3D(facing,start)
	return destination

func _process(dt: float) -> void:
	age += dt
	if not embedded:
		var target := (anchor.global_transform*socket).origin if anchor else destination
		global_position = origin.lerp(target,minf(age/duration,1.))
		if age<duration:
			return
		if not anchor:
			queue_free()
			return
		transform = socket
		embedded = true
	if age>LIFETIME-.3:
		transparency = clampf((age-LIFETIME+.3)/.3,0.,1.)
	if age>=LIFETIME:
		queue_free()


# Keep the burst independent of the victim, even when the hit ends the encounter.
func burst(run) -> void:
	var pose := anchor.global_transform*socket
	reparent(run)
	global_transform = pose
	set_process(false)
	transparency = 0.
	var bead: MeshInstance3D = run.art.shape(self,Vector3(0,.03,.39),Vector3.ONE*.13,"88fff3")
	var light := OmniLight3D.new()
	bead.add_child(light)
	light.light_color = Color("4bfff7")
	light.omni_range = 1.4
	light.light_energy = 2.
	var sweep := create_tween()
	sweep.tween_property(bead,"position",Vector3.ZERO,.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	sweep.parallel().tween_property(bead,"scale",Vector3.ONE*.24,.16)
	sweep.tween_callback(func():
		run.art.splash(run,global_position,"83faff",5.,.46)
		var ring: MeshInstance3D = run.art.circle(run,global_position,.23,"88fff3")
		ring.global_basis = pose.basis.orthonormalized().rotated(pose.basis.x.normalized(),PI*.5)
		var wave := ring.create_tween()
		wave.tween_property(ring,"scale",Vector3.ONE*3.2,.27).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		wave.parallel().tween_property(ring,"transparency",1.,.27)
		wave.tween_callback(ring.queue_free)
		queue_free())
