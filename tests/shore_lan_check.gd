extends SceneTree
## Run one headless process with "-- host" and another with "-- guest <host-ip>".
## Test setup positions actors at landmarks and advances cooking after HEATING
## replicates. The actions, results, transfers and poses use the real ENet room.

const Items := preload("res://scripts/prototype/shore_items.gd")
const Fishing := preload("res://scripts/prototype/fishing_phases.gd")
const Cooking := preload("res://scripts/prototype/crab_cooking.gd")
const Bait := preload("res://scripts/prototype/shore_bait.gd")
const CampDefs := preload("res://scripts/prototype/camp_defs.gd")
const Item := Items.Id
const HOST_GAME_ID := "船长_A"
const GUEST_GAME_ID := "岛民-2"

class Barrier extends Node:
	var arrivals: Dictionary[StringName, bool] = {}
	var poses: Dictionary[StringName, Array] = {}

	@rpc("any_peer", "call_remote", "reliable")
	func arrive(stage: StringName) -> void:
		arrivals[stage] = true

	@rpc("any_peer", "call_remote", "reliable")
	func report_pose(stage: StringName, pos: Vector3, yaw: float) -> void:
		poses[stage] = [pos, yaw]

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
		# The cooking regression needs one crab from each of the first two casts.
		_coast._fishing_rng.seed = 42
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
	_check_habitats()
	if args.has("focus-only"):
		await _check_local_focus()
		print("FOCUS-LAN ", "HOST" if _host else "GUEST", " ", "PASS" if _failures==0 else "FAIL")
		quit(int(_failures!=0))
		return
	await _fish_and_pack(_guest_id, 10)
	await _fish_and_pack(1, 20)
	await _check_natural_bait()
	await _check_deep_fish()
	await _kill_and_loot()
	await _check_fox()
	await _check_steering_sync()
	await _check_firearms()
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
	await _until("reeling spawns a live crab tagged to its angler", func(): return _catch_id(id) > 0)
	var catch_id := _catch_id(id)
	_check(_items(id).count(Item.CRAB) == 0 and _coast._wildlife._catches[catch_id].item == Item.CRAB,
			"the crab is in the world before pickup")
	await _meet(StringName("live_crab_%d" % id))
	if action_here:
		_coast._send_action(&"loot", catch_id)
	await _until("picking up the live crab awards exactly one", func():
		return (_items(id).count(Item.CRAB) == 1 and not _coast._wildlife._catches.has(catch_id)))
	await _meet(StringName("crab_in_pack_%d" % id))
	await _check_bait_transfer(id)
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


func _check_bait_transfer(id: int) -> void:
	var action_here := _self_id == id
	var crab_slot := _items(id).find(Item.CRAB)
	if action_here:
		_coast._send_action(&"select", crab_slot)
		await _until("player holds the crab before pressing F", func(): return _state(id)["held"] == Item.CRAB)
		var event := InputEventKey.new()
		event.physical_keycode = KEY_F
		event.pressed = true
		root.push_input(event, true)
		event.pressed = false
		root.push_input(event, true)
	await _until("fish bait move replicates", func():
		return _state(id)["bait"][0] == Item.CRAB and not _items(id).has(Item.CRAB))
	if action_here:
		_check(_coast._hud._bait_slot._slots[0].item == Item.CRAB, "active bait appears beside the hotbar")
	await _meet(StringName("bait_visible_%d" % id))
	if action_here:
		_coast._show_player_panel(true)
		_coast._hud.player_panel.bait_moved.emit(Vector2i(Bait.Row.BAIT, 0), Vector2i(Bait.Row.QUICKBAR, crab_slot),
				Vector2i(Item.CRAB, Item.EMPTY))
		_coast._show_player_panel(false)
	await _until("returning bait restores exactly one crab", func():
		return (_items(id).count(Item.CRAB) == 1 and _state(id)["bait"][0] == Item.EMPTY
				and _state(id)["active_bait"] == -1))
	if action_here:
		_coast._send_action(&"select", _items(id).find(Item.ROD))
	await _until("player holds the rod again", func(): return _state(id)["held"] == Item.ROD)
	await _meet(StringName("bait_returned_%d" % id))


func _check_natural_bait() -> void:
	if _host:
		var angler = _coast._anglers[_guest_id]
		_coast._give_item(angler, Item.RABBIT)
		_coast._publish()
	await _until("guest receives a rabbit for bait", func(): return _items(_guest_id).has(Item.RABBIT))
	if not _host:
		_coast._send_action(&"select", _items(_guest_id).find(Item.RABBIT))
		await _until("guest holds the rabbit", func(): return _state(_guest_id)["held"] == Item.RABBIT)
		_coast._send_action(&"stow_bait", Item.RABBIT)
	await _until("both see rabbit equipped as bait", func(): return _state(_guest_id)["bait"][0] == Item.RABBIT)
	if not _host:
		_coast._send_action(&"select", _items(_guest_id).find(Item.ROD))
		await _until("guest holds rod with bait", func(): return _state(_guest_id)["held"] == Item.ROD)
		await _place(Vector3(34.5, 1.18, 0.4))
		_player.camera_rig.rotation.y = -PI / 2.0
		_player.pitch_pivot.rotation.x = 0.0
		await _pause(0.22)
		_coast._send_action(&"fish")
	await _until("natural bait is consumed by the time the bite replicates", func():
		return (_state(_guest_id)["fishing"] == Fishing.BITE and _state(_guest_id)["bait"][0] == Item.EMPTY
				and _state(_guest_id)["active_bait"] == -1))
	await _meet(&"natural_bite_visible")
	if _host:
		await _place(Vector3(34.5, 1.18, 0.5))
	if not _host:
		_coast._send_action(&"fish")
	await _until("both see one guaranteed live fish from the guest cast", func():
		return _catch_id(_guest_id) > 0 and Items.fish_tier(_coast._wildlife._catches[_catch_id(_guest_id)].item) > 0)
	var token := _catch_id(_guest_id)
	await _meet(&"live_fish_race")
	_coast._send_action(&"loot", token)
	await _until("a contested live fish is awarded exactly once", func():
		var fish := 0
		for id in [1, _guest_id]:
			for item in _items(id):
				fish += int(Items.fish_tier(item) > 0)
		return fish == 1 and not _coast._wildlife._catches.has(token))
	await _meet(&"guaranteed_fish_caught")


func _catch_id(owner: int) -> int:
	for token in _coast._wildlife._catches:
		if _coast._wildlife._catches[token].owner_id == owner:
			return token
	return 0


func _check_habitats() -> void:
	var grass := 0
	var beach := 0
	for site in _coast._wildlife._sites:
		_check(site.item not in [Item.CRAB, Item.LOBSTER], "wildlife roster excludes fished shellfish")
		if site.habitat != null:
			_check(site.habitat.contains(site.root.global_position), "spawn is inside its habitat on both peers")
			if site.habitat.name == &"Grass":
				grass += 1
			else:
				beach += 1
	_check(grass == 5 and beach == 3, "both peers use configured habitat capacity")


func _check_deep_fish() -> void:
	if _host:
		var angler = _coast._anglers[1]
		angler.bait.add(Item.RABBIT)
		_coast._publish()
		await _board()
		await _deck(Vector3(0.2, 0.30, -0.9))
		_player.camera_rig.rotation.y = -PI / 2.0
		_player.pitch_pivot.rotation.x = 0.0
		_coast._send_action(&"fish")
	await _until("offshore bite selects deep pool", func(): return _state(1)["fishing"] == Fishing.BITE)
	await _meet(&"deep_bite")
	if _host:
		_coast._send_action(&"fish")
	await _until("hostile fish spawns and is visible on both peers", func():
		return _catch_id(1) > 0 and _coast._wildlife._catches[_catch_id(1)].hostile)
	var token := _catch_id(1)
	_check(_coast._wildlife._find_loot(token) == null, "hostile fish cannot be picked up alive")
	await _until("deep fish boat impact replicates", func(): return _coast._canoe.get_children().any(
				func(child): return child is Label3D and child.text.contains("撞击木舟")))
	await _meet(&"boat_impact_visible")
	if _host:
		_coast._wildlife.damage_catch(token, 10)
		_coast._publish()
	await _until("hostile fish removal replicates", func(): return not _coast._wildlife._catches.has(token))
	await _meet(&"deep_fish_removed")
	if _host:
		_coast._send_action(&"boat_leave")


func _site_of(item: int):
	for s in _coast._wildlife._sites:
		if s.item == item and not s.boss:
			return s
	return null


func _check_fox() -> void:
	var fox = _site_of(Item.FOX_MEAT)
	var rabbit = _site_of(Item.RABBIT)
	var motion_enum = _coast._wildlife.Motion

	# T-29: Both players stand on shore; grass animals wander on both peers
	await _place(Vector3(34.5, 1.18, 0.4))
	await _meet(&"wander_shore_ready")
	var fox_wander_origin := Vector3(12.6, 2.9, -6.8)
	var rab_wander_origin := Vector3(4.5, 2.9, 5.0)
	if _host:
		fox.aggressor = 0
		fox.wander_pause_until = 0
		fox.wander_retarget_at = 0
		fox.root.global_position = fox_wander_origin
		fox.generation += 1
		rabbit.wander_pause_until = 0
		rabbit.wander_retarget_at = 0
		rabbit.root.global_position = rab_wander_origin
		rabbit.generation += 1
		_coast._publish()
	await _until("T-29 grass fox and rabbit wander replicate across LAN", func():
		return (fox.root.global_position.distance_to(fox_wander_origin) > 0.22
				and rabbit.root.global_position.distance_to(rab_wander_origin) > 0.22
				and fox.habitat.contains(fox.root.global_position)))
	await _meet(&"wander_verified")

	# T-32 (1): Active pounce when players are far -> MouthSocket carry without ground corpse
	if _host:
		_coast._wildlife.fox_digest_seconds = 25.0
		_coast._wildlife._spawn_site(fox, Time.get_ticks_msec())
		_coast._wildlife._spawn_site(rabbit, Time.get_ticks_msec())
		fox.root.global_position = Vector3(10.3, 2.9, 1.6)
		fox.generation += 1
		rabbit.wander_pause_until = Time.get_ticks_msec() + 5000
		rabbit.root.global_position = Vector3(12.0, 2.9, 1.6)
		rabbit.generation += 1
		_coast._publish()
	var apex := [0.]
	await _until("T-32 fox pounces live rabbit into MouthSocket on both peers", func():
		if fox.motion == _coast._wildlife.Motion.POUNCE:
			apex[0] = maxf(apex[0],fox.root.global_position.y-2.9)
		return (fox.carried_item == Item.RABBIT and fox.animator != null
				and fox.animator.carried_visual != null and rabbit.health == 0 and rabbit.token == 0))
	_check(apex[0]>=4. and apex[0]<=5.,"08 host and replica show one real 4-5 m fox arc, rise="+str(apex[0]))
	await _meet(&"fox_pounced_rabbit")

	# T-32 (2): Nonlethal strike while carrying keeps rabbit in mouth and triggers chase
	var test_point := Vector3(11.0, 2.9, 2.0)
	if _host:
		_coast.test_wildlife_damage = 1
		fox.root.global_position = test_point
		fox.generation += 1
		_coast._publish()
	await _until("both peers see carrying fox at chase landmark", func():
		return fox.root.global_position.distance_to(test_point) < 0.35 and fox.carried_item == Item.RABBIT)
	if not _host:
		await _place(fox.root.global_position + Vector3(0.72, 0, 0))
		_aim(fox.hurtbox.global_position)
		await _pause(0.45)
		_coast._send_action(&"melee")
	await _until("T-32 nonlethal strike triggers chase while keeping rabbit in mouth", func():
		return (fox.aggressor == _guest_id and fox.health == 9
				and fox.carried_item == Item.RABBIT and fox.animator.carried_visual != null))
	var chase_start: Vector3 = fox.root.global_position
	if not _host:
		await _place(_player.global_position + Vector3.RIGHT * 1.8)
	await _until("both peers see carrying fox move during pursuit", func():
		return fox.root.global_position.distance_to(chase_start) > 0.25 and fox.carried_item == Item.RABBIT)
	await _meet(&"fox_chased")
	if not _host:
		await _place(Vector3(30.0, 2.7, 0.2))
	await _until("fox disengages outside grass while keeping carried rabbit", func():
		return fox.aggressor == 0 and fox.carried_item == Item.RABBIT)
	await _meet(&"fox_disengaged")

	# T-32 (3): Killing carrying fox spawns dual drop [FOX_MEAT, RABBIT] and resolves competing pickup once
	var rab_before: int = _items(1).count(Item.RABBIT) + _items(_guest_id).count(Item.RABBIT)
	if _host:
		_coast.test_wildlife_damage = 10
		fox.root.global_position = test_point
		fox.generation += 1
		_coast._publish()
	await _until("carrying fox reset to landmark for lethal test", func():
		return fox.root.global_position.distance_to(test_point) < 0.35)
	if not _host:
		await _place(fox.root.global_position + Vector3(0.68, 0, 0))
		_aim(fox.hurtbox.global_position)
		await _pause(0.45)
		_coast._send_action(&"melee")
	await _until("T-32 separate meat and rabbit on both peers", func():
		return (fox.health==0 and fox.token>0 and fox.loot==PackedInt32Array([Item.FOX_MEAT])
				and _rabbit_drop(fox.root.position)>0))
	var extra := _rabbit_drop(fox.root.position)
	var dual_token: int = fox.token
	var drop_spot: Vector3 = fox.pickup.global_position
	await _place(drop_spot + Vector3(0.65, 0, 0))
	await _meet(&"fox_dual_race")
	_coast._send_action(&"loot", dual_token)
	await _until("fox meat claimed once across LAN", func(): return fox.token == 0)
	_check(_coast._wildlife._drops.has(extra),"rabbit remains after fox claim")
	await _meet(&"race_rabbit")
	_coast._send_action(&"loot",extra)
	await _until("separate rabbit claimed",func(): return not _coast._wildlife._drops.has(extra))
	_coast._send_action(&"loot", dual_token)
	await _pause(0.22)
	var fox_meat_total: int = _items(1).count(Item.FOX_MEAT) + _items(_guest_id).count(Item.FOX_MEAT)
	var rab_after: int = _items(1).count(Item.RABBIT) + _items(_guest_id).count(Item.RABBIT)
	_check(fox_meat_total == 1 and rab_after - rab_before == 1,
			"T-32 competing pickup on carrying fox awards 1 fox meat + 1 rabbit without duplication")
	await _meet(&"fox_dual_checked")
	if _host:
		_check(_coast._rabbit_quest_count == 0, "T-32 fox-carried rabbit does not count toward rabbit quest")
		for pid in [1, _guest_id]:
			var angler = _coast._anglers[pid]
			for idx in range(angler.items.size()):
				if angler.items[idx] in [Item.FOX_MEAT, Item.RABBIT]:
					angler.items[idx] = Item.EMPTY
		if _coast._anglers[_guest_id].items.has(Item.FIELD_KNIFE):
			_coast._anglers[_guest_id].active = _coast._anglers[_guest_id].items.find(Item.FIELD_KNIFE)
		_coast._publish()
	await _until("dual drop test items cleared from quickbars", func():
		return _items(1).count(Item.FOX_MEAT) + _items(_guest_id).count(Item.FOX_MEAT) == 0)
	await _meet(&"fox_dual_cleaned")

	# T-32 (4): Nearby player puts fox into STALK; killing rabbit lets fox snatch corpse
	if _host:
		_coast._wildlife._spawn_site(fox, Time.get_ticks_msec())
		_coast._wildlife._spawn_site(rabbit, Time.get_ticks_msec())
		fox.root.global_position = Vector3(10.3, 2.9, 1.8)
		fox.generation += 1
		rabbit.wander_pause_until = Time.get_ticks_msec() + 6000
		rabbit.root.global_position = Vector3(12.2, 2.9, 1.8)
		rabbit.generation += 1
		_coast._publish()
	if _host:
		await _place(Vector3(34.5, 1.18, 0.4))
	else:
		await _place(Vector3(8.2, 2.9, 1.8))
	await _until("T-32 nearby player replicates fox STALK pose on both peers", func():
		return fox.motion == motion_enum.STALK and rabbit.health == 10 and fox.carried_item == Item.EMPTY)
	await _meet(&"fox_stalking")
	if not _host:
		await _place(rabbit.root.global_position + Vector3(0.52, 0.0, 0.0))
		_player.place_on_foot(rabbit.root.global_position + Vector3(0.48, 0.024, 0.0))
		_aim(rabbit.hurtbox.global_position)
		await _pause(0.10)
		_aim(rabbit.hurtbox.global_position)
		_coast._send_action(&"melee")
		for _step in range(8):
			if rabbit.health == 0:
				break
			_player.place_on_foot(rabbit.root.global_position + Vector3(0.48, 0.024, 0.0))
			_aim(rabbit.hurtbox.global_position)
			await _pause(0.05)
	await _until("guest kills wild rabbit leaving ground corpse", func():
		return rabbit.health == 0 and rabbit.token > 0)
	if not _host:
		await _place(Vector3(8.2, 2.9, 1.8))
	await _until("T-32 stalking fox snatches player-killed rabbit corpse across LAN", func():
		return fox.carried_item == Item.RABBIT and rabbit.token == 0)
	if _host:
		_coast._wildlife.fox_digest_seconds = 15.0
	await _until("T-32 both peers retain one kill after the fox takes the corpse", func():
		return int(_coast.get_rabbit_guide_quest_progress().count) == 1)
	await _meet(&"fox_snatch_done")


func _check_steering_sync() -> void:
	# L-21 LAN: 转身期间双端位置差 < 0.15m、朝向差 < 10° 且无单帧大跳
	var fox = _site_of(Item.FOX_MEAT)
	var rab = _site_of(Item.RABBIT)
	var badger = _site_of(Item.BADGER_MEAT)
	var anchor := Vector3(11.0, 2.9, 1.8)
	if _host:
		_coast._wildlife._spawn_site(fox, Time.get_ticks_msec())
		fox.root.global_position = anchor
		_coast._wildlife.snap_facing(fox, 0.0, true) # 朝 -Z
		fox.wander_pause_until = Time.get_ticks_msec() + 5000
		fox.generation += 1
		if rab != null:
			rab.root.global_position = Vector3(4.0, 2.9, -6.5)
			rab.health = 0
			rab.token = 0
			rab.respawn_at = Time.get_ticks_msec() + 15000
		if badger != null:
			badger.wander_pause_until = Time.get_ticks_msec() + 5000
		_coast._publish()
	if _host:
		await _place(Vector3(34.5, 1.18, 0.4))
	else:
		# 先站在 -Z 方向，等两端同步到初始朝向
		await _place(Vector3(11.0, 2.9, -2.2))
	await _until("L-21 both peers align initial fox pose", func():
		return (fox.root.global_position.distance_to(anchor) < 0.12
				and absf(angle_difference(fox.root.rotation.y, 0.0)) < deg_to_rad(5.0)))
	await _meet(&"steer_sync_start")

	# Guest 移到狐狸正后方 (+Z)，触发 STALK 180° 平滑原地转身
	if not _host:
		await _place(Vector3(11.0, 2.9, 5.2))
	await _meet(&"steer_turn_begun")

	var max_pos_err := 0.0
	var max_yaw_err_deg := 0.0
	var max_guest_jump_deg := 0.0
	var prev_yaw: float = fox.root.rotation.y
	for i in range(6):
		for _f in range(5):
			await physics_frame
			var step_deg := rad_to_deg(absf(angle_difference(prev_yaw, fox.root.rotation.y)))
			max_guest_jump_deg = maxf(max_guest_jump_deg, step_deg)
			prev_yaw = fox.root.rotation.y
		var my_pos: Vector3 = fox.root.global_position
		var my_yaw: float = fox.root.rotation.y
		var tag := StringName("steer_s%d" % i)
		_barrier.report_pose.rpc_id(_peer_id, tag, my_pos, my_yaw)
		await _until("steer pose sample %d" % i, func(): return _barrier.poses.has(tag))
		var peer_rec: Array = _barrier.poses[tag]
		var p_err: float = my_pos.distance_to(peer_rec[0])
		var y_err_deg := rad_to_deg(absf(angle_difference(my_yaw, float(peer_rec[1]))))
		max_pos_err = maxf(max_pos_err, p_err)
		max_yaw_err_deg = maxf(max_yaw_err_deg, y_err_deg)
		prev_yaw = fox.root.rotation.y
		await _meet(StringName("steer_done_%d" % i))
		prev_yaw = fox.root.rotation.y
	print("METRIC L21 LAN ", "HOST" if _host else "GUEST",
			": max_pos_err=", snappedf(max_pos_err, 0.001), "m max_yaw_err=",
			snappedf(max_yaw_err_deg, 0.01), "deg max_frame_jump=", snappedf(max_guest_jump_deg, 0.01), "deg")
	_check(max_pos_err < 0.15, "L-21 LAN turning position diff (%.3fm) < 0.15m" % max_pos_err)
	_check(max_yaw_err_deg < 10.0, "L-21 LAN turning yaw diff (%.2fdeg) < 10.0deg" % max_yaw_err_deg)
	_check(max_guest_jump_deg < 18.0, "L-21 LAN no single-frame yaw snap during turn (%.2fdeg)" % max_guest_jump_deg)
	await _meet(&"steer_sync_verified")


func _check_firearms() -> void:
	# T-38 LAN: 拾取手枪/步枪、第三人称持枪姿态区分、权威开火扣弹与 Q 丢弃抢拾不复制
	if not _host:
		await _near_prop(&"pistol")
		_coast._send_action(&"pistol")
	else:
		await _near_prop(&"rifle")
		_coast._send_action(&"rifle")
	await _until("T-38 guest pistol and host rifle pickup replicate", func():
		return _items(_guest_id).has(Item.PISTOL) and _items(1).has(Item.RIFLE))
	if not _host:
		_coast._send_action(&"select", _items(_guest_id).find(Item.PISTOL))
	else:
		_coast._send_action(&"select", _items(1).find(Item.RIFLE))
	await _until("T-38 held firearm states replicate on both peers", func():
		return _state(_guest_id).get("held") == Item.PISTOL and _state(1).get("held") == Item.RIFLE)
	var peer_actor: Player = _coast._remote_players.get(_peer_id)
	if _host:
		await _until("T-38 host sees guest third-person pistol single-hand stance", func():
			return peer_actor != null and peer_actor.is_holding(&"pistol") and not peer_actor._world_arms.use_left_hand)
	else:
		await _until("T-38 guest sees host third-person rifle two-hand stance", func():
			return peer_actor != null and peer_actor.is_holding(&"rifle") and peer_actor._world_arms.use_left_hand)
	await _meet(&"firearms_equipped")

	if not _host:
		var eye := _player.global_position + Vector3.UP * 1.55
		_coast._send_fire_intent(&"pistol", eye, Vector3.LEFT, false)
	await _until("T-38 authoritative pistol shot deducts exactly 1 round on both peers", func():
		return int(_state(_guest_id).get("ammo", {}).get("pistol", 12)) == 11)
	await _meet(&"firearm_shot_synced")

	# Guest Q 丢弃手枪，双人同时 E 抢拾验证不复制
	if not _host:
		await _place(Vector3(15.5, 2.9, 2.8))
		_player.camera_rig.rotation.y = -PI / 2.0
		await _pause(0.25)
		_coast._send_action(&"drop", Item.PISTOL)
	await _until("T-38 guest Q drops pistol in both worlds", func(): return _loose_token(Item.PISTOL) > 0)
	var ptoken := _loose_token(Item.PISTOL)
	var ppos: Vector3 = _coast._wildlife._drops[ptoken].root.global_position
	await _place(ppos + Vector3(0.75, 0, 0))
	await _meet(&"pistol_race")
	_coast._send_action(&"loot", ptoken)
	await _until("T-38 contested pistol drop consumed once", func(): return _loose_token(Item.PISTOL) == 0)
	_coast._send_action(&"loot", ptoken)
	await _pause(0.20)
	_check(_items(1).count(Item.PISTOL) + _items(_guest_id).count(Item.PISTOL) == 1,
			"T-38 competing pistol pickup produces exactly one pistol")
	await _meet(&"pistol_race_checked")
	# 清理测试枪械并恢复 Guest 军刀手持，保障后续 _race_for_drop 顺畅
	if _host:
		for pid in [1, _guest_id]:
			var angler = _coast._anglers[pid]
			for idx in range(angler.items.size()):
				if angler.items[idx] in [Item.PISTOL, Item.RIFLE, Item.SNIPER]:
					angler.items[idx] = Item.EMPTY
		var g_angler = _coast._anglers[_guest_id]
		if g_angler.items.has(Item.FIELD_KNIFE):
			g_angler.active = g_angler.items.find(Item.FIELD_KNIFE)
		_coast._publish()
	await _until("T-38 test firearms cleaned up", func():
		return _items(1).count(Item.RIFLE) == 0 and _items(1).count(Item.PISTOL) + _items(_guest_id).count(Item.PISTOL) == 0)
	await _meet(&"firearms_done")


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
	await _check_camp_shop_and_boss()
	if _host:
		await _pause(0.35)
		_coast._hud.leave_requested.emit()
		_check(_coast._mode == _coast.Mode.OFFLINE and _coast._snapshot.size() == 1, "host closes room cleanly")
	else:
		await _until("host shutdown returns guest to offline", func(): return _coast._mode == _coast.Mode.OFFLINE)
		_check(_coast._remote_players.is_empty(), "guest has no ghost actors after shutdown")


func _check_camp_shop_and_boss() -> void:
	# T-39 & T-40 联机验收：占座、0→1 升营同步+弹开+过场、双端领手枪、重连防重领、商店越代/差额/去重、Boss 召唤与双人团灭免费重试
	_check(_coast.get_camp_level() == 0 and not _coast.is_camp_feature_unlocked(&"surfboard"),
			"T-39 LAN both peers see camp_level 0 before upgrade")

	# 1. 升营前越代买冲浪板 & 提前领手枪均被房主拒绝
	if not _host:
		_coast._send_camp_buy(&"surfboard")
		await _near_prop(&"pistol_crate")
		_coast._send_action(&"pistol_crate")
	await _pause(0.25)
	_check(_points() == 20 and not _items(_guest_id).has(Item.PISTOL)
			and not _coast.get_player_purchased(GUEST_GAME_ID).has("surfboard"),
			"T-39/T-40 LAN blocks lv1 pistol claim and surfboard purchase at camp level 0")

	# 2. 房主先离开木舟划桨位并坐上营地枕木，访客试图叠坐被拒；随后访客手持钥匙升级 0→1，房主被安全弹开且双端收到过场 RPC
	if _host and _coast._canoe.rower_id == 1:
		_coast._send_action(&"boat_stand")
	await _until("T-39 LAN host leaves canoe rowing seat before camp check",
			func(): return _coast._canoe.rower_id == 0)
	await _pause(0.35)
	if _host:
		await _near_prop(&"camp_seat")
		_coast._send_action(&"camp_seat")
	await _until("T-39 LAN host occupies camp log seat", func():
		return (_coast._camp_seat_occupant == 1) if _host else (int(_coast._client_camp_state.get("seat_occupant", 0)) == 1))
	if not _host:
		await _near_prop(&"camp_seat")
		_coast._send_action(&"camp_seat")
	await _pause(0.2)
	if _host:
		_check(_coast._camp_seat_occupant == 1, "T-39 LAN second player cannot stack onto occupied camp seat")
	await _meet(&"camp_seat_checked")

	if not _host and int(_state(_guest_id).get("held", Item.EMPTY)) != Item.CAMP_KEY:
		var key_slot := _items(_guest_id).find(Item.CAMP_KEY)
		_coast._send_action(&"select", key_slot)
	await _until("T-39 LAN guest holds camp_key", func(): return _state(_guest_id).get("held") == Item.CAMP_KEY)
	if not _host:
		await _near_prop(&"camp_upgrade")
		_coast._send_action(&"camp_upgrade")
	await _until("T-39 LAN both peers sync camp_level == 1 and key consumed", func():
		return (_coast.get_camp_level() == 1 and _items(_guest_id).count(Item.CAMP_KEY) == 0))
	_check(_coast.is_camp_feature_unlocked(&"surfboard")
			and _coast.is_camp_feature_unlocked(&"formal_rod")
			and _coast.is_camp_feature_unlocked(&"simple_kitchen"),
			"T-39 LAN level-1 unlocks replicated on both peers")
	_check(_coast._cutscene_seen_count >= 1 and _coast._props._level1_hut.visible,
			"T-39 LAN camp upgrade cutscene RPC and level-1 hut replicated")
	if _host:
		var camp_pos: Vector3 = _coast._props.camp_world_position()
		var hdist := Vector2(_player.global_position.x - camp_pos.x, _player.global_position.z - camp_pos.z).length()
		_check(_coast._camp_seat_occupant == 0 and hdist > CampDefs.EVICT_RADIUS
				and _coast._anglers[1].health == _coast.TEST_PLAYER_HP,
				"T-39 LAN seated host safely evicted outside camp zone with 0 damage")
	await _meet(&"camp_upgraded")

	# 3. 等待弹开冷却结束，双端各自免费领 1 把手枪，访客重复领取被拒
	await _pause(0.35)
	await _near_prop(&"pistol_crate")
	_coast._send_action(&"pistol_crate")
	await _until("T-39 LAN both host and guest receive 1 free pistol each", func():
		return (_items(1).count(Item.PISTOL) == 1 and _items(_guest_id).count(Item.PISTOL) == 1))
	if not _host:
		_coast._send_action(&"pistol_crate")
		_coast._send_action(&"claim_pistol")
	await _pause(0.2)
	_check(_items(_guest_id).count(Item.PISTOL) == 1 and _points() == 20,
			"T-39 LAN duplicate pistol claim blocked and 0 points charged")
	await _meet(&"pistols_claimed")

	# 4. 访客断线用相同 game_id 重连（新 peer_id）→ 仍看到 1 级营地且禁止重复领枪
	var pre_rejoin_gid := _guest_id
	if _host:
		_barrier.arrive.rpc_id(_peer_id, &"leave_for_pistol_check")
		await _until("T-39 LAN host sees guest disconnect", func(): return _coast._snapshot.size() == 1)
	else:
		await _until("T-39 LAN wait disconnect cue", func():
			return _barrier.arrivals.has(&"leave_for_pistol_check"))
		_coast._hud.leave_requested.emit()
		await _pause(0.55)
		_coast._hud.join_requested.emit(_address)
	await _until("T-39 LAN rejoined guest syncs camp_level 1 and pistol_claimed flag", func():
		return (_coast._snapshot.size() == 2 and _coast.get_camp_level() == 1 and _coast.is_pistol_claimed(GUEST_GAME_ID)))
	_guest_id = int(_coast._snapshot.keys().filter(func(id): return id != 1)[0])
	_peer_id = _guest_id if _host else 1
	_check(_guest_id != pre_rejoin_gid, "T-39 LAN guest rejoined with new peer_id")
	if not _host:
		await _near_prop(&"pistol_crate")
		_coast._send_action(&"pistol_crate")
	await _pause(0.25)
	_check(_items(_guest_id).count(Item.PISTOL) == 0,
			"T-39 LAN reconnected guest with same game_id cannot claim a second free pistol")
	await _meet(&"pistol_rejoin_checked")

	# 5. T-40 商店权威购买（点数不足差额提示 + 合法扣点 + 重复购买不扣点）与兔子向导免伤
	var guide: Node3D = _coast._props.targets.get(&"rabbit_guide")
	_check(guide != null and bool(guide.get_meta(&"invulnerable_npc", false)),
			"T-40 LAN rabbit guide exists and is invulnerable on both peers")
	if not _host:
		_coast._send_camp_buy(&"surfboard")
	await _pause(0.2)
	_check(_points() == 20 and not _coast.get_player_purchased(GUEST_GAME_ID).has("surfboard"),
			"T-40 LAN insufficient points surfboard buy rejected")
	await _meet(&"surfboard_rejected")
	if not _host:
		_coast._send_camp_buy(&"field_knife")
	await _until("T-40 LAN guest buys field_knife (20 -> 10 pts)", func():
		return (_points() == 10 and _items(_guest_id).has(Item.FIELD_KNIFE)))
	if not _host:
		_coast._send_camp_buy(&"field_knife")
		_coast._send_camp_buy(&"field_knife")
	await _pause(0.2)
	_check(_points() == 10 and _items(_guest_id).count(Item.FIELD_KNIFE) == 1,
			"T-40 LAN double purchase blocked without extra deduction")
	await _meet(&"shop_checked")

	# 6. T-40 Boss 蜜獾召唤 → 防双 Boss → 双人全灭 FREE_RETRY → 免费再战（仅扣 1 份召唤物）
	if _host:
		_coast._points = 20
		_coast._publish()
	await _until("T-40 LAN points ready for lure exchange", func(): return _points() == 20)
	if not _host:
		_coast._send_action(&"exchange_lure")
	await _until("T-40 LAN guest exchanges 1 badger lure (20 -> 0 pts)", func():
		return (_points() == 0 and _coast.get_badger_lures() == 1))
	await _approach_altar(&"altar_initial")
	if not _host:
		_coast._send_action(&"boss_summon")
	await _until("T-40 LAN boss summoned (ACTIVE, 0 lures left)", func():
		return (_coast._snapshot.size() == 2 and _coast.get_boss_state() == CampDefs.BossState.ACTIVE
				and _coast.get_badger_lures() == 0 and _coast._wildlife.count_active_bosses() == 1))
	if not _host:
		_coast._send_action(&"boss_summon")
	await _pause(0.18)
	_check(_coast._wildlife.count_active_bosses() == 1 and _coast.get_badger_lures() == 0,
			"T-40 LAN duplicate summon blocked (strictly 1 boss)")
	await _meet(&"dup_summon_checked")

	# 仅访客倒下不算团灭；双方均倒下 → 全员团灭切 FREE_RETRY
	if _host:
		_coast._on_creature_attack("Boss蜜獾", _guest_id, Vector3.ZERO, _coast.TEST_PLAYER_HP)
		_coast._publish()
	await _until("T-40 LAN guest defeated while host alive",
			func(): return bool(_state(_guest_id).get("drowned", false)))
	_check(_coast.get_boss_state() == CampDefs.BossState.ACTIVE,
			"T-40 LAN single player down does NOT trigger party wipe")
	await _meet(&"single_down_checked")
	if _host:
		_coast._on_creature_attack("Boss蜜獾", 1, Vector3.ZERO, _coast.TEST_PLAYER_HP)
		_coast._publish()
	await _until("T-40 LAN full party wipe transitions ACTIVE -> FREE_RETRY", func():
		return (_coast.get_boss_state() == CampDefs.BossState.FREE_RETRY and _coast._wildlife.count_active_bosses() == 0))
	if _host:
		_coast._anglers[1].respawn_remaining = 0.05
		_coast._anglers[_guest_id].respawn_remaining = 0.05
	await _until("T-40 LAN both players respawn after wipe", func():
		return (not bool(_state(1).get("drowned", true)) and not bool(_state(_guest_id).get("drowned", true))))
	await _pause(0.45)
	await _approach_altar(&"altar_retry")
	if not _host:
		_coast._send_action(&"boss_summon")
	await _until("T-40 LAN FREE_RETRY re-summons boss with 0 lures spent", func():
		return (_coast._snapshot.size() == 2 and _coast.get_boss_state() == CampDefs.BossState.ACTIVE
				and _coast.get_badger_lures() == 0 and _coast._wildlife.count_active_bosses() == 1))
	await _meet(&"boss_retry_checked")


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


# 位置和交互分属两个网络通道。等房主收到访客落点，再从访客端发一次交互。
func _approach_altar(stage: StringName) -> void:
	if _host:
		await _until(str(stage) + " guest in range on host", func():
			return _coast._in_range(_coast._anglers[_guest_id].position, &"boss_summon"))
	else:
		await _near_prop(&"boss_summon")
	await _meet(stage)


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

func _rabbit_drop(at: Vector3) -> int:
	for key in _coast._wildlife._drops:
		var other = _coast._wildlife._drops[key]
		if other.item==Item.RABBIT and other.root.position.distance_to(at)<1.3:
			return key
	return 0


func _check_local_focus() -> void:
	var fox = _site_of(Item.FOX_MEAT)
	var fauna = _coast._wildlife
	var at := Vector3(10.2,2.9,1.5)
	await _place(at+Vector3(.93 if _host else -.93,0,1.16))
	await _meet(&"near_drops")
	if _host:
		fox.root.global_position = at
		fox.generation += 1
		fox.carried_item = Item.RABBIT
		fauna.damage(fauna._sites.find(fox),fox.health,1)
		_coast._publish()
	if not await _until("replicated two tokens",func(): return fox.token>0 and _rabbit_drop(at)>0):
		return
	var rabbit := _rabbit_drop(at)
	var meat: int = fox.token
	var selected = fox if _host else fauna._drops[rabbit]
	var other = fauna._drops[rabbit] if _host else fox
	await _pause(.24)
	_aim(selected.pickup.global_position)
	await _pause(.39)
	await _meet(&"aimed_at_different_items")
	_check(fauna._focused==selected,"each peer selects its own object")
	for obj in [selected,other]:
		var mesh = obj.loot_visual.find_children("*","MeshInstance3D",true,false).front()
		_check((mesh.material_overlay==fauna._outline)==(obj==selected),"white rim is local to one visual")
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://.checks/lagoon/lan_"+("host" if _host else "guest")+".png")
	await _meet(&"local_rim")
	_coast._send_action(&"loot",meat)
	await _until("both see meat removed",func(): return fox.token==0)
	_check(fauna._drops.has(rabbit),"unclaimed prey still visible")
	await _meet(&"meat_taken")
	_coast._send_action(&"loot",rabbit)
	await _until("both see prey removed",func(): return not fauna._drops.has(rabbit))
	await _pause(.23)
	for item in [Item.FOX_MEAT,Item.RABBIT]:
		_check(_items(1).count(item)+_items(_guest_id).count(item)==1,"single grant despite racing")
	await _meet(&"complete")
	await _pause(.23)
