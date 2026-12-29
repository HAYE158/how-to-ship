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
const TIME_STAGES := [[10.0, "白昼"], [220.0, "阵雨"], [540.0, "黄昏"], [650.0, "星夜"]]
const COMBAT := {
	"op_live_badger":"山巅蜜獾 · 小刀",
	"op_live_ball":"疯狂弹球 · 空场",
	"op_live_crab":"钳将军 · 岸战",
	"op_live_seal":"借海落印 · 半血",
	"op_live_night":"自然夜潮 · 黎明",
	"op_live_sea":"远海引潮 · 船侧",
	"op_live_lake":"内湖钳将军 · 全程",
	"op_live_lake_cut":"内湖钳将军 · 环浪",
	"op_live_lake_pistol":"内湖 · 破甲钳复战",
}
const DANGER := {
	"op_fox_jump":"狐狸跃扑",
	"op_fox_bite":"狐狸近咬",
	"op_elite":"洞内领地",
	"op_ridge":"山地巡查",
	"op_wound":"受击与低生命",
	"op_sick":"低生命与反胃",
}
const PRESET_LABELS := {
	"op_boat": "栈桥试船与钓鱼",
	"op_crab": "夜岸钳将军",
	"op_shark": "深海三头鲨",
	"op_cabin": "小屋吊装前",
	"op_grill": "烤架双单食材",
	"op_heat": "篝火续烤",
	"op_plate": "焦食入餐",
	"op_free_grill": "三格自由料理",
	"op_gear_grill": "装备混烤",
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
	return COMBAT.get(last_preset,DANGER.get(last_preset,PRESET_LABELS.get(last_preset,last_preset)))


func _time_label() -> String:
	var sec := fmod(run.map.trails.time, run.map.trails.DAY)
	if sec < 160.0 or (sec >= 310. and sec < 485.):
		return "白昼"
	if sec < 310.0:
		return "阵雨"
	if sec < run.map.trails.SUNSET:
		return "黄昏"
	return "星夜"


func menu_choices() -> Array:
	return [
		["营地与养成", "续烤 · 订单 · 休息 · 吊装 · 碎片", "op_grp_camp"],
		["钓鱼与水域", "栈桥试船 · 洞湖蟹钳 · 环视 · 自救", "op_grp_water"],
		["实战 Boss", "蜜獾 · 钳将军 · 三头鲨", "op_grp_boss"],
		["双 Boss 演出 · 08", "选招 / 循环 / 走位测试", "op_studio"],
		["岛上威胁 · 08", "狐狸 / 野外蜜獾 / 受击反馈", "op_grp_danger"],
		["状态与船只工具", "生命 / 饱食 / 昼夜 / 咬船 / 沉船", "op_grp_tools"],
		["快捷 · 栈桥试船钓鱼", "满耐久木舟 + 竿 / 刀 / 枪 / 蟹", "op_boat"],
		["快捷 · 烤架双单食材", "1 级烤架 · 同名异配 + 食材", "op_grill"],
		["快捷 · 洞湖钓蟹钳", "3 枚潮汐之印 · 直面洞湖", "op_claw"],
		["快捷 · 内湖钳将军", "滑板 + 蟹钳 · 满血开战", "op_live_lake"],
		["快捷 · 内湖破甲钳复战", "滑板 + 破甲钳手枪 · Z 潮印", "op_live_lake_pistol"],
		["重置当前 OP 情境", _preset_label(), "op_reset"],
	]


func camp_choices() -> Array:
	return [
		["起点 4 · 0 级营地 · 小屋吊装前", "持钥匙 · 对准地基按 E 空投", "op_cabin"],
		["起点 5 · 1 级营地 · 烤架双单", "同名异配双单 + 海陆食材", "op_grill"],
		["篝火与枕木休息", "残血 60 + 生食材 · 测坐下与单烤", "op_campfire"],
		["起点 9 · 篝火续烤", "生果 / 熟透 / 微焦 / 焦透", "op_heat"],
		["起点 10 · 焦食入餐", "两果一肉 · 取料重做", "op_plate"],
		["三格自由料理", "果肉鲜各一 · 换料再烤", "op_free_grill"],
		["装备混烤", "鱼竿 / 手枪 / 刀 / 果", "op_gear_grill"],
		["树冠信封 · 手枪击落", "林间树径 + 手枪 · 抬头瞄信封", "op_lore"],
		["返回 OP 主菜单", "", "op_main"],
	]


func water_choices() -> Array:
	return [
		["起点 1 · 栈桥 · 船已解锁与岸钓", "满耐久木舟 + 竿 / 刀 / 枪 / 蟹", "op_boat"],
		["起点 6 · 洞湖 · 洞窟蟹钳 (E1)", "三枚潮汐之印 · 直面洞湖", "op_claw"],
		["起点 7 · 深海 · 船上环视与维修", "70 耐久 · V 视角 / E 掌舵", "op_water"],
		["起点 8 · 船侧 · 零体力落水自救", "空格蹬船 / E 爬回甲板", "op_rescue"],
		["返回 OP 主菜单", "", "op_main"],
	]


func combat_choices() -> Array:
	var notes := ["随时出刀 · 晕后追击","撞岩 +1 · 碎刺 +2 · 12 分或 10 秒晕","持续射击 · 卡沙打眼","五米外避开 · 接水刃","登岸后打一下 · 反斜杠天亮","甲板手枪 · 跨昼夜",
		"滑板 + 蟹钳 · 满血开战","滑板 + 蟹钳 · 首招环浪","滑板 + 破甲钳手枪 · Z 潮印"]
	var rows := []
	for id in COMBAT:
		rows.append([COMBAT[id],notes[rows.size()],id])
	rows.append(["返回 OP 主菜单","","op_main"])
	return rows


func boss_choices() -> Array:
	return [
		["战斗调校 · 08 F", "小刀 / 手枪 / 半血 / 潮汐", "op_grp_combat"],
		["内湖 · 钳将军大战", "滑板 + 蟹钳 · 按 ] 直试环浪", "op_live_lake"],
		["内湖 · 破甲钳复战", "滑板 + 破甲钳手枪 · Z 潮印", "op_live_lake_pistol"],
		["山巅 · 蜜獾实战前", "平台入口 · 棒球棍 / 小刀 / 满血", "op_badger_fight"],
		["起点 2 · 夜岸 · 钳将军出场前", "潮汐之印已装饵 + 正式竿 / 手枪", "op_crab"],
		["起点 3 · 深海 · 三头鲨迎战", "深海甲板 · 自动迎战", "op_shark"],
		["双 Boss 演出 · 08", "单招循环与走位演练", "op_studio"],
		["返回 OP 主菜单", "", "op_main"],
	]


func danger_choices() -> Array:
	return [
		["狐狸跃扑","瞄准后起跳 · 横移躲开","op_fox_jump"],
		["狐狸近咬","试贴身与咬击间隔","op_fox_bite"],
		["洞内领地","沿岸向前 · 警告后再靠近","op_elite"],
		["山地巡查","洞外坡地 · 刀 / 枪","op_ridge"],
		["受击与低生命","先受一次伤 · 降到 19","op_wound"],
		["低生命与反胃","焦透果实 · V 切视角","op_sick"],
		["切换生命临界值","51 / 50 / 49 / 21 / 20 / 19","op_threshold"],
		["返回 OP 主菜单","","op_main"],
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
	if cmd in COMBAT:
		_preset_combat(cmd)
		return true
	if cmd in DANGER:
		_preset_danger(cmd)
		return true
	if cmd=="op_threshold":
		var levels := [51,50,49,21,20,19]
		var current := levels.find(roundi(run.life.health))
		run.life.health = levels[(current+1)%levels.size()]
		run.life.hunger = 45.
		run.feedback.reset()
		run._close()
		run.notice("OP · 生命 %d · 不触发受击"%run.life.health)
		return true
	if cmd in ["op_grp_combat","op_grp_danger","op_main", "op_studio", "op_badger", "op_general", "op_grp_camp", "op_grp_water", "op_grp_boss", "op_grp_tools"]:
		run.menu("op" if cmd=="op_main" else cmd)
		return true
	if cmd.begins_with("op_play_"):
		var id := cmd.trim_prefix("op_play_")
		if Rehearsal.MOVES.has(id):
			_rehearse(id)
			return true
	match cmd:
		"op_heat","op_plate","op_free_grill","op_gear_grill":
			_preset_heat(cmd)
			return true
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
	run.tide_ready = 0.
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
	if lv >= 1:
		run._wildlife()


func _set_hotbar(ids: Array, equip_idx := 0) -> void:
	run.bag.slots.assign(ids)
	run.bag.sync()
	run.life.equip(equip_idx)


func _preset_combat(cmd: String) -> void:
	_clear_runtime()
	last_preset = cmd
	var badger := cmd in ["op_live_badger","op_live_ball"]
	var sea := cmd=="op_live_sea"
	var pistol_rematch := cmd=="op_live_lake_pistol"
	var lake := pistol_rematch or cmd in ["op_live_lake","op_live_lake_cut"]
	_set_camp_level(0 if badger else 1)
	run.data.melee = 0
	run.data.pole = true
	run.data.dash = true
	run.data.sidearm = not badger
	run.data.boat = true
	var weapon := 0 if badger else 1
	if lake:
		run.data.board = true
		# Use a numbered claw so the encounter keeps it equipped when a pistol is present.
		run.bag.slots.assign([I.ROD,I.FIELD_KNIFE,I.PISTOL,0])
		run.bag.claw_serial = 1
		run.bag.receive(I.TIDE_CLAW,{},run.bag.claw_serial)
		weapon = 3
		if pistol_rematch:
			run.state.crab_won = true
			run.sidearm.set_fitting("charm")
			run.bag.sync(false)
			weapon = run.bag.slots.find(I.PISTOL)
	else:
		_set_hotbar([I.FIELD_KNIFE,0 if badger else I.PISTOL,I.BERRY,I.ROD],weapon)
	run.camp.refresh()
	run.travel(3 if badger else 4)
	run.life.equip(weapon)
	var at: Vector3 = run.Duel.MOUNTAIN+Vector3(5.7,0,0) if badger else Vector3(39.,0.,-1.45)
	var target: Vector3 = run.Duel.MOUNTAIN if badger else Vector3(42.4,0,3.5)
	if cmd=="op_live_night":
		run.map.trails.time = 650.
		run.map.trails._update_day()
		run.state.last_night = -1
		target = run.tides.LAKE
	elif sea:
		run.state.shark_seen = true
		run.skiff.boat.set_saved_pose(DEEP_START,PI)
		run.skiff.board_onto_deck(run.skiff.boat.boarding.global_position)
		target = Vector3(24.,.13,62.)
		run.tides.call_seal(target)
	elif not badger:
		run.tides.manual = true
		run.tides.stage = run.tides.Stage.FIGHT
		run.tides.crab = run.art.crab(run.tides,true)
		if lake:
			# Look west across open lake, away from both the moored boat and the pier.
			at = Vector3(12.,0.,20.)
			target = at+Vector3(-8.5,.13,0.)
		else:
			target.y = run.floor_at(target)
		# These presets skip the cast. Retreat into the water at this encounter.
		run.tides.start = target if lake else run.tides.LAKE
		run.tides.bank = target
		run.tides.crab.position = target
	if not sea:
		at.y = run.water.board_level(at) if lake else run.floor_at(at)+.045
		run.body.position = at
	run.cam.position = run.controls.eye()
	run.cam.look_at(target+Vector3.UP*(2.1 if sea or cmd=="op_live_night" else 1.05))
	if lake:
		run.burst = 0.
		run.last_strike = 0.
		run.body.avatar.rotation.y = run.cam.rotation.y
		run.vehicles.toggle()
		run.water.place_board()
	if not sea and cmd!="op_live_night":
		if badger:
			run.tides.idle_badger.position = target
		run._begin(0 if badger else 1)
		if cmd in ["op_live_ball","op_live_seal"]:
			var d = run.duel
			var before: float = d.hp
			d.hp *= .5
			d.combat.threshold(before)
		elif cmd=="op_live_lake_cut":
			# Skip the transition only for the wave drill. Normal AI resumes after the opener.
			var live = run.duel.combat
			run.duel.hp *= .5
			live.half = true
			live.half_count = 1
			live.feinted = true
			live.hand_over("cut")
	if pistol_rematch:
		run.notice("破甲钳复战   /   Z 潮印   /   连打同部位   /   J 重开",3.)
	elif lake:
		var swap := "] 直试环浪" if cmd=="op_live_lake" else "[ 满血开战"
		run.notice("内湖钳将军   /   J 重开   /   "+swap,3.)
	elif cmd=="op_live_night":
		run.notice("上岸后攻击挑衅   /   反斜杠切黎明   /   J 重开",5.)
	else:
		run.notice("实战 · J 重开   /   [ ] 换场   /   Ctrl 闪避",3.)


func combat_input(key: int) -> bool:
	if not active or last_preset not in COMBAT:
		return false
	if key==KEY_J:
		return apply(last_preset)
	if key in [KEY_BRACKETLEFT,KEY_BRACKETRIGHT]:
		var ids := COMBAT.keys()
		return apply(ids[posmod(ids.find(last_preset)+(1 if key==KEY_BRACKETRIGHT else -1),ids.size())])
	if key==KEY_BACKSLASH:
		run.map.trails.time = (run.map.trails.day+1)*run.map.trails.DAY
		run.map.trails._update_tide()
		run.map.trails._update_day()
		return true
	return false


func _preset_danger(cmd: String) -> void:
	_clear_runtime()
	last_preset = cmd
	run.travel(0)
	run.life.hunger = 42.
	if cmd in ["op_wound","op_sick"]:
		run.life.health = 29.
		if cmd=="op_wound":
			run.damage(10.,Vector3.ZERO,&"practice")
			run.notice("生命 19  ·  Esc 可减弱受击闪烁",3.)
		else:
			# Keep the border visible after the berry restores its normal health.
			run.life.health = 19.-float(run.Items.FOOD[I.ROAST_BERRY].health)
			run.bag.heat = {"0":4}
			_set_hotbar([I.ROAST_BERRY,0,0,0])
			run.notice("左键吃下焦透浆果  ·  观察反胃和低血叠加",3.)
		run.feedback.tick(0.)
		return
	_set_camp_level(1)
	run.data.pole = true
	run.data.melee = 0
	run.data.sidearm = true
	run.data.rod = true
	_set_hotbar([I.FIELD_KNIFE,I.PISTOL,I.ROD,0],1)
	run.camp.refresh()
	var f = run.fauna
	var site
	var stand: Vector3
	if cmd in ["op_fox_jump","op_fox_bite"]:
		for animal in f._sites:
			if animal.item==I.FOX_MEAT and animal.initial_transform.origin.x>60.:
				site = animal
				break
		if not site:
			return
		f._spawn_site(site,f.now_ms)
		site.home = site.initial_transform.origin
		site.root.position = site.home
		site.aggressor = 1
		site.attack_ready_at = f.now_ms+1300
		site.next_leap = site.attack_ready_at
		f.practice_fox = site
		f.practice_until = site.attack_ready_at
		var jump := cmd=="op_fox_jump"
		for i in 24:
			var toward := Vector3.FORWARD.rotated(Vector3.UP,i*PI/12.)
			stand = site.home+toward*(4.65 if jump else 1.)
			stand.y = run.floor_at(stand)
			if absf(stand.y-site.home.y)<.45 and f._plan_leap(site,f.player_landing(site,stand),f.FOX_RISE):
				break
		f.snap_facing(site,f._heading_of(f._flat_direction(site.home,stand)))
		run.notice("留意落影  ·  横移让狐狸扑空" if jump else "近身追咬  ·  Ctrl 闪避",3.)
	else:
		var key := "west" if cmd=="op_elite" else "west_ridge"
		if not f.elites.dens.has(key):
			return
		site = f.elites.dens[key].site
		stand = site.home+(Vector3(-.88,0,-4.8) if cmd=="op_elite" else Vector3(-4.8,0,0))
		stand.y = run.floor_at(stand)
		f.snap_facing(site,f._heading_of(f._flat_direction(site.home,stand)))
		run.notice("领地边缘  ·  前进试探，后退脱战",3.)
	site.root.show()
	run.body.position = stand+Vector3.UP*.04
	run.cam.position = run.controls.eye()
	run.cam.look_at(site.root.position+Vector3.UP*(1.3 if cmd=="op_fox_jump" else .39))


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
	run.data.boat = true
	run.data.pass = false
	run.data.points = 40
	run.bag.bait.add(I.TIDE_SEAL)
	run.bag.bait.active = run.bag.bait.items.find(I.TIDE_SEAL)
	_set_hotbar([I.ROD, I.FIELD_KNIFE, I.PISTOL, 0], 0)
	run.map.trails.time = 650.0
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
	run.notice("OP 起点 3 · 进入外海自动迎战三头鲨", 2.6)


func _preset_water(cmd: String) -> void:
	_preset_shark()
	run.state.shark_seen = true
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
		run.notice("V 切视角  ·  E 就座  ·  离开甲板试蹬水",3.)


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
	run.data.boat = true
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
	trails.time += fposmod(float(next_stage[0])-cur,trails.DAY)
	trails._update_day()
	trails._update_tide()
	run.notice("OP · 时段切换为 %s" % str(next_stage[1]), 1.6)
	if run.page in ["op", "op_grp_tools"]:
		run.menu(run.page, run.index)


func _preset_heat(cmd: String) -> void:
	_preset_grill()
	last_preset = cmd
	var bag = run.bag
	if cmd in ["op_free_grill","op_gear_grill"]:
		var cooking = run.camp.cooking
		cooking.reset_state(false)
		cooking.spawn_order(0,I.MEAL_ISLAND,{"fruit":1,"meat":1,"seafood":1})
		cooking.spawn_order(1,I.MEAL_SURF_TURF,{"meat":1,"seafood":2})
		if cmd=="op_free_grill":
			_set_hotbar([I.BERRY,I.RABBIT,I.CRAB,I.LOBSTER])
			run.notice("1、2、3 海陆水果大餐 · 抽走果换 4 做海鲜烤肉",4.)
		else:
			_set_hotbar([I.ROD,I.PISTOL,I.FIELD_KNIFE,I.BERRY])
			run.notice("1、2、3 全装备退回 · 换一件为 4 试做奇妙的便当",4.)
		run.camp.refresh()
		run.cam.look_at(run.camp.grill_node.to_global(Vector3(0,1.01,.26)))
	elif cmd=="op_heat":
		run.travel(0)
		bag.heat = {"1":2,"2":3,"3":4}
		_set_hotbar([I.BERRY,I.ROAST_BERRY,I.ROAST_BERRY,I.ROAST_BERRY])
		run.cam.look_at(run.FIRE+Vector3.UP*.51)
		run.notice("松开再烤   ·   3 微焦   /   4 焦透",3.5)
	else:
		var cooking = run.camp.cooking
		cooking.reset_state(false)
		cooking.spawn_order(0,I.MEAL_FRUIT_BBQ,{"fruit":2,"meat":1})
		cooking.spawn_order(1,I.MEAL_FRUIT_BBQ,{"fruit":1,"meat":2})
		bag.heat = {"0":4,"3":1}
		_set_hotbar([I.ROAST_BERRY,I.BERRY,I.RABBIT,I.ROAST_BERRY])
		run.camp.refresh()
		run.cam.look_at(run.camp.grill_node.to_global(Vector3(0,1.01,.26)))
		run.notice("首单两果一肉  ·  1 焦透 / 4 正常熟果，另加 2 和 3",3.5)


func _rehearse(id: String) -> void:
	_clear_runtime()
	last_preset = "op_play_" + id
	var crab := Rehearsal.is_crab(id)
	var sea := id in ["pool","sea"]
	run.data.melee = 0
	run.data.pole = true
	run.data.dash = true
	run.data.sidearm = crab
	run.data.boat = true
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
	run._begin(1 if crab else 0,true)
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
		run.notice("当前未解锁木舟，请先切到「栈桥试船钓鱼」或「三头鲨迎战」")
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
		run.notice("当前未解锁木舟，请先切到「栈桥试船钓鱼」或「三头鲨迎战」")
		return
	if run.skiff.boat.sunk:
		run.notice("木舟已处于沉没状态")
		return
	run.damage_boat(maxf(run.skiff.boat.hull, 1.0), "op_sink")
	run._close()
