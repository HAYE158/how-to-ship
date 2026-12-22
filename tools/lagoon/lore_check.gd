extends SceneTree
## Work Order 09 B/C verification: 6 Direction A fragments + 2 preserved legacy logbook pages,
## 4 silent visual props, low-tide plate, shootable hanging envelope, NPC cross-reactions,
## sea-chart red-ink marks, and SCHEMA_VERSION 8 -> 10 migration without duplicate rewards.
const State := preload("res://assets/岛屿/lagoon_island/island_state.gd")
const Lore := preload("res://assets/岛屿/lagoon_island/island_lore.gd")
const ChartMeta := preload("res://assets/岛屿/lagoon_island/island_chart_meta.gd")
const Items := preload("res://scripts/prototype/shore_items.gd")
const OUT_DIR := "res://.checks/lagoon/"
const TMP_SAVE := "user://lore_check_v12.json"
var world: Node3D
var game
var ok := true


func _initialize() -> void:
	_run.call_deferred()


func _require(cond: bool, msg: String) -> void:
	print("LORE ", msg, " ", "PASS" if cond else "REJECT")
	if not cond:
		ok = false


func _frames(count := 4) -> void:
	for _i in count:
		await physics_frame
		await process_frame


func _shot(fname: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await _frames(6)
	var img := root.get_texture().get_image()
	if img != null:
		img.convert(Image.FORMAT_RGB8)
		img.save_jpg(OUT_DIR + fname, 0.92)


func _cleanup_tmp() -> void:
	for suffix in ["", ".previous", ".pending"]:
		if FileAccess.file_exists(TMP_SAVE + suffix):
			DirAccess.remove_absolute(TMP_SAVE + suffix)


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	_cleanup_tmp()
	var packed: PackedScene = load("res://assets/岛屿/lagoon_island/main.tscn")
	world = packed.instantiate()
	world.set_meta("demo_check", true)
	world.set_meta("forage_check", true)
	root.add_child(world)
	game = world.campaign
	game.state.path = TMP_SAVE
	game.test = true
	await _frames(8)

	_require(State.SCHEMA_VERSION == 12, "save schema bumped to v12")
	_require(game.lore.items.size() == 6 and game.lore.decor_nodes.size() == 4, "6 fragments and 4 silent props built")
	_require(game.lore.discovered_chart_marks().is_empty(), "undiscovered fragments show zero chart marks")

	# Check physical grounding, chart UV bounds, and non-overlap with BadgerArena center.
	var grounded_ok := true
	var uv_ok := true
	var arena_ok := true
	var space := world.get_world_3d().direct_space_state
	var arena_center := Vector3(-30.4, 23.48, -30.4)
	for def in Lore.ENTRIES:
		var id := str(def.id)
		var entry: Dictionary = game.lore.items[id]
		var hp: Vector3 = entry.holder.global_position
		var q := PhysicsRayQueryParameters3D.create(hp + Vector3.UP * 2.0, hp - Vector3.UP * 1.2)
		q.collision_mask = 1
		var hit := space.intersect_ray(q)
		if hit.is_empty() or absf(float(hit.position.y) - hp.y) > 0.35:
			grounded_ok = false
			print("GROUND MISS ", id, " holder=", hp, " hit=", hit.get("position", "none"))
		var uv := ChartMeta.world_to_uv(hp)
		if uv.x < 0.04 or uv.x > 0.96 or uv.y < 0.04 or uv.y > 0.96:
			uv_ok = false
			print("UV MISS ", id, " uv=", uv)
		if Vector2(hp.x - arena_center.x, hp.z - arena_center.z).length() < 6.0 and absf(hp.y - arena_center.y) < 3.0:
			arena_ok = false
			print("ARENA OVERLAP ", id, " hp=", hp)
	_require(grounded_ok, "all 6 lore anchors snap cleanly to solid ground")
	_require(uv_ok, "all 6 lore anchors sit cleanly inside chart UV bounds")
	_require(arena_ok, "all lore anchors stay outside BadgerArena combat center")

	# C3 sketch board stays hidden at camp level 0 and appears once cabin lands.
	_require(not game.lore.decor_nodes["C3_SketchBoard"].visible, "C3 sketch board hidden before cabin lands")

	# High-tide check on arch_anchor (tide starts around 1.04).
	game.map.trails.time = 0.0
	game.map.trails._update_tide()
	game.lore.tick(0.016)
	var arch_entry: Dictionary = game.lore.items["arch_anchor"]
	_require(not bool(arch_entry.available) and not game.lore.collect("arch_anchor"), "arch_anchor blocked at high tide")

	# Collect 3 main-path fragments and verify single-payout protection.
	var pts_before: int = game.data.points
	_require(game.lore.collect("camp_bill"), "camp_bill collects cleanly")
	_require(game.lore.collect("pier_marks"), "pier_marks collects cleanly")
	_require(game.lore.collect("badger_board"), "badger_board collects cleanly")
	_require(game.data.points == pts_before + 7, "main-path fragments award exact +2+2+3=7 points")
	_require(game.lore.collect("camp_bill") and game.map.voyage.book.visible, "re-reading fixed landmark opens logbook")
	_require(game.data.points == pts_before + 7, "re-reading landmark awards zero duplicate points")
	game.map.voyage.book.hide()

	# Cave note hints at cave claw egg without breaking cave checks.
	_require(game.lore.collect("cave_note") and game.lore.items["cave_note"].holder.visible == false, "cave_note collects and hides loose oilcloth")

	# Low tide unlocks arch_anchor and triggers Rabbit Coach's contextual silence line.
	game.map.trails.time = game.map.trails.TIDE_SECONDS * 0.5
	game.map.trails._update_tide()
	game.lore.tick(0.016)
	_require(bool(arch_entry.available) and arch_entry.holder.visible, "arch_anchor exposed at low tide")
	_require(game.lore.collect("arch_anchor") and game.speech.begins_with("……少翻沙里的废铁"), "arch_anchor triggers Rabbit Coach pause line")

	# Hanging canopy_letter can be knocked down with pistol ray, lands cleanly, and unlocks Bear Blacksmith's 3rd line.
	var l_entry: Dictionary = game.lore.items["canopy_letter"]
	var l_node: Node3D = l_entry.node
	var start_y := l_node.position.y
	game.data.sidearm = true
	game.body.position = Vector3(30.5, l_entry.ground_y, -23.0)
	var eye: Vector3 = game.body.position + Vector3.UP * 1.62
	var dir: Vector3 = (l_node.global_position - eye).normalized()
	var shot_hit: Vector3 = game.lore.try_shoot(eye, dir, 35.0)
	_require(shot_hit.is_finite(), "canopy_letter can be shot down from hanging cord")
	for _i in 60:
		game.lore.tick(0.016)
	_require(l_node.position.y < start_y - 1.5 and l_node.position.y <= 0.20, "shot envelope lands safely on ground")
	_require(game.lore.collect("canopy_letter") and game.data.points == pts_before + 12, "canopy_letter awards +5 once (total +12)")
	game.menu("smith")
	_require(game.subtitle.contains("外海可不像考场"), "canopy_letter unlocks Bear Blacksmith 3rd line")
	game._close()

	# Preserved legacy pages sync into state.lore and book cycles all 8 pages smoothly.
	game.map.voyage.book.unlock(0)
	game.map.voyage.book.unlock(1)
	_require(game.map.voyage.book.owned_count() == 8 and game.state.lore.size() == 8, "all 8 pages (2 legacy + 6 Driving School) tracked")
	_require(game.lore.discovered_chart_marks().size() == 6, "all 6 chart red-ink marks appear once discovered")

	# Show C3 sketch board at camp level 1.
	game.data.key = State.Key.USED
	game.lore.tick(0.016)
	_require(game.lore.decor_nodes["C3_SketchBoard"].visible, "C3 sketch board appears at camp level 1")

	# Render visual check screenshots for logbook (page 6: №01 hull tag) and chart (all 6 red rings).
	game.map.voyage.book.open_page(6)
	await _shot("demo_lore_logbook.jpg")
	game.map.voyage.book.flip(1)
	_require(game.map.voyage.book.page == 7, "logbook flip advances to page 7")
	game.map.voyage.book.flip(-1)
	_require(game.map.voyage.book.page == 6, "logbook reverse flip returns to page 6")
	game.map.voyage.book.hide()

	game.travel(0)
	game.cam.look_at(Vector3(-28.0, 8.0, -14.0))
	game.menu("map")
	await _shot("demo_lore_map.jpg")
	game._close()

	# Cold reload check + synthetic v8 migration check (zero duplicate rewards).
	var reloaded := State.new()
	reloaded.load_save(TMP_SAVE, "")
	_require(not reloaded.write_locked and reloaded.schema_version == State.SCHEMA_VERSION and reloaded.lore.size() == 8 and reloaded.data.points == pts_before + 12, "v12 reload preserves lore and exact points")

	var v8_payload := {
		"schema_version": 8,
		"pole": true, "points": 14, "earned": 14, "melee": 0, "lure": false, "retry": false,
		"key": 3, "sidearm": false, "rod": false, "board": false, "boat": false, "pass": false,
		"sea": 0, "land": 0, "creel": 0, "game": 0, "caught": 1, "rabbits": 0, "gift": false,
		"deaths": 0, "receipt": false, "charm": false, "dash": true, "seconds": 5,
	}
	State.Store.atomic_write_json(TMP_SAVE, v8_payload)
	var migrated := State.new()
	migrated.load_save(TMP_SAVE, "")
	_require(not migrated.write_locked and migrated.schema_version == 8 and migrated.lore.is_empty() and migrated.data.points == 14, "synthetic v8 save loads cleanly with empty lore")
	migrated.add_lore("camp_bill")
	migrated.commit()
	var after_mig := State.new()
	after_mig.load_save(TMP_SAVE, "")
	_require(after_mig.schema_version == State.SCHEMA_VERSION and after_mig.lore == ["camp_bill"], "migrated v8 upgrades to v12 with lore persisted")

	_test_split_v9(v8_payload)
	_cleanup_tmp()
	world.queue_free()
	await _frames(4)
	print("LORE-CHECK ", "PASS" if ok else "REJECT")
	quit(0 if ok else 1)


# Work orders 08 and 09 both shipped v9 snapshots with different optional fields.
func _test_split_v9(base: Dictionary) -> void:
	var fruit := Items.Id.ROAST_BERRY
	var inv := {"slots":[fruit,0,0,0],"bait":[0,0,0,0,0,0],"counts":[0,0,0,0,0,0],
		"active":-1,"heat":{"0":4},"dropped":[[fruit,4.,1.,9.,{},0,3]]}
	var grill := {"staged_items":[fruit],"staged_heat":[3]}
	var effect := {"beat":.5,"remaining":3.25,"nausea":2.}
	for from_camp in [true,false]:
		var old := base.duplicate(true)
		old.schema_version = 9
		var side := "camp" if from_camp else "logbook"
		if from_camp:
			old.inventory = inv
			old.cooking = grill
			old.food_effects = effect
		else:
			old.lore = ["camp_bill","voyage_1"]
		_cleanup_tmp()
		State.Store.atomic_write_json(TMP_SAVE,old)
		var loaded := State.new()
		loaded.load_save(TMP_SAVE,"")
		_require(not loaded.write_locked and not loaded.using_backup and loaded.schema_version==9,"read v9 "+side)
		if from_camp:
			_require(loaded.lore.is_empty() and loaded.inventory.heat["0"]==4 and loaded.food_effects.nausea==2.,"camp v9 keeps food")
			loaded.add_lore("camp_bill")
			loaded.add_lore("voyage_1")
		else:
			_require(loaded.food_effects.is_empty() and loaded.lore.size()==2,"logbook v9 defaults to no poison")
			loaded.inventory = inv
			loaded.cooking = grill
			loaded.food_effects = effect
		_require(loaded.commit(),"upgrade v9 "+side)
		var reopened := State.new()
		reopened.load_save(TMP_SAVE,"")
		_require(not reopened.using_backup and reopened.schema_version==State.SCHEMA_VERSION and reopened.lore==["camp_bill","voyage_1"]
			and not reopened.add_lore("camp_bill") and reopened.data.points==14,"preserve pages and points "+side)
		_require(reopened.inventory.heat["0"]==4 and reopened.inventory.dropped[0][6]==3 and reopened.cooking.staged_heat[0]==3
			and reopened.food_effects.remaining==3.25 and reopened.food_effects.nausea==2.,"preserve heat and effects "+side)
