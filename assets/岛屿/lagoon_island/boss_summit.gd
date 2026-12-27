extends Node3D
## Only the solid outcrops have this additional bit. The approach from +X stays open.
const ROCK_LAYER := 1 << 19
const CENTRE := Vector3(-30.4, 23.48, -30.4)
const SITES := [38, 91, 146, 201, 265, 318]
const NOSE := 1.05
const Wildlife := preload("res://scripts/prototype/shore_wildlife.gd")
const BALL_RADIUS := .82
const LIFT := Vector3.UP*.90
var targets: Array[Vector3] = []
var probe := PhysicsShapeQueryParameters3D.new()
var volume := SphereShape3D.new()


func build(island: Node) -> void:
	var rocks := {}
	for batch in island.get_children():
		if batch is MultiMeshInstance3D and batch.multimesh:
			var key := String(batch.name).get_slice("_", 1)
			if key.begins_with("Rock"):
				rocks[key] = batch.multimesh.mesh
			elif String(batch.name).begins_with("SpringShale"):
				rocks.shale = batch.multimesh.mesh
	var rng := RandomNumberGenerator.new()
	rng.seed = 808
	for i in SITES.size():
		var a := deg_to_rad(SITES[i])
		var radial := Vector3(cos(a), 0, sin(a))
		var side := radial.cross(Vector3.UP)
		var centre := CENTRE + radial * rng.randf_range(9.7, 10.25)
		targets.append(centre)
		var group := StaticBody3D.new()
		group.collision_layer = ROCK_LAYER | 1
		group.collision_mask = 0
		group.name = "Outcrop%d" % i
		add_child(group)
		group.position = centre
		# Overlapping, tilted strata share the island shader, including its day/night uniforms.
		for j in 7:
			var offset: float = [0, -1.91, 1.64, -2.82, 2.7, -1.13, .94][j]
			var size: Vector3 = [Vector3(2.1,1.93,1.48), Vector3(1.6,1.54,1.36),
				Vector3(1.55,1.32,1.2), Vector3(.94,.83,.86), Vector3(1.1,.93,.88),
				Vector3(.82,.59,.73), Vector3(.62,.57,.52)][j]
			size.y *= rng.randf_range(.87, 1.27)
			var mesh: Mesh = rocks.shale if j < 2 else rocks["Rock%d" % (1 + (i+j)%4)]
			var part := MeshInstance3D.new()
			part.mesh = mesh
			group.add_child(part)
			part.rotation = Vector3(rng.randf_range(-.21,.24), -a - PI*.5 + rng.randf_range(-.4,.4), .18 * (-1 if i%2 else 1))
			part.scale = size
			part.position = side*offset + radial*(rng.randf_range(-.34,.36) if j<5 else -1.29)
			part.position.y = size.y * (.31 if j<3 else .15)
			var points := mesh.create_convex_shape(true, false).points
			for k in points.size():
				points[k] = part.transform * points[k]
			var hull := ConvexPolygonShape3D.new()
			hull.points = points
			var solid := CollisionShape3D.new()
			solid.shape = hull
			group.add_child(solid)
	probe.shape = volume
	probe.collision_mask = ROCK_LAYER


func sweep(p: Vector3, travel: Vector3, rolling: bool) -> Dictionary:
	volume.radius = .99 if rolling else .65
	var at := p + Vector3.UP*(1.04 if rolling else .75)
	if not rolling:
		at += travel.normalized()*NOSE
	probe.transform = Transform3D(Basis.IDENTITY, at)
	probe.motion = travel
	var world := get_world_3d().direct_space_state
	var cast := world.cast_motion(probe)
	if cast[0] >= 1.0:
		return {}
	probe.motion = Vector3.ZERO
	probe.transform.origin = at + travel*cast[1] + travel.normalized()*.012
	var hit := world.get_rest_info(probe)
	if hit.is_empty():
		return {}
	var normal: Vector3 = hit.normal
	if normal.slide(Vector3.UP).is_zero_approx() or normal.dot(travel) >= 0.0:
		return {}
	return {"fraction": cast[0], "normal": normal, "point": hit.point, "id": hit.collider_id}


func support(foot: Vector3) -> Dictionary:
	var ray := PhysicsRayQueryParameters3D.create(foot+Vector3.UP*.17,foot-Vector3.UP*.24,ROCK_LAYER)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if hit and hit.normal.y>.42 and hit.position.y>CENTRE.y+.24:
		return hit
	return {}


# Sphere cast from above accounts for sloping, overlapping convex hulls.
func summit(at: Vector3) -> Vector3:
	volume.radius = BALL_RADIUS
	probe.transform = Transform3D(Basis.IDENTITY,Vector3(at.x,CENTRE.y+8.,at.z))
	probe.motion = Vector3.DOWN*8.
	var cast := get_world_3d().direct_space_state.cast_motion(probe)
	if cast[0]>=1.:
		return Vector3.INF
	return probe.transform.origin + probe.motion*cast[0] - LIFT + Vector3.UP*.035


func plan_arc(start: Vector3, end: Vector3, body: CharacterBody3D) -> Dictionary:
	if not end.is_finite():
		return {}
	var query := PhysicsShapeQueryParameters3D.new()
	volume.radius = BALL_RADIUS
	query.shape = volume
	query.collision_mask = 1
	query.exclude = [body.get_rid()]
	var world := get_world_3d().direct_space_state
	for clearance in [1.05,2.1,3.4]:
		var rise: float = maxf(0.,end.y-start.y)+clearance
		var points := PackedVector3Array([start])
		for i in range(1,25):
			var p := Wildlife.leap_point(start,end,rise,i/24.)
			query.transform = Transform3D(Basis.IDENTITY,points[-1]+LIFT)
			query.motion = p-points[-1]
			if world.cast_motion(query)[0]<1.:
				break
			points.append(p)
		if points.size()==25:
			return {"points":points,"duration":maxf(.44,start.distance_to(end)/14.+.18)}
	return {}
