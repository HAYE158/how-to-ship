extends SceneTree
## Grill models and icons. Pass -- --grill-only to regenerate just the four new dishes.
## orthogonal transparent PNG icons for both the 4 feasts and the 9 new single-roasted foods.
## Run windowed off-screen so Forward+ renders real shaded textures:
##   godot --path <repo> --windowed --resolution 320x320 --position -3200,-3200 --script res://tools/lagoon/render_cooking_assets.gd

const ICON_DIR := "res://assets/UI/item_icons/"
const MODEL_DIR := "res://assets/岛屿/lagoon_island/"
const ROAST_MODULATE := Color(0.86, 0.56, 0.34, 1.0)

var surface := SurfaceTool.new()


func _add_piece(pos: Vector3, size: Vector3, hex: String, form := 0, rot := Vector3.ZERO) -> void:
	var mesh: PrimitiveMesh
	if form == 1:
		var ball := SphereMesh.new()
		ball.radial_segments = 14
		ball.rings = 8
		mesh = ball
	elif form == 2:
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.5
		cyl.bottom_radius = 0.5
		cyl.height = 1.0
		cyl.radial_segments = 12
		mesh = cyl
	else:
		mesh = BoxMesh.new()
	var arrays := mesh.get_mesh_arrays()
	var basis := Basis.from_euler(rot)
	var col := Color(hex)
	for idx in arrays[Mesh.ARRAY_INDEX]:
		surface.set_normal(basis * arrays[Mesh.ARRAY_NORMAL][idx])
		surface.set_color(col)
		surface.add_vertex(pos + basis * (arrays[Mesh.ARRAY_VERTEX][idx] * size))


func _make_platter_base(rim_hex: String, bed_hex: String, oval := false) -> void:
	# Stylized warm driftwood / glazed ceramic platter with raised lip.
	if oval:
		_add_piece(Vector3(0, 0.024, 0), Vector3(0.50, 0.048, 0.36), rim_hex, 2)
		_add_piece(Vector3(0, 0.046, 0), Vector3(0.44, 0.022, 0.30), bed_hex, 2)
		for s: float in [-1.0, 1.0]:
			_add_piece(Vector3(s * 0.255, 0.042, 0), Vector3(0.052, 0.032, 0.11), "e7b260", 0)
	else:
		_add_piece(Vector3(0, 0.024, 0), Vector3(0.48, 0.048, 0.35), rim_hex, 0)
		for s: float in [-1.0, 1.0]:
			_add_piece(Vector3(s * 0.232, 0.044, 0), Vector3(0.026, 0.056, 0.362), "e7b260", 0)
			_add_piece(Vector3(0, 0.044, s * 0.172), Vector3(0.478, 0.056, 0.022), "e7b260", 0)
		_add_piece(Vector3(0, 0.046, 0), Vector3(0.42, 0.024, 0.30), bed_hex, 0)
	# Tropical leaf garnish around edges
	for i in 6:
		var a := float(i) * TAU / 6.0 + 0.35
		_add_piece(Vector3(cos(a) * 0.165, 0.062, sin(a) * 0.115), Vector3(0.11, 0.016, 0.06), "4d8f44", 1, Vector3(0.0, -a, 0.12))


func _add_skewer(z_off: float, chunks: Array[String], fruit_end := false) -> void:
	# Wooden bamboo skewer rod + alternating glazed chunks
	_add_piece(Vector3(0.0, 0.112, z_off), Vector3(0.014, 0.44, 0.014), "e2b772", 2, Vector3(0.0, 0.0, PI * 0.5))
	var count := chunks.size()
	for i in count:
		var x := lerpf(-0.145, 0.145, float(i) / maxf(1.0, float(count - 1)))
		var form := 1 if (fruit_end and (i == 0 or i == count - 1)) else 0
		var sz := Vector3(0.072, 0.068, 0.068) if form == 1 else Vector3(0.076, 0.062, 0.074)
		_add_piece(Vector3(x, 0.112, z_off), sz, chunks[i], form, Vector3(0.15, float(i) * 0.4, 0.08))
		if form == 0:
			_add_piece(Vector3(x, 0.144, z_off), Vector3(0.052, 0.008, 0.064), "3f1e12", 0)


func _prawn(origin: Vector3, size: float) -> void:
	for i in 7:
		var a := i*.64+.54
		var p := Vector3(.044*cos(a),.015*sin(a*.75),.056*sin(a))
		_add_piece(origin+p*size,Vector3(.055,.052,.052)*size*(1.12-.066*i),"f47534" if i%2==0 else "ffbb73",1)
	for s in [-1.,1.]:
		_add_piece(origin+Vector3(.026+s*.013,.009,-.062)*size,Vector3(.036,.026,.07)*size,"e85127",1,Vector3(0,-s*.73,0))


func make_feast(kind: String) -> MeshInstance3D:
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	match kind:
		"meal_sea_feast":
			_make_platter_base("137489","e6f8dd",true)
			for i in 3:
				_prawn(Vector3((i-1)*.136,.10,-.023),.8+i*.15)
			for i in 4:
				var p := Vector3((i-1.5)*.078,.086,.088)
				_add_piece(p,Vector3(.07,.044,.05),"ffe8aa",1)
				_add_piece(p+Vector3.UP*.018,Vector3(.05,.021,.034),"ffd332",1)
		"meal_surf_turf":
			_make_platter_base("813b23","eab25d")
			_add_skewer(.09,["973723","ff982e","bc5127","ef8132","973723"])
			for i in 2:
				var x := -.116+i*.225
				_add_piece(Vector3(x,.098,-.044),Vector3(.167,.076,.155),"a94121",1)
				for j in 3:
					_add_piece(Vector3(x+(j-1)*.033,.136,-.044),Vector3(.012,.009,.09),"4a2119",0,Vector3(0,.27,0))
			_prawn(Vector3(0,.134,-.052),1.12)
		"meal_island":
			_make_platter_base("167356","ffe6ae",true)
			_add_skewer(.064,["fabc3b","ac4022","f98232","a94623","dd3150"],true)
			_prawn(Vector3(.078,.108,-.055),1.23)
			for i in 8:
				var a := i*2.4
				var p := Vector3(-.103+cos(a)*.043,.096+i*.008,-.046+sin(a)*.038)
				_add_piece(p,Vector3.ONE*.063,"ffbf2d" if i%3==0 else "eb4152",1)
			for i in 3:
				_add_piece(Vector3(-.108+i*.022,.18,-.056),Vector3(.035,.095,.022),"86c548",1,Vector3(.31,0,.61-i*.56))
		"meal_odd":
			_make_platter_base("492450","b382cf")
			_add_piece(Vector3(0,.095,0),Vector3(.392,.089,.249),"7b409a",1)
			for i in 22:
				var a := i*2.4
				var r := sqrt(float(i)/22.)
				_add_piece(Vector3(.156*r*cos(a),.14-.02*r,.10*r*sin(a)),Vector3.ONE*(.05+.015*cos(i)),["ac55c0","704188","c683df","99c949"][i%4],1)
			for i in [-1,1]:
				var eye := Vector3(i*.048,.164,.014)
				_add_piece(eye,Vector3.ONE*.079,"fff6c0",1)
				_add_piece(eye+Vector3(0,.023,.026),Vector3.ONE*.033,"281636",1)
		"meal_fruit_bbq":
			# 水果烧烤大餐：炭烤果肉串 + 烤浆果与蜜金果角
			_make_platter_base("8c4529", "f3dfb6", false)
			_add_skewer(-0.072, ["d95138", "8e3b22", "f2b838", "8e3b22", "d95138"], true)
			_add_skewer(0.025, ["f2b838", "7a311c", "c8412c", "7a311c", "f2b838"], true)
			for i in 5:
				var x := -0.13 + float(i) * 0.065
				_add_piece(Vector3(x, 0.088, 0.105), Vector3(0.058, 0.052, 0.056), "e55343" if i % 2 == 0 else "f5bf42", 1)
		"meal_fruit_seafood":
			# 水果海鲜大餐：浅蓝釉船盘 + 橙红烤虾蟹钳 + 椰片与黄金果块
			_make_platter_base("1c6973", "f7edd2", true)
			# Central roasted lobster/crab curls
			for i in 3:
				var x := -0.115 + float(i) * 0.115
				_add_piece(Vector3(x, 0.105, -0.025), Vector3(0.095, 0.074, 0.14), "e45628", 1, Vector3(-0.15, 0.25 * float(i - 1), 0.1))
				_add_piece(Vector3(x, 0.136, -0.025), Vector3(0.065, 0.016, 0.09), "ffb76b", 1)
			# Coconut halves & golden fruit wedges + berries
			_add_piece(Vector3(-0.135, 0.092, 0.085), Vector3(0.096, 0.064, 0.086), "70452b", 1)
			_add_piece(Vector3(-0.135, 0.106, 0.085), Vector3(0.076, 0.042, 0.068), "fff7e4", 1)
			_add_piece(Vector3(0.015, 0.098, 0.092), Vector3(0.088, 0.068, 0.072), "f4be3b", 1)
			for i in 4:
				_add_piece(Vector3(0.11 + float(i % 2) * 0.046, 0.092 + float(i / 2) * 0.028, 0.065 + float(i / 2) * 0.036), Vector3(0.046, 0.046, 0.046), "d93a47", 1)
		"meal_fruit_feast":
			# 水果大餐：编织暖木圆盘 + 满盘椰碗、蜜金果切片、红串浆果塔
			_make_platter_base("b57b3c", "fff1cc", true)
			# Center coconut bowl
			_add_piece(Vector3(0.0, 0.108, -0.015), Vector3(0.165, 0.115, 0.155), "784829", 1)
			_add_piece(Vector3(0.0, 0.132, -0.015), Vector3(0.132, 0.075, 0.125), "fff8e8", 1)
			# Golden fruit slices around
			for i in 4:
				var a := float(i) * TAU / 4.0 + 0.55
				_add_piece(Vector3(cos(a) * 0.145, 0.096, sin(a) * 0.095), Vector3(0.092, 0.068, 0.082), "f6be34", 1, Vector3(0.1, a, 0.2))
			# Berry cluster topping
			for i in 7:
				var a := float(i) * 2.4
				var r := 0.018 + float(i) * 0.011
				_add_piece(Vector3(cos(a) * r, 0.166 + (0.024 if i == 0 else 0.0), -0.015 + sin(a) * r), Vector3(0.048, 0.048, 0.048), "e0384b" if i % 2 == 0 else "b9293f", 1)
		_:
			# 肉类烧烤：厚炭烤肉排 + 带骨烤腿 + 烤串 + 香草黄油
			_make_platter_base("5c2f24", "ecd2a6", false)
			# Two thick seared steaks with grill lines
			for s: float in [-1.0, 1.0]:
				var cx := s * 0.098
				_add_piece(Vector3(cx, 0.095, -0.025), Vector3(0.165, 0.066, 0.155), "8a381e", 1, Vector3(0.0, s * 0.18, 0.0))
				for l in 3:
					_add_piece(Vector3(cx - 0.036 + float(l) * 0.036, 0.127, -0.025), Vector3(0.016, 0.010, 0.115), "33160d", 0, Vector3(0.0, 0.25, 0.0))
			# Glazed drumstick with bone tip
			_add_piece(Vector3(-0.02, 0.118, 0.088), Vector3(0.145, 0.072, 0.086), "a74623", 1, Vector3(0.0, 0.15, 0.08))
			_add_piece(Vector3(0.095, 0.118, 0.098), Vector3(0.078, 0.026, 0.026), "fff3d6", 2, Vector3(0.0, 0.12, PI * 0.5))
			# Butter pat & herb sprig
			_add_piece(Vector3(-0.095, 0.136, -0.025), Vector3(0.044, 0.024, 0.044), "ffe27a", 0)
			_add_piece(Vector3(0.095, 0.136, -0.025), Vector3(0.048, 0.022, 0.036), "68a846", 1)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.diffuse_mode = BaseMaterial3D.DIFFUSE_BURLEY
	mat.roughness = 0.80
	surface.set_material(mat)
	var node := MeshInstance3D.new()
	node.name = kind
	node.mesh = surface.commit()
	return node


func _apply_roast_tint(root_node: Node3D) -> void:
	var meshes: Array = root_node.find_children("*", "MeshInstance3D", true, false)
	if root_node is MeshInstance3D:
		meshes.push_front(root_node)
	for m: MeshInstance3D in meshes:
		if m.mesh == null:
			continue
		for surf in m.mesh.get_surface_count():
			var base: Material = m.get_active_material(surf)
			if base is StandardMaterial3D:
				var copy := (base as StandardMaterial3D).duplicate() as StandardMaterial3D
				copy.albedo_color = copy.albedo_color * ROAST_MODULATE
				copy.roughness = clampf(copy.roughness * 0.85, 0.45, 0.88)
				m.set_surface_override_material(surf, copy)
			else:
				var fallback := StandardMaterial3D.new()
				fallback.albedo_color = Color(0.76, 0.44, 0.24)
				fallback.roughness = 0.72
				m.set_surface_override_material(surf, fallback)


func _model_bounds(model: Node3D, frame: Node3D) -> AABB:
	var to_frame := frame.global_transform.affine_inverse()
	var meshes: Array = model.find_children("*", "MeshInstance3D", true, false)
	if model is MeshInstance3D:
		meshes.push_front(model)
	var bounds := AABB()
	var first := true
	for mesh: MeshInstance3D in meshes:
		var box: AABB = to_frame * mesh.global_transform * mesh.get_aabb()
		bounds = box if first else bounds.merge(box)
		first = false
	return bounds


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(256, 256)
	vp.transparent_bg = true
	vp.world_3d = World3D.new()
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)

	var env := Environment.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("fff3de")
	env.ambient_light_energy = 0.92
	vp.world_3d.environment = env

	var key_light := DirectionalLight3D.new()
	key_light.light_color = Color("fff4de")
	key_light.light_energy = 1.15
	key_light.rotation_degrees = Vector3(-46, -32, 0)
	vp.add_child(key_light)

	var rim_light := DirectionalLight3D.new()
	rim_light.light_color = Color("ffc886")
	rim_light.light_energy = 0.48
	rim_light.rotation_degrees = Vector3(-22, 138, 0)
	vp.add_child(rim_light)

	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	vp.add_child(cam)

	var grill_only := "--grill-only" in OS.get_cmdline_user_args()
	var dishes := ["meal_sea_feast","meal_surf_turf","meal_island","meal_odd"]
	if not grill_only:
		dishes.append_array(["meal_fruit_bbq","meal_fruit_seafood","meal_fruit_feast","meal_meat_bbq"])
	for feast_name: String in dishes:
		var model := make_feast(feast_name)
		var packed := PackedScene.new()
		if packed.pack(model) != OK or ResourceSaver.save(packed, MODEL_DIR + feast_name + ".scn", ResourceSaver.FLAG_COMPRESS) != OK:
			print("FAIL saving model ", feast_name)
			quit(1)
			return
		var holder := Node3D.new()
		vp.add_child(holder)
		holder.add_child(model)
		cam.position = Vector3(0.86, 1.52, 1.48)
		cam.look_at(Vector3(0.0, 0.08, 0.0))
		cam.size = 0.62
		for _f in 5:
			await RenderingServer.frame_post_draw
		var img := vp.get_texture().get_image()
		var result := OK
		if feast_name in ["meal_sea_feast","meal_surf_turf","meal_island","meal_odd"]:
			result = ResourceSaver.save(ImageTexture.create_from_image(img),ICON_DIR+feast_name+".res",ResourceSaver.FLAG_COMPRESS)
		else:
			result = img.save_png(ICON_DIR + feast_name + ".png")
		if result != OK:
			print("FAIL saving icon ", feast_name)
			quit(1)
			return
		print("FEAST ", feast_name, " rect=", img.get_used_rect())
		holder.queue_free()
		await process_frame

	if grill_only:
		vp.queue_free()
		await process_frame
		quit()
		return
	# 2. Render orthogonal warm-roasted icons for the 9 single-roasted foods
	var roasts := [
		["roast_berry", "res://assets/岛屿/lagoon_island/BerryCluster.scn", Vector3(0.85, 0.95, 1.05)],
		["roast_coconut", "res://assets/岛屿/lagoon_island/Coconut.scn", Vector3(0.85, 0.95, 1.05)],
		["roast_tree_fruit", "res://assets/岛屿/lagoon_island/OrchardFruit.scn", Vector3(0.85, 0.95, 1.05)],
		["roast_rabbit", "res://assets/动物/white_rabbit.tscn", Vector3(1.15, 0.72, 1.05)],
		["roast_squirrel", "res://assets/动物/squirrel.tscn", Vector3(1.15, 0.72, 1.05)],
		["roast_fox_meat", "res://assets/道具/fox_meat.tscn", Vector3(0.92, 0.95, 1.08)],
		["roast_badger_meat", "res://assets/道具/badger_meat.tscn", Vector3(0.92, 0.95, 1.08)],
		["roast_lobster", "res://assets/动物/lobster.tscn", Vector3(1.05, 1.15, 1.05)],
		["roast_fish", "res://assets/动物/flying_fish.tscn", Vector3(1.18, 0.68, 0.95)],
	]
	for entry: Array in roasts:
		var out_name: String = entry[0]
		var scene_path: String = entry[1]
		var dir_vec: Vector3 = (entry[2] as Vector3).normalized()
		var holder := Node3D.new()
		vp.add_child(holder)
		var inst := (load(scene_path) as PackedScene).instantiate() as Node3D
		holder.add_child(inst)
		_apply_roast_tint(inst)
		# Small golden grill steam/glaze accent dots beneath or around? Keep pure model clean!
		await process_frame
		var b := _model_bounds(inst, holder)
		var center := b.get_center()
		var extent := maxf(b.size.length() * 0.78, 0.12)
		cam.position = center + dir_vec * (extent * 2.6)
		cam.look_at(center)
		cam.size = extent * 1.18
		for _f in 5:
			await RenderingServer.frame_post_draw
		var img := vp.get_texture().get_image()
		if img.save_png(ICON_DIR + out_name + ".png") != OK:
			print("FAIL saving roast icon ", out_name)
			quit(1)
			return
		print("ROAST-ICON ", out_name, " rect=", img.get_used_rect())
		holder.queue_free()
		await process_frame

	vp.queue_free()
	await process_frame
	print("COOKING-ASSETS PASS")
	quit(0)
