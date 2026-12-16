extends "res://tools/lagoon/render_bento.gd"

func make_seal() -> MeshInstance3D:
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	piece(Vector3.ZERO,Vector3(.44,.108,.44),"965235",true)
	piece(Vector3.UP*.026,Vector3(.423,.091,.423),"ffd078",true)
	piece(Vector3.UP*.046,Vector3(.367,.077,.367),"196276",true)
	for i in 32:
		var a := i*TAU/32.
		piece(Vector3(cos(a)*.193,.056,sin(a)*.193),Vector3(.02,.018,.027),"fff2ae" if i%4==0 else "b77244",false,-a)
	for i in 31:
		var a := -.47+i*.164
		var r := .131-i*.003
		piece(Vector3(cos(a)*r,.083,sin(a)*r),Vector3(.042,.019,.043),"7ffcea" if i<18 else "ffdc78",true)
	for side in [-1.,1.]:
		piece(Vector3(side*.079,.085,-.077),Vector3(.066,.025,.091),"ef7043",true,-side*.32)
		piece(Vector3(side*.055,.088,-.098),Vector3(.027,.024,.054),"ffca54",true,side*.44)
	piece(Vector3.UP*.094,Vector3(.092,.04,.064),"ff9554",true)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = .32
	mat.metallic = .24
	surface.set_material(mat)
	var node := MeshInstance3D.new()
	node.mesh = surface.commit()
	return node


func _render() -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(256,256)
	vp.transparent_bg = true
	vp.world_3d = World3D.new()
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var cam := Camera3D.new()
	vp.add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = .50
	cam.position = Vector3(.04,1.8,.81)
	cam.look_at(Vector3.UP*.024)
	var light := DirectionalLight3D.new()
	vp.add_child(light)
	light.rotation_degrees = Vector3(-58,-37,0)
	light.light_energy = 1.65
	var model := make_seal()
	var packed := PackedScene.new()
	if packed.pack(model)!=OK or ResourceSaver.save(packed,"res://assets/岛屿/lagoon_island/tide_seal.scn",ResourceSaver.FLAG_COMPRESS)!=OK:
		quit(1)
		return
	vp.add_child(model)
	for frame in 6:
		await RenderingServer.frame_post_draw
	var result := vp.get_texture().get_image().save_png("res://assets/UI/item_icons/tide_seal.png")
	vp.queue_free()
	await process_frame
	quit(result)
