extends Node3D

enum Mode { OFFLINE, HOST, CONNECTING, CLIENT }
const Items := preload("res://scripts/prototype/shore_items.gd")
const Item := Items.Id
const PLAYER_SCENE := preload("res://assets/角色/player.tscn")
const Fishing := preload("res://scripts/prototype/fishing_phases.gd")
const Cooking := preload("res://scripts/prototype/crab_cooking.gd")
const Props := preload("res://scripts/prototype/shore_props.gd")
const Hud := preload("res://scripts/prototype/shore_hud.gd")
const MeleeAttack := preload("res://scripts/prototype/melee_attack.gd")
const Wildlife := preload("res://scripts/prototype/shore_wildlife.gd")
const MELEE_LAYERS := Props.MeleePractice.HIT_LAYER | Wildlife.HIT_LAYER
const PORT := 7000
const MAX_PLAYERS := 4
const PACK_POINTS := 10
const INTERACT_RANGE := 2.8
const POSE_INTERVAL := 0.075


class Angler:
	var items := PackedInt32Array()
	var active := -1
	var rod := -1
	var fishing := Fishing.IDLE
	var deadline := 0
	var phase_started := 0
	var cast_aim := Vector3.FORWARD
	var trajectory: Dictionary = {}
	var notice := ""
	var notice_index := 0
	var packed := false
	var position := Vector3.ZERO
	var yaw := 0.0
	var speed := 0.0
	var melee_started := -1
	var melee_aim := Vector3.FORWARD
	var melee_sample := 0.0
	var melee_hits := 0
	var wildlife_hits := 0
	var melee_ready_at := 0

	func selected() -> int:
		return items[active] if active >= 0 else Item.EMPTY

	func tell(message: String) -> void:
		notice = message
		notice_index += 1


@onready var _player: Player = $"../Player"
var _props := Props.new()
var _wildlife := Wildlife.new()
var _hud := Hud.new()
var _mode := Mode.OFFLINE
var _anglers: Dictionary[int, Angler] = {}
var _remote_players: Dictionary[int, Player] = {}
var _snapshot: Dictionary = {}
var _spawn := Vector3.ZERO
var _points := 0
var _roast_started := -1
var _roast_view_started := -1
var _roast_stage := Cooking.EMPTY
var _ready_to_play := false
var _time_to_pose := 0.0
var _connection_deadline := 0
var _last_notice := -1
var _notice_until := 0


func _ready() -> void:
	add_child(_hud)
	_hud.host_requested.connect(_host)
	_hud.join_requested.connect(_join)
	_hud.leave_requested.connect(_leave)
	_hud.close_requested.connect(_show_menu.bind(false))
	multiplayer.connected_to_server.connect(_ask_to_join)
	multiplayer.connection_failed.connect(_connection_failed)
	multiplayer.server_disconnected.connect(_server_disconnected)
	multiplayer.peer_disconnected.connect(_remove_angler)
	_hud.update_room("单人", "同一局域网内，由一人创建房间。房间使用 UDP %d。" % PORT, true)
	_player.camera_rig.rotation.y = -PI / 2.0
	_player.pitch_pivot.rotation.x = -0.26
	_player.controls_enabled = false

	# 地形脚本先补碰撞、再校准玩家的落脚点。
	await get_tree().physics_frame
	await get_tree().physics_frame
	_spawn = _player.global_position
	add_child(_props)
	var space := _player.get_world_3d().direct_space_state
	_props.build(space, $"../CoastalWater")
	_wildlife.name = "Wildlife"
	add_child(_wildlife)
	_wildlife.build(space)
	_anglers[1] = _new_angler()
	_ready_to_play = true
	_player.controls_enabled = true
	_publish()


func _input(event: InputEvent) -> void:
	if _ready_to_play and event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_F1:
			_show_menu(not _hud.menu.visible)
			get_viewport().set_input_as_handled()


func _unhandled_key_input(event: InputEvent) -> void:
	if not _can_play() or not event.pressed or event.echo:
		return
	var key: Key = event.physical_keycode
	if key >= KEY_1 and key < KEY_1 + Items.SLOT_COUNT:
		_send_action(&"select", key - KEY_1)
		get_viewport().set_input_as_handled()
	elif key == KEY_E:
		var own := _own_state()
		if int(own.get("fishing", Fishing.IDLE)) != Fishing.IDLE:
			_send_action(&"fish")
		else:
			var loot := _wildlife.focus(_player.camera, _player.global_position, _player.get_rid())
			if loot > 0:
				_send_action(&"loot", loot)
			else:
				var focus := _focus()
				if focus == &"" and own.get("held", Item.EMPTY) == Item.ROD:
					focus = &"fish"
				if focus == &"":
					return
				_send_action(focus)
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if not _can_play() or not (event is InputEventMouseButton):
		return
	if not event.pressed or event.button_index != MOUSE_BUTTON_LEFT:
		return
	var item: int = _own_state().get("held", Item.EMPTY)
	if item == Item.ROD:
		_send_action(&"fish")
		get_viewport().set_input_as_handled()
	elif Items.MELEE_SCENES.has(Items.KEYS[item]) and _player.can_melee_attack():
		_send_action(&"melee")
		get_viewport().set_input_as_handled()


func _can_play() -> bool:
	return _ready_to_play and _player.controls_enabled and _player.pointer_captured \
			and _mode != Mode.CONNECTING


func _physics_process(delta: float) -> void:
	if not _ready_to_play:
		return
	var now := Time.get_ticks_msec()
	if _mode == Mode.CONNECTING and now >= _connection_deadline:
		_close_connection("加入超时。请核对 IP，确认房主已经建房及防火墙允许 UDP %d。" % PORT)
	if _mode == Mode.OFFLINE or _mode == Mode.HOST:
		_store_pose(_anglers[1], _player.global_position, _player.avatar.rotation.y, _player.velocity)
		_tick_fishing(now)
		var damaged := _tick_melee(now)
		var respawned := _wildlife.tick(now)
		if damaged or respawned or Cooking.stage(_roast_elapsed(now)) != _roast_stage:
			_publish()

	_time_to_pose -= delta
	if _time_to_pose <= 0.0:
		_time_to_pose = POSE_INTERVAL
		if _mode == Mode.CLIENT:
			_submit_pose.rpc_id(1, _player.global_position, _player.avatar.rotation.y, _player.velocity)
		elif _mode == Mode.HOST and _anglers.size() > 1:
			var poses := {}
			for id in _anglers:
				var angler := _anglers[id]
				poses[id] = [angler.position, angler.yaw, angler.speed]
			_receive_poses.rpc(poses)
	_update_prompt(now)
	var roast_time := now - _roast_view_started if _roast_stage != Cooking.EMPTY else -1
	_show_roast(roast_time)


func _send_action(action: StringName, slot := -1) -> void:
	var aim := -_player.camera.global_basis.z if action == &"fish" else Vector3.ZERO
	if action == &"melee":
		aim = _melee_aim()
	if _mode == Mode.CLIENT:
		_request_action.rpc_id(1, action, slot, aim)
	elif _mode != Mode.CONNECTING:
		_handle_action(1, action, slot, aim)


@rpc("any_peer", "call_remote", "reliable")
func _request_action(action: StringName, slot: int, aim: Vector3) -> void:
	if _mode == Mode.HOST:
		_handle_action(multiplayer.get_remote_sender_id(), action, slot, aim)


func _handle_action(id: int, action: StringName, slot: int, aim: Vector3) -> void:
	if not _anglers.has(id):
		return
	var angler := _anglers[id]
	var previous := angler.selected()
	if action == &"select":
		if slot < 0 or slot >= angler.items.size() or angler.items[slot] == Item.EMPTY:
			return
		angler.active = -1 if angler.active == slot else slot
		if angler.selected() != Item.ROD:
			angler.fishing = Fishing.IDLE
	elif action == &"fish":
		_fish(angler, aim)
	elif action == &"loot":
		_pickup_loot(id, angler, slot)
	elif action == &"melee":
		_start_melee(id, angler, aim)
		return
	elif _props.targets.has(action) and _in_range(angler.position, action):
		match action:
			&"rack": _take_rod(angler)
			&"camp": _use_camp(angler)
			_: _use_weapon_display(angler, Items.KEYS.find(action))
	else:
		return
	if angler.selected() != previous:
		angler.melee_started = -1
	_publish()


func _melee_aim() -> Vector3:
	var camera := _player.camera
	var view := -camera.global_basis.z
	var origin := _player.global_position + Vector3.UP * MeleeAttack.ATTACK_HEIGHT
	var distance := camera.global_position.distance_to(origin) + 2.5
	var ray := PhysicsRayQueryParameters3D.create(camera.global_position, camera.global_position + view * distance,
			1 | MELEE_LAYERS, [_player.get_rid()])
	ray.collide_with_areas = true
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if not hit.is_empty():
		var aim: Vector3 = hit["position"] - origin
		if aim.dot(view) > 0.15:
			return MeleeAttack.aim_at(_player.global_position, hit["position"])
	return view


func _start_melee(id: int, angler: Angler, aim: Vector3) -> void:
	var item := Items.KEYS[angler.selected()]
	var now := Time.get_ticks_msec()
	if not Items.MELEE_SCENES.has(item) or now < angler.melee_ready_at \
			or not aim.is_finite() or aim.length_squared() < 0.5:
		return
	if id == 1 and not _player.can_melee_attack():
		return
	angler.melee_started = now
	angler.melee_ready_at = now + ceili(MeleeAttack.duration(item) * 1000.0)
	angler.melee_aim = aim.normalized()
	angler.melee_sample = 0.0
	angler.melee_hits = 0
	angler.wildlife_hits = 0
	_receive_melee_attack(id, item, angler.melee_aim)
	if _mode == Mode.HOST and _anglers.size() > 1:
		_receive_melee_attack.rpc(id, item, angler.melee_aim)


func _tick_melee(now: int) -> bool:
	var damaged := false
	for id in _anglers:
		var angler := _anglers[id]
		if angler.melee_started < 0:
			continue
		var item := Items.KEYS[angler.selected()]
		var progress := clampf((now - angler.melee_started) * 0.001 / MeleeAttack.duration(item), 0.0, 1.0)
		var window := MeleeAttack.hit_window(item)
		var from := maxf(angler.melee_sample, window.x)
		var until := minf(progress, window.y)
		if from < until:
			damaged = _sweep_melee(id, angler, item, from, until) or damaged
		angler.melee_sample = progress
		if progress >= 1.0:
			angler.melee_started = -1
	return damaged


func _sweep_melee(id: int, angler: Angler, item: StringName, from: float, until: float) -> bool:
	var actor := _player if id == 1 else _remote_actor(id)
	var space := get_world_3d().direct_space_state
	var source := MeleeAttack.origin(angler.position, angler.melee_aim)
	var heavy := Items.is_long_weapon(item)
	var damaged := false
	# 补采样两帧间的扫过位置，防止低帧率漏过靶子。
	var steps := maxi(1, ceili((until - from) / 0.035))
	for step in range(steps + 1):
		var progress := lerpf(from, until, float(step) / steps)
		var pose := MeleeAttack.world_pose(item, angler.position, angler.melee_aim, progress)
		for contact in MeleeAttack.hit_areas(space, item, pose, MELEE_LAYERS):
			var area: Area3D = contact["collider"]
			var wild := area.collision_layer == Wildlife.HIT_LAYER
			var index: int = area.get_meta(&"wildlife_site" if wild else &"practice_target")
			var bit := 1 << index
			var seen := angler.wildlife_hits if wild else angler.melee_hits
			if (seen & bit) != 0 or not MeleeAttack.can_reach(space, source, area, actor.get_rid()):
				continue
			if wild:
				angler.wildlife_hits |= bit
				if not _wildlife.damage(index, MeleeAttack.TEST_DAMAGE):
					continue
				damaged = true
			else:
				angler.melee_hits |= bit
			var target := -1 if wild else index
			_receive_melee_hit(id, target, source, heavy)
			if _mode == Mode.HOST and _anglers.size() > 1:
				_receive_melee_hit.rpc(id, target, source, heavy)
	return damaged


@rpc("authority", "call_remote", "reliable")
func _receive_melee_attack(id: int, item: StringName, aim: Vector3) -> void:
	var actor := _player if id == multiplayer.get_unique_id() else _remote_actor(id)
	actor.play_melee_attack(item, aim)


@rpc("authority", "call_remote", "reliable")
func _receive_melee_hit(id: int, target: int, source: Vector3, heavy: bool) -> void:
	if target >= 0:
		_props.practice.show_hit(target, source, heavy)
	if id == multiplayer.get_unique_id():
		_hud.show_melee_hit()


func _pickup_loot(id: int, angler: Angler, token: int) -> void:
	var actor := _player if id == 1 else _remote_actor(id)
	var group := _wildlife.loot_in_reach(token, angler.position, actor.get_rid())
	if group.is_empty():
		return
	var empty_slots := PackedInt32Array()
	for slot in range(angler.items.size()):
		if angler.items[slot] == Item.EMPTY:
			empty_slots.append(slot)
	if empty_slots.size() < group.size():
		angler.tell("拾取这组掉落需要 %d 个空位。" % group.size())
		return
	for index in range(group.size()):
		angler.items[empty_slots[index]] = group[index]
	if angler.active < 0:
		angler.active = empty_slots[0]
	_wildlife.claim(token, Time.get_ticks_msec())
	angler.tell("已拾取%s" % Wildlife.describe(group))


func _use_weapon_display(angler: Angler, item: int) -> void:
	var label: String = Items.LABELS[item]
	if angler.selected() == item:
		angler.items[angler.active] = Item.EMPTY
		angler.active = -1
		angler.tell("已将%s归还陈列架。" % label)
		return
	if (_weapon_mask() & (1 << item)) != 0:
		return
	var empty := angler.items.find(Item.EMPTY)
	if empty < 0:
		angler.tell("快捷栏已满。")
		return
	angler.items[empty] = item
	if angler.active < 0:
		angler.active = empty
	angler.tell("已拾取%s。按 %d 取出或收回。" % [label, empty + 1])


func _take_rod(angler: Angler) -> void:
	if angler.rod >= 0:
		angler.tell("快捷栏已有木杆。按对应数字键可收回或拿出。")
		return
	var available := _rod_mask()
	var empty := angler.items.find(Item.EMPTY)
	if available == 0 or empty < 0:
		angler.tell("木杆架暂时没有可取的木杆。")
		return
	for index in range(MAX_PLAYERS):
		if (available & (1 << index)) != 0:
			angler.rod = index
			break
	var was_empty_handed := angler.active < 0
	angler.items[empty] = Item.ROD
	if was_empty_handed:
		angler.active = empty
	angler.tell("已拾取木杆。按 %d 取出或收回。" % (empty + 1))


func _fish(angler: Angler, aim: Vector3) -> void:
	var now := Time.get_ticks_msec()
	match angler.fishing:
		Fishing.IDLE:
			if angler.selected() != Item.ROD:
				angler.tell("先按对应数字键拿出木杆。")
			elif angler.items.find(Item.EMPTY) < 0:
				angler.tell("快捷栏已满。先回篝火打包一份渔获。")
			else:
				if not aim.is_finite() or aim.length_squared() < 0.5 or aim.length_squared() > 1.5:
					return
				angler.cast_aim = aim.normalized()
				angler.trajectory = {}
				_begin_fishing_phase(angler, Fishing.WINDUP, now)
				angler.tell("准备抛竿，留意水面。")
		Fishing.WAITING:
			angler.tell("还没咬钩，等浮漂下沉。")
		Fishing.BITE:
			if now <= angler.deadline:
				_begin_fishing_phase(angler, Fishing.REELING, now)
				angler.tell("绷紧鱼线，正在收线。")
			else:
				_begin_fishing_phase(angler, Fishing.MISSED, now)
				angler.tell("螃蟹脱钩了。")
		Fishing.ON_GROUND:
			_begin_fishing_phase(angler, Fishing.MISSED, now)
			angler.tell("正在收回落地的浮漂。")


func _begin_fishing_phase(angler: Angler, phase: int, now: int) -> void:
	angler.fishing = phase
	angler.phase_started = now
	var duration := Fishing.duration(phase)
	if phase == Fishing.FLIGHT:
		duration = maxi(1, roundi(angler.trajectory["seconds"] * 1000.0))
	angler.deadline = now + duration


func _use_camp(angler: Angler) -> void:
	var now := Time.get_ticks_msec()
	var elapsed := _roast_elapsed(now)
	var stage := Cooking.stage(elapsed)
	var cooked_slot := _cooked_slot(angler.items, angler.active)
	var ready := stage == Cooking.GOOD or stage == Cooking.ORDINARY
	if ready and (angler.items.has(Item.EMPTY) or cooked_slot < 0):
		_collect_roast(angler, stage, now)
		return

	if cooked_slot >= 0:
		_remove_camp_item(angler, cooked_slot)
		_points += PACK_POINTS
		angler.packed = true
		angler.tell("烤蟹已打包，营地 +%d 点" % PACK_POINTS)
	elif stage == Cooking.HEATING:
		angler.tell("烤蟹还需 %d 秒，30–50 秒内取下为良好品质。" %
				ceili((Cooking.READY_MS - elapsed) / 1000.0))
	else:
		var raw_slot := _raw_crab_slot(angler)
		if raw_slot < 0:
			angler.tell("缺少生蟹。拿木杆朝水面钓一只。")
			return
		_remove_camp_item(angler, raw_slot)
		_roast_started = now
		angler.tell("螃蟹已上架。预计 30 秒，开始后 30–50 秒内取下为良好。")


func _collect_roast(angler: Angler, stage: int, now: int) -> void:
	var slot := angler.items.find(Item.EMPTY)
	var replace_raw := slot < 0
	if replace_raw:
		slot = _raw_crab_slot(angler)
		if slot < 0:
			angler.tell("快捷栏已满，腾出一格再取烤蟹。")
			return

	var is_good := stage == Cooking.GOOD
	angler.items[slot] = Item.GOOD_CRAB if is_good else Item.ORDINARY_CRAB
	if angler.active < 0:
		angler.active = slot
	_roast_started = now if replace_raw else -1
	var quality := "良好" if is_good else "普通"
	if replace_raw:
		angler.tell("取得%s烤蟹，另一只生蟹已上架。预计 30 秒。" % quality)
	else:
		angler.tell("取得%s烤蟹。再按 E 可打包。" % quality)


func _raw_crab_slot(angler: Angler) -> int:
	return angler.active if angler.selected() == Item.CRAB else angler.items.find(Item.CRAB)


func _remove_camp_item(angler: Angler, slot: int) -> void:
	angler.items[slot] = Item.EMPTY
	if angler.active == slot:
		angler.active = -1


func _cooked_slot(items: PackedInt32Array, active: int) -> int:
	if active >= 0 and items[active] in [Item.GOOD_CRAB, Item.ORDINARY_CRAB]:
		return active
	var good := items.find(Item.GOOD_CRAB)
	return good if good >= 0 else items.find(Item.ORDINARY_CRAB)


func _roast_elapsed(now: int) -> int:
	return -1 if _roast_started == -1 else now - _roast_started


func _show_roast(elapsed: int) -> void:
	_hud.show_roast(_roast_stage, elapsed)
	_props.update_roast(elapsed)


func _tick_fishing(now: int) -> void:
	var changed := false
	for angler: Angler in _anglers.values():
		if angler.fishing == Fishing.IDLE or angler.fishing == Fishing.ON_GROUND \
				or now < angler.deadline:
			continue
		match angler.fishing:
			Fishing.WINDUP:
				angler.trajectory = _props.plan_cast(angler.position, angler.cast_aim, angler.yaw)
				_begin_fishing_phase(angler, Fishing.FLIGHT, now)
			Fishing.FLIGHT:
				match int(angler.trajectory["impact"]):
					Fishing.HIT_WATER:
						_begin_fishing_phase(angler, Fishing.WAITING, now)
						angler.tell("浮漂已落水，等待咬钩。")
					Fishing.HIT_LAND:
						_begin_fishing_phase(angler, Fishing.ON_GROUND, now)
						angler.tell("浮漂落在地上了。")
					_:
						_begin_fishing_phase(angler, Fishing.MISSED, now)
						angler.tell("没有落点，已收回鱼线。")
			Fishing.WAITING:
				_begin_fishing_phase(angler, Fishing.BITE, now)
				angler.tell("咬钩了！按 E 或左键收线。")
			Fishing.BITE:
				_begin_fishing_phase(angler, Fishing.MISSED, now)
				angler.tell("螃蟹脱钩了，正在收回鱼线。")
			Fishing.REELING:
				var empty: int = angler.items.find(Item.EMPTY)
				if empty >= 0:
					angler.items[empty] = Item.CRAB
					angler.tell("钓到一只螃蟹！回篝火打包。")
				angler.fishing = Fishing.IDLE
			Fishing.MISSED:
				angler.fishing = Fishing.IDLE
		changed = true
	if changed:
		_publish()


func _in_range(pos: Vector3, action: StringName) -> bool:
	return pos.distance_to(_props.targets[action].global_position) <= INTERACT_RANGE


func _focus() -> StringName:
	var winner := &""
	var best := 0.78
	var camera := _player.camera
	var forward := -camera.global_basis.z
	for key in _props.targets:
		if not _in_range(_player.global_position, key):
			continue
		var target := _props.interaction_point(key)
		var alignment := forward.dot(camera.global_position.direction_to(target))
		var min_alignment := 0.95 if Items.MELEE_SCENES.has(key) else 0.78
		if alignment > maxf(best, min_alignment):
			winner = key
			best = alignment
	return winner


func _own_state() -> Dictionary:
	return _snapshot.get(multiplayer.get_unique_id(), {})


func _update_prompt(now: int) -> void:
	if _hud.menu.visible:
		_wildlife.clear_focus()
		_hud.show_prompt("", "")
		return
	var own := _own_state()
	var prompt := ""
	if int(own.get("fishing", Fishing.IDLE)) != Fishing.IDLE:
		_wildlife.clear_focus()
	match int(own.get("fishing", 0)):
		Fishing.WINDUP, Fishing.FLIGHT: prompt = "抛竿中"
		Fishing.WAITING: prompt = "等待浮漂下沉…"
		Fishing.BITE: prompt = "咬钩了  ·  [E / 左键] 收线"
		Fishing.ON_GROUND: prompt = "浮漂落地  ·  [E / 左键] 收线"
		Fishing.REELING, Fishing.MISSED: prompt = "收线中"
		_:
			var loot := _wildlife.focus(_player.camera, _player.global_position, _player.get_rid())
			if loot > 0:
				_hud.show_prompt(_wildlife.pickup_prompt(loot), own.get("notice", "") if now < _notice_until else "")
				return
			var focused := _focus()
			match focused:
				&"rack": prompt = "[E] 拾取木杆"
				&"camp": prompt = _camp_prompt(own)
				_:
					if Items.MELEE_SCENES.has(focused):
						prompt = _weapon_prompt(own, Items.KEYS.find(focused))
					elif own.get("held", Item.EMPTY) == Item.ROD:
						prompt = "[E / 左键] 抛竿"
					elif _player.can_melee_attack():
						var key := Items.KEYS[int(own.get("held", Item.EMPTY))]
						prompt = "[左键] 挥击" if Items.is_long_weapon(key) else "[左键] 刺击"
	_hud.show_prompt(prompt, own.get("notice", "") if now < _notice_until else "")


func _weapon_prompt(own: Dictionary, item: int) -> String:
	var label: String = Items.LABELS[item]
	var items: PackedInt32Array = own.get("items", PackedInt32Array())
	var slot := items.find(item)
	if slot >= 0:
		if own.get("active", -1) == slot:
			return "[E] 归还%s" % label
		return "[%d] 拿出%s" % [slot + 1, label]
	for state: Dictionary in _snapshot.values():
		if state["items"].has(item):
			return "%s已被取走" % label
	return "[E] 拾取%s" % label


func _camp_prompt(own: Dictionary) -> String:
	var items: PackedInt32Array = own.get("items", PackedInt32Array())
	var has_cooked := _cooked_slot(items, own.get("active", -1)) >= 0
	var has_space := items.has(Item.EMPTY)
	if _roast_stage == Cooking.GOOD or _roast_stage == Cooking.ORDINARY:
		var quality := "良好" if _roast_stage == Cooking.GOOD else "普通"
		if has_space:
			return "[E] 取下%s烤蟹" % quality
		if not has_cooked and items.has(Item.CRAB):
			return "[E] 取下%s烤蟹并换上一只生蟹" % quality
	if has_cooked:
		return "[E] 打包烤蟹   +%d 点" % PACK_POINTS
	if _roast_stage == Cooking.HEATING:
		return "烤蟹中 · 到时间再回来取"
	return "[E] 把螃蟹架上烤架" if items.has(Item.CRAB) else "带一只螃蟹来烤"


func _rod_mask() -> int:
	var mask := (1 << MAX_PLAYERS) - 1
	for angler in _anglers.values():
		if angler.rod >= 0:
			mask &= ~(1 << angler.rod)
	return mask


func _weapon_mask() -> int:
	var occupied := 0
	for angler in _anglers.values():
		for item in angler.items:
			if Items.MELEE_SCENES.has(Items.KEYS[item]):
				occupied |= 1 << item
	return occupied


func _publish() -> void:
	var players := {}
	var now := Time.get_ticks_msec()
	for id in _anglers:
		var angler := _anglers[id]
		players[id] = {"items": angler.items, "active": angler.active, "held": angler.selected(),
				"fishing": angler.fishing, "rod": angler.rod,
				"phase_ms": now - angler.phase_started if angler.fishing != Fishing.IDLE else 0,
				"aim": angler.cast_aim, "trajectory": angler.trajectory if angler.fishing != Fishing.IDLE else {},
				"notice": angler.notice,
				"notice_index": angler.notice_index, "packed": angler.packed}
	var rods := _rod_mask()
	var weapons := _weapon_mask()
	var roast_time := _roast_elapsed(now)
	var wildlife := _wildlife.snapshot()
	_receive_state(players, _points, rods, roast_time, weapons, wildlife)
	if _mode == Mode.HOST and _anglers.size() > 1:
		_receive_state.rpc(players, _points, rods, roast_time, weapons, wildlife)


@rpc("authority", "call_remote", "reliable")
func _receive_state(players: Dictionary, points: int, rods: int, roast_time: int, weapons: int, wildlife: Array) -> void:
	var self_id := multiplayer.get_unique_id()
	if not players.has(self_id):
		return
	if _mode == Mode.CONNECTING:
		_mode = Mode.CLIENT
		_respawn_local()
		_last_notice = -1
		_hud.update_room("局域网 · 已连接", "已加入房主的测试场地。营地点数全队共享。", false)
		_show_menu(false)
	_snapshot = players
	_roast_stage = Cooking.stage(roast_time)
	_roast_view_started = Time.get_ticks_msec() - roast_time if roast_time >= 0 else -1
	_show_roast(roast_time)
	_props.update_rack(rods)
	_props.update_weapons(weapons)
	_wildlife.apply_snapshot(wildlife)
	var occupied_rods := 0
	for id in _remote_players.keys():
		if not players.has(id):
			_remote_players[id].queue_free()
			_remote_players.erase(id)
	for id: int in players:
		var actor := _player if id == self_id else _remote_actor(id)
		var item: int = players[id]["held"]
		actor.show_held_item(Items.KEYS[item])
		var rod: int = players[id]["rod"]
		if rod >= 0:
			occupied_rods |= 1 << rod
			_props.update_cast(rod, actor if item == Item.ROD else null, players[id])
	_props.clear_unused_casts(occupied_rods)

	var own := _own_state()
	_props.show_interaction_signs(own["fishing"] == Fishing.IDLE)
	var items: PackedInt32Array = own["items"]
	var objective := "到木杆架钓蟹，或转身沿路牌前往近战练习区"
	if _cooked_slot(items, own["active"]) >= 0:
		objective = "把烤蟹带回篝火打包"
	elif items.has(Item.CRAB):
		objective = "把螃蟹带回篝火烤制"
	elif own["packed"]:
		objective = "营地已完成出餐 · 可继续钓蟹"
	elif Items.MELEE_SCENES.has(Items.KEYS[own["held"]]):
		objective = "手持%s · 从近战练习区往内陆试猎" % Items.LABELS[own["held"]]
	elif items.has(Item.ROD):
		objective = "拿出木杆，瞄向水面抛竿"
	if own["notice_index"] != _last_notice:
		_last_notice = own["notice_index"]
		_notice_until = Time.get_ticks_msec() + 3800
	_hud.show_inventory(items, own["active"], points, objective)


func _remote_actor(id: int) -> Player:
	if not _remote_players.has(id):
		var actor := PLAYER_SCENE.instantiate() as Player
		actor.local_controlled = false
		actor.position = to_local(_spawn + Vector3(0, 0, 0.8))
		add_child(actor)
		_remote_players[id] = actor
	return _remote_players[id]


func _store_pose(angler: Angler, pos: Vector3, yaw: float, velocity: Vector3) -> void:
	angler.position = pos
	angler.yaw = wrapf(yaw, -PI, PI)
	angler.speed = minf(Vector2(velocity.x, velocity.z).length(), 12.0)


@rpc("any_peer", "call_remote", "unreliable_ordered", 1)
func _submit_pose(pos: Vector3, yaw: float, velocity: Vector3) -> void:
	var id := multiplayer.get_remote_sender_id()
	if _mode != Mode.HOST or not _anglers.has(id):
		return
	if not pos.is_finite() or not is_finite(yaw) or not velocity.is_finite():
		return
	if absf(pos.x) > 256.0 or absf(pos.z) > 256.0 or absf(pos.y) > 128.0:
		return
	var angler := _anglers[id]
	_store_pose(angler, pos, yaw, velocity)
	_remote_actor(id).set_remote_pose(angler.position, angler.yaw, angler.speed)


@rpc("authority", "call_remote", "unreliable_ordered", 1)
func _receive_poses(poses: Dictionary) -> void:
	for id in _remote_players:
		if poses.has(id):
			var pose: Array = poses[id]
			_remote_players[id].set_remote_pose(pose[0], pose[1], pose[2])


func _new_angler() -> Angler:
	var angler := Angler.new()
	angler.items.resize(Items.SLOT_COUNT)
	angler.position = _spawn
	angler.yaw = -PI / 2.0
	return angler


func _show_menu(open: bool) -> void:
	_hud.set_menu_open(open)
	_player.controls_enabled = not open
	_player.set_pointer_captured(not open)


func _host() -> void:
	if _mode != Mode.OFFLINE:
		return
	var peer := ENetMultiplayerPeer.new()
	var error := peer.create_server(PORT, MAX_PLAYERS - 1, 2)
	if error != OK:
		_hud.update_room("单人", "创建失败（%s）。请确认 UDP %d 未被占用。" % [error_string(error), PORT], true)
		return
	_mode = Mode.HOST
	multiplayer.multiplayer_peer = peer
	var addresses := PackedStringArray()
	for address in IP.get_local_addresses():
		if address.is_valid_ip_address() and not address.contains(":") and not address.begins_with("127."):
			addresses.append(address)
	_hud.update_room("局域网 · 房主", "房主 IP：%s\nUDP %d · 最多 4 人" % [
			" / ".join(addresses) if not addresses.is_empty() else "127.0.0.1（本机）", PORT], false)


func _join(address: String) -> void:
	if _mode != Mode.OFFLINE:
		return
	var ip := address.strip_edges()
	if not ip.is_valid_ip_address():
		_hud.update_room("单人", "请输入房主显示的 IP 地址。同机测试可填 127.0.0.1。", true)
		return
	var peer := ENetMultiplayerPeer.new()
	var error := peer.create_client(ip, PORT, 2)
	if error != OK:
		_hud.update_room("单人", "无法连接：%s" % error_string(error), true)
		return
	_mode = Mode.CONNECTING
	_connection_deadline = Time.get_ticks_msec() + 8000
	multiplayer.multiplayer_peer = peer
	_hud.update_room("局域网 · 连接中", "正在加入 %s（UDP %d）…" % [ip, PORT], false)


func _ask_to_join() -> void:
	if _mode == Mode.CONNECTING:
		_register_angler.rpc_id(1)


@rpc("any_peer", "call_remote", "reliable")
func _register_angler() -> void:
	if _mode != Mode.HOST:
		return
	var id := multiplayer.get_remote_sender_id()
	if not _anglers.has(id):
		_anglers[id] = _new_angler()
	_publish()


func _remove_angler(id: int) -> void:
	if _mode == Mode.HOST and _anglers.erase(id):
		_publish()


func _respawn_local() -> void:
	_player.global_position = _spawn
	_player.velocity = Vector3.ZERO
	_player.camera_rig.rotation.y = -PI / 2.0
	_player.pitch_pivot.rotation.x = -0.26


func _leave() -> void:
	_close_connection("已离开房间。重新开始单人测试。")


func _connection_failed() -> void:
	_close_connection("连接失败。请检查房主 IP 和 UDP %d。" % PORT)


func _server_disconnected() -> void:
	_close_connection("房主已断开。当前已返回单人测试。")


func _close_connection(message: String) -> void:
	if _mode == Mode.OFFLINE:
		return
	var reset_world := _mode != Mode.CONNECTING
	_mode = Mode.OFFLINE
	var peer := multiplayer.multiplayer_peer
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	peer.close()
	if reset_world:
		_points = 0
		_roast_started = -1
		_wildlife.reset()
		_anglers.clear()
		_anglers[1] = _new_angler()
		_respawn_local()
	_last_notice = -1
	_publish()
	_hud.update_room("单人", message, true)
	_show_menu(true)
