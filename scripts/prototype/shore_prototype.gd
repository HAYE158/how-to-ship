extends Node3D

signal player_drowned(peer_id: int, position: Vector3)

enum Mode { OFFLINE, HOST, CONNECTING, CLIENT }
enum Transfer { REPOSITION, BOARD, ASHORE, RESPAWN }
const Items := preload("res://scripts/prototype/shore_items.gd")
const Item := Items.Id
const PLAYER_SCENE := preload("res://assets/角色/player.tscn")
const Fishing := preload("res://scripts/prototype/fishing_phases.gd")
const Cooking := preload("res://scripts/prototype/crab_cooking.gd")
const Props := preload("res://scripts/prototype/shore_props.gd")
const Hud := preload("res://scripts/prototype/shore_hud.gd")
const MeleeAttack := preload("res://scripts/prototype/melee_attack.gd")
const Wildlife := preload("res://scripts/prototype/shore_wildlife.gd")
const Canoe := preload("res://scripts/vehicles/canoe.gd")
const MELEE_LAYERS := Props.MeleePractice.HIT_LAYER | Wildlife.HIT_LAYER
const PORT := 7000
const MAX_PLAYERS := 4
const PACK_POINTS := 10
const INTERACT_RANGE := 2.8
const POSE_INTERVAL := 0.075
const BOARD_LOCK_MS := 300
const WATER_STAMINA := 10.0
const RESPAWN_DELAY := 2.0
const GAME_ID_MAX_LENGTH := 16

@export var layout_path: NodePath = ^"../ShoreLayout"


class Angler:
	var game_id := ""
	var items := PackedInt32Array()
	var active := -1
	var overflow := Item.EMPTY
	var last_drop := 0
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
	var rides_canoe := false
	var deck_position := Vector3.ZERO
	var boat_ready_at := 0
	var water_stamina := WATER_STAMINA
	var respawn_remaining := -1.0
	var melee_started := -1
	var melee_aim := Vector3.FORWARD
	var melee_sample := 0.0
	var melee_hits := 0
	var wildlife_hits := 0
	var melee_ready_at := 0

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

	func hands_busy(now: int) -> bool:
		return fishing != Fishing.IDLE or (melee_started >= 0 and now < melee_ready_at)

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
	_wildlife.build(layout.get_node("WildlifeSpawns"))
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
	profile.set_value("player", "game_id", game_id)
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
		if event.physical_keycode == KEY_F1:
			_show_menu(not _hud.menu.visible)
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
				_send_action(focus)
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if not _can_play() or not (event is InputEventMouseButton):
		return
	if not event.pressed or event.button_index != MOUSE_BUTTON_LEFT:
		return
	if _canoe.rower_id == multiplayer.get_unique_id():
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
			and not _player.drowned and _mode != Mode.CONNECTING


func _physics_process(delta: float) -> void:
	if not _ready_to_play:
		return
	var now := Time.get_ticks_msec()
	if _mode == Mode.CONNECTING and now >= _connection_deadline:
		_close_connection("加入超时。请核对 IP，确认房主已经建房及防火墙允许 UDP %d。" % PORT)
	if _mode == Mode.OFFLINE or _mode == Mode.HOST:
		_store_pose(_anglers[1], _player.global_position, _player.avatar.rotation.y, _player.velocity, _local_on_deck())
		_tick_boat(now)
		var water_changed := _tick_water(delta, now)
		_tick_fishing(now)
		var damaged := _tick_melee(now)
		var respawned := _wildlife.tick(now)
		if water_changed or damaged or respawned or Cooking.stage(_roast_elapsed(now)) != _roast_stage:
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
			_receive_poses.rpc(poses, _canoe.snapshot())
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
		_drop_held(id, angler)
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
			if _anglers.size() == 1:
				angler.respawn_remaining -= delta
				if angler.respawn_remaining <= 0.0001:
					angler.respawn_remaining = -1.0
					angler.water_stamina = WATER_STAMINA
					angler.tell("已在小屋复活。")
					_relocate_player(id, angler, _cabin_spawn.global_position, now, Transfer.RESPAWN)
					changed = true
			continue
		if id == _canoe.rower_id:
			angler.water_stamina = WATER_STAMINA
			continue

		var depth := _props.water_depth_at(angler.position)
		if depth > Player.SWIM_ENTRY_DEPTH:
			angler.water_stamina = maxf(0.0, angler.water_stamina - delta)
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
	_wildlife.claim(token, Time.get_ticks_msec())
	angler.tell("已拾取%s" % Wildlife.describe(group))


func _give_item(angler: Angler, item: int) -> bool:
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
	var notice: String = own.get("notice", "") if now < _notice_until else ""
	if _player.drowned:
		_wildlife.clear_focus()
		_hud.show_prompt("溺水了 · 2 秒后在小屋复活" if _snapshot.size() == 1 else "溺水了", "")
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
				&"camp": prompt = _camp_prompt(own)
				_:
					if Items.MELEE_SCENES.has(focused):
						prompt = _weapon_prompt(own, Items.KEYS.find(focused))
					elif own.get("held", Item.EMPTY) == Item.ROD:
						prompt = "[E / 左键] 抛竿"
					elif _player.can_melee_attack():
						var key := Items.KEYS[int(own.get("held", Item.EMPTY))]
						prompt = "[左键] 挥击" if Items.is_long_weapon(key) else "[左键] 刺击"
	if prompt.is_empty() and _player.swimming:
		prompt = "[空格] 在水面起跳"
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
		if Items.MELEE_SCENES.has(Items.KEYS[angler.overflow]):
			occupied |= 1 << angler.overflow
		for item in angler.items:
			if Items.MELEE_SCENES.has(Items.KEYS[item]):
				occupied |= 1 << item
	return occupied


func _publish() -> void:
	var players := {}
	var now := Time.get_ticks_msec()
	for id in _anglers:
		var angler := _anglers[id]
		players[id] = {"game_id": angler.game_id, "items": angler.items, "active": angler.active, "held": angler.selected(),
				"overflow": angler.overflow, "last_drop": angler.last_drop,
				"fishing": angler.fishing, "rod": angler.rod,
				"phase_ms": now - angler.phase_started if angler.fishing != Fishing.IDLE else 0,
				"aim": angler.cast_aim, "trajectory": angler.trajectory if angler.fishing != Fishing.IDLE else {},
				"notice": angler.notice,
				"notice_index": angler.notice_index, "packed": angler.packed, "drowned": angler.is_drowned()}
	var rods := _rod_mask()
	var weapons := _weapon_mask()
	var roast_time := _roast_elapsed(now)
	var wildlife := _wildlife.snapshot()
	var drops := _wildlife.drop_snapshot()
	var boat := _canoe.snapshot()
	_receive_state(players, _points, rods, roast_time, weapons, wildlife, drops, boat)
	if _mode == Mode.HOST and _anglers.size() > 1:
		_receive_state.rpc(players, _points, rods, roast_time, weapons, wildlife, drops, boat)


@rpc("authority", "call_remote", "reliable")
func _receive_state(players: Dictionary, points: int, rods: int, roast_time: int, weapons: int,
		wildlife: Array, drops: Dictionary, boat: Array) -> void:
	var self_id := multiplayer.get_unique_id()
	if not players.has(self_id):
		return
	var joined := _mode == Mode.CONNECTING
	if joined:
		_mode = Mode.CLIENT
		_canoe.set_replica(true)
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
func _receive_poses(poses: Dictionary, boat: Array) -> void:
	if _mode == Mode.CLIENT and boat[2] == _canoe.rower_id:
		_canoe.apply_snapshot(boat)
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
	_hud.set_menu_open(open)
	_player.controls_enabled = not open
	_player.set_pointer_captured(not open)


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
	_connection_deadline = Time.get_ticks_msec() + 8000
	multiplayer.multiplayer_peer = peer
	_hud.update_room("局域网 · 连接中", "正在加入 %s（UDP %d）…" % [ip, PORT], false)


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
		_roast_started = -1
		_wildlife.reset()
		_canoe.set_replica(false)
		_canoe.reset()
		_anglers.clear()
		_anglers[1] = _new_angler(_game_id)
		_respawn_local()
	_last_notice = -1
	_publish()
	_hud.update_room("单人", message, true)
	_show_menu(true)
