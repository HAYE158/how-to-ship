extends "res://tools/lagoon/island_check.gd"
## Fixed fixtures for the four reported views. Only the isolated test ledger is used.
var events: Array[Dictionary] = []

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	await _boot()
	await _check_static_props()
	_gate_posts()
	await _harvest()
	await _display()
	await _input()
	_require(events.size()==3,"all input checks completed")
	await _shore()
	scene.queue_free()
	await _frames(8)
	print("REUSE-CHECK ", "FAIL" if bad else "PASS")
	quit(1 if bad else 0)


func _check_static_props() -> void:
	if DisplayServer.get_name()=="headless":
		return
	# Node transforms and physics stayed correct even when the renderer put the
	# entire pier, logs and wreck at (0,0,0). Query the live rendering scenario.
	await RenderingServer.frame_post_draw
	var island := scene.get_node("Island") as Node3D
	var scenario := island.get_world_3d().scenario
	var origin := RenderingServer.instances_cull_aabb(AABB(-Vector3.ONE,Vector3.ONE*2.),scenario)
	var spots := [
		[game.PIER,"P_Pier"],[Vector3(41.6,1.22,10.86),"P_Pier"],
		[Vector3(31.62,1.43,-7.9),"DriftTimber"],[Vector3(33.3,1.44,-13.2),"P_Barrel"]
	]
	for seat in game.SEATS:
		spots.append([seat,"P_Bench"])
	for spot in spots:
		var at: Vector3 = spot[0]
		var hit: Dictionary = game.ray(at+Vector3.UP*2.,at-Vector3.UP*.3)
		var body_name := str(hit.collider.name) if hit else ""
		var visual := island.get_node_or_null(body_name.trim_suffix("_Body")) as MeshInstance3D
		var nearby := RenderingServer.instances_cull_aabb(AABB(at-Vector3.ONE,Vector3.ONE*2.),scenario)
		_require(body_name.begins_with(spot[1]) and visual!=null and visual.is_visible_in_tree()
			and visual.get_instance_id() in nearby and visual.get_instance_id() not in origin,
			"render and collision agree for %s at %s" % [body_name,at])


func _gate_posts() -> void:
	for pair in [[27,35],[49,53]]:
		var left: StaticBody3D = game.camp.get_node("GatePost%d"%pair[0])
		var right: StaticBody3D = game.camp.get_node("GatePost%d"%pair[1])
		var forward := left.global_position.direction_to(right.global_position).cross(Vector3.UP)
		for post in [left,right]:
			var pose: Transform3D = game.body.global_transform
			pose.origin = post.global_position-forward*.78
			pose.origin.y = game.floor_at(post.global_position)+.26
			var hit := KinematicCollision3D.new()
			_require(game.body.test_move(pose,forward*1.56,hit) and hit.get_collider()==post,"capsule hits "+post.name)
		var centre: Vector3 = left.global_position.lerp(right.global_position,.5)
		var through: Transform3D = game.body.global_transform
		through.origin = centre-forward*.78
		through.origin.y = game.floor_at(centre)+.26
		_require(not game.body.test_move(through,forward*1.56),"walk between "+left.name+" and "+right.name)


func _harvest() -> void:
	var original := [Items.Id.ROD,Items.Id.BASEBALL_BAT,Items.Id.BERRY,Items.Id.RABBIT]
	ledger.pole = true
	game.bag.slots.assign(original)
	await _key(KEY_G)
	await _slot(2)
	await _frames(30)
	_require(game.focus.winner.get("kind")=="fruit","real shrub in focus")
	var site = game.focus.winner.data
	var before: int = site.fruits.size()
	await _key(KEY_E)
	await _frames(22)
	_require(game.life.hand!=null and game.bag.overflow==Items.Id.BERRY and game.bag.slots==original and site.fruits.size()==before-1,"four slots plus one visible berry")
	await _show("extra_berry")
	var held_before: int = game.bag.held()
	_require(not game.bag.receive(Items.Id.CRAB) and game.bag.held()==held_before and game.bag.slots==original,"sixth item declined")
	await _frames(24)
	await _boot(true)
	_require(game.life.hand!=null and game.bag.overflow==Items.Id.BERRY and game.bag.slots==original,"read back fifth item")
	await _bite()
	await _frames(40)
	_require(game.bag.slots==original and not game.bag.overflow and game.life.hand==null,"eat extra berry without removing slot 3 or 4")
	await _slot(2)
	await _key(KEY_Q)
	await _frames(4)
	_require(game.bag.slots[2]==0 and game.bag.drops.size()==1,"Q frees one slot")
	await _key(KEY_G)
	await _frames(22)
	await _key(KEY_E)
	_require(game.bag.slots==original and not game.bag.overflow,"berry enters free slot first")
	_require(game.bag.receive(Items.Id.SCALLOP_SHELL),"accept fifth ordinary item")
	await _key(KEY_Q)
	await _frames(5)
	_require(not game.bag.overflow and game.bag.slots==original and game.bag.drops.size()==2,"Q puts down extra without changing slots")
	game.bag.slots[2] = Items.Id.LOBSTER
	game.bag.receive(Items.Id.CRAB)
	game.bag.cook(true)
	_require(game.bag.slots.has(Items.Id.CRAB) and not game.bag.overflow,"open slot reconciled after crafting")

	game.bag.slots.assign(original)
	game.bag.receive(Items.Id.LOBSTER)
	game.bag.cook(true)
	_require(not game.bag.overflow and game.bag.held()==Items.Id.MIX_BOX and not game.bag.slots.has(Items.Id.RABBIT),"temporary ingredient used once")
	game.bag.slots.assign(original)
	game.bag.receive(Items.Id.BERRY)
	game.bag._swap(Vector2i(0,3),Vector2i(1,0),Vector2i(Items.Id.RABBIT,0))
	_require(game.bag.bait.items[0]==Items.Id.RABBIT and game.bag.slots[3]==Items.Id.BERRY and not game.bag.overflow and game.life.hand!=null,"bait transfer frees a slot and stows extra")
	var shell = game.fauna.marine[0]
	game.fauna.selected = shell
	game.fauna.take()
	_require(game.bag.held()==shell.id and game.bag.overflow==shell.id and shell.sleep>0.,"full hotbar can collect shell on beach")
	var loose = game.bag.drops.front()
	game.bag.pick(loose)
	_require(game.bag.drops.has(loose),"sixth item remains in the world")
	game.bag.select_slot(0)
	_require(game.bag.held()==Items.Id.ROD and game.bag.drops.size()==3 and not game.bag.overflow,"slot switch safely releases extra")


func _display() -> void:
	game.bag.slots.assign([Items.Id.ROD,Items.Id.BASEBALL_BAT,0,Items.Id.RABBIT])
	game.life.equip(-1)
	ledger.key = game.State.Key.USED
	game.lodge.show()
	game.lodge.collision_layer = 1
	game.camp.refresh()
	game.travel(8)
	await _frames(12)
	await _walk(game.HUT,1.29)
	var display: Node3D = game.camp.wall
	var bounds := Items.model_bounds(display,game.lodge)
	print("DISPLAY rear ",bounds.end.z," vs board 1.014")
	_require(bounds.end.z<1.014 and display.get_child(0).scene_file_path==Items.scene_for(Items.Id.PISTOL).resource_path,"original scene clears backing")
	for part: MeshInstance3D in display.find_children("*","MeshInstance3D",true,false):
		var a := part.mesh.surface_get_arrays(0)
		var ids = a[Mesh.ARRAY_INDEX]
		var v = a[Mesh.ARRAY_VERTEX]
		var n = a[Mesh.ARRAY_NORMAL]
		var valid := true
		for i in range(0,ids.size(),3):
			var k = ids[i]
			if (v[ids[i+1]]-v[k]).cross(v[ids[i+2]]-v[k]).dot(n[k])>=0.:
				valid = false
		_require(valid,"visible outward faces "+part.name)
	var point: Vector3 = game.lodge.to_global(bounds.get_center())
	await _aim(point+game.lodge.basis.x*.53)
	await _frames(24)
	_require(game.focus.current!=display,"display unselected")
	await _show("display_plain")
	await _aim(point)
	await _frames(25)
	_require(game.focus.current==display,"display highlighted")
	await _show("display_rim")
	await _key(KEY_E)
	await _frames(6)
	_require(game.bag.slots[2]==Items.Id.PISTOL and ledger.sidearm and not display.visible,"display claim once")


func _input() -> void:
	game.travel(2)
	await _slot(2)
	await _frames(20)
	game.island_event.connect(func(key,detail):
		if key==&"shot":
			events.append(detail))
	var hud = game.sidearm.crosshair
	var canvas: Rect2 = root.get_visible_rect()
	print("HUD bounds ",hud.get_global_rect()," canvas ",canvas," window ",root.size)
	_require(hud.is_visible_in_tree() and hud.get_global_rect().is_equal_approx(canvas),"shared full-screen crosshair")
	await _aim(game.cam.position+Vector3(-8,1.4,3))
	await _frames(23)
	await _show("crosshair")
	await _bite()
	await _show("free_click")
	_require(events.size()==1 and not events[0].contact and game.body._firearm_recoil_kick>0.,"one empty-scene click with feedback")
	await _frames(21)
	await _aim(game.cam.position+Vector3(-8,5,-1))
	await _bite()
	_require(events.size()==2 and not events[1].contact,"no nearby creature required")
	await _frames(20)
	await _key(KEY_B)
	await _frames(3)
	await _bite()
	_require(not hud.is_visible_in_tree() and events.size()==2,"inventory intercepts click")
	await _key(KEY_B)
	await _slot(0)
	_require(not hud.visible,"other equipment returns to dot")
	await _slot(2)
	var fox = game.fauna._sites[0]
	var spot := Vector3(38.,1.,.4)
	spot.y = game.floor_at(spot)
	game.body.position = Vector3(38.,1.8,-6.2)
	await _frames(10)
	fox.root.position = spot
	fox.root.show()
	var hp: int = fox.health
	await _aim(spot+Vector3.UP*.32)
	await _bite()
	_require(events.size()==3 and events.back().contact and fox.health<hp,"visible subject beyond interaction range")
	await _frames(22)


func _shore() -> void:
	game.travel(0)
	game.body.position = Vector3(34.,.94,-1.8)
	await _frames(14)
	var water := Vector3(34.,.08,6.)
	var sand := Vector3(34.,0.,-.48)
	sand.y = game.floor_at(sand)
	game.angling.wet_point = water
	game.angling.spawn(Items.Id.LOBSTER,sand)
	var f = game.angling.creatures.back()
	var model: Node3D = f.node
	await _aim(sand+Vector3.UP*.14)
	await _frames(24)
	await _aim(model.position+Vector3.UP*.13)
	await _show("lobster_forward")
	# Resume on the physics clock after the frame capture before sampling deltas.
	await physics_frame
	var foot: Node3D = model.find_child("LeftLeg1",true,false)
	var origin := foot.rotation
	var moved := 0.
	var low := INF
	var high := 0.
	var align := 1.
	for i in 90:
		var old := model.position
		await physics_frame
		var delta := (model.position-old).slide(Vector3.UP)
		var pace := delta.length()*Engine.physics_ticks_per_second
		low = minf(low,pace)
		high = maxf(high,pace)
		moved = maxf(moved,origin.distance_to(foot.rotation))
		align = minf(align,delta.normalized().dot(-model.basis.z.normalized()))
		game.cam.look_at(model.position+Vector3.UP*.13)
	print("LOBSTER speed ",low," .. ",high," alignment ",align," leg excursion ",moved)
	_require(align>.999 and model.position.distance_to(water)<sand.distance_to(water),"face and approach the water")
	_require(low>1.14 and high<1.16 and moved>.15,"constant pace and walking legs")
	await _frames(77)
	_require(game.angling.creatures.is_empty(),"returns to water")
	game.angling.spawn(Items.Id.CRAB,sand)
	var crab = game.angling.creatures.back()
	await _frames(65)
	_require(crab.node.position.is_equal_approx(sand),"crab keeps pause")
	await _frames(115)
	_require(crab.node.position.distance_to(sand)>.35,"crab resumes sideways movement")
