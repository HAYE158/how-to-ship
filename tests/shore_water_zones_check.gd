extends SceneTree
## godot --headless --path . --script res://tests/shore_water_zones_check.gd

const Items := preload("res://scripts/prototype/shore_items.gd")
const Fishing := preload("res://scripts/prototype/fishing_phases.gd")
const Rules := preload("res://scripts/prototype/shore_fishing_rules.gd")
const ZoneArea := preload("res://assets/水/water_zone_area.gd")
const Zone := preload("res://assets/水/water_zone.gd")
const Item := Items.Id
const SHALLOW := Vector3(46, -0.85, 3)
const DEEP := Vector3(65, -0.85, 3)

var _coast: Node3D
var _player: Player
var _angler
var _failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var world := (load("res://assets/水/测试场地.tscn") as PackedScene).instantiate()
	_coast = world.get_node("Prototype")
	_player = world.get_node("Player")
	var temp_dir := OS.get_environment("TEMP")
	if temp_dir.is_empty():
		temp_dir = "user://"
	var profile_path := temp_dir.path_join("ship_water_zones_%d.cfg" % OS.get_process_id())
	_coast._game_id_path = profile_path
	root.add_child(world)
	current_scene = world
	await _frames(18)
	_coast._hud.game_id_submitted.emit("T25水区测试")
	DirAccess.remove_absolute(profile_path)
	_angler = _coast._anglers[1]

	var props = _coast._props
	var container := world.get_node("ShoreLayout/WaterZones") as Node3D
	var shallow := container.get_node("ShallowWater") as ZoneArea
	_check(not props.is_deep_zone_at(SHALLOW)
			and not props.is_deep_zone_at(Vector3(51.3, -0.85, 3))
			and props.is_deep_zone_at(Vector3(52.0, -0.85, 3)), "water changes depth across the 10 m coastal boundary")
	_check(props.is_deep_zone_at(DEEP) and props.is_deep_zone_at(Vector3(125, -0.85, 3)),
			"all water beyond the coastal band is deep")

	shallow.position.x -= 12.0
	props._water_zones.build(container, props._water_material)
	_check(props.is_deep_zone_at(SHALLOW), "moving the authored shallow area moves the boundary")
	shallow.position.x += 12.0
	var override := ZoneArea.new()
	override.definition = Zone.new()
	override.definition.depth_type = Zone.Depth.DEEP
	var outline := CollisionPolygon3D.new()
	outline.rotation.x = -PI * 0.5
	outline.polygon = PackedVector2Array([Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)])
	override.add_child(outline)
	override.position = SHALLOW
	container.add_child(override)
	container.move_child(override, 0)
	props._water_zones.build(container, props._water_material)
	_check(props.is_deep_zone_at(SHALLOW), "an authored deep override wins regardless of node order")
	override.free()
	props._water_zones.build(container, props._water_material)

	var shallow_time := await _swim_until_drowned(SHALLOW)
	var deep_time := await _swim_until_drowned(DEEP)
	_check(absf(shallow_time - 10.0) < 0.12 and absf(deep_time - 10.0 / 1.5) < 0.12
			and absf(shallow_time / deep_time - 1.5) < 0.035,
			"singleplayer drains full stamina in %.2f s shallow and %.2f s offshore"
			% [shallow_time, deep_time])

	_angler.items[0] = Item.ROD
	_angler.active = 0
	_angler.rod = 0
	_angler.bait.add(Item.RABBIT)
	_angler.bait.add(Item.RABBIT)
	_coast._publish()
	_player.place_on_foot(Vector3(34.5, 1.18, 0.4))
	await _cast(false)
	var canoe = _coast._canoe
	_player.place_on_foot(canoe.to_global(Vector3(0.2, 0.30, -0.9)))
	await _cast(true)
	print("T25 SINGLEPLAYER: ", "PASS" if _failures == 0 else "FAIL")
	quit(int(_failures != 0))


func _swim_until_drowned(point: Vector3) -> float:
	_player.place_on_foot(point)
	var frame_limit := Engine.get_physics_frames() + 66
	while _angler.water_stamina >= 10.0 and Engine.get_physics_frames() < frame_limit:
		await physics_frame
	var first_frame := Engine.get_physics_frames() - 1
	var end := first_frame + 700
	while not _angler.is_drowned() and Engine.get_physics_frames() < end:
		await physics_frame
	_check(_angler.is_drowned(), "swimmer drowns after using all stamina")
	var duration := float(Engine.get_physics_frames() - first_frame) / Engine.physics_ticks_per_second
	await _frames(128)
	_check(not _angler.is_drowned() and is_equal_approx(_angler.water_stamina, 10.0)
			and _player.global_position.distance_to(_coast._cabin_spawn.global_position) < 0.8,
			"existing cabin respawn restores full stamina")
	return duration


func _cast(expect_deep: bool) -> void:
	_player.camera_rig.rotation.y = -PI / 2.0
	_player.pitch_pivot.rotation.x = 0.0
	await _frames(14)
	_check(not _coast._props.is_deep_zone_at(_player.global_position), "player starts outside deep water")
	_coast._send_action(&"fish")
	if not await _wait_for_phase(Fishing.BITE):
		return
	var landing: Vector3 = _angler.trajectory["landing"]
	_check(_angler.trajectory["impact"] == Fishing.HIT_WATER
			and _coast._props.is_deep_zone_at(landing) == expect_deep
			and _angler.deep_fishing == expect_deep, "bobber landing at %s selects the expected fish pool" % landing)
	var pool := Rules.DEEP_POOL if expect_deep else Rules.SHALLOW_POOL
	var item: int = _angler.hooked_item
	_check(pool.has(item) and Items.fish_tier(item) > 0, "the bite rolls a fish from that zone")
	_coast._send_action(&"fish")
	if await _wait_for_phase(Fishing.IDLE):
		_check(_angler.items.count(item) == 0 and _coast._wildlife._catches.values().any(
				func(site): return site.item == item and site.hostile == expect_deep),
				"selected pool produces a live fish with the expected behavior")


func _wait_for_phase(phase: int) -> bool:
	var end := Time.get_ticks_msec() + 5800
	while _angler.fishing != phase and Time.get_ticks_msec() < end:
		await physics_frame
	var reached: bool = _angler.fishing == phase
	_check(reached, "fishing phase %d reached" % phase)
	return reached


func _frames(count: int) -> void:
	for index in range(count):
		await physics_frame


func _check(value: bool, label: String) -> void:
	print(("PASS: " if value else "FAIL: ") + label)
	_failures += int(not value)
