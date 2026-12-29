extends Node3D
## Static display pieces and interaction points share the same transform.
const Items := preload("res://scripts/prototype/shore_items.gd")
const I := Items.Id
const Features := preload("island_features.gd")
const Cooking := preload("island_cooking.gd")
var run
var art
var props: Array[Dictionary] = []
var focus := {}
var fixtures: Node3D
var solids: Array[StaticBody3D] = []
var post: Node3D
var board: Node3D
var pole: Node3D
var wall: Node3D
var grill_node: Node3D
var grill_visuals: Node3D
var grill_display := preload("grill_display.gd").new()
var ropes: Array[Node3D] = []
var tickets: Array[Node3D] = []
var order_cards: Array[Dictionary] = []
var cooking := Cooking.new()
var hedge_shader: ShaderMaterial
const CROWN_LAYER := 1 << 9
## Work Order 07 §06: holding E at the fire with one roastable ingredient roasts it (test value).
const HOLD_SECONDS := 1.2
var hold := -1.
var roasting := 0
var roast_slot := -1
var roast_heat := 0
const Heat := preload("island_heat.gd")
var on_crown := false
var stamp := -1


func spot(node: Node3D, key: String, label: String, offset := Vector3.ZERO, reach := 3.55) -> void:
	props.append({"node":node,"key":key,"label":label,"offset":offset,"reach":reach})


func display(parent: Node3D, id: int, pos: Vector3, size: float) -> Node3D:
	var model: Node3D = art.item(parent,id,1.)
	model.scale *= size/Items.model_bounds(model,model).get_longest_axis_size()
	model.position = pos
	return model


func wood(parent: Node3D, p: Vector3, s: Vector3, paint := "8e5133") -> Node3D:
	return art.shape(parent,p,s,paint,1)


func _stand(p: Vector3) -> Node3D:
	var root: Node3D = art.anchor(self,p)
	for i in [-1.,1.]:
		wood(root,Vector3(i*.47,.39,0),Vector3(.08,.86,.095))
	wood(root,Vector3(0,.77,0),Vector3(1.16,.105,.51),"c3854e")
	return root


func setup(host) -> void:
	run = host
	art = run.art
	for batch in run.map.get_node("Island").get_children():
		if batch.name.begins_with("WildHedge_") or batch.name.begins_with("BerryHedge_"):
			if not hedge_shader:
				# Older lagoon.scn batches still reference the general island shader.
				hedge_shader = ShaderMaterial.new()
				hedge_shader.shader = preload("hedge.gdshader")
				hedge_shader.set_shader_parameter("grain",batch.material_override.get_shader_parameter("grain"))
			batch.material_override = hedge_shader
	pole = display(self,I.ROD,Vector3(41.49,1.79,-6.12),1.97)
	pole.rotation.z = -.2
	spot(pole,"pole","拾取木杆",Vector3(0,.55,0))
	art.circle(self,Vector3(41.49,1.88,-6.12),.24,"ffca54")
	spot(run.guide,"guide","兔子教练",Vector3.UP*.91)
	spot(art.anchor(self,run.FIRE+Vector3.UP*.51),"cook","篝火加工",Vector3.ZERO,4.4)
	for i in 4:
		var p: Vector3 = run.SEATS[i]+Vector3.UP*.53
		var radial := Vector3(p.x-run.FIRE.x,0,p.z-run.FIRE.z).normalized()
		var side := radial.cross(Vector3.UP)
		var rest_offset := .94 if i==run.SHOP_SEAT else .57
		spot(art.anchor(self,p+side*rest_offset),"seat"+str(i),"坐下休息",Vector3.ZERO,3.15 if i==run.SHOP_SEAT else 2.4)
		if i==run.SHOP_SEAT:
			_stock_bench(run.SEATS[i],radial,side)
	_stock_crates()
	var pot: Node3D = art.anchor(self,Vector3(39.4,1.69,-6.24))
	art.shape(pot,Vector3(0,.16,0),Vector3(.52,.32,.52),"276e6f",3)
	art.shape(pot,Vector3(0,.34,0),Vector3(.57,.09,.57),"ffc267",3)
	art.shape(pot,Vector3(0,.42,0),Vector3(.13,.11,.13),"593c2d")
	spot(pot,"bait","制作初级饵 · 果实 ×1",Vector3.UP*.28,2.65)
	post = art.anchor(self,run.HUT)
	wood(post,Vector3(0,.52,0),Vector3(.11,1.19,.11))
	wood(post,Vector3(0,.94,0),Vector3(1.07,.38,.095),"b17441")
	art.shape(post,Vector3(0,.97,.067),Vector3(.24,.24,.058),"ffca54",1,.78)
	spot(post,"build","营地地基",Vector3.UP*.9)
	spot(run.key_model,"key","营地钥匙",Vector3.ZERO,3.23)
	spot(run.token,"proof","首胜印记")
	_gate_posts()
	_furnish()
	cooking.setup(run, self)
	# Only accept downward contacts on canopy surfaces so undergrowth stays walkable.
	var surfaces := StaticBody3D.new()
	surfaces.collision_layer = CROWN_LAYER
	add_child(surfaces)
	for collider in run.map.get_node("Island/Habitat").get_children():
		if collider is CollisionShape3D and collider.shape is CylinderShape3D and is_equal_approx(collider.shape.height,.23):
			collider.reparent(surfaces)
	_steps()
	# Preserve the interaction anchor and the island's light, but use the
	# shore hearth's visible stone ring, split logs, embers and flame meshes.
	var hearth := preload("res://assets/营地/campfire.tscn").instantiate() as Node3D
	add_child(hearth)
	hearth.position = run.FIRE
	hearth.scale = Vector3.ONE*1.48
	hearth.get_node("Firelight").hide()
	for part in run.map.get_node("Island").get_children():
		if part.name.begins_with("P_Campfire") and part.position.distance_to(run.FIRE)<1.7:
			part.hide()
	for entry in props:
		if entry.key=="cook":
			entry.visual = hearth.get_node("EmberBed")
		elif entry.key.begins_with("seat"):
			var at: Vector3 = entry.node.global_position
			for part in run.map.get_node("Island").get_children():
				if part is MeshInstance3D and part.name.begins_with("P_Bench") and part.position.distance_to(at)<1.7:
					entry.visual = part
					break
	refresh()


func _stock_bench(center: Vector3, outward: Vector3, side: Vector3) -> void:
	# The three display models stand along local +Y. Lean towards the rounded log.
	var lean := Basis(side,Vector3.UP,-outward).rotated(side,-.50)
	for i in 3:
		var offer: Dictionary = run.Camp.SHOP_CATALOG[i]
		var foot := center+side*((i-1)*.56)-outward*.45
		foot.y = run.floor_at(foot)
		var model := display(self,offer.item_id,foot,.86)
		var bounds := Items.model_bounds(model,model)
		model.basis = lean.scaled(model.scale)
		model.position -= model.basis*(bounds.get_center()-Vector3.UP*bounds.size.y*.5)
		spot(model,"buy"+str(i),"%s · %d 点"%[offer.label,offer.price],bounds.get_center(),3.15)


func _place_crate(id: String, at: Vector3, yaw: float, stacked := false) -> Vector3:
	# The island bake stores each crate's surface and collision as siblings.
	var island: Node3D = run.map.get_node("Island")
	var crate := island.get_node("P_Crate_i"+id) as MeshInstance3D
	if not stacked:
		at.y = run.floor_at(at)-.055
	crate.rotation.y = yaw
	crate.position = at
	var solid := island.get_node(str(crate.name)+"_Body") as StaticBody3D
	solid.transform = crate.transform
	return at+Vector3.UP*crate.get_aabb().end.y*crate.scale.y


func _stock_crates() -> void:
	# Keep the low end by the beach and the handlebar against the tall end.
	var base := Vector3(43.5,1.8,-2.26)
	var yaw := -1.12
	var frame := Basis(Vector3.UP,yaw)
	var lid := _place_crate("",base,yaw)
	_place_crate("_004",lid+frame*Vector3(-.095,0,-.035),yaw+.075,true)
	_place_crate("_001",base+frame*Vector3(.09,0,.94),yaw+.07)
	_place_crate("_002",base+frame*Vector3(.91,0,.49),yaw-.21)
	var bike: Node3D = run.vehicles.model(self)
	var foot := base+frame*Vector3(-.97,0,.34)
	var front: float = run.floor_at(foot-frame.z*.52)
	var rear: float = run.floor_at(foot+frame.z*.52)
	foot.y = (front+rear)*.5
	bike.position = foot
	bike.basis = frame*Basis(Vector3.RIGHT,atan2(front-rear,1.04))*Basis(Vector3.FORWARD,.204)
	spot(bike,"scooter","小电驴 · 20 点",Vector3(0,.58,-.21),3.15)


# Both garlands are baked into the same Rigging mesh. Only the uprights are solid.
func _gate_posts() -> void:
	var rig := run.map.get_node("Island/Rigging") as MeshInstance3D
	var vertices := rig.mesh.get_faces()
	for base in [Vector3(27.,0.,-11.35),Vector3(35.,0.,-11.6),Vector3(49.,0.,5.95),Vector3(53.,0.,8.1)]:
		var points := PackedVector3Array()
		for v in vertices:
			if (v-base).slide(Vector3.UP).length()<=.106:
				points.append(v-base)
		if points.is_empty():
			continue
		var hull := ConvexPolygonShape3D.new()
		hull.points = points
		var shape := CollisionShape3D.new()
		shape.shape = hull
		var upright := StaticBody3D.new()
		upright.name = "GatePost%d"%int(base.x)
		upright.add_child(shape)
		add_child(upright)
		upright.global_transform = rig.global_transform.translated_local(base)


# Created once with the furniture. Only the physical surfaces block walking
# and sight. Food, paper and the line stay outside the physics hierarchy.
func _solid(parent: Node3D, title: String, center: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.name = title
	body.collision_layer = 0
	body.collision_mask = 0
	var shape := BoxShape3D.new()
	shape.size = size
	var part := CollisionShape3D.new()
	part.shape = shape
	body.add_child(part)
	parent.add_child(body)
	body.position = center
	solids.append(body)


# Positions are in world space. During the final descent test the footprint
# independently of altitude. A loaded item resting on top is already safe.
func inside_fixture(point: Vector3, radius: float, descending := false) -> bool:
	for solid in solids:
		var local := solid.to_local(point)
		var half: Vector3 = solid.get_child(0).shape.size*.5
		if not descending and (local.y>=half.y-.01 or local.y< -half.y-.35):
			continue
		var margin := radius/solid.global_basis.x.length()
		if absf(local.x)<half.x+margin and absf(local.z)<half.z+margin:
			return true
	return false


func _furnish() -> void:
	var home: Node3D = run.lodge
	home.rotation.y = -2.53
	home.scale = Vector3.ONE*1.38
	home.get_node("Sign").hide()
	fixtures = art.anchor(home,Vector3.ZERO)
	var grill := _stand(Vector3.ZERO)
	grill.reparent(fixtures,false)
	grill.position = Vector3(-2.46,.05,-.68)
	grill_node = grill
	_solid(grill,"GrillBody",Vector3(0,.484,0),Vector3(1.24,1.,.65))
	var tray := wood(grill,Vector3(0,.86,0),Vector3(1.24,.15,.63),"334349")
	for j in 10:
		wood(grill,Vector3(-.52+j*.115,.955,0),Vector3(.046,.065,.65),"596367")
	grill_visuals = art.anchor(grill, Vector3(0.0, 0.99, 0.0))
	grill_visuals.add_child(grill_display)
	grill_display.setup(cooking,art)
	for side in [-1.,1.]:
		wood(grill,Vector3(side*.72,1.,.31),Vector3(.07,2.14,.07))
		_solid(grill,"LeftPost" if side<0 else "RightPost",Vector3(side*.72,1.,.31),Vector3(.07,2.14,.07))
	for i in 9:
		var x := (i-4)*.16
		var y := 1.83+.21*x*x
		wood(grill,Vector3(x,y,.31),Vector3(.17,.02,.024),"f3bd76").rotation.z = x*.42
	order_cards.clear()
	for slot_idx in 2:
		var tx := -0.34 if slot_idx == 0 else 0.34
		var ty := 1.83 + 0.21 * tx * tx
		var card_root: Node3D = art.anchor(grill, Vector3(tx, ty - 0.21, 0.292))
		card_root.rotation.z = 0.04 if slot_idx == 0 else -0.04
		var paper := wood(card_root, Vector3.ZERO, Vector3(0.46, 0.34, 0.016), "f7deac")
		var badge := wood(card_root, Vector3(0.0, 0.148, 0.01), Vector3(0.40, 0.034, 0.012), "d55d3c")
		wood(grill, Vector3(tx, ty - 0.02, 0.27), Vector3(0.052, 0.135, 0.062), "d55d3c")
		var lbl := Label3D.new()
		lbl.position = Vector3(0.0, -0.015, 0.018)
		lbl.pixel_size = 0.00175
		lbl.font_size = 22
		lbl.outline_size = 5
		lbl.line_spacing = -2.0
		lbl.modulate = Color("1f2c2e")
		lbl.outline_modulate = Color("fff6df")
		lbl.no_depth_test = false
		lbl.double_sided = false
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		card_root.add_child(lbl)
		var back := lbl.duplicate() as Label3D
		back.rotation.y = PI
		back.position.z = -lbl.position.z
		card_root.add_child(back)
		var stripe := badge.duplicate() as MeshInstance3D
		stripe.position.z = -badge.position.z
		card_root.add_child(stripe)
		tickets.append(card_root)
		order_cards.append({"root": card_root, "paper": paper, "badge": badge, "label": lbl, "back": back, "stripe": stripe})
		spot(card_root, "order%d" % slot_idx, "烤架订单", Vector3.ZERO, 3.85)
	spot(grill,"mixed","烤架 · 外卖订单",Vector3.UP*1.02)
	props.back().visual = tray
	for side in [-1.,1.]:
		for h in [.46,1.14,1.78]:
			wood(home,Vector3(side*1.29,h,.62),Vector3(.32,.061,.78))
			for j in 3:
				art.shape(home,Vector3(side*1.26,h+.16,.37+j*.25),Vector3(.161,.26,.14),["22666b","c97134","debb76"][j],3)
	wood(home,Vector3(-.69,.42,.74),Vector3(.79,.82,.54),"87553e")
	wood(home,Vector3(-.69,.86,.74),Vector3(.93,.09,.65),"d29359")
	wood(home,Vector3(-.19,1.45,1.08),Vector3(1.4,.88,.052),"6a3924")
	var board_front := 1.037-.046*.5
	for i in 5:
		wood(home,Vector3(-.19,1.13+i*.16,1.037),Vector3(1.31,.148,.046),"906541" if i%2 else "996a44")
	# Keep the entire rotated display in front of the slats, including its back faces.
	wall = display(home,I.PISTOL,Vector3.ZERO,.71)
	wall.rotation.y = PI*.5
	var bounds := Items.model_bounds(wall,home)
	wall.position = Vector3(-.19,1.45,board_front-.027)-Vector3(bounds.get_center().x,bounds.get_center().y,bounds.end.z)
	spot(wall,"buy3","营地赠礼 · 免费",Items.model_bounds(wall,wall).get_center(),3.51)
	wood(home,Vector3(.015,.113,-.29),Vector3(1.66,.027,1.22),"256563")
	for i in [-1.,1.]:
		wood(home,Vector3(0,.137,-.29+i*.5),Vector3(1.65,.018,.046),"e5b164")
		art.shape(home,Vector3(i*.96,1.92,-.85),Vector3(.18,.28,.18),"fff7c1",3)
	var lamp := OmniLight3D.new()
	lamp.light_color=Color("ffcf93")
	lamp.light_energy=2.46
	lamp.omni_range=4.2
	home.add_child(lamp)
	lamp.position=Vector3(0,1.97,-.48)
	run.bear.reparent(home,false)
	run.bear.position = Vector3(.68,.1,.43)
	run.bear.scale = Vector3.ONE*.68
	run.bear.rotation.y = .45
	spot(run.bear,"smith","熊铁匠",Vector3.UP*1.22,2.81)
	var gear := display(fixtures,I.ROD,Vector3(1.67,.08,-1.28),1.95)
	gear.rotation.z = -.22
	spot(gear,"buy4","正式竿 · 20 点",Vector3.UP*.82)
	board = preload("res://assets/冲浪板/surfboard.tscn").instantiate()
	fixtures.add_child(board)
	board.position = Vector3(2.41,1.05,-1.05)
	board.rotation.x = 1.32
	spot(board,"buy5","冲浪板 · 30 点")
	var stall := _stand(Vector3.ZERO)
	stall.reparent(fixtures,false)
	stall.position = Vector3(-1.46,.03,-2.11)
	_solid(stall,"SealStall",Vector3(0,.42,0),Vector3(1.16,.90,.51))
	wood(stall,Vector3(0,.84,0),Vector3(.91,.066,.44),"225c62")
	var seal := display(stall,I.TIDE_SEAL,Vector3(0,1.17,0),.58)
	seal.rotation.x = -1.17
	spot(seal,"seal","潮汐之印 · 20 点",Vector3.ZERO,3.15)


func _steps() -> void:
	# Shelf fungi provide a climb up the first branch without filling the trunk corridor.
	var hull := ConvexPolygonShape3D.new()
	for i in 6:
		var a := i*1.1
		var point := Vector3(28.3,3.81+1.04*i,-28.7)+Vector3(cos(a),0,sin(a))*1.34
		if i==4:
			# Clear the lower crown (8.22 m) so the cap actually supports the player.
			point.y += .23
		elif i==5:
			point = Vector3(23.52,10.74,-27.32)
		var shelf := StaticBody3D.new()
		shelf.name = "Mushroom%d" % (i+1)
		shelf.collision_layer = 1
		add_child(shelf)
		shelf.position = point
		var trunk := Vector3(28.3,point.y-.68,-28.7) if i<5 else Vector3(21.37,9.37,-28.91)
		var branch := point-Vector3.UP*.21-trunk
		var stem: Node3D = art.shape(self,trunk+branch*.5,Vector3(.31,branch.length()+.12,.31),"784428",3)
		stem.quaternion = Quaternion(Vector3.UP,branch.normalized())
		# One convex cap follows the three visible lobes, including the underside.
		# The freckles are decorative. Only tree crowns use the one-way landing ray.
		var layers := [
			art.shape(shelf,Vector3.DOWN*.06,Vector3(1.72,.31,1.72),"e4a555"),
			art.shape(shelf,Vector3.DOWN*.137,Vector3(1.58,.22,1.58),"ffe6b1"),
			art.shape(shelf,Vector3.UP*.034,Vector3(1.39,.14,1.39),"af6032"),
		]
		if i==0:
			var points := PackedVector3Array()
			for layer: MeshInstance3D in layers:
				points.append_array(layer.transform * layer.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX])
			hull.points = points
		var shape := CollisionShape3D.new()
		shape.shape = hull
		shelf.add_child(shape)
		for j in 7:
			art.shape(shelf,Vector3(cos(j*2.4)*.51,.089,sin(j*2.4)*.49),Vector3(.16,.034,.126),"f8c780")


func land_on_crown(body: CharacterBody3D, previous_y: float) -> void:
	on_crown = false
	if body.is_on_floor() or body.velocity.y>0. or body.position.y<2.:
		return
	var p := body.position
	var query := PhysicsRayQueryParameters3D.create(Vector3(p.x,previous_y+.061,p.z),p-Vector3.UP*.048,CROWN_LAYER)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit and hit.normal.y>.8:
		body.position.y = hit.position.y
		body.velocity.y = 0.
		on_crown = true


func refresh() -> void:
	fixtures.visible = run.state.level()==1
	for solid in solids:
		solid.collision_layer = 1 if fixtures.visible else 0
	post.visible = not fixtures.visible and run.cut<0.
	pole.visible = not run.data.pole
	wall.visible = not run.data.sidearm
	for entry in props:
		if entry.key=="scooter":
			entry.label = "小电驴 · 已装备 · R 骑行" if run.state.scooter_owned else "小电驴 · 20 点"
		if entry.key.begins_with("buy") and entry.key!="buy3":
			var i := int(entry.key.right(1))
			entry.node.visible = i<3 or not run.state.owned(i)
	if fixtures.visible and Features.COOKING_V2:
		cooking.ensure_orders(false)
	refresh_cooking_visuals()


func grill_world_pos() -> Vector3:
	return grill_node.global_position if is_instance_valid(grill_node) else run.HUT


func refresh_cooking_visuals() -> void:
	if not is_instance_valid(grill_visuals):
		return
	for child in grill_visuals.get_children():
		if child!=grill_display:
			child.queue_free()
	if fixtures.visible and Features.COOKING_V2:
		for i in run.bag.claw_rack.size():
			var hook: Node3D = art.item(grill_visuals,Items.Id.TIDE_CLAW,.31)
			hook.position = Vector3(-.41+.4*i,-.28,-.38)
			hook.rotation.z = -.25
		for i in order_cards.size():
			var card: Dictionary = order_cards[i]
			var order: Dictionary = cooking.order_at(i)
			var card_root: Node3D = card.root
			card_root.visible = true
			if order.is_empty():
				card.badge.scale.y = .032
				card.stripe.scale.y = .032
				show_refill(i)
			if not order.is_empty():
				var sel := int(order.uid) == cooking.selected_uid
				var lbl: Label3D = card.label
				var meal_name: String = ("旧单 · " if cooking.legacy(order) else "")+run.bag.label(int(order.meal_id))
				lbl.text = "%s%s\n%s\n交单 %d点" % ["★ " if sel else "", meal_name, Cooking.format_need(order.need, true), int(order.order_price)]
				var badge: MeshInstance3D = card.badge
				badge.scale.y = 0.052 if sel else 0.032
				card.back.text = lbl.text
				card.stripe.scale.y = badge.scale.y
		grill_display.refresh()
	else:
		for card: Dictionary in order_cards:
			(card.root as Node3D).visible = fixtures.visible
	if run != null and run.focus != null and is_instance_valid(grill_node):
		run.focus.invalidate(grill_node)


func show_refill(i: int) -> void:
	if i>=order_cards.size():
		return
	var card := order_cards[i]
	card.label.text = "补单中\n%d 秒\n即将挂单"%ceili(cooking.refill_timers[i])
	card.back.text = card.label.text


func _still_roasting(aimed: Dictionary) -> bool:
	if aimed.get("key")!="cook" or run.busy() or run.data.key==run.State.Key.HELD or not _pressing():
		return false
	var bag = run.bag
	if bag.held()!=roasting or bag._held_slot()!=roast_slot or bag.held_heat()!=roast_heat:
		return false
	return run.in_sight(aimed.node.global_position,aimed.reach,.7)


func scan(dt: float) -> void:
	var aimed: Dictionary = focus
	focus = {}
	cooking.tick(dt)
	if fixtures.visible:
		grill_display.animate()
		if is_instance_valid(grill_node) and run.body.position.distance_squared_to(grill_node.global_position) < 32.0 * 32.0:
			for ticket in tickets:
				ticket.rotation.x = .074*sin(3.*run.elapsed+ticket.position.x*3.8)
	if hedge_shader:
		hedge_shader.set_shader_parameter("walker_center",run.body.position+Vector3.UP*.74)
	if hold>=0.:
		if not _still_roasting(aimed):
			hold = -1.
			roasting = 0
		else:
			hold += dt
			if hold>=HOLD_SECONDS:
				var cooked: int = Items.ROAST.get(roasting,roasting)
				hold = -1.
				roasting = 0
				run.bag.swap_held(cooked,roast_heat+1)
				run.notice(Heat.LABEL[roast_heat+1]+" · "+run.bag.label(cooked))
				run.tone(760)


func use() -> void:
	var key: String = focus.key
	var held: int = run.bag.held()
	if key=="cook" and Features.COOKING_V2 and run.data.key!=run.State.Key.HELD:
		if roastable():
			hold = 0.
			roasting = held
			roast_slot = run.bag._held_slot()
			roast_heat = run.bag.held_heat()
		elif Items.is_cooked(held):
			run.notice("已经烤焦了 · 再烤不会改变火候")
		elif Items.is_feast(held):
			run.notice("大餐已装盘 · 左键吃或交给兔子教练")
		else:
			run.notice("手持生食材（果实/生肉/虾蟹/鱼）长按 E 单烤")
		return
	if key=="mixed" and Features.COOKING_V2:
		cooking.interact_grill(focus.get("piece",-1),focus.get("revision",-1),focus.get("slot",-1))
		return
	if key.begins_with("order") and Features.COOKING_V2:
		var slot := int(key.right(1))
		if focus.get("uid",0)==cooking.order_at(slot).get("uid",0):
			cooking.interact_ticket(slot)
		return
	if key=="pole":
		if run.bag.receive(I.ROD):
			run.data.pole = true
			run.notice("木杆 · 已入栏")
	elif key=="guide":
		run.open_guide()
	elif key in ["cook","build"] and run.data.key==run.State.Key.HELD:
		run._upgrade()
	elif key=="build":
		run.notice("山顶钥匙能唤来小屋")
	elif key=="cook" or key=="mixed":
		run.bag.cook(key=="mixed")
	elif key=="seal":
		if run.data.points<20:
			run.notice("还差 %d 点"%(20-run.data.points))
		elif not run.bag.bait.add(I.TIDE_SEAL):
			run.notice("先腾出一个饵格")
		else:
			run.data.points -= 20
			run.bag.bait.active = run.bag.bait.items.find(I.TIDE_SEAL)
			run.bag.sync()
			run.notice("潮汐之印 · 已装饵")
	elif key=="bait":
		if Items.ingredient_category(held) == &"fruit" and run.bag.bait.add(I.BAIT_BEGINNER):
			run.bag.take()
			run.bag.bait.active = run.bag.bait.items.find(I.BAIT_BEGINNER)
			run.bag.sync()
			run.notice("初级鱼饵 · 已装饵")
		else:
			run.notice("需要一份生果实与一个空饵格")
	elif key.begins_with("seat"):
		run.angling.reset()
		run.sidearm.set_ads(false)
		run.rest = int(key.right(1))
		run.body.velocity = Vector3.ZERO
		run.cam.position = run.controls.eye()
		run.cam.look_at(run.FIRE+Vector3.UP*.63)
	elif key=="scooter":
		run.vehicles.toggle(true)
		refresh()
		return
	elif key.begins_with("buy"):
		var idx := int(key.right(1))
		run.notice(run.state.buy(idx,run.bag))
		if idx==5 and run.data.board:
			run.notice("已装备冲浪板 · 走进浅海按 R")
			run.vehicles.remind = true
		refresh()
		run.tone(772)
		return
	elif key=="key":
		run.data.key = run.State.Key.HELD
		run.key_model.hide()
		run.notice("营地钥匙 · 已收入行囊")
	elif key=="proof":
		run._receipt()
		run.notice("熊铁匠已开工" if run.state.level() else "首胜已记录 · 升营后开放铁匠")
	elif key=="smith":
		if run.state.crab_services():
			if not run.data.sidearm:
				run.notice("先领取小屋里的免费手枪。")
			elif run.duel.kind>=0 or run.ride or run.sidearm.reloading:
				run.notice("请在脱战、下船并完成换弹后再改装。")
			else:
				run.menu("smith")
		else:
			run.notice("等钳将军的潮印到了再来吧。")
	run.state.commit()
	refresh()
	run.tone(772)


func cooking_v2() -> bool:
	return Features.COOKING_V2


func roastable() -> bool:
	var held: int = run.bag.held()
	return Features.COOKING_V2 and (Items.is_roastable(held) or (Items.is_cooked(held) and run.bag.held_heat()<Heat.LAST))


func roast_prompt() -> String:
	if Items.is_cooked(run.bag.held()):
		var grade: int = run.bag.held_heat()
		if grade==Heat.LAST:
			return "烤焦了 · 已到最高火候"
		return "按住续烤 · "+Heat.SHORT[grade]+" → "+Heat.SHORT[grade+1]
	return "按住烤熟" if roastable() else "篝火单烤"


func _pressing() -> bool:
	return Input.is_physical_key_pressed(KEY_E) or Input.is_joy_button_pressed(run.controls.pad_id, JOY_BUTTON_A)
