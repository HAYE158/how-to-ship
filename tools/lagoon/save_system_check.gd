extends "res://tools/lagoon/island_check.gd"
## Comprehensive Save System verification:
## 1. SaveStore atomic write, backup fallback, double-corruption write lock, future-version protection, WorldSave envelope
## 2. 3-slot live pose + survival stats (health/hunger) + boat pose save & hot-reload
## 3. On-boat deck save & restore
## 4. Combat & underwater unsafe pose protection
## 5. OP isolation vs formal save slots + clean exit on slot load
## 6. Pause menu (Esc) -> Save slots -> Detail -> 2-step delete confirmation
const Store := preload("res://scripts/save/save_store.gd")
const State := preload("res://assets/岛屿/lagoon_island/island_state.gd")
const Canoe := preload("res://scripts/vehicles/canoe.gd")
const TEST_ROOT := "user://save_system_check_worlds"
const TEST_INDEX := "user://save_system_check_worlds/index.json"


func _cleanup_scratch() -> void:
	for s in range(1, Store.SLOT_COUNT + 1):
		State.delete_slot(s, TEST_ROOT)
	Store.delete_save_files(TEST_INDEX)


func _run() -> void:
	_cleanup_scratch()
	_test_store_safety_and_envelopes()
	_test_world_clock()
	_test_badger_health()
	await _boot()
	game.save_root_dir = TEST_ROOT
	game.save_index_file = TEST_INDEX
	await _test_multi_slot_live_pose_and_boat()
	await _test_combat_underwater_and_op_guards()
	await _test_pause_menu_slot_ui_and_delete()
	_test_protected_targets()
	if is_instance_valid(scene):
		scene.queue_free()
		await _frames(6)
	_cleanup_scratch()
	print("SAVE-SYSTEM-CHECK ", "FAIL" if bad else "PASS")
	quit(1 if bad else 0)


func _test_store_safety_and_envelopes() -> void:
	# Shared WorldSave envelope & PlayerRecord for future LAN/host reuse (design.md §5).
	var env := Store.make_world_envelope("slot_1", State.SCHEMA_VERSION, 3, {"points": 55})
	var rec := Store.default_player_record("player_alpha")
	_require(int(env.schema_version) == State.SCHEMA_VERSION and int(env.revision) == 3 and env.world_id == "slot_1", "WorldSave envelope carries schema, revision and world_id")
	_require(rec.player_id == "player_alpha" and not rec.pistol_claimed and rec.active_skills.size() == 2, "PlayerRecord default shape matches spec")

	# Double-corruption must lock writes and preserve disk bytes without silent wipe.
	var bad_path := Store.slot_path(2, TEST_ROOT)
	Store.ensure_parent_dir(bad_path)
	var f := FileAccess.open(bad_path, FileAccess.WRITE)
	f.store_string("{corrupt_primary")
	f.close()
	var sha_corrupt := FileAccess.get_sha256(bad_path)
	var st_corrupt := State.new()
	st_corrupt.load_slot(2, TEST_ROOT)
	_require(st_corrupt.load_status == Store.LoadStatus.CORRUPTED and st_corrupt.write_locked, "corrupted save without backup locks writes")
	var wrote_corrupt := st_corrupt.commit()
	_require(not wrote_corrupt and FileAccess.get_sha256(bad_path) == sha_corrupt, "locked corrupted save refuses silent overwrite")

	# Future schema version must refuse overwrite and keep file intact.
	var future_path := Store.slot_path(3, TEST_ROOT)
	Store.ensure_parent_dir(future_path)
	var ff := FileAccess.open(future_path, FileAccess.WRITE)
	ff.store_string(JSON.stringify({"schema_version": State.SCHEMA_VERSION + 5, "points": 999}))
	ff.close()
	var sha_future := FileAccess.get_sha256(future_path)
	var st_future := State.new()
	st_future.load_slot(3, TEST_ROOT)
	_require(st_future.load_status == Store.LoadStatus.FUTURE_VERSION and st_future.write_locked, "future schema version enters read-only protection")
	var wrote_future := st_future.commit()
	_require(not wrote_future and FileAccess.get_sha256(future_path) == sha_future, "future schema save is never overwritten")

	# Primary corrupt + valid backup recovers cleanly.
	State.delete_slot(2, TEST_ROOT)
	State.delete_slot(3, TEST_ROOT)
	var st_bak := State.new()
	st_bak.load_slot(2, TEST_ROOT)
	st_bak.data.points = 77
	st_bak.commit()
	st_bak.data.points = 88
	st_bak.commit()
	var fc := FileAccess.open(Store.slot_path(2, TEST_ROOT), FileAccess.WRITE)
	fc.store_string("{broken")
	fc.close()
	var st_rec := State.new()
	st_rec.load_slot(2, TEST_ROOT)
	_require(st_rec.load_status == Store.LoadStatus.BACKUP_RECOVERED and st_rec.data.points == 77 and st_rec.using_backup and not st_rec.write_locked, "corrupted primary falls back to valid backup")
	_require(st_rec.commit() and not st_rec.using_backup, "committing recovered backup heals primary slot")
	State.delete_slot(2, TEST_ROOT)


func _test_badger_health() -> void:
	var shop := State.new()
	shop.load_save("")
	shop.data.points = 10
	shop.buy(0)
	_require(shop.data.points==10 and shop.data.melee==-1,"ten points cannot buy knife")
	shop.buy(1)
	shop.buy(1)
	_require(shop.data.points==0 and shop.data.melee==1,"ten points buy one wooden stick")
	var path := Store.slot_path(2,TEST_ROOT)
	var old := Store.make_world_envelope("slot_2",13,1,State._default_data())
	old.elites = {"west":{"hp":2,"index":0,"generation":3,"cool":0.},
		"east":{"hp":0,"index":0,"generation":4,"cool":17.}}
	Store.atomic_write_json(path,old)
	var st := State.new()
	st.load_slot(2,TEST_ROOT)
	_require(st.elites.west.hp==44 and st.elites.east.hp==0 and st.elites.east.cool==17.,"v13 partial health and respawn")
	st.elites.west.hp = 2
	_require(st.cargo==[0,0],"legacy scooter starts empty")
	st.scooter_owned = true
	st.cargo = [State.Items.Id.BADGER_MEAT,State.Items.Id.BERRY]
	_require(st.commit(),"commit v15 health and scooter cargo")
	var again := State.new()
	again.load_slot(2,TEST_ROOT)
	_require(again.scooter_owned and again.cargo==st.cargo and not again.using_backup,"both scooter slots survive reload")
	_require(again.elites.west.hp==2 and again.elites.east.generation==4,"v15 low health not rescaled")
	State.delete_slot(2,TEST_ROOT)


func _test_world_clock() -> void:
	var path := Store.slot_path(2,TEST_ROOT)
	var previous := -1.
	for step in 5400:
		var seconds := step*.1
		var t := fmod(seconds,180.)
		var old_night := smoothstep(113.,124.,t)*(1.-smoothstep(160.,173.,t))>.65
		var next := State.migrate_clock(seconds)
		if next<previous or (fmod(next,1200.)>=600.)!=old_night:
			_require(false,"old phase or ordering at "+str(seconds))
			return
		previous = next
	_require(previous>3600.,"three old cycles stay ordered across dawn")
	for sample in [[0.,0,false],[45.,0,false],[119.,0,false],[120.,0,true],[165.,0,true],[170.,1,false],[180.,1,false],[485.,2,true]]:
		var old := Store.make_world_envelope("slot_2",12,1,State._default_data())
		old.world_time = sample[0]
		old.last_night = floori(sample[0]/180.) if sample[2] or sample[0]==170. else -1
		var f := FileAccess.open(path,FileAccess.WRITE)
		f.store_string(JSON.stringify(old))
		f.close()
		var st := State.new()
		st.load_slot(2,TEST_ROOT)
		var converted := st.world_time
		_require(floori(converted/1200.)==sample[1] and (fmod(converted,1200.)>=600.)==sample[2] and st.last_night==old.last_night,"v12 clock "+str(sample[0]))
		st.cache_day = 0
		st.shell_day = 1
		st.moonfin_day = 2
		_require(st.commit(),"upgrade isolated clock")
		var again := State.new()
		again.load_slot(2,TEST_ROOT)
		_require(again.schema_version==State.SCHEMA_VERSION and is_equal_approx(again.world_time,converted) and again.last_night==old.last_night and again.shell_day==1 and again.cache_day==0 and again.moonfin_day==2,"no second conversion or daily reset")
		State.delete_slot(2,TEST_ROOT)


func _test_multi_slot_live_pose_and_boat() -> void:
	# Initialize Slot 1 with custom camp level, points, survival stats, land pose, and custom boat harbor pose.
	_require(game.new_game_in_slot(1), "create fresh Slot 1")
	game.data.key = State.Key.USED
	game.state.crab_won = true
	game.data.pole = true
	game.data.rod = true
	game.data.sidearm = true
	game.data.points = 42
	game.lodge.show()
	game.lodge.collision_layer = 1
	game.bag.slots.assign([Items.Id.ROD, Items.Id.FIELD_KNIFE, Items.Id.PISTOL, Items.Id.CRAB])
	game.bag.sync(false)
	# §07 regen must not move the snapshot before the save; hold the post-injury delay.
	game.life.hurt_clock = 0.0
	game.life.health = 73.0
	game.life.hunger = 68.0
	var boat: Canoe = game.skiff.boat
	boat.set_hull_state(70.0, false)
	var custom_boat_pos := Vector3(27.5, 0.16, 26.0)
	boat.set_saved_pose(custom_boat_pos, 1.2)
	game.body.position = game.PIER
	game.body.velocity = Vector3.ZERO
	game.cam.rotation = Vector3(0.0, 0.85, 0.0)
	await _frames(4)
	_require(game.save_now(1), "manual save to Slot 1 succeeds")
	_require(Store.load_active_slot(TEST_INDEX) == 1, "active slot index tracks Slot 1")
	var s1 := State.slot_summary(1, TEST_ROOT)
	_require(s1.occupied and s1.camp_level == 1 and s1.points == 42 and s1.boat, "Slot 1 summary reflects saved progression")

	# Create fresh Slot 2 -> world hot-reloads cleanly to level 0, 0 pts, HOME, default MOOR boat.
	_require(game.new_game_in_slot(2), "create fresh Slot 2")
	await _frames(6)
	_require(game.state.slot_index == 2 and game.state.level() == 0 and game.data.points == 0 and game.data.boat and not game.state.crab_won, "Slot 2 hot-reloads clean level-0 state")
	_require(not game.lodge.visible and is_equal_approx(game.life.health, 100.0) and absf(game.life.hunger - 55.0) < 0.5, "Slot 2 restores default survival stats and hides cabin")
	_require(game.body.position.distance_to(game.HOME) < 0.6 and boat.global_position.distance_to(game.skiff.MOOR) < 0.8, "Slot 2 resets player to HOME and boat to MOOR")

	# Switch back to Slot 1 -> hot-reloads cabin, inventory, health/hunger, Pier position, and parked boat pose + hull!
	_require(game.load_save_slot(1), "hot-reload back into Slot 1")
	await _frames(6)
	_require(game.state.level() == 1 and game.lodge.visible and game.data.points == 42 and game.data.boat, "Slot 1 restores camp level, cabin and ledger")
	_require(is_equal_approx(game.life.health, 73.0) and absf(game.life.hunger - 68.0) < 0.5, "Slot 1 restores saved health and hunger")
	_require(game.body.position.distance_to(game.PIER) < 0.35, "Slot 1 restores saved dry-land player position")
	_require(boat.global_position.distance_to(custom_boat_pos) < 0.6 and is_equal_approx(boat.hull, 70.0), "Slot 1 restores saved boat position and 70 hull")
	_require(game.bag.slots.has(Items.Id.PISTOL) and game.bag.slots.has(Items.Id.CRAB), "Slot 1 restores saved hotbar inventory")

	# On-boat deck save into Slot 3 -> reload directly onto intact boat deck!
	var sea_pos := Vector3(21.0, 0.16, 40.0)
	boat.set_saved_pose(sea_pos, 2.1)
	game.skiff.board_onto_deck(boat.boarding.global_position)
	await _frames(4)
	_require(game.skiff.mode == game.skiff.Mode.DECK, "player aboard deck before saving Slot 3")
	_require(game.save_now(3), "save on-boat state to Slot 3")
	_require(game.load_save_slot(2), "switch away to Slot 2")
	await _frames(4)
	_require(game.skiff.mode == game.skiff.Mode.SHORE, "Slot 2 is ashore")
	_require(game.load_save_slot(3), "reload Slot 3 directly onto boat deck")
	await _frames(6)
	_require(game.skiff.mode == game.skiff.Mode.DECK and boat.global_position.distance_to(sea_pos) < 0.6, "Slot 3 reloads player standing on saved boat deck")


func _test_combat_underwater_and_op_guards() -> void:
	# Combat guard: manual save refused during Boss fight, safe pose stays preserved.
	var safe_pos: Vector3 = game.state.player_pos
	game._begin(2)
	await _frames(4)
	_require(game.duel.kind == 2 and not game.can_save_live_pose(), "boss fight disables live pose save")
	_require(not game.save_now(), "manual save blocked during Boss fight")
	game.capture_live_state()
	_require(game.state.player_pos.is_equal_approx(safe_pos), "combat capture preserves last safe pose")
	game._finish()
	await _frames(4)

	# Underwater guard: swimming in water must NOT overwrite safe land pose.
	_require(game.load_save_slot(1), "reload Slot 1 for underwater guard check")
	await _frames(4)
	var land_pos: Vector3 = game.state.player_pos
	game.body.position = Vector3(24.0, -0.65, 25.0)
	game.body.velocity = Vector3.ZERO
	await _frames(3)
	game.capture_live_state()
	_require(game.state.player_pos.is_equal_approx(land_pos), "underwater capture does not overwrite safe dry-land pose")

	# OP isolation: OP refuses saving over formal slots, loading a slot exits OP cleanly.
	var s1_before := FileAccess.get_sha256(Store.slot_path(1, TEST_ROOT))
	game.op.enable()
	game.data.points = 9999
	_require(not game.save_now(1), "OP mode blocks overwriting formal Slot 1")
	_require(FileAccess.get_sha256(Store.slot_path(1, TEST_ROOT)) == s1_before, "Slot 1 disk bytes untouched during OP")
	var index_before := FileAccess.get_sha256(TEST_INDEX)
	game.save_slot_focus = 1
	game.menu("slot_detail")
	_require(game.choices.all(func(row): return row[2] in ["slot_load", "saves"]), "OP only exposes load and back in occupied slot")
	_require(not game.delete_save_slot(1) and not game.new_game_in_slot(2), "OP blocks delete and reset even when called directly")
	_require(game.op.active and game.state.path.is_empty() and FileAccess.get_sha256(TEST_INDEX) == index_before and FileAccess.get_sha256(Store.slot_path(1, TEST_ROOT)) == s1_before, "OP slot operations leave index and formal save intact")
	_require(game.load_save_slot(1), "loading formal Slot 1 exits OP cleanly")
	_require(not game.op.active and game.data.points == 42, "exited OP and restored real Slot 1 points")


func _test_protected_targets() -> void:
	var target := Store.slot_path(3, TEST_ROOT)
	var source: String = game.state.path
	var index_hash := FileAccess.get_sha256(TEST_INDEX)
	var rev: int = game.state.revision
	for raw in ["{unreadable", JSON.stringify({"schema_version": State.SCHEMA_VERSION + 1})]:
		var f := FileAccess.open(target, FileAccess.WRITE)
		f.store_string(raw)
		f.close()
		var digest := FileAccess.get_sha256(target)
		_require(not game.save_now(3) and FileAccess.get_sha256(target) == digest, "save-as rechecks protected target at write time")
		_require(game.state.path == source and game.state.revision == rev and FileAccess.get_sha256(TEST_INDEX) == index_hash, "rejected transfer preserves active binding and index")
	_require(not game.load_save_slot(3) and game.state.write_locked and not game.save_now(3), "explicit slot number cannot bypass current read-only lock")
	_require(game.load_save_slot(1), "original slot remains playable")
	State.delete_slot(3, TEST_ROOT)
	var previous: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(source))
	previous.schema_version = 6
	previous.erase("elites") # This field did not exist in v6.
	previous.inventory.erase("meal_needs")
	previous.cooking.erase("batch_need")
	Store.atomic_write_json(target, previous)
	_require(game.load_save_slot(3) and game.data.points == 42 and game.save_now(), "v6 snapshot reopens and upgrades without progress loss")
	var upgraded := State.slot_summary(3, TEST_ROOT)
	_require(upgraded.schema_version == State.SCHEMA_VERSION and upgraded.points == 42, "next commit persists current schema")


func _test_pause_menu_slot_ui_and_delete() -> void:
	# Navigate Pause (Esc) -> Save Management -> Slot 3 Detail -> Delete -> 2-step Confirm!
	await _key(KEY_ESCAPE)
	await _frames(3)
	_require(game.page == "pause" and game.choices.size() == 7 and game.choices[6][2]=="reduce_flashes" and game.choices[1][2]=="save_now" and game.choices[2][2]=="saves" and game.choices[5][2]=="food_motion", "Esc opens pause menu with save and motion controls")
	# Row 1 = 立即保存
	await _pick(1)
	await _frames(3)
	_require(game.page == "pause" and not game.state.io_issue, "pause menu immediate save works")
	# Row 2 = 存档管理（3 槽位）
	await _pick(2)
	await _frames(3)
	_require(game.page == "saves" and game.choices.size() == 4, "saves menu lists 3 slots plus back")
	# Pick Slot 3 (row 2)
	await _pick(2)
	await _frames(3)
	_require(game.page == "slot_detail" and game.save_slot_focus == 3, "slot detail opens for Slot 3")
	# Choose 删除此存档 (row 3: load, overwrite, reset, delete, back)
	await _pick(3)
	await _frames(3)
	_require(game.page == "slot_confirm" and game.index == 0, "delete confirmation defaults safely to Cancel")
	# Confirm delete (row 1)
	await _pick(1)
	await _frames(4)
	_require(game.page == "saves" and not State.slot_summary(3, TEST_ROOT).occupied, "confirmed delete removes Slot 3 files")
	# Esc steps back cleanly: saves -> pause -> closed.
	await _key(KEY_ESCAPE)
	await _frames(2)
	_require(game.page == "pause", "Esc steps back from saves to pause")
	await _key(KEY_ESCAPE)
	await _frames(2)
	_require(game.page == "", "Esc closes pause menu")
