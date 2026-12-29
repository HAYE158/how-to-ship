extends Node3D
## One ledger across the HUD, rotating preview, live catches, throw arcs and turn-ins.
signal settled(item: int, value: int)
const Items := preload("res://scripts/prototype/shore_items.gd")
const Canoe := preload("res://scripts/vehicles/canoe.gd")
const I := Items.Id
const Bait := preload("res://scripts/prototype/shore_bait.gd")
const Bar := preload("res://scripts/prototype/shore_hotbar.gd")
const CrabAppearance := preload("res://assets/营地/roasting_crab.gd")
const Cooking := preload("island_cooking.gd")
const Pistol := preload("island_pistol.gd")
const PRICE := {
	I.SCALLOP_SHELL:2,I.JELLYFISH:4,I.FOX_MEAT:8,I.RACCOON_MEAT:8,I.CRAB:6,I.LOBSTER:6,I.SEA_BOX:10,I.LAND_BOX:12,I.RABBIT:8,I.SQUIRREL:8,I.BADGER_MEAT:8,
	I.BERRY:1,I.COCONUT:3,I.TREE_FRUIT:2,I.FISH_DEEP_GRAY:10,I.FISH_DEEP_CYAN:14,I.FISH_DEEP_VIOLET:18,I.FISH_DEEP_GOLD:24,I.MOONFIN:16,I.FISH_SILVER:9,I.FISH_BLUE:12,I.FISH_RED:17,I.FISH_GOLD:23,
	I.GOOD_CRAB:10,I.ORDINARY_CRAB:6,I.ROAST_BERRY:3,I.ROAST_COCONUT:5,I.ROAST_TREE_FRUIT:4,
	I.ROAST_RABBIT:11,I.ROAST_SQUIRREL:11,I.ROAST_FOX_MEAT:11,I.ROAST_BADGER_MEAT:12,I.ROAST_LOBSTER:10,I.ROAST_FISH:14,I.ROAST_MOONFIN:16,
}
const LAND := [I.FOX_MEAT,I.RABBIT,I.SQUIRREL,I.BADGER_MEAT]
var run
var life
var slots: Array[int]
var bait := Bait.new()
var bait_food := {}
var panel := preload("res://scripts/prototype/shore_player_panel.gd").new()
var drops: Array[Dictionary] = []
var preview: Array[Node3D] = []
var throwing := -1.
var saved_id := -1
var selected_id := -1
var _shown_fitting := ""
var overflow := 0
# Slots 0..3 plus the extra hand at -1. String keys round-trip through JSON.
var meal_needs := {}
const Heat := preload("island_heat.gd")
var heat := {}
var selected_heat := -1
# Serial 0 means no weapon. Ground drops and the grill own their serials exclusively.
var claw_serial := 0
var saved_claw_slot := -1
var claws := {}
var claw_rack: Array[int] = []
var avatar: Player
var baked := {}
var recent := ""
var _last_slots := PackedInt32Array([0, 0, 0, 0])
var last_mode := 0
var previous_slot := -1


func setup(host, layer: CanvasLayer) -> void:
	run = host
	life = host.life
	life.journey = host
	avatar = host.body
	slots = life.slots
	panel._quickbar.allow_food = true
	panel._bait_bar.allow_food = true
	layer.add_child(panel)
	run.vehicles.build_slots(panel._quickbar.get_parent())
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel._avatar.wear_outfit(preload("res://assets/角色/rain_vest.tscn"))
	panel._avatar.equip(DockhandAvatar.EquipmentSlot.HEAD,preload("res://assets/角色/dock_cap.tscn"))
	panel._quickbar.slot_chosen.connect(select_slot)
	panel.closed.connect(toggle)
	panel.bait_chosen.connect(_choose_bait)
	panel.bait_moved.connect(_swap)
	for i in 14:
		var dot: Node3D = run.art.shape(self,Vector3.ZERO,Vector3.ONE*.038,"fff7c1")
		dot.hide()
		preview.append(dot)
	reload_from_state(false)


func reload_from_state(should_commit := false) -> void:
	for drop in drops.duplicate():
		if is_instance_valid(drop.node):
			drop.node.queue_free()
	drops.clear()
	throwing = -1.0
	overflow = 0
	previous_slot = -1
	selected_id = -1
	meal_needs.clear()
	heat.clear()
	claw_serial = 0
	saved_claw_slot = -1
	claws.clear()
	claw_rack.clear()
	slots.fill(0)
	bait.items.fill(0)
	bait.counts.fill(0)
	bait.active = -1
	bait_food.clear()
	var inv: Dictionary = run.state.inventory
	run.sidearm.set_fitting("charm" if run.data.charm else inv.get("pistol_mod","plain"))
	run.sidearm.mag = int(inv.get("pistol_mag",run.sidearm.config.mag_size))
	if inv.has("slots"):
		slots.assign(inv.slots.map(func(id): return int(id)))
		bait.items = PackedInt32Array(inv.bait)
		bait.counts = PackedInt32Array(inv.counts)
		bait.active = int(inv.active)
		bait_food = inv.get("bait_food",{}).duplicate(true)
		overflow = int(inv.get("overflow", 0))
		claw_serial = int(inv.get("claw_serial",0))
		for key in inv.get("claws",{}):
			claws[key] = int(inv.claws[key])
		var equipped := int(inv.get("held_claw",0))
		if equipped>0 and claws.values().has(equipped):
			saved_claw_slot = int(claws.find_key(equipped))
		for uid in inv.get("claw_rack",[]):
			claw_rack.append(int(uid))
		for key in inv.get("heat",{}):
			heat[key] = int(inv.heat[key])
		var saved_needs = inv.get("meal_needs", {})
		if saved_needs is Dictionary:
			for i in range(-1, slots.size()):
				var need = saved_needs.get(str(i))
				if need is Dictionary and Items.is_feast(overflow if i < 0 else slots[i]):
					_set_need(i, need)
		for raw: Array in inv.get("dropped", []):
			var need: Dictionary = raw[4] if raw.size() > 4 and raw[4] is Dictionary else {}
			var saved := spawn(int(raw[0]), Vector3(raw[1], raw[2], raw[3]), Vector3.ZERO, need, int(raw[5]) if raw.size()>5 else 0, int(raw[6]) if raw.size()>6 else 0)
			# The hull pose is restored after the inventory. Only trust explicit deck anchors.
			saved.erase("deck")
			if raw.size()>7:
				saved.deck = Vector3(raw[7][0],raw[7][1],raw[7][2])
	else:
		var d: Dictionary = run.data
		if d.pole:
			slots[0] = I.ROD
		if d.melee >= 0:
			slots[1] = run.Camp.SHOP_CATALOG[d.melee].item_id
		if d.sidearm:
			slots[2] = I.PISTOL
		# Counts from v1 have no species information. Keep them as unprocessed camp stock.
		d.sea += d.creel
		d.land += d.game
		d.creel = 0
		d.game = 0
	sync(should_commit)


func sync(commit := true) -> void:
	# Reconcile old saves and slots freed by a recipe before persisting.
	if overflow and slots.has(0):
		var free := slots.find(0)
		slots[free] = overflow
		_set_heat(free,heat_at(-1))
		heat.erase("-1")
		if overflow==I.TIDE_CLAW:
			claws[str(free)] = claws["-1"]
			claws.erase("-1")
		_set_need(free, meal_needs.get("-1", {}))
		meal_needs.erase("-1")
		overflow = 0
		life.equip(free if life.selected<0 else life.selected)
	var world := []
	for drop in drops:
		var p: Vector3 = drop.node.position
		var row := [drop.item,p.x,p.y,p.z]
		if drop.has("deck") and not drop.air:
			row.append_array([drop.need,drop.uid,drop.heat,[drop.deck.x,drop.deck.y,drop.deck.z]])
		elif drop.heat>0:
			row.append_array([drop.need,0,drop.heat])
		elif drop.item==I.TIDE_CLAW:
			row.append({})
			row.append(drop.uid)
		elif not drop.need.is_empty():
			row.append(drop.need)
		world.append(row)
	run.state.inventory = {"slots":slots,"bait":Array(bait.items),"counts":Array(bait.counts),"active":bait.active,"dropped":world,"overflow":overflow,"meal_needs":meal_needs.duplicate(true)}
	for i in range(-1,slots.size()):
		_set_heat(i,heat_at(i))
	run.state.inventory.heat = heat.duplicate()
	run.state.inventory.bait_food = bait_food.duplicate(true)
	run.state.inventory.claws = claws.duplicate()
	run.state.inventory.held_claw = held_claw()
	run.state.inventory.claw_serial = claw_serial
	run.state.inventory.claw_rack = claw_rack.duplicate()
	if run.sidearm:
		run.state.inventory.pistol_mag = run.sidearm.mag
		run.state.inventory.pistol_mod = run.sidearm.fitting
	_sync_slot_snapshot()
	recent = str(slots)
	if panel.visible:
		run.vehicles.update_slots()
		panel.update_inventory(PackedInt32Array(slots),life.selected,bait.items,bait.counts,bait.active)
		for i in slots.size():
			var cell = panel._quickbar._slots[i]
			# The smith changes the finish without changing the slot's item ID.
			if slots[i] == I.PISTOL:
				cell.icon.texture = pistol_icon()
			var grade := heat_at(i)
			cell.icon.modulate = Heat.TINT[grade] if grade else Items.fish_tint(slots[i])
			cell.quantity.text = Heat.SHORT[grade] if grade else ""
			cell.tooltip_text = Heat.label(slots[i],grade)
		for i in bait.items.size():
			var cell = panel._bait_bar._slots[i]
			var grade := int(bait_food.get(str(i),{}).get("heat",0))
			cell.icon.modulate = Heat.TINT[grade] if grade else Items.fish_tint(bait.items[i])
			cell.tooltip_text = Heat.label(bait.items[i],grade) if bait.items[i] else ""
		panel.show_notice((held_label() if held() else "空手")+("  ·  点击箱格存取生鲜  ·  满包可交换" if run.vehicles.mounted else "  ·  F 装饵，也可拖放食物"))
	if commit:
		run.state.commit()


func toggle() -> void:
	run.claw.cancel()
	run.angling.reset()
	panel.set_open(not panel.visible,avatar.avatar,"椰影湾")
	if not run.test:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if panel.visible else Input.MOUSE_MODE_CAPTURED
	throwing = -1.
	sync(false)


func carries(id: int) -> bool:
	return slots.has(id) or overflow==id


func can_receive(id: int) -> bool:
	return slots.has(0) or Items.can_hold_extra(id,overflow) or (run.vehicles.accepts(id) and run.state.cargo.has(0))


func _held_slot() -> int:
	# A forced encounter may temporarily select equipment without discarding cargo.
	return -1 if overflow and run.duel.kind < 0 else life.selected


func held() -> int:
	var index := _held_slot()
	return slots[index] if index >= 0 else overflow


func held_claw() -> int:
	return int(claws.get(str(_held_slot()),0)) if held()==I.TIDE_CLAW else 0


func catch_claw(slot: int) -> bool:
	# Validate the destination before spending the reserved bait. No intermediate save.
	if run.state.write_locked or slot!=bait.active or current_bait()!=I.TIDE_SEAL or bait.counts[slot]<=0:
		return false
	var index := slots.find(0)
	var ground := index<0
	var landing := Vector3.INF
	if ground:
		landing = run.safe_ground(1.22,true)
		if not landing.is_finite():
			return false
	var old_count := bait.counts[slot]
	var old_index: int = life.selected
	var uid := claw_serial+1
	var dropped := {}
	if ground:
		dropped = spawn(I.TIDE_CLAW,landing,Vector3.ZERO,{},uid)
	else:
		slots[index] = I.TIDE_CLAW
		claws[str(index)] = uid
		life.equip(index)
	claw_serial = uid
	bait.consume(slot)
	sync(false)
	if not run.state.commit():
		bait.put(slot,I.TIDE_SEAL,old_count)
		bait.active = slot
		claw_serial -= 1
		if ground:
			drops.erase(dropped)
			dropped.node.queue_free()
		else:
			slots[index] = 0
			claws.erase(str(index))
			life.equip(old_index)
		sync(false)
		return false
	run.notice("洞窟蟹钳 #%d · "%uid+("已放在脚边" if ground else "已钓获，消耗一枚潮汐之印"),2.)
	run.island_event.emit(&"claw_landed",{"uid":uid,"slot":slot,"ground":ground})
	return true


func store_claw() -> void:
	var uid := held_claw()
	if uid<=0 or claw_rack.size()>=3:
		run.notice("烤架边已满，先取回一把蟹钳")
		return
	take()
	claw_rack.append(uid)
	sync()
	run.camp.refresh_cooking_visuals()
	run.notice("蟹钳 #%d 暂挂架边 · 空手打开烤架取回"%uid)


func return_claw(uid: int, commit := true) -> bool:
	if not claw_rack.has(uid) or not can_receive(I.TIDE_CLAW):
		return false
	if not insert_item(I.TIDE_CLAW,{},uid):
		return false
	claw_rack.erase(uid)
	sync(commit)
	if commit:
		run.camp.refresh_cooking_visuals()
	return true


func heat_at(index: int) -> int:
	return Heat.level(overflow if index<0 else slots[index],int(heat.get(str(index),0)))


func held_heat() -> int:
	return heat_at(_held_slot())


func pistol_icon() -> Texture2D:
	return Pistol.ICONS[run.sidearm.equipped()]


func held_label() -> String:
	if held() == I.PISTOL:
		var id: String = run.sidearm.equipped()
		if id!="plain":
			return "手枪 · 破甲钳" if id=="charm" else "手枪 · "+Pistol.NAMES[id]
	return Heat.label(held(),held_heat()) if held_heat() else label(held())


func _set_heat(index: int, degree: int) -> void:
	if degree>0:
		heat[str(index)] = degree
	else:
		heat.erase(str(index))


func held_need() -> Dictionary:
	return meal_needs.get(str(_held_slot()), {})


func _set_need(index: int, need: Dictionary) -> void:
	if need.is_empty():
		meal_needs.erase(str(index))
	else:
		meal_needs[str(index)] = need.duplicate()


func select_slot(index: int) -> void:
	run.fists.cancel()
	run.claw.cancel()
	if overflow:
		var p: Vector3 = run.safe_ground(1.22,overflow==I.TIDE_CLAW)
		if not p.is_finite():
			run.notice("附近无空地")
			return
		spawn(overflow, p, Vector3.ZERO, meal_needs.get("-1", {}), claws.get("-1",0),heat_at(-1))
		heat.erase("-1")
		claws.erase("-1")
		meal_needs.erase("-1")
		overflow = 0
	throwing = -1.
	life.equip(-1 if index==life.selected else index)
	sync()


func receive(id: int, need := {}, uid := 0, degree := 0) -> bool:
	if not insert_item(id, need, uid, degree):
		return false
	sync()
	return true


## For transfers that must commit the source and bag together. Caller finishes with sync().
func insert_item(id: int, need := {}, uid := 0, degree := 0) -> bool:
	var index := slots.find(0)
	if id==I.TIDE_CLAW:
		if uid<=0 or not can_receive(id) or claws.values().has(uid):
			return false
		claws[str(index)] = uid
	if index<0:
		if run.vehicles.accepts(id) and run.state.cargo.has(0):
			var bin_index: int = run.state.cargo.find(0)
			run.state.cargo[bin_index] = id
			run.notice("%s · 放入随车箱 %d/2"%[label(id),2-run.state.cargo.count(0)])
			return true
		if Items.can_hold_extra(id,overflow):
			overflow = id
			_set_heat(-1,Heat.level(id,degree))
			_set_need(-1, need)
			life.equip(-1)
		else:
			run.notice("物品栏和双手已满，按 Q 放下手中物品")
			life.blocked = .44
			return false
	else:
		var was_empty := held()==0
		slots[index] = id
		_set_heat(index,Heat.level(id,degree))
		_set_need(index, need)
		if was_empty:
			life.equip(index)
	return true


func take() -> int:
	var id := held()
	var index := _held_slot()
	heat.erase(str(index))
	claws.erase(str(index))
	meal_needs.erase(str(index))
	if index < 0:
		overflow = 0
	else:
		slots[index] = 0
	life.equip(-1)
	return id


## Replace the held item in place (campfire roast); the hand model follows.
func swap_held(id: int, degree := 0) -> void:
	_set_heat(_held_slot(),Heat.level(id,degree))
	meal_needs.erase(str(_held_slot()))
	# Same rule as held(): the hand extra wins unless a forced encounter selected a slot.
	if overflow and not (run.duel.kind>=0 and life.selected>=0):
		overflow = id
	elif life.selected>=0:
		slots[life.selected] = id
	else:
		return
	life.equip(life.selected)
	sync()


func current_bait() -> int:
	return bait.items[bait.active] if bait.active>=0 else 0


func _bait_allowed(id: int) -> bool:
	return Items.is_bait(id) or Items.is_edible(id)


func _store_food(slot: int, source: int) -> void:
	var item: int = overflow if source<0 else slots[source]
	var key := str(slot)
	if Items.is_edible(item):
		bait_food[key] = {"heat":heat_at(source),"need":meal_needs.get(str(source),{}).duplicate()}
	else:
		bait_food.erase(key)


func consume_bait() -> void:
	bait_food.erase(str(bait.active))
	bait.consume(bait.active)


func _choose_bait(idx: int) -> void:
	if run.angling.phase!=0:
		return
	bait.active = idx if bait.items[idx] and bait.active!=idx else -1
	sync()


func load_bait() -> void:
	if run.angling.phase!=0:
		return
	if not _bait_allowed(held()):
		run.notice("选中食物、果实或鱼饵")
		return
	var dest := bait.items.find(0)
	if dest<0:
		run.notice("饵盒已满")
		return
	_store_food(dest,_held_slot())
	bait.put(dest,held(),1)
	bait.active = dest
	take()
	sync()
	run.tone(728)


func _swap(a: Vector2i,b: Vector2i,expected: Vector2i) -> void:
	if a==b or run.angling.phase!=0:
		return
	var first: int = slots[a.y] if a.x==0 else bait.items[a.y]
	var second: int = slots[b.y] if b.x==0 else bait.items[b.y]
	if Vector2i(first,second)!=expected or (a.x and second and not _bait_allowed(second)) or (b.x and not _bait_allowed(first)):
		return
	if a.x==b.x and a.x:
		bait.swap(a.y,b.y)
		var left: Dictionary = bait_food.get(str(a.y),{})
		var right: Dictionary = bait_food.get(str(b.y),{})
		bait_food.erase(str(a.y))
		bait_food.erase(str(b.y))
		if left: bait_food[str(b.y)] = left
		if right: bait_food[str(a.y)] = right
	else:
		if a.x!=b.x:
			var food_slot := a.y if a.x else b.y
			var hand := b.y if a.x else a.y
			if bait.counts[food_slot]>1:
				run.notice("整叠鱼饵请先用至一份")
				return
			var prior: Dictionary = bait_food.get(str(food_slot),{})
			_store_food(food_slot,hand)
			_set_heat(hand,int(prior.get("heat",0)))
			_set_need(hand,prior.get("need",{}))
		if a.x == 0 and b.x == 0:
			var prior_heat := heat_at(a.y)
			_set_heat(a.y,heat_at(b.y))
			_set_heat(b.y,prior_heat)
			var uid_a: int = claws.get(str(a.y),0)
			var uid_b: int = claws.get(str(b.y),0)
			claws.erase(str(a.y))
			claws.erase(str(b.y))
			if uid_a: claws[str(b.y)] = uid_a
			if uid_b: claws[str(a.y)] = uid_b
			var first_need: Dictionary = meal_needs.get(str(a.y), {})
			_set_need(a.y, meal_needs.get(str(b.y), {}))
			_set_need(b.y, first_need)
		for p in [a,b]:
			var id := second if p==a else first
			if p.x:
				if id:
					bait.put(p.y,id,1)
				else:
					bait.consume(p.y)
			else:
				slots[p.y] = id
		life.equip(life.selected)
	sync()


func cook(mixed := false) -> void:
	var id := held()
	var sea := id in [I.CRAB,I.LOBSTER,I.MOONFIN] or Items.fish_tier(id)>0
	var land := id in LAND
	if mixed:
		var meat := -1
		var seafood := -1
		for i in slots.size():
			if slots[i] in LAND:
				meat = i
			if slots[i] in [I.CRAB,I.LOBSTER]:
				seafood = i
		# Consume a temporary ingredient when the other half is in a slot.
		if meat>=0 and seafood>=0:
			slots[meat] = 0
		elif meat>=0 and overflow in [I.CRAB,I.LOBSTER]:
			overflow = 0
			seafood = meat
		elif seafood>=0 and overflow in LAND:
			overflow = 0
		else:
			run.notice("拼盒需要生虾蟹与山味各一份")
			return
		slots[seafood] = I.MIX_BOX
		life.equip(seafood)
	elif sea or land:
		take()
		receive(I.LAND_BOX if land else I.SEA_BOX)
	elif run.data.sea>0 or run.data.land>0:
		var key := "sea" if run.data.sea>0 else "land"
		if not can_receive(I.SEA_BOX):
			run.notice("请先放下手中物品")
			return
		run.data[key] -= 1
		receive(I.SEA_BOX if key=="sea" else I.LAND_BOX)
	else:
		run.notice("手持食材再加工")
		return
	sync()
	run.notice("加工完成 · 抛给兔子教练凑学费")
	run.tone(760)


func value(id: int, grade := 0) -> int:
	if grade in [1,2] and Items.is_cooked(id):
		var raw = Items.ROAST.find_key(id)
		if raw!=null and PRICE.has(raw):
			return roundi(PRICE[raw]*(1.25 if grade==1 else 1.5))
	if Items.raw_fish(id)!=id:
		return PRICE[I.ROAST_FISH]
	if Items.is_feast(id):
		return Cooking.base_price_for(id)
	return 28 if id==I.MIX_BOX else PRICE.get(id,0)


func label(id: int) -> String:
	if id==I.ROD and run.data.rod:
		return "正式鱼竿"
	return {I.SEA_BOX:"潮汐便当",I.LAND_BOX:"山林便当",I.MIX_BOX:"海陆拼盒"}.get(id,Items.LABELS[id])


func spaced(at: Vector3, ignore: Node3D = null, dry := false) -> Vector3:
	for i in 17:
		var offset := Vector2.from_angle(i*2.4)*(.56+.052*i)
		var candidate: Vector3 = at if i==0 else run.effects.landing(at,Vector3(offset.x,0,offset.y))
		if dry and i>0 and candidate.y<run.angling.water_level(candidate):
			continue
		var free := true
		for other in drops:
			if other.node!=ignore and not other.air and other.node.position.distance_to(candidate)<.52:
				free = false
				break
		if free:
			return candidate
	return at


func spawn(id: int, pos: Vector3, v := Vector3.ZERO, need := {}, uid := 0, degree := 0) -> Dictionary:
	if id==I.TIDE_CLAW and uid<=0:
		return {}
	var model: Node3D = run.art.item(self,id,.44)
	var child_root := model.get_child(0) as Node3D
	Items.tint_fish(child_root,id)
	Items.tint_cooked(child_root,id)
	if id in [I.GOOD_CRAB, I.ORDINARY_CRAB]:
		CrabAppearance.set_doneness(CrabAppearance.apply_to(child_root), 1.0, 1.0 if id == I.ORDINARY_CRAB else 0.0)
	degree = Heat.level(id,degree)
	Heat.style(child_root,id,degree)
	var bounds := Items.model_bounds(model,model)
	model.scale *= clampf(.65/maxf(bounds.get_longest_axis_size(),.01),.12,1.15)
	if id in [I.RABBIT,I.SQUIRREL,I.ROAST_RABBIT,I.ROAST_SQUIRREL]:
		var child := model.get_child(0) as Node3D
		child.rotate_z(1.32)
		var lying := Items.model_bounds(model,model)
		child.position -= Vector3(lying.get_center().x,lying.position.y,lying.get_center().z)
	model.position = pos if v.length_squared()>0. else spaced(pos,null,id==I.TIDE_CLAW)
	var drop := {"node":model,"uid":uid,"item":id,"heat":degree,"need":need.duplicate(),"v":v,"air":v.length_squared()>0.,"time":0.}
	drops.append(drop)
	if not drop.air and run.skiff.boat.is_over_deck(pos):
		_anchor(drop,pos)
	return drop


func _anchor(drop: Dictionary, pos: Vector3) -> void:
	var boat: Canoe = run.skiff.boat
	var target := boat.clamp_deck_point(pos,.10)
	for i in 17:
		var offset := Vector3(cos(i*2.4),0,sin(i*2.4))*(.49+.07*i)
		var candidate := target if i==0 else boat.clamp_deck_point(target+offset,.10)
		var free := true
		for other in drops:
			if other.node!=drop.node and other.has("deck") and other.node.position.distance_to(candidate)<.45:
				free = false
				break
		if free:
			target = candidate
			break
	drop.deck = boat.to_local(target)
	drop.node.position = target
	drop.node.basis = boat.global_basis


func place_on_deck() -> void:
	if not Items.can_drop(held()) or run.life.eating>=0. or run.skiff.boat.sunk:
		run.notice("当前物品无法放下")
		return
	run.claw.cancel()
	throwing = 0.
	release()


func missing_equipment(id: int) -> bool:
	return not carries(id) and not run.camp.cooking.owns_equipment(id)


func recall() -> void:
	var owned := []
	if run.data.pole:
		owned.append(I.ROD)
	if run.data.melee>=0:
		owned.append(run.Camp.SHOP_CATALOG[run.data.melee].item_id)
	if run.data.sidearm:
		owned.append(I.PISTOL)
	for id in owned:
		if not missing_equipment(id):
			continue
		if not can_receive(id):
			run.notice("请先放下手中物品")
			return
		for drop in drops.duplicate():
			if drop.item==id:
				drops.erase(drop)
				drop.node.queue_free()
				break
		run.focus.clear()
		receive(id)
		run.notice("已找回  ·  "+label(id))
		return
	for drop in drops:
		if drop.item==I.TIDE_CLAW:
			pick(drop)
			return
	run.notice("随身装备已齐全")


func pick(drop: Dictionary) -> void:
	if not drops.has(drop):
		return
	var id: int = drop.item
	if not can_receive(id):
		run.notice("物品栏和双手已满，按 Q 放下手中物品")
		return
	var stowed: bool = not slots.has(0) and run.vehicles.accepts(id) and run.state.cargo.has(0)
	if not insert_item(id, drop.need, drop.uid, drop.heat):
		return
	drops.erase(drop)
	drop.node.queue_free()
	sync()
	run.tone(826)
	if not stowed:
		run.notice(Heat.label(id,drop.heat)+"  ·  已拾取",.85)


func _origin() -> Vector3:
	return avatar.position+Vector3.UP*1.32-run.cam.basis.z*.47


func _velocity() -> Vector3:
	var aim: Vector3 = -run.cam.basis.z
	var dir := aim.slide(Vector3.UP).normalized()
	var power := 6.2+minf(1.,throwing)*4.3
	var v := dir*power+Vector3.UP*(3.+aim.y*power)+avatar.velocity*.29
	var dest: Vector3 = run.BUNNY+Vector3.UP*.72-_origin()
	if value(held()) and dest.length()<6.3 and aim.dot(dest.normalized())>.73:
		var duration := clampf(dest.length()/power,.29,.83)
		v = dest/duration+Vector3.UP*6.5*duration
	return v


func release() -> void:
	if throwing<0.:
		return
	var quick := throwing<.18
	var velocity := Vector3.ZERO if quick else _velocity()
	var p: Vector3 = run.safe_ground(1.22,held()==I.TIDE_CLAW) if quick else _origin()
	throwing = -1.
	if not p.is_finite() or not Items.can_drop(held()):
		run.notice("无法在这里放下")
		return
	var need := held_need()
	var uid := held_claw()
	var grade := held_heat()
	var id := take()
	spawn(id, p, velocity, need, uid, grade)
	sync()


func _step_air(drop: Dictionary,dt: float) -> void:
	var node: Node3D = drop.node
	var old := node.position
	var next: Vector3 = old+drop.v*dt+Vector3.DOWN*6.5*dt*dt
	drop.v.y -= dt*13.
	drop.time += dt
	var hit: Dictionary = run.ray(old,next)
	if hit:
		next = hit.position
	var mouth: Vector3 = run.BUNNY+Vector3.UP*.71
	if Geometry3D.get_closest_point_to_segment(mouth,old,next).distance_to(mouth)<.83:
		var gain := value(drop.item,drop.heat)
		if gain>0:
			run.state.credit(gain)
			drops.erase(drop)
			node.queue_free()
			if Items.is_feast(drop.item) and run.camp != null and run.camp.cooking != null:
				run.talk(run.camp.cooking.next_guide_feast_quote())
				run.notice("兔子教练收下了 %s · +%d 点" % [label(drop.item), gain], 2.4)
			else:
				run.talk("收到了！  +%d 点"%gain)
			run.tone(912,.34)
			settled.emit(drop.item,gain)
			sync()
			return
		run.talk("这件还是留给你吧。")
	node.position = next
	node.rotation.y += dt*5.5
	if hit or next.y<.07 or drop.time>3.:
		node.position.y = maxf(.08,node.position.y)
		node.position = spaced(node.position,node)
		drop.air = false
		if run.skiff.boat.is_over_deck(next):
			_anchor(drop,next)
		sync()


func _sync_slot_snapshot() -> void:
	if _last_slots.size() != slots.size():
		_last_slots.resize(slots.size())
	for i in slots.size():
		_last_slots[i] = slots[i]


func _slots_changed() -> bool:
	if _last_slots.size() != slots.size():
		return true
	for i in slots.size():
		if _last_slots[i] != slots[i]:
			return true
	return false


func tick(dt: float) -> void:
	if run.skiff.mode!=last_mode:
		if last_mode==1 and life.selected>=0:
			previous_slot = life.selected
		if run.skiff.mode==2:
			life.equip(-1)
		elif overflow:
			life.equip(-1)
		elif life.selected<0 and previous_slot>=0:
			life.equip(previous_slot)
		last_mode = run.skiff.mode
	var id := held()
	if run.rest>=0 or (run.vehicles.mounted and not run.vehicles.can_use_item()) or run.skiff.mode==2 or (life.hand and avatar.first_person):
		id = 0
	var grade := held_heat() if id else 0
	var fitting: String = run.sidearm.equipped() if id==I.PISTOL else ""
	if id!=selected_id or grade!=selected_heat or fitting!=_shown_fitting:
		_shown_fitting = fitting
		selected_id = id
		selected_heat = grade
		avatar.show_held_item(Items.KEYS[id],true)
		# Replace instance meshes only. Keep the shared sockets, recoil and charge effects.
		if id==I.PISTOL:
			for model in [avatar._hand_item, avatar._view_item]:
				if is_instance_valid(model):
					Pistol.fit(model,fitting)
		if grade>0:
			Heat.style(avatar._hand_item,id,grade)
			Heat.style(avatar._view_item,id,grade)
	if _slots_changed():
		sync()
	if throwing>=0.:
		throwing += dt
	var visible_path := throwing>=.18
	var p := _origin()
	for i in preview.size():
		var dot := preview[i]
		dot.visible = visible_path
		if visible_path:
			var t := (i+1)*.058
			var next := _origin()+_velocity()*t+Vector3.DOWN*6.5*t*t
			var hit: Dictionary = run.ray(p,next)
			dot.position = hit.get("position",next)
			visible_path = hit.is_empty() and next.y>.07
			p = next
	for drop in drops.duplicate():
		if drop.air:
			drop.erase("deck")
			_step_air(drop,dt)
		elif drop.has("deck"):
			var boat: Canoe = run.skiff.boat
			if boat.sunk:
				drop.erase("deck")
				drop.node.position.y = .08
			else:
				drop.node.position = boat.to_global(drop.deck)
				drop.node.basis = boat.global_basis
