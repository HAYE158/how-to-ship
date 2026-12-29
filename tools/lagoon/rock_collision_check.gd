extends SceneTree
## Ticket 07 §10: the shale around the waterfall and the stalactites in the cave must be solid.
## Needs a real renderer, because the headless one keeps no MultiMesh instance buffer.
## Run it windowed: it measures every hull, saves overlay screenshots, then replays the map self-check
## (probes, arena, spring clearance and the scripted walk from the camp to the spring bank).

const OUT := "res://.checks/lagoon/"
const SHOTS := [
	["offshore",Vector3(-78,4,87),Vector3(-85,1,80)],
	["cave_mouth", Vector3(-26.9, 10.38, -9), Vector3(-30, 10.3, -23)],
	["cave_stream", Vector3(-25.6, 11.5, -19.5), Vector3(-28.6, 9.9, -12.5)],
	["cave_roof", Vector3(-27.2, 10.9, -17.5), Vector3(-34.5, 13.4, -14.6)],
	["lip", Vector3(-27.5, 11.6, 3.5), Vector3(-30.4, 9.4, -2.5)],
	["pool_low", Vector3(-25.5, 2.2, 9.5), Vector3(-30.4, 0.6, 3.36)],
	["spring", Vector3(-26, 11.9, -29), Vector3(-30, 11.31, -38)],
]
var scene
var ok := true


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	scene = load("res://assets/岛屿/lagoon_island/main.tscn").instantiate()
	scene.set_meta("forage_check", true)
	root.add_child(scene)
	_run.call_deferred()


func _run() -> void:
	for i in 6:
		await process_frame
	scene.tour = false
	var rocks: Node = scene.get_node("Island/Rocks")
	var bodies: StaticBody3D = rocks.bodies
	var expected := 0
	for node in scene.get_node("Island").get_children():
		if node is MultiMeshInstance3D and (node.name.begins_with("SpringShale") or node.name.begins_with("Calcite") or node.name.begins_with("PoolSlab")):
			expected += node.multimesh.instance_count
	var built: int = rocks.count
	var colliders := bodies.get_child_count()
	ok = ok and built == expected and colliders == expected and bodies.collision_layer == 1
	var space: PhysicsDirectSpaceState3D = scene.get_world_3d().direct_space_state
	var reef := scene.get_node("Island/OffshoreReef") as StaticBody3D
	for xy in [Vector2(-85,80),Vector2(-82,82),Vector2(-88,83),Vector2(-83,97),Vector2(-63,100),Vector2(-60,102)]:
		var start := Vector3(xy.x,4.,xy.y)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(start,start-Vector3.UP*5.,1))
		ok = ok and hit.get("collider")==reef and hit.position.y>.08
	var gap := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(-83,3,90),Vector3(-83,-1,90),1))
	ok = ok and gap.get("collider")!=reef
	print("ROCK offshore surface and gap ",ok)
	var probe := SphereShape3D.new()
	probe.radius = 0.05
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = probe
	query.collision_mask = 1
	var line := StandardMaterial3D.new()
	line.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	line.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	line.albedo_color = Color(0.1, 1.0, 0.9, 0.3)
	var solid := 0
	var surface := 0
	for node in bodies.get_children():
		var collider := node as CollisionShape3D
		var hull := collider.shape as ConvexPolygonShape3D
		var points: PackedVector3Array = hull.points
		var center := Vector3.ZERO
		for point in points:
			center += point
		# A small ball on the centroid of the hull must touch the rock body.
		query.transform = Transform3D(Basis.IDENTITY, center / points.size())
		var touched := false
		for hit in space.intersect_shape(query, 32):
			touched = touched or hit.collider == bodies
		if touched:
			solid += 1
		else:
			print("ROCK hollow at ", center / points.size())
		# The skin must sit on the hull: the physics engine rounds every hull edge and tip with a 5 cm
		# radius, so a ray dropped on the middle of one of the largest faces has to stop within 6 cm.
		if _on_skin(space, bodies, hull, center / points.size()):
			surface += 1
		else:
			print("ROCK skin off near ", center / points.size())
		var wire := MeshInstance3D.new()
		wire.mesh = hull.get_debug_mesh()
		wire.material_override = line
		bodies.add_child(wire)
	ok = ok and solid == colliders and surface == colliders
	print("ROCK-CHECK expected=", expected, " built=", built, " colliders=", colliders, " solid=", solid, " skin=", surface, "/", colliders, " build_ms=", rocks.cost_ms)
	for shot in SHOTS:
		scene.camera.position = shot[1]
		scene.camera.look_at(shot[2])
		scene.camera.fov = 60.0
		for i in 4:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg(OUT + "rock_solid_" + shot[0] + ".jpg", 0.9)
	# The map self-check: probes, arena, spring clearance and the scripted walk.
	scene._check_map()
	var waited := 0
	while scene.trial != null and waited < 11000:
		await process_frame
		waited += 1
	var spring_ok: bool = scene._check_spring()
	ok = ok and scene.trial == null and spring_ok and not scene.issue
	print("ROCK-CHECK walk_frames=", waited, " spring_ok=", spring_ok, " issue=", scene.issue)
	print("ROCK-COLLISION-CHECK ", "PASS" if ok else "NOT OK")
	quit(0 if ok else 1)


func _on_skin(space: PhysicsDirectSpaceState3D, bodies: StaticBody3D, hull: ConvexPolygonShape3D, center: Vector3) -> bool:
	# The debug mesh is a plain list of hull edges, so rebuild its triangles from the edge graph.
	var soup: PackedVector3Array = hull.get_debug_mesh().surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var ids := {}
	var nodes := PackedVector3Array()
	var links := {}
	for k in range(0, soup.size() - 1, 2):
		var pair := []
		for end: Vector3 in [soup[k], soup[k + 1]]:
			var key := Vector3i(roundi(end.x * 10000.0), roundi(end.y * 10000.0), roundi(end.z * 10000.0))
			if not ids.has(key):
				ids[key] = nodes.size()
				nodes.append(end)
			pair.append(ids[key])
		var from: int = pair[0]
		var to: int = pair[1]
		if from == to:
			continue
		if not links.has(from):
			links[from] = {}
		if not links.has(to):
			links[to] = {}
		links[from][to] = true
		links[to][from] = true
	var seen := {}
	var faces := []
	for corner: int in links:
		var near: Array = links[corner].keys()
		for i in near.size():
			for j in range(i + 1, near.size()):
				var first: int = near[i]
				var second: int = near[j]
				if not links[first].has(second):
					continue
				var ring: Array = [corner, first, second]
				ring.sort()
				var tag := "%d_%d_%d" % ring
				if seen.has(tag):
					continue
				seen[tag] = true
				var n := (nodes[first] - nodes[corner]).cross(nodes[second] - nodes[corner])
				if n.length() >= 0.00001:
					faces.append([n.length(), (nodes[corner] + nodes[first] + nodes[second]) / 3.0, n.normalized()])
	faces.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	# Small tide-pool rocks overlap; try all faces without changing the 6 cm tolerance.
	for face: Array in faces:
		var at: Vector3 = face[1]
		var out: Vector3 = face[2] if face[2].dot(at - center) > 0.0 else -face[2]
		for gap: float in [0.3, 0.08]:
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + out * gap, at - out * 0.3))
			if not hit.is_empty() and hit.collider == bodies and hit.position.distance_to(at) < 0.06:
				return true
	return false
