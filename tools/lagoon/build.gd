extends SceneTree
## Convert the Blender staging buffers to a static Godot scene. No JSON parser at runtime.

const STAGE := "res://.checks/lagoon/"
const DEST := "res://assets/岛屿/lagoon_island/"
var binary: FileAccess
var root_map := Node3D.new()
var shared := ShaderMaterial.new()
var habitat := StaticBody3D.new()


func _initialize() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("Use a rendering device for MultiMesh serialization")
		quit(1)
		return
	root_map.name = "Lagoon"
	_add(habitat, "Habitat", Transform3D.IDENTITY)
	binary = FileAccess.open(STAGE + "island.bin", FileAccess.READ)
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(STAGE + "layout.json"))
	if binary == null or layout.is_empty():
		push_error("Run refine.py in Blender before building the scene")
		quit(1)
		return
	binary.seek_end(-256 * 256 * 3)
	var grain := Image.create_from_data(256, 256, false, Image.FORMAT_RGB8, binary.get_buffer(256 * 256 * 3))
	grain.generate_mipmaps()
	var texture := ImageTexture.create_from_image(grain)
	if ResourceSaver.save(texture, DEST + "grain.res") != OK:
		quit(1)
		return
	shared.shader = load(DEST + "island.gdshader")
	shared.set_shader_parameter("grain", load(DEST + "grain.res"))
	root_map.set_meta("harvest_sites",JSON.parse_string(FileAccess.get_file_as_string(STAGE+"sites.json")))
	var totals := {"terrain": 0, "prop": 0, "scatter": 0, "groundcover": 0}
	for key: String in layout:
		var spec: Dictionary = layout[key]
		var mesh := _read_mesh(spec.buffers,key)
		mesh.resource_name = key
		if spec.category == "food":
			var food := MeshInstance3D.new()
			food.name = key
			food.mesh = mesh
			var packed := PackedScene.new()
			var status := packed.pack(food)
			food.free()
			if status != OK or ResourceSaver.save(packed,DEST+key+".scn",ResourceSaver.FLAG_COMPRESS) != OK:
				quit(1)
				return
			continue
		if key in ["SpringPool","LagoonFalls"]:
			var spring := ShaderMaterial.new()
			spring.shader = load(DEST+"spring.gdshader")
			spring.set_shader_parameter("grain",load(DEST+"grain.res"))
			spring.set_shader_parameter("fall",key=="LagoonFalls")
			mesh.surface_set_material(0,spring)
		var tiles := {}
		for row: Array in spec.instances:
			var xf := _transform(row[1])
			totals[spec.category] += 1
			if spec.category in ["terrain", "prop"]:
				var item := MeshInstance3D.new()
				item.mesh = mesh
				if key in ["LagoonFalls","SpringPool"]:
					item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				_add(item, row[0].replace(".", "_"), xf)
				if key not in ["ChartLid","RainBranch","RainCreek","RootGate","BriarL", "BriarR", "OrchardHollow", "SpringPool", "LagoonFalls", "Pennants", "BadgerPennant", "Rigging", "P_Campfire", "Porch", "OuterIslets", "Salvage", "SeatDetails"]:
					var body := StaticBody3D.new()
					_add(body, item.name + "_Body", xf)
					var shape := CollisionShape3D.new()
					if key in ["P_Pier", "Landing"]:
						# One continuous tread, even over the visible gaps between planks.
						var deck := BoxShape3D.new()
						if key == "P_Pier":
							deck.size = Vector3(20.0, .16, 2.95)
							shape.position = Vector3(10.0, -.01, 0)
						else:
							deck.size = Vector3(3.32, .16, 2.95)
							shape.position = Vector3(-1.6, -.157, 0)
							shape.rotation.z = .105
						shape.shape = deck
					else:
						shape.shape = mesh.create_trimesh_shape()
					body.add_child(shape)
					shape.owner = root_map
			else:
				if key.begins_with("P_Rock") or key.begins_with("P_Tree") or key.begins_with("P_Palm"):
					_add_obstacle(key, mesh, xf)
				var size := 16.0 if key=="Meadow" else (24.0 if spec.category=="groundcover" else 36.0)
				var cell := Vector2i(floori(xf.origin.x / size), floori(xf.origin.z / size))
				if not tiles.has(cell):
					tiles[cell] = []
				tiles[cell].append(xf)
		for cell: Vector2i in tiles:
			_batch(mesh, key, spec.category, cell, tiles[cell])
	binary.close()
	print("BUILT ", totals)
	if totals.scatter != 984 or totals.terrain != 1:
		quit(1)
		return
	var scene := PackedScene.new()
	var err := scene.pack(root_map)
	if err == OK:
		err = ResourceSaver.save(scene, DEST + "lagoon.scn", ResourceSaver.FLAG_COMPRESS)
	root_map.free()
	quit(err)


func _add(item: Node3D, label: String, xf: Transform3D) -> void:
	item.name = label
	item.transform = xf
	root_map.add_child(item)
	item.owner = root_map


func _add_obstacle(key: String, mesh: Mesh, xf: Transform3D) -> void:
	var collision := CollisionShape3D.new()
	if key.begins_with("P_Rock"):
		# Bake the scale and tilt into the hull. Physics nodes keep unit scale.
		var hull := ConvexPolygonShape3D.new()
		var points: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		hull.points = Transform3D(xf.basis, Vector3.ZERO) * points
		collision.shape = hull
		collision.position = xf.origin
	else:
		var trunk := CylinderShape3D.new()
		var scale := xf.basis.get_scale()
		trunk.height = 3.2 * scale.y
		trunk.radius = (0.31 if key.begins_with("P_Palm") else 0.41) * scale.x
		collision.shape = trunk
		collision.transform = xf.orthonormalized().translated_local(Vector3.UP * trunk.height * .45)
	habitat.add_child(collision, true)
	collision.owner = root_map
	if key.begins_with("P_Tree"):
		# Thin, stepped crown surfaces, leaving the underside open to traversal.
		var box := mesh.get_aabb()
		var height := box.end.y * xf.basis.get_scale().y
		var width := minf(box.size.x,box.size.z)*xf.basis.get_scale().x
		for i in 2:
			var top := CollisionShape3D.new()
			var cap := CylinderShape3D.new()
			cap.radius = width*(.36 if i==0 else .215)
			cap.height = .23
			top.shape = cap
			top.position = xf.origin+Vector3.UP*(height*(.808 if i==0 else .944)-.11)
			habitat.add_child(top,true)
			top.owner = root_map


func _batch(mesh: Mesh, key: String, category: String, cell: Vector2i, items: Array) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = items.size()
	for i in items.size():
		mm.set_instance_transform(i, items[i])
	var item := MultiMeshInstance3D.new()
	item.multimesh = mm
	if key in ["WildHedge","BerryHedge"]:
		var hedge := shared.duplicate() as ShaderMaterial
		hedge.shader = load(DEST + "hedge.gdshader")
		item.material_override = hedge
	item.extra_cull_margin = 0.6
	if key in ["WalkDetails","SignalPoles","RidgeRibbon","FireflyReef","SightLine","RainPath"]:
		# These batches are parts of landmarks, visible with their parent structures.
		item.visibility_range_end = 0.
	elif category == "groundcover" or key.begins_with("P_Coral"):
		# Grass blades fade individually before their 16 m cell leaves the view.
		item.visibility_range_end = 65.0 if key=="Meadow" else 85.0
		item.visibility_range_end_margin = 3.0 if key=="Meadow" else 10.0
		item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_add(item, "%s_%d_%d" % [key, cell.x, cell.y], Transform3D.IDENTITY)


func _read_mesh(buffers: Array,key: String) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	var slots := [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV]
	for i in slots.size():
		var block: Array = buffers[i]
		binary.seek(int(block[0]))
		var bytes := binary.get_buffer(int(block[1]))
		if i == 2:
			arrays[slots[i]] = bytes.to_color_array()
		elif i == 3:
			var tags := bytes.to_vector2_array()
			if key=="Meadow":
				for j in tags.size():
					tags[j].x = 2.125
			arrays[slots[i]] = tags
		else:
			arrays[slots[i]] = bytes.to_vector3_array()
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, shared)
	return mesh


func _transform(data: Array) -> Transform3D:
	return Transform3D(Vector3(data[0], data[1], data[2]), Vector3(data[3], data[4], data[5]),
		Vector3(data[6], data[7], data[8]), Vector3(data[9], data[10], data[11]))
