extends SceneTree
## Bake the local Blender pass into the packed island, leaving all other assets intact.
const DEST := "res://assets/岛屿/lagoon_island/lagoon.scn"

func _initialize() -> void:
	var scene: Node3D = load(DEST).instantiate()
	var river: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://.checks/lagoon/river.json"))
	var land: MeshInstance3D = scene.get_node("Terrain")
	var arrays := land.mesh.surface_get_arrays(0)
	var mat := land.mesh.surface_get_material(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var heights := {}
	for row in river.heights:
		heights[Vector2(row[0],row[1])] = row[2]
	var changed := 0
	for i in points.size():
		var v := points[i]
		var key := Vector2(v.x,v.z)
		if heights.has(key):
			points[i].y = heights[key]
			changed += 1
	if changed<40:
		push_error("River data does not match this island")
		quit(1)
		return
	arrays[Mesh.ARRAY_VERTEX] = points
	var terrain := ArrayMesh.new()
	terrain.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	terrain.surface_set_material(0,mat)
	land.mesh = terrain
	scene.get_node("Terrain_Body").get_child(0).shape = terrain.create_trimesh_shape()
	for part in scene.get_children():
		if part.name.begins_with("RushBank") or part.name in ["SpringVent","SpringVent_Body"]:
			part.free()
	for key: String in ["SpringVent","RainCreek","RushBank"]:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for face: Array in river[key]:
			var n: Array = face[3]
			var rgb: Array = face[4]
			st.set_normal(Vector3(n[0],n[1],n[2]))
			st.set_color(Color(rgb[0],rgb[1],rgb[2]))
			st.set_uv(Vector2(6.,0.))
			for i in 3:
				var v: Array = face[i]
				st.add_vertex(Vector3(v[0],v[1],v[2]))
		st.set_material(mat)
		var part: MeshInstance3D = scene.get_node_or_null(key)
		if not part:
			part = MeshInstance3D.new()
			part.name = key
			scene.add_child(part)
			part.owner = scene
		part.mesh = st.commit()
		if key=="RainCreek":
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if key=="SpringVent":
			var body := StaticBody3D.new()
			body.name = "SpringVent_Body"
			scene.add_child(body)
			body.owner = scene
			var shape := CollisionShape3D.new()
			shape.shape = part.mesh.create_trimesh_shape()
			body.add_child(shape)
			shape.owner = scene
	var packed := PackedScene.new()
	var status := packed.pack(scene)
	if status==OK:
		status = ResourceSaver.save(packed,DEST,ResourceSaver.FLAG_COMPRESS)
	print("SPRING baked terrain corners ",changed," status ",status)
	scene.free()
	quit(status)
