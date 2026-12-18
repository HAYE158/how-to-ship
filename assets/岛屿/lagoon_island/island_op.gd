extends RefCounted
## Minimal isolated OP test mode (Work Order 07 §04).
## Entering OP immediately detaches state.path so normal saves are never overwritten.
const Items := preload("res://scripts/prototype/shore_items.gd")
const Canoe := preload("res://scripts/vehicles/canoe.gd")
const I := Items.Id
const HP_STEPS := [100.0, 70.0, 40.0, 15.0]
const HUNGER_STEPS := [100.0, 51.0, 50.0, 49.0, 25.0]
const DEEP_START := Vector3(16.0, 0.16, 61.0)
var run
var active := false
var last_preset := ""


func setup(host) -> void:
	run = host


func enable() -> void:
	if active:
		return
	active = true
	run.state.path = ""
	run.island_event.emit(&"op_enabled", {})


func menu_choices() -> Array:
	var boat: Canoe = run.skiff.boat
	var hull_txt: String = "已沉没" if boat.sunk else "%d/%d" % [ceili(boat.hull), roundi(boat.max_hull)]
	var reset_label: String = last_preset if last_preset != "" else "先选起点"
	return [
		["起点 1 · 船已解锁", "栈桥试船 · 满耐久木舟", "op_boat"],
		["起点 2 · 钳将军出场前", "夜岸 + 潮汐之印已装饵", "op_crab"],
		["起点 3 · 深海开战前", "深海甲板 · 正式竿 + 手枪", "op_shark"],
		["起点 4 · 小屋吊装前", "营地持钥匙 · E 触发空投", "op_cabin"],
		["起点 5 · 烤架有食材", "1 级烤架前 · 备齐海陆食材", "op_grill"],
		["调节生命值", "当前 %d / 100" % ceili(run.life.health), "op_hp"],
		["调节饱食度", "当前 %d / 100（100/51/50/49/25）" % ceili(run.life.hunger), "op_hunger"],
		["模拟咬船 (-30 耐久)", "木舟 " + hull_txt, "op_bite"],
		["击沉木舟 (耐久归 0)", "测沉船落水与栈桥重召", "op_sink"],
		["重置当前 OP 情境", reset_label, "op_reset"],
	]


func apply(cmd: String) -> bool:
	enable()
	match cmd:
		"op_boat":
			_preset_boat()
			return true
		"op_crab":
			_preset_crab()
			return true
		"op_shark":
			_preset_shark()
			return true
		"op_cabin":
			_preset_cabin()
			return true
		"op_grill":
			_preset_grill()
			return true
		"op_hp":
			_cycle_hp()
			return true
		"op_hunger":
			_cycle_hunger()
			return true
		"op_bite":
			_simulate_bite(Canoe.BITE_HEAVY_DAMAGE)
			return true
		"op_sink":
			_simulate_sink()
			return true
		"op_reset":
			if last_preset != "":
				return apply(last_preset)
			run.notice("请先选择一个 OP 测试起点")
			return true
	return false


func _clear_runtime() -> void:
	if run.duel.kind >= 0:
		run.duel.clear()
	run.tides._finish()
	run.angling.reset()
	run.bag.throwing = -1.0
	run.bag.overflow = 0
	run.rest = -1
	run.ride = false
	run.board.hide()
	run.breath = 10.0
	run.fauna.clear_status()
	if run.cut >= 0.0:
		if run.rotor_sound:
			run.rotor_sound.queue_free()
			run.rotor_sound = null
		if is_instance_valid(run.copter):
			run.copter.queue_free()
			run.copter = null
		for rope in run.camp.ropes:
			if is_instance_valid(rope):
				rope.queue_free()
		run.camp.ropes.clear()
		run.cut = -1.0
	if run.revival > 0.0:
		run.revival = 0.0
		if is_instance_valid(run.ragdoll):
			run.ragdoll.finish()
			run.ragdoll = null
	for drop in run.bag.drops.duplicate():
		if is_instance_valid(drop.node):
			drop.node.queue_free()
	run.bag.drops.clear()
	for fish in run.angling.creatures.duplicate():
		run.angling._remove(fish)
	run.skiff.leave(true)
	run.skiff.boat.restore_hull(true)
	run.state.boat_hull = run.skiff.boat.hull
	run.state.boat_sunk = false
	run.life.health = 100.0
	run.life.hunger = 80.0
	run.life.equip(-1)
	run.sidearm.reset_mag()
	if run.camp != null and run.camp.cooking != null:
		run.camp.cooking.reset_state(false)


func _set_camp_level(lv: int) -> void:
	run.data.key = run.State.Key.USED if lv >= 1 else run.State.Key.NONE
	run.lodge.visible = lv >= 1
	run.lodge.collision_layer = 1 if lv >= 1 else 0
	run.lodge.position = run.HUT
	run.key_model.visible = false
	run.token.visible = false
	run.data.receipt = false
	if lv >= 1 and run.animals.is_empty():
		run._wildlife()


func _set_hotbar(ids: Array, equip_idx := 0) -> void:
	run.bag.slots.assign(ids)
	run.bag.overflow = 0
	run.bag.sync()
	run.life.equip(equip_idx)


func _preset_boat() -> void:
	last_preset = "op_boat"
	_clear_runtime()
	_set_camp_level(1)
	run.state.crab_won = true
	run.data.pole = true
	run.data.melee = 0
	run.data.sidearm = true
	run.data.rod = true
	run.data.boat = true
	run.data.pass = false
	run.data.charm = true
	run.data.points = 40
	_set_hotbar([I.ROD, I.FIELD_KNIFE, I.PISTOL, I.CRAB], 0)
	run.camp.refresh()
	run.travel(2)
	run.life.equip(0)
	run.notice("OP 起点 1 · 船已解锁（栈桥试船）", 2.4)


func _preset_crab() -> void:
	last_preset = "op_crab"
	_clear_runtime()
	_set_camp_level(1)
	run.state.crab_won = false
	run.data.pole = true
	run.data.melee = 0
	run.data.sidearm = true
	run.data.rod = true
	run.data.boat = false
	run.data.pass = false
	run.data.points = 40
	run.bag.bait.items.fill(0)
	run.bag.bait.counts.fill(0)
	run.bag.bait.add(I.TIDE_SEAL)
	run.bag.bait.active = run.bag.bait.items.find(I.TIDE_SEAL)
	_set_hotbar([I.ROD, I.FIELD_KNIFE, I.PISTOL, 0], 0)
	run.map.trails.time = 124.0
	run.map.trails._update_day()
	run.state.last_night = run.map.trails.day
	run.camp.refresh()
	run.travel(2)
	run.cam.look_at(Vector3(28.5, 0.07, 15.3))
	run.life.equip(0)
	run.notice("OP 起点 2 · 钳将军出场前（已装潮汐之印）", 2.4)


func _preset_shark() -> void:
	last_preset = "op_shark"
	_clear_runtime()
	_set_camp_level(1)
	run.state.crab_won = true
	run.data.pole = true
	run.data.melee = 0
	run.data.sidearm = true
	run.data.rod = true
	run.data.boat = true
	run.data.charm = true
	run.data.pass = false
	run.data.points = 40
	run.bag.bait.active = -1
	_set_hotbar([I.ROD, I.FIELD_KNIFE, I.PISTOL, I.BERRY], 0)
	run.camp.refresh()
	run._close()
	var boat: Canoe = run.skiff.boat
	boat.global_position = DEEP_START
	boat.rotation = Vector3(0.0, PI, 0.0)
	boat.linear_velocity = Vector3.ZERO
	boat.angular_velocity = Vector3.ZERO
	run.skiff.board_onto_deck(boat.boarding.global_position)
	run.cam.position = run.body.position + Vector3.UP * 1.62
	run.cam.look_at(DEEP_START + Vector3(0.0, 0.0, 12.0))
	run.life.equip(0)
	run.notice("OP 起点 3 · 深海开战前（持正式竿左键抛竿引鲨）", 2.6)


func _preset_cabin() -> void:
	last_preset = "op_cabin"
	_clear_runtime()
	_set_camp_level(0)
	run.data.key = run.State.Key.HELD
	run.state.crab_won = false
	run.data.pole = true
	run.data.melee = 0
	run.data.sidearm = false
	run.data.rod = false
	run.data.boat = false
	run.data.pass = false
	run.data.points = 30
	_set_hotbar([I.ROD, I.FIELD_KNIFE, 0, 0], 0)
	run.camp.refresh()
	run.travel(8)
	run.notice("OP 起点 4 · 小屋吊装前（对准地基按 E 空投）", 2.6)


func _preset_grill() -> void:
	last_preset = "op_grill"
	_clear_runtime()
	_set_camp_level(1)
	run.data.pole = true
	run.data.melee = 0
	run.data.sidearm = true
	run.data.rod = true
	run.data.points = 50
	_set_hotbar([I.BERRY, I.CRAB, I.LOBSTER, I.RABBIT], 0)
	run.camp.cooking.reset_state(false)
	# Pre-load two same-name different-ratio orders so testers can verify §06 immediately.
	run.camp.cooking.spawn_order(0, I.MEAL_FRUIT_SEAFOOD, {"fruit": 1, "seafood": 2}, false)
	run.camp.cooking.spawn_order(1, I.MEAL_FRUIT_SEAFOOD, {"fruit": 2, "seafood": 1}, false)
	run.camp.refresh()
	run.travel(8)
	var grill_pos: Vector3 = run.camp.fixtures.to_global(Vector3(-2.46, 0.08, -0.68))
	var stand_pos: Vector3 = run.camp.fixtures.to_global(Vector3(-2.46, 0.10, 1.05))
	stand_pos.y = run.floor_at(stand_pos) + 0.05
	var extra_spot: Vector3 = run.camp.fixtures.to_global(Vector3(-1.65, 0.12, 0.45))
	extra_spot.y = run.floor_at(extra_spot) + 0.08
	run.bag.spawn(I.COCONUT, extra_spot)
	run.bag.spawn(I.TREE_FRUIT, extra_spot + Vector3(0.55, 0.0, 0.0))
	run.body.position = stand_pos
	run.cam.position = stand_pos + Vector3.UP * 1.62
	run.cam.look_at(grill_pos + Vector3.UP * 0.95)
	run.life.equip(0)
	run.notice("OP 起点 5 · 烤架前已备齐同名异配双单与水果/海鲜/肉类", 2.8)


func _cycle_hp() -> void:
	var cur: float = run.life.health
	var next_val: float = HP_STEPS[0]
	for i in HP_STEPS.size():
		if absf(cur - HP_STEPS[i]) < 1.5:
			next_val = HP_STEPS[(i + 1) % HP_STEPS.size()]
			break
		elif cur > HP_STEPS[i]:
			next_val = HP_STEPS[i]
			break
	run.life.health = next_val
	run.notice("OP · 生命值设为 %d" % roundi(next_val), 1.6)
	if run.page == "op":
		run.menu("op", run.index)


func _cycle_hunger() -> void:
	var cur: float = run.life.hunger
	var next_val: float = HUNGER_STEPS[0]
	for i in HUNGER_STEPS.size():
		if absf(cur - HUNGER_STEPS[i]) < 0.8:
			next_val = HUNGER_STEPS[(i + 1) % HUNGER_STEPS.size()]
			break
		elif cur > HUNGER_STEPS[i]:
			next_val = HUNGER_STEPS[i]
			break
	run.life.hunger = next_val
	run.notice("OP · 饱食度设为 %d" % roundi(next_val), 1.6)
	if run.page == "op":
		run.menu("op", run.index)


func _simulate_bite(amount: float) -> void:
	if not run.data.boat:
		run.notice("当前未解锁木舟，请先切到「起点 1」或「起点 3」")
		return
	if run.skiff.boat.sunk:
		run.notice("木舟已沉没，请回栈桥按 E 重召或重置情境")
		return
	var sank: bool = run.damage_boat(amount, "op_bite")
	if sank:
		run._close()
	elif run.page == "op":
		run.menu("op", run.index)


func _simulate_sink() -> void:
	if not run.data.boat:
		run.notice("当前未解锁木舟，请先切到「起点 1」或「起点 3」")
		return
	if run.skiff.boat.sunk:
		run.notice("木舟已处于沉没状态")
		return
	run.damage_boat(maxf(run.skiff.boat.hull, 1.0), "op_sink")
	run._close()
