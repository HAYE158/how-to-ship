extends SceneTree
## Build three small lacquer lunch boxes and render matching inventory icons.
var surface := SurfaceTool.new()


func piece(p: Vector3,s: Vector3,color: String,round_part := false,angle := 0.) -> void:
	var mesh: PrimitiveMesh = BoxMesh.new()
	if round_part:
		var ball := SphereMesh.new()
		ball.radial_segments = 12
		ball.rings = 6
		mesh = ball
	var a := mesh.get_mesh_arrays()
	var basis := Basis(Vector3.UP,angle)
	for idx in a[Mesh.ARRAY_INDEX]:
		surface.set_normal(basis*a[Mesh.ARRAY_NORMAL][idx])
		surface.set_color(Color(color))
		surface.add_vertex(p+basis*(a[Mesh.ARRAY_VERTEX][idx]*s))


func make_meal(kind: int) -> MeshInstance3D:
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var paint: String = ["196c74","a8412b","704890"][kind]
	piece(Vector3.ZERO,Vector3(.44,.078,.31),paint)
	for s in [-1.,1.]:
		piece(Vector3(.21*s,.03,0),Vector3(.024,.083,.322),"e7b260")
		piece(Vector3(0,.03,.155*s),Vector3(.438,.083,.018),"e7b260")
		piece(Vector3(0,-.011,.155*s),Vector3(.44,.009,.009),"ffdc8c")
	piece(Vector3(0,.057,0),Vector3(.38,.042,.27),"fff3c3")
	for i in 33:
		piece(Vector3(.007+cos(i*2.4)*.13,.082,sin(i*1.2)*.095),Vector3(.07,.03,.052),"fffbe1",true)
	for i in 4:
		var seafood := kind==0 or (kind==2 and i<2)
		var x := -.13+.084*i
		piece(Vector3(x,.11,-.028),Vector3(.081,.062,.18),"e45121" if seafood else "7d331f",true,-.21)
		for j in 3:
			piece(Vector3(x-.008*j+.009,.14,-.078+j*.044),Vector3(.057,.007,.015),"ffb374" if seafood else "cd7130",true,-.18)
		piece(Vector3(x,.103,.087),Vector3(.09,.023,.06),"6ba43b",true,i*.7)
		piece(Vector3(x+.036,.125,.087),Vector3(.038,.04,.038),"ffbf38",true)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = .71
	surface.set_material(mat)
	var node := MeshInstance3D.new()
	node.mesh = surface.commit()
	return node


func _initialize() -> void:
	_render.call_deferred()


func _render() -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(256,256)
	vp.transparent_bg = true
	vp.world_3d = World3D.new()
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var env := Environment.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("f7f5ef")
	env.ambient_light_energy = .84
	vp.world_3d.environment = env
	var light := DirectionalLight3D.new()
	vp.add_child(light)
	light.rotation_degrees = Vector3(-48, -29, 0)
	var cam := Camera3D.new()
	vp.add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.position = Vector3(.91,1.79,1.65)
	cam.look_at(Vector3(0,.05,0))
	cam.size = .61
	for i in 3:
		var model := make_meal(i)
		var packed := PackedScene.new()
		var label := "bento_"+str(i)
		if packed.pack(model)!=OK or ResourceSaver.save(packed,"res://assets/岛屿/lagoon_island/"+label+".scn",ResourceSaver.FLAG_COMPRESS)!=OK:
			quit(1)
			return
		vp.add_child(model)
		for frame in 5:
			await RenderingServer.frame_post_draw
		var pixels := vp.get_texture().get_image()
		if pixels.save_png("res://assets/UI/item_icons/"+label+".png")!=OK:
			quit(1)
			return
		model.free()
		print("BENTO ",i," ",pixels.get_used_rect())
	vp.queue_free()
	await process_frame
	quit()
