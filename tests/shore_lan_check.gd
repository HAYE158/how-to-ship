extends SceneTree
## Run one headless process with "-- host" and another with "-- guest <host-ip>".
## Test setup positions actors at landmarks and advances cooking after HEATING
## replicates. The actions, results, transfers and poses use the real ENet room.

const Items := preload("res://scripts/prototype/shore_items.gd")
const Fishing := preload("res://scripts/prototype/fishing_phases.gd")
const Cooking := preload("res://scripts/prototype/crab_cooking.gd")
const Item := Items.Id
const HOST_GAME_ID := "船长_A"
const GUEST_GAME_ID := "岛民-2"

class Barrier extends Node:
	var arrivals: Dictionary[StringName, bool] = {}

	@rpc("any_peer", "call_remote", "reliable")
	func arrive(stage: StringName) -> void:
		arrivals[stage] = true

var _host: bool
var _address := "127.0.0.1"
var _coast: Node3D
var _player: Player
var _barrier := Barrier.new()
var _guest_id: int
var _peer_id: int
var _self_id: int
var _failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or args[0] not in ["host", "guest"]:
		printerr("Usage: --script res://tests/shore_lan_check.gd -- host|guest [host-ip]")
		quit(2)
		return
	_host = args[0] == "host"
	if args.size() > 1:
		_address = args[1]
	var scene := (load("res://assets/水/测试场地.tscn") as PackedScene).instantiate()
	_coast = scene.get_node("Prototype")
	_player = scene.get_node("Player")
	var temp_dir := OS.get_environment("TEMP")
	if temp_dir.is_empty():
		temp_dir = "user://"
	_coast._game_id_path = temp_dir.path_join("ship_lan_check_id_%d.cfg" % OS.get_process_id())
	_barrier.name = "LanTestBarrier"
	root.add_child(_barrier)
	root.add_child(scene)
	current_scene = scene
	await _pause(0.25)
	_check(_coast._hud._entry_ui.visible and not _coast._ready_to_play and not _player.pointer_captured,
			"entry waits for a game ID and frees the mouse")
	_coast._hud._game_id_input.text_submitted.emit("  ")
	_check(_coast._hud._entry_ui.visible and not _coast._hud._game_id_error.text.is_empty(),
			"blank game ID is rejected")
	var own_game_id := HOST_GAME_ID if _host else GUEST_GAME_ID
	_coast._hud._game_id_input.text_submitted.emit(" " + own_game_id + " ")
	var profile := ConfigFile.new()
	_check(profile.load(_coast._game_id_path) == OK and profile.get_value("player", "game_id") == own_game_id,
			"game ID is trimmed and saved")
	DirAccess.remove_absolute(_coast._game_id_path)
	_check(not _coast._hud._entry_ui.visible and _coast._ready_to_play and _player.pointer_captured,
			"valid game ID enters the game")
	if _host:
		_coast._hud.host_requested.emit()
		_check(_coast._mode == _coast.Mode.HOST, "host creates UDP room on port 7000")
	else:
		_coast._hud.join_requested.emit(_address)
	if not await _until("two players register through ENet", func(): return _coast._snapshot.size() == 2):
		return
	_self_id = root.multiplayer.get_unique_id()
	_guest_id = int(_coast._snapshot.keys().filter(func(id): return id != 1)[0])
	_peer_id = _guest_id if _host else 1
	_check(_coast._hud._room.text.contains("2/4") and _coast._remote_players.has(_peer_id),
			"both instances display 2/4 and the other actor")
	_check_game_ids()
	await _fish_and_pack(_guest_id, 10)
	await _fish_and_pack(1, 20)
	await _kill_and_loot()
	await _race_for_drop()
	await _share_canoe()
	await _rejoin()
	print("LAN ", "HOST" if _host else "GUEST", ": ", "PASS" if _failures == 0 else "FAIL")
	quit(int(_failures != 0))


func _fish_and_pack(id: int, points: int) -> void:
	var action_here := _self_id == id
	if action_here:
		await _near_prop(&"rack")
		_coast._send_action(&"rack")
	await _until("rod pickup replicates for %d" % id, func(): return _state(id).get("held") == Item.ROD)
	if action_here:
		await _place(Vector3(34.5, 1.18, 0.4))
		_player.camera_rig.rotation.y = -PI / 2.0
		_player.pitch_pivot.rotation.x = 0.0
		await _pause(0.22)
		_coast._send_action(&"fish")
	await _until("water cast and bite replicate for %d" % id,
			func(): return _state(id).get("fishing") == Fishing.BITE)
	_check(_state(id).get("trajectory", {}).get("impact") == Fishing.HIT_WATER, "both see the water impact")
	await _meet(StringName("bite_%d" % id))
	if action_here:
		_coast._send_action(&"fish")
	await _until("reeling grants one crab", func(): return _items(id).count(Item.CRAB) == 1)
	if action_here:
		await _near_prop(&"camp")
		_coast._send_action(&"camp")
	await _until("raw crab removed and heating replicates", func(): return _coast._roast_stage == Cooking.HEATING)
	await _meet(StringName("heating_%d" % id))
	if _host:
		_coast._roast_started = Time.get_ticks_msec() - 35000
	await _until("good roast arrives on both instances", func(): return _coast._roast_stage == Cooking.GOOD)
	await _meet(StringName("good_roast_%d" % id))
	if action_here:
		_coast._send_action(&"camp")
	await _until("cooked crab granted to correct backpack", func(): return _items(id).count(Item.GOOD_CRAB) == 1)
	await _meet(StringName("cooked_%d" % id))
	if action_here:
		_coast._send_action(&"camp")
	await _until("shared camp points reach %d" % points, func(): return _points() == points)
	if action_here:
		_coast._send_action(&"camp")
	await _pause(0.18)
	_check(_points() == points and not _items(id).has(Item.GOOD_CRAB), "repeat pack cannot add points")
	await _meet(StringName("packed_%d" % id))


func _kill_and_loot() -> void:
	var site = _coast._wildlife._sites[5]
	if not _host:
		await _near_prop(&"field_knife")
		_coast._send_action(&"field_knife")
	await _until("guest takes one practice weapon", func(): return _items(_guest_id).has(Item.FIELD_KNIFE))
	if not _host:
		_coast._send_action(&"select", _items(_guest_id).find(Item.FIELD_KNIFE))
	await _until("guest held weapon replicates", func(): return _state(_guest_id).get("held") == Item.FIELD_KNIFE)
	if not _host:
		await _place(site.root.global_position + Vector3(0.66, 0, 0))
		_aim(site.hurtbox.global_position)
		await _pause(0.5)
		_coast._send_action(&"melee")
	await _until("guest melee kills Boss on both instances", func(): return site.token > 0 and site.health == 0)
	_check(site.loot.count(Item.CAMP_KEY) == 1 and site.key_model != null, "one highlighted first-clear key")
	await _meet(&"boss_drop_visible")
	if not _host:
		_coast._send_action(&"loot", site.token)
	await _until("guest receives Boss meat and its one key", func(): return _items(_guest_id).has(Item.CAMP_KEY))
	_check(site.token == 0 and _items(_guest_id).has(Item.BADGER_MEAT), "Boss drop removed on both instances")
	await _meet(&"boss_looted")


func _race_for_drop() -> void:
	if not _host:
		await _place(Vector3(14.3, 2.9, 2.8))
		_player.camera_rig.rotation.y = -PI / 2.0
		await _pause(0.3)
		_coast._send_action(&"drop", Item.FIELD_KNIFE)
	await _until("guest Q drops the weapon in both worlds", func(): return _loose_token(Item.FIELD_KNIFE) > 0)
	var token := _loose_token(Item.FIELD_KNIFE)
	var position: Vector3 = _coast._wildlife._drops[token].root.global_position
	await _place(position + Vector3(0.8, 0, 0))
	await _meet(&"racing")
	_coast._send_action(&"loot", token)
	await _until("one pickup consumes the shared drop", func(): return _loose_token(Item.FIELD_KNIFE) == 0)
	_coast._send_action(&"loot", token)
	await _pause(0.22)
	_check(_items(1).count(Item.FIELD_KNIFE) + _items(_guest_id).count(Item.FIELD_KNIFE) == 1,
			"competing requests plus a stale retry produce one weapon")
	await _meet(&"drop_resolved")


func _share_canoe() -> void:
	var boat = _coast._canoe
	if _host:
		await _board()
		await _deck(Vector3(-0.49, 0.28, -0.65))
	await _meet(&"host_aboard")
	if not _host:
		await _board()
		_coast._send_action(&"boat_row")
	await _until("guest takes sole rowing seat on both instances", func(): return boat.rower_id == _guest_id)
	await _meet(&"row_out")
	var dock_z: float = boat.global_position.z
	if not _host:
		Input.action_press(&"move_forward")
	await _until("guest drives authoritative hull away from dock", func(): return boat.global_position.z < dock_z - 4.0)
	if not _host:
		Input.action_release(&"move_forward")
	await _until("guest stops applying thrust", func(): return boat.is_stopped())
	if _host:
		_check(_player.is_on_floor() and boat.is_over_deck(_player.global_position), "host passenger stayed on deck")
	else:
		_check(_coast._remote_players[1]._remote_platform == boat, "guest sees host riding its interpolated deck")
	await _meet(&"return_trip")
	if not _host:
		Input.action_press(&"move_back")
	await _until("guest uses reverse to reach dock", func(): return boat.global_position.z >= dock_z - 0.95)
	if not _host:
		Input.action_release(&"move_back")
	await _until("both see canoe stopped within dock reach", func(): return _coast._boat_at_dock())
	if _host:
		_coast._send_action(&"boat_leave")
		await _until("host disembarks after the real round trip",
				func(): return _player.global_position.distance_to(_coast._landing.global_position) < 0.22)
		await _pause(0.35)
		await _board()
	await _meet(&"host_returned")
	if not _host:
		_coast._send_action(&"boat_stand")
		await _until("guest stands to exchange rower", func(): return boat.rower_id == 0)
		await _deck(Vector3(0.49, 0.28, -1.07))
	await _meet(&"rower_freed")
	if _host:
		await _deck(Vector3(-0.50, 0.28, 0.30))
		_coast._send_action(&"boat_row")
	await _until("host takes seat after guest", func(): return boat.rower_id == 1)
	await _meet(&"rower_changed")
	var heading: Vector3 = boat.global_basis.z
	if _host:
		Input.action_press(&"move_back")
		Input.action_press(&"move_right")
	await _until("host reverses and turns the shared canoe", func(): return heading.dot(boat.global_basis.z) < 0.88)
	if _host:
		Input.action_release(&"move_back")
		Input.action_release(&"move_right")
	await _until("canoe stops after host releases inputs", func(): return boat.is_stopped())
	if not _host:
		_check(_player.is_on_floor() and boat.is_over_deck(_player.global_position) and not _player.swimming,
				"guest passenger stays on deck of moving replica")
	else:
		_check(_state(_guest_id).has("items") and _coast._anglers[_guest_id].rides_canoe,
				"host recognizes guest deck-relative pose")
	await _meet(&"crew_tested")


func _rejoin() -> void:
	var original_guest_id := _guest_id
	if _host:
		_barrier.arrive.rpc_id(_peer_id, &"leave_now")
		await _until("host removes departed guest and preserves score",
				func(): return _coast._snapshot.size() == 1 and _points() == 20)
		var token := _loose_token(Item.CAMP_KEY)
		_check(token > 0 and _coast._wildlife._drops[token].key_model != null, "departing guest key returns to cabin")
	else:
		await _until("host finishes checking the crew before guest leaves",
				func(): return _barrier.arrivals.has(&"leave_now"))
		_coast._hud.leave_requested.emit()
		_check(_coast._mode == _coast.Mode.OFFLINE and _coast._snapshot.size() == 1, "guest returns to offline state")
		_check(_coast._remote_players.is_empty(), "guest removes host actor when leaving")
		await _pause(0.65)
		_coast._hud.join_requested.emit(_address)
	await _until("rejoined guest sees restored room with shared score and one key",
			func(): return _coast._snapshot.size() == 2 and _points() == 20 and _loose_token(Item.CAMP_KEY) > 0)
	_guest_id = int(_coast._snapshot.keys().filter(func(id): return id != 1)[0])
	_peer_id = _guest_id if _host else 1
	_check_game_ids()
	_check(_guest_id != original_guest_id and not _items(_guest_id).has(Item.CAMP_KEY),
			"rejoin is a fresh actor, shared key is still unique")
	await _meet(&"rejoined")
	if not _host:
		_player.place_on_foot(_coast._cabin_spawn.global_position + Vector3(0.46, 0, -0.60))
		await _pause(0.32)
		_coast._send_action(&"loot", _loose_token(Item.CAMP_KEY))
	await _until("rejoined guest can pick the recovered key up in the cabin",
			func(): return _items(_guest_id).count(Item.CAMP_KEY) == 1 and _loose_token(Item.CAMP_KEY) == 0)
	await _meet(&"recovered_key")
	if _host:
		await _pause(0.35)
		_coast._hud.leave_requested.emit()
		_check(_coast._mode == _coast.Mode.OFFLINE and _coast._snapshot.size() == 1, "host closes room cleanly")
	else:
		await _until("host shutdown returns guest to offline", func(): return _coast._mode == _coast.Mode.OFFLINE)
		_check(_coast._remote_players.is_empty(), "guest has no ghost actors after shutdown")


func _check_game_ids() -> void:
	var actor: Player = _coast._remote_players.get(_peer_id)
	var label := actor._game_id_label if actor != null else null
	var peer_game_id := GUEST_GAME_ID if _host else HOST_GAME_ID
	_check(label != null and label.is_visible_in_tree() and label.text == peer_game_id
			and label.get_parent() == actor.avatar.skeleton.get_node("HeadwearAttachment"),
			"other player's game ID is visible above their head")
	_check(_player._game_id_label == null, "local player has no overhead game ID")


func _state(id: int) -> Dictionary:
	return _coast._snapshot.get(id, {})


func _items(id: int) -> PackedInt32Array:
	return _state(id).get("items", PackedInt32Array())


func _points() -> int:
	return int(_coast._hud._points.text.get_slice("  ", 1))


func _loose_token(item: int) -> int:
	for token in _coast._wildlife._drops:
		if _coast._wildlife._drops[token].item == item:
			return token
	return 0


func _near_prop(action: StringName) -> void:
	var point: Vector3 = _coast._props.targets[action].global_position
	await _place(point + Vector3(1.45, 0, 0))


func _place(point: Vector3) -> void:
	var ray := PhysicsRayQueryParameters3D.create(point + Vector3.UP * 5.0, point - Vector3.UP * 5.0,
			1, [_player.get_rid()])
	var ground := _player.get_world_3d().direct_space_state.intersect_ray(ray)
	var feet: Vector3 = ground.get("position", point)
	_player.place_on_foot(feet + Vector3.UP * 0.024)
	await _pause(0.28)


func _aim(point: Vector3) -> void:
	var offset := point - _player.camera_rig.global_position
	_player.camera_rig.rotation.y = atan2(-offset.x, -offset.z)
	_player.pitch_pivot.rotation.x = atan2(offset.y, Vector2(offset.x, offset.z).length())


func _board() -> void:
	_player.place_on_foot(_coast._landing.global_position)
	await _pause(0.36)
	_coast._send_action(&"boat_board")
	await _until("local actor boards from the dock", func(): return _coast._canoe.is_over_deck(_player.global_position))
	await _pause(0.38)


func _deck(position: Vector3) -> void:
	_player.place_on_foot(_coast._canoe.to_global(position))
	await _pause(0.33)


func _meet(stage: StringName) -> void:
	_barrier.arrive.rpc_id(_peer_id, stage)
	await _until(str(stage), func(): return _barrier.arrivals.has(stage))


func _pause(seconds: float) -> void:
	await create_timer(seconds).timeout


func _until(label: String, condition: Callable) -> bool:
	var deadline := Time.get_ticks_msec() + 7000
	while not condition.call():
		if Time.get_ticks_msec() >= deadline:
			_check(false, label)
			return false
		await physics_frame
	print("PASS: ", label)
	return true


func _check(value: bool, label: String) -> void:
	if value:
		print("PASS: ", label)
	else:
		_failures += 1
		printerr("FAIL: ", label)
		quit(1)
