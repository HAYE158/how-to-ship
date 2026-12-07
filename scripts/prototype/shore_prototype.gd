extends Node3D

signal player_drowned(peer_id: int, position: Vector3)

enum Mode { OFFLINE, HOST, CONNECTING, CLIENT }
enum Transfer { REPOSITION, BOARD, ASHORE, RESPAWN, CAMP_EVICT, CAMP_SEAT }
const Items := preload("res://scripts/prototype/shore_items.gd")
const Item := Items.Id
const CampDefs := preload("res://scripts/prototype/camp_defs.gd")
const CampPanel := preload("res://scripts/prototype/shore_camp_panel.gd")
const Bait := preload("res://scripts/prototype/shore_bait.gd")
const PLAYER_SCENE := preload("res://assets/角色/player.tscn")
const Fishing := preload("res://scripts/prototype/fishing_phases.gd")
const FishingRules := preload("res://scripts/prototype/shore_fishing_rules.gd")
const WaterZone := preload("res://assets/水/water_zone.gd")
const Cooking := preload("res://scripts/prototype/crab_cooking.gd")
const Props := preload("res://scripts/prototype/shore_props.gd")
const Hud := preload("res://scripts/prototype/shore_hud.gd")
const MeleeAttack := preload("res://scripts/prototype/melee_attack.gd")
const FirearmDefs := preload("res://scripts/prototype/firearm_defs.gd")
const FirearmRules := preload("res://scripts/prototype/firearm_rules.gd")
const UpgradeDefs := preload("res://scripts/prototype/weapon_upgrade_defs.gd")
const Wildlife := preload("res://scripts/prototype/shore_wildlife.gd")
const Canoe := preload("res://scripts/vehicles/canoe.gd")
const MELEE_LAYERS := Props.MeleePractice.HIT_LAYER | Wildlife.HIT_LAYER
const PORT := 7000
const JOIN_TIMEOUT_SECONDS := 20
const MAX_PLAYERS := 4
const PACK_POINTS := 10
const INTERACT_RANGE := 2.8
const POSE_INTERVAL := 0.075
const BOARD_LOCK_MS := 300
const WATER_STAMINA := 10.0
const TEST_PLAYER_HP := 20
const RESPAWN_DELAY := 2.0
const GAME_ID_MAX_LENGTH := 16

@export var layout_path: NodePath = ^"../ShoreLayout"
@export_group("T-23 测试配置")
@export_range(1, 5) var island_number := 1
@export_group("生态测试配置")
## 设为较低值可验证狐狸在非致死攻击后的追击。
@export_range(1, 10) var test_wildlife_damage := MeleeAttack.TEST_DAMAGE
@export_group("枪械测试配置")
## 开启后三把枪统一按测试期 10 伤害结算，兼容现有流程测试。
@export var firearm_test_damage := false


class Angler:
	var game_id := ""
	var items := PackedInt32Array()
	var bait := Bait.new()
	var active := -1
	var overflow := Item.EMPTY
	var last_drop := 0
	var rod := -1
	var fishing := Fishing.IDLE
	var deadline := 0
	var phase_started := 0
	var cast_aim := Vector3.FORWARD
	var trajectory: Dictionary = {}
	var hooked_item := Item.EMPTY
	var deep_fishing := false
	var notice := ""
	var notice_index := 0
	var packed := false
	var position := Vector3.ZERO
	var yaw := 0.0
	var speed := 0.0
	var rides_canoe := false
	var deck_position := Vector3.ZERO
	var boat_ready_at := 0
	var water_stamina := WATER_STAMINA
	var health := TEST_PLAYER_HP
	var defeated := false
	var respawn_remaining := -1.0
	var melee_started := -1
	var melee_aim := Vector3.FORWARD
	var melee_sample := 0.0
	var melee_hits := 0
	var wildlife_hits: Dictionary[int, bool] = {}
	var melee_ready_at := 0
	var ammo: Dictionary[StringName, int] = {&"pistol": 12, &"rifle": 25, &"sniper": 5}
	var reload_weapon: StringName = &""
	var reload_started := 0
	var reload_until := 0
	var fire_ready_at := 0
	var shot_state := FirearmRules.ShotState.new()
	var weapon_state := UpgradeDefs.PlayerWeaponState.new()

	func selected() -> int:
		if overflow != Item.EMPTY:
			return overflow
		return items[active] if active >= 0 else Item.EMPTY

	func remove_selected() -> void:
		if overflow != Item.EMPTY:
			overflow = Item.EMPTY
		elif active >= 0:
			items[active] = Item.EMPTY
		active = -1

	func cancel_reload() -> void:
		reload_weapon = &""
		reload_started = 0
		reload_until = 0

	func hands_busy(now: int) -> bool:
		return fishing != Fishing.IDLE or (melee_started >= 0 and now < melee_ready_at) or reload_weapon != &""

	func is_drowned() -> bool:
		return respawn_remaining >= 0.0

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
var _weapons_in_use := 0
var _spawn := Vector3.ZERO
var _points := 0
var _rabbit_quest_count := 0
var rabbit_guide_quest_progress: Dictionary = CampDefs.new_rabbit_quest_progress()
var _camp_level := 0
var _camp_tx_id := 0
var _camp_seat_occupant := 0
var _pistol_granted: Dictionary[String, bool] = {}
var _purchased_by_player: Dictionary[String, Array] = {}
var _badger_lures := 0
var _boss_state: int = CampDefs.BossState.IDLE
var _boss_first_cleared := false
var _boss_summon_count := 0
var _last_combat_ms := -100000
var _client_camp_state: Dictionary = {}
var _last_cutscene_tx_id := 0
var _cutscene_seen_count := 0
var _cutscene_active := false
var _cutscene_cam: Camera3D
var _cutscene_tween: Tween
var _highest_bait_island := 1
var _fishing_rng := RandomNumberGenerator.new()
var _firearm_rng := RandomNumberGenerator.new()
var _local_shot_state := FirearmRules.ShotState.new()
var _local_fire_ready_at := 0
var _local_held_firearm: StringName = &""
var _firearm_trigger_held := false
var _roast_started := -1
var _roast_view_started := -1
var _roast_stage := Cooking.EMPTY
var _ready_to_play := false
var _time_to_pose := 0.0
var _connection_deadline := 0
var _last_notice := -1
var _notice_until := 0
var _canoe: Canoe
var _landing: Marker3D
var _cabin_spawn: Marker3D
var _remote_rowing_until := 0
var _room_address := ""
var _room_count := 0
var _game_id := ""
var _game_id_path := "user://game_id.cfg"
var _game_id_pattern := RegEx.create_from_string("\\A[\\p{L}\\p{N}_-]+\\z")


func _ready() -> void:
	add_child(_hud)
	_hud.host_requested.connect(_host)
	_hud.join_requested.connect(_join)
	_hud.leave_requested.connect(_leave)
	_hud.close_requested.connect(_show_menu.bind(false))
	_hud.game_id_submitted.connect(_enter_game)
	_hud.player_panel.closed.connect(_show_player_panel.bind(false))
	_hud.player_panel.bait_chosen.connect(func(index: int) -> void: _send_action(&"choose_bait", index))
	_hud.player_panel.bait_moved.connect(_send_bait_move)
	_hud.player_panel.bait_purchased.connect(func(item: int) -> void: _send_action(&"buy_bait", item))
	_hud.camp_panel.closed.connect(_show_camp_panel.bind(CampPanel.TabMode.NONE))
	_hud.camp_panel.buy_requested.connect(_send_camp_buy)
	_hud.camp_panel.claim_pistol_requested.connect(func() -> void: _send_action(&"claim_pistol"))
	_hud.camp_panel.exchange_lure_requested.connect(func() -> void: _send_action(&"exchange_lure"))
	multiplayer.connected_to_server.connect(_ask_to_join)
	multiplayer.connection_failed.connect(_connection_failed)
	multiplayer.server_disconnected.connect(_server_disconnected)
	multiplayer.peer_disconnected.connect(_remove_angler)
	_hud.update_room("单人", "同一局域网内，由一人创建房间。房间使用 UDP %d。" % PORT, true)
	_player.camera_rig.rotation.y = -PI / 2.0
	_player.pitch_pivot.rotation.x = -0.26
	_player.controls_enabled = false
	_player.set_pointer_captured(false)

	# 地形脚本先补碰撞、再校准玩家的落脚点。
	await get_tree().physics_frame
	await get_tree().physics_frame
	_spawn = _player.global_position
	var layout: Node3D = get_node(layout_path)
	add_child(_props)
	var space := _player.get_world_3d().direct_space_state
	_props.build(space, $"../CoastalWater", layout)
	_player.water_depth_at = _props.water_depth_at
	_canoe = layout.get_node("CanoeMooring/Canoe")
	_landing = layout.get_node("CanoeJetty/Landing")
	_cabin_spawn = layout.get_node("RespawnCabin/Spawn")
	_canoe.configure(func(point: Vector3) -> float: return _props.sample_wave(point, _props.wave_time).x)
	_wildlife.name = "Wildlife"
	add_child(_wildlife)
	_wildlife.build(layout.get_node("WildlifeSpawns"), _props.water_depth_at,
			PackedVector3Array([layout.get_node("Camp").global_position, _cabin_spawn.global_position]),
			get_node_or_null("../IslandAndSeabed/PalmGrove"))
	_wildlife.creature_attack.connect(_on_creature_attack)
	_boss_state = CampDefs.BossState.ACTIVE if _wildlife.is_boss_alive() else CampDefs.BossState.IDLE
	_props.update_camp_visuals(_camp_level, _boss_state, false)
	var profile := ConfigFile.new()
	if profile.load(_game_id_path) == OK:
		var saved_id: String = str(profile.get_value("player", "game_id", ""))
		if _is_valid_game_id(saved_id):
			_game_id = saved_id
	_hud.show_game_entry(_game_id)


func _is_valid_game_id(value: String) -> bool:
	return value.length() <= GAME_ID_MAX_LENGTH and _game_id_pattern.search(value) != null


func _enter_game(value: String) -> void:
	if _ready_to_play:
		return
	var game_id := value.strip_edges()
	if not _is_valid_game_id(game_id):
		_hud.show_game_id_error("请输入 1–%d 个中文、字母、数字、下划线或短横线。" % GAME_ID_MAX_LENGTH)
		return
	var profile := ConfigFile.new()
	profile.load(_game_id_path)
	var previous_island := clampi(int(profile.get_value("bait_unlocks", game_id, 1)), 1, FishingRules.MAX_ISLAND)
	_highest_bait_island = maxi(previous_island, island_number)
	profile.set_value("player", "game_id", game_id)
	profile.set_value("bait_unlocks", game_id, _highest_bait_island)
	if profile.save(_game_id_path) != OK:
		push_warning("无法保存游戏 ID。")
	_game_id = game_id
	_anglers[1] = _new_angler(_game_id)
	_ready_to_play = true
	_hud.enter_game()
	_player.controls_enabled = true
	_player.set_pointer_captured(true)
	_publish()


func _input(event: InputEvent) -> void:
	if _ready_to_play and event is InputEventKey and event.pressed and not event.echo:
		if _cutscene_active:
			if event.physical_keycode in [KEY_SPACE, KEY_E, KEY_ENTER, KEY_ESCAPE] or event.is_action_pressed(&"ui_cancel"):
				skip_camp_cutscene()
				get_viewport().set_input_as_handled()
			return
		if event.physical_keycode == KEY_F1:
			_show_menu(not _hud.menu.visible)
			get_viewport().set_input_as_handled()
		elif event.physical_keycode == KEY_B and not _hud.menu.visible:
			_show_player_panel(not _hud.player_panel.visible)
			get_viewport().set_input_as_handled()
		elif (event.is_action_pressed(&"ui_cancel") or event.physical_keycode == KEY_E) and _hud.camp_panel.visible:
			_show_camp_panel(CampPanel.TabMode.NONE)
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed(&"ui_cancel") and _hud.player_panel.visible:
			_show_player_panel(false)
			get_viewport().set_input_as_handled()


func _unhandled_key_input(event: InputEvent) -> void:
	if not _can_play() or not event.pressed or event.echo:
		return
	var key: Key = event.physical_keycode
	if _canoe.rower_id == multiplayer.get_unique_id():
		if key == KEY_E:
			_send_action(&"boat_stand")
			get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed(&"drop_item"):
		_send_action(&"drop", int(_own_state().get("held", Item.EMPTY)))
		get_viewport().set_input_as_handled()
	elif key == KEY_R:
		var held_item := int(_own_state().get("held", Item.EMPTY))
		if Items.is_firearm(held_item):
			_send_action(&"reload")
			get_viewport().set_input_as_handled()
	elif key == KEY_SHIFT and _local_held_firearm == &"sniper" and _local_shot_state.ads_active:
		var sdef := FirearmDefs.base_def(&"sniper")
		if sdef != null and sdef.ads_zoom_levels.size() > 1:
			_local_shot_state.ads_zoom_index = (_local_shot_state.ads_zoom_index + 1) % sdef.ads_zoom_levels.size()
			get_viewport().set_input_as_handled()
	elif key == KEY_F:
		_send_action(&"stow_bait", int(_own_state().get("held", Item.EMPTY)))
		get_viewport().set_input_as_handled()
	elif key >= KEY_1 and key < KEY_1 + Items.SLOT_COUNT:
		_send_action(&"select", key - KEY_1)
		get_viewport().set_input_as_handled()
	elif key == KEY_E:
		var own := _own_state()
		var boat_action := _boat_focus()
		if int(own.get("fishing", Fishing.IDLE)) != Fishing.IDLE:
			_send_action(&"fish")
		elif boat_action != &"":
			_send_action(boat_action)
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
				if focus == &"camp_shop":
					_show_camp_panel(CampPanel.TabMode.SHOP)
				elif focus == &"rabbit_guide":
					_show_camp_panel(CampPanel.TabMode.GUIDE)
				else:
					_send_action(focus)
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if not _can_play() or not (event is InputEventMouseButton):
		return
	var mb := event as InputEventMouseButton
	if _canoe.rower_id == multiplayer.get_unique_id():
		return
	var item: int = _own_state().get("held", Item.EMPTY)
	if mb.button_index == MOUSE_BUTTON_RIGHT and Items.is_firearm(item):
		if mb.pressed and not _local_shot_state.ads_active:
			_local_shot_state.ads_active = true
			_local_shot_state.ads_entered_sec = Time.get_ticks_msec() / 1000.0
		elif not mb.pressed:
			_local_shot_state.ads_active = false
		get_viewport().set_input_as_handled()
		return
	if mb.pressed and (mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_DOWN) \
			and Items.KEYS[item] == &"sniper" and _local_shot_state.ads_active:
		var sdef := FirearmDefs.base_def(&"sniper")
		if sdef != null and sdef.ads_zoom_levels.size() > 1:
			_local_shot_state.ads_zoom_index = (_local_shot_state.ads_zoom_index + 1) % sdef.ads_zoom_levels.size()
			get_viewport().set_input_as_handled()
		return
	if mb.button_index != MOUSE_BUTTON_LEFT:
		return
	if not mb.pressed:
		_firearm_trigger_held = false
		return
	if item == Item.ROD:
		_send_action(&"fish")
		get_viewport().set_input_as_handled()
	elif Items.MELEE_SCENES.has(Items.KEYS[item]) and _player.can_melee_attack():
		_send_action(&"melee")
		get_viewport().set_input_as_handled()
	elif Items.is_firearm(item):
		_firearm_trigger_held = true
		_try_local_fire(Time.get_ticks_msec())
		get_viewport().set_input_as_handled()


func _can_play() -> bool:
	return _ready_to_play and _player.controls_enabled and _player.pointer_captured \
			and not _player.drowned and not _cutscene_active and not _hud.camp_panel.visible \
			and _mode != Mode.CONNECTING


func _physics_process(delta: float) -> void:
	if not _ready_to_play:
		return
	var now := Time.get_ticks_msec()
	if _mode == Mode.CONNECTING and now >= _connection_deadline:
		_close_connection("等待 %d 秒后加入超时。请核对房主 IP，并确认房主已建房且防火墙允许 UDP %d。"
				% [JOIN_TIMEOUT_SECONDS, PORT])
	if _mode == Mode.OFFLINE or _mode == Mode.HOST:
		_store_pose(_anglers[1], _player.global_position, _player.avatar.rotation.y, _player.velocity, _local_on_deck())
		_tick_boat(now)
		var water_changed := _tick_water(delta, now)
		_tick_fishing(now)
		var damaged := _tick_melee(now)
		var reloaded := _tick_firearms(delta, now)
		var respawned := _wildlife.tick(now, delta, _creature_targets(), _canoe)
		var boss_changed := _tick_boss_encounter()
		var seat_changed := _tick_camp_seat()
		if water_changed or damaged or reloaded or respawned or boss_changed or seat_changed \
				or Cooking.stage(_roast_elapsed(now)) != _roast_stage:
			_publish()

	_time_to_pose -= delta
	if _time_to_pose <= 0.0:
		_time_to_pose = POSE_INTERVAL
		if _mode == Mode.CLIENT:
			var on_deck := _local_on_deck()
			var position := _canoe.to_local(_player.global_position) if on_deck else _player.global_position
			_submit_pose.rpc_id(1, position, _player.avatar.rotation.y, _player.velocity, _rowing_input(), on_deck)
		elif _mode == Mode.HOST and _anglers.size() > 1:
			var poses := {}
			for id in _anglers:
				var angler := _anglers[id]
				var position := angler.deck_position if angler.rides_canoe else angler.position
				poses[id] = [position, angler.yaw, angler.speed, angler.rides_canoe]
			_receive_poses.rpc(poses, _canoe.snapshot(), _wildlife.motion_snapshot())
	_update_local_firearm(delta, now)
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
	if angler.is_drowned():
		return
	var now := Time.get_ticks_msec()
	if action.begins_with("boat_"):
		angler.cancel_reload()
		_use_boat(id, action, angler, now)
		_publish()
		return
	if _canoe.rower_id == id or now < angler.boat_ready_at:
		return
	var previous := angler.selected()
	if action == &"select":
		if slot < 0 or slot >= angler.items.size():
			return
		if angler.overflow != Item.EMPTY:
			if _drop_held(id, angler) and angler.items[slot] != Item.EMPTY:
				angler.active = slot
		elif angler.items[slot] != Item.EMPTY:
			angler.active = -1 if angler.active == slot else slot
			if angler.selected() != Item.ROD:
				angler.fishing = Fishing.IDLE
		else:
			return
	elif action == &"drop":
		if slot != previous:
			return
		angler.cancel_reload()
		_drop_held(id, angler)
	elif action == &"reload":
		_start_reload(angler, now)
	elif action == &"stow_bait" or action == &"choose_bait" or action == &"buy_bait":
		if angler.hands_busy(now):
			angler.tell("手上动作结束后再整理鱼饵。")
		elif action == &"stow_bait":
			_stow_bait(angler, slot)
		elif action == &"buy_bait":
			_buy_bait(angler, slot)
		elif slot >= 0 and slot < Bait.SLOT_COUNT and angler.bait.counts[slot] > 0:
			angler.bait.active = slot
	elif action == &"fish":
		_fish(angler, aim)
	elif action == &"loot":
		_pickup_loot(id, angler, slot)
	elif action == &"melee":
		_start_melee(id, angler, aim)
		return
	elif action == &"camp_buy":
		_buy_camp_product_index(angler, slot)
	elif action == &"claim_pistol":
		_claim_free_pistol(angler)
	elif action == &"exchange_lure":
		_exchange_badger_lure(angler)
	elif _props.targets.has(action) and _in_range(angler.position, action):
		match action:
			&"rack": _take_rod(angler)
			&"camp":
				if angler.selected() == Item.CAMP_KEY:
					_try_upgrade_camp(id, angler, now)
				else:
					_use_camp(angler)
			&"camp_upgrade": _try_upgrade_camp(id, angler, now)
			&"camp_seat": _toggle_camp_seat(id, angler, now)
			&"pistol_crate": _claim_free_pistol(angler)
			&"boss_summon": _try_summon_boss(angler, now)
			&"camp_shop", &"rabbit_guide": return
			_: _use_weapon_display(angler, Items.KEYS.find(action))
	else:
		return
	if angler.selected() != previous:
		angler.melee_started = -1
		angler.cancel_reload()
	_publish()


func _stow_bait(angler: Angler, expected_item: int) -> void:
	if angler.active < 0 or angler.overflow != Item.EMPTY or angler.selected() != expected_item \
			or not Items.is_bait(expected_item):
		angler.tell("先在快捷栏选中可放入鱼饵栏的物品。")
		return
	if not angler.bait.add(expected_item):
		angler.tell("鱼饵栏已满，物品仍在快捷栏。")
		return
	angler.remove_selected()
	angler.tell("已将%s放入鱼饵栏。" % Items.LABELS[expected_item])


func _buy_bait(angler: Angler, item: int) -> void:
	var island := FishingRules.shop_unlock_island(item)
	if island == 0 or island > _highest_bait_island:
		angler.tell("这种鱼饵还未在商店上架。")
		return
	var price: int = FishingRules.SHOP_PRICES[item]
	if _points < price:
		angler.tell("需要 %d 营地点数购买%s。" % [price, Items.LABELS[item]])
		return
	if _give_item(angler, item):
		_points -= price
		angler.tell("已购买%s，放入鱼饵栏。" % Items.LABELS[item])


func _send_bait_move(from_slot: Vector2i, to_slot: Vector2i, expected: Vector2i) -> void:
	if not _hud.player_panel.visible:
		return
	if _mode == Mode.CLIENT:
		_request_bait_move.rpc_id(1, from_slot, to_slot, expected)
	elif _mode == Mode.OFFLINE or _mode == Mode.HOST:
		_move_bait(1, from_slot, to_slot, expected)


@rpc("any_peer", "call_remote", "reliable")
func _request_bait_move(from_slot: Vector2i, to_slot: Vector2i, expected: Vector2i) -> void:
	if _mode == Mode.HOST:
		_move_bait(multiplayer.get_remote_sender_id(), from_slot, to_slot, expected)


func _inventory_item(angler: Angler, cell: Vector2i) -> int:
	if cell.x == Bait.Row.QUICKBAR and cell.y >= 0 and cell.y < angler.items.size():
		return angler.items[cell.y]
	if cell.x == Bait.Row.BAIT and cell.y >= 0 and cell.y < Bait.SLOT_COUNT:
		return angler.bait.items[cell.y]
	return -1


func _move_bait(id: int, from_slot: Vector2i, to_slot: Vector2i, expected: Vector2i) -> void:
	var angler: Angler = _anglers.get(id)
	if angler == null or angler.is_drowned() or _canoe.rower_id == id or from_slot == to_slot:
		return
	var from_item := _inventory_item(angler, from_slot)
	var to_item := _inventory_item(angler, to_slot)
	if from_item <= Item.EMPTY or to_item < Item.EMPTY or expected != Vector2i(from_item, to_item):
		return
	if angler.hands_busy(Time.get_ticks_msec()):
		angler.tell("手上动作结束后再整理鱼饵。")
	elif from_slot.x == Bait.Row.BAIT and to_slot.x == Bait.Row.BAIT:
		angler.bait.swap(from_slot.y, to_slot.y)
	elif from_slot.x != to_slot.x:
		var from_bait := from_slot.x == Bait.Row.BAIT
		var bait_slot := from_slot.y if from_bait else to_slot.y
		var quick_slot := to_slot.y if from_bait else from_slot.y
		var bait_item := angler.bait.items[bait_slot]
		var quick_item := angler.items[quick_slot]
		if (quick_item != Item.EMPTY and not Items.is_bait(quick_item)) \
				or (bait_item != Item.EMPTY and not Items.is_bait(bait_item)):
			return
		if quick_item != Item.EMPTY and angler.bait.counts[bait_slot] > 1:
			angler.tell("请将这组鱼饵拖到快捷栏空位。")
		else:
			angler.items[quick_slot] = bait_item
			angler.bait.consume(bait_slot)
			if quick_item != Item.EMPTY:
				angler.bait.put(bait_slot, quick_item, 1)
			if angler.active == quick_slot:
				angler.active = -1
	_publish()


func _rowing_input() -> Vector2:
	if not _can_play() or _canoe.rower_id != multiplayer.get_unique_id():
		return Vector2.ZERO
	return Vector2(Input.get_axis(&"move_left", &"move_right"), Input.get_axis(&"move_back", &"move_forward"))


func _tick_boat(now: int) -> void:
	var id := _canoe.rower_id
	if id == 1:
		_canoe.drive = _rowing_input()
	elif id == 0 or now > _remote_rowing_until:
		_canoe.drive = Vector2.ZERO
	if id != 0 and _anglers.has(id):
		var rower := _anglers[id]
		rower.position = _canoe.seat.global_position
		rower.yaw = _canoe.global_basis.get_euler().y
		rower.speed = 0.0
	for peer_id in _anglers:
		var angler := _anglers[peer_id]
		if peer_id != id and angler.rides_canoe:
			angler.position = _canoe.to_global(angler.deck_position)


func _local_on_deck() -> bool:
	return not _player.drowned and _player.is_on_floor() and _canoe.is_over_deck(_player.global_position)


func _tick_water(delta: float, now: int) -> bool:
	var changed := false
	for id in _anglers:
		var angler := _anglers[id]
		if angler.is_drowned():
			if _anglers.size() == 1 or angler.defeated:
				angler.respawn_remaining -= delta
				if angler.respawn_remaining <= 0.0001:
					angler.respawn_remaining = -1.0
					angler.water_stamina = WATER_STAMINA
					angler.health = TEST_PLAYER_HP
					angler.defeated = false
					angler.tell("已在小屋复活。")
					_relocate_player(id, angler, _cabin_spawn.global_position, now, Transfer.RESPAWN)
					changed = true
			continue
		if id == _canoe.rower_id:
			angler.water_stamina = WATER_STAMINA
			continue

		var depth := _props.water_depth_at(angler.position)
		if depth > Player.SWIM_ENTRY_DEPTH:
			var multiplier := WaterZone.DEEP_STAMINA_MULTIPLIER if _props.is_deep_zone_at(angler.position) else 1.0
			angler.water_stamina = maxf(0.0, angler.water_stamina - delta * multiplier)
			if angler.water_stamina <= 0.0001:
				angler.water_stamina = 0.0
				angler.respawn_remaining = RESPAWN_DELAY
				angler.fishing = Fishing.IDLE
				angler.melee_started = -1
				player_drowned.emit(id, angler.position)
				changed = true
		elif depth <= 0.0 and angler.water_stamina < WATER_STAMINA and _has_dry_footing(id, angler.position):
			angler.water_stamina = WATER_STAMINA
	return changed


func _creature_targets() -> Dictionary:
	var targets := {}
	for id in _anglers:
		var angler := _anglers[id]
		if not angler.is_drowned():
			targets[id] = [angler.position, angler.rides_canoe or id == _canoe.rower_id]
	return targets


func _on_creature_attack(source: String, target_id: int, _position: Vector3, damage: int) -> void:
	if target_id == 0:
		_show_boat_bite(source)
		if _mode == Mode.HOST and _anglers.size() > 1:
			_show_boat_bite.rpc(source)
		return
	var angler: Angler = _anglers.get(target_id)
	if angler == null or angler.is_drowned():
		return
	_last_combat_ms = Time.get_ticks_msec()
	angler.health = maxi(0, angler.health - damage)
	angler.tell("被%s咬中 · 生命 %d/%d" % [source, angler.health, TEST_PLAYER_HP])
	if angler.health == 0:
		angler.defeated = true
		angler.respawn_remaining = RESPAWN_DELAY
		angler.fishing = Fishing.IDLE
		angler.melee_started = -1
		if _canoe.rower_id == target_id:
			_canoe.set_rower(0)


@rpc("authority", "call_remote", "reliable")
func _show_boat_bite(source: String) -> void:
	var feedback := Label3D.new()
	feedback.text = "%s撞击木舟" % source
	feedback.font_size = 35
	feedback.outline_size = 7
	feedback.modulate = Color("#ffc086")
	feedback.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_canoe.add_child(feedback)
	feedback.position = Vector3(0, 1.35, 0)
	var fade := feedback.create_tween()
	fade.tween_property(feedback, "position:y", 2.1, 1.15)
	fade.parallel().tween_property(feedback, "modulate:a", 0.0, 1.15)
	fade.tween_callback(feedback.queue_free)


func _has_dry_footing(id: int, point: Vector3) -> bool:
	if id == 1 and (not _player.is_on_floor() or _player.velocity.y > 0.0):
		return false
	var ray := PhysicsRayQueryParameters3D.create(
			point + Vector3.UP * 0.06, point - Vector3.UP * 0.12, 1 | Canoe.HULL_LAYER)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	return not hit.is_empty() and hit["normal"].y > 0.6 and not _props.is_underwater(hit["position"])


func _use_boat(id: int, action: StringName, angler: Angler, now: int) -> void:
	if now < angler.boat_ready_at:
		return
	if angler.hands_busy(now):
		angler.tell("动作结束后再操作木舟。")
		return
	var on_deck := _canoe.is_over_deck(angler.position)
	var sailor := _canoe.rower_id == id
	var by_dock := _boat_at_dock()
	match action:
		&"boat_board":
			if sailor or on_deck or not by_dock or not _near_landing(angler.position):
				return
			var entry := _canoe.boarding.global_position
			if not _boat_space_clear(id, entry, 0.7):
				angler.tell("登船位置有人，请稍等。")
				return
			angler.water_stamina = WATER_STAMINA
			_relocate_player(id, angler, entry, now, Transfer.BOARD)
		&"boat_row":
			if not on_deck or sailor or angler.position.distance_to(_canoe.seat.global_position) > 1.65:
				return
			if _canoe.rower_id != 0 or not _boat_space_clear(id, _canoe.seat.global_position, 0.85):
				angler.tell("划桨位已占用。")
				return
			_canoe.set_rower(id)
			_relocate_player(id, angler, _canoe.seat.global_position, now)
		&"boat_stand":
			if not sailor:
				return
			for exit: Marker3D in _canoe.seat_exits.get_children():
				if _boat_space_clear(id, exit.global_position, 0.7):
					_canoe.set_rower(0)
					_relocate_player(id, angler, exit.global_position, now)
					return
			angler.tell("两侧都有人，请等出座位置空出来。")
		&"boat_leave":
			if (sailor or not on_deck or not by_dock
					or angler.position.distance_to(_landing.global_position) > Canoe.BOARD_RANGE):
				return
			if not _boat_space_clear(id, _landing.global_position, 0.7):
				angler.tell("码头落脚点有人，请稍等。")
				return
			_relocate_player(id, angler, _landing.global_position, now, Transfer.ASHORE)


func _boat_space_clear(id: int, point: Vector3, radius: float) -> bool:
	for peer_id in _anglers:
		if peer_id == id:
			continue
		var offset := _anglers[peer_id].position - point
		if absf(offset.y) < 1.1 and Vector2(offset.x, offset.z).length_squared() < radius * radius:
			return false
	return true


func _relocate_player(id: int, angler: Angler, point: Vector3, now: int,
		transfer := Transfer.REPOSITION) -> void:
	# 船上落脚点以甲板坐标传输，移动中的木舟在两端可以有不同的插值位置。
	var on_deck := transfer == Transfer.BOARD or transfer == Transfer.REPOSITION
	_store_pose(angler, point, angler.yaw, Vector3.ZERO, on_deck)
	angler.boat_ready_at = now + BOARD_LOCK_MS
	var destination := angler.deck_position if on_deck else point
	_receive_transfer(id, destination, transfer, on_deck)
	if _mode == Mode.HOST and _anglers.size() > 1:
		_receive_transfer.rpc(id, destination, transfer, on_deck)


@rpc("authority", "call_remote", "reliable")
func _receive_transfer(id: int, point: Vector3, transfer: Transfer, on_deck: bool) -> void:
	var actor := _player if id == multiplayer.get_unique_id() else _remote_actor(id)
	actor.place_on_foot(_canoe.to_global(point) if on_deck else point)
	if actor != _player and on_deck:
		actor.set_remote_pose(point, actor.avatar.rotation.y, 0.0, _canoe)
	if actor == _player:
		if transfer == Transfer.BOARD or transfer == Transfer.ASHORE:
			actor.first_person = transfer == Transfer.ASHORE
			actor.apply_view_mode()
		elif transfer == Transfer.RESPAWN:
			var forward := -_cabin_spawn.global_basis.z
			actor.camera_rig.rotation.y = atan2(-forward.x, -forward.z)
			actor.pitch_pivot.rotation.x = -0.15


func _boat_focus() -> StringName:
	var feet := _player.global_position
	var on_deck := _canoe.is_over_deck(feet)
	var dock := _landing.global_position
	var by_dock := _boat_at_dock()
	if on_deck:
		var seat := _canoe.seat.global_position
		var dock_alignment := 0.0
		if by_dock and feet.distance_to(dock) <= Canoe.BOARD_RANGE:
			dock_alignment = _look_alignment(dock + Vector3.UP * 0.4)
		if (feet.distance_to(seat) <= 1.65
				and _look_alignment(seat + Vector3.UP * 0.45) > maxf(0.94, dock_alignment)):
			return &"boat_row"
		if dock_alignment > 0.94:
			return &"boat_leave"
	elif (by_dock and _near_landing(feet)
			and _look_alignment(_canoe.to_global(Vector3(0.0, 0.45, 0.20))) > 0.88):
		return &"boat_board"
	return &""


func _near_landing(feet: Vector3) -> bool:
	# 在水里用上半身判定码头交互距离，免得脚沉下去就够不到。
	var reach := feet + Vector3.UP * 0.9 if _props.water_depth_at(feet) > Player.SWIM_ENTRY_DEPTH else feet
	return reach.distance_to(_landing.global_position) <= 1.6


func _boat_at_dock() -> bool:
	return (
		_canoe.is_stopped()
		and _canoe.boarding.global_position.distance_to(_landing.global_position) <= Canoe.BOARD_RANGE
	)


func _look_alignment(point: Vector3) -> float:
	var camera := _player.camera
	return -camera.global_basis.z.dot(camera.global_position.direction_to(point))


func _drop_held(id: int, angler: Angler) -> bool:
	var item := angler.selected()
	if item == Item.EMPTY:
		angler.tell("手上没有可放下的物品。")
		return false
	if not Items.can_drop(item):
		angler.tell("%s是任务物品，不能丢弃。" % Items.LABELS[item])
		return false
	var actor := _player if id == 1 else _remote_actor(id)
	if not actor.controls_enabled or angler.hands_busy(Time.get_ticks_msec()):
		angler.tell("动作结束后才能放下物品。")
		return false
	if not actor.is_holding(Items.KEYS[item]):
		angler.tell("拿稳物品后再放下。")
		return false

	var feet := angler.position
	var facing := Basis(Vector3.UP, angler.yaw)
	var forward := -facing.z
	var space := get_world_3d().direct_space_state
	var height := feet + Vector3.UP * 0.75
	var terrain := PhysicsRayQueryParameters3D.create(height, height + forward * 1.1, 1, [actor.get_rid()])
	var obstacle := space.intersect_ray(terrain)
	var distance := 1.1
	if not obstacle.is_empty():
		distance = height.distance_to(obstacle["position"]) - 0.24
	if distance < 0.48:
		angler.tell("身前没有足够空间放下物品。")
		return false
	terrain.from = height + forward * distance
	terrain.to = terrain.from - Vector3.UP * 2.0
	var ground := space.intersect_ray(terrain)
	if ground.is_empty() or ground["normal"].y < 0.5 or _props.is_underwater(ground["position"]):
		angler.tell("面前没有可放置物品的地面。")
		return false

	var normal: Vector3 = ground["normal"]
	var point: Vector3 = ground["position"] + normal * 0.025
	var ground_basis := Basis.looking_at(forward.slide(normal), normal)
	var rod := angler.rod if item == Item.ROD else -1
	angler.last_drop = _wildlife.drop_item(item, rod, Transform3D(ground_basis, point))
	if item == Item.ROD:
		angler.rod = -1
	angler.remove_selected()
	angler.tell("已放下%s。对准后按 E 拾回。" % Items.LABELS[item])
	return true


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
	angler.wildlife_hits.clear()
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
			var catch_id: int = area.get_meta(&"catch_id", 0) if area.has_meta(&"catch_id") else 0
			var index: int = -catch_id if catch_id > 0 else area.get_meta(&"wildlife_site" if wild else &"practice_target")
			var seen := angler.wildlife_hits.has(index) if wild else (angler.melee_hits & (1 << index)) != 0
			if seen or not MeleeAttack.can_reach(space, source, area, actor.get_rid()):
				continue
			if wild:
				angler.wildlife_hits[index] = true
				var wounded := _wildlife.damage_catch(catch_id, MeleeAttack.TEST_DAMAGE) if catch_id > 0 \
						else _wildlife.damage(index, test_wildlife_damage, id)
				if not wounded:
					continue
				damaged = true
			else:
				angler.melee_hits |= 1 << index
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
		_player.trigger_melee_hitstop(heavy)


func _effective_firearm_def(angler: Angler, weapon_id: StringName) -> FirearmDefs.FirearmDef:
	var rank := angler.weapon_state.get_mastery_rank(weapon_id) if angler != null else 0
	return FirearmDefs.resolve_effective(weapon_id, null, rank, firearm_test_damage)


func _start_reload(angler: Angler, now: int) -> void:
	var held := angler.selected()
	if not Items.is_firearm(held):
		return
	var key := Items.KEYS[held]
	var def := _effective_firearm_def(angler, key)
	if def == null or angler.reload_weapon != &"":
		return
	var current_ammo := int(angler.ammo.get(key, def.mag_size))
	if current_ammo >= def.mag_size:
		angler.tell("%s弹匣已满。" % Items.LABELS[held])
		return
	angler.reload_weapon = key
	angler.reload_started = now
	angler.reload_until = now + roundi(def.reload_sec * 1000.0)
	angler.tell("正在为%s换弹…" % Items.LABELS[held])


func _tick_firearms(delta: float, now: int) -> bool:
	var changed := false
	var now_sec := float(now) / 1000.0
	for id in _anglers:
		var angler := _anglers[id]
		var held := angler.selected()
		if Items.is_firearm(held):
			var key := Items.KEYS[held]
			var def := _effective_firearm_def(angler, key)
			var actor: Player = _player if id == 1 else _remote_players.get(id)
			var on_floor: bool = actor.is_on_floor() if (actor != null and id == 1) else true
			FirearmRules.step_state(angler.shot_state, def, angler.speed, on_floor, delta, now_sec)
		if angler.reload_weapon != &"":
			if not Items.is_firearm(held) or Items.KEYS[held] != angler.reload_weapon or angler.is_drowned():
				angler.cancel_reload()
				changed = true
			elif now >= angler.reload_until:
				var def := _effective_firearm_def(angler, angler.reload_weapon)
				if def != null:
					angler.ammo[angler.reload_weapon] = def.mag_size
				angler.cancel_reload()
				angler.tell("换弹完成。")
				changed = true
	return changed


func _update_local_firearm(delta: float, now: int) -> void:
	var own := _own_state()
	var held := int(own.get("held", Item.EMPTY))
	var rowing := _canoe.rower_id == multiplayer.get_unique_id()
	var is_gun := Items.is_firearm(held) and not rowing and not _player.drowned
	var key := Items.KEYS[held] if is_gun else &""
	if key != _local_held_firearm:
		_local_held_firearm = key
		_local_shot_state.reset()
		_firearm_trigger_held = false
	if not is_gun:
		_player.set_firearm_ads(false, 1.0, false)
		_player.set_firearm_reload_progress(0.0)
		_hud.update_firearm_hud(false, "", 0, 0, false, 0.0, 0.0, _player.camera.fov, false, false, 1.0, rowing)
		return

	var def := FirearmDefs.resolve_effective(key, null, 0, firearm_test_damage)
	var now_sec := float(now) / 1000.0
	var planar_speed := Vector2(_player.velocity.x, _player.velocity.z).length()
	FirearmRules.step_state(_local_shot_state, def, planar_speed, _player.is_on_floor(), delta, now_sec)

	var reload_key: StringName = StringName(str(own.get("reload_weapon", "")))
	var reloading := reload_key == key
	var reload_rem_ms := int(own.get("reload_remaining_ms", 0))
	var reload_dur_ms := maxi(1, int(own.get("reload_duration_ms", 1)))
	if reloading:
		_local_shot_state.ads_active = false
		var elapsed_ratio := clampf(1.0 - float(reload_rem_ms) / float(reload_dur_ms), 0.0, 1.0)
		_player.set_firearm_reload_progress(elapsed_ratio)
	else:
		_player.set_firearm_reload_progress(0.0)

	var zoom_idx := clampi(_local_shot_state.ads_zoom_index, 0, maxi(0, def.ads_zoom_levels.size() - 1))
	var zoom_level := def.ads_zoom_levels[zoom_idx] if not def.ads_zoom_levels.is_empty() else 1.0
	var scope_active := key == &"sniper" and _local_shot_state.ads_active and _player.first_person and not reloading
	_player.set_firearm_ads(_local_shot_state.ads_active and not reloading, zoom_level, scope_active)

	if _firearm_trigger_held and def.fire_mode == FirearmDefs.FireMode.AUTO \
			and _can_play() and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_try_local_fire(now)

	var ammo_map: Dictionary = own.get("ammo", {})
	var mag := int(ammo_map.get(String(key), ammo_map.get(key, def.mag_size)))
	var spread_deg := FirearmRules.current_spread_deg(_local_shot_state, def)
	var settled := now_sec <= _local_shot_state.settled_flash_until
	_hud.update_firearm_hud(true, Items.LABELS[held], mag, def.mag_size, reloading,
			float(reload_rem_ms) / 1000.0, spread_deg, _player.camera.fov, settled, scope_active, zoom_level, rowing)


func _try_local_fire(now: int) -> void:
	if _local_held_firearm == &"" or now < _local_fire_ready_at:
		return
	var own := _own_state()
	if StringName(str(own.get("reload_weapon", ""))) != &"":
		return
	var def := FirearmDefs.resolve_effective(_local_held_firearm, null, 0, firearm_test_damage)
	if def == null:
		return
	var ammo_map: Dictionary = own.get("ammo", {})
	var mag := int(ammo_map.get(String(_local_held_firearm), ammo_map.get(_local_held_firearm, def.mag_size)))
	if mag <= 0:
		_send_action(&"reload")
		return
	_local_fire_ready_at = now + roundi(def.shot_interval_sec() * 1000.0)
	var origin := _player.camera.global_position
	var aim_dir := -_player.camera.global_basis.z
	_send_fire_intent(_local_held_firearm, origin, aim_dir, _local_shot_state.ads_active)


func _send_fire_intent(weapon_id: StringName, origin: Vector3, aim_dir: Vector3, ads_active: bool) -> void:
	if _mode == Mode.CLIENT:
		_request_fire_weapon.rpc_id(1, weapon_id, origin, aim_dir, ads_active)
	elif _mode != Mode.CONNECTING:
		_handle_fire_weapon(1, weapon_id, origin, aim_dir, ads_active)


@rpc("any_peer", "call_remote", "reliable")
func _request_fire_weapon(weapon_id: StringName, origin: Vector3, aim_dir: Vector3, ads_active: bool) -> void:
	if _mode == Mode.HOST:
		_handle_fire_weapon(multiplayer.get_remote_sender_id(), weapon_id, origin, aim_dir, ads_active)


func _handle_fire_weapon(id: int, weapon_id: StringName, origin: Vector3, aim_dir: Vector3, ads_active: bool) -> bool:
	if not _anglers.has(id):
		return false
	var angler := _anglers[id]
	var now := Time.get_ticks_msec()
	if angler.is_drowned() or _canoe.rower_id == id or now < angler.boat_ready_at:
		return false
	var held := angler.selected()
	if not Items.is_firearm(held) or Items.KEYS[held] != weapon_id:
		return false
	if angler.reload_weapon != &"" or now < angler.fire_ready_at:
		return false
	var def := _effective_firearm_def(angler, weapon_id)
	if def == null:
		return false
	var mag := int(angler.ammo.get(weapon_id, def.mag_size))
	if mag <= 0:
		angler.tell("%s弹匣已空，按 R 换弹。" % Items.LABELS[held])
		_publish()
		return false
	if not origin.is_finite() or not aim_dir.is_finite() or aim_dir.length_squared() < 0.25:
		return false
	var eye_origin := angler.position + Vector3.UP * 1.55
	var ray_origin := origin if origin.distance_to(eye_origin) <= 2.4 else eye_origin

	angler.ammo[weapon_id] = mag - 1
	angler.fire_ready_at = now + roundi(def.shot_interval_sec() * 1000.0)
	if ads_active and not angler.shot_state.ads_active:
		angler.shot_state.ads_entered_sec = float(now) / 1000.0
	angler.shot_state.ads_active = ads_active
	var shot := FirearmRules.apply_shot(angler.shot_state, def, float(now) / 1000.0, _firearm_rng)
	var shot_dir := FirearmRules.perturbed_direction(
		aim_dir.normalized(),
		float(shot["spread_deg"]),
		float(shot["pre_pitch_deg"]),
		float(shot["pre_yaw_deg"]),
		_firearm_rng
	)

	var actor := _player if id == 1 else _remote_actor(id)
	var space := get_world_3d().direct_space_state
	var max_dist := def.effective_range * 2.0
	var hit := FirearmRules.cast_shot_ray(space, ray_origin, shot_dir, max_dist, 1 | MELEE_LAYERS, [actor.get_rid()])
	var hit_pos := ray_origin + shot_dir * max_dist
	var hit_normal := -shot_dir
	var target_idx := -1
	var damage := 0
	var is_headshot := false
	var hit_anything := false

	if not hit.is_empty():
		hit_pos = hit["position"]
		hit_normal = hit["normal"]
		var collider: Object = hit["collider"]
		var dist := ray_origin.distance_to(hit_pos)
		if collider is Area3D:
			var area := collider as Area3D
			if area.collision_layer == Wildlife.HIT_LAYER:
				hit_anything = true
				is_headshot = hit_pos.y >= area.global_position.y + 0.16
				damage = FirearmRules.compute_damage(def, dist, is_headshot, firearm_test_damage)
				var catch_id: int = area.get_meta(&"catch_id", 0) if area.has_meta(&"catch_id") else 0
				if catch_id > 0:
					_wildlife.damage_catch(catch_id, damage)
				else:
					var site_idx: int = area.get_meta(&"wildlife_site", -1)
					if site_idx >= 0:
						_wildlife.damage(site_idx, damage, id)
			elif area.has_meta(&"practice_target"):
				hit_anything = true
				target_idx = int(area.get_meta(&"practice_target", -1))
				is_headshot = bool(area.get_meta(&"headshot", false))
				damage = FirearmRules.compute_damage(def, dist, is_headshot, firearm_test_damage)
		if hit_anything and is_headshot:
			angler.weapon_state.record_mastery_event(weapon_id, &"headshot", 1)
		if hit_anything and bool(shot["instant_scope"]):
			angler.weapon_state.record_mastery_event(weapon_id, &"instant_scope", 1)
		if hit_anything and bool(shot["counter_strafed"]):
			angler.weapon_state.record_mastery_event(weapon_id, &"counter_strafe", 1)

	var bolt_dur := def.shot_interval_sec() if def.fire_mode == FirearmDefs.FireMode.BOLT else 0.0
	var pitch_kick := float(shot["pitch_kick_deg"])
	var yaw_kick := float(shot["yaw_kick_deg"])
	var instant := bool(shot["instant_scope"]) and hit_anything
	_receive_firearm_shot(id, weapon_id, hit_pos, hit_normal, target_idx, damage, is_headshot,
			instant, pitch_kick, yaw_kick, bolt_dur, hit_anything)
	if _mode == Mode.HOST and _anglers.size() > 1:
		_receive_firearm_shot.rpc(id, weapon_id, hit_pos, hit_normal, target_idx, damage, is_headshot,
				instant, pitch_kick, yaw_kick, bolt_dur, hit_anything)
	_publish()
	return true


@rpc("authority", "call_remote", "reliable")
func _receive_firearm_shot(
	id: int,
	weapon_id: StringName,
	hit_pos: Vector3,
	hit_normal: Vector3,
	target_idx: int,
	damage: int,
	is_headshot: bool,
	is_instant_scope: bool,
	pitch_kick: float,
	yaw_kick: float,
	bolt_dur: float,
	hit_anything: bool
) -> void:
	var actor: Player = _player if id == multiplayer.get_unique_id() else _remote_players.get(id)
	var muzzle: Vector3 = actor.firearm_muzzle_world_position() if actor != null else hit_pos
	if actor != null:
		actor.play_firearm_recoil(pitch_kick, yaw_kick, bolt_dur)
	_spawn_firearm_vfx(muzzle, hit_pos, is_headshot)
	if target_idx >= 0:
		var lbl := ("爆头 -%d" if is_headshot else "-%d") % damage
		_props.practice.show_hit(target_idx, muzzle, weapon_id == &"sniper" or is_headshot, lbl, is_headshot)
		_props.practice.show_bullet_impact(hit_pos, hit_normal, is_headshot)
	if id == multiplayer.get_unique_id() and hit_anything:
		_hud.show_firearm_hit(is_headshot, is_instant_scope)


func _spawn_firearm_vfx(muzzle: Vector3, hit_pos: Vector3, is_headshot: bool) -> void:
	# 短暂枪口火光
	var flash := MeshInstance3D.new()
	var flash_sphere := SphereMesh.new()
	flash_sphere.radius = 0.055
	flash_sphere.height = 0.11
	flash_sphere.radial_segments = 8
	flash_sphere.rings = 4
	var flash_mat := StandardMaterial3D.new()
	flash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flash_mat.albedo_color = Color("#ffe599")
	flash_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	flash_sphere.material = flash_mat
	flash.mesh = flash_sphere
	flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(flash)
	flash.global_position = muzzle
	var ft := create_tween()
	ft.tween_property(flash_mat, "albedo_color:a", 0.0, 0.06)
	ft.tween_callback(flash.queue_free)

	# 0.08s 淡出细曳光弹道线
	var dist := muzzle.distance_to(hit_pos)
	if dist < 0.25:
		return
	var beam := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.006
	cyl.bottom_radius = 0.006
	cyl.height = dist
	cyl.radial_segments = 6
	var beam_mat := StandardMaterial3D.new()
	beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beam_mat.albedo_color = Color("#ffe066") if is_headshot else Color("#ffd58c")
	beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cyl.material = beam_mat
	beam.mesh = cyl
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(beam)
	var dir := (hit_pos - muzzle).normalized()
	beam.global_position = muzzle.lerp(hit_pos, 0.5)
	beam.global_basis = Basis(Quaternion(Vector3.UP, dir))
	var bt := create_tween()
	bt.tween_property(beam_mat, "albedo_color:a", 0.0, 0.08)
	bt.tween_callback(beam.queue_free)


func _pickup_loot(id: int, angler: Angler, token: int) -> void:
	var actor := _player if id == 1 else _remote_actor(id)
	var group := _wildlife.loot_in_reach(token, angler.position, actor.get_rid())
	if group.is_empty():
		return
	var rod := _wildlife.dropped_rod(token)
	if group.has(Item.ROD) and angler.rod >= 0:
		angler.tell("你已经有一根木杆。")
		return
	if group.size() > 1 and angler.items.count(Item.EMPTY) < group.size():
		angler.tell("拾取这组掉落需要 %d 个空位。" % group.size())
		return
	if group.size() == 1 and not _give_item(angler, group[0]):
		return
	if group.size() > 1:
		for item in group:
			_give_item(angler, item)
	if rod >= 0:
		angler.rod = rod
	if _wildlife.is_player_killed_rabbit_loot(token):
		record_rabbit_guide_kill(1)
	_wildlife.claim(token, Time.get_ticks_msec())
	angler.tell("已拾取%s" % Wildlife.describe(group))


func _give_item(angler: Angler, item: int) -> bool:
	if Items.is_shop_bait(item):
		if angler.bait.add(item):
			return true
		angler.tell("鱼饵栏已满。")
		return false
	var slot := angler.items.find(Item.EMPTY)
	if slot >= 0:
		var was_empty_handed := angler.selected() == Item.EMPTY
		angler.items[slot] = item
		if was_empty_handed:
			angler.active = slot
		return true
	if angler.overflow != Item.EMPTY or not Items.can_drop(item) or angler.hands_busy(Time.get_ticks_msec()):
		angler.tell("快捷栏已满，先腾出空位再拾取。")
		return false
	angler.active = -1
	angler.overflow = item
	return true


func _use_weapon_display(angler: Angler, item: int) -> void:
	var label: String = Items.LABELS[item]
	if angler.selected() == item:
		angler.remove_selected()
		angler.tell("已将%s归还陈列架。" % label)
		return
	if (_weapon_mask() & (1 << item)) != 0:
		return
	if _give_item(angler, item):
		angler.tell("已拾取%s。" % label)


func _take_rod(angler: Angler) -> void:
	if angler.rod >= 0:
		angler.tell("你已经有一根木杆。")
		return
	var available := _rod_mask()
	if available == 0:
		angler.tell("木杆架暂时没有可取的木杆。")
		return
	if not _give_item(angler, Item.ROD):
		return
	for index in range(MAX_PLAYERS):
		if (available & (1 << index)) != 0:
			angler.rod = index
			break
	angler.tell("已拾取木杆。")


func _fish(angler: Angler, aim: Vector3) -> void:
	var now := Time.get_ticks_msec()
	match angler.fishing:
		Fishing.IDLE:
			if angler.selected() != Item.ROD:
				angler.tell("先按对应数字键拿出木杆。")
			else:
				if not aim.is_finite() or aim.length_squared() < 0.5 or aim.length_squared() > 1.5:
					return
				angler.cast_aim = aim.normalized()
				angler.trajectory = {}
				angler.hooked_item = Item.EMPTY
				angler.deep_fishing = false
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
				angler.tell("渔获脱钩了。")
		Fishing.ON_GROUND:
			_begin_fishing_phase(angler, Fishing.MISSED, now)
			angler.tell("正在收回落地的浮漂。")


func _begin_fishing_phase(angler: Angler, phase: int, now: int) -> void:
	angler.fishing = phase
	angler.phase_started = now
	var duration := Fishing.duration(phase)
	if phase == Fishing.FLIGHT:
		duration = maxi(1, roundi(angler.trajectory["seconds"] * 1000.0))
	elif angler.deep_fishing and Items.fish_tier(angler.hooked_item) > 0:
		if phase == Fishing.BITE:
			duration = FishingRules.DEEP_BITE_MS
		elif phase == Fishing.REELING:
			duration = FishingRules.DEEP_REEL_MS
	angler.deadline = now + duration


func _resolve_bite(angler: Angler, now: int) -> void:
	var slot := angler.bait.active
	var bait := angler.bait.items[slot] if slot >= 0 else Item.EMPTY
	angler.hooked_item = FishingRules.roll_catch(bait, angler.deep_fishing, _fishing_rng)
	if angler.hooked_item == Item.EMPTY:
		_begin_fishing_phase(angler, Fishing.MISSED, now)
		angler.tell("没有咬钩，已收回鱼线。")
		return
	var consumed := FishingRules.consume_on_bite(bait, _fishing_rng)
	if consumed:
		angler.bait.consume(slot)
	_begin_fishing_phase(angler, Fishing.BITE, now)
	angler.tell("咬钩了！按 E 或左键收线。" if not consumed else "咬钩了！消耗 1 份%s，按 E 或左键收线。" % Items.LABELS[bait])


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
	if angler.selected() == Item.EMPTY:
		angler.active = slot
	_roast_started = now if replace_raw else -1
	var quality := "良好" if is_good else "普通"
	if replace_raw:
		angler.tell("取得%s烤蟹，另一只生蟹已上架。预计 30 秒。" % quality)
	else:
		angler.tell("取得%s烤蟹。再按 E 可打包。" % quality)


func _raw_crab_slot(angler: Angler) -> int:
	if angler.active >= 0 and angler.items[angler.active] == Item.CRAB:
		return angler.active
	return angler.items.find(Item.CRAB)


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
	for id in _anglers:
		var angler := _anglers[id]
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
						angler.deep_fishing = _props.is_deep_zone_at(angler.trajectory["landing"])
						_begin_fishing_phase(angler, Fishing.WAITING, now)
						angler.tell("浮漂落入%s，等待咬钩。" % ("深水区" if angler.deep_fishing else "浅水区"))
					Fishing.HIT_LAND:
						_begin_fishing_phase(angler, Fishing.ON_GROUND, now)
						angler.tell("浮漂落在地上了。")
					_:
						_begin_fishing_phase(angler, Fishing.MISSED, now)
						angler.tell("没有落点，已收回鱼线。")
			Fishing.WAITING:
				_resolve_bite(angler, now)
			Fishing.BITE:
				_begin_fishing_phase(angler, Fishing.MISSED, now)
				angler.tell("渔获脱钩了，正在收回鱼线。")
			Fishing.REELING:
				var hostile := angler.deep_fishing and Items.fish_tier(angler.hooked_item) > 0
				_wildlife.spawn_catch(angler.hooked_item, id, hostile, angler.position, angler.trajectory["landing"], now)
				angler.tell("%s被拉出水面，正在攻击！" % Items.LABELS[angler.hooked_item] if hostile
						else "%s落在身边 · 按 E 拾取，别让它逃走。" % Items.LABELS[angler.hooked_item])
				angler.hooked_item = Item.EMPTY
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
		var min_alignment := 0.95 if Items.is_display_weapon(key) else 0.78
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
	var notice: String = own.get("notice", "") if now < _notice_until else ""
	if _player.drowned:
		_wildlife.clear_focus()
		var message := "被击倒了 · 2 秒后在小屋复活" if own.get("defeated", false) \
				else ("溺水了 · 2 秒后在小屋复活" if _snapshot.size() == 1 else "溺水了")
		_hud.show_prompt(message, "")
		return
	if _canoe.rower_id == multiplayer.get_unique_id():
		_wildlife.clear_focus()
		_hud.show_prompt("W 前进  ·  S 后退  ·  A / D 转向  ·  E 起身", notice)
		return
	if int(own.get("fishing", Fishing.IDLE)) != Fishing.IDLE:
		_wildlife.clear_focus()
	match int(own.get("fishing", 0)):
		Fishing.WINDUP, Fishing.FLIGHT: prompt = "抛竿中"
		Fishing.WAITING: prompt = "等待浮漂下沉…"
		Fishing.BITE: prompt = "咬钩了  ·  [E / 左键] 收线"
		Fishing.ON_GROUND: prompt = "浮漂落地  ·  [E / 左键] 收线"
		Fishing.REELING, Fishing.MISSED: prompt = "收线中"
		_:
			match _boat_focus():
				&"boat_board": prompt = "[E] 登上木舟"
				&"boat_row": prompt = "[E] 坐下划桨" if _canoe.rower_id == 0 else "划桨位已占用"
				&"boat_leave": prompt = "[E] 回到码头"
			if prompt != "":
				_wildlife.clear_focus()
				_hud.show_prompt(prompt, notice)
				return
			var loot := _wildlife.focus(_player.camera, _player.global_position, _player.get_rid())
			if loot > 0:
				_hud.show_prompt(_wildlife.pickup_prompt(loot), notice)
				return
			var focused := _focus()
			match focused:
				&"rack": prompt = "[E] 拾取木杆"
				&"camp":
					if int(own.get("held", Item.EMPTY)) == Item.CAMP_KEY:
						prompt = "[E] 使用营地钥匙升至 1 级" if get_camp_level() == 0 else "营地已是 1 级（钥匙不消耗）"
					else:
						prompt = _camp_prompt(own)
				&"camp_upgrade": prompt = _upgrade_prompt(own)
				&"camp_seat": prompt = _seat_prompt()
				&"pistol_crate": prompt = _pistol_crate_prompt()
				&"camp_shop": prompt = "[E] 打开营地商店"
				&"rabbit_guide": prompt = "[E] 与兔子向导对话 / 兑换召唤物"
				&"boss_summon": prompt = _boss_summon_prompt()
				_:
					if Items.is_display_weapon(focused):
						prompt = _weapon_prompt(own, Items.KEYS.find(focused))
					elif own.get("held", Item.EMPTY) == Item.ROD:
						prompt = "[E / 左键] 抛竿"
					elif Items.is_firearm(int(own.get("held", Item.EMPTY))):
						var key := Items.KEYS[int(own.get("held", Item.EMPTY))]
						prompt = "[左键] 射击 · [右键] 开镜 · [R] 换弹" if key == &"sniper" \
								else "[左键] 射击 · [右键] 瞄准 · [R] 换弹"
					elif _player.can_melee_attack():
						var key := Items.KEYS[int(own.get("held", Item.EMPTY))]
						prompt = "[左键] 挥击" if Items.is_long_weapon(key) else "[左键] 刺击"
	if prompt.is_empty() and _player.swimming:
		prompt = "[空格] 在水面起跳"
		if _props.is_deep_zone_at(_player.global_position):
			prompt = "深水区  ·  " + prompt
	_hud.show_prompt(prompt, notice)


func _weapon_prompt(own: Dictionary, item: int) -> String:
	var label: String = Items.LABELS[item]
	var items: PackedInt32Array = own.get("items", PackedInt32Array())
	if own.get("held", Item.EMPTY) == item:
		return "[E] 归还%s" % label
	var slot := items.find(item)
	if slot >= 0:
		return "[%d] 拿出%s" % [slot + 1, label]
	if (_weapons_in_use & (1 << item)) != 0:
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
	var mask := ((1 << MAX_PLAYERS) - 1) & ~_wildlife.dropped_rod_mask()
	for angler in _anglers.values():
		if angler.rod >= 0:
			mask &= ~(1 << angler.rod)
	return mask


func _weapon_mask() -> int:
	var occupied := _wildlife.dropped_weapon_mask()
	for angler in _anglers.values():
		if Items.is_display_weapon(Items.KEYS[angler.overflow]):
			occupied |= 1 << angler.overflow
		for item in angler.items:
			if Items.is_display_weapon(Items.KEYS[item]):
				occupied |= 1 << item
	return occupied


func _publish() -> void:
	var players := {}
	var now := Time.get_ticks_msec()
	for id in _anglers:
		var angler := _anglers[id]
		players[id] = {"game_id": angler.game_id, "items": angler.items, "active": angler.active, "held": angler.selected(),
				"bait": angler.bait.items, "bait_counts": angler.bait.counts, "active_bait": angler.bait.active,
				"overflow": angler.overflow, "last_drop": angler.last_drop,
				"fishing": angler.fishing, "rod": angler.rod,
				"phase_ms": now - angler.phase_started if angler.fishing != Fishing.IDLE else 0,
				"phase_duration_ms": angler.deadline - angler.phase_started,
				"hooked_item": angler.hooked_item if angler.fishing == Fishing.REELING else Item.EMPTY,
				"aim": angler.cast_aim, "trajectory": angler.trajectory if angler.fishing != Fishing.IDLE else {},
				"notice": angler.notice,
				"notice_index": angler.notice_index, "packed": angler.packed, "drowned": angler.is_drowned(),
				"health": angler.health, "defeated": angler.defeated,
				"ammo": {
					"pistol": int(angler.ammo.get(&"pistol", 12)),
					"rifle": int(angler.ammo.get(&"rifle", 25)),
					"sniper": int(angler.ammo.get(&"sniper", 5)),
				},
				"reload_weapon": String(angler.reload_weapon),
				"reload_remaining_ms": maxi(0, angler.reload_until - now) if angler.reload_weapon != &"" else 0,
				"reload_duration_ms": maxi(1, angler.reload_until - angler.reload_started) if angler.reload_weapon != &"" else 1}
	var rods := _rod_mask()
	var weapons := _weapon_mask()
	var roast_time := _roast_elapsed(now)
	var wildlife := _wildlife.snapshot()
	var drops := _wildlife.drop_snapshot()
	var catches := _wildlife.catch_snapshot()
	var boat := _canoe.snapshot()
	var camp_state := _build_camp_state()
	_receive_state(players, _points, rods, roast_time, weapons, wildlife, drops, catches, boat, _highest_bait_island, camp_state)
	if _mode == Mode.HOST and _anglers.size() > 1:
		_receive_state.rpc(players, _points, rods, roast_time, weapons, wildlife, drops, catches, boat, _highest_bait_island, camp_state)


@rpc("authority", "call_remote", "reliable")
func _receive_state(players: Dictionary, points: int, rods: int, roast_time: int, weapons: int,
		wildlife: Array, drops: Dictionary, catches: Dictionary, boat: Array, shop_island: int,
		camp_state: Dictionary = {}) -> void:
	var self_id := multiplayer.get_unique_id()
	if not players.has(self_id):
		return
	var joined := _mode == Mode.CONNECTING
	if joined:
		_mode = Mode.CLIENT
		_canoe.set_replica(true)
		_wildlife.set_replica(true)
		_respawn_local()
		_last_notice = -1
		_show_menu(false)
	if _mode == Mode.CLIENT:
		_canoe.apply_snapshot(boat, joined)
	var previous := _snapshot
	_snapshot = players
	_update_room_members(players.size())
	_weapons_in_use = weapons
	_roast_stage = Cooking.stage(roast_time)
	_roast_view_started = Time.get_ticks_msec() - roast_time if roast_time >= 0 else -1
	_show_roast(roast_time)
	_props.update_rack(rods)
	_props.update_weapons(weapons)
	_wildlife.apply_snapshot(wildlife)
	_wildlife.apply_drops(drops)
	_wildlife.apply_catches(catches)
	var occupied_rods := 0
	for id in _remote_players.keys():
		if id == self_id or not players.has(id):
			_remote_players[id].queue_free()
			_remote_players.erase(id)
	for id: int in players:
		var actor := _player if id == self_id else _remote_actor(id)
		if id != self_id:
			actor.show_game_id(players[id]["game_id"])
		var item: int = players[id]["held"]
		var last_drop: int = players[id]["last_drop"]
		var just_dropped: bool = last_drop != 0 and previous.has(id) and previous[id]["last_drop"] != last_drop
		actor.show_held_item(Items.KEYS[item], just_dropped)
		actor.set_drowned(players[id]["drowned"])
		var rowing := id == _canoe.rower_id
		if rowing:
			actor.set_rowing(_canoe.seat, _canoe.right_grip, _canoe.left_grip)
		else:
			actor.set_rowing(null)
		var rod: int = players[id]["rod"]
		if rod >= 0:
			occupied_rods |= 1 << rod
			_props.update_cast(rod, actor if item == Item.ROD and not rowing and not actor.drowned else null, players[id])
	_props.clear_unused_casts(occupied_rods)

	var own := _own_state()
	_props.show_interaction_signs(own["fishing"] == Fishing.IDLE)
	var items: PackedInt32Array = own["items"]
	var objective := "到木杆架钓蟹，或转身沿路牌前往近战练习区"
	if own["overflow"] != Item.EMPTY:
		objective = "临时手持%s · Q 放下，或按数字键换手" % Items.LABELS[own["overflow"]]
	elif _cooked_slot(items, own["active"]) >= 0:
		objective = "把烤蟹带回篝火打包"
	elif items.has(Item.CRAB):
		objective = "把螃蟹带回篝火烤制"
	elif items.has(Item.CAMP_KEY) and int(camp_state.get("camp_level", _camp_level)) == 0:
		objective = "手持营地钥匙回篝火【升营桩】按 E 升至 1 级"
	elif int(camp_state.get("camp_level", _camp_level)) >= 1 and not bool((camp_state.get("pistol_granted", {}) as Dictionary).get(_game_id, false)):
		objective = "营地已升至 1 级 · 前往【手枪箱】或商店免费领取手枪"
	elif own["packed"]:
		objective = "营地已完成出餐 · 可继续钓蟹"
	elif Items.MELEE_SCENES.has(Items.KEYS[own["held"]]):
		objective = "手持%s · 从近战练习区往内陆试猎" % Items.LABELS[own["held"]]
	elif items.has(Item.ROD):
		objective = "拿出木杆，瞄向水面抛竿"
	if own["notice_index"] != _last_notice:
		_last_notice = own["notice_index"]
		_notice_until = Time.get_ticks_msec() + 3800
	_hud.show_inventory(items, own["active"], points, objective, own["bait"], own["bait_counts"], own["active_bait"], int(camp_state.get("camp_level", _camp_level)))
	_hud.player_panel.show_bait_shop(shop_island, points)
	_apply_camp_state(camp_state, points, items)


func _remote_actor(id: int) -> Player:
	if not _remote_players.has(id):
		var actor := PLAYER_SCENE.instantiate() as Player
		actor.local_controlled = false
		actor.water_depth_at = _props.water_depth_at
		actor.position = to_local(_spawn + Vector3(0, 0, 0.8))
		add_child(actor)
		_remote_players[id] = actor
	return _remote_players[id]


func _store_pose(angler: Angler, pos: Vector3, yaw: float, velocity: Vector3, on_deck := false) -> void:
	angler.position = pos
	angler.yaw = wrapf(yaw, -PI, PI)
	angler.speed = minf(Vector2(velocity.x, velocity.z).length(), 12.0)
	angler.rides_canoe = on_deck
	if on_deck:
		angler.deck_position = _canoe.to_local(pos)


@rpc("any_peer", "call_remote", "unreliable_ordered", 1)
func _submit_pose(pos: Vector3, yaw: float, velocity: Vector3, rowing: Vector2, on_deck: bool) -> void:
	var id := multiplayer.get_remote_sender_id()
	if _mode != Mode.HOST or not _anglers.has(id):
		return
	if not pos.is_finite() or not is_finite(yaw) or not velocity.is_finite():
		return
	var now := Time.get_ticks_msec()
	if _canoe.rower_id == id:
		if rowing.is_finite():
			_canoe.drive = rowing.clamp(-Vector2.ONE, Vector2.ONE)
			_remote_rowing_until = now + 350
		return
	if absf(pos.x) > 256.0 or absf(pos.z) > 256.0 or absf(pos.y) > 128.0:
		return
	var angler := _anglers[id]
	if now < angler.boat_ready_at:
		return
	var world_position := _canoe.to_global(pos) if on_deck else pos
	if on_deck and not _canoe.is_over_deck(world_position):
		return
	_store_pose(angler, world_position, yaw, velocity, on_deck)
	_remote_actor(id).set_remote_pose(pos, angler.yaw, angler.speed, _canoe if on_deck else null)


@rpc("authority", "call_remote", "unreliable_ordered", 1)
func _receive_poses(poses: Dictionary, boat: Array, wildlife_motion: Array) -> void:
	if _mode == Mode.CLIENT and boat[2] == _canoe.rower_id:
		_canoe.apply_snapshot(boat)
	_wildlife.apply_motion(wildlife_motion)
	for id in _remote_players:
		if poses.has(id):
			var pose: Array = poses[id]
			_remote_players[id].set_remote_pose(pose[0], pose[1], pose[2], _canoe if pose[3] else null)


func _new_angler(game_id: String) -> Angler:
	var angler := Angler.new()
	angler.game_id = game_id
	angler.items.resize(Items.SLOT_COUNT)
	angler.position = _spawn
	angler.yaw = -PI / 2.0
	return angler


func _show_menu(open: bool) -> void:
	if open and _hud.player_panel.visible:
		_hud.set_player_panel_open(false, _player.avatar, _game_id)
	if open and _hud.camp_panel.visible:
		_hud.set_camp_panel_open(CampPanel.TabMode.NONE)
	_hud.set_menu_open(open)
	_player.controls_enabled = not open and not _cutscene_active
	_player.set_pointer_captured(not open and not _cutscene_active)


func _show_player_panel(open: bool) -> void:
	if open and _hud.camp_panel.visible:
		_hud.set_camp_panel_open(CampPanel.TabMode.NONE)
	_hud.set_player_panel_open(open, _player.avatar, _game_id)
	_player.controls_enabled = not open and not _cutscene_active
	_player.set_pointer_captured(not open and not _cutscene_active)


func _show_camp_panel(tab_mode: int) -> void:
	var open := tab_mode != CampPanel.TabMode.NONE
	if open and _hud.menu.visible:
		_hud.set_menu_open(false)
	if open and _hud.player_panel.visible:
		_hud.set_player_panel_open(false, _player.avatar, _game_id)
	_hud.set_camp_panel_open(tab_mode)
	if open:
		_refresh_camp_panel_ui()
	_player.controls_enabled = not open and not _cutscene_active
	_player.set_pointer_captured(not open and not _cutscene_active)


func _host() -> void:
	if not _ready_to_play or _mode != Mode.OFFLINE:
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
	_room_address = " / ".join(addresses) if not addresses.is_empty() else "127.0.0.1（本机）"
	_update_room_members(_anglers.size())


func _join(address: String) -> void:
	if not _ready_to_play or _mode != Mode.OFFLINE:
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
	_room_address = ip
	_connection_deadline = Time.get_ticks_msec() + JOIN_TIMEOUT_SECONDS * 1000
	multiplayer.multiplayer_peer = peer
	_hud.update_room("局域网 · 连接中", "正在加入 %s（UDP %d）…\n最多等待 %d 秒。"
			% [ip, PORT, JOIN_TIMEOUT_SECONDS], false)


func _update_room_members(count: int) -> void:
	if (_mode != Mode.HOST and _mode != Mode.CLIENT) or _room_count == count:
		return
	_room_count = count
	var role := "房主" if _mode == Mode.HOST else "已连接"
	_hud.update_room("局域网 · %s · %d/%d" % [role, count, MAX_PLAYERS],
			"房主 IP：%s\nUDP %d · 营地点数全队共享" % [_room_address, PORT], false)


func _ask_to_join() -> void:
	if _mode == Mode.CONNECTING:
		_register_angler.rpc_id(1, _game_id)


@rpc("any_peer", "call_remote", "reliable")
func _register_angler(game_id: String) -> void:
	if _mode != Mode.HOST:
		return
	var id := multiplayer.get_remote_sender_id()
	if not _anglers.has(id):
		if not _is_valid_game_id(game_id):
			return
		_anglers[id] = _new_angler(game_id)
	_publish()


func _remove_angler(id: int) -> void:
	if _mode != Mode.HOST or not _anglers.has(id):
		return
	var departing := _anglers[id]
	_anglers.erase(id)
	if _canoe.rower_id == id:
		_canoe.set_rower(0)
	if _camp_seat_occupant == id:
		_camp_seat_occupant = 0
	if departing.items.has(Item.CAMP_KEY):
		# 首杀资格属于房间。持钥匙的访客离开时，小屋仍可取回这把钥匙。
		_wildlife.drop_item(Item.CAMP_KEY, -1, _cabin_spawn.global_transform)
		_anglers[1].tell("访客已离开，营地钥匙已放回小屋。")
	_publish()


func _respawn_local() -> void:
	_player.set_rowing(null)
	_player.set_drowned(false)
	_player.place_on_foot(_spawn)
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
	_room_count = 0
	var peer := multiplayer.multiplayer_peer
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	peer.close()
	if reset_world:
		_points = 0
		_rabbit_quest_count = 0
		rabbit_guide_quest_progress = CampDefs.new_rabbit_quest_progress()
		_camp_level = 0
		_camp_tx_id = 0
		_camp_seat_occupant = 0
		_pistol_granted.clear()
		_purchased_by_player.clear()
		_badger_lures = 0
		_boss_first_cleared = false
		_boss_summon_count = 0
		_last_combat_ms = -100000
		_client_camp_state.clear()
		_last_cutscene_tx_id = 0
		skip_camp_cutscene()
		_roast_started = -1
		_wildlife.reset()
		_boss_state = CampDefs.BossState.ACTIVE if _wildlife.is_boss_alive() else CampDefs.BossState.IDLE
		_props.update_camp_visuals(0, _boss_state, false)
		_wildlife.set_replica(false)
		_canoe.set_replica(false)
		_canoe.reset()
		_anglers.clear()
		_anglers[1] = _new_angler(_game_id)
		_respawn_local()
	_last_notice = -1
	_publish()
	_hud.update_room("单人", message, true)
	_show_menu(true)


# ==============================================================================
# T-39 & T-40：营地升营（0→1）、占座弹开、2.5s 灰盒过场、免费手枪、营地商店、
# 兔子向导与 Boss 蜜獾召唤 / 团灭免费重试（全部房主权威）
# ==============================================================================

func get_camp_level() -> int:
	return _camp_level if _mode != Mode.CLIENT else int(_client_camp_state.get("camp_level", 0))


func get_camp_unlocks() -> Dictionary:
	var src: Dictionary = CampDefs.default_unlocks(_camp_level) if _mode != Mode.CLIENT \
			else _client_camp_state.get("unlocks", CampDefs.default_unlocks(0))
	return src.duplicate(true)


func is_camp_feature_unlocked(feature: StringName) -> bool:
	var unlocks := get_camp_unlocks()
	return bool(unlocks.get(String(feature), false))


func is_pistol_claimed(game_id: String = "") -> bool:
	var key := _game_id if game_id.is_empty() else game_id
	if _mode != Mode.CLIENT:
		return bool(_pistol_granted.get(key, false))
	var granted: Dictionary = _client_camp_state.get("pistol_granted", {})
	return bool(granted.get(key, false))


func get_boss_state() -> int:
	return _boss_state if _mode != Mode.CLIENT else int(_client_camp_state.get("boss_state", CampDefs.BossState.IDLE))


func get_badger_lures() -> int:
	return _badger_lures if _mode != Mode.CLIENT else int(_client_camp_state.get("badger_lures", 0))


func get_player_purchased(game_id: String = "") -> Array:
	var key := _game_id if game_id.is_empty() else game_id
	if _mode != Mode.CLIENT:
		return (_purchased_by_player.get(key, []) as Array).duplicate()
	var table: Dictionary = _client_camp_state.get("purchased_by_player", {})
	return (table.get(key, []) as Array).duplicate()


## 兔子向导隐藏任务计数入口（接口预留，本期不发奖励；仅统计玩家直接击杀并拾取的普通野兔）。
func record_rabbit_guide_kill(amount: int = 1) -> Dictionary:
	if amount > 0:
		var next_count := int(rabbit_guide_quest_progress.get("count", 0)) + amount
		var target := int(rabbit_guide_quest_progress.get("target", CampDefs.RABBIT_QUEST_TARGET))
		rabbit_guide_quest_progress["count"] = next_count
		rabbit_guide_quest_progress["completed"] = next_count >= target
		_rabbit_quest_count = next_count
	return rabbit_guide_quest_progress.duplicate(true)


func get_rabbit_guide_quest_progress() -> Dictionary:
	if _mode != Mode.CLIENT:
		return rabbit_guide_quest_progress.duplicate(true)
	var synced: Dictionary = _client_camp_state.get("rabbit_quest", CampDefs.new_rabbit_quest_progress())
	return synced.duplicate(true)


## 将 Boss 蜜獾重置为 IDLE 待召唤态（用于新档流程/测试从零验证召唤→团灭→免费重试闭环）。
func reset_boss_encounter_to_idle() -> void:
	if _mode == Mode.CLIENT:
		return
	_wildlife.despawn_boss()
	_boss_state = CampDefs.BossState.IDLE
	_publish()


func _send_camp_buy(product_id: StringName) -> void:
	for i in range(CampDefs.SHOP_CATALOG.size()):
		if CampDefs.SHOP_CATALOG[i]["id"] == product_id:
			_send_action(&"camp_buy", i)
			return


func _build_camp_state() -> Dictionary:
	var granted_copy := {}
	for k: String in _pistol_granted:
		granted_copy[k] = _pistol_granted[k]
	var purchased_copy := {}
	for k: String in _purchased_by_player:
		purchased_copy[k] = (_purchased_by_player[k] as Array).duplicate()
	return {
		"camp_level": _camp_level,
		"unlocks": CampDefs.default_unlocks(_camp_level),
		"pistol_granted": granted_copy,
		"purchased_by_player": purchased_copy,
		"seat_occupant": _camp_seat_occupant,
		"badger_lures": _badger_lures,
		"boss_state": _boss_state,
		"boss_first_cleared": _boss_first_cleared,
		"rabbit_quest": rabbit_guide_quest_progress.duplicate(true),
		"camp_tx_id": _camp_tx_id,
		"points": _points,
	}


func _apply_camp_state(camp_state: Dictionary, points: int, own_items: PackedInt32Array) -> void:
	if camp_state.is_empty():
		return
	_client_camp_state = camp_state.duplicate(true)
	_client_camp_state["points"] = points
	var lv := int(camp_state.get("camp_level", 0))
	var bstate := int(camp_state.get("boss_state", CampDefs.BossState.IDLE))
	var tx_id := int(camp_state.get("camp_tx_id", 0))
	if not _cutscene_active:
		_props.update_camp_visuals(lv, bstate, false)
	if tx_id > _last_cutscene_tx_id and _mode == Mode.CLIENT and lv >= 1:
		# 中途加入 / 重连客户端直接同步为 1 级外观，不补播过期过场。
		_last_cutscene_tx_id = tx_id
	_refresh_camp_panel_ui(points, own_items)


func _refresh_camp_panel_ui(override_points: int = -1, override_items: PackedInt32Array = PackedInt32Array()) -> void:
	var own := _own_state()
	var items: PackedInt32Array = override_items if not override_items.is_empty() else own.get("items", PackedInt32Array())
	var pts := override_points if override_points >= 0 else (_points if _mode != Mode.CLIENT else int(_client_camp_state.get("points", 0)))
	var owned := get_player_purchased(_game_id)
	var held_item := int(own.get("held", Item.EMPTY))
	for entry: Dictionary in CampDefs.SHOP_CATALOG:
		var item_id := int(entry["item_id"])
		var pid_str := String(entry["id"])
		if item_id >= 0 and not bool(entry["free_claim"]):
			if (items.has(item_id) or held_item == item_id) and not owned.has(pid_str):
				owned.append(pid_str)
	var has_key := items.has(Item.CAMP_KEY) or held_item == Item.CAMP_KEY
	_hud.camp_panel.refresh(
		get_camp_level(),
		pts,
		owned,
		is_pistol_claimed(_game_id),
		get_badger_lures(),
		get_boss_state(),
		has_key,
		get_rabbit_guide_quest_progress()
	)


func _is_combat_active(now: int) -> bool:
	if now - _last_combat_ms < CampDefs.COMBAT_COOLDOWN_MS:
		return true
	var positions := PackedVector3Array()
	for angler in _anglers.values():
		if not angler.is_drowned():
			positions.append(angler.position)
	return _wildlife.has_active_combat(_props.camp_world_position(), positions)


func _try_upgrade_camp(id: int, angler: Angler, now: int) -> void:
	var holds_key := angler.selected() == Item.CAMP_KEY
	var owns_key := holds_key or angler.items.has(Item.CAMP_KEY)
	if _camp_level >= CampDefs.MAX_CAMP_LEVEL:
		if owns_key:
			angler.tell("营地已是 1 级，无需重复升级（钥匙未消耗）。")
		else:
			angler.tell("营地已是 1 级钓鱼小屋。")
		return
	if not holds_key:
		if owns_key:
			angler.tell("请先按对应数字键手持营地钥匙，再按 E 升至 1 级。")
		else:
			angler.tell("缺少营地钥匙：击败内陆 Boss 蜜獾首杀即可获得。")
		return
	if _is_combat_active(now):
		angler.tell("当前处于战斗状态，脱离战斗后再升级营地。")
		return

	# 房主权威原子扣钥匙并升级
	angler.remove_selected()
	_camp_level = 1
	_camp_tx_id += 1

	# 占座与营地范围安全弹开（无伤，不把玩家埋进新小屋模型）
	var camp_pos := _props.camp_world_position()
	var space := get_world_3d().direct_space_state
	var seated_id := _camp_seat_occupant
	_camp_seat_occupant = 0
	var evict_slot := 0
	for peer_id in _anglers:
		if _canoe.rower_id == peer_id:
			continue
		var target := _anglers[peer_id]
		var offset := target.position - camp_pos
		var in_zone := Vector2(offset.x, offset.z).length() <= CampDefs.EVICT_RADIUS
		if peer_id == seated_id or in_zone:
			var safe_pos := _props.safe_camp_evict_position(space, evict_slot)
			evict_slot += 1
			_relocate_player(peer_id, target, safe_pos, now, Transfer.CAMP_EVICT)
			target.tell("营地正在升至 1 级，已将你安全弹开至外侧。")

	angler.tell("营地已升至 1 级钓鱼小屋！已解锁免费手枪、正式鱼竿、简易厨房与冲浪板。")
	_receive_camp_cutscene(_camp_tx_id, _camp_level)
	if _mode == Mode.HOST and _anglers.size() > 1:
		_receive_camp_cutscene.rpc(_camp_tx_id, _camp_level)


@rpc("authority", "call_remote", "reliable")
func _receive_camp_cutscene(tx_id: int, level: int) -> void:
	if tx_id <= _last_cutscene_tx_id:
		return
	_last_cutscene_tx_id = tx_id
	_cutscene_seen_count += 1
	var bstate := get_boss_state()
	if DisplayServer.get_name() == "headless":
		_props.update_camp_visuals(level, bstate, false)
		return
	_props.update_camp_visuals(level, bstate, true)
	if _hud.camp_panel.visible:
		_hud.set_camp_panel_open(CampPanel.TabMode.NONE)
	if _hud.player_panel.visible:
		_hud.set_player_panel_open(false, _player.avatar, _game_id)
	_cutscene_active = true
	_player.controls_enabled = false
	_hud.show_camp_cutscene(
		true,
		"营地升级 · 0 级 → %d 级钓鱼小屋" % level,
		"[空格 / E / Esc] 跳过过场 · 已解锁免费手枪、正式鱼竿、简易厨房与冲浪板"
	)
	var camp_pos := _props.camp_world_position()
	if _cutscene_cam == null:
		_cutscene_cam = Camera3D.new()
		_cutscene_cam.fov = 52.0
		add_child(_cutscene_cam)
	var look_target := camp_pos + Vector3(0.2, 1.15, 1.35)
	_cutscene_cam.look_at_from_position(camp_pos + Vector3(6.8, 4.4, -5.6), look_target, Vector3.UP)
	_cutscene_cam.current = true
	if _cutscene_tween != null and _cutscene_tween.is_running():
		_cutscene_tween.kill()
	_cutscene_tween = create_tween()
	var end_pos := camp_pos + Vector3(4.1, 2.6, -3.1)
	var end_xf := Transform3D(Basis.IDENTITY, end_pos).looking_at(look_target, Vector3.UP)
	_cutscene_tween.tween_property(_cutscene_cam, "global_transform", end_xf, CampDefs.CUTSCENE_DURATION_SEC) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_cutscene_tween.tween_callback(skip_camp_cutscene)


func skip_camp_cutscene() -> void:
	if _cutscene_tween != null and _cutscene_tween.is_running():
		_cutscene_tween.kill()
	_cutscene_tween = null
	if _cutscene_cam != null:
		_cutscene_cam.current = false
	if _player != null and _player.camera != null:
		_player.camera.current = true
	if _cutscene_active:
		_cutscene_active = false
		_props.update_camp_visuals(get_camp_level(), get_boss_state(), false)
		_hud.show_camp_cutscene(false)
		var ui_open := _hud.menu.visible or _hud.player_panel.visible or _hud.camp_panel.visible
		_player.controls_enabled = not ui_open
		_player.set_pointer_captured(not ui_open)


func _toggle_camp_seat(id: int, angler: Angler, now: int) -> void:
	if _camp_seat_occupant == id:
		_camp_seat_occupant = 0
		var stand_pos := _props.camp_seat_world_position() + Vector3(0.85, 0.05, -0.55)
		var grounded := _props.ground_point(get_world_3d().direct_space_state, stand_pos, stand_pos.y)
		_relocate_player(id, angler, grounded + Vector3.UP * 0.05, now, Transfer.CAMP_SEAT)
		angler.tell("已从营地枕木起身。")
		return
	if _camp_seat_occupant != 0 and _anglers.has(_camp_seat_occupant):
		angler.tell("营地枕木已被其他玩家占用，无法叠加坐下。")
		return
	_camp_seat_occupant = id
	_relocate_player(id, angler, _props.camp_seat_world_position(), now, Transfer.CAMP_SEAT)
	angler.tell("已坐在营地枕木上 · 按 E 或走开即可起身。")


func _tick_camp_seat() -> bool:
	if _camp_seat_occupant == 0:
		return false
	if not _anglers.has(_camp_seat_occupant):
		_camp_seat_occupant = 0
		return true
	var occupant := _anglers[_camp_seat_occupant]
	if occupant.is_drowned() or occupant.position.distance_to(_props.camp_seat_world_position()) > 1.25:
		_camp_seat_occupant = 0
		return true
	return false


func _claim_free_pistol(angler: Angler) -> void:
	if _camp_level < 1:
		angler.tell("需先升至 1 级营地后才能免费领取手枪。")
		return
	var gid := angler.game_id
	if bool(_pistol_granted.get(gid, false)):
		angler.tell("你已领取过免费手枪（每人限领一把）。")
		return
	if not _give_item(angler, Item.PISTOL):
		return
	_pistol_granted[gid] = true
	angler.ammo[&"pistol"] = 12
	angler.tell("已免费领取手枪！（按游戏 ID 记领，每人限领 1 把）")


func _player_owns_product(angler: Angler, entry: Dictionary) -> bool:
	var pid_str := String(entry["id"])
	var owned_list: Array = _purchased_by_player.get(angler.game_id, [])
	if owned_list.has(pid_str):
		return true
	var item_id := int(entry["item_id"])
	return item_id >= 0 and (angler.items.has(item_id) or angler.overflow == item_id)


func _record_player_purchase(game_id: String, pid_str: String) -> void:
	if not _purchased_by_player.has(game_id):
		_purchased_by_player[game_id] = []
	var owned_list: Array = _purchased_by_player[game_id]
	if not owned_list.has(pid_str):
		owned_list.append(pid_str)


func _buy_camp_product_index(angler: Angler, index: int) -> void:
	if index < 0 or index >= CampDefs.SHOP_CATALOG.size():
		return
	var entry: Dictionary = CampDefs.SHOP_CATALOG[index]
	if bool(entry.get("free_claim", false)):
		_claim_free_pistol(angler)
		return
	var pid_str := String(entry["id"])
	var label := str(entry["label"])
	var min_lv := int(entry["min_camp_level"])
	var price := int(entry["price"])
	if _camp_level < min_lv:
		angler.tell("未解锁：%s需先将营地升至 %d 级。" % [label, min_lv])
		return
	if _player_owns_product(angler, entry):
		angler.tell("已拥有%s，无需重复购买。" % label)
		return
	if _points < price:
		angler.tell("点数不足：购买%s还差 %d 点（需 %d / 当前 %d）。" % [label, price - _points, price, _points])
		return
	var item_id := int(entry["item_id"])
	if item_id >= 0 and not _give_item(angler, item_id):
		return
	_points = maxi(0, _points - price)
	_record_player_purchase(angler.game_id, pid_str)
	if entry["id"] == &"formal_rod" and not angler.items.has(Item.ROD) and angler.overflow != Item.ROD:
		_give_item(angler, Item.ROD)
	angler.tell("已购买%s（-%d 点，剩余 %d 点）。" % [label, price, _points])


func _exchange_badger_lure(angler: Angler) -> void:
	if _boss_state == CampDefs.BossState.FREE_RETRY:
		angler.tell("当前已有免费重试资格，可直接去召唤石免费挑战，无需兑换。")
		return
	var price := CampDefs.LURE_PRICE
	if _points < price:
		angler.tell("点数不足：兑换蜜獾召唤物还差 %d 点（需 %d / 当前 %d）。" % [price - _points, price, _points])
		return
	_points = maxi(0, _points - price)
	_badger_lures += 1
	angler.tell("已兑换「蜜獾召唤物」×1（-%d 点，当前持有 %d）。" % [price, _badger_lures])


func _try_summon_boss(angler: Angler, now: int) -> void:
	if _boss_state == CampDefs.BossState.ACTIVE or _wildlife.is_boss_alive():
		angler.tell("场上已有 Boss 蜜獾，无法重复召唤（未消耗召唤物）。")
		return
	if _boss_state == CampDefs.BossState.FREE_RETRY:
		if _wildlife.summon_boss(now):
			_boss_state = CampDefs.BossState.ACTIVE
			_boss_summon_count += 1
			_broadcast_notice("使用免费重试资格！Boss 蜜獾已在内陆现身（未消耗召唤物）。")
		return
	if _badger_lures <= 0:
		angler.tell("缺少蜜獾召唤物：请向营地兔子向导用 %d 点兑换。" % CampDefs.LURE_PRICE)
		return
	if _wildlife.summon_boss(now):
		_badger_lures -= 1
		_boss_state = CampDefs.BossState.ACTIVE
		_boss_summon_count += 1
		_broadcast_notice("消耗 1 份召唤物，Boss 蜜獾已在内陆现身！（剩余召唤物 %d）" % _badger_lures)


func _all_players_down() -> bool:
	if _anglers.is_empty():
		return false
	for angler in _anglers.values():
		if not angler.is_drowned():
			return false
	return true


func _tick_boss_encounter() -> bool:
	if _boss_state != CampDefs.BossState.ACTIVE:
		return false
	if not _wildlife.is_boss_alive():
		_boss_state = CampDefs.BossState.IDLE
		_boss_first_cleared = _wildlife.is_boss_key_issued()
		_broadcast_notice("Boss 蜜獾已被击败！拾取营地钥匙后回营地升级。" if _boss_first_cleared else "Boss 蜜獾已被击败！")
		return true
	if _all_players_down():
		_wildlife.despawn_boss()
		_boss_state = CampDefs.BossState.FREE_RETRY
		_broadcast_notice("全员阵亡，Boss 蜜獾已撤离。已保留免费重试资格，可再次前往召唤石免费再战！")
		return true
	return false


func _broadcast_notice(message: String) -> void:
	for angler in _anglers.values():
		angler.tell(message)


func _upgrade_prompt(own: Dictionary) -> String:
	if get_camp_level() >= CampDefs.MAX_CAMP_LEVEL:
		return "营地已是 1 级钓鱼小屋（再次使用钥匙不消耗）"
	var held := int(own.get("held", Item.EMPTY))
	var items: PackedInt32Array = own.get("items", PackedInt32Array())
	if held == Item.CAMP_KEY:
		return "[E] 使用营地钥匙 · 升至 1 级钓鱼小屋"
	if items.has(Item.CAMP_KEY):
		return "先拿出营地钥匙，再按 [E] 升营"
	return "[E] 升营桩（缺少营地钥匙）"


func _seat_prompt() -> String:
	var occ := _camp_seat_occupant if _mode != Mode.CLIENT else int(_client_camp_state.get("seat_occupant", 0))
	if occ == multiplayer.get_unique_id():
		return "[E] 从营地枕木起身"
	if occ != 0:
		return "营地枕木已被占用"
	return "[E] 坐上营地枕木"


func _pistol_crate_prompt() -> String:
	if get_camp_level() < 1:
		return "[E] 手枪箱（需先升至 1 级营地）"
	if is_pistol_claimed(_game_id):
		return "已领取免费手枪（每人限领 1 把）"
	return "[E] 免费领取手枪（每人限 1 把）"


func _boss_summon_prompt() -> String:
	match get_boss_state():
		CampDefs.BossState.ACTIVE:
			return "Boss 蜜獾正在场上（不可重复召唤）"
		CampDefs.BossState.FREE_RETRY:
			return "[E] 免费重试 · 再次召唤 Boss 蜜獾"
		_:
			var lures := get_badger_lures()
			return "[E] 消耗召唤物召唤 Boss 蜜獾（持有 %d）" % lures if lures > 0 \
					else "[E] 蜜獾召唤石（需向兔子向导兑换召唤物）"
