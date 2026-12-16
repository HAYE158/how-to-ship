extends "res://tools/lagoon/voyage_check.gd"
## Compare the cave and banks in a single daylight phase, with UI hidden.
func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	scene = load("res://assets/岛屿/lagoon_island/main.tscn").instantiate()
	scene.set_meta("forage_check",true)
	root.add_child(scene)
	scene.set_physics_process(false)
	scene.tour = false
	state = scene.ecology
	trip = scene.voyage
	skiff = trip.fishing
	await process_frame
	await physics_frame
	_check_forest()
	_check_route()
	await _photo("vault",Vector3(-27.7,11.65,-25.4),Vector3(-30.28,12.08,-37.45),67.)
	await _photo("southbank",Vector3(-72,10.3,96),Vector3(-73,1.44,68.65),45.)
	await _photo("inlet",Vector3(25,20,69),Vector3(20,0,39),53.)
	await _photo("boat",Vector3(41,4.6,15.6),Vector3(32.9,1.26,18.75),44.)
	await _photo("hills",Vector3(4,26,24),Vector3(-33,15,-12),44.)
	await _photo("grove",Vector3(73,13.44,46),Vector3(70,3,29),53.)
	await _photo("stream",Vector3(-23.1,12.64,-29.65),Vector3(-32.,12.,-24.55),66.)
	print("SHORE-CHECK ","FAIL" if bad else "PASS")
	quit(1 if bad else 0)


func _check_forest() -> void:
	var plants := [0,0,0]
	var wild := 0
	var bushes := 0
	var tree_count := 0
	var bare_dens := 0
	var clear := true
	for node in scene.get_node("Island").get_children():
		if not node is MultiMeshInstance3D:
			continue
		if node.name.begins_with("WildHedge_"):
			bushes += node.multimesh.instance_count
		if node.name.begins_with("P_Tree") or node.name.begins_with("P_Palm"):
			tree_count += node.multimesh.instance_count
	for plant in scene.get_node("Island").get_meta("harvest_sites"):
		if int(plant.type)<0:
			wild += 1
			clear = clear and plant.points.is_empty()
			if int(plant.animal)!=0:
				bare_dens += 1
			for site in state.sites:
				clear = clear and site.base.distance_to(state._xyz(plant.base))>.05
	for site in state.sites:
		plants[state.FOOD.find(site.item)] += 1
		clear = clear and not site.sockets.is_empty() and not site.fruits.is_empty()
	_expect(clear and wild==60 and bushes==60 and bare_dens>0 and state.dens.size()==19,"permanent wild shrubs, occupied dens "+str(bare_dens))
	_expect(plants==[30,15,18] and tree_count==251,"bearing shrubs, palms, orchard "+str(plants))


func _check_route() -> void:
	var space := root.world_3d.direct_space_state
	var probe := PhysicsShapeQueryParameters3D.new()
	var hull := BoxShape3D.new()
	hull.size = Vector3(2.18,1.04,4.56)
	probe.shape = hull
	probe.collision_mask = 1
	var count := 0
	# Static clearance survey only. The playable canoe has no rail.
	var route := Curve3D.new()
	route.bake_interval = .25
	var points := [skiff.MOOR,Vector3(23,0,29),Vector3(19.55,0,39),Vector3(19.55,0,49),
		Vector3(15,0,60),Vector3(-1,0,73),Vector3(-27,0,85),Vector3(-54,0,90),Vector3(-72,0,90)]
	for i in points.size():
		var p: Vector3 = points[i]
		var a: Vector3 = points[maxi(i-1,0)]
		var b: Vector3 = points[mini(i+1,points.size()-1)]
		var t := (b-a).normalized()*.33
		route.add_point(p,-t*p.distance_to(a),t*p.distance_to(b))
	var length := route.get_baked_length()
	for lane: float in [-1.,0.,1.]:
		for step in range(ceili(length*2.)+1):
			var dist := minf(step*.5,length)
			var center := route.sample_baked(dist,true)
			var dir := (route.sample_baked(minf(length,dist+.9),true)-route.sample_baked(maxf(0.,dist-.9),true)).normalized()
			var width := lerpf(1.28,3.4,smoothstep(52.,77.,center.z))*smoothstep(0.,9.,dist)
			var p := center+dir.cross(Vector3.UP)*lane*width
			probe.transform = Transform3D(Basis(Vector3.UP,atan2(-dir.x,-dir.z)),p+Vector3.UP*.21)
			var hits := space.intersect_shape(probe,1)
			if not hits.is_empty():
				_expect(false,"hull blocked by "+str(hits[0].collider.name)+" near "+str(p))
				break
			count += 1
	_expect(not bad,"hull samples across outlet "+str(count))


func _photo(label: String,eye: Vector3,target: Vector3,angle: float) -> void:
	scene.camera.position = eye
	scene.camera.look_at(target)
	scene.camera.fov = angle
	for i in 8:
		await process_frame
	await _picture(label)
