extends RefCounted
## Minimal isolated OP test mode (Work Order 07 §04).
## Entering OP immediately detaches state.path so normal saves are never overwritten.
const Items := preload("res://scripts/prototype/shore_items.gd")
const Canoe := preload("res://scripts/vehicles/canoe.gd")
const I := Items.Id
const HP_STEPS := [100.0, 70.0, 40.0, 15.0]
const HUNGER_STEPS := [100.0, 51.0, 50.0, 49.0, 25.0]
const DEEP_START := Vector3(16.0, 0.16, 61.0)
const Rehearsal := preload("boss_rehearsal.gd")
const TIME_STAGES := [[10.0, "白昼"], [44.0, "阵雨"], [105.0, "黄昏"], [126.0, "星夜"]]
const PRESET_LABELS := {
	"op_boat": "栈桥试船与钓鱼",
	"op_crab": "夜岸钳将军",
	"op_shark": "深海三头鲨",
	"op_cabin": "小屋吊装前",
	"op_grill": "烤架双单食材",
	"op_campfire": "篝火与枕木休息",
	"op_lore": "树冠信封（手枪）",
	"op_badger_fight": "山巅蜜獾实战",
	"op_claw": "洞湖洞窟蟹钳",
	"op_water": "深海船上环视",
	"op_rescue": "零体力落水自救",
	"op_lowtide": "西岸石拱最低潮",
}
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


func _preset_label() -> String:
	if last_preset == "":
		return "先选起点"
	if last_preset.begins_with("op_play_"):
		var id := last_preset.trim_prefix("op_play_")
		if Rehearsal.MOVES.has(id):
			return "演出 · " + str(Rehearsal.MOVES[id][0])
	return str(PRESET_LABELS.get(last_preset, last_preset))


func _time_label() -> String:
	var sec := fmod(run.map.trails.time, run.map.trails.DAY)
	if sec < 34.0 or sec >= 171.0:
		return "白昼"
	if sec < 62.0:
		return "阵雨"
	if sec < 113.0:
		return "黄昏"
	return "星夜"


func menu_choices() -> Array:
	return [
		["营地与养成", "篝火/枕木 · 吊装 · 烤架 · 碎片", "op_grp_camp"],
		["钓鱼与水域", "栈桥试船 · 洞湖蟹钳 · 环视 · 自救", "op_grp_water"],
		["实战 Boss", "蜜獾 · 钳将军 · 三头鲨", "op_grp_boss"],
		["双 Boss 演出 · 08", "选招 / 循环 / 走位测试", "op_studio"],
		["状态与船只工具", "生命 / 饱食 / 昼夜 / 咬船 / 沉船", "op_grp_tools"],
		["快捷 · 栈桥试船钓鱼", "满耐久木舟 + 竿 / 刀 / 枪 / 蟹", "op_boat"],
		["快捷 · 烤架双单食材", "1 级烤架 · 同名异配 + 食材", "op_grill"],
		["快捷 · 洞湖钓蟹钳", "3 枚潮汐之印 · 直面洞湖", "op_claw"],
		["重置当前 OP 情境", _preset_label(), "op_reset"],
	]


func camp_choices() -> Array:
	return [
		["0 级营地 · 小屋吊装前", "持钥匙 · 对准地基按 E 空投", "op_cabin"],
		["1 级营地 · 烤架双单", "同名异配双单 + 海陆食材", "op_grill"],
		["篝火与枕木休息", "残血 60 + 生食材 · 测坐下与单烤", "op_campfire"],
		["树冠信封 · 手枪击落", "林间树径 + 手枪 · 抬头瞄信封", "op_lore"],
		["返回 OP 主菜单", "", "op_main"],
	]


func water_choices() -> Array:
	return [
		["栈桥 · 船已解锁与岸钓", "满耐久木舟 + 竿 / 刀 / 枪 / 蟹", "op_boat"],
		["洞湖 · 洞窟蟹钳 (E1)", "三枚潮汐之印 · 直面洞湖", "op_claw"],
		["深海 · 船上环视与维修", "70 耐久甲板 · Tab / E 掌舵", "op_water"],
		["船侧 · 零体力落水自救", "空格蹬船 / E 爬回甲板", "op_rescue"],
		["返回 OP 主菜单", "", "op_main"],
	]


func boss_choices() -> Array:
	return [
		["山巅 · 蜜獾实战前", "平台入口 · 棒球棍 / 小刀 / 满血", "op_badger_fight"],
		["夜岸 · 钳将军出场前", "潮汐之印已装饵 + 正式竿 / 手枪", "op_crab"],
		["深海 · 三头鲨开战前", "深海甲板 · 空钩抛竿引鲨", "op_shark"],
		["双 Boss 演出 · 08", "单招循环与走位演练", "op_studio"],
		["返回 OP 主菜单", "", "op_main"],
	]


func tools_choices() -> Array:
	var boat: Canoe = run.skiff.boat
	var hull_txt: String = "已沉没" if boat.sunk else "%d/%d" % [ceili(boat.hull), roundi(boat.max_hull)]
	return [
		["调节生命值", "当前 %d / 100" % ceili(run.life.health), "op_hp"],
		["调节饱食度", "当前 %d / 100（100/51/50/49/25）" % ceili(run.life.hunger), "op_hunger"],
		["切换昼夜 / 天气", "当前：%s" % _time_label(), "op_time"],
		["西岸石拱 · 最低潮", "测退潮废锚碎片⑤", "op_lowtide"],
		["模拟咬船 (-30 耐久)", "木舟 " + hull_txt, "op_bite"],
		["击沉木舟 (耐久归 0)", "测沉船落水与栈桥重召", "op_sink"],
		["返回 OP 主菜单", "", "op_main"],
	]


func apply(cmd: String) -> bool:
	enable()
	if cmd in ["op_main", "op_studio", "op_badger", "op_general", "op_grp_camp", "op_grp_water", "op_grp_boss", "op_grp_tools"]:
		run.menu("op" if cmd=="op_main" else cmd)
		return true
	if cmd.begins_with("op_play_"):
		var id := cmd.trim_prefix("op_play_")
		if Rehearsal.MOVES.has(id):
			_rehearse(id)
			return true
	match cmd:
		"op_water", "op_rescue":
			_preset_water(cmd)
			return true
		"op_claw":
			_preset_claw()
			return true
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
		"op_campfire":
			_preset_campfire()
			return true
		"op_lore":
			_preset_lore()
			return true
		"op_badger_fight":
			_preset_badger_fight()
			return true
		"op_lowtide":
			_preset_lowtide()
			return true
		"op_time":
			_cycle_time()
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
	# Start every preset from the same empty, detached state. Use the slot loader's
	# cleanup for boat, cutscenes, bait, drops and orders instead of keeping two lists.
	run.state.load_save("")
	run._apply_loaded_state(false)
	run.life.hunger = 80.0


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


func _preset_claw() -> void:
	last_preset = "op_claw"
	_clear_runtime()
	_set_camp_level(1)
	run.data.pole = true
	run.bag.bait.add(I.TIDE_SEAL,3)
	_set_hotbar([I.ROD,0,0,0])
	run.camp.refresh()
	run.travel(0)
	var bank := Vector3(-23.4,10.48,-26.)
	run.body.position = bank
	run.cam.position = bank+Vector3.UP*1.62
	run.cam.look_at(Vector3(-30.4,10.04,-26.))
	run.life.equip(0)
	run.notice("洞湖 · 轻点抛竿，咬钩后再点一次收竿",4.)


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
	_set_hotbar([I.ROD, I.FIELD_KNIFE, I.PISTOL, I.BERRY], 0)
	run.camp.refresh()
	run._close()
	var boat: Canoe = run.skiff.boat
	boat.set_saved_pose(DEEP_START, PI)
	run.skiff.board_onto_deck(boat.boarding.global_position)
	run.cam.position = run.body.position + Vector3.UP * 1.62
	run.cam.look_at(DEEP_START + Vector3(0.0, 0.0, 12.0))
	run.life.equip(0)
	run.notice("OP 起点 3 · 深海开战前（持正式竿左键抛竿引鲨）", 2.6)


func _preset_water(cmd: String) -> void:
	_preset_shark()
	last_preset = cmd
	run.life.equip(-1)
	var boat: Canoe = run.skiff.boat
	boat.damage_hull(30., "op")
	if cmd=="op_rescue":
		run.skiff.step_off_deck()
		run.body.position = boat.to_global(Vector3(1.46,-.76,0.))
		run.body.velocity = Vector3.ZERO
		run.water.stamina = 0.
		run.cam.position = run.controls.eye()
		run.cam.look_at(boat.position+Vector3.UP*.58)
		run.notice("零体力  ·  空格蹬船  /  E 爬回甲板",3.)
	else:
		run.cam.look_at(Vector3(3.,-5.,29.))
		run.notice("Tab 切视角  ·  E 就座  ·  离开甲板试蹬水",3.)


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
	run.notice("OP · 烤架前已备齐同名异配双单与水果/海鲜/肉类", 2.8)


func _preset_campfire() -> void:
	last_preset = "op_campfire"
	_clear_runtime()
	_set_camp_level(0)
	run.data.pole = true
	run.data.melee = -1
	run.data.points = 30
	run.life.health = 60.0
	run.life.hunger = 70.0
	_set_hotbar([I.ROD, I.CRAB, I.BERRY, I.RABBIT], 0)
	run.camp.refresh()
	run.travel(0)
	var stand: Vector3 = run.SEATS[0] + Vector3(0.0, 0.2, 1.35)
	stand.y = run.floor_at(stand) + 0.05
	run.body.position = stand
	run.cam.position = stand + Vector3.UP * 1.62
	run.cam.look_at(run.SEATS[0] + Vector3.UP * 0.55)
	run.life.equip(0)
	run.notice("OP · 篝火与枕木（对准枕木按 E 休息，持食材长按 E 烤熟）", 2.8)


func _preset_lore() -> void:
	last_preset = "op_lore"
	_clear_runtime()
	_set_camp_level(1)
	run.data.pole = true
	run.data.melee = 0
	run.data.sidearm = true
	run.data.rod = true
	run.data.points = 40
	_set_hotbar([I.PISTOL, I.ROD, I.FIELD_KNIFE, 0], 0)
	run.camp.refresh()
	run.travel(9)
	if run.lore != null and run.lore.items.has("canopy_letter"):
		var letter_node: Node3D = run.lore.items["canopy_letter"].node
		if is_instance_valid(letter_node):
			run.cam.look_at(letter_node.global_position)
	run.life.equip(0)
	run.notice("OP · 林间树径（抬头用手枪击落无名退学申请信封）", 2.8)


func _preset_badger_fight() -> void:
	last_preset = "op_badger_fight"
	_clear_runtime()
	_set_camp_level(0)
	run.data.pole = true
	run.data.melee = 2
	run.data.dash = true
	run.data.points = 30
	run.life.health = 100.0
	run.life.hunger = 90.0
	_set_hotbar([I.BASEBALL_BAT, I.FIELD_KNIFE, I.BERRY, I.ROD], 0)
	run.camp.refresh()
	run.travel(3)
	run.life.equip(0)
	run.notice("OP · 山巅蜜獾实战（向前走进入平台触发挑战）", 2.8)


func _preset_lowtide() -> void:
	last_preset = "op_lowtide"
	_clear_runtime()
	_set_camp_level(1)
	run.data.pole = true
	run.data.sidearm = true
	run.data.points = 40
	_set_hotbar([I.ROD, I.PISTOL, I.FIELD_KNIFE, 0], 0)
	run.map.trails.time = run.map.trails.TIDE_SECONDS * 0.5
	run.map.trails._update_day()
	run.map.trails._update_tide()
	run.camp.refresh()
	run.travel(6)
	run.cam.look_at(Vector3(-121.0, -0.2, -9.8))
	run.life.equip(0)
	run.notice("OP · 西岸石拱最低潮（可拾取碎片⑤旧考船铁牌）", 2.8)


func _cycle_time() -> void:
	var trails = run.map.trails
	var cur := fmod(trails.time, trails.DAY)
	var next_stage: Array = TIME_STAGES[0]
	for i in TIME_STAGES.size():
		if cur + 1.0 < float(TIME_STAGES[i][0]):
			next_stage = TIME_STAGES[i]
			break
	trails.time = floorf(trails.time / trails.DAY) * trails.DAY + float(next_stage[0])
	trails._update_day()
	trails._update_tide()
	run.notice("OP · 时段切换为 %s" % str(next_stage[1]), 1.6)
	if run.page in ["op", "op_grp_tools"]:
		run.menu(run.page, run.index)


func _rehearse(id: String) -> void:
	_clear_runtime()
	last_preset = "op_play_" + id
	var crab := Rehearsal.is_crab(id)
	var sea := id in ["pool","sea"]
	run.data.melee = 0
	run.data.pole = true
	run.data.dash = true
	run.data.sidearm = crab
	run.data.boat = sea
	_set_hotbar([I.FIELD_KNIFE, I.PISTOL if crab else 0, 0, 0])
	run.travel(4 if crab else 3)
	var at: Vector3 = Vector3(34.1,0.,-1.72) if crab else run.Duel.MOUNTAIN+Vector3(5.85,0.,0.)
	var target: Vector3 = Vector3(42.4,1.47,3.5) if crab else run.Duel.MOUNTAIN+Vector3.UP
	if id in ["wall","bare","ball"]:
		at = run.Duel.MOUNTAIN+Vector3(4.61,0,3.6)
	if id in ["rise","ebb"]:
		at = Vector3(40.,0.,-1.51)
		target = Vector3(35.6,3.32,7.1)
	if id=="seal":
		target.y = 2.37
	if sea:
		run.skiff.boat.set_saved_pose(DEEP_START, PI)
		run.skiff.board_onto_deck(run.skiff.boat.boarding.global_position)
		target = Vector3(24.,1.76,62.)
	else:
		at.y = run.floor_at(at)+.045
		run.body.position = at
	run.cam.position = run.body.position+Vector3.UP*1.62
	run.cam.look_at(target)
	if id in ["meteor","pool"]:
		# Frame the full arc and keep the landing clear of the hotbar.
		run.cam.rotation.x = deg_to_rad(4.)
	elif id=="sea":
		run.cam.look_at(target+Vector3.UP*1.21)
	if crab:
		run.tides.crab = run.art.crab(run.tides,true)
		run.tides.crab.position = target-Vector3.UP
		run.tides.stage = run.tides.Stage.FIGHT
		run.tides.manual = sea
	else:
		run.tides.idle_badger.position = run.Duel.MOUNTAIN
	run._begin(1 if crab else 0)
	run.duel.preview = Rehearsal.new()
	run.duel.add_child(run.duel.preview)
	run.duel.preview.setup(run,id)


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
	if run.page in ["op", "op_grp_tools"]:
		run.menu(run.page, run.index)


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
	if run.page in ["op", "op_grp_tools"]:
		run.menu(run.page, run.index)


func _simulate_bite(amount: float) -> void:
	if not run.data.boat:
		run.notice("当前未解锁木舟，请先切到「栈桥试船钓鱼」或「三头鲨开战前」")
		return
	if run.skiff.boat.sunk:
		run.notice("木舟已沉没，请回栈桥按 E 重召或重置情境")
		return
	var sank: bool = run.damage_boat(amount, "op_bite")
	if sank:
		run._close()
	elif run.page in ["op", "op_grp_tools"]:
		run.menu(run.page, run.index)


func _simulate_sink() -> void:
	if not run.data.boat:
		run.notice("当前未解锁木舟，请先切到「栈桥试船钓鱼」或「三头鲨开战前」")
		return
	if run.skiff.boat.sunk:
		run.notice("木舟已处于沉没状态")
		return
	run.damage_boat(maxf(run.skiff.boat.hull, 1.0), "op_sink")
	run._close()
