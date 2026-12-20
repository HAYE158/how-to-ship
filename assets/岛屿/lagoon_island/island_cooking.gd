extends RefCounted
## Work Order 07 §06: level-1 grill order board, category-ratio staging,
## 10-second unattended cooking, clothesline 1.5x delivery, and save persistence.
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
			{"fruit": 1, "meat": 1},
		],
	},
	I.MEAL_FRUIT_SEAFOOD: {
		"meal_id": I.MEAL_FRUIT_SEAFOOD,
		"name": "水果海鲜大餐",
		"base_price": 28,
		"variants": [
			{"fruit": 1, "seafood": 2},
			{"fruit": 2, "seafood": 1},
			{"fruit": 2, "seafood": 2},
		],
	},
	I.MEAL_FRUIT_FEAST: {
		"meal_id": I.MEAL_FRUIT_FEAST,
		"name": "水果大餐",
		"base_price": 18,
		"variants": [
			{"fruit": 2},
			{"fruit": 3},
		],
	},
	I.MEAL_MEAT_BBQ: {
		"meal_id": I.MEAL_MEAT_BBQ,
		"name": "肉类烧烤",
		"base_price": 30,
		"variants": [
			{"meat": 2},
			{"meat": 3},
		],
	},
}
const RECIPE_IDS := [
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
var staged_items: Array[int] = []
var cooking_meal_id := 0
var cook_elapsed := 0.0
var ready_meal_id := 0
# Immutable from the final ingredient through pickup, even if the ticket is replaced.
var batch_need := {}
var _quote_cursor := -1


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
	staged_items.clear()
	cooking_meal_id = 0
	cook_elapsed = 0.0
	ready_meal_id = 0
	batch_need = {}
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
		var cat := String(Items.ingredient_category(id))
		if counts.has(cat):
			counts[cat] = int(counts[cat]) + 1
	return counts


func missing_for(order: Dictionary) -> Dictionary:
	var out := {}
	if order.is_empty():
		return out
	var need: Dictionary = order.get("need", {})
	var have := staged_counts()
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
	if meal_id <= 0 or not RECIPES.has(meal_id):
		meal_id = RECIPE_IDS[rng.randi() % RECIPE_IDS.size()]
	if chosen_need.is_empty():
		var variants: Array = RECIPES[meal_id].variants
		var candidates: Array[Dictionary] = []
		for v: Dictionary in variants:
			var probe := {"meal_id": meal_id, "need": v}
			if not _same_spec(probe, other):
				candidates.append(v)
		if candidates.is_empty():
			chosen_need = (variants[0] as Dictionary).duplicate(true)
		else:
			chosen_need = candidates[rng.randi() % candidates.size()].duplicate(true)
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
	var dirty := false
	for i in MAX_ORDERS:
		if orders[i].is_empty():
			if refill_timers[i] > 0.0:
				refill_timers[i] = maxf(0.0, refill_timers[i] - dt)
				if refill_timers[i] <= 0.0:
					spawn_order(i, 0, {}, false)
					dirty = true
			else:
				spawn_order(i, 0, {}, false)
				dirty = true
	if cooking_meal_id > 0:
		cook_elapsed += dt
		if cook_elapsed >= COOK_SECONDS:
			ready_meal_id = cooking_meal_id
			cooking_meal_id = 0
			cook_elapsed = 0.0
			staged_items.clear()
			dirty = true
			for uid in run.bag.claw_rack.duplicate():
				if not run.bag.return_claw(uid,false):
					break
			run.tone(860, 0.24)
			run.notice("烤架大餐完成 · %s（前往烤架取菜）" % run.bag.label(ready_meal_id), 2.8)
			run.island_event.emit(&"grill_ready", {"meal_id": ready_meal_id})
	if dirty:
		sync_to_state(true)
		if camp != null:
			camp.refresh_cooking_visuals()
		if run.page == "grill":
			run.menu("grill", 0)
	elif cooking_meal_id > 0 and run.page == "grill":
		run.subtitle = menu_subtitle()
		run.choices = menu_choices()


func select_order(slot_idx: int, notify := true) -> bool:
	var order := order_at(slot_idx)
	if order.is_empty():
		if notify:
			run.notice("该订单位正在补单（约 %d 秒）" % ceili(refill_timers[slot_idx]))
		return false
	if cooking_meal_id > 0:
		if notify:
			run.notice("烤架正在烤制 %s，完成后可切换" % run.bag.label(cooking_meal_id))
		return false
	if ready_meal_id > 0:
		if notify:
			run.notice("请先取走烤架上的 %s" % run.bag.label(ready_meal_id))
		return false
	if int(order.uid) == selected_uid:
		if notify:
			var miss := missing_for(order)
			run.notice("当前订单 · %s（还缺 %s）" % [run.bag.label(int(order.meal_id)), format_need(miss)])
		return true
	if not staged_items.is_empty():
		_refund_staging()
	selected_uid = int(order.uid)
	_commit_transfer()
	if camp != null:
		camp.refresh_cooking_visuals()
	if notify:
		run.notice("选定订单 · %s（%s · 交单 %d 点）" % [run.bag.label(int(order.meal_id)), format_need(order.need), int(order.order_price)])
	return true


func stage_held_ingredient() -> bool:
	ensure_orders(false)
	if ready_meal_id > 0:
		return claim_ready_meal()
	if cooking_meal_id > 0:
		run.notice("烤制中 · %s（剩余 %.1f 秒）" % [run.bag.label(cooking_meal_id), cook_remaining()])
		return false
	var order := target_order()
	if order.is_empty():
		run.notice("当前暂无订单，请稍候补单")
		return false
	var held: int = run.bag.held()
	var cat := String(Items.ingredient_category(held))
	var miss := missing_for(order)
	if cat.is_empty():
		run.notice("需要生食材 · 还缺 %s" % format_need(miss))
		return false
	var need: Dictionary = order.need
	if int(need.get(cat, 0)) <= 0:
		run.notice("%s 不需要%s · 还缺 %s" % [run.bag.label(int(order.meal_id)), CATEGORY_LABELS[cat], format_need(miss)])
		return false
	if int(miss.get(cat, 0)) <= 0:
		run.notice("该单%s已放够 · 还缺 %s" % [CATEGORY_LABELS[cat], format_need(miss)])
		return false
	var taken: int = run.bag.take()
	if taken <= 0:
		return false
	staged_items.append(taken)
	var after_miss := missing_for(order)
	if after_miss.is_empty():
		batch_need = order.need.duplicate()
		cooking_meal_id = int(order.meal_id)
		cook_elapsed = 0.0
		staged_items.clear()
		run.tone(720, 0.22)
		run.notice("开始烤制 · %s（10 秒，可自由离开）" % run.bag.label(cooking_meal_id), 2.4)
		run.island_event.emit(&"grill_started", {"meal_id": cooking_meal_id, "order_uid": int(order.uid)})
	else:
		run.tone(660, 0.14)
		run.notice("已放入 %s · 还缺 %s" % [run.bag.label(taken), format_need(after_miss)], 2.0)
	_commit_transfer()
	if camp != null:
		camp.refresh_cooking_visuals()
	return true


func _commit_transfer() -> void:
	# Persist one complete transition so the backup is also a valid gameplay state.
	sync_to_state(false)
	run.bag.sync(true)


func _refund_staging() -> void:
	var origin: Vector3 = camp.grill_world_pos() + Vector3.UP * 0.2 if camp != null else run.body.position
	for id: int in staged_items:
		if not run.bag.can_receive(id) or not run.bag.insert_item(id):
			run.bag.spawn(id, origin)
	staged_items.clear()


func cancel_staging(silent := false) -> bool:
	if cooking_meal_id > 0:
		if not silent:
			run.notice("烤制已开始，无法退回食材")
		return false
	if staged_items.is_empty():
		if not silent:
			run.notice("烤架上还没有放入食材")
		return false
	_refund_staging()
	_commit_transfer()
	if camp != null:
		camp.refresh_cooking_visuals()
	if not silent:
		run.tone(480, 0.14)
		run.notice("已取消备料，食材已退回")
	return true


func claim_ready_meal() -> bool:
	if ready_meal_id <= 0:
		return false
	if not run.bag.can_receive(ready_meal_id):
		run.notice("物品栏和双手已满，成品暂留烤架上", 2.4)
		run.life.blocked = 0.44
		return false
	var meal_id := ready_meal_id
	if not run.bag.insert_item(meal_id, batch_need):
		return false
	ready_meal_id = 0
	batch_need = {}
	_commit_transfer()
	if camp != null:
		camp.refresh_cooking_visuals()
	run.tone(820, 0.22)
	run.notice("已取出 · %s（夹单绳交付 1.5 倍 / 抛给白耳朵原价 / 左键食用）" % run.bag.label(meal_id), 2.8)
	run.island_event.emit(&"grill_claimed", {"meal_id": meal_id})
	return true


func interact_grill() -> void:
	if run.bag.held_claw():
		run.bag.store_claw()
		return
	ensure_orders(false)
	if ready_meal_id > 0:
		claim_ready_meal()
		return
	if cooking_meal_id > 0:
		run.menu("grill")
		return
	var held: int = run.bag.held()
	if held == 0:
		run.menu("grill")
		return
	var order := target_order()
	var cat := String(Items.ingredient_category(held))
	if not order.is_empty() and not cat.is_empty():
		stage_held_ingredient()
		return
	if not order.is_empty():
		var miss := missing_for(order)
		run.notice("需要生食材 · 还缺 %s（空手按 E 开订单板）" % format_need(miss), 2.4)
		return
	run.menu("grill")


func interact_ticket(slot_idx: int) -> void:
	ensure_orders(false)
	var order := order_at(slot_idx)
	if order.is_empty():
		run.notice("夹单绳正在补单（剩余 %d 秒）" % ceili(refill_timers[slot_idx]))
		return
	var held: int = run.bag.held()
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
	run.data.points += gain
	run.data.earned += gain
	orders[slot_idx] = {}
	refill_timers[slot_idx] = REFILL_SECONDS
	if selected_uid == uid:
		if not staged_items.is_empty():
			_refund_staging()
		selected_uid = 0
		target_order()
	_commit_transfer()
	if camp != null:
		camp.refresh_cooking_visuals()
	run.tone(940, 0.34)
	run.notice("订单交付 · %s  +%d 点（1.5 倍）" % [run.bag.label(taken), gain], 2.6)
	run.bag.settled.emit(taken, gain)
	run.island_event.emit(&"order_delivered", {"uid": uid, "meal_id": taken, "points": gain, "slot": slot_idx})
	return true


func cancel_order(slot_idx: int) -> bool:
	var order := order_at(slot_idx)
	if order.is_empty():
		return false
	var uid := int(order.uid)
	if uid == selected_uid and not staged_items.is_empty():
		_refund_staging()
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
	if run.bag.held_claw():
		return "架边暂挂 · 蟹钳 #%d"%run.bag.held_claw()
	if not run.bag.claw_rack.is_empty() and not run.bag.held() and not is_ready():
		return "烤架 · 取回蟹钳 / 查看订单"
	ensure_orders(false)
	if ready_meal_id > 0:
		return "取出烤架成品 · %s" % run.bag.label(ready_meal_id)
	if cooking_meal_id > 0:
		return "烤制中 · %s (%.1fs)" % [run.bag.label(cooking_meal_id), cook_remaining()]
	var order := target_order()
	if order.is_empty():
		return "烤架 · 等待补单"
	var held: int = run.bag.held()
	var cat := String(Items.ingredient_category(held))
	var miss := missing_for(order)
	if not cat.is_empty() and int(miss.get(cat, 0)) > 0:
		return "投入%s · 缺 %s" % [run.bag.label(held), format_need(miss, true)]
	if not staged_items.is_empty():
		return "烤架备料 · 缺 %s" % format_need(miss, true)
	return "烤架订单 · %s" % run.bag.label(int(order.meal_id))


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
	var mark := "★ " if int(order.uid) == selected_uid else ""
	return "%s%s (%s·%d点)" % [mark, meal_name, format_need(order.need, true), int(order.order_price)]


func menu_subtitle() -> String:
	if ready_meal_id > 0:
		return "成品已烤好：%s · 按 E 取出后可对夹单绳交单（1.5倍）或抛给白耳朵（原价）" % run.bag.label(ready_meal_id)
	if cooking_meal_id > 0:
		return "正在烤制 %s · 剩余 %.1f 秒（烤制已开始不可退料，可先离开）" % [run.bag.label(cooking_meal_id), cook_remaining()]
	var order := target_order()
	if order.is_empty():
		return "夹单绳补单中 · 最多同时挂 2 张订单"
	var staged_txt := "无"
	if not staged_items.is_empty():
		var names: Array[String] = []
		for id: int in staged_items:
			names.append(run.bag.label(id))
		staged_txt = "、".join(names)
	return "当前备料：%s（已投：%s / 还缺：%s）" % [run.bag.label(int(order.meal_id)), staged_txt, format_need(missing_for(order))]


func menu_choices() -> Array:
	ensure_orders(false)
	var rows: Array = []
	for uid in run.bag.claw_rack:
		rows.append(["取回洞窟蟹钳 #%d"%uid,"架边暂存","grill_claw_%d"%uid])
	if ready_meal_id > 0:
		rows.append(["取出成品 · %s" % run.bag.label(ready_meal_id), "交单 %d 点 / 白耳朵 %d 点" % [order_price_for(ready_meal_id), base_price_for(ready_meal_id)], "grill_claim"])
	elif cooking_meal_id > 0:
		rows.append(["烤制进行中 · %s" % run.bag.label(cooking_meal_id), "剩余 %.1f 秒（不可退料）" % cook_remaining(), "info"])
	for i in MAX_ORDERS:
		var order := orders[i]
		if order.is_empty():
			rows.append(["订单槽 %d · 补单冷却中" % (i + 1), "剩余 %d 秒" % ceili(refill_timers[i]), "info"])
		else:
			var is_sel := int(order.uid) == selected_uid
			var prefix := "★ " if is_sel else ""
			var meal_name: String = run.bag.label(int(order.meal_id))
			rows.append([
				"%s订单 #%d · %s" % [prefix, int(order.uid), meal_name],
				"%s · 交单 %d 点" % [format_need(order.need, true), int(order.order_price)],
				"grill_select_%d" % i,
			])
	if not staged_items.is_empty() and cooking_meal_id == 0:
		rows.append(["取消备料并退回食材", "退回 %d 件已投食材" % staged_items.size(), "grill_cancel_stage"])
	for i in MAX_ORDERS:
		if not orders[i].is_empty():
			rows.append(["取消订单 #%d（20 秒后补新单）" % int(orders[i].uid), run.bag.label(int(orders[i].meal_id)), "grill_cancel_order_%d" % i])
	rows.append(["关闭订单板", "", "resume"])
	return rows


func apply_menu(cmd: String) -> bool:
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
					orders[i] = {"uid": uid, "meal_id": meal_id, "need": need, "base_price": base, "order_price": op}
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
	var cm := int(raw.get("cooking_meal_id", 0))
	if RECIPES.has(cm):
		cooking_meal_id = cm
		cook_elapsed = clampf(float(raw.get("cook_elapsed", 0.0)), 0.0, COOK_SECONDS)
	var rm := int(raw.get("ready_meal_id", 0))
	if RECIPES.has(rm) and cooking_meal_id == 0:
		ready_meal_id = rm
	if is_cooking() or is_ready():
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
