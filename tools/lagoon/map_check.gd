extends SceneTree
## Verifies Work Order 07 §05: hand-drawn orthographic island chart, live heading arrow & FOV cone,
## and MAP_TELEPORT master switch gating all player-initiated teleport routes while preserving system travel.
const Features := preload("res://assets/岛屿/lagoon_island/island_features.gd")
const ChartMeta := preload("res://assets/岛屿/lagoon_island/island_chart_meta.gd")
const OUT_DIR := "res://.checks/lagoon/"
var world: Node3D
var game
var ok := true


func _initialize() -> void:
	_run.call_deferred()


func _require(cond: bool, msg: String) -> void:
	print("ISLAND ", msg, " ", "PASS" if cond else "REJECT")
	if not cond:
		ok = false


func _frames(count := 4) -> void:
	for _i in count:
		await physics_frame
		await process_frame


func _key(code: Key) -> void:
	for down in [true, false]:
		var ev := InputEventKey.new()
		ev.physical_keycode = code
		ev.keycode = code
		ev.pressed = down
		Input.parse_input_event(ev)
		await _frames(2)


func _pad(button: JoyButton) -> void:
	for down in [true, false]:
		var ev := InputEventJoypadButton.new()
		ev.button_index = button
		ev.pressed = down
		root.push_input(ev, true)
		await _frames(2)


func _click(pos: Vector2) -> void:
	for down in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.position = pos
		ev.global_position = pos
		ev.pressed = down
		root.push_input(ev, true)
		await _frames(2)


func _save_shot(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await _frames(6)
	var img := root.get_texture().get_image()
	if img != null:
		img.convert(Image.FORMAT_RGB8)
		img.save_jpg(OUT_DIR + name, 0.92)


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	var packed: PackedScene = load("res://assets/岛屿/lagoon_island/main.tscn")
	world = packed.instantiate()
	world.set_meta("demo_check", true)
	world.set_meta("forage_check", true)
	root.add_child(world)
	game = world.campaign
	game.state.path = ""
	game.test = true
	await _frames(8)

	if OS.get_cmdline_user_args().has("--verify-720p"):
		_require(root.size == Vector2i(1280, 720) and DisplayServer.get_name() != "headless", "real 1280x720 chart window")
	_require(not Features.map_teleport_allowed(false), "release build denies player teleport")
	_require(Features.map_teleport_allowed(true) == Features.MAP_TELEPORT, "debug build honors the master switch")
	_require(game.teleport_enabled() == Features.map_teleport_allowed(OS.is_debug_build()), "normal gameplay follows the build policy")
	game.map_teleport_override = 1
	var tex: Texture2D = load(ChartMeta.TEXTURE_PATH)
	_require(tex != null and tex.get_width() == 1024 and tex.get_height() == 1024, "hand-drawn chart texture loads at 1024x1024")

	# Every authored landmark must land cleanly inside the orthographic chart frame.
	var all_inside := true
	for i in game.TRIPS.size():
		var uv := ChartMeta.world_to_uv(game.POSES[i][0])
		if uv.x < 0.04 or uv.x > 0.96 or uv.y < 0.04 or uv.y > 0.96:
			all_inside = false
			print("OUTSIDE LANDMARK ", game.TRIPS[i], " uv=", uv)
	_require(all_inside, "all %d landmarks project cleanly inside chart bounds" % game.TRIPS.size())

	# Round-trip UV <-> world XZ conversion check.
	var sample_pos: Vector3 = game.POSES[3][0]
	var rt := ChartMeta.uv_to_world_xz(ChartMeta.world_to_uv(sample_pos))
	_require(rt.distance_to(Vector2(sample_pos.x, sample_pos.z)) < 0.02, "chart world-to-UV inverse matches within 2 cm")

	# Open map with M and confirm chart layout & camera-driven heading arrow vectors.
	game.travel(0)
	game.cam.look_at(game.body.position + Vector3(0.0, 0.0, -20.0))
	await _frames(4)
	await _key(KEY_M)
	_require(game.page == "map" and game.choices.size() == game.TRIPS.size(), "M opens map with %d landmarks" % game.TRIPS.size())
	var mr: Rect2 = game.hud.map_rect()
	_require(mr.size.x >= 300.0 and is_equal_approx(mr.size.x, mr.size.y), "chart viewport is a visible square")
	_require(game.hud.get_viewport_rect().encloses(game.hud.panel_rect()), "map panel fits within viewport")

	# Heading arrow aligns with N (-Z), E (+X), S (+Z), W (-X).
	var dirs := [
		[Vector3(0, 0, -20), Vector2(0, -1)],
		[Vector3(20, 0, 0), Vector2(1, 0)],
		[Vector3(0, 0, 20), Vector2(0, 1)],
		[Vector3(-20, 0, 0), Vector2(-1, 0)],
	]
	var heading_ok := true
	for pair in dirs:
		game.cam.look_at(game.body.position + Vector3(0, 1.62, 0) + pair[0])
		await _frames(2)
		var h2: Vector2 = game.hud.player_heading_2d()
		if h2.dot(pair[1]) < 0.98:
			heading_ok = false
			print("HEADING MISMATCH want=", pair[1], " got=", h2)
	_require(heading_ok, "player heading arrow tracks camera yaw across 4 cardinals")

	# Screenshot 1: default test mode looking toward waterfall/lagoon across the bay.
	game.cam.look_at(Vector3(-28.0, 8.0, -14.0))
	game.index = 3
	await _save_shot("demo_map_open.jpg")

	# Test mode: clicking directly on Pier pin teleports player to Pier.
	var pier_pin: Vector2 = game.hud.map_world_to_screen(game.POSES[2][0])
	await _click(pier_pin)
	await _frames(4)
	var pin_ok: bool = game.body.position.distance_to(game.POSES[2][0]) < 0.25 and game.page == ""
	if not pin_ok:
		print("PIN DEBUG pin=", pier_pin, " pin_at=", game.hud.map_pin_at(pier_pin), " row_at=", game.hud.at(pier_pin), " page=", game.page, " pos=", game.body.position, " want=", game.POSES[2][0], " mid=", game.hud.mid, " size=", game.hud.size, " vp=", game.hud.get_viewport_rect())
	_require(pin_ok, "clicking map pin teleports when MAP_TELEPORT enabled")

	# Test mode: boat icon renders safely when unlocked; capture screenshot 2.
	game.data.boat = true
	game.cam.look_at(Vector3(-12.0, 2.0, 26.0))
	await _key(KEY_M)
	game.index = 7
	await _save_shot("demo_map_boat.jpg")
	await _key(KEY_M)

	# Demo lock mode: simulate MAP_TELEPORT = false without touching OP.
	game.map_teleport_override = 0
	_require(not game.teleport_enabled(), "demo lock disables teleport_enabled()")
	var anchor: Vector3 = game.body.position

	# Pause menu copy reflects view-only map mode.
	game.menu("pause")
	var map_row_sub := ""
	for entry in game.choices:
		if entry[2] == "map":
			map_row_sub = entry[1]
	_require(map_row_sub == "查看地形与方位", "pause menu copy switches to view-only when locked")
	await _key(KEY_ESCAPE)

	# M still opens the chart when teleport is locked.
	await _key(KEY_M)
	_require(game.page == "map", "M still opens chart when MAP_TELEPORT disabled")
	game.index = 5
	await _save_shot("demo_map_locked.jpg")

	# Map list confirm + pin click must NOT move player while locked.
	await _key(KEY_ENTER)
	await _frames(3)
	_require(game.body.position.distance_to(anchor) < 0.05, "map confirm does not teleport when locked")
	var summit_pin: Vector2 = game.hud.map_world_to_screen(game.POSES[3][0])
	await _click(summit_pin)
	await _frames(3)
	_require(game.body.position.distance_to(anchor) < 0.05, "map pin click does not teleport when locked")
	await _key(KEY_M)

	# Use the actual controller adapter through the pause menu and confirm a different destination.
	await _pad(JOY_BUTTON_START)
	await _pad(JOY_BUTTON_DPAD_DOWN)
	await _pad(JOY_BUTTON_DPAD_DOWN)
	await _pad(JOY_BUTTON_DPAD_DOWN)
	await _pad(JOY_BUTTON_A)
	_require(game.page == "map", "controller opens chart from pause menu")
	await _pad(JOY_BUTTON_DPAD_DOWN)
	await _pad(JOY_BUTTON_A)
	_require(game.page == "map" and game.index != 2 and game.body.position.distance_to(anchor) < 0.05, "controller confirm respects view-only chart")
	await _pad(JOY_BUTTON_B)

	# Active shortcuts H / X / F3 and lagoon landmark keys must all be blocked when locked.
	for code in [KEY_H, KEY_X, KEY_F3, KEY_U, KEY_Y, KEY_C, KEY_G, KEY_O, KEY_P, KEY_I, KEY_F1, KEY_F2, KEY_F4]:
		await _key(code)
		await _frames(1)
		_require(game.body.position.distance_to(anchor) < 0.05, "locked landmark shortcut %s" % OS.get_keycode_string(code))

	# System travel() still works for respawn/load/safety even when player teleport is locked.
	game.travel(0)
	await _frames(3)
	_require(game.body.position.distance_to(game.POSES[0][0]) < 0.25, "system travel() remains available when player teleport locked")

	# OP mode overrides the public Demo lock so testers can still jump around freely.
	game.op.enable()
	_require(game.teleport_enabled(), "OP mode overrides MAP_TELEPORT lock")
	_require(game._teleport(3) and game.body.position.distance_to(game.POSES[3][0]) < 0.25, "OP mode permits _teleport() while Demo lock set")

	print("MAP-CHECK ", "PASS" if ok else "REJECT")
	quit(0 if ok else 1)
