extends "res://tools/lagoon/island_check.gd"
## Work Order 07 Batch 2 verification (§02 钳将军与夺命三头鲨):
## 1. Crab Boss 3-stage water breach (dome swell -> staggered displaced plumes -> aftermath ripples) for natural & paid summon
## 2. Badger & Crab true collision/contact damage, body contact (OFF in OPEN), sidestep miss without Ctrl dodge, strict deduplication
## 3. Three-Headed Shark live orbit/stalk, boat hull bites (-25/-10/-30), opposite-deck safety, steered bite miss (0 dmg),
##    shallow-water shortened lunge & half damage, lethal bite sinking mid-fight + swim exit + pier resummon + retry
const Canoe := preload("res://scripts/vehicles/canoe.gd")


func _run() -> void:
	await _boot()
	await _test_crab_breach_natural_and_paid()
	await _test_land_boss_contact_and_agility()
	await _test_shark_rework_bites_shallow_and_sink()
	if is_instance_valid(scene):
		scene.queue_free()
		await _frames(6)
	print("BOSS-REWORK-CHECK ", "FAIL" if bad else "PASS")
	quit(1 if bad else 0)


func _advance_to_phase(target_phase: int, max_frames := 420) -> bool:
	for i in max_frames:
		if game.duel.kind < 0:
			return false
		if game.duel.phase == target_phase:
			return true
		await physics_frame
	return game.duel.kind >= 0 and game.duel.phase == target_phase


func _test_crab_breach_natural_and_paid() -> void:
	var tide = game.tides
	var place = game.map.trails
	await _go(4)
	place.time = 125.0
	# Wait until late WARNING where water dome swells before breach.
	var saw_warning_dome := false
	for i in 320:
		if tide.stage == tide.Stage.WARNING and tide.dome.visible and tide.scatter > 0.3 and tide.shake > 0.0:
			saw_warning_dome = true
			break
		await physics_frame
	_require(saw_warning_dome, "natural crab breach shows swelling water dome during pre-breach")

	# Wait into mid-SURGE and verify spouts are staggered (not synchronous uniform cones).
	for i in 120:
		if tide.stage == tide.Stage.SURGE and tide.age >= 0.32:
			break
		await physics_frame
	_require(tide.stage == tide.Stage.SURGE, "natural crab enters SURGE")
	var vis_heights: Array[float] = []
	var vis_radii: Array[float] = []
	for spout: Node3D in tide.spouts:
		if spout.visible:
			vis_heights.append(spout.position.y)
			vis_radii.append(Vector2(spout.position.x, spout.position.z).length())
	vis_heights.sort()
	vis_radii.sort()
	_require(
		vis_heights.size() >= 6 and (vis_heights.back() - vis_heights.front()) > 0.45 and vis_radii.front() > 1.1,
		"natural breach spouts are staggered and displaced outward around shell"
	)

	# Transition to ROAM must keep lingering aftermath ripples before fading out cleanly.
	for i in 90:
		if tide.stage == tide.Stage.ROAM:
			break
		await physics_frame
	_require(tide.stage == tide.Stage.ROAM and tide.aftermath > 0.8 and tide.plume.visible, "natural breach leaves aftermath ripples after SURGE")
	await _frames(95)
	_require(tide.aftermath <= 0.001 and not tide.plume.visible, "breach aftermath fades cleanly")

	# Paid Tide Seal summon via OP preset 2.
	game.op.apply("op_crab")
	await _frames(8)
	var called: bool = tide.call_seal(Vector3(28.5, 0.07, 15.3))
	_require(called and tide.stage == tide.Stage.SURGE, "paid tide seal triggers SURGE")
	await _frames(24)
	var paid_heights: Array[float] = []
	for spout: Node3D in tide.spouts:
		if spout.visible:
			paid_heights.append(spout.position.y)
	paid_heights.sort()
	_require(paid_heights.size() >= 5 and (paid_heights.back() - paid_heights.front()) > 0.35, "paid breach uses staggered water plumes")
	for i in 90:
		if tide.stage == tide.Stage.FIGHT:
			break
		await physics_frame
	_require(tide.stage == tide.Stage.FIGHT and game.duel.kind == 1 and tide.aftermath > 0.6, "paid breach hands off to Crab fight with lingering ripples")
	game._finish()
	await _frames(4)


func _test_land_boss_contact_and_agility() -> void:
	# --- Badger (kind == 0) ---
	game.op.apply("op_cabin")
	await _frames(6)
	game.data.key = game.State.Key.NONE
	game.travel(3)
	await _frames(8)
	_require(game.duel.kind == 0, "badger encounter active for contact check")
	var duel = game.duel
	_require(await _advance_to_phase(duel.Phase.TRACK, 160), "badger reaches TRACK")

	# Right-click must NOT trigger dash/dodge; Ctrl still triggers dodge.
	duel.cooldown = 0.0
	duel.grace = 0.0
	game.recharge = 0.0
	game.burst = 0.0
	var rclick := InputEventMouseButton.new()
	rclick.button_index = MOUSE_BUTTON_RIGHT
	rclick.pressed = true
	Input.parse_input_event(rclick)
	await _frames(2)
	rclick.pressed = false
	Input.parse_input_event(rclick)
	await _frames(2)
	_require(game.burst <= 0.0 and duel.grace <= 0.0 and game.recharge <= 0.0, "right click does not trigger dash or dodge")
	await _key(KEY_CTRL)
	await _frames(2)
	_require(game.burst > 0.0 and duel.grace > 0.0, "Ctrl still triggers dash and dodge")
	duel.grace = 0.0
	duel.cooldown = 0.0
	game.burst = 0.0
	game.recharge = 0.0

	# Body contact in TRACK deals one light hit (10) and respects cooldown.
	game.life.health = 100.0
	duel.body_contact_cd = 0.0
	duel.grace = 0.0
	game.body.position = duel.actor.position + Vector3(0.45, 0.0, 0.0)
	await _frames(22)
	_require(is_equal_approx(game.life.health, 90.0) and duel.body_contact_cd > 0.4, "badger body contact hits once (10) with cooldown")

	# Body contact MUST be disabled during OPEN.
	duel._next(duel.Phase.OPEN, 1.8, "破绽")
	duel.body_contact_cd = 0.0
	game.life.health = 100.0
	game.body.position = duel.actor.position + Vector3(0.35, 0.0, 0.0)
	await _frames(24)
	_require(is_equal_approx(game.life.health, 100.0), "badger body contact is disabled during OPEN")

	# True strike contact: standing in trajectory hits EXACTLY ONCE (25, never double-hit).
	game.life.health = 100.0
	duel.body_contact_cd = 0.0
	duel.spin = false
	duel.actor.position = duel.MOUNTAIN
	game.body.position = duel.MOUNTAIN + Vector3(0.0, 0.0, 2.8)
	duel.lock = game.body.position
	duel.start = duel.actor.position
	duel._next(duel.Phase.TELL, 0.25, "扑咬")
	_require(await _advance_to_phase(duel.Phase.OPEN, 120), "badger completes direct pounce strike")
	_require(is_equal_approx(game.life.health, 75.0), "badger direct pounce deals exact 25 once (no double-hit)")

	# Sidestep miss WITHOUT Ctrl dodge: stepping 3.4m out of locked trajectory takes 0 damage.
	game.life.health = 100.0
	duel.body_contact_cd = 0.0
	duel.grace = 0.0
	duel.spin = false
	duel.actor.position = duel.MOUNTAIN
	game.body.position = duel.MOUNTAIN + Vector3(0.0, 0.0, 2.8)
	duel.lock = game.body.position
	duel.start = duel.actor.position
	duel._next(duel.Phase.TELL, 0.40, "扑咬")
	# Wait until TELL passes 70% (trajectory committed), then sidestep without dodge.
	await _frames(18)
	game.body.position = duel.MOUNTAIN + Vector3(3.6, 0.0, 2.8)
	_require(await _advance_to_phase(duel.Phase.OPEN, 120), "badger completes sidestepped pounce")
	_require(is_equal_approx(game.life.health, 100.0), "sidestepping out of badger trajectory avoids damage without Ctrl")
	game._finish()
	await _frames(4)

	# --- Crab (kind == 1): side-reactive claw + direct hit once + sidestep miss ---
	game.op.apply("op_crab")
	await _frames(6)
	game.tides.call_seal(Vector3(28.5, 0.07, 15.3))
	for i in 90:
		if game.duel.kind == 1:
			break
		await physics_frame
	_require(game.duel.kind == 1, "crab fight ready for contact check")
	duel = game.duel
	_require(await _advance_to_phase(duel.Phase.TRACK, 160), "crab enters TRACK")
	# Place player on Crab's port side and verify Crab selects left claw swipe.
	var crab_pos: Vector3 = duel.actor.position
	var port_spot: Vector3 = duel.actor.to_global(Vector3(-2.4, 0.0, -3.2))
	port_spot.y = maxf(crab_pos.y, game.floor_at(port_spot))
	game.body.position = port_spot
	duel.clock = duel.span - 0.02
	_require(await _advance_to_phase(duel.Phase.TELL, 40), "crab transitions TRACK -> TELL")
	_require(duel.lead_claw == -1 and duel.text.contains("左钳"), "crab adapts claw choice to player flank side")

	# Direct Crab slam hit on flat beach: exact 28 damage once.
	var beach_crab: Vector3 = duel.BEACH
	beach_crab.y = maxf(0.0, game.floor_at(beach_crab))
	duel.actor.position = beach_crab
	duel.actor.rotation.y = 0.0
	game.life.health = 100.0
	duel.body_contact_cd = 0.0
	duel.grace = 0.0
	duel.lead_claw = 0
	var front_spot: Vector3 = beach_crab + Vector3(0.0, 0.0, -3.1)
	front_spot.y = maxf(0.0, game.floor_at(front_spot))
	game.body.position = front_spot
	duel.lock = front_spot
	duel.start = duel.actor.position
	duel._next(duel.Phase.TELL, 0.25, "双钳重砸")
	_require(await _advance_to_phase(duel.Phase.OPEN, 120), "crab finishes direct slam")
	_require(is_equal_approx(game.life.health, 72.0), "crab direct slam deals exact 28 once (no double-hit)")

	# Sidestep Crab slam without Ctrl dodge: 0 damage.
	duel.actor.position = beach_crab
	duel.actor.rotation.y = 0.0
	game.life.health = 100.0
	duel.body_contact_cd = 0.0
	duel.grace = 0.0
	duel.lead_claw = 0
	game.body.position = front_spot
	duel.lock = front_spot
	duel.start = duel.actor.position
	duel._next(duel.Phase.TELL, 0.40, "双钳重砸")
	await _frames(18)
	var side_safe: Vector3 = beach_crab + Vector3(4.8, 0.0, -3.1)
	side_safe.y = maxf(0.0, game.floor_at(side_safe))
	game.body.position = side_safe
	_require(await _advance_to_phase(duel.Phase.OPEN, 120), "crab finishes sidestepped slam")
	_require(is_equal_approx(game.life.health, 100.0), "sidestepping crab slam avoids damage without Ctrl")

	# Re-summoned Crab Boss after unlocking boat must still allow boarding, water-climb, rowing, and disembark!
	game._finish()
	await _frames(4)
	game.op.apply("op_boat")
	await _frames(6)
	_require(game.data.boat and game.skiff.mode == game.skiff.Mode.SHORE, "boat unlocked before crab re-summon")
	game.tides.call_seal(Vector3(28.5, 0.07, 15.3))
	for i in 90:
		if game.duel.kind == 1:
			break
		await physics_frame
	_require(game.duel.kind == 1, "re-summoned crab fight active with boat unlocked")
	game.body.position = game.PIER
	game.body.velocity = Vector3.ZERO
	await _frames(4)
	_require(game.prompt == "登上木舟", "pier shows board prompt during crab re-summon")
	await _key(KEY_E)
	await _frames(5)
	_require(game.skiff.mode == game.skiff.Mode.DECK, "can board canoe from pier during crab re-summon")
	await _key(KEY_E)
	await _frames(5)
	_require(game.skiff.mode == game.skiff.Mode.ROW, "can sit and row canoe during crab re-summon")
	await _key(KEY_E)
	await _frames(5)
	_require(game.skiff.mode == game.skiff.Mode.DECK, "can stand up from row during crab re-summon")
	# Jump into water beside boat and climb back up during Crab fight.
	game.body.position = game.skiff.boat.to_global(Vector3(-1.95, -0.55, 0.0))
	game.body.velocity = Vector3.ZERO
	await _frames(5)
	_require(game.skiff.mode == game.skiff.Mode.SHORE and game.prompt == "爬回木舟", "water climb prompt shown during crab re-summon")
	await _key(KEY_E)
	await _frames(5)
	_require(game.skiff.mode == game.skiff.Mode.DECK, "can climb back onto canoe from water during crab re-summon")
	game._finish()
	await _frames(4)


func _test_shark_rework_bites_shallow_and_sink() -> void:
	game.op.apply("op_shark")
	await _frames(8)
	var skiff = game.skiff
	var boat: Canoe = skiff.boat
	_require(skiff.mode == skiff.Mode.DECK and is_equal_approx(boat.hull, 100.0), "OP shark preset on deep deck with full hull")

	game._begin(2)
	var duel = game.duel
	_require(duel.kind == 2, "shark fight started")
	duel.clock = duel.span - 0.02
	_require(await _advance_to_phase(duel.Phase.TRACK, 40), "shark enters TRACK")

	# 1. Dynamic orbit/stalk check during TRACK.
	var track_start: Vector3 = duel.actor.position
	await _frames(35)
	_require(duel.actor.position.distance_to(track_start) > 1.2, "shark actively orbits boat during TRACK")

	# 2. Head 0 port bite: hits boat once (-25 -> 75), player standing on OPPOSITE starboard/stern deck takes 0 dmg!
	duel.pattern = 0
	duel.clock = duel.span - 0.02
	_require(await _advance_to_phase(duel.Phase.TELL, 40), "shark enters TELL for Head 0 port bite")
	_require(duel.active_head == 0 and duel.threatened_side == -1 and not duel.shallow_lunge, "Head 0 threatens port flank in deep water")
	game.life.health = 100.0
	duel.grace = 0.0
	game.body.position = boat.to_global(Vector3(0.58, Canoe.DECK_HEIGHT + 0.05, 0.62))
	game.body.velocity = Vector3.ZERO
	_require(await _advance_to_phase(duel.Phase.OPEN, 150), "Head 0 bite completes")
	_require(duel.strike_hit_boat and is_equal_approx(boat.hull, 75.0), "Head 0 bite deducts exact 25 hull once")
	_require(is_equal_approx(game.life.health, 100.0), "player on opposite starboard deck takes 0 dmg from port bite")

	# 3. Head 1 water jet: hits stationary boat once (-10 -> 65).
	duel.pattern = 1
	duel._next(duel.Phase.TRACK, 0.05, "巡弋")
	_require(await _advance_to_phase(duel.Phase.TELL, 40), "shark enters TELL for Head 1 water jet")
	_require(duel.active_head == 1, "Head 1 selected for water jet")
	_require(await _advance_to_phase(duel.Phase.OPEN, 160), "Head 1 jet completes")
	_require(duel.strike_hit_boat and is_equal_approx(boat.hull, 65.0), "Head 1 water jet deducts exact 10 hull once")

	# 4. Head 2 starboard heavy bite — steer boat laterally out of lunge trajectory -> 0 hull dmg MISS!
	duel.pattern = 2
	duel._next(duel.Phase.TRACK, 0.05, "巡弋")
	_require(await _advance_to_phase(duel.Phase.TELL, 40), "shark enters TELL for Head 2 heavy ram")
	_require(duel.active_head == 2 and duel.threatened_side == 1, "Head 2 threatens starboard flank")
	# Wait until late TELL, then steer boat 5.5m laterally away from lunge_target.
	await _frames(52)
	var dodge_side: Vector3 = boat.basis.x.slide(Vector3.UP).normalized() * -5.5
	boat.global_position += dodge_side
	game.body.position = boat.boarding.global_position
	var hull_before_miss: float = boat.hull
	_require(await _advance_to_phase(duel.Phase.OPEN, 160), "Head 2 steered-away ram completes")
	_require(not duel.strike_hit_boat and is_equal_approx(boat.hull, hull_before_miss), "steering boat out of trajectory causes real 0-dmg bite miss")

	# 5. Shallow water limit: shortened lunge misses at normal orbit AND halves damage (15 instead of 30) when close.
	boat.global_position = Vector3(24.0, 0.16, 38.0)
	boat.linear_velocity = Vector3.ZERO
	boat.angular_velocity = Vector3.ZERO
	game.body.position = boat.boarding.global_position
	duel.actor.position = boat.global_position + Vector3(0.0, 0.0, 10.4)
	duel.pattern = 2
	duel._next(duel.Phase.TRACK, 0.08, "巡弋")
	_require(await _advance_to_phase(duel.Phase.TELL, 40), "shark enters shallow TELL")
	_require(duel.shallow_lunge and duel.text.contains("浅水"), "shallow water flag and label active")
	var hull_before_shallow_miss: float = boat.hull
	_require(await _advance_to_phase(duel.Phase.OPEN, 160), "shallow normal-orbit lunge completes")
	_require(not duel.strike_hit_boat and is_equal_approx(boat.hull, hull_before_shallow_miss), "shallow shortened lunge falls short at normal orbit")

	# Close shallow graze: Shark positioned at 5.2m -> hits with halved damage (30 * 0.5 = 15).
	duel.actor.position = boat.global_position + Vector3(0.0, 0.0, 5.2)
	duel.pattern = 2
	duel._next(duel.Phase.TRACK, 0.05, "巡弋")
	_require(await _advance_to_phase(duel.Phase.TELL, 40), "shark enters close shallow TELL")
	duel.actor.position = boat.global_position + Vector3(0.0, 0.0, 5.2)
	duel.start = duel.actor.position
	duel.lunge_origin = duel.actor.position
	var hull_before_shallow_hit: float = boat.hull
	_require(await _advance_to_phase(duel.Phase.OPEN, 160), "close shallow lunge completes")
	_require(duel.strike_hit_boat and is_equal_approx(boat.hull, hull_before_shallow_hit - 15.0), "shallow bite deals halved hull damage (15 instead of 30)")

	# 6. Lethal Shark bite sinks boat mid-fight -> drop in water, no ghost climb, swim to shallow ends fight, pier resummons!
	boat.global_position = game.op.DEEP_START
	boat.linear_velocity = Vector3.ZERO
	boat.angular_velocity = Vector3.ZERO
	boat.hull = 20.0
	game.state.boat_hull = 20.0
	game.body.position = boat.to_global(Vector3(0.55, Canoe.DECK_HEIGHT + 0.05, 0.55))
	game.life.health = 100.0
	duel.actor.position = boat.global_position + Vector3(0.0, 0.0, 10.2)
	duel.pattern = 0
	duel._next(duel.Phase.TRACK, 0.05, "巡弋")
	_require(await _advance_to_phase(duel.Phase.TELL, 40), "shark prepares lethal bite")
	_require(await _advance_to_phase(duel.Phase.OPEN, 160), "lethal bite completes")
	_require(boat.sunk and skiff.mode == skiff.Mode.SHORE and game.life.health > 0.0, "lethal shark bite sinks boat, drops player in water without instant kill")
	await _key(KEY_E)
	await _frames(4)
	_require(skiff.mode == skiff.Mode.SHORE, "cannot climb sunk boat mid-fight")

	# Swim out of deep water -> Shark withdraws cleanly while boat unlock stays intact.
	game.body.position = Vector3(24.0, -0.5, 36.0)
	await _frames(6)
	_require(game.duel.kind < 0 and game.data.boat, "swimming to shallow after sink withdraws Shark and preserves unlock")

	# Return to pier and resummon without re-fighting Crab Boss.
	game.body.position = game.PIER
	game.body.velocity = Vector3.ZERO
	await _frames(4)
	await _key(KEY_E)
	await _frames(6)
	_require(not boat.sunk and is_equal_approx(boat.hull, 100.0), "pier E resummons fresh 100-hull canoe after Shark sink")
	# Confirm player can board and re-enter Shark fight cleanly.
	await _key(KEY_E)
	await _frames(4)
	_require(skiff.mode == skiff.Mode.DECK, "resummoned canoe is immediately boardable for retry")
