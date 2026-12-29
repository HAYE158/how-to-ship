extends Node
## Ticket 07 §10: the shale scattered around the waterfall and the stalactites hanging in the cave were
## drawn without any collision, so the player walked straight through them. Every instance gets a convex
## hull built from its own mesh, so the solid part always matches what is drawn. The hulls are built at
## start-up instead of being baked into the binary scene, so they cannot drift away from the scatter.

const FAMILIES := ["SpringShale", "Calcite", "PoolSlab"]

var bodies: StaticBody3D
var count := 0
var cost_ms := 0.0


func setup(island: Node) -> void:
	var started := Time.get_ticks_usec()
	name = "Rocks"
	bodies = StaticBody3D.new()
	bodies.name = "RockBodies"
	bodies.collision_layer = 1
	bodies.collision_mask = 0
	island.add_child(bodies)
	var corners := {}
	for node in island.get_children():
		if not node is MultiMeshInstance3D:
			continue
		var batch := node as MultiMeshInstance3D
		# The offshore cluster is a single world-space mesh of separate rocks.
		# One convex hull would fill the sea between them.
		if batch.name.begins_with("FireflyReef"):
			var reef := StaticBody3D.new()
			reef.name = "OffshoreReef"
			reef.collision_mask = 0
			island.add_child(reef)
			var skin := CollisionShape3D.new()
			skin.shape = batch.multimesh.mesh.create_trimesh_shape()
			skin.transform = batch.transform * batch.multimesh.get_instance_transform(0)
			reef.add_child(skin)
			continue
		if not _wanted(batch.name) or batch.multimesh == null or batch.multimesh.mesh == null:
			continue
		var mesh: Mesh = batch.multimesh.mesh
		if not corners.has(mesh):
			var local := mesh.create_convex_shape(true, false)
			corners[mesh] = local.points if local != null else PackedVector3Array()
		var local_points: PackedVector3Array = corners[mesh]
		if local_points.is_empty():
			continue
		for i in batch.multimesh.instance_count:
			var placed: Transform3D = batch.transform * batch.multimesh.get_instance_transform(i)
			# The headless renderer keeps no instance buffer and answers with identity transforms.
			# Piling every hull on the world origin would wall off the middle of the lagoon.
			if placed.is_equal_approx(Transform3D.IDENTITY):
				continue
			# The scatter stretches every rock differently and the physics engine does not keep a
			# non-uniform scale on a shape, so each instance owns a hull with the scale already applied.
			var baked := PackedVector3Array()
			baked.resize(local_points.size())
			for k in local_points.size():
				baked[k] = placed * local_points[k]
			var hull := ConvexPolygonShape3D.new()
			hull.points = baked
			var collider := CollisionShape3D.new()
			collider.shape = hull
			bodies.add_child(collider)
			count += 1
	cost_ms = (Time.get_ticks_usec() - started) * 0.001


func _wanted(node_name: StringName) -> bool:
	for family: String in FAMILIES:
		if String(node_name).begins_with(family):
			return true
	return false
