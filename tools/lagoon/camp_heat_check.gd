extends SceneTree
## F5 work order 08 C. Real meshes and physics, isolated OP inventory only.
const State := preload("res://assets/岛屿/lagoon_island/island_state.gd")
const Heat := preload("res://assets/岛屿/lagoon_island/island_heat.gd")
const Items := preload("res://scripts/prototype/shore_items.gd")
const I := Items.Id
var g
var c
var b
var a: Player
var bad := false
var file := "user://camp_heat_check_%d.json"%OS.get_process_id()


func _initialize() -> void:
	call_deferred("_run")


func check(ok: bool, label: String) -> void:
	print("CAMP ",label," ","PASS" if ok else "FAIL")
	if not ok:
		bad = true
		print("feet=",a.position," prompt=",g.prompt," heat=",b.heat," held=",b.held()," bar=",b.slots)


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func press(key: Key, down: bool) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = key
	ev.keycode = key
	ev.pressed = down
	Input.parse_input_event(ev)
	Input.flush_buffered_events()
	g.map._unhandled_input(ev)
	await frames(2)


func aim(p: Vector3) -> void:
	g.cam.look_at(p)
	await frames(4)


func roundtrip() -> void:
	# Never point the active OP session at a file.
	b.sync(false)
	g.capture_live_state()
	var snap := State.new()
	snap.data.merge(g.data,true)
	snap.inventory = g.state.inventory.duplicate(true)
	snap.player_health = g.state.player_health
	snap.player_hunger = g.state.player_hunger
	snap.elites = g.state.elites.duplicate(true)
	snap.cooking = g.state.cooking.duplicate(true)
	snap.food_effects = g.state.food_effects.duplicate(true)
	snap.lore.assign(g.state.lore)
	snap.has_live_pose = g.state.has_live_pose
	snap.player_pos = g.state.player_pos
	snap.player_yaw = g.state.player_yaw
	snap.path = file
	var wrote := snap.commit()
	var disk := State.new()
	disk.load_save(file,"")
	check(wrote and disk.schema_version==State.SCHEMA_VERSION and not disk.write_locked and not disk.using_backup and g.state.path=="","isolated combined save load")
	g.state.has_live_pose = disk.has_live_pose
	g.state.player_pos = disk.player_pos
	g.state.player_yaw = disk.player_yaw
	g.state.inventory = disk.inventory
	g.state.elites = disk.elites
	g.state.player_health = disk.player_health
	g.state.player_hunger = disk.player_hunger
	g.state.cooking = disk.cooking
	g.state.food_effects = disk.food_effects
	g.state.lore.assign(disk.lore)
	g._apply_loaded_state(false)


func _fire() -> void:
	check(g.op.active and g.state.path=="" and g.op.last_preset=="op_heat","isolated hearth start")
	var group: Array = g.op.camp_choices().map(func(row): return row[2])
	check(group.count("op_heat")==1 and group.count("op_plate")==1 and group.has("op_lore") and group.has("op_campfire"),"both work orders in camp menu")
	var offers: Array = g.guide_sellable_entries()
	check(offers.size()==4 and offers[2].label.contains("微焦") and offers[3].label.contains("焦透"),"coach shows food grades")
	check(g.deliver_guide_slot(2) and b.heat_at(2)==0 and b.heat_at(3)==4,"selling one portion keeps neighbor grade")
	check(g.deliver_guide_all()>0 and b.heat.is_empty(),"coach settlement clears heat")
	g.op.apply("op_reset")
	await frames(15)
	check(g.camp.focus.get("key")=="cook" and b.held()==I.BERRY,"hearth under crosshair")
	var initial: Vector3 = g.cam.rotation
	await press(KEY_E,true)
	await frames(38)
	g.cam.rotate_y(1.4)
	await frames(50)
	await press(KEY_E,false)
	check(b.held()==I.BERRY and g.camp.hold<0.,"turn away cancels roast")
	g.cam.rotation = initial
	await frames(8)
	var raw: MeshInstance3D = g.life.sites[0].fruits[0]
	var skin := raw.get_active_material(0)
	for grade in range(1,5):
		await press(KEY_E,true)
		await frames(150 if grade==1 else 78)
		if b.held_heat()!=grade or g.camp.hold>=0.:
			print("hold diagnostic ",g.camp.hold," grade ",b.held_heat()," focus ",g.camp.focus.get("key",""))
		check(b.held()==I.ROAST_BERRY and b.held_heat()==grade and g.camp.hold<0.,"one step per hold %d"%grade)
		var hand := g.life.hand as MeshInstance3D
		check(hand and hand.get_active_material(0)!=skin and hand.get_active_material(0).shader==Heat.SURFACE and raw.get_active_material(0)==skin,"local material %d"%grade)
		await press(KEY_E,false)
		if grade<4:
			await press(KEY_E,true)
			await frames(40)
			await press(KEY_E,false)
			check(b.held_heat()==grade and g.camp.hold<0.,"early release preserves grade %d"%grade)
	await press(KEY_E,true)
	await frames(84)
	await press(KEY_E,false)
	check(b.held_heat()==4 and b.slots.count(I.ROAST_BERRY)==4,"burnt cap is idempotent")
	b._swap(Vector2i(0,0),Vector2i(0,1),Vector2i(I.ROAST_BERRY,I.ROAST_BERRY))
	check(b.held_heat()==2 and b.heat_at(1)==4,"swap identical fruit ids")
	b.select_slot(1)
	# Aim away from the guide's automatic sale cone.
	await aim(a.position+Vector3(3.,.7,0.))
	b.throwing = .24
	b.release()
	await frames(118)
	var drop: Dictionary = b.drops.back()
	check(drop.heat==4 and not drop.air,"toss keeps heat")
	await roundtrip()
	drop = b.drops.back()
	check(drop.heat==4 and b.heat_at(0)==2,"ground and hotbar preserve distinct grades")
	b.pick(drop)
	check(b.heat_at(1)==4,"pickup restores heat")
	check(b.receive(I.ROAST_BERRY,{},0,3) and b.overflow==I.ROAST_BERRY and b.held_heat()==3,"extra hand accepts scorched fruit")
	await roundtrip()
	check(b.held_heat()==3 and b.heat_at(1)==4,"extra hand distinct after reload")
	b.select_slot(2)
	check(b.drops.back().heat==3 and b.held_heat()==3,"switch drops original extra hand")
	b.toggle()
	check(b.panel._quickbar._slots[1].quantity.text=="焦透","inventory badge")
	b.toggle()
	var all := true
	for id in Items.ROAST:
		var cooked: int = Items.ROAST[id]
		all = all and Heat.category(cooked)==String(Items.ingredient_category(id))
		for grade in range(1,5):
			all = all and Heat.level(cooked,grade)==grade
		check(Heat.level(cooked,0)==1,"legacy cooked item "+str(id))
	check(all and Heat.level(I.ORDINARY_CRAB,0)==1 and b.value(I.ORDINARY_CRAB)==6,"all categories and old crab value")


func _kitchen() -> void:
	g.op.apply("op_plate")
	await frames(18)
	var bodies: Array = g.camp.solids.duplicate()
	check(bodies.size()==4 and g.camp.focus.get("key")=="mixed","grill reachable with four solids")
	for solid: StaticBody3D in bodies:
		var size: Vector3 = solid.get_child(0).shape.size
		var hit_all := true
		for dir in [Vector3.RIGHT,Vector3.LEFT,Vector3.BACK,Vector3.FORWARD,Vector3.UP]:
			var start := solid.to_global((size*.5+Vector3.ONE*.04)*dir)
			hit_all = hit_all and g.ray(start,solid.global_position).get("collider")==solid
		check(hit_all,"sides and top "+solid.name)
		var from := a.global_transform
		# Approach the stall from the path, not through the roof of the lodge.
		var side := -1. if solid.name=="SealStall" else 1.
		var outward := solid.global_basis.z.normalized()*side
		from.origin = solid.to_global(Vector3(0.,0.,size.z*.5*side))+outward*.65
		from.origin.y = g.floor_at(from.origin)+.06
		var hit := KinematicCollision3D.new()
		var motion := -outward*.83
		var blocked := a.test_move(from,motion,hit)
		check(blocked and hit.get_collider()==solid,"player blocked by "+solid.name)
	var card: Dictionary = g.camp.order_cards[0]
	check(card.label.text==card.back.text and card.back.basis.z.dot(card.label.basis.z)<-.99 and not card.back.no_depth_test,"two outward labels share one order")
	var grill: Node3D = g.camp.grill_node
	for side in [-1.,1.]:
		a.position = grill.to_global(Vector3(0,0,side*1.6))
		a.position.y = g.floor_at(a.position)+.04
		a.velocity = Vector3.ZERO
		await frames(14)
		await aim(card.root.global_position)
		check(g.camp.focus.get("key")=="order0","ticket side "+str(side))
		await aim(grill.to_global(Vector3(0,1.02,0)))
		check(g.camp.focus.get("key")=="mixed","rack side "+str(side))
	g.op.apply("op_plate")
	await frames(18)
	g._interact()
	await frames(4)
	check(c.staged_items==[I.ROAST_BERRY] and c.stage_heat(0)==4 and g.camp.solids==bodies,"refresh keeps solids and burnt ingredient")
	await roundtrip()
	check(c.staged_items==[I.ROAST_BERRY] and c.stage_heat(0)==4 and c.cancel_staging(),"staged reload and refund")
	check(b.heat_at(0)==4 and c.staged_items.is_empty(),"refund preserves severity")
	g.op.apply("op_plate")
	check(c.stage_held_ingredient(),"add burnt fruit to replacement test")
	g.life.equip(2)
	check(c.stage_held_ingredient(),"add meat before replacement")
	var version: int = c.stage_revision
	check(c.take_ingredient(0,version) and not c.take_ingredient(0,version) and c.staged_items==[I.RABBIT] and b.heat_at(0)==4,"take only burnt piece and reject stale request")
	g.life.equip(3)
	check(c.stage_held_ingredient(),"replace with normal cooked fruit")
	g.life.equip(1)
	check(c.stage_held_ingredient() and c.batch_heat==0 and c.is_cooking() and c.take_ingredient(0,c.stage_revision) and not c.is_cooking(),"no removed penalty and ignition is reversible")
	for grades in [[4,3,0],[3,4,0],[3,0,0],[1,0,0]]:
		g.op.apply("op_plate")
		for i in 3:
			var raw := I.RABBIT if i==2 else I.BERRY
			g.life.equip(i)
			b.swap_held(Items.ROAST[raw] if grades[i] else raw,grades[i])
			check(c.stage_held_ingredient(),"stage "+str(grades)+" item "+str(i))
		var severity: int = grades.max() if grades.max()>=3 else 0
		check(c.is_cooking() and c.cooking_meal_id==I.MEAL_FRUIT_BBQ and c.batch_heat==severity and not g.food.poisoned(),"worst current grade only "+str(grades))
		if grades[0]==4:
			await roundtrip()
			check(c.is_cooking() and c.batch_heat==4 and c.staged_items.size()==3,"in-flight meal after reload")
		var name := Heat.label(I.MEAL_FRUIT_BBQ,severity)
		check(c.menu_subtitle().contains(name) and c.menu_choices()[0][0].contains(name) and c.grill_prompt().contains(name),"cooking labels "+str(grades))
		c.tick(10.1)
		c.tick(.9)
		if grades[0]==4:
			await roundtrip()
		check(c.menu_subtitle().contains(name) and c.menu_choices()[0][0].contains(name) and c.grill_prompt().contains(name),"ready labels "+str(grades))
		check(c.is_ready() and c.claim_ready_meal() and not c.claim_ready_meal(),"one plate per batch")
		check(g.note.contains(name),"claim label "+str(grades))
		g.life.equip(b.slots.find(I.MEAL_FRUIT_BBQ))
		check(b.held_heat()==severity and b.held_need().get("fruit")==2 and not g.food.poisoned(),"meal grade and portions")
		if grades[0]==4:
			b.throwing = 0.
			b.release()
			await roundtrip()
			var plate: Dictionary = b.drops.back()
			b.pick(plate)
			g.life.equip(b.slots.find(I.MEAL_FRUIT_BBQ))
			check(b.held_heat()==4 and b.held_need().get("meat")==1,"plate drop reload pickup")
		g.life.eat()
		await frames(46)
		check(g.food.poisoned()==(severity>=3) and g.food.nauseous()==(severity==4) and g.fauna.stun==0.,"meal effects only on eating")
	g.op.apply("op_cabin")
	await frames(6)
	check(g.camp.solids.all(func(body):return body.collision_layer==0),"no solids before delivery")
	var spot := grill.global_position
	var waiting: Dictionary = b.spawn(I.ROAST_BERRY,spot,Vector3.ZERO,{},0,4)
	g._upgrade()
	g.cut = 4.8
	a.position = spot
	a.velocity = Vector3.ZERO
	await frames(10)
	check(a.position.distance_to(spot)>1. and bodies[0].collision_layer==0,"move clear before grill touches down")
	await frames(10)
	check(bodies[0].collision_layer==1 and waiting.node.position.distance_to(spot)>1. and waiting.heat==4,"ground food clears landing with heat")
	await frames(124)
	waiting.node.position = spot
	a.position = spot
	check(not g.camp.inside_fixture(grill.to_global(Vector3.UP*1.01),0.),"food on top remains accessible")
	await roundtrip()
	check(g.state.has_live_pose and g.state.player_pos.is_equal_approx(spot) and a.position.distance_to(spot)>1.,"safe restore of old player pose")
	check(b.drops.back().node.position.distance_to(spot)>1. and b.drops.back().heat==4,"safe restore of old ground item")


func _effects() -> void:
	g.op.apply("op_heat")
	await frames(9)
	var skin: MeshInstance3D = a.avatar.body
	var vest: MeshInstance3D = a.avatar.wardrobe.find_children("*","MeshInstance3D",true,false)[0]
	var base := skin.material_override
	var original := skin.material_overlay
	var saved := StandardMaterial3D.new()
	saved.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	saved.albedo_color = Color.TRANSPARENT
	skin.material_overlay = saved
	g.life.equip(3)
	g.life.eat()
	await frames(44)
	check(g.food.nauseous() and g.food.haze.visible and a.first_person and skin.material_overlay==saved and vest.material_overlay==null,"first-person nausea without body overlay")
	g.controls.toggle()
	await frames(22)
	check(not a.first_person and skin.material_overlay==g.food.skin_flush and vest.material_overlay==g.food.outfit_flush,"third-person skin and clothing tint")
	check(skin.material_override==base and g.food.skin_flush.get_shader_parameter("strength")>.9 and g.food.skin_flush.get_shader_parameter("skin_atlas") and not g.food.outfit_flush.get_shader_parameter("skin_atlas"),"ink only on skin atlas with original paint intact")
	check(g.food.find_children("*","MeshInstance3D",true,false).is_empty(),"no floating geometry")
	g.menu("pause",5)
	g.choose()
	check(not g.food.haze.visible and skin.material_overlay==g.food.skin_flush and g.food.nauseous(),"disable distortion only")
	g.choose()
	g._close()
	g.controls.toggle()
	await frames(24)
	check(a.first_person and skin.material_overlay==saved and vest.material_overlay==null,"switch back restores previous overlay")
	g.controls.toggle()
	await frames(24)
	var remaining: float = g.food.status.remaining
	await roundtrip()
	check(g.food.nauseous() and is_equal_approx(g.food.status.remaining,remaining) and skin.material_overlay==g.food.skin_flush,"load remaining effect")
	var active: Dictionary = g.food.status.duplicate()
	g.food.restore({})
	check(not g.food.haze.visible and skin.material_overlay==saved and vest.material_overlay==null,"clean save removes previous tint")
	g.food.restore(active)
	check(g.food.haze.visible and skin.material_overlay==g.food.skin_flush,"active save reapplies tint")
	g.fauna.poison = 2.
	g.fauna.poison_beat = .25
	var health: float = g.life.health
	await frames(72)
	check(g.food.poisoned() and g.fauna.poison>0. and g.life.health<=health-4.,"marine and meal clocks coexist")
	await frames(315)
	check(not g.food.poisoned() and not g.food.haze.visible and skin.material_overlay==saved and vest.material_overlay==null,"effects expire")
	g.food.consume(4)
	g.fauna.clear_status()
	check(not g.food.poisoned() and not g.food.haze.visible and skin.material_overlay==saved and vest.material_overlay==null,"cure clears both visuals")
	g.food.consume(4)
	g.op.apply("op_boat")
	check(not g.food.poisoned() and not g.food.haze.visible and skin.material_overlay==saved and vest.material_overlay==null,"preset cleanup")
	skin.material_overlay = original
	g.controls.third = false


func _berries() -> void:
	g.op.apply("op_heat")
	var site = g.life.sites[0]
	a.position = site.base
	var berry: MeshInstance3D = site.fruits[0]
	var home := berry.position
	var dir: Vector3 = home-site.base
	var angle := atan2(dir.x,dir.z)
	for side in [-.01,.01]:
		g.cam.rotation.y = angle+side
		for i in 60:
			g.life._part_branches(site,1./60.)
		check(site.parted and berry.position==home,"fixed branch "+str(side))
	a.position = site.base+Vector3.BACK*1.65
	a.position.y = g.floor_at(a.position)+.02
	a.velocity = Vector3.ZERO
	await frames(16)
	await aim(berry.global_position)
	var n: int = site.fruits.size()
	check(g.focus.current==berry,"exact highlighted fruit")
	# A neighboring cluster is inside shot tolerance, but outside the central ray.
	var neighbor: MeshInstance3D = site.fruits[1]
	var eye: Vector3 = g.cam.global_position
	var look: Vector3 = -g.cam.global_basis.z
	neighbor.global_position = berry.global_position-look*.35+g.cam.global_basis.x*.30
	g.focus.scan()
	var center := berry.global_position
	var at: Vector3 = g._shoot_environment(eye,look,12.,{},true)
	check(at.is_equal_approx(center) and site.fruits.has(neighbor),"shot respects highlighted berry")
	g.focus.use()
	check(at.is_finite() and site.fruits.size()==n-1 and b.overflow==0,"lost fruit never substitutes neighbor")
	await aim(neighbor.global_position)
	var next: MeshInstance3D = g.focus.current
	g.focus.use()
	g.focus.use()
	check(b.overflow==I.BERRY and site.fruits.size()==n-2 and not site.fruits.has(next),"single harvest into extra hand")
	var left: MeshInstance3D = site.fruits[0]
	await aim(left.global_position)
	check(g.focus.current==left and g.focus.use() and site.fruits.has(left),"full hands preserve berry")
	for f in site.fruits.duplicate():
		g.life.knock_fruit(site,f)
	site.cooldown = .01
	await frames(4)
	check(site.available and site.fruits.size()>0,"regrowth restores sockets")
	g.food.consume(4)
	g.die()
	check(not g.food.poisoned() and not g.food.haze.visible,"death clears food status")


func _run() -> void:
	if "--op" not in OS.get_cmdline_user_args():
		quit(2)
		return
	var stage := load("res://assets/岛屿/lagoon_island/main.tscn").instantiate() as Node
	root.add_child(stage)
	stage.set_process_unhandled_input(false)
	g = stage.campaign
	g.test = true
	c = g.camp.cooking
	b = g.bag
	a = g.body
	await frames(15)
	await _fire()
	await _kitchen()
	await _effects()
	await _berries()
	stage.queue_free()
	await frames(14)
	State.Store.delete_save_files(file)
	print("CAMP-HEAT-CHECK ", "FAIL" if bad else "PASS")
	quit(1 if bad else 0)
