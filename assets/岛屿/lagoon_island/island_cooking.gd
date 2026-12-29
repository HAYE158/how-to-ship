extends RefCounted
## Three physical grill slots. Tickets settle finished meals independently.


const Items := preload("res://scripts/prototype/shore_items.gd")
const Features := preload("island_features.gd")
const I := Items.Id

const MAX_ORDERS := 2
const COOK_SECONDS := 10.0
const REFILL_SECONDS := 20.0
const ORDER_MULTIPLIER := 1.5

const CATEGORY_LABELS := {
	"fruit": "水果",
	"meat": "肉类",
	"seafood": "海鲜",
}
const CATEGORY_SHORT := {
	"fruit": "果",
	"meat": "肉",
	"seafood": "鲜",
}
const CATEGORY_ORDER := ["fruit", "meat", "seafood"]

const GUIDE_FEAST_QUOTES := [
	"哇，真是太美味了！",
	"谢谢，我最喜欢吃这个了",
	"要是有瓶啤酒就更好了",
]

## Base prices (test values) and variable category-ratio templates per fixed meal name.
const RECIPES := {
	I.MEAL_FRUIT_BBQ: {
		"meal_id": I.MEAL_FRUIT_BBQ,
		"name": "水果烧烤大餐",
		"base_price": 26,
		"variants": [
			{"fruit": 1, "meat": 2},
			{"fruit": 2, "meat": 1},
		],
	},
	I.MEAL_FRUIT_SEAFOOD: {
		"meal_id": I.MEAL_FRUIT_SEAFOOD,
		"name": "水果海鲜大餐",
		"base_price": 28,
		"variants": [
			{"fruit": 1, "seafood": 2},
			{"fruit": 2, "seafood": 1},
		],
	},
	I.MEAL_FRUIT_FEAST: {
		"meal_id": I.MEAL_FRUIT_FEAST,
		"name": "水果大餐",
		"base_price": 18,
		"variants": [
			{"fruit": 3},
		],
	},
	I.MEAL_MEAT_BBQ: {
		"meal_id": I.MEAL_MEAT_BBQ,
		"name": "肉类烧烤",
		"base_price": 30,
		"variants": [
			{"meat": 3},
		],
	},
	I.MEAL_SEA_FEAST: {"base_price": 30, "variants": [{"seafood": 3}]},
	I.MEAL_SURF_TURF: {"base_price": 32, "variants": [{"seafood": 1, "meat": 2}, {"seafood": 2, "meat": 1}]},
	I.MEAL_ISLAND: {"base_price": 32, "variants": [{"fruit": 1, "meat": 1, "seafood": 1}]},
}
const RECIPE_IDS := [
	I.MEAL_SEA_FEAST, I.MEAL_SURF_TURF, I.MEAL_ISLAND,
	I.MEAL_FRUIT_SEAFOOD,
	I.MEAL_FRUIT_BBQ,
	I.MEAL_FRUIT_FEAST,
	I.MEAL_MEAT_BBQ,
]

var run
var camp
var rng := RandomNumberGenerator.new()

var next_uid := 1
var orders: Array[Dictionary] = [{}, {}]
var refill_timers: Array[float] = [0.0, 0.0]
var selected_uid := 0
const Heat := preload("island_heat.gd")
var staged_items: Array[int] = []
var staged_heat: Array[int] = []
var staged_slots: Array[int] = []
var staged_uid: Array[int] = []
var pending: Array[Dictionary] = []
const SERVE_SECONDS := .85
# Only the visual lock is transient. Contents have already changed ownership.
var serving := 0.
var batch_heat := 0
var stage_revision := 0


var cooking_meal_id := 0
var cook_elapsed := 0.0
var ready_meal_id := 0
# Immutable from the final ingredient through pickup, even if the ticket is replaced.
var batch_need := {}
var _quote_cursor := -1


func stage_heat(index: int) -> int:
	return Heat.level(staged_items[index],staged_heat[index] if index<staged_heat.size() else 0)


func clear_ingredients() -> void:
	staged_items.clear()
	staged_heat.clear()
	staged_slots.clear()
	staged_uid.clear()
	stage_revision += 1


func setup(host, camp_node) -> void:
	run = host
	camp = camp_node
	if run.test:
		rng.seed = 6061
	else:
		rng.randomize()
	load_from_state()


func reset_state(fill_if_unlocked := true) -> void:
	next_uid = 1
	orders = [{}, {}]
	refill_timers = [0.0, 0.0]
	selected_uid = 0
	pending.clear()
	serving = 0.
	clear_ingredients()
	cooking_meal_id = 0
	cook_elapsed = 0.0
	ready_meal_id = 0
	batch_need = {}
	batch_heat = 0
	if fill_if_unlocked and run != null and run.state.level() >= 1:
		ensure_orders(false)


func is_cooking() -> bool:
	return cooking_meal_id > 0


func is_ready() -> bool:
	return ready_meal_id > 0


func cook_ratio() -> float:
	if cooking_meal_id <= 0:
		return 0.0
	return clampf(cook_elapsed / COOK_SECONDS, 0.0, 1.0)


func cook_remaining() -> float:
	if cooking_meal_id <= 0:
		return 0.0
	return maxf(0.0, COOK_SECONDS - cook_elapsed)


static func base_price_for(meal_id: int) -> int:
	if RECIPES.has(meal_id):
		return int(RECIPES[meal_id].base_price)
	return 0


static func order_price_for(meal_id: int) -> int:
	return roundi(float(base_price_for(meal_id)) * ORDER_MULTIPLIER)


static func format_need(need: Dictionary, short_form := false) -> String:
	var parts: Array[String] = []
	for cat: String in CATEGORY_ORDER:
		var n := int(need.get(cat, 0))
		if n > 0:
			if short_form:
				parts.append("%s%d" % [CATEGORY_SHORT[cat], n])
			else:
				parts.append("%s ×%d" % [CATEGORY_LABELS[cat], n])
	return (" ".join(parts)) if short_form else ("、".join(parts))


func order_at(slot_idx: int) -> Dictionary:
	if slot_idx < 0 or slot_idx >= MAX_ORDERS:
		return {}
	return orders[slot_idx]


func slot_for_uid(uid: int) -> int:
	if uid <= 0:
		return -1
	for i in MAX_ORDERS:
		if not orders[i].is_empty() and int(orders[i].uid) == uid:
			return i
	return -1


func target_order() -> Dictionary:
	var idx := slot_for_uid(selected_uid)
	if idx >= 0:
		return orders[idx]
	for i in MAX_ORDERS:
		if not orders[i].is_empty():
			selected_uid = int(orders[i].uid)
			return orders[i]
	selected_uid = 0
	return {}


func staged_counts() -> Dictionary:
	var counts := {"fruit": 0, "meat": 0, "seafood": 0}
	for id: int in staged_items:
		var cat := String(Heat.category(id))
		if counts.has(cat):
			counts[cat] = int(counts[cat]) + 1
	return counts


func missing_for(order: Dictionary) -> Dictionary:
	var out := {}
	if order.is_empty():
		return out
	var need: Dictionary = order.get("need", {})
	var have := staged_counts()
	if legacy(order):
		have.clear()
		for piece in order.get("old",[]):
			var key := String(Heat.category(int(piece[0])))
			have[key] = int(have.get(key,0))+1
	for cat: String in CATEGORY_ORDER:
		var req := int(need.get(cat, 0))
		var rem := req - int(have.get(cat, 0))
		if rem > 0:
			out[cat] = rem
	return out


func total_required(order: Dictionary) -> int:
	var total := 0
	var need: Dictionary = order.get("need", {})
	for cat: String in CATEGORY_ORDER:
		total += int(need.get(cat, 0))
	return total


func legacy(order: Dictionary) -> bool:
	return not order.is_empty() and total_required(order)!=3


func _make_order(meal_id: int, need: Dictionary) -> Dictionary:
	var clean_need := {}
	for cat: String in CATEGORY_ORDER:
		var n := int(need.get(cat, 0))
		if n > 0:
			clean_need[cat] = n
	var base := base_price_for(meal_id)
	var uid := next_uid
	next_uid += 1
	return {
		"uid": uid,
		"meal_id": meal_id,
		"need": clean_need,
		"base_price": base,
		"order_price": roundi(float(base) * ORDER_MULTIPLIER),
	}


func _same_spec(a: Dictionary, b: Dictionary) -> bool:
	if a.is_empty() or b.is_empty():
		return false
	return int(a.get("meal_id", 0)) == int(b.get("meal_id", 0)) and a.get("need", {}) == b.get("need", {})


func spawn_order(slot_idx: int, forced_meal_id := 0, forced_need := {}, commit := false) -> Dictionary:
	if slot_idx < 0 or slot_idx >= MAX_ORDERS:
		return {}
	var other: Dictionary = orders[1 - slot_idx]
	var meal_id := forced_meal_id
	var chosen_need: Dictionary = forced_need.duplicate(true)
	if chosen_need.is_empty():
		var candidates: Array = []
		for id in RECIPE_IDS:
			if forced_meal_id>0 and forced_meal_id!=id:
				continue
			for v in RECIPES[id].variants:
				if not _same_spec({"meal_id":id,"need":v},other):
					candidates.append([id,v])
		if candidates.is_empty():
			return {}
		var choice: Array = candidates[rng.randi()%candidates.size()]
		meal_id = choice[0]
		chosen_need = choice[1]
	var created := _make_order(meal_id, chosen_need)
	orders[slot_idx] = created
	refill_timers[slot_idx] = 0.0
	if selected_uid <= 0 or slot_for_uid(selected_uid) < 0:
		selected_uid = int(created.uid)
	sync_to_state(commit)
	if camp != null:
		camp.refresh_cooking_visuals()
	return created


func ensure_orders(commit := false) -> void:
	if not Features.COOKING_V2 or run == null or run.state.level() < 1:
		return
	var changed := false
	for i in MAX_ORDERS:
		if orders[i].is_empty() and refill_timers[i] <= 0.0:
			spawn_order(i, 0, {}, false)
			changed = true
	if selected_uid <= 0 or slot_for_uid(selected_uid) < 0:
		target_order()
	if changed:
		sync_to_state(commit)


func tick(dt: float) -> void:
	if not Features.COOKING_V2 or run == null or run.state.level() < 1:
		return
	if run.page in ["pause", "saves", "slot_detail", "slot_confirm"]:
		return
	serving = maxf(0.,serving-dt)
	var dirty := false
	var countdown := false
	for i in MAX_ORDERS:
		if orders[i].is_empty():
			if refill_timers[i] > 0.0:
				var before := ceili(refill_timers[i])
				refill_timers[i] = maxf(0.0, refill_timers[i] - dt)
				if before!=ceili(refill_timers[i]):
					countdown = true
					if camp and refill_timers[i]>0.:
						camp.show_refill(i)
				if refill_timers[i] <= 0.0:
					spawn_order(i, 0, {}, false)
					dirty = true
			else:
				spawn_order(i, 0, {}, false)
				dirty = true
	if cooking_meal_id > 0:
		cook_elapsed += dt
		if cook_elapsed >= COOK_SECONDS:
			_finish()
			dirty = true
	if dirty:
		if countdown:
			run.tone(830,.11)
		_commit_transfer()
		if camp != null:
			camp.refresh_cooking_visuals()
		if run.page == "grill":
			run.menu("grill", 0)
	elif (countdown or cooking_meal_id > 0) and run.page == "grill":
		run.subtitle = menu_subtitle()
		run.choices = menu_choices()


func select_order(slot_idx: int, notify := true) -> bool:
	var order := order_at(slot_idx)
	if order.is_empty():
		return false
	selected_uid = int(order.uid)
	sync_to_state(true)
	camp.refresh_cooking_visuals()
	if notify:
		run.notice("选定订单 · %s（%s · 交单 %d 点）" % [run.bag.label(int(order.meal_id)), format_need(order.need), int(order.order_price)])
	return true


static func equipment(id: int) -> bool:
	return id==I.ROD or (id>0 and id<Items.KEYS.size() and Items.is_display_weapon(Items.KEYS[id]))


func owns_equipment(id: int) -> bool:
	if staged_items.has(id):
		return true
	for row in pending:
		if int(row.id)==id:
			return true
	return false


static func meal_for(need: Dictionary) -> int:
	for id in RECIPE_IDS:
		for variant in RECIPES[id].variants:
			if need==variant:
				return id
	return I.MEAL_ODD


func nearest_free(x: float) -> int:
	var result := -1
	for i in 3:
		if not staged_slots.has(i) and (result<0 or absf(x-i)<absf(x-result)):
			result = i
	return result


func stage_held_ingredient(slot := -1) -> bool:
	if is_ready() or is_cooking() or serving>0. or staged_items.size()>=3:
		return false
	if slot<0:
		slot = nearest_free(0.)
	if slot<0 or slot>=3 or staged_slots.has(slot):
		return false
	var id: int = run.bag.held()
	if Heat.category(id)=="" and not equipment(id):
		run.notice("可放果、肉、海鲜或装备 · 空手查看订单")
		return false
	if id==I.PISTOL:
		run.sidearm.cancel_reload()
		run.sidearm.set_ads(false)
	var uid: int = run.bag.held_claw()
	var grade: int = run.bag.held_heat()
	run.bag.take()
	staged_items.append(id)
	staged_heat.append(grade)
	staged_slots.append(slot)
	staged_uid.append(uid)
	stage_revision += 1
	if staged_items.size()==3:
		var need := staged_counts()
		for key in CATEGORY_ORDER:
			if need[key]==0:
				need.erase(key)
		_ignite(meal_for(need),need,staged_heat)
	else:
		run.tone(660,.14)
		run.notice("已放入 %s · %d / 3" % [Heat.label(id,grade),staged_items.size()])
	_commit_transfer()
	camp.refresh_cooking_visuals()
	return true


func _ignite(id: int, need: Dictionary, grades: Array) -> void:
	batch_need = need.duplicate()
	batch_heat = 0
	for grade in grades:
		if grade>=3 and id!=I.MEAL_ODD:
			batch_heat = maxi(batch_heat,grade)
	cooking_meal_id = id
	cook_elapsed = 0.
	run.tone(720,.22)
	run.notice("开始烤制 · %s（10 秒，可自由离开）"%batch_label())
	run.island_event.emit(&"grill_started", {"meal_id":id,"order_uid":selected_uid})


func batch_label() -> String:
	if cooking_meal_id==I.MEAL_ODD and batch_need.is_empty():
		return "全是装备 · 不出餐"
	return Heat.label(cooking_meal_id,batch_heat)


func _finish() -> void:
	var only_gear := cooking_meal_id==I.MEAL_ODD and batch_need.is_empty()
	serving = SERVE_SECONDS
	if camp.grill_display:
		camp.grill_display.finish(only_gear)
	for i in staged_items.size():
		var id := staged_items[i]
		if equipment(id) and (not run.bag.can_receive(id) or not run.bag.insert_item(id,{},staged_uid[i])):
			pending.append({"id":id,"uid":staged_uid[i]})
	ready_meal_id = 0 if only_gear else cooking_meal_id
	cooking_meal_id = 0
	cook_elapsed = 0.
	clear_ingredients()
	for uid in run.bag.claw_rack.duplicate():
		if not run.bag.return_claw(uid,false):
			break
	run.tone(860,.24)
	var message := "只有黑烟 · 没有成品" if only_gear else "装盘 · "+Heat.label(ready_meal_id,batch_heat)
	if not pending.is_empty():
		message += " · 空手打开订单板领回装备"
	run.notice(message,2.8)
	if is_ready():
		run.island_event.emit(&"grill_ready", {"meal_id":ready_meal_id})


func reclaim() -> bool:
	if pending.is_empty():
		return false
	var piece := pending.front() as Dictionary
	if not run.bag.insert_item(int(piece.id),{},int(piece.uid)):
		return false
	pending.pop_front()
	stage_revision += 1
	_commit_transfer()
	camp.refresh_cooking_visuals()
	return true


func _commit_transfer() -> void:
	# Persist one complete transition so the backup is also a valid gameplay state.
	sync_to_state(false)
	run.bag.sync(true)


func _stop() -> void:
	cooking_meal_id = 0
	cook_elapsed = 0.
	batch_need.clear()
	batch_heat = 0
	stage_revision += 1
	_commit_transfer()
	camp.refresh_cooking_visuals()


func take_ingredient(index: int, revision: int) -> bool:
	if revision!=stage_revision or index<0 or index>=staged_items.size() or is_ready() or serving>0.:
		return false
	var id := staged_items[index]
	var grade := stage_heat(index)
	if not run.bag.insert_item(id,{},staged_uid[index],grade):
		return false
	for values in [staged_items,staged_heat,staged_slots,staged_uid]:
		values.remove_at(index)
	_stop()
	run.notice("取回 · "+Heat.label(id,grade))
	return true


func cancel_staging(silent := false) -> bool:
	if staged_items.is_empty():
		return false
	if run.bag.slots.count(0)+int(run.bag.overflow==0)<staged_items.size():
		if not silent:
			run.notice("空间不足 · 请先腾出 %d 个位置"%staged_items.size())
		return false
	for i in staged_items.size():
		run.bag.insert_item(staged_items[i],{},staged_uid[i],stage_heat(i))
	clear_ingredients()
	_stop()
	if not silent:
		run.notice("已整架退回")
	return true


func claim_ready_meal() -> bool:
	if ready_meal_id <= 0 or serving>0.:
		return false
	if not run.bag.can_receive(ready_meal_id):
		run.notice("物品栏和双手已满，成品暂留烤架上", 2.4)
		run.life.blocked = 0.44
		return false
	var meal_id := ready_meal_id
	var meal_name := Heat.label(meal_id,batch_heat)
	if not run.bag.insert_item(meal_id,batch_need,0,batch_heat):
		return false
	ready_meal_id = 0
	batch_need = {}
	batch_heat = 0
	stage_revision += 1
	_commit_transfer()
	if camp != null:
		camp.refresh_cooking_visuals()
	run.tone(820, 0.22)
	run.notice("奇妙的便当 · 当心微毒" if meal_id==I.MEAL_ODD else "已取出 · %s（交单 1.5 倍 / 兔子教练原价 / 左键吃）"%meal_name,2.8)
	run.island_event.emit(&"grill_claimed", {"meal_id": meal_id})
	return true


func interact_grill(index := -1, revision := -1, slot := -1) -> void:
	if serving>0. or (revision>=0 and revision!=stage_revision):
		return
	if index>=0:
		take_ingredient(index,revision)
	elif is_ready():
		claim_ready_meal()
	elif not run.bag.held() or is_cooking():
		run.menu("grill")
	else:
		stage_held_ingredient(slot)


# Old two/four-portion orders keep their own deposits until ignition.
func _stage_old(order: Dictionary, id: int) -> void:
	var cat := String(Heat.category(id))
	if not missing_for(order).has(cat):
		run.notice("旧单还缺 "+format_need(missing_for(order)))
		return
	var old: Array = order.get("old",[])
	var last := old.size()+1==total_required(order)
	if last and (not staged_items.is_empty() or is_cooking() or is_ready() or serving>0.):
		run.notice("请先清空烤架再放最后一件")
		return
	var grade: int = run.bag.held_heat()
	old.append([run.bag.take(),grade])
	order.old = old
	selected_uid = int(order.uid)
	if last:
		_ignite(int(order.meal_id),order.need,old.map(func(piece): return int(piece[1])))
		order.erase("old")
	else:
		run.notice("旧单还缺 "+format_need(missing_for(order)))
	_commit_transfer()
	camp.refresh_cooking_visuals()


func _refund_old(order: Dictionary) -> void:
	for row in order.get("old",[]):
		var id := int(row[0])
		var grade := int(row[1])
		if not run.bag.can_receive(id) or not run.bag.insert_item(id,{},0,grade):
			run.bag.spawn(id,camp.grill_world_pos()+Vector3.UP*1.3,Vector3.ZERO,{},0,grade)
	order.erase("old")


func interact_ticket(slot_idx: int) -> void:
	ensure_orders(false)
	var order := order_at(slot_idx)
	if order.is_empty():
		run.notice("夹单绳正在补单（剩余 %d 秒）" % ceili(refill_timers[slot_idx]))
		return
	var held: int = run.bag.held()
	if legacy(order) and Heat.category(held)!="":
		_stage_old(order,held)
		return
	if held == int(order.meal_id):
		deliver_to_ticket(slot_idx)
		return
	if Items.is_feast(held):
		run.notice("这张订单要的是 %s（当前手持 %s）" % [run.bag.label(int(order.meal_id)), run.bag.label(held)], 2.2)
		return
	select_order(slot_idx, true)


func _matches_portions(order: Dictionary) -> bool:
	var need: Dictionary = run.bag.held_need()
	# Old saves kept only the dish ID. Do not invalidate meals that predate portions.
	if need.is_empty():
		return true
	for cat: String in CATEGORY_ORDER:
		if int(need.get(cat, 0)) != int(order.need.get(cat, 0)):
			return false
	return true


func deliver_to_ticket(slot_idx: int) -> bool:
	var order := order_at(slot_idx)
	if order.is_empty():
		return false
	var held: int = run.bag.held()
	if held != int(order.meal_id):
		return false
	if not _matches_portions(order):
		run.notice("份数不符 · 手持 %s，订单要 %s" % [format_need(run.bag.held_need(), true), format_need(order.need, true)], 2.6)
		return false
	var taken: int = run.bag.take()
	if taken != int(order.meal_id):
		return false
	var gain := int(order.order_price)
	var uid := int(order.uid)
	run.state.credit(gain)
	_refund_old(order)
	orders[slot_idx] = {}
	refill_timers[slot_idx] = REFILL_SECONDS
	if selected_uid == uid:
		selected_uid = 0
		target_order()
	_commit_transfer()
	if camp != null:
		camp.refresh_cooking_visuals()
	run.tone(940, 0.34)
	run.notice("订单交付 · %s  +%d 点 · 20 秒后补单" % [run.bag.label(taken), gain], 2.6)
	run.bag.settled.emit(taken, gain)
	run.island_event.emit(&"order_delivered", {"uid": uid, "meal_id": taken, "points": gain, "slot": slot_idx})
	return true


func cancel_order(slot_idx: int) -> bool:
	var order := order_at(slot_idx)
	if order.is_empty():
		return false
	var uid := int(order.uid)
	_refund_old(order)
	orders[slot_idx] = {}
	refill_timers[slot_idx] = REFILL_SECONDS
	if selected_uid == uid:
		selected_uid = 0
		target_order()
	_commit_transfer()
	if camp != null:
		camp.refresh_cooking_visuals()
	run.tone(460, 0.14)
	run.notice("已取消订单，20 秒后补新单")
	return true


func next_guide_feast_quote() -> String:
	var idx: int = rng.randi() % GUIDE_FEAST_QUOTES.size()
	if GUIDE_FEAST_QUOTES.size() > 1 and idx == _quote_cursor:
		idx = (idx + 1) % GUIDE_FEAST_QUOTES.size()
	_quote_cursor = idx
	return GUIDE_FEAST_QUOTES[idx]


func grill_prompt() -> String:
	if is_ready():
		return ("装盘中 · " if serving>0. else "取出成品 · ")+Heat.label(ready_meal_id,batch_heat)
	if serving>0.:
		return "装备弹回中"
	if is_cooking():
		return "烤制中 · %s (%.1fs)"%[batch_label(),cook_remaining()]
	var held: int = run.bag.held()
	if held and Heat.category(held)=="" and not equipment(held):
		if Items.is_feast(held):
			return "对准纸牌交单 · 左键食用"
		return "可投入食材或装备 · 空手看订单"
	if held:
		return "上架 · %s（%d / 3）"%[run.bag.held_label(),staged_items.size()]
	return "烤架订单 · 领回装备" if pending or run.bag.claw_rack else "烤架订单 · 自由料理"


func ticket_prompt(slot_idx: int) -> String:
	var order := order_at(slot_idx)
	if order.is_empty():
		return "空夹位 · %ds后补单" % ceili(refill_timers[slot_idx])
	var held: int = run.bag.held()
	var meal_name: String = run.bag.label(int(order.meal_id))
	if held == int(order.meal_id):
		if not _matches_portions(order):
			return "份数不符 · 手持 %s / 订单 %s" % [format_need(run.bag.held_need(), true), format_need(order.need, true)]
		return "交付订单 · %s (+%d点)" % [meal_name, int(order.order_price)]
	if legacy(order):
		return "旧单 · 对纸牌投料 · 缺 "+format_need(missing_for(order),true)
	var mark := "★ " if int(order.uid) == selected_uid else ""
	return "%s%s (%s·%d点)" % [mark, meal_name, format_need(order.need, true), int(order.order_price)]


func menu_subtitle() -> String:
	if is_ready():
		return "成品 · "+Heat.label(ready_meal_id,batch_heat)
	if is_cooking():
		return "正在烤制 %s · 剩余 %.1f 秒"%[batch_label(),cook_remaining()]
	return "自由料理 · 放满三格自动点火 · 瞄准单件按 E 取回 · 空手按 E 看订单"


func menu_choices() -> Array:
	ensure_orders(false)
	var rows: Array = []
	for uid in run.bag.claw_rack:
		rows.append(["取回洞窟蟹钳 #%d"%uid,"架边暂存","grill_claw_%d"%uid])
	if ready_meal_id > 0:
		rows.append(["取出成品 · %s" % Heat.label(ready_meal_id,batch_heat), "微毒 · 不接单" if ready_meal_id==I.MEAL_ODD else "交单 %d 点 / 兔子教练 %d 点" % [order_price_for(ready_meal_id), base_price_for(ready_meal_id)], "grill_claim"])
	elif cooking_meal_id > 0:
		rows.append(["烤制进行中 · %s" % batch_label(), "剩余 %.1f 秒" % cook_remaining(), "info"])
	for i in MAX_ORDERS:
		var order := orders[i]
		if order.is_empty():
			rows.append(["订单槽 %d · 补单冷却中" % (i + 1), "剩余 %d 秒" % ceili(refill_timers[i]), "info"])
		else:
			var is_sel := int(order.uid) == selected_uid
			var prefix := ("★ " if is_sel else "")+("旧单 · " if legacy(order) else "")
			var meal_name: String = run.bag.label(int(order.meal_id))
			rows.append([
				"%s订单 #%d · %s" % [prefix, int(order.uid), meal_name],
				"%s · 交单 %d 点" % [format_need(order.need, true), int(order.order_price)],
				"grill_select_%d" % i,
			])
	if not pending.is_empty():
		var first: Dictionary = pending.front()
		var serial := " #%d"%first.uid if first.uid else ""
		rows.append(["领回 · "+run.bag.label(int(first.id))+serial,"架边待领 %d 件"%pending.size(),"grill_reclaim"])
	if not staged_items.is_empty():
		for i in staged_items.size():
			rows.append(["取回 · "+Heat.label(staged_items[i],stage_heat(i)),"保留其余食材","grill_piece_%d_%d"%[stage_revision,i]])
		rows.append(["取消备料并退回食材", "退回 %d 件已投食材" % staged_items.size(), "grill_cancel_stage"])
	for i in MAX_ORDERS:
		if not orders[i].is_empty():
			rows.append(["取消订单 #%d（20 秒后补新单）" % int(orders[i].uid), run.bag.label(int(orders[i].meal_id)), "grill_cancel_order_%d" % i])
	rows.append(["关闭订单板", "", "resume"])
	return rows


func apply_menu(cmd: String) -> bool:
	if cmd=="grill_reclaim":
		reclaim()
		run._close()
		return true
	if cmd.begins_with("grill_piece_"):
		var key := cmd.split("_")
		if key.size()==4 and take_ingredient(int(key[3]),int(key[2])):
			run._close()
		return true
	if cmd.begins_with("grill_claw_"):
		var uid := int(cmd.trim_prefix("grill_claw_"))
		run._close()
		if not run.bag.return_claw(uid):
			run.notice("请腾出一格 · 蟹钳保留在架边")
		return true
	if cmd == "grill_claim":
		claim_ready_meal()
		run._close()
		return true
	if cmd == "grill_cancel_stage":
		cancel_staging(false)
		run.menu("grill", 0)
		return true
	if cmd.begins_with("grill_select_"):
		var slot_idx := int(cmd.right(1))
		select_order(slot_idx, true)
		run.menu("grill", 0)
		return true
	if cmd.begins_with("grill_cancel_order_"):
		var slot_idx := int(cmd.right(1))
		cancel_order(slot_idx)
		run.menu("grill", 0)
		return true
	return false


func serialize() -> Dictionary:
	var clean_orders := []
	for i in MAX_ORDERS:
		var o: Dictionary = orders[i]
		if o.is_empty():
			clean_orders.append({})
		else:
			clean_orders.append({
				"uid": int(o.uid),
				"old": o.get("old",[]).duplicate(true),
				"meal_id": int(o.meal_id),
				"need": (o.need as Dictionary).duplicate(true),
				"base_price": int(o.base_price),
				"order_price": int(o.order_price),
			})
	return {
		"next_uid": next_uid,
		"orders": clean_orders,
		"refill_timers": [refill_timers[0], refill_timers[1]],
		"selected_uid": selected_uid,
		"staged_items": Array(staged_items),
		"staged_heat": range(staged_items.size()).map(stage_heat),
		"staged_slots": Array(staged_slots),
		"staged_uid": Array(staged_uid),
		"pending": pending.duplicate(true),
		"batch_heat": batch_heat,
		"cooking_meal_id": cooking_meal_id,
		"cook_elapsed": cook_elapsed,
		"ready_meal_id": ready_meal_id,
		"batch_need": batch_need.duplicate(),
	}


func deserialize(raw: Dictionary) -> void:
	reset_state(false)
	if raw.is_empty():
		if run != null and run.state.level() >= 1:
			ensure_orders(false)
		return
	next_uid = maxi(1, int(raw.get("next_uid", 1)))
	var raw_orders = raw.get("orders", [])
	if raw_orders is Array:
		for i in mini(MAX_ORDERS, raw_orders.size()):
			var entry = raw_orders[i]
			if entry is Dictionary and not entry.is_empty() and RECIPES.has(int(entry.get("meal_id", 0))):
				var meal_id := int(entry.get("meal_id", 0))
				var raw_need = entry.get("need", {})
				var need := {}
				if raw_need is Dictionary:
					for cat: String in CATEGORY_ORDER:
						var n := int(raw_need.get(cat, 0))
						if n > 0:
							need[cat] = n
				if not need.is_empty():
					var uid := maxi(1, int(entry.get("uid", next_uid)))
					next_uid = maxi(next_uid, uid + 1)
					var base := int(entry.get("base_price", base_price_for(meal_id)))
					var op := int(entry.get("order_price", roundi(float(base) * ORDER_MULTIPLIER)))
					orders[i] = {"uid": uid, "meal_id": meal_id, "need": need, "base_price": base, "order_price": op,"old":entry.get("old",[]).duplicate(true)}
	var raw_timers = raw.get("refill_timers", [])
	if raw_timers is Array:
		for i in mini(MAX_ORDERS, raw_timers.size()):
			refill_timers[i] = maxf(0.0, float(raw_timers[i]))
	selected_uid = maxi(0, int(raw.get("selected_uid", 0)))
	var raw_staged = raw.get("staged_items", [])
	if raw_staged is Array:
		for raw_id in raw_staged:
			var id := int(raw_id)
			if id > 0 and id < Items.KEYS.size():
				staged_items.append(id)
				var grades: Array = raw.get("staged_heat",[])
				var i := staged_heat.size()
				staged_heat.append(Heat.level(id,int(grades[i]) if i<grades.size() else 0))
				staged_slots.append(int(raw.staged_slots[i]) if raw.has("staged_slots") else i)
				staged_uid.append(int(raw.staged_uid[i]) if raw.has("staged_uid") else 0)
	for row in raw.get("pending",[]):
		pending.append({"id":int(row.id),"uid":int(row.uid)})
	if not raw.has("staged_slots") and not staged_items.is_empty():
		var order := target_order()
		if legacy(order):
			for i in staged_items.size():
				order.old.append([staged_items[i],stage_heat(i)])
			clear_ingredients()
	var cm := int(raw.get("cooking_meal_id", 0))
	if RECIPES.has(cm) or cm==I.MEAL_ODD:
		cooking_meal_id = cm
		cook_elapsed = clampf(float(raw.get("cook_elapsed", 0.0)), 0.0, COOK_SECONDS)
	var rm := int(raw.get("ready_meal_id", 0))
	if (RECIPES.has(rm) or rm==I.MEAL_ODD) and cooking_meal_id == 0:
		ready_meal_id = rm
	if is_cooking() or is_ready():
		batch_heat = Heat.level(maxi(cooking_meal_id,ready_meal_id),int(raw.get("batch_heat",0)))
		if is_ready():
			clear_ingredients()
		var raw_need = raw.get("batch_need", {})
		if raw_need is Dictionary:
			for cat: String in CATEGORY_ORDER:
				var n := int(raw_need.get(cat, 0))
				if n > 0:
					batch_need[cat] = n
	if run != null and run.state.level() >= 1:
		ensure_orders(false)
	elif selected_uid > 0 and slot_for_uid(selected_uid) < 0:
		selected_uid = 0


func sync_to_state(commit := false) -> void:
	if run == null:
		return
	run.state.cooking = serialize()
	if commit:
		run.state.commit()


func load_from_state() -> void:
	if run == null:
		return
	deserialize(run.state.cooking)
	if camp != null:
		camp.refresh_cooking_visuals()
