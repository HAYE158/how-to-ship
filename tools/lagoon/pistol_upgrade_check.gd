extends "res://tools/lagoon/island_check.gd"
## Comprehensive verification of Pistol overhaul (P0 + P1 + P2 + Environmental Interaction):
## 1. Zero Boss bullet swallowing (rapid 0.23s clicks all deal damage)
## 2. Unified crosshair during Boss fights + OPEN punish ring
## 3. Camera recoil punch + spring return
## 4. RMB mild ADS zoom & spread tightening
## 5. 12-round mag, auto-reload, slot-switch reload cancel, smart R (Tide Charm vs Reload) + barrel glow
## 6. Weakpoint crit hits (Crab & Shark) & reduced crab damage outside OPEN
## 7. Environment interactions: shooting tree/palm/shrub fruits knocks them down into pickable physical drops,
##    shooting ground drops kicks them, shooting campfire sparks, shooting water splashes.


func _run() -> void:
	await _boot()
	await _test_ads_recoil_mag_reload_and_tide()
	await _test_environment_fruit_and_prop_shots()
	await _test_boss_cadence_and_crits()
	if is_instance_valid(scene):
		scene.queue_free()
		await _frames(6)
	print("PISTOL-UPGRADE-CHECK ", "FAIL" if bad else "PASS")
	quit(1 if bad else 0)


func _check_pistol_icon(slot: int, expected: Texture2D) -> void:
	_require(game.bag.pistol_icon() == expected, "hotbar uses the equipped pistol finish")
	game.bag.toggle()
	_require(game.bag.panel._quickbar._slots[slot].icon.texture == expected, "bag refreshes unchanged pistol slot")
	game.bag.toggle()


func _rmb(pressed: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_RIGHT
	ev.pressed = pressed
	Input.parse_input_event(ev)
	await process_frame


func _test_ads_recoil_mag_reload_and_tide() -> void:
	game.op.apply("op_boat")
	await _frames(6)
	var pistol_slot: int = game.bag.slots.find(Items.Id.PISTOL)
	_require(pistol_slot >= 0, "pistol ready in OP boat preset")
	await _slot(pistol_slot)
	await _frames(6)
	var sa = game.sidearm
	for model in [game.body._view_item, game.body._hand_item]:
		_require(model.get_node("Body").mesh == game.bag.Pistol.BODIES.charm and model.get_node("Slide").mesh == game.bag.Pistol.CRAB_SLIDE, "crab pistol on both equipped models")
		_require(model.get_node("MuzzleSocket").position.is_equal_approx(Vector3(0,.095,-.18)), "original muzzle socket retained")
	_check_pistol_icon(pistol_slot, game.bag.Pistol.ICONS.charm)
	game.menu("smith",1)
	game.choose()
	game._close()
	await _frames(4)
	_require(not game.data.charm and game.body._view_item.get_node("Body").mesh != game.bag.Pistol.BODIES.charm, "smith restores base pistol in place")
	_check_pistol_icon(pistol_slot, game.bag.Bar.ICONS[Items.Id.PISTOL])
	game.menu("smith",0)
	game.choose()
	game._close()
	await _frames(6)
	_require(game.data.charm and game.body._hand_item.get_node("Body").mesh == game.bag.Pistol.BODIES.charm, "smith reattaches crab bone on selected slot")
	_check_pistol_icon(pistol_slot, game.bag.Pistol.ICONS.charm)
	_require(sa.mag == 12 and sa.crosshair.visible, "pistol starts with 12 rounds and dynamic crosshair")

	# Right-click mild ADS: zooms FOV and tightens crosshair spread.
	await _aim(game.cam.position + Vector3(0.0, 2.0, 12.0))
	await _frames(10)
	var hip_fov: float = game.cam.fov
	var hip_spread: float = sa.crosshair.spread_px
	await _rmb(true)
	await _frames(20)
	_require(sa.ads_held and game.cam.fov < hip_fov - 2.5 and sa.crosshair.spread_px <= hip_spread, "RMB engages mild ADS zoom and tightens spread")
	await _rmb(false)
	await _frames(20)
	_require(not sa.ads_held and absf(game.cam.fov - 67.0) < 0.8, "releasing RMB restores hip FOV")

	game.tide_ready = 0.
	await _key(KEY_Z)
	await _frames(3)
	_require(game.tide_ready==0. and not sa.crosshair.tide_charged,"no detonation without live pins")
	var pitch_before: float = game.cam.rotation.x
	await _bite()
	await _frames(3)
	_require(sa.mag == 11 and game.cam.rotation.x > pitch_before + 0.002, "shot kicks camera pitch up, decrements mag")
	await _frames(26)
	_require(absf(game.cam.rotation.x - pitch_before) < 0.012, "camera recoil springs cleanly back to aim baseline")

	# Smart Z while tide_ready > 0 and mag < 12 -> triggers manual reload; switching slot cancels reload WITHOUT refilling!
	await _key(KEY_Z)
	await _frames(12)
	_require(sa.is_reloading() and sa.mag == 11, "Z starts manual reload without pins")
	await _slot(0)
	await _frames(4)
	_require(not sa.is_reloading() and sa.mag == 11, "switching slot mid-reload cancels reload without refilling mag")

	# Drain remaining 11 shots -> hitting 0 auto-reloads back to 12!
	await _slot(pistol_slot)
	await _frames(4)
	for i in 11:
		await _bite()
		await _frames(15)
	_require(sa.mag == 0 and sa.is_reloading(), "emptying 12-round mag triggers auto-reload")
	var shots_while_reloading := 0
	var listener := func(_k: StringName, _p: Dictionary):
		if _k == &"shot":
			shots_while_reloading += 1
	game.island_event.connect(listener)
	await _bite()
	await _frames(4)
	game.island_event.disconnect(listener)
	_require(shots_while_reloading == 0, "cannot fire while reloading")
	# The smith can unlock the charm while the last battle left the mag empty.
	game.tide_ready = 0.
	await _key(KEY_Z)
	_require(sa.mag==0 and sa.is_reloading() and game.tide_ready<=0.,
		"empty magazine takes priority over a ready tide charm")
	await _frames(100)
	_require(not sa.is_reloading() and sa.mag == 12, "auto-reload completes and restores 12 rounds")
	await _key(KEY_Z)
	_require(game.tide_ready==0., "full magazine with no pins leaves cooldown ready")


func _test_environment_fruit_and_prop_shots() -> void:
	game.op.apply("op_boat")
	await _frames(6)
	var pistol_slot: int = game.bag.slots.find(Items.Id.PISTOL)
	await _slot(pistol_slot)
	await _frames(4)

	# 1. Find a real hanging fruit on a tree/palm/shrub (prefer COCONUT or TREE_FRUIT on a tree!).
	var target_site = null
	var target_fruit: MeshInstance3D = null
	for preferred in [Items.Id.COCONUT, Items.Id.TREE_FRUIT, Items.Id.BERRY]:
		for site in game.life.sites:
			if site.available and site.item == preferred and not site.fruits.is_empty():
				target_site = site
				target_fruit = site.fruits[0]
				break
		if target_site != null:
			break
	_require(target_site != null and target_fruit != null, "found live fruit on island tree or shrub")

	var fruit_pos: Vector3 = target_fruit.global_position
	var stand_pos := Vector3(fruit_pos.x, 0.0, fruit_pos.z) + Vector3(0.0, 0.0, 4.2)
	stand_pos.y = maxf(0.2, game.floor_at(stand_pos))
	game.body.position = stand_pos
	game.body.velocity = Vector3.ZERO
	game.cam.position = stand_pos + Vector3.UP * 1.62
	await _frames(4)
	var fruits_before: int = target_site.fruits.size()
	var drops_before: int = game.bag.drops.size()
	var knocked_events: Array = []
	var fruit_cb := func(kind: StringName, payload: Dictionary):
		if kind == &"fruit_shot":
			knocked_events.append(payload)
	game.island_event.connect(fruit_cb)
	await _aim(fruit_pos)
	await _bite()
	await _frames(4)
	game.island_event.disconnect(fruit_cb)
	_require(target_site.fruits.size() == fruits_before - 1 and knocked_events.size() == 1, "shooting tree fruit removes it from branch and emits fruit_shot")
	_require(game.bag.drops.size() == drops_before + 1, "shot fruit spawns physical falling drop")
	var dropped: Dictionary = game.bag.drops.back()
	_require(dropped.item == target_site.item and dropped.air, "knocked fruit launches into air before landing")
	await _frames(65)
	_require(not dropped.air and is_instance_valid(dropped.node), "knocked fruit lands safely on ground")

	# 2. Shooting a grounded drop pops/nudges it forward!
	var drop_pos_before: Vector3 = dropped.node.global_position
	game.body.position = drop_pos_before + Vector3(0.0, 0.0, 2.8)
	game.body.position.y = maxf(0.2, game.floor_at(game.body.position))
	game.cam.position = game.body.position + Vector3.UP * 1.62
	await _frames(16)
	await _aim(drop_pos_before + Vector3.UP * 0.14)
	await _bite()
	await _frames(4)
	_require(dropped.air, "shooting ground item kicks it into the air")
	await _frames(55)
	_require(dropped.node.global_position.distance_to(drop_pos_before) > 0.25, "kicked ground item lands displaced")

	# 3. Pick up the knocked fruit cleanly into a free slot!
	game.bag.slots[3] = 0
	game.bag.sync(false)
	game.bag.pick(dropped)
	_require(game.bag.slots.has(target_site.item) and not game.bag.drops.has(dropped), "knocked fruit can be picked up once into inventory")

	# 4. Shooting campfire triggers contact spark!
	game.travel(0)
	await _slot(pistol_slot)
	await _frames(16)
	var fire_hits: Array = []
	var shot_cb := func(kind: StringName, payload: Dictionary):
		if kind == &"shot":
			fire_hits.append(payload)
	game.island_event.connect(shot_cb)
	await _aim(game.FIRE + Vector3.UP * 0.45)
	await _bite()
	await _frames(4)
	_require(not fire_hits.is_empty() and fire_hits.back().contact, "shooting campfire registers spark interaction")

	# 5. Shooting open water registers water splash while keeping contact == false.
	game.travel(2)
	await _slot(pistol_slot)
	await _frames(16)
	await _aim(Vector3(26.0, 0.08, 19.0))
	await _bite()
	await _frames(4)
	game.island_event.disconnect(shot_cb)
	_require(fire_hits.size() >= 2 and not fire_hits.back().contact and fire_hits.back().end.y < 0.3, "shooting open water splashes water surface with contact=false")


func _test_boss_cadence_and_crits() -> void:
	# Crab Boss: reduced damage outside OPEN, weakpoint crit & zero bullet swallowing in OPEN!
	game.op.apply("op_crab")
	await _frames(6)
	game.tides.call_seal(Vector3(28.5, 0.07, 15.3))
	for i in 720:
		if game.duel.kind == 1 and not game.tides.passage:
			break
		await physics_frame
	_require(game.duel.kind == 1, "crab boss ready for pistol cadence and crit check")
	var duel = game.duel
	var sa = game.sidearm
	var pistol_slot: int = game.bag.slots.find(Items.Id.PISTOL)
	await _slot(pistol_slot)

	# A tracking crab still takes a body hit, with the normal hit marker.
	duel._next(duel.Phase.TRACK, 2.0, "逼近")
	await _frames(4)
	_require(not sa.crosshair.boss_open_ring, "crosshair open ring hidden outside OPEN")
	var hp_track: float = duel.hp
	await _aim(duel.actor.position + Vector3.UP * 1.06)
	await _bite()
	await _frames(3)
	_require(is_equal_approx(hp_track-duel.hp,4.205) and sa.crosshair.hit_timer>0. and sa.crosshair.ricochet_timer<=0., "tracking crab takes reduced pistol damage with hit marker")

	# OPEN phase: unified crosshair shows open ring, weakpoint shot crits, rapid 0.24s shots never swallowed!
	duel._next(duel.Phase.OPEN, 3.0, "破绽")
	duel.reload = 0.0
	await _frames(14)
	_require(sa.crosshair.boss_open_ring, "unified crosshair displays OPEN punish ring")
	var weak_pt: Vector3 = duel.actor.to_global(Vector3(0.0, 1.56, -0.78))
	await _aim(weak_pt)
	var hp_before: float = duel.hp
	await _bite()
	await _frames(3)
	var crit_dmg: float = hp_before - duel.hp
	_require(duel.last_hit_crit and sa.crosshair.hit_headshot and is_equal_approx(crit_dmg,9.28), "crab OPEN weakpoint hit crits with golden crosshair")

	# Same opening and weak point, isolating the fitting from phase mitigation.
	sa.set_fitting("trigger")
	for i in 3:
		await _frames(12)
		await _aim(duel.actor.to_global(Vector3(0.0,1.56,-.78)))
		hp_before = duel.hp
		game._strike()
		_require(is_equal_approx(hp_before-duel.hp,9.28*.88) and duel.reload<sa.config.shot_interval_sec(),"light trigger weakpoint damage and hit interval")
	sa.set_fitting("plain")

	# The moving target can pass under the pier. Fire from the beach side
	# so this cadence check does not require shots to travel through planks.
	game.body.position = Vector3(40.5,1.75,1.5)
	game.body.velocity = Vector3.ZERO
	await _frames(12)
	# Rapid 3 shots spaced 15 physics frames (~0.25s, faster than old 0.34s lock!) -> ALL 3 must register!
	var rapid_hits := 0
	for i in 3:
		await _frames(15)
		var prev_hp: float = duel.hp
		var target: Vector3 = duel.actor.position + Vector3.UP * 1.06
		await _aim(target)
		_require(game.in_sight(target,36.,1.82),"clear body line before rapid shot")
		await _bite()
		await _frames(2)
		if duel.hp < prev_hp - 0.1:
			rapid_hits += 1
	_require(rapid_hits == 3, "rapid 0.25s pistol shots never swallowed during Boss fight")
	game._finish()
	await _frames(4)

	# Three-Headed Shark: hitting active head snout weakpoint triggers crit!
	game.op.apply("op_shark")
	await _frames(6)
	_require(game.duel.kind==2,"auto encounter before weakpoint test")
	duel = game.duel
	duel._next(duel.Phase.OPEN, 3.0, "破绽")
	duel.active_head = 1
	duel.reload = 0.0
	await _slot(game.bag.slots.find(Items.Id.PISTOL))
	await _frames(4)
	var shark_head := duel.actor.get_child(1) as Node3D
	var shark_weak: Vector3 = shark_head.to_global(Vector3(0.0, 1.42, -1.62))
	await _aim(shark_weak)
	var shark_hp_before: float = duel.hp
	await _bite()
	await _frames(3)
	var shark_crit_dmg: float = shark_hp_before - duel.hp
	_require(duel.last_hit_crit and shark_crit_dmg > 9.5, "shark weakpoint shot deals crit damage")
	game._finish()
	await _frames(4)
