extends RefCounted
## One local, non-replicated selection for the prompt, outline and use action.
var run
var outline := preload("res://scripts/prototype/focus_rim.gd").material()
var saved := {}
var current: Node3D
var winner := {}
var best := INF
var _mesh_cache := {}
var _prune_counter := 0

func clear() -> void:
	for part in saved:
		if is_instance_valid(part) and part.material_overlay==outline:
			part.material_overlay = saved[part]
	saved.clear()
	current = null
	winner = {}

func invalidate(root: Node3D) -> void:
	if root != null:
		_mesh_cache.erase(root.get_instance_id())

func _meshes(root: Node3D) -> Array:
	var id := root.get_instance_id()
	if _mesh_cache.has(id):
		var cached: Array = _mesh_cache[id]
		var valid := true
		for part in cached:
			if not is_instance_valid(part):
				valid = false
				break
		if valid:
			return cached
	var parts := root.find_children("*","MeshInstance3D",true,false)
	if root is MeshInstance3D:
		parts.append(root)
	_mesh_cache[id] = parts
	return parts

func _prune_cache() -> void:
	_prune_counter += 1
	if _prune_counter < 180 and _mesh_cache.size() <= 160:
		return
	_prune_counter = 0
	var stale: Array = []
	for id: int in _mesh_cache:
		if not is_instance_id_valid(id):
			stale.append(id)
	for id in stale:
		_mesh_cache.erase(id)

func offer(node: Node3D, at: Vector3, reach: float, radius: float, kind: String, data, label: String) -> void:
	if run.vehicles.mounted:
		if kind!="camp" and (run.vehicles.boosting or kind not in ["drop","animal","fish","fruit"]):
			return
		if kind=="camp" and data.key not in ["cook","mixed","order0","order1"]:
			return
	if not node.is_visible_in_tree() or node.is_queued_for_deletion():
		return
	if not run.controls.reachable(at,reach):
		return
	var eye: Vector3 = run.cam.position
	var dir: Vector3 = -run.cam.basis.z
	var delta := at-eye
	if delta.dot(dir)<.01:
		return
	var offset := delta.cross(dir).length()
	if offset>radius:
		return
	var wall: Dictionary = run.ray(eye,at)
	if wall and wall.position.distance_squared_to(at)>.32*.32:
		return
	var d_len := delta.length()
	var score := 10.+offset/d_len+.002*d_len
	for part: MeshInstance3D in _meshes(node):
		if not part.is_visible_in_tree() or not part.mesh or part.mesh is TorusMesh:
			continue
		var local := part.global_transform.affine_inverse()
		var hit = part.get_aabb().intersects_ray(local*eye,local.basis*dir)
		if hit!=null:
			score = minf(score,eye.distance_to(part.to_global(hit)))
	if kind=="camp" and data.has("piece") and score>=10.:
		return
	if current==node:
		score -= .002
	if score<best:
		best = score
		winner = {"kind":kind,"node":node,"data":data,"label":label,"point":at,"reach":reach,"radius":radius}

func scan() -> void:
	_prune_cache()
	best = INF
	winner = {}
	var ang = run.angling
	var bag = run.bag
	if run.busy() or run.map.voyage.book.visible or run.duel.kind>=0 or run.skiff.mode==2 or ang.phase or bag.throwing>=0.:
		clear()
		run.camp.focus = {}
		return
	for drop in bag.drops:
		if not drop.air:
			offer(drop.node,drop.node.position+Vector3.UP*.15,3.05,.59,"drop",drop,"拾取"+(bag.Heat.label(drop.item,drop.heat) if drop.heat else bag.label(drop.item)))
	for f in ang.creatures:
		if f.hp<=0 and not f.get("falling",false):
			offer(f.node,f.node.position+Vector3.UP*.2,3.05,.55,"fish",f,"拾取"+bag.label(f.item))
	if not run.skiff.mode:
		for m in run.fauna.marine:
			if m.sleep<=0.:
				offer(m.node,m.node.position+Vector3.UP*.13,2.84,.49,"animal",m,"拾取"+bag.label(m.id))
		for site in run.fauna._sites:
			if site.token and is_instance_valid(site.loot_visual):
				offer(site.loot_visual,site.root.position+Vector3.UP*.2,2.8,.52,"animal",{"site":site,"id":site.loot[0]},"拾取"+bag.label(site.loot[0]))
		for entry in run.camp.props:
			var label: String = entry.label
			var radius: float = .71 if entry.key=="guide" else (.42 if entry.key.begins_with("order") else .58)
			if run.data.key==run.State.Key.HELD and entry.key in ["build","cook"]:
				label = "使用营地钥匙"
			elif entry.key=="cook":
				if run.camp.cooking_v2():
					label = run.camp.roast_prompt()
			elif entry.key=="mixed" and run.camp.cooking_v2():
				var cook = run.camp.cooking
				var grill = run.camp.grill_display
				entry = entry.duplicate()
				entry.revision = cook.stage_revision
				entry.slot = grill.aim_slot(run.cam)
				label = cook.grill_prompt()
				radius = .72
				for i in grill.pieces.size():
					var item: Node3D = grill.pieces[i]
					var pick: Dictionary = entry.duplicate()
					pick.piece = i
					var hint: String = "取回 · "+cook.Heat.label(cook.staged_items[i],cook.stage_heat(i))
					if cook.is_cooking():
						hint += "（熄火 · %.1f 秒）"%cook.cook_remaining()
					offer(item,item.global_position+Vector3.UP*.08,entry.reach,.31,"camp",pick,hint)
			elif entry.key.begins_with("order") and run.camp.cooking_v2():
				entry = entry.duplicate()
				entry.uid = run.camp.cooking.order_at(int(entry.key.right(1))).get("uid",0)
				label = run.camp.cooking.ticket_prompt(int(entry.key.right(1)))
			offer(entry.get("visual",entry.node),entry.node.to_global(entry.offset),entry.reach,radius,"camp",entry,label)
		for group: Array in [run.life.sites, run.life.finds]:
			for fruit in group:
				if not fruit.available or fruit.fruits.is_empty() or absf(fruit.base.y-run.body.position.y)>1.44:
					continue
				var reach: float = 2.1 if fruit.loose or fruit.special else run.life.REACH
				if (fruit.base-run.body.position).slide(Vector3.UP).length_squared()>reach*reach:
					continue
				for mesh in fruit.fruits:
					offer(mesh,mesh.global_position,4.6,.6,"fruit",fruit,"采集"+bag.label(fruit.item))
		var trip = run.map.voyage
		if not trip.book.owned[0]:
			offer(trip.chest,trip.chest.position,2.51,.82,"chest",null,"打开宝箱")
		if run.lore != null:
			for l_entry: Dictionary in run.lore.prop_entries():
				if not bool(l_entry.available):
					continue
				offer(l_entry.node, run.lore.entry_point(l_entry), float(l_entry.reach), 0.62, "lore", l_entry, run.lore.prompt_for(l_entry))
		if not run.skiff.boat.sunk and run.skiff.is_near_boat_hull(run.body.position):
			if not run.data.boat:
				offer(run.skiff.boat,run.skiff.boat.position,6.2,3.2,"boat",null,"未解锁木舟")
			elif run.skiff.is_water_climb(run.body.position):
				offer(run.skiff.boat,run.skiff.boat.position,6.2,3.2,"boat",null,"爬回木舟")
			else:
				offer(run.skiff.boat,run.skiff.boat.position,6.2,3.2,"boat",null,"登上木舟")
	# The campfire reads this every physics frame to keep or cancel a long press, so it follows the current winner.
	run.camp.focus = winner.data if winner.get("kind")=="camp" else {}
	if winner.get("node")==current and is_instance_valid(current):
		return
	var chosen := winner
	clear()
	winner = chosen
	if winner:
		current = winner.node
		for part: MeshInstance3D in _meshes(current):
			if part.mesh and not part.mesh is TorusMesh and part.is_visible_in_tree():
				saved[part] = part.material_overlay
				part.material_overlay = outline

func use() -> bool:
	if winner.is_empty():
		return false
	var choice := winner
	var obj = choice.data
	clear()
	if choice.kind in ["chest", "boat"]:
		return false
	if not is_instance_valid(choice.node) or not choice.node.is_visible_in_tree() or choice.node.is_queued_for_deletion():
		return true
	if choice.kind=="fruit":
		var dist: Vector3 = obj.base-run.body.position
		var reach: float = 2.1 if obj.loose or obj.special else run.life.REACH
		if absf(dist.y)>1.44 or dist.slide(Vector3.UP).length_squared()>reach*reach:
			return true
		choice.point = choice.node.global_position
	if not run.in_sight(choice.point,choice.reach,choice.radius):
		return true
	match choice.kind:
		"drop":
			if run.bag.drops.has(obj) and not obj.air:
				run.bag.pick(obj)
		"fish":
			if run.angling.creatures.has(obj):
				run.angling.selected = obj
				run.angling.pickup()
		"animal":
			run.fauna.selected = obj
			run.fauna.take()
		"camp":
			run.camp.focus = obj
			run.camp.use()
		"fruit":
			if obj.available and obj.fruits.has(choice.node):
				run.life.collect(obj,choice.node)
		"lore":
			if run.lore != null:
				run.lore.collect(str(obj.id))
		"chest","boat":
			return false
	return true
