extends "res://tools/lagoon/island_check.gd"

func _check_access() -> void:
	var key: int = game.data.key
	var previous: Dictionary = game.camp.focus
	game.camp.focus = {"key":"smith"}
	game.data.key = game.State.Key.HELD
	game.camp.use()
	_require(game.page!="smith" and game.state.crab_won,"victory before upgrade retains eligibility")
	game.data.key = key
	for pair in [[game.data,"sidearm",false],[game.state,"crab_won",false],[game.duel,"kind",1],[game,"ride",true],[game.sidearm,"reloading",true]]:
		var old = pair[0].get(pair[1])
		pair[0].set(pair[1],pair[2])
		game.camp.use()
		_require(game.page!="smith","smith entry checks "+pair[1])
		game.menu("smith",2)
		game.choose()
		_require(game.sidearm.equipped()=="charm" and game.sidearm.mag==7,"smith rechecks "+pair[1]+" on apply")
		game._close()
		pair[0].set(pair[1],old)
	game.camp.use()
	_require(game.page=="smith","smith opens after victory and upgrade")
	game._close()
	game.camp.focus = previous

func _run() -> void:
	if DisplayServer.get_name()!="headless":
		root.size = Vector2i(1920,1080)
	await _boot()
	game.op.apply("op_boat")
	await _frames(6)
	await _slot(game.bag.slots.find(Items.Id.PISTOL))
	var sa = game.sidearm
	var points: int = game.data.points
	sa.mag = 7
	_check_access()
	game.tide_ready = 7.
	game.menu("smith",2)
	await _frames(6)
	_require(sa.equipped()=="charm" and game.state.path=="","preview preserves OP equipment and slot isolation")
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://.checks/smith_trigger.png")
		if game.hud.smith.pivot:
			var press := InputEventMouseButton.new()
			press.position = game.hud.smith._bench(game.hud.panel_rect()).get_center()
			press.button_index = MOUSE_BUTTON_LEFT
			press.pressed = true
			game.action(press)
			var motion := InputEventMouseMotion.new()
			motion.relative = Vector2(90,0)
			game.action(motion)
			press.pressed = false
			game.action(press)
			_require(game.hud.smith.pivot.rotation.y>1. and not game.hud.smith.dragging,"drag rotates only preview")
	await _key(KEY_E)
	_require(game.tide_ready>6.,"switch preserves cooldown")
	_require(sa.equipped()=="trigger" and is_equal_approx(sa.config.fire_rate,5.4) and is_equal_approx(sa.damage_scale,.88),"light trigger speed and direct damage")
	_require(sa.mag==7 and not game.data.charm,"single slot preserves remaining ammo")
	await _key(KEY_DOWN)
	_require(game.index==3 and sa.equipped()=="trigger","selection independent of fitting")
	var hud = game.hud
	var click := InputEventMouseButton.new()
	click.position = hud.smith._row(hud.panel_rect(),3).get_center()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	game.action(click)
	click.pressed = false
	game.action(click)
	await _key(KEY_ESCAPE)
	await _frames(6)
	_require(sa.equipped()=="extended" and sa.config.mag_size==18 and is_equal_approx(sa.config.reload_sec,1.6875) and sa.mag==7,"extended mag swaps without refill")
	_require(game.body._hand_item.get_node("Body").mesh==sa.Pistol.BODIES.extended and game.bag.pistol_icon()==sa.Pistol.ICONS.extended,"extended model and icon")
	await _key(KEY_Z)
	await _frames(115)
	_require(sa.mag==18,"manual reload fills extended mag")
	game.bag.sync(false)
	var state = game.state
	var path := "user://smith_check_%d.json"%Time.get_ticks_usec()
	_require(state._write_snapshot(path,0,false),"isolated snapshot")
	var copy = state.get_script().new()
	copy.load_save(path)
	_require(not copy.write_locked and copy.inventory.get("pistol_mod")=="extended" and copy.inventory.get("pistol_mag")==18,"18 rounds survive disk round trip")
	var record: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	record.charm = true
	var invalid := JSON.stringify(record)
	var file := FileAccess.open(path,FileAccess.WRITE)
	file.store_string(invalid)
	file.close()
	copy.load_save(path)
	_require(copy.write_locked and not copy.commit() and FileAccess.get_file_as_string(path)==invalid,"conflicting fittings lock the isolated save against writes")
	record.charm = false
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	record.inventory.pistol_mod = "trigger"
	_require(not state._validate_payload(record),"reject oversized magazine")
	record.inventory.pistol_mag = 12
	record.inventory.pistol_mod = "unknown"
	_require(not state._validate_payload(record),"reject unknown fitting")
	record.inventory.erase("pistol_mod")
	record.schema_version = 15
	_require(state._validate_payload(record),"legacy inventory accepted")
	game.menu("smith",3)
	game.choose()
	game._close()
	_require(sa.equipped()=="plain" and sa.mag==12 and game.data.points==points,"repeat selection removes mod and limits rounds for free")
	scene.queue_free()
	await _frames(6)
	print("SMITH-CHECK ", "FAIL" if bad else "PASS")
	quit(1 if bad else 0)

