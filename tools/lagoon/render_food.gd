extends SceneTree
## Render orthographic inventory plates from the exact in-world meshes.

func _initialize() -> void:
	_render.call_deferred()


func _render() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(256,256)
	viewport.transparent_bg = true
	viewport.world_3d = World3D.new()
	viewport.msaa_3d = Viewport.MSAA_4X
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var env := Environment.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("e3efff")
	env.ambient_light_energy = .66
	viewport.world_3d.environment = env
	var light := DirectionalLight3D.new()
	viewport.add_child(light)
	light.rotation_degrees = Vector3(-44, -32, 0)
	light.light_energy = 1.93
	var cam := Camera3D.new()
	viewport.add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.position = Vector3(-.56,.68,2.0)
	cam.look_at(Vector3(0,.02,0))
	for row: Array in [["BerryCluster","berry",.46],["Coconut","coconut",.72],["OrchardFruit","tree_fruit",.61],["TideOpal","tide_opal",1.04],["Moonfin","moonfin",1.34]]:
		var model: MeshInstance3D = load("res://assets/岛屿/lagoon_island/"+row[0]+".scn").instantiate()
		viewport.add_child(model)
		model.rotation_degrees = Vector3(-8,7,-19)
		cam.size = row[2]
		for i in 5:
			await RenderingServer.frame_post_draw
		var pixels := viewport.get_texture().get_image()
		if pixels.get_pixel(0,0).a > .01 or pixels.get_pixel(128,128).a < .9 or pixels.save_png("res://assets/UI/item_icons/"+row[1]+".png") != OK:
			push_error("Invalid icon "+row[1])
			quit(1)
			return
		model.free()
		print("ORTHO ",row[1]," ",pixels.get_used_rect())
	viewport.queue_free()
	await process_frame
	quit()
