extends Node3D
## Work Order 09 B-batch (6 Direction A lore fragments + chart red-ink marks)
## and C-batch (4 silent 0-word visual storytelling props). Zero edits to lagoon.scn terrain.
const BASE_MAT := preload("res://assets/materials/stylized_base.tres")
const TIDE_THRESHOLD := 0.16
const TOTAL_PAGES := 8

const ENTRIES: Array[Dictionary] = [
	{
		"id": "camp_bill",
		"page_idx": 2,
		"chart_num": 1,
		"kind": "bill",
		"category": "考场碎片",
		"title": "科目一 · 学费自筹单",
		"pos": Vector3(39.1, 1.85, -8.8),
		"yaw": -0.55,
		"condition": "always",
		"consumable": false,
		"reward_points": 2,
		"chart_mark": true,
		"sketch": "bill",
		"lines": [
			"「入场余额：0。烤肉换点，概不赊账。」",
			"「备选：水果海鲜大餐，交夹单绳多结半成。」",
			"铅笔小字：上届有人把生蟹塞锅里，复考三次。",
		],
	},
	{
		"id": "pier_marks",
		"page_idx": 3,
		"chart_num": 2,
		"kind": "plaque",
		"category": "考场碎片",
		"title": "第 17 次落水记录",
		"pos": Vector3(35.35, 1.22, 12.1),
		"yaw": -2.3,
		"condition": "always",
		"consumable": false,
		"reward_points": 2,
		"chart_mark": true,
		"sketch": "pier",
		"lines": [
			"柱面歪歪扭扭刻着十七道划痕，旁画翻倒木舟。",
			"「扣分：忘带桨 / 跳水不爬 / 停在礁石上。」",
			"新字迹：落水别慌，游近船边都能爬回来。",
		],
	},
	{
		"id": "badger_board",
		"page_idx": 4,
		"chart_num": 3,
		"kind": "broken_board",
		"category": "考场碎片",
		"title": "科目一 · 近战加试牌",
		"pos": Vector3(-23.2, 23.5, -27.2),
		"yaw": 1.35,
		"condition": "always",
		"consumable": false,
		"reward_points": 3,
		"chart_mark": true,
		"sketch": "board",
		"lines": [
			"「严禁空手挑衅考官助理（蜜獾）。」",
			"「过科只发宿舍钥匙，不退押金，不包搬家。」",
			"背面红漆：钥匙丢了它不认账——别问怎么知道。",
		],
	},
	{
		"id": "cave_note",
		"page_idx": 5,
		"chart_num": 4,
		"kind": "oilcloth",
		"category": "考场碎片",
		"title": "器材部退回便签",
		"pos": Vector3(-25.4, 10.1, -30.6),
		"yaw": 0.4,
		"condition": "always",
		"consumable": true,
		"reward_points": 0,
		"chart_mark": true,
		"sketch": "claw_note",
		"lines": [
			"「谁在洞里撒的潮汐之印？捞出的不是钳将军。」",
			"「这钳子还会喷泡，熊师傅看一眼就锁仓库了。」",
			"批注：先拿去玩吧，别让兔子看见。",
		],
	},
	{
		"id": "arch_anchor",
		"page_idx": 6,
		"chart_num": 5,
		"kind": "copper_plate",
		"category": "考场碎片",
		"title": "旧考船铁牌 · №01",
		"pos": Vector3(-121.0, -0.35, -9.8),
		"yaw": 0.9,
		"condition": "low_tide",
		"consumable": true,
		"reward_points": 0,
		"chart_mark": true,
		"sketch": "plate",
		"lines": [
			"半埋沙里的铜牌盖住船名，只剩一行编号：",
			"「前任领航学员：星期五 · 实操：优秀。」",
			"背面刮掉半截，隐约只留四字：等我回来。",
		],
	},
	{
		"id": "canopy_letter",
		"page_idx": 7,
		"chart_num": 6,
		"kind": "envelope",
		"category": "考场碎片",
		"title": "无名退学申请（未交）",
		"pos": Vector3(30.5, 2.9, -27.2),
		"yaw": 0.25,
		"condition": "shoot_or_pick",
		"consumable": true,
		"reward_points": 5,
		"chart_mark": true,
		"sketch": "envelope",
		"lines": [
			"「教练，你说的及格线到底在哪座岛？」",
			"「打完大螃蟹也没发证，熊师傅还让我买枪。」",
			"炭笔笑脸：算了，这烤鱼挺香。",
		],
	},
]

var run
var root_props: Node3D
var items := {}
var prop_list: Array[Dictionary] = []
var decor_nodes := {}
var _mat_cache := {}
var _hat_node: Node3D
var _hat_base_y := 0.04
var _elapsed := 0.0
var _letter_hang_y := 0.0
var _letter_ground_y := 0.0
var _letter_knocked := false
var _letter_falling := false
var _letter_vel := Vector3.ZERO
var _arch_reacted := false


func setup(host) -> void:
	run = host
	if is_instance_valid(root_props):
		root_props.queue_free()
	root_props = Node3D.new()
	root_props.name = "LoreProps"
	var island: Node3D = run.map.get_node_or_null("Island")
	if island != null:
		island.add_child(root_props)
	else:
		add_child(root_props)
	items.clear()
	prop_list.clear()
	decor_nodes.clear()
	_build_fragments()
	_build_decor()
	sync_from_state()


func _mat(hex: String, rough := 0.86, emission_hex := "", emission_energy := 0.0) -> StandardMaterial3D:
	var key := "%s|%.2f|%s|%.2f" % [hex, rough, emission_hex, emission_energy]
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := BASE_MAT.duplicate() as StandardMaterial3D
	m.albedo_color = Color(hex)
	m.roughness = rough
	if not emission_hex.is_empty():
		m.emission_enabled = true
		m.emission = Color(emission_hex)
		m.emission_energy_multiplier = emission_energy
	_mat_cache[key] = m
	return m


func _box(parent: Node3D, sz: Vector3, pos: Vector3, mat: StandardMaterial3D, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	bm.material = mat
	mi.mesh = bm
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi


func _cyl(parent: Node3D, top_r: float, bot_r: float, h: float, pos: Vector3, mat: StandardMaterial3D, rot := Vector3.ZERO, segs := 10) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = top_r
	cm.bottom_radius = bot_r
	cm.height = h
	cm.radial_segments = segs
	cm.material = mat
	mi.mesh = cm
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi


func _lamp(parent: Node3D, pos: Vector3, hex: String, energy: float, reach: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = Color(hex)
	l.light_energy = energy
	l.omni_range = reach
	parent.add_child(l)
	return l


func _ground_at(hint: Vector3) -> float:
	var space: PhysicsDirectSpaceState3D = run.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(hint + Vector3.UP * 3.5, hint - Vector3.UP * 4.5)
	q.collision_mask = 1
	if is_instance_valid(run.body):
		q.exclude = [run.body.get_rid()]
	var hit: Dictionary = space.intersect_ray(q)
	if not hit.is_empty():
		return float(hit.position.y)
	return hint.y


func _build_fragments() -> void:
	var wood := _mat("7c5331", 0.88)
	var wood_dark := _mat("4d3420", 0.90)
	var paper := _mat("f1e0b8", 0.86)
	var wax := _mat("b8432f", 0.78)
	var oilcloth := _mat("c6b888", 0.84)
	var stone := _mat("556168", 0.90)
	var copper := _mat("6fa08d", 0.79, "8cead6", 0.30)
	for def in ENTRIES:
		var holder := Node3D.new()
		holder.name = "Lore_" + str(def.id)
		var base_hint: Vector3 = def.pos
		var gy := _ground_at(base_hint)
		holder.position = Vector3(base_hint.x, gy, base_hint.z)
		holder.rotation.y = float(def.yaw)
		root_props.add_child(holder)

		var focus_node: Node3D = holder
		var offset := Vector3(0.0, 0.45, 0.0)
		var reach := 3.1
		var glow: OmniLight3D = null

		match str(def.kind):
			"bill":
				_cyl(holder, 0.045, 0.055, 0.98, Vector3(0, 0.49, 0), wood, Vector3.ZERO, 8)
				_box(holder, Vector3(0.46, 0.36, 0.04), Vector3(0, 0.82, 0.04), wood_dark, Vector3(-0.12, 0, 0.04))
				_box(holder, Vector3(0.36, 0.42, 0.015), Vector3(0, 0.78, 0.072), paper, Vector3(-0.12, 0, -0.05))
				_cyl(holder, 0.032, 0.032, 0.018, Vector3(0.0, 0.95, 0.088), wax, Vector3(PI * 0.5, 0, 0), 8)
				offset = Vector3(0, 0.78, 0.06)
			"plaque":
				_cyl(holder, 0.065, 0.075, 1.05, Vector3(0, 0.525, 0), wood_dark, Vector3.ZERO, 8)
				_box(holder, Vector3(0.64, 0.44, 0.06), Vector3(0, 0.86, 0.05), wood, Vector3(-0.08, 0, 0.05))
				# Carved tally strips across plaque face.
				for k in 5:
					_box(holder, Vector3(0.025, 0.18, 0.016), Vector3(-0.18 + k * 0.08, 0.89, 0.085), paper, Vector3(-0.08, 0, 0.08 if k % 2 == 0 else -0.06))
				offset = Vector3(0, 0.84, 0.06)
			"broken_board":
				_cyl(holder, 0.05, 0.06, 1.15, Vector3(-0.22, 0.56, 0), wood_dark, Vector3(0.05, 0, 0.10), 8)
				_cyl(holder, 0.05, 0.06, 0.82, Vector3(0.24, 0.40, 0.05), wood_dark, Vector3(-0.04, 0, -0.18), 8)
				_box(holder, Vector3(0.56, 0.42, 0.055), Vector3(-0.08, 0.86, 0.04), wood, Vector3(0.04, 0.06, -0.14))
				_box(holder, Vector3(0.46, 0.10, 0.018), Vector3(-0.08, 0.88, 0.074), wax, Vector3(0.04, 0.06, 0.14))
				_box(holder, Vector3(0.36, 0.24, 0.05), Vector3(0.26, 0.13, 0.24), wood, Vector3(-1.35, 0.45, 0.1))
				offset = Vector3(0, 0.82, 0.05)
			"oilcloth":
				_box(holder, Vector3(0.38, 0.026, 0.29), Vector3(0, 0.03, 0), oilcloth, Vector3(0, 0.18, 0.02))
				_box(holder, Vector3(0.18, 0.020, 0.22), Vector3(0.04, 0.046, -0.01), paper, Vector3(0.03, -0.12, 0))
				_cyl(holder, 0.055, 0.075, 0.08, Vector3(-0.09, 0.06, 0.06), stone, Vector3(0.08, 0.2, 0.04), 7)
				glow = _lamp(holder, Vector3(0, 0.28, 0), "ffd58a", 0.42, 2.5)
				offset = Vector3(0, 0.12, 0)
				reach = 3.2
			"copper_plate":
				_box(holder, Vector3(0.44, 0.036, 0.28), Vector3(0, 0.045, 0), copper, Vector3(0.14, 0.12, -0.09))
				_box(holder, Vector3(0.30, 0.018, 0.055), Vector3(0, 0.066, 0), _mat("e3c987", 0.78), Vector3(0.14, 0.12, -0.09))
				glow = _lamp(holder, Vector3(0, 0.30, 0), "a5ffe9", 0.55, 2.8)
				offset = Vector3(0, 0.16, 0)
				reach = 3.3
			"envelope":
				# Crooked wooden branch stub holding a hanging wax-sealed envelope (walk/jump E or shoot down!).
				_cyl(holder, 0.06, 0.085, 2.65, Vector3(-0.48, 1.32, 0), wood_dark, Vector3(0, 0, -0.06), 8)
				_cyl(holder, 0.038, 0.052, 0.92, Vector3(-0.06, 2.52, 0), wood, Vector3(0, 0, PI * 0.5 - 0.14), 8)
				_cyl(holder, 0.008, 0.008, 0.30, Vector3(0.16, 2.34, 0), oilcloth, Vector3.ZERO, 6)
				var letter := Node3D.new()
				letter.name = "HangingEnvelope"
				letter.position = Vector3(0.16, 2.12, 0)
				holder.add_child(letter)
				_box(letter, Vector3(0.34, 0.24, 0.025), Vector3.ZERO, paper, Vector3(0, 0, 0.06))
				_cyl(letter, 0.038, 0.038, 0.02, Vector3(0, -0.01, 0.02), wax, Vector3(PI * 0.5, 0, 0), 8)
				_lamp(letter, Vector3(0, 0.05, 0.22), "ffe6a6", 0.40, 2.6)
				_letter_hang_y = 2.12
				_letter_ground_y = 0.13
				_letter_knocked = false
				_letter_falling = false
				_letter_vel = Vector3.ZERO
				focus_node = letter
				offset = Vector3.ZERO
				reach = 3.5

		var entry := {
			"def": def,
			"id": str(def.id),
			"holder": holder,
			"node": focus_node,
			"offset": offset,
			"reach": reach,
			"ground_y": gy,
			"glow": glow,
			"available": true,
		}
		items[entry.id] = entry
		prop_list.append(entry)


func _build_decor() -> void:
	var wood := _mat("754f2f", 0.88)
	var wood_dark := _mat("4d331f", 0.90)
	var straw := _mat("d6b86f", 0.89)
	var ribbon := _mat("b84c3a", 0.85)
	var cloth_fade := _mat("cbb889", 0.90)
	var cloth_teal := _mat("4e8682", 0.88)
	var slate := _mat("27383e", 0.88)
	var chalk := _mat("e8e2cb", 0.86)
	var purple := _mat("5c3d63", 0.88)

	# C1: Broken paddle propped by pier + floating straw hat bobbing beside it.
	var c1 := Node3D.new()
	c1.name = "C1_BrokenOarAndHat"
	root_props.add_child(c1)
	var oar_y := _ground_at(Vector3(32.5, 1.22, 14.9))
	var oar := Node3D.new()
	oar.position = Vector3(32.5, oar_y, 14.9)
	oar.rotation = Vector3(0.45, -0.7, 0.32)
	c1.add_child(oar)
	_cyl(oar, 0.032, 0.036, 1.08, Vector3(0, 0.54, 0), wood, Vector3.ZERO, 8)
	_box(oar, Vector3(0.22, 0.42, 0.035), Vector3(0, 1.08, 0), wood_dark)
	var hat := Node3D.new()
	hat.name = "FloatingStrawHat"
	hat.position = Vector3(32.1, _hat_base_y, 15.9)
	c1.add_child(hat)
	_cyl(hat, 0.30, 0.34, 0.035, Vector3.ZERO, straw, Vector3.ZERO, 12)
	_cyl(hat, 0.14, 0.17, 0.15, Vector3(0, 0.09, 0), straw, Vector3.ZERO, 10)
	_cyl(hat, 0.175, 0.175, 0.035, Vector3(0, 0.04, 0), ribbon, Vector3.ZERO, 10)
	_hat_node = hat
	decor_nodes["C1_BrokenOarAndHat"] = c1

	# C2: Tattered faded banner leaning by the summit entrance.
	var c2 := Node3D.new()
	c2.name = "C2_TornBanner"
	var b_y := _ground_at(Vector3(-22.2, 23.5, -33.2))
	c2.position = Vector3(-22.2, b_y, -33.2)
	c2.rotation.y = 1.65
	root_props.add_child(c2)
	_cyl(c2, 0.04, 0.05, 2.05, Vector3(-0.78, 1.02, 0), wood_dark, Vector3(0, 0, -0.10), 8)
	_cyl(c2, 0.04, 0.05, 1.62, Vector3(0.76, 0.80, 0), wood_dark, Vector3(0, 0, 0.18), 8)
	_box(c2, Vector3(1.52, 0.56, 0.03), Vector3(-0.02, 1.48, 0.03), cloth_fade, Vector3(0.05, 0, -0.16))
	_box(c2, Vector3(1.48, 0.12, 0.035), Vector3(-0.02, 1.24, 0.04), cloth_teal, Vector3(0.05, 0, -0.16))
	decor_nodes["C2_TornBanner"] = c2

	# C3: Bear Blacksmith's crossed-out sea-beast sketch board (visible once camp >= lv 1).
	var c3 := Node3D.new()
	c3.name = "C3_SketchBoard"
	var s_y := _ground_at(Vector3(29.0, 1.47, -14.7))
	c3.position = Vector3(29.0, s_y, -14.7)
	c3.rotation.y = 0.85
	root_props.add_child(c3)
	_cyl(c3, 0.035, 0.04, 1.12, Vector3(-0.26, 0.54, -0.05), wood_dark, Vector3(0.16, 0, -0.08), 8)
	_cyl(c3, 0.035, 0.04, 1.12, Vector3(0.26, 0.54, -0.05), wood_dark, Vector3(0.16, 0, 0.08), 8)
	_box(c3, Vector3(0.74, 0.54, 0.05), Vector3(0, 0.88, 0.03), wood, Vector3(-0.14, 0, 0))
	_box(c3, Vector3(0.64, 0.44, 0.015), Vector3(0, 0.88, 0.062), slate, Vector3(-0.14, 0, 0))
	# Chalk outline + red X warnings.
	_cyl(c3, 0.12, 0.14, 0.012, Vector3(-0.08, 0.89, 0.074), chalk, Vector3(PI * 0.5 - 0.14, 0, 0), 8)
	_box(c3, Vector3(0.30, 0.032, 0.012), Vector3(0.14, 0.90, 0.076), ribbon, Vector3(-0.14, 0, 0.72))
	_box(c3, Vector3(0.30, 0.032, 0.012), Vector3(0.14, 0.90, 0.076), ribbon, Vector3(-0.14, 0, -0.72))
	c3.visible = false
	decor_nodes["C3_SketchBoard"] = c3

	# C4: Damp broken fishing creel + tilted crate bearing an unexplained purple octopus stamp.
	var c4 := Node3D.new()
	c4.name = "C4_OctopusCrateAndCreel"
	var w_y := _ground_at(Vector3(61.6, 0.47, 57.6))
	c4.position = Vector3(61.6, w_y, 57.6)
	c4.rotation.y = -0.6
	root_props.add_child(c4)
	_box(c4, Vector3(0.68, 0.54, 0.58), Vector3(0, 0.25, 0), wood, Vector3(0.06, 0.22, -0.08))
	_cyl(c4, 0.14, 0.14, 0.018, Vector3(0.02, 0.28, 0.295), purple, Vector3(PI * 0.5 + 0.06, 0.22, -0.08), 10)
	_cyl(c4, 0.20, 0.24, 0.34, Vector3(0.56, 0.16, 0.18), straw, Vector3(0.18, 0.3, 0.95), 9)
	decor_nodes["C4_OctopusCrateAndCreel"] = c4


func is_discovered(id: String) -> bool:
	return run != null and run.state.lore.has(id)


func entry_point(entry: Dictionary) -> Vector3:
	var n: Node3D = entry.node
	if n == entry.holder:
		return entry.holder.global_position + entry.offset
	return n.global_position + entry.offset


func prop_entries() -> Array[Dictionary]:
	return prop_list


func prompt_for(entry: Dictionary) -> String:
	var def: Dictionary = entry.def
	var verb := "重读" if is_discovered(entry.id) else ("拾取" if bool(def.consumable) else "查看")
	return "%s · %s" % [verb, str(def.title)]


func try_shoot(eye: Vector3, dir: Vector3, reach: float) -> Vector3:
	var entry: Dictionary = items.get("canopy_letter", {})
	if entry.is_empty() or _letter_knocked or is_discovered("canopy_letter"):
		return Vector3.INF
	var letter: Node3D = entry.node
	if not is_instance_valid(letter) or not letter.is_visible_in_tree():
		return Vector3.INF
	var lpos := letter.global_position
	var delta := lpos - eye
	var along := delta.dot(dir)
	if along < 0.25 or along > reach + run.controls.arm_length:
		return Vector3.INF
	if (delta - dir * along).length() > 0.48:
		return Vector3.INF
	var wall: Dictionary = run.ray(eye, lpos)
	if not wall.is_empty() and wall.position.distance_to(lpos) > 0.85:
		return Vector3.INF
	_letter_knocked = true
	_letter_falling = true
	_letter_vel = dir.slide(Vector3.UP).normalized() * 0.9 + Vector3.UP * 0.6
	run.sound.play_at("crack", lpos, -5.0, 12.0)
	run.notice("击落了悬枝信封 · 走近按 E 拾取", 2.0)
	run.island_event.emit(&"lore_shot", {"id": "canopy_letter", "pos": lpos})
	return lpos


func collect(entry_id: String) -> bool:
	var entry: Dictionary = items.get(entry_id, {})
	if entry.is_empty() or not bool(entry.available):
		return false
	var def: Dictionary = entry.def
	var page_idx := int(def.page_idx)
	var book = run.map.voyage.book
	if is_discovered(entry_id):
		book.open_page(page_idx)
		return true
	run.state.add_lore(entry_id)
	var reward := int(def.reward_points)
	if reward > 0:
		run.data.points += reward
		run.data.earned += reward
	run.state.commit()
	book.sync_owned(run.state.lore)
	sync_from_state()
	run.tone(710, 0.16)
	var reward_txt := " +%d 点" % reward if reward > 0 else ""
	run.notice("已收录「%s」%s · 按 N 翻阅航海册" % [str(def.title), reward_txt], 2.8)
	if entry_id == "arch_anchor":
		_arch_reacted = true
		run.talk("……少翻沙里的废铁，螃蟹跑了。", 4.8)
	elif entry_id == "canopy_letter":
		run._smith_note = ""
	run.island_event.emit(&"lore_collected", {"id": entry_id, "points": reward})
	return true


func sync_from_state() -> void:
	if run == null:
		return
	for id: String in items:
		var entry: Dictionary = items[id]
		var def: Dictionary = entry.def
		var found := is_discovered(id)
		var hidden_after := bool(def.consumable) and found
		entry.holder.visible = not hidden_after
		if id == "canopy_letter":
			var letter: Node3D = entry.node
			if found:
				_letter_knocked = true
				_letter_falling = false
			else:
				_letter_knocked = false
				_letter_falling = false
				letter.position = Vector3(0.16, _letter_hang_y, 0.0)
				letter.rotation = Vector3.ZERO
	if decor_nodes.has("C3_SketchBoard"):
		decor_nodes["C3_SketchBoard"].visible = run.state.level() >= 1
	if run.map != null and run.map.voyage != null and run.map.voyage.book != null:
		run.map.voyage.book.sync_owned(run.state.lore)
		run.map.voyage.sync_chest_lid()


func tick(dt: float) -> void:
	_elapsed += dt
	var tide_val: float = run.map.trails.tide if run.map != null and run.map.trails != null else 1.0
	var arch: Dictionary = items.get("arch_anchor", {})
	if not arch.is_empty():
		var found := is_discovered("arch_anchor")
		var exposed := tide_val <= TIDE_THRESHOLD
		arch.available = exposed and not found
		arch.holder.visible = exposed and not found
		if arch.glow != null:
			arch.glow.light_energy = (0.45 + 0.22 * sin(_elapsed * 3.4)) if arch.available else 0.0
	var letter_entry: Dictionary = items.get("canopy_letter", {})
	if not letter_entry.is_empty() and not is_discovered("canopy_letter"):
		var letter: Node3D = letter_entry.node
		if _letter_falling:
			_letter_vel.y -= 9.8 * dt
			letter.position += _letter_vel * dt
			letter.rotation.x += 2.2 * dt
			letter.rotation.z = lerpf(letter.rotation.z, 0.22, minf(1.0, dt * 4.0))
			if letter.position.y <= _letter_ground_y:
				letter.position.y = _letter_ground_y
				letter.rotation = Vector3(-PI * 0.5, 0.15, 0.0)
				_letter_vel = Vector3.ZERO
				_letter_falling = false
		elif not _letter_knocked:
			letter.rotation.z = 0.09 * sin(_elapsed * 2.1)
			letter.rotation.x = 0.05 * cos(_elapsed * 1.6)
	if is_instance_valid(_hat_node):
		_hat_node.position.y = _hat_base_y + 0.03 * sin(_elapsed * 2.4)
		_hat_node.rotation.z = 0.06 * sin(_elapsed * 1.7)
	if decor_nodes.has("C3_SketchBoard"):
		decor_nodes["C3_SketchBoard"].visible = run.state.level() >= 1


func discovered_chart_marks() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for def in ENTRIES:
		var id := str(def.id)
		if bool(def.chart_mark) and is_discovered(id):
			var entry: Dictionary = items.get(id, {})
			var p: Vector3 = entry.holder.global_position if not entry.is_empty() else (def.pos as Vector3)
			out.append({"id": id, "num": int(def.chart_num), "pos": p, "title": str(def.title)})
	return out
